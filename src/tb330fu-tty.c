// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * tb330fu-tty: Self-contained DRM/KMS dumb-buffer PTY terminal + /bin/login
 * for kernels without CONFIG_VT / fbcon (Android GKI 6.6.118 + simpledrm).
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <locale.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include <fontconfig/fontconfig.h>
#include <ft2build.h>
#include FT_FREETYPE_H

#ifdef HAVE_DRM
#include <drm/drm.h>
#include <drm/drm_mode.h>
#endif

#define MAX_KBD 8
#define MAX_COMBINING 8
#define MAX_FONT_FACES 32
#define GLYPH_CACHE_SIZE 2048
#define FONT_PIXEL_SIZE 26
#define SCROLLBACK_MAX_LINES 2000
#define TERM_NAME "tb330fu"

static const uint32_t ansi_pal[16] = {
	0xff000000u, 0xffcc3333u, 0xff44bb55u, 0xffddaa33u,
	0xff4488eeu, 0xffbb55ccu, 0xff44bbbbu, 0xffd8d8d8u,
	0xff666666u, 0xffff5555u, 0xff66ee77u, 0xffffdd55u,
	0xff66aaffu, 0xffee77ffu, 0xff66eeeeu, 0xffffffffu,
};

#define ATTR_BOLD      (1u << 0)
#define ATTR_REVERSE   (1u << 1)
#define ATTR_UNDERLINE (1u << 2)

struct cell {
	uint32_t codepoint;
	uint32_t combining[MAX_COMBINING];
	uint32_t fg;
	uint32_t bg;
	uint8_t combining_count;
	uint8_t width;
	uint8_t attrs;
};

struct loaded_font {
	char *path;
	FT_Face face;
};

struct glyph_cache_entry {
	uint32_t codepoint;
	FT_Face face;
	FT_UInt glyph;
	uint8_t *bitmap;
	uint16_t bmp_w;
	uint16_t bmp_h;
	int16_t bmp_left;
	int16_t bmp_top;
	uint16_t advance;
	bool valid;
	bool has_bitmap;
};

struct font_state {
	FcConfig *config;
	FT_Library library;
	FT_Face primary;
	struct loaded_font faces[MAX_FONT_FACES];
	size_t face_count;
	struct glyph_cache_entry glyph_cache[GLYPH_CACHE_SIZE];
	unsigned int cell_w;
	unsigned int cell_h;
	unsigned int baseline;
};

struct term {
	unsigned int cw, ch;
	unsigned int gw, gh;
	unsigned int cols, rows;
	unsigned int cur_x, cur_y;
	unsigned int saved_cur_x, saved_cur_y;
	uint32_t cur_fg, cur_bg;
	int8_t cur_fg_idx;
	bool bold, reverse, underline;
	bool cursor_hidden;
	bool in_alt_screen;
	int esc_state; /* 0=normal, 1=ESC, 2=CSI */
	char csi[64];
	size_t csi_len;
	struct cell *cells;
	struct cell *alt_cells;
	struct cell *scrollback;
	unsigned int sb_cap;
	unsigned int sb_count;
	unsigned int sb_head;
	unsigned int view_offset;
	struct font_state *fonts;
	uint32_t utf8_value;
	uint32_t utf8_min;
	uint8_t utf8_remaining;
	bool dirty;
};

static struct cell term_blank_cell(const struct term *t)
{
	uint8_t attrs = 0;
	if (t->bold)
		attrs |= ATTR_BOLD;
	if (t->reverse)
		attrs |= ATTR_REVERSE;
	return (struct cell){ .codepoint = ' ', .width = 1, .fg = t->cur_fg, .bg = t->cur_bg, .attrs = attrs };
}

static void term_clear_row(struct term *t, unsigned int r)
{
	for (unsigned int c = 0; c < t->cols; c++) {
		t->cells[r * t->cols + c] = term_blank_cell(t);
	}
}

static void term_clear_cell(struct term *t, unsigned int r, unsigned int c)
{
	if (r >= t->rows || c >= t->cols)
		return;
	unsigned int row = r * t->cols;
	unsigned int start = c;
	if (t->cells[row + c].width == 0 && c > 0 && t->cells[row + c - 1].width == 2)
		start = c - 1;
	unsigned int end = c;
	if (t->cells[row + c].width == 2 && c + 1 < t->cols)
		end = c + 1;
	if (start > 0 && t->cells[row + start - 1].width == 2)
		start--;
	if (end + 1 < t->cols && t->cells[row + end + 1].width == 0)
		end++;
	for (unsigned int i = start; i <= end; i++)
		t->cells[row + i] = term_blank_cell(t);
}

static void term_normalize_row(struct term *t, unsigned int r)
{
	unsigned int row = r * t->cols;
	for (unsigned int c = 0; c < t->cols; c++) {
		struct cell *cell = &t->cells[row + c];
		if (cell->width == 2) {
			if (c + 1 >= t->cols) {
				*cell = term_blank_cell(t);
			} else {
				t->cells[row + c + 1] = (struct cell){
					.width = 0, .fg = cell->fg, .bg = cell->bg, .attrs = cell->attrs,
				};
				c++;
			}
		} else if (cell->width == 0) {
			if (c == 0 || t->cells[row + c - 1].width != 2)
				*cell = term_blank_cell(t);
		} else if (cell->width != 1) {
			*cell = term_blank_cell(t);
		}
	}
}

static const struct cell *term_visible_row(const struct term *t, unsigned int r)
{
	if (r >= t->rows)
		return NULL;
	if (t->view_offset == 0 || !t->scrollback || t->sb_cap == 0)
		return &t->cells[r * t->cols];
	unsigned int off = t->view_offset <= t->sb_count ? t->view_offset : t->sb_count;
	unsigned int virt = (t->sb_count - off) + r;
	if (virt < t->sb_count) {
		unsigned int idx = (t->sb_head + virt) % t->sb_cap;
		return &t->scrollback[idx * t->cols];
	}
	return &t->cells[(virt - t->sb_count) * t->cols];
}

static void term_scroll_view(struct term *t, int delta)
{
	if (!t->scrollback || t->sb_count == 0) {
		t->view_offset = 0;
		return;
	}
	int next = (int)t->view_offset + delta;
	if (next < 0)
		next = 0;
	if ((unsigned int)next > t->sb_count)
		next = (int)t->sb_count;
	if ((unsigned int)next != t->view_offset) {
		t->view_offset = (unsigned int)next;
		t->dirty = true;
	}
}

static void term_scroll(struct term *t)
{
	if (!t->in_alt_screen && t->scrollback && t->sb_cap > 0) {
		unsigned int slot;
		if (t->sb_count < t->sb_cap) {
			slot = (t->sb_head + t->sb_count) % t->sb_cap;
			t->sb_count++;
		} else {
			slot = t->sb_head;
			t->sb_head = (t->sb_head + 1) % t->sb_cap;
		}
		memcpy(&t->scrollback[slot * t->cols], t->cells, t->cols * sizeof(struct cell));
		if (t->view_offset > 0 && t->view_offset < t->sb_count)
			t->view_offset++;
	}
	memmove(t->cells, t->cells + t->cols, (t->rows - 1) * t->cols * sizeof(struct cell));
	term_clear_row(t, t->rows - 1);
}

static void term_newline(struct term *t)
{
	t->cur_x = 0;
	if (++t->cur_y >= t->rows) {
		term_scroll(t);
		t->cur_y = t->rows - 1;
	}
}

static void font_destroy(struct font_state *fonts)
{
	for (size_t i = 0; i < GLYPH_CACHE_SIZE; i++)
		free(fonts->glyph_cache[i].bitmap);
	for (size_t i = 0; i < fonts->face_count; i++) {
		if (fonts->faces[i].face)
			FT_Done_Face(fonts->faces[i].face);
		free(fonts->faces[i].path);
	}
	if (fonts->library)
		FT_Done_FreeType(fonts->library);
	if (fonts->config)
		FcConfigDestroy(fonts->config);
	memset(fonts, 0, sizeof(*fonts));
}

static FT_Face font_load_file(struct font_state *fonts, const char *path)
{
	for (size_t i = 0; i < fonts->face_count; i++) {
		if (strcmp(fonts->faces[i].path, path) == 0)
			return fonts->faces[i].face;
	}
	if (fonts->face_count >= MAX_FONT_FACES)
		return NULL;

	FT_Face face = NULL;
	if (FT_New_Face(fonts->library, path, 0, &face) != 0)
		return NULL;
	if (FT_Set_Pixel_Sizes(face, 0, FONT_PIXEL_SIZE) != 0) {
		FT_Done_Face(face);
		return NULL;
	}
	char *copy = strdup(path);
	if (!copy) {
		FT_Done_Face(face);
		return NULL;
	}
	fonts->faces[fonts->face_count++] = (struct loaded_font){ .path = copy, .face = face };
	return face;
}

static int font_init(struct font_state *fonts)
{
	memset(fonts, 0, sizeof(*fonts));
	if (FT_Init_FreeType(&fonts->library) != 0) {
		fprintf(stderr, "tb330fu-tty: FreeType initialization failed\n");
		return -1;
	}
	fonts->config = FcInitLoadConfigAndFonts();
	if (!fonts->config) {
		fprintf(stderr, "tb330fu-tty: Fontconfig initialization failed\n");
		font_destroy(fonts);
		return -1;
	}

	FcPattern *pattern = FcPatternCreate();
	if (!pattern) {
		font_destroy(fonts);
		return -1;
	}
	FcPatternAddString(pattern, FC_FAMILY, (const FcChar8 *)"JetBrainsMono Nerd Font Mono");
	FcPatternAddInteger(pattern, FC_WEIGHT, FC_WEIGHT_REGULAR);
	FcConfigSubstitute(fonts->config, pattern, FcMatchPattern);
	FcDefaultSubstitute(pattern);
	FcResult result;
	FcPattern *match = FcFontMatch(fonts->config, pattern, &result);
	FcPatternDestroy(pattern);
	if (!match) {
		fprintf(stderr, "tb330fu-tty: Fontconfig found no monospace font\n");
		font_destroy(fonts);
		return -1;
	}
	FcChar8 *path = NULL;
	if (FcPatternGetString(match, FC_FILE, 0, &path) == FcResultMatch)
		fonts->primary = font_load_file(fonts, (const char *)path);
	FcPatternDestroy(match);
	if (!fonts->primary) {
		fprintf(stderr, "tb330fu-tty: unable to load primary monospace font\n");
		font_destroy(fonts);
		return -1;
	}

	if (FT_Load_Char(fonts->primary, 'M', FT_LOAD_DEFAULT) != 0) {
		fprintf(stderr, "tb330fu-tty: primary font has no monospace metric glyph\n");
		font_destroy(fonts);
		return -1;
	}
	fonts->cell_w = (unsigned int)((fonts->primary->glyph->advance.x + 32) >> 6);
	if (fonts->cell_w == 0)
		fonts->cell_w = 1;
	fonts->cell_h = 32;
	unsigned int ascender = (unsigned int)((fonts->primary->size->metrics.ascender + 63) >> 6);
	unsigned int descender = (unsigned int)((-fonts->primary->size->metrics.descender + 63) >> 6);
	unsigned int text_h = ascender + descender;
	fonts->baseline = (fonts->cell_h > text_h ? (fonts->cell_h - text_h) / 2 : 0) + ascender;
	return 0;
}

static bool font_get_glyph_entry(struct font_state *fonts, uint32_t codepoint, struct glyph_cache_entry **out_entry)
{
	struct glyph_cache_entry *cached = &fonts->glyph_cache[codepoint % GLYPH_CACHE_SIZE];
	if (cached->valid && cached->codepoint == codepoint) {
		*out_entry = cached;
		return cached->glyph != 0;
	}

	free(cached->bitmap);
	memset(cached, 0, sizeof(*cached));

	FT_Face face = fonts->primary;
	FT_UInt glyph = FT_Get_Char_Index(face, codepoint);
	if (!glyph) {
		FcPattern *pattern = FcPatternCreate();
		FcCharSet *charset = FcCharSetCreate();
		if (pattern && charset) {
			FcPatternAddString(pattern, FC_FAMILY, (const FcChar8 *)"JetBrainsMono Nerd Font Mono");
			FcCharSetAddChar(charset, codepoint);
			FcPatternAddCharSet(pattern, FC_CHARSET, charset);
			FcCharSetDestroy(charset);
			FcConfigSubstitute(fonts->config, pattern, FcMatchPattern);
			FcDefaultSubstitute(pattern);
			FcResult result;
			FcFontSet *set = FcFontSort(fonts->config, pattern, FcTrue, NULL, &result);
			if (set) {
				for (int i = 0; i < set->nfont; i++) {
					FcChar8 *path = NULL;
					if (FcPatternGetString(set->fonts[i], FC_FILE, 0, &path) != FcResultMatch)
						continue;
					FT_Face candidate = font_load_file(fonts, (const char *)path);
					if (!candidate)
						continue;
					FT_UInt candidate_glyph = FT_Get_Char_Index(candidate, codepoint);
					if (candidate_glyph) {
						face = candidate;
						glyph = candidate_glyph;
						break;
					}
				}
				FcFontSetDestroy(set);
			}
			FcPatternDestroy(pattern);
		} else {
			if (pattern)
				FcPatternDestroy(pattern);
			if (charset)
				FcCharSetDestroy(charset);
		}
	}
	cached->codepoint = codepoint;
	cached->face = face;
	cached->glyph = glyph;
	cached->valid = true;

	if (glyph && FT_Load_Glyph(face, glyph, FT_LOAD_DEFAULT) == 0 &&
	    FT_Render_Glyph(face->glyph, FT_RENDER_MODE_NORMAL) == 0) {
		FT_GlyphSlot slot = face->glyph;
		cached->bmp_w = (uint16_t)slot->bitmap.width;
		cached->bmp_h = (uint16_t)slot->bitmap.rows;
		cached->bmp_left = (int16_t)slot->bitmap_left;
		cached->bmp_top = (int16_t)slot->bitmap_top;
		cached->advance = (uint16_t)(slot->advance.x > 0 ? (slot->advance.x + 32) >> 6 : 0);
		size_t npix = (size_t)cached->bmp_w * cached->bmp_h;
		if (npix > 0) {
			cached->bitmap = malloc(npix);
			if (cached->bitmap) {
				for (unsigned int by = 0; by < cached->bmp_h; by++) {
					const uint8_t *src = slot->bitmap.pitch >= 0
						? slot->bitmap.buffer + (size_t)by * (size_t)slot->bitmap.pitch
						: slot->bitmap.buffer + (size_t)(cached->bmp_h - 1 - by) * (size_t)(-slot->bitmap.pitch);
					uint8_t *dst = cached->bitmap + (size_t)by * cached->bmp_w;
					if (slot->bitmap.pixel_mode == FT_PIXEL_MODE_GRAY) {
						if (slot->bitmap.num_grays > 1 && slot->bitmap.num_grays != 256) {
							for (unsigned int bx = 0; bx < cached->bmp_w; bx++)
								dst[bx] = (uint8_t)(src[bx] * 255u / (slot->bitmap.num_grays - 1u));
						} else {
							memcpy(dst, src, cached->bmp_w);
						}
					} else if (slot->bitmap.pixel_mode == FT_PIXEL_MODE_MONO) {
						for (unsigned int bx = 0; bx < cached->bmp_w; bx++)
							dst[bx] = (src[bx >> 3] & (0x80u >> (bx & 7u))) ? 255u : 0u;
					} else {
						memset(dst, 0, cached->bmp_w);
					}
				}
				cached->has_bitmap = true;
			}
		} else {
			cached->has_bitmap = true;
		}
	}

	*out_entry = cached;
	return glyph != 0;
}

static int term_init_screen(struct term *t, struct font_state *fonts, unsigned int cw, unsigned int ch)
{
	memset(t, 0, sizeof(*t));
	t->cw = cw;
	t->ch = ch;
	t->gw = fonts->cell_w;
	t->gh = fonts->cell_h;
	t->cols = cw / t->gw;
	t->rows = ch / t->gh;
	t->cur_fg = ansi_pal[7];
	t->cur_bg = ansi_pal[0];
	t->cur_fg_idx = 7;
	t->fonts = fonts;
	if (t->cols == 0 || t->rows == 0)
		return -1;
	t->cells = calloc((size_t)t->cols * t->rows, sizeof(*t->cells));
	t->alt_cells = calloc((size_t)t->cols * t->rows, sizeof(*t->cells));
	t->sb_cap = SCROLLBACK_MAX_LINES;
	t->scrollback = calloc((size_t)t->sb_cap * t->cols, sizeof(*t->cells));
	if (!t->cells || !t->alt_cells || !t->scrollback) {
		free(t->cells);
		free(t->alt_cells);
		free(t->scrollback);
		t->cells = NULL;
		t->alt_cells = NULL;
		t->scrollback = NULL;
		return -1;
	}
	for (unsigned int r = 0; r < t->rows; r++)
		term_clear_row(t, r);
	return 0;
}

static void term_dump_codepoint(FILE *fp, uint32_t codepoint)
{
	if (codepoint <= 0x7fu) {
		fputc((int)codepoint, fp);
	} else if (codepoint <= 0x7ffu) {
		fputc((int)(0xc0u | (codepoint >> 6)), fp);
		fputc((int)(0x80u | (codepoint & 0x3fu)), fp);
	} else if (codepoint <= 0xffffu) {
		fputc((int)(0xe0u | (codepoint >> 12)), fp);
		fputc((int)(0x80u | ((codepoint >> 6) & 0x3fu)), fp);
		fputc((int)(0x80u | (codepoint & 0x3fu)), fp);
	} else {
		fputc((int)(0xf0u | (codepoint >> 18)), fp);
		fputc((int)(0x80u | ((codepoint >> 12) & 0x3fu)), fp);
		fputc((int)(0x80u | ((codepoint >> 6) & 0x3fu)), fp);
		fputc((int)(0x80u | (codepoint & 0x3fu)), fp);
	}
}

static void term_dump(FILE *fp, const struct term *t)
{
	for (unsigned int r = 0; r < t->rows; r++) {
		for (unsigned int c = 0; c < t->cols; c++) {
			const struct cell *cell = &t->cells[r * t->cols + c];
			if (cell->width == 0)
				continue;
			term_dump_codepoint(fp, cell->codepoint);
			for (unsigned int i = 0; i < cell->combining_count; i++)
				term_dump_codepoint(fp, cell->combining[i]);
		}
		fputc('\n', fp);
	}
}

static uint32_t xterm_256_color(int idx)
{
	if (idx < 0)
		idx = 0;
	if (idx < 16)
		return ansi_pal[idx];
	if (idx < 232) {
		static const uint8_t levels[6] = { 0, 95, 135, 175, 215, 255 };
		int c = idx - 16;
		uint32_t r = levels[(c / 36) % 6];
		uint32_t g = levels[(c / 6) % 6];
		uint32_t b = levels[c % 6];
		return 0xff000000u | (r << 16) | (g << 8) | b;
	}
	if (idx < 256) {
		uint32_t v = (uint32_t)(8 + (idx - 232) * 10);
		return 0xff000000u | (v << 16) | (v << 8) | v;
	}
	return ansi_pal[7];
}

static uint8_t clamp_u8(int v)
{
	if (v < 0)
		return 0;
	if (v > 255)
		return 255;
	return (uint8_t)v;
}

static void term_reset_attrs(struct term *t)
{
	t->cur_fg = ansi_pal[7];
	t->cur_bg = ansi_pal[0];
	t->cur_fg_idx = 7;
	t->bold = false;
	t->reverse = false;
	t->underline = false;
}

static void term_apply_sgr(struct term *t, const char *s)
{
	if (!*s) {
		term_reset_attrs(t);
		return;
	}
	char buf[128];
	snprintf(buf, sizeof(buf), "%s", s);
	int params[32];
	bool is_colon[32];
	int count = 0;
	char *p = buf;
	while (p && count < 32) {
		char *sep = strpbrk(p, ";:");
		bool colon = (sep && *sep == ':');
		if (sep)
			*sep++ = '\0';
		params[count] = *p ? atoi(p) : 0;
		is_colon[count] = colon;
		count++;
		p = sep;
	}
	for (int i = 0; i < count; i++) {
		int v = params[i];
		if (v == 0) {
			term_reset_attrs(t);
		} else if (v == 1) {
			t->bold = true;
			if (t->cur_fg_idx >= 0 && t->cur_fg_idx < 8)
				t->cur_fg = ansi_pal[t->cur_fg_idx + 8];
		} else if (v == 4) {
			t->underline = true;
		} else if (v == 7) {
			t->reverse = true;
		} else if (v == 22) {
			t->bold = false;
			if (t->cur_fg_idx >= 0 && t->cur_fg_idx < 8)
				t->cur_fg = ansi_pal[t->cur_fg_idx];
		} else if (v == 24) {
			t->underline = false;
		} else if (v == 27) {
			t->reverse = false;
		} else if (v >= 30 && v <= 37) {
			t->cur_fg_idx = (int8_t)(v - 30);
			t->cur_fg = ansi_pal[(v - 30) + (t->bold ? 8 : 0)];
		} else if (v == 39) {
			t->cur_fg_idx = 7;
			t->cur_fg = ansi_pal[7];
		} else if (v >= 40 && v <= 47) {
			t->cur_bg = ansi_pal[v - 40];
		} else if (v == 49) {
			t->cur_bg = ansi_pal[0];
		} else if (v >= 90 && v <= 97) {
			t->cur_fg_idx = -1;
			t->cur_fg = ansi_pal[v - 90 + 8];
		} else if (v >= 100 && v <= 107) {
			t->cur_bg = ansi_pal[v - 100 + 8];
		} else if ((v == 38 || v == 48) && i + 1 < count) {
			int mode = params[i + 1];
			if (mode == 5 && i + 2 < count) {
				uint32_t col = xterm_256_color(params[i + 2]);
				if (v == 38) {
					t->cur_fg_idx = -1;
					t->cur_fg = col;
				} else {
					t->cur_bg = col;
				}
				i += 2;
			} else if (mode == 2) {
				/* Handle both 38;2;R;G;B and colon 38:2::R:G:B */
				int off = i + 2;
				if (is_colon[i + 1] && off + 3 < count)
					off++; /* skip colorspace ID in 38:2:cs:R:G:B */
				if (off + 2 < count) {
					uint32_t r = clamp_u8(params[off]);
					uint32_t g = clamp_u8(params[off + 1]);
					uint32_t b = clamp_u8(params[off + 2]);
					uint32_t col = 0xff000000u | (r << 16) | (g << 8) | b;
					if (v == 38) {
						t->cur_fg_idx = -1;
						t->cur_fg = col;
					} else {
						t->cur_bg = col;
					}
					i = off + 2;
				}
			}
		}
	}
}

static void term_clear_range(struct term *t, unsigned int row, unsigned int first, unsigned int last)
{
	if (row >= t->rows || first >= t->cols)
		return;
	if (last >= t->cols)
		last = t->cols - 1;
	for (unsigned int c = first; c <= last; c++)
		term_clear_cell(t, row, c);
}

static void term_cursor_to_cell_start(struct term *t)
{
	if (t->cur_y < t->rows && t->cur_x < t->cols &&
	    t->cells[t->cur_y * t->cols + t->cur_x].width == 0 && t->cur_x > 0)
		t->cur_x--;
}

static void term_write_codepoint(struct term *t, uint32_t codepoint)
{
	t->dirty = true;
	int width = wcwidth((wchar_t)codepoint);
	if (width < 0)
		width = 1;
	if (width == 0) {
		if (t->cur_x == 0) {
			term_write_codepoint(t, 0x25cc);
			term_write_codepoint(t, codepoint);
			return;
		}
		unsigned int col = t->cur_x - 1;
		if (t->cells[t->cur_y * t->cols + col].width == 0 && col > 0)
			col--;
		struct cell *base = &t->cells[t->cur_y * t->cols + col];
		if (base->combining_count < MAX_COMBINING)
			base->combining[base->combining_count++] = codepoint;
		return;
	}
	if (width > 2)
		width = 1;
	if (t->cur_x >= t->cols || (width == 2 && t->cur_x + 1 >= t->cols))
		term_newline(t);
	if (t->cur_x >= t->cols)
		return;

	term_clear_cell(t, t->cur_y, t->cur_x);
	if (width == 2)
		term_clear_cell(t, t->cur_y, t->cur_x + 1);
	unsigned int index = t->cur_y * t->cols + t->cur_x;
	uint8_t attrs = 0;
	if (t->bold)
		attrs |= ATTR_BOLD;
	if (t->reverse)
		attrs |= ATTR_REVERSE;
	if (t->underline)
		attrs |= ATTR_UNDERLINE;
	t->cells[index] = (struct cell){
		.codepoint = codepoint, .width = (uint8_t)width,
		.fg = t->cur_fg, .bg = t->cur_bg, .attrs = attrs,
	};
	if (width == 2) {
		t->cells[index + 1] = (struct cell){
			.width = 0, .fg = t->cur_fg, .bg = t->cur_bg, .attrs = attrs,
		};
	}
	t->cur_x += (unsigned int)width;
}

static void term_enter_alt_screen(struct term *t, bool save_cur)
{
	if (save_cur) {
		t->saved_cur_x = t->cur_x;
		t->saved_cur_y = t->cur_y;
	}
	if (!t->in_alt_screen && t->alt_cells) {
		struct cell *tmp = t->cells;
		t->cells = t->alt_cells;
		t->alt_cells = tmp;
		t->in_alt_screen = true;
		t->view_offset = 0;
	}
	for (unsigned int r = 0; r < t->rows; r++)
		term_clear_row(t, r);
	t->cur_x = 0;
	t->cur_y = 0;
}

static void term_exit_alt_screen(struct term *t, bool restore_cur)
{
	if (t->in_alt_screen && t->alt_cells) {
		struct cell *tmp = t->cells;
		t->cells = t->alt_cells;
		t->alt_cells = tmp;
		t->in_alt_screen = false;
	}
	if (restore_cur) {
		t->cur_x = (t->saved_cur_x < t->cols) ? t->saved_cur_x : (t->cols - 1);
		t->cur_y = (t->saved_cur_y < t->rows) ? t->saved_cur_y : (t->rows - 1);
	}
}

static void term_csi(struct term *t, char final)
{
	t->csi[t->csi_len] = '\0';
	const char *arg = t->csi;
	if (*arg == '?') {
		bool set = (final == 'h');
		bool reset = (final == 'l');
		if (set || reset) {
			char qbuf[64];
			snprintf(qbuf, sizeof(qbuf), "%s", arg + 1);
			char *qp = qbuf;
			while (qp) {
				char *qsep = strchr(qp, ';');
				if (qsep)
					*qsep++ = '\0';
				int mode = atoi(qp);
				if (mode == 25) {
					t->cursor_hidden = reset;
				} else if (mode == 1049) {
					if (set)
						term_enter_alt_screen(t, true);
					else
						term_exit_alt_screen(t, true);
				} else if (mode == 47 || mode == 1047) {
					if (set)
						term_enter_alt_screen(t, false);
					else
						term_exit_alt_screen(t, false);
				}
				qp = qsep;
			}
		}
		return;
	}
	int p1 = 0, p2 = 0;
	char *semi = strchr(t->csi, ';');
	if (semi) {
		*semi = '\0';
		p1 = atoi(t->csi);
		p2 = atoi(semi + 1);
	} else if (t->csi_len > 0) {
		p1 = atoi(t->csi);
	}
	switch (final) {
	case 'H':
	case 'f': {
		unsigned int r = (p1 > 0) ? (unsigned int)(p1 - 1) : 0;
		unsigned int c = (p2 > 0) ? (unsigned int)(p2 - 1) : 0;
		t->cur_y = (r < t->rows) ? r : (t->rows - 1);
		t->cur_x = (c < t->cols) ? c : (t->cols - 1);
		term_cursor_to_cell_start(t);
		break;
	}
	case 'A':
		t->cur_y = (t->cur_y > (unsigned int)(p1 ? p1 : 1)) ? t->cur_y - (unsigned int)(p1 ? p1 : 1) : 0;
		break;
	case 'B':
		t->cur_y += (unsigned int)(p1 ? p1 : 1);
		if (t->cur_y >= t->rows)
			t->cur_y = t->rows - 1;
		break;
	case 'C':
		t->cur_x += (unsigned int)(p1 ? p1 : 1);
		if (t->cur_x >= t->cols)
			t->cur_x = t->cols - 1;
		break;
	case 'D':
		t->cur_x = (t->cur_x > (unsigned int)(p1 ? p1 : 1)) ? t->cur_x - (unsigned int)(p1 ? p1 : 1) : 0;
		break;
	case 'G': {
		unsigned int c = (p1 > 0) ? (unsigned int)(p1 - 1) : 0;
		t->cur_x = (c < t->cols) ? c : (t->cols - 1);
		term_cursor_to_cell_start(t);
		break;
	}
	case 'd': {
		unsigned int r = (p1 > 0) ? (unsigned int)(p1 - 1) : 0;
		t->cur_y = (r < t->rows) ? r : (t->rows - 1);
		break;
	}
	case 'J':
		if (p1 == 2 || p1 == 3) {
			for (unsigned int r = 0; r < t->rows; r++)
				term_clear_row(t, r);
		} else if (p1 == 1) {
			for (unsigned int r = 0; r < t->cur_y; r++)
				term_clear_row(t, r);
			term_clear_range(t, t->cur_y, 0, t->cur_x);
		} else if (p1 == 0) {
			term_clear_range(t, t->cur_y, t->cur_x, t->cols - 1);
			for (unsigned int r = t->cur_y + 1; r < t->rows; r++)
				term_clear_row(t, r);
		}
		break;
	case 'K':
		if (p1 == 0) {
			term_clear_range(t, t->cur_y, t->cur_x, t->cols - 1);
		} else if (p1 == 1) {
			term_clear_range(t, t->cur_y, 0, t->cur_x);
		} else if (p1 == 2) {
			term_clear_row(t, t->cur_y);
		}
		break;
	case 'X': {
		unsigned int n = (p1 > 0) ? (unsigned int)p1 : 1u;
		unsigned int last = t->cur_x + n - 1;
		if (last < t->cur_x)
			last = t->cols - 1;
		term_clear_range(t, t->cur_y, t->cur_x, last);
		break;
	}
	case 'P': {
		unsigned int n = (p1 > 0) ? (unsigned int)p1 : 1u;
		if (n > t->cols - t->cur_x)
			n = t->cols - t->cur_x;
		unsigned int row_off = t->cur_y * t->cols;
		memmove(&t->cells[row_off + t->cur_x],
			&t->cells[row_off + t->cur_x + n],
			(t->cols - t->cur_x - n) * sizeof(struct cell));
		for (unsigned int c = t->cols - n; c < t->cols; c++)
			t->cells[row_off + c] = term_blank_cell(t);
		term_normalize_row(t, t->cur_y);
		break;
	}
	case '@': {
		unsigned int n = (p1 > 0) ? (unsigned int)p1 : 1u;
		if (n > t->cols - t->cur_x)
			n = t->cols - t->cur_x;
		unsigned int row_off = t->cur_y * t->cols;
		memmove(&t->cells[row_off + t->cur_x + n],
			&t->cells[row_off + t->cur_x],
			(t->cols - t->cur_x - n) * sizeof(struct cell));
		for (unsigned int c = t->cur_x; c < t->cur_x + n; c++)
			t->cells[row_off + c] = term_blank_cell(t);
		term_normalize_row(t, t->cur_y);
		break;
	}
	case 'm':
		if (semi)
			*semi = ';';
		term_apply_sgr(t, arg);
		break;
	default:
		break;
	}
}

static void term_put_ascii(struct term *t, uint8_t ch)
{
	t->dirty = true;
	/* esc_state: 0=normal, 1=ESC, 2=CSI, 3=OSC/DCS/APC/PM/SOS, 4=charset, 5=ESC-in-string */
	if (t->esc_state == 1) {
		if (ch == '[') {
			t->esc_state = 2;
			t->csi_len = 0;
		} else if (ch == ']' || ch == 'P' || ch == '_' || ch == '^' || ch == 'X') {
			t->esc_state = 3;
		} else if (ch == '(' || ch == ')' || ch == '*' || ch == '+') {
			t->esc_state = 4;
		} else if (ch == 'c') {
			term_exit_alt_screen(t, false);
			term_reset_attrs(t);
			t->cursor_hidden = false;
			t->cur_x = 0;
			t->cur_y = 0;
			for (unsigned int r = 0; r < t->rows; r++)
				term_clear_row(t, r);
			t->esc_state = 0;
		} else {
			t->esc_state = 0;
		}
		return;
	}
	if (t->esc_state == 2) {
		if (ch >= 0x40 && ch <= 0x7e) {
			term_csi(t, (char)ch);
			t->esc_state = 0;
		} else if (t->csi_len + 1 < sizeof(t->csi)) {
			t->csi[t->csi_len++] = (char)ch;
		} else {
			t->esc_state = 0;
		}
		return;
	}
	if (t->esc_state == 3) {
		if (ch == 0x07 || ch == 0x9c) {
			t->esc_state = 0;
		} else if (ch == 0x1b) {
			t->esc_state = 5;
		}
		return;
	}
	if (t->esc_state == 4) {
		t->esc_state = 0;
		return;
	}
	if (t->esc_state == 5) {
		if (ch == '\\') {
			t->esc_state = 0;
		} else if (ch == 0x1b) {
			t->esc_state = 5;
		} else if (ch == '[') {
			t->esc_state = 2;
			t->csi_len = 0;
		} else if (ch == ']' || ch == 'P' || ch == '_' || ch == '^' || ch == 'X') {
			t->esc_state = 3;
		} else {
			t->esc_state = 0;
		}
		return;
	}
	if (ch == 0x1b) {
		t->esc_state = 1;
		return;
	}
	if (ch == 0x9d) { /* 8-bit C1 OSC */
		t->esc_state = 3;
		return;
	}
	if (ch == '\r') {
		t->cur_x = 0;
		return;
	}
	if (ch == '\n') {
		term_newline(t);
		return;
	}
	if (ch == '\b' || ch == 0x7f) {
		if (t->cur_x > 0) {
			t->cur_x--;
			if (t->cells[t->cur_y * t->cols + t->cur_x].width == 0 && t->cur_x > 0)
				t->cur_x--;
		}
		return;
	}
	if (ch == '\t') {
		unsigned int next = (t->cur_x + 8u) & ~7u;
		while (t->cur_x < next && t->cur_x < t->cols) {
			term_write_codepoint(t, ' ');
		}
		return;
	}
	if (ch < 0x20)
		return;
	term_write_codepoint(t, ch);
}

static void term_put_byte(struct term *t, uint8_t ch)
{
	if (t->esc_state != 0) {
		term_put_ascii(t, ch);
		return;
	}
	if (t->utf8_remaining) {
		if ((ch & 0xc0u) == 0x80u) {
			t->utf8_value = (t->utf8_value << 6) | (ch & 0x3fu);
			if (--t->utf8_remaining == 0) {
				uint32_t codepoint = t->utf8_value;
				if (codepoint < t->utf8_min || codepoint > 0x10ffffu ||
				    (codepoint >= 0xd800u && codepoint <= 0xdfffu))
					codepoint = 0xfffdu;
				term_write_codepoint(t, codepoint);
			}
			return;
		}
		t->utf8_remaining = 0;
		t->utf8_value = 0;
		t->dirty = true;
		term_write_codepoint(t, 0xfffdu);
	}
	if (ch < 0x80u) {
		term_put_ascii(t, ch);
		return;
	}
	if (ch == 0x9du) {
		term_put_ascii(t, ch);
		return;
	}
	if (ch >= 0xc2u && ch <= 0xdfu) {
		t->utf8_value = ch & 0x1fu;
		t->utf8_min = 0x80u;
		t->utf8_remaining = 1;
		return;
	}
	if (ch >= 0xe0u && ch <= 0xefu) {
		t->utf8_value = ch & 0x0fu;
		t->utf8_min = 0x800u;
		t->utf8_remaining = 2;
		return;
	}
	if (ch >= 0xf0u && ch <= 0xf4u) {
		t->utf8_value = ch & 0x07u;
		t->utf8_min = 0x10000u;
		t->utf8_remaining = 3;
		return;
	}
	t->dirty = true;
	term_write_codepoint(t, 0xfffdu);
}

static void term_flush_utf8(struct term *t)
{
	if (t->utf8_remaining) {
		t->utf8_remaining = 0;
		t->utf8_value = 0;
		term_write_codepoint(t, 0xfffdu);
	}
}

static uint32_t blend_pixel(uint32_t background, uint32_t foreground, unsigned int alpha)
{
	unsigned int inverse = 255u - alpha;
	unsigned int r = (((foreground >> 16) & 0xffu) * alpha + ((background >> 16) & 0xffu) * inverse) / 255u;
	unsigned int g = (((foreground >> 8) & 0xffu) * alpha + ((background >> 8) & 0xffu) * inverse) / 255u;
	unsigned int b = ((foreground & 0xffu) * alpha + (background & 0xffu) * inverse) / 255u;
	return 0xff000000u | (r << 16) | (g << 8) | b;
}

static void render_glyph(struct term *t, uint32_t *shadow, unsigned int row, unsigned int col,
			 unsigned int cell_width, uint32_t codepoint, uint32_t fg)
{
	struct glyph_cache_entry *entry = NULL;
	if (!font_get_glyph_entry(t->fonts, codepoint, &entry)) {
		if (codepoint != 0x25a1u && font_get_glyph_entry(t->fonts, 0x25a1u, &entry)) {
			/* Use a visible notdef box when the requested character is unavailable. */
		} else if (!font_get_glyph_entry(t->fonts, '?', &entry)) {
			return;
		}
	}
	if (!entry || !entry->has_bitmap || !entry->bitmap || entry->bmp_w == 0 || entry->bmp_h == 0)
		return;

	unsigned int span = cell_width * t->gw;
	unsigned int advance = entry->advance;
	int x = (int)(col * t->gw) + (span > advance ? (int)((span - advance) / 2) : 0) + entry->bmp_left;
	int y = (int)(row * t->gh + t->fonts->baseline) - entry->bmp_top;
	for (unsigned int by = 0; by < entry->bmp_h; by++) {
		int py = y + (int)by;
		if (py < 0 || py >= (int)t->ch)
			continue;
		const uint8_t *src = entry->bitmap + (size_t)by * entry->bmp_w;
		uint32_t *dst_row = shadow + (size_t)py * t->cw;
		for (unsigned int bx = 0; bx < entry->bmp_w; bx++) {
			int px = x + (int)bx;
			if (px < (int)(col * t->gw) || px >= (int)(col * t->gw + span) || px >= (int)t->cw)
				continue;
			unsigned int alpha = src[bx];
			if (alpha == 255u)
				dst_row[(unsigned int)px] = fg;
			else if (alpha)
				dst_row[(unsigned int)px] = blend_pixel(dst_row[(unsigned int)px], fg, alpha);
		}
	}
}

static void term_render_rows(struct term *t, uint32_t *shadow, bool cursor_on,
			     unsigned int r_start, unsigned int r_end)
{
	if (r_start >= t->rows)
		return;
	if (r_end >= t->rows)
		r_end = t->rows - 1;

	for (unsigned int r = r_start; r <= r_end; r++) {
		const struct cell *vrow = term_visible_row(t, r);
		if (!vrow)
			continue;
		for (unsigned int y = 0; y < t->gh; y++) {
			uint32_t *row_dst = shadow + (size_t)(r * t->gh + y) * t->cw;
			for (unsigned int x = 0; x < t->cw; x++)
				row_dst[x] = ansi_pal[0];
		}
		for (unsigned int c = 0; c < t->cols; c++) {
			const struct cell *cell = &vrow[c];
			uint32_t fg = cell->fg;
			uint32_t bg = cell->bg;
			if (cell->attrs & ATTR_REVERSE) {
				uint32_t tmp = fg;
				fg = bg;
				bg = tmp;
			}
			if (bg != ansi_pal[0]) {
				for (unsigned int y = 0; y < t->gh; y++) {
					uint32_t *dst = shadow + (size_t)(r * t->gh + y) * t->cw + c * t->gw;
					for (unsigned int x = 0; x < t->gw; x++)
						dst[x] = bg;
				}
			}
			if (cell->width == 0)
				continue;
			if (cell->codepoint != ' ' || cell->combining_count > 0) {
				if (cell->codepoint != ' ')
					render_glyph(t, shadow, r, c, cell->width, cell->codepoint, fg);
				for (unsigned int i = 0; i < cell->combining_count; i++)
					render_glyph(t, shadow, r, c, cell->width, cell->combining[i], fg);
			}
			if ((cell->attrs & ATTR_UNDERLINE) && t->gh >= 3) {
				unsigned int span_u = (cell->width == 2 && c + 1 < t->cols) ? 2u : 1u;
				for (unsigned int uy = t->gh - 3; uy <= t->gh - 2; uy++) {
					uint32_t *dst = shadow + (size_t)(r * t->gh + uy) * t->cw + c * t->gw;
					for (unsigned int ux = 0; ux < span_u * t->gw; ux++)
						dst[ux] = fg;
				}
			}
		}
	}
	if (cursor_on && !t->cursor_hidden && t->view_offset == 0 && t->cur_y >= r_start && t->cur_y <= r_end && t->cur_x < t->cols) {
		unsigned int cx = t->cur_x;
		if (t->cells[t->cur_y * t->cols + cx].width == 0 && cx > 0)
			cx--;
		struct cell *cc = &t->cells[t->cur_y * t->cols + cx];
		unsigned int span_cells = (cc->width == 2 && cx + 1 < t->cols) ? 2 : 1;
		unsigned int block_w = span_cells * t->gw;
		uint32_t cursor_bg = 0xffffffffu;
		uint32_t cursor_fg = 0xff000000u;
		for (unsigned int y = 0; y < t->gh; y++) {
			uint32_t *dst = shadow + (size_t)(t->cur_y * t->gh + y) * t->cw + cx * t->gw;
			for (unsigned int x = 0; x < block_w; x++)
				dst[x] = cursor_bg;
		}
		if (cc->width > 0 && (cc->codepoint != ' ' || cc->combining_count > 0)) {
			if (cc->codepoint != ' ')
				render_glyph(t, shadow, t->cur_y, cx, cc->width, cc->codepoint, cursor_fg);
			for (unsigned int i = 0; i < cc->combining_count; i++)
				render_glyph(t, shadow, t->cur_y, cx, cc->width, cc->combining[i], cursor_fg);
		}
	}
}

static void term_render(struct term *t, uint32_t *shadow, bool cursor_on)
{
	for (size_t i = 0; i < (size_t)t->cw * t->ch; i++)
		shadow[i] = ansi_pal[0];
	term_render_rows(t, shadow, cursor_on, 0, t->rows - 1);
}

static void blit_rotated_rect(uint8_t *fb_map, uint32_t fb_pitch, unsigned int fb_w, unsigned int fb_h,
			      const uint32_t *shadow, unsigned int cw, unsigned int ch, unsigned int rotate,
			      unsigned int ry, unsigned int rh,
			      unsigned int *out_fx, unsigned int *out_fy,
			      unsigned int *out_fw, unsigned int *out_fh)
{
	if (ry >= ch)
		return;
	if (ry + rh > ch)
		rh = ch - ry;

	unsigned int fx0 = 0, fy0 = 0, fw = fb_w, fh = fb_h;
	if (rotate == 0) {
		fy0 = ry;
		fh = rh;
		for (unsigned int y = fy0; y < fy0 + fh; y++)
			memcpy(fb_map + (size_t)y * fb_pitch, shadow + (size_t)y * cw, (size_t)fb_w * 4);
	} else if (rotate == 1) {
		/* 90 deg clockwise: fb(x, y) = console(y, ch - 1 - x) */
		fx0 = ch - (ry + rh);
		fw = rh;
		for (unsigned int y = 0; y < fb_h; y++) {
			uint32_t *dst = (uint32_t *)(fb_map + (size_t)y * fb_pitch);
			for (unsigned int x = fx0; x < fx0 + fw; x++)
				dst[x] = shadow[(size_t)(ch - 1 - x) * cw + y];
		}
	} else if (rotate == 2) {
		fy0 = fb_h - (ry + rh);
		fh = rh;
		for (unsigned int y = fy0; y < fy0 + fh; y++) {
			uint32_t *dst = (uint32_t *)(fb_map + (size_t)y * fb_pitch);
			for (unsigned int x = 0; x < fb_w; x++)
				dst[x] = shadow[(size_t)(fb_h - 1 - y) * cw + (fb_w - 1 - x)];
		}
	} else {
		fx0 = ry;
		fw = rh;
		for (unsigned int y = 0; y < fb_h; y++) {
			uint32_t *dst = (uint32_t *)(fb_map + (size_t)y * fb_pitch);
			for (unsigned int x = fx0; x < fx0 + fw; x++)
				dst[x] = shadow[(size_t)x * cw + (cw - 1 - y)];
		}
	}
	if (out_fx)
		*out_fx = fx0;
	if (out_fy)
		*out_fy = fy0;
	if (out_fw)
		*out_fw = fw;
	if (out_fh)
		*out_fh = fh;
}

static void blit_rotated(uint8_t *fb_map, uint32_t fb_pitch, unsigned int fb_w, unsigned int fb_h,
			 const uint32_t *shadow, unsigned int cw, unsigned int rotate)
{
	unsigned int ch = (rotate & 1u) ? fb_w : fb_h;
	blit_rotated_rect(fb_map, fb_pitch, fb_w, fb_h, shadow, cw, ch, rotate, 0, ch,
			  NULL, NULL, NULL, NULL);
}

struct kbd_state {
	int fds[MAX_KBD];
	int nfds;
	bool shift, ctrl, alt, capslock;
};

static bool is_kbd_dev(int fd)
{
	unsigned long evbits[2] = { 0 };
	unsigned long keybits[(KEY_MAX + 63) / 64] = { 0 };
	if (ioctl(fd, EVIOCGBIT(0, sizeof(evbits)), evbits) < 0)
		return false;
	if (!(evbits[0] & (1UL << EV_KEY)))
		return false;
	if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(keybits)), keybits) < 0)
		return false;
	return (keybits[KEY_A / 64] & (1UL << (KEY_A % 64))) != 0;
}

static void kbd_scan(struct kbd_state *ks)
{
	for (int i = 0; i < ks->nfds; i++)
		close(ks->fds[i]);
	ks->nfds = 0;

	DIR *d = opendir("/dev/input");
	if (!d)
		return;
	struct dirent *de;
	while ((de = readdir(d)) != NULL && ks->nfds < MAX_KBD) {
		if (strncmp(de->d_name, "event", 5) != 0)
			continue;
		char path[272];
		snprintf(path, sizeof(path), "/dev/input/%s", de->d_name);
		int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
		if (fd < 0)
			continue;
		if (is_kbd_dev(fd)) {
			ks->fds[ks->nfds++] = fd;
		} else {
			close(fd);
		}
	}
	closedir(d);
}

static void kbd_handle_event(struct kbd_state *ks, const struct input_event *ev, struct term *t, int pty_fd)
{
	if (ev->type != EV_KEY)
		return;
	bool down = (ev->value == 1 || ev->value == 2);
	switch (ev->code) {
	case KEY_LEFTSHIFT:
	case KEY_RIGHTSHIFT:
		ks->shift = (ev->value != 0);
		return;
	case KEY_LEFTCTRL:
	case KEY_RIGHTCTRL:
		ks->ctrl = (ev->value != 0);
		return;
	case KEY_LEFTALT:
	case KEY_RIGHTALT:
		ks->alt = (ev->value != 0);
		return;
	case KEY_CAPSLOCK:
		if (ev->value == 1)
			ks->capslock = !ks->capslock;
		return;
	default:
		break;
	}
	if (!down)
		return;

	if (t) {
		int page = (int)(t->rows > 2 ? t->rows - 2 : t->rows);
		if (ks->shift && ev->code == KEY_PAGEUP) {
			term_scroll_view(t, page);
			return;
		}
		if (ks->shift && ev->code == KEY_PAGEDOWN) {
			term_scroll_view(t, -page);
			return;
		}
		if (t->view_offset > 0) {
			switch (ev->code) {
			case KEY_PAGEUP:
				term_scroll_view(t, page);
				return;
			case KEY_PAGEDOWN:
				term_scroll_view(t, -page);
				return;
			case KEY_UP:
			case KEY_K:
				if (!ks->ctrl && !ks->alt) {
					term_scroll_view(t, 1);
					return;
				}
				break;
			case KEY_DOWN:
			case KEY_J:
				if (!ks->ctrl && !ks->alt) {
					term_scroll_view(t, -1);
					return;
				}
				break;
			case KEY_HOME:
				term_scroll_view(t, (int)t->sb_count);
				return;
			case KEY_END:
			case KEY_ESC:
				t->view_offset = 0;
				t->dirty = true;
				return;
			case KEY_Q:
				if (!ks->ctrl && !ks->alt) {
					t->view_offset = 0;
					t->dirty = true;
					return;
				}
				break;
			default:
				t->view_offset = 0;
				t->dirty = true;
				break;
			}
		}
	}

	static const char lower[128] = {
		[KEY_1] = '1', [KEY_2] = '2', [KEY_3] = '3', [KEY_4] = '4', [KEY_5] = '5',
		[KEY_6] = '6', [KEY_7] = '7', [KEY_8] = '8', [KEY_9] = '9', [KEY_0] = '0',
		[KEY_MINUS] = '-', [KEY_EQUAL] = '=', [KEY_TAB] = '\t', [KEY_SPACE] = ' ',
		[KEY_LEFTBRACE] = '[', [KEY_RIGHTBRACE] = ']', [KEY_BACKSLASH] = '\\',
		[KEY_SEMICOLON] = ';', [KEY_APOSTROPHE] = '\'', [KEY_GRAVE] = '`',
		[KEY_COMMA] = ',', [KEY_DOT] = '.', [KEY_SLASH] = '/',
		[KEY_Q] = 'q', [KEY_W] = 'w', [KEY_E] = 'e', [KEY_R] = 'r', [KEY_T] = 't',
		[KEY_Y] = 'y', [KEY_U] = 'u', [KEY_I] = 'i', [KEY_O] = 'o', [KEY_P] = 'p',
		[KEY_A] = 'a', [KEY_S] = 's', [KEY_D] = 'd', [KEY_F] = 'f', [KEY_G] = 'g',
		[KEY_H] = 'h', [KEY_J] = 'j', [KEY_K] = 'k', [KEY_L] = 'l',
		[KEY_Z] = 'z', [KEY_X] = 'x', [KEY_C] = 'c', [KEY_V] = 'v', [KEY_B] = 'b',
		[KEY_N] = 'n', [KEY_M] = 'm',
	};
	static const char upper[128] = {
		[KEY_1] = '!', [KEY_2] = '@', [KEY_3] = '#', [KEY_4] = '$', [KEY_5] = '%',
		[KEY_6] = '^', [KEY_7] = '&', [KEY_8] = '*', [KEY_9] = '(', [KEY_0] = ')',
		[KEY_MINUS] = '_', [KEY_EQUAL] = '+', [KEY_TAB] = '\t', [KEY_SPACE] = ' ',
		[KEY_LEFTBRACE] = '{', [KEY_RIGHTBRACE] = '}', [KEY_BACKSLASH] = '|',
		[KEY_SEMICOLON] = ':', [KEY_APOSTROPHE] = '"', [KEY_GRAVE] = '~',
		[KEY_COMMA] = '<', [KEY_DOT] = '>', [KEY_SLASH] = '?',
		[KEY_Q] = 'Q', [KEY_W] = 'W', [KEY_E] = 'E', [KEY_R] = 'R', [KEY_T] = 'T',
		[KEY_Y] = 'Y', [KEY_U] = 'U', [KEY_I] = 'I', [KEY_O] = 'O', [KEY_P] = 'P',
		[KEY_A] = 'A', [KEY_S] = 'S', [KEY_D] = 'D', [KEY_F] = 'F', [KEY_G] = 'G',
		[KEY_H] = 'H', [KEY_J] = 'J', [KEY_K] = 'K', [KEY_L] = 'L',
		[KEY_Z] = 'Z', [KEY_X] = 'X', [KEY_C] = 'C', [KEY_V] = 'V', [KEY_B] = 'B',
		[KEY_N] = 'N', [KEY_M] = 'M',
	};

	const char *seq = NULL;
	char ch = 0;
	switch (ev->code) {
	case KEY_ENTER:
	case KEY_KPENTER:
		ch = '\r';
		break;
	case KEY_BACKSPACE:
		ch = 0x7f;
		break;
	case KEY_ESC:
		ch = 0x1b;
		break;
	case KEY_UP:
		seq = "\x1b[A";
		break;
	case KEY_DOWN:
		seq = "\x1b[B";
		break;
	case KEY_RIGHT:
		seq = "\x1b[C";
		break;
	case KEY_LEFT:
		seq = "\x1b[D";
		break;
	case KEY_HOME:
		seq = "\x1b[H";
		break;
	case KEY_END:
		seq = "\x1b[F";
		break;
	case KEY_DELETE:
		seq = "\x1b[3~";
		break;
	case KEY_PAGEUP:
		seq = "\x1b[5~";
		break;
	case KEY_PAGEDOWN:
		seq = "\x1b[6~";
		break;
	default:
		if (ev->code < 128) {
			char lc = lower[ev->code];
			if (lc >= 'a' && lc <= 'z') {
				bool up = ks->shift ^ ks->capslock;
				ch = up ? upper[ev->code] : lc;
			} else {
				ch = ks->shift ? upper[ev->code] : lc;
			}
			if (ks->ctrl && lc >= 'a' && lc <= 'z')
				ch = (char)(lc - 'a' + 1);
		}
		break;
	}
	if (seq) {
		(void)write(pty_fd, seq, strlen(seq));
	} else if (ch) {
		if (ks->alt) {
			char buf[2] = { 0x1b, ch };
			(void)write(pty_fd, buf, 2);
		} else {
			(void)write(pty_fd, &ch, 1);
		}
	}
}

static int spawn_pty_cmd(unsigned int cols, unsigned int rows, const char *cmd, pid_t *out_pid)
{
	int master = posix_openpt(O_RDWR | O_NOCTTY);
	if (master < 0)
		return -1;
	if (grantpt(master) < 0 || unlockpt(master) < 0) {
		close(master);
		return -1;
	}
	char *sname = ptsname(master);
	if (!sname) {
		close(master);
		return -1;
	}
	struct winsize ws = { .ws_row = (unsigned short)rows, .ws_col = (unsigned short)cols };
	(void)ioctl(master, TIOCSWINSZ, &ws);

	pid_t pid = fork();
	if (pid < 0) {
		close(master);
		return -1;
	}
	if (pid == 0) {
		close(master);
		setsid();
		int slave = open(sname, O_RDWR);
		if (slave < 0)
			_exit(127);
		ioctl(slave, TIOCSCTTY, 0);
		dup2(slave, STDIN_FILENO);
		dup2(slave, STDOUT_FILENO);
		dup2(slave, STDERR_FILENO);
		if (slave > 2)
			close(slave);
		setenv("TERM", TERM_NAME, 1);
		setenv("COLORTERM", "truecolor", 1);
		char *argv[] = { (char *)cmd, NULL };
		execv(cmd, argv);
		_exit(127);
	}
	int flags = fcntl(master, F_GETFL, 0);
	fcntl(master, F_SETFL, flags | O_NONBLOCK);
	*out_pid = pid;
	return master;
}

static int spawn_login(unsigned int cols, unsigned int rows, pid_t *out_pid)
{
	return spawn_pty_cmd(cols, rows, "/bin/login", out_pid);
}

#ifdef HAVE_DRM
static int setup_drm(const char *dev_path, uint32_t *out_w, uint32_t *out_h,
		     uint32_t *out_pitch, uint32_t *out_fb_id, uint8_t **out_map,
		     size_t *out_map_size)
{
	int fd = open(dev_path, O_RDWR | O_CLOEXEC);
	if (fd < 0)
		return -1;
	(void)ioctl(fd, DRM_IOCTL_SET_MASTER, 0);

	uint32_t conn_ids[8] = { 0 }, crtc_ids[8] = { 0 };
	struct drm_mode_card_res res = {
		.connector_id_ptr = (uint64_t)(uintptr_t)conn_ids,
		.count_connectors = 8,
		.crtc_id_ptr = (uint64_t)(uintptr_t)crtc_ids,
		.count_crtcs = 8,
	};
	if (ioctl(fd, DRM_IOCTL_MODE_GETRESOURCES, &res) < 0 || res.count_connectors == 0 || res.count_crtcs == 0) {
		close(fd);
		return -1;
	}

	uint32_t chosen_conn = 0;
	struct drm_mode_modeinfo chosen_mode;
	memset(&chosen_mode, 0, sizeof(chosen_mode));
	for (uint32_t i = 0; i < res.count_connectors && i < 8; i++) {
		struct drm_mode_get_connector conn;
		memset(&conn, 0, sizeof(conn));
		conn.connector_id = conn_ids[i];
		if (ioctl(fd, DRM_IOCTL_MODE_GETCONNECTOR, &conn) != 0)
			continue;
		if (conn.count_modes == 0)
			continue;
		if (conn.connection != 1 && conn.connection != 3)
			continue;

		struct drm_mode_modeinfo modes[32];
		uint32_t props[32], encoders[16];
		uint64_t prop_vals[32];
		uint32_t nm = conn.count_modes < 32 ? conn.count_modes : 32;
		uint32_t np = conn.count_props < 32 ? conn.count_props : 32;
		uint32_t ne = conn.count_encoders < 16 ? conn.count_encoders : 16;

		conn.modes_ptr = (uint64_t)(uintptr_t)modes;
		conn.count_modes = nm;
		conn.props_ptr = (uint64_t)(uintptr_t)props;
		conn.prop_values_ptr = (uint64_t)(uintptr_t)prop_vals;
		conn.count_props = np;
		conn.encoders_ptr = (uint64_t)(uintptr_t)encoders;
		conn.count_encoders = ne;

		if (ioctl(fd, DRM_IOCTL_MODE_GETCONNECTOR, &conn) == 0 && conn.count_modes > 0) {
			chosen_conn = conn_ids[i];
			chosen_mode = modes[0];
			fprintf(stderr, "tb330fu-tty: connector=%u status=%u mode=%ux%u@%u\n",
				chosen_conn, conn.connection, chosen_mode.hdisplay,
				chosen_mode.vdisplay, chosen_mode.vrefresh);
			break;
		}
	}
	if (!chosen_conn) {
		fprintf(stderr, "tb330fu-tty: no usable DRM connector with modes (connectors=%u)\n",
			res.count_connectors);
		close(fd);
		return -1;
	}

	struct drm_mode_create_dumb create = {
		.width = chosen_mode.hdisplay,
		.height = chosen_mode.vdisplay,
		.bpp = 32,
	};
	if (ioctl(fd, DRM_IOCTL_MODE_CREATE_DUMB, &create) < 0) {
		close(fd);
		return -1;
	}

	struct drm_mode_fb_cmd fb = {
		.width = chosen_mode.hdisplay,
		.height = chosen_mode.vdisplay,
		.pitch = create.pitch,
		.bpp = 32,
		.depth = 24,
		.handle = create.handle,
	};
	if (ioctl(fd, DRM_IOCTL_MODE_ADDFB, &fb) < 0) {
		close(fd);
		return -1;
	}

	struct drm_mode_map_dumb map_req = { .handle = create.handle };
	if (ioctl(fd, DRM_IOCTL_MODE_MAP_DUMB, &map_req) < 0) {
		close(fd);
		return -1;
	}
	void *map = mmap(NULL, create.size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, (off_t)map_req.offset);
	if (map == MAP_FAILED) {
		close(fd);
		return -1;
	}

	struct drm_mode_crtc crtc = {
		.set_connectors_ptr = (uint64_t)(uintptr_t)&chosen_conn,
		.count_connectors = 1,
		.crtc_id = crtc_ids[0],
		.fb_id = fb.fb_id,
		.mode_valid = 1,
		.mode = chosen_mode,
	};
	if (ioctl(fd, DRM_IOCTL_MODE_SETCRTC, &crtc) < 0) {
		munmap(map, create.size);
		close(fd);
		return -1;
	}

	*out_w = chosen_mode.hdisplay;
	*out_h = chosen_mode.vdisplay;
	*out_pitch = create.pitch;
	*out_fb_id = fb.fb_id;
	*out_map = (uint8_t *)map;
	*out_map_size = (size_t)create.size;
	return fd;
}
#endif

static void term_test_reset(struct term *t)
{
	t->cur_x = 0;
	t->cur_y = 0;
	t->esc_state = 0;
	t->utf8_value = 0;
	t->utf8_min = 0;
	t->utf8_remaining = 0;
	for (unsigned int r = 0; r < t->rows; r++)
		term_clear_row(t, r);
}

static void term_test_feed(struct term *t, const uint8_t *bytes, size_t length)
{
	for (size_t i = 0; i < length; i++)
		term_put_byte(t, bytes[i]);
}

static int run_unicode_test(void)
{
	struct font_state fonts;
	if (font_init(&fonts) < 0)
		return 1;
	struct term t;
	if (term_init_screen(&t, &fonts, 256, 160) < 0) {
		font_destroy(&fonts);
		return 1;
	}
#define CHECK_UNICODE(condition, name) do { \
	if (!(condition)) { \
		fprintf(stderr, "UNICODE_TEST_FAIL: %s\n", name); \
		free(t.cells); \
		font_destroy(&fonts); \
		return 1; \
	} \
} while (0)
	static const uint8_t mixed[] = "ABC123456789";
	static const uint8_t accented[] = { 'e', 0xcc, 0x81 };
	static const uint8_t wide[] = { 0xe7, 0x95, 0x8c };
	static const uint8_t invalid_continuation[] = { 0xe2, '(', 0xa1 };
	static const uint8_t overlong[] = { 0xc0, 0xaf };
	static const uint8_t surrogate[] = { 0xed, 0xa0, 0x80 };
	static const uint8_t out_of_range[] = { 0xf4, 0x90, 0x80, 0x80 };
	static const uint8_t incomplete[] = { 0xf0, 0x9f };

	CHECK_UNICODE(wcwidth((wchar_t)0x301) == 0, "combining width");
	CHECK_UNICODE(wcwidth((wchar_t)0x754c) == 2, "double width");
	term_test_feed(&t, mixed, sizeof(mixed) - 1);
	CHECK_UNICODE(t.cur_x == sizeof(mixed) - 1 && t.cells[0].codepoint == 'A' &&
		      t.cells[11].codepoint == '9', "ASCII and mixed alignment");

	term_test_reset(&t);
	term_test_feed(&t, accented, sizeof(accented));
	CHECK_UNICODE(t.cur_x == 1 && t.cells[0].codepoint == 'e' &&
		      t.cells[0].combining_count == 1 && t.cells[0].combining[0] == 0x301,
		      "combining mark attaches to base cell");

	term_test_reset(&t);
	term_test_feed(&t, wide, sizeof(wide));
	CHECK_UNICODE(t.cur_x == 2 && t.cells[0].codepoint == 0x754c &&
		      t.cells[0].width == 2 && t.cells[1].width == 0,
		      "double-width cell occupies two columns");

	term_test_reset(&t);
	for (unsigned int row = 0; row < t.rows; row++) {
		term_write_codepoint(&t, (uint32_t)('0' + row));
		term_newline(&t);
	}
	CHECK_UNICODE(t.cells[0].codepoint == '1' &&
		      t.cells[(t.rows - 1) * t.cols].codepoint == ' ',
		      "scroll preserves row order and clears the final row");

	term_test_reset(&t);
	t.cur_x = t.cols - 1;
	term_test_feed(&t, wide, sizeof(wide));
	CHECK_UNICODE(t.cur_y == 1 && t.cur_x == 2 && t.cells[t.cols].codepoint == 0x754c,
		      "double-width glyph wraps before final column");

	term_test_reset(&t);
	static const uint8_t lone_continuation[] = { 0x80 };
	term_test_feed(&t, lone_continuation, sizeof(lone_continuation));
	CHECK_UNICODE(t.cells[0].codepoint == 0xfffd, "lone continuation replaced");

	term_test_reset(&t);
	term_test_feed(&t, invalid_continuation, sizeof(invalid_continuation));
	CHECK_UNICODE(t.cur_x == 3 && t.cells[0].codepoint == 0xfffd &&
		      t.cells[1].codepoint == '(' && t.cells[2].codepoint == 0xfffd,
		      "invalid continuation reprocessed");

	term_test_reset(&t);
	term_test_feed(&t, overlong, sizeof(overlong));
	CHECK_UNICODE(t.cur_x == 2 && t.cells[0].codepoint == 0xfffd &&
		      t.cells[1].codepoint == 0xfffd, "invalid lead bytes replaced");

	term_test_reset(&t);
	term_test_feed(&t, surrogate, sizeof(surrogate));
	CHECK_UNICODE(t.cur_x == 1 && t.cells[0].codepoint == 0xfffd, "surrogate rejected");

	term_test_reset(&t);
	term_test_feed(&t, out_of_range, sizeof(out_of_range));
	CHECK_UNICODE(t.cur_x == 1 && t.cells[0].codepoint == 0xfffd, "out-of-range scalar rejected");

	term_test_reset(&t);
	term_test_feed(&t, incomplete, sizeof(incomplete));
	CHECK_UNICODE(t.cur_x == 0 && t.utf8_remaining == 2, "incomplete sequence remains pending");
	term_flush_utf8(&t);
	CHECK_UNICODE(t.cur_x == 1 && t.cells[0].codepoint == 0xfffd, "incomplete sequence flushed as replacement");

	term_test_reset(&t);
	term_write_codepoint(&t, 0x10ffff);
	uint32_t *shadow = calloc((size_t)t.cw * t.ch, sizeof(*shadow));
	CHECK_UNICODE(shadow != NULL, "raster buffer allocation");
	term_render(&t, shadow, false);
	bool visible = false;
	for (unsigned int y = 0; y < t.gh && !visible; y++) {
		for (unsigned int x = 0; x < t.gw; x++) {
			if (shadow[(size_t)y * t.cw + x] != ansi_pal[0]) {
				visible = true;
				break;
			}
		}
	}
	free(shadow);
	CHECK_UNICODE(visible, "missing glyph renders visible fallback");
	free(t.cells);
	font_destroy(&fonts);
#undef CHECK_UNICODE
	printf("TB330FU_TTY_UNICODE_TEST: PASS\n");
	return 0;
}

static int run_headless_test(void)
{
	struct font_state fonts;
	if (font_init(&fonts) < 0)
		return 1;
	struct term t;
	if (term_init_screen(&t, &fonts, 1920, 1200) < 0) {
		font_destroy(&fonts);
		return 1;
	}
	uint32_t *shadow = calloc((size_t)t.cw * t.ch, sizeof(*shadow));
	uint8_t *fb = calloc((size_t)1200 * 1920, 4);
	if (!shadow || !fb) {
		free(t.cells);
		free(shadow);
		free(fb);
		font_destroy(&fonts);
		return 1;
	}
	const char *msg = "\x1b[2J\x1b[H\x1b[1;32mtb330fu login:\x1b[0m ";
	for (const char *p = msg; *p; p++)
		term_put_byte(&t, (uint8_t)*p);
	term_render(&t, shadow, true);
	blit_rotated(fb, 1200 * 4, 1200, 1920, shadow, t.cw, 1);
	bool glyph_pixels = false;
	for (unsigned int y = 0; y < t.gh && !glyph_pixels; y++) {
		for (unsigned int x = 0; x < t.gw; x++) {
			if (shadow[(size_t)y * t.cw + x] != ansi_pal[0]) {
				glyph_pixels = true;
				break;
			}
		}
	}
	/* Verify solid block cursor covers top & bottom of cursor cell */
	bool block_cursor_ok = (shadow[(size_t)0 * t.cw + t.cur_x * t.gw] == 0xffffffffu) &&
			       (shadow[(size_t)(t.gh - 1) * t.cw + t.cur_x * t.gw] == 0xffffffffu);
	if (t.cells[0].codepoint != 't' || t.cur_x != 15 || t.cur_y != 0 || !glyph_pixels || !block_cursor_ok) {
		free(t.scrollback);
		free(t.cells);
		free(shadow);
		free(fb);
		font_destroy(&fonts);
		return 2;
	}

	/* Verify bounded scrollback retention, viewport pinning on new output, and return to live */
	for (unsigned int i = 0; i < t.rows + 10; i++) {
		char line[32];
		int len = snprintf(line, sizeof(line), "\nLINE_%03u", i);
		for (int j = 0; j < len; j++)
			term_put_byte(&t, (uint8_t)line[j]);
	}
	bool sb_ok = (t.sb_count >= 10);
	term_scroll_view(&t, 5);
	sb_ok = sb_ok && (t.view_offset == 5);
	const struct cell *pinned_top = term_visible_row(&t, 0);
	uint32_t pinned_cp = pinned_top ? pinned_top[0].codepoint : 0;
	unsigned int prev_off = t.view_offset;
	const char *extra = "\nMORE_OUTPUT";
	for (const char *p = extra; *p; p++)
		term_put_byte(&t, (uint8_t)*p);
	const struct cell *after_top = term_visible_row(&t, 0);
	sb_ok = sb_ok && (t.view_offset == prev_off + 1) && after_top && (after_top[0].codepoint == pinned_cp);
	term_scroll_view(&t, -(int)t.sb_count);
	sb_ok = sb_ok && (t.view_offset == 0);

	/* Verify 256-color, 24-bit RGB truecolor, reverse video, and ?1049h/?1049l alt screen */
	const char *color_seq = "\x1b[2J\x1b[H\x1b[38;5;196;48;2;10;20;30;7mX\x1b[0m";
	for (const char *p = color_seq; *p; p++)
		term_put_byte(&t, (uint8_t)*p);
	bool color_ok = (t.cells[0].codepoint == 'X') &&
			(t.cells[0].fg == 0xffff0000u) &&
			(t.cells[0].bg == 0xff0a141eu) &&
			((t.cells[0].attrs & ATTR_REVERSE) != 0);
	const char *alt_enter = "\x1b[?1049hALT";
	for (const char *p = alt_enter; *p; p++)
		term_put_byte(&t, (uint8_t)*p);
	color_ok = color_ok && t.in_alt_screen && (t.cells[0].codepoint == 'A');
	const char *alt_exit = "\x1b[?1049l";
	for (const char *p = alt_exit; *p; p++)
		term_put_byte(&t, (uint8_t)*p);
	color_ok = color_ok && !t.in_alt_screen && (t.cells[0].codepoint == 'X');

	if (!sb_ok || !color_ok) {
		free(t.alt_cells);
		free(t.scrollback);
		free(t.cells);
		free(shadow);
		free(fb);
		font_destroy(&fonts);
		return 3;
	}

	free(t.alt_cells);
	free(t.scrollback);
	free(t.cells);
	free(shadow);
	free(fb);
	font_destroy(&fonts);
	printf("TB330FU_TTY_HEADLESS_TEST: PASS (%ux%u cells)\n", t.cols, t.rows);
	return 0;
}

#define KBD_FRAME_MAGIC 0x4bu /* 'K' */
#define KBD_FRAME_MAX 250u

static int setup_input_sock(const char *sock_path)
{
	if (!sock_path || !*sock_path || strlen(sock_path) >= sizeof(((struct sockaddr_un *)0)->sun_path))
		return -1;

	char dir[256];
	snprintf(dir, sizeof(dir), "%s", sock_path);
	char *slash = strrchr(dir, '/');
	if (slash && slash != dir) {
		*slash = '\0';
		(void)mkdir(dir, 0750);
		if (geteuid() == 0) {
			(void)chown(dir, 0, 998);
			(void)chmod(dir, 0750);
		}
	}

	(void)unlink(sock_path);
	int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
	if (fd < 0)
		return -1;

	struct sockaddr_un addr;
	memset(&addr, 0, sizeof(addr));
	addr.sun_family = AF_UNIX;
	snprintf(addr.sun_path, sizeof(addr.sun_path), "%s", sock_path);
	if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0 || listen(fd, 4) < 0) {
		close(fd);
		return -1;
	}
	if (geteuid() == 0)
		(void)chown(sock_path, 0, 998);
	(void)chmod(sock_path, 0660);
	return fd;
}

static int accept_input_client(int srv_fd)
{
	int cfd = accept4(srv_fd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC);
	if (cfd < 0)
		return -1;
	struct ucred cred;
	socklen_t clen = sizeof(cred);
	if (getsockopt(cfd, SOL_SOCKET, SO_PEERCRED, &cred, &clen) < 0) {
		close(cfd);
		return -1;
	}
	uid_t self_uid = geteuid();
	bool ok = (cred.uid == self_uid || cred.uid == 0 || cred.uid == 1000 || cred.uid == 1001);
	if (!ok) {
		fprintf(stderr, "tb330fu-tty: rejected unauthorized input client uid=%u\n", cred.uid);
		close(cfd);
		return -1;
	}
	return cfd;
}

static bool handle_remote_scroll_seq(struct term *t, const uint8_t *buf, size_t len)
{
	if (!t || len == 0)
		return false;
	int page = (int)(t->rows > 2 ? t->rows - 2 : t->rows);
	if (len == 6 && memcmp(buf, "\x1b[5;2~", 6) == 0) {
		term_scroll_view(t, page);
		return true;
	}
	if (len == 6 && memcmp(buf, "\x1b[6;2~", 6) == 0) {
		term_scroll_view(t, -page);
		return true;
	}
	if (t->view_offset > 0) {
		if (len == 4 && memcmp(buf, "\x1b[5~", 4) == 0) {
			term_scroll_view(t, page);
			return true;
		}
		if (len == 4 && memcmp(buf, "\x1b[6~", 4) == 0) {
			term_scroll_view(t, -page);
			return true;
		}
		if (len == 3 && memcmp(buf, "\x1b[A", 3) == 0) {
			term_scroll_view(t, 1);
			return true;
		}
		if (len == 3 && memcmp(buf, "\x1b[B", 3) == 0) {
			term_scroll_view(t, -1);
			return true;
		}
		if ((len == 1 && (buf[0] == 'q' || buf[0] == 'Q' || buf[0] == 0x1b)) ||
		    (len == 3 && memcmp(buf, "\x1b[F", 3) == 0)) {
			t->view_offset = 0;
			t->dirty = true;
			return true;
		}
		t->view_offset = 0;
		t->dirty = true;
	}
	return false;
}

static void read_input_client(int *cli_fd, uint8_t *rx, size_t *rxlen, struct term *t, int pty_fd)
{
	for (;;) {
		if (*rxlen >= 512) {
			close(*cli_fd);
			*cli_fd = -1;
			*rxlen = 0;
			return;
		}
		ssize_t n = read(*cli_fd, rx + *rxlen, 512 - *rxlen);
		if (n < 0) {
			if (errno == EAGAIN || errno == EWOULDBLOCK)
				break;
			close(*cli_fd);
			*cli_fd = -1;
			*rxlen = 0;
			return;
		}
		if (n == 0) {
			close(*cli_fd);
			*cli_fd = -1;
			*rxlen = 0;
			return;
		}
		*rxlen += (size_t)n;
		while (*rxlen >= 2) {
			if (rx[0] != KBD_FRAME_MAGIC || rx[1] == 0 || rx[1] > KBD_FRAME_MAX) {
				fprintf(stderr, "tb330fu-tty: rejected malformed input frame (magic=0x%02x len=%u)\n",
					rx[0], rx[1]);
				close(*cli_fd);
				*cli_fd = -1;
				*rxlen = 0;
				return;
			}
			size_t flen = 2u + (size_t)rx[1];
			if (*rxlen < flen)
				break;
			if (!handle_remote_scroll_seq(t, rx + 2, rx[1]))
				(void)write(pty_fd, rx + 2, rx[1]);
			memmove(rx, rx + flen, *rxlen - flen);
			*rxlen -= flen;
		}
	}
}

static int run_pty_sock_test(const char *sock_path, const char *dump_path)
{
	struct font_state fonts;
	if (font_init(&fonts) < 0)
		return 1;
	struct term t;
	if (term_init_screen(&t, &fonts, 1920, 1200) < 0) {
		font_destroy(&fonts);
		return 1;
	}

	int srv_fd = setup_input_sock(sock_path);
	if (srv_fd < 0) {
		perror("setup_input_sock");
		free(t.cells);
		font_destroy(&fonts);
		return 1;
	}
	pid_t child = -1;
	int pty_fd = spawn_pty_cmd(t.cols, t.rows, "/bin/sh", &child);
	if (pty_fd < 0) {
		perror("spawn_pty_cmd");
		close(srv_fd);
		free(t.cells);
		font_destroy(&fonts);
		return 1;
	}

	int cli_fd = -1;
	uint8_t rx[512];
	size_t rxlen = 0;
	time_t start = time(NULL);
	while (time(NULL) - start < 10) {
		struct pollfd pfds[3];
		nfds_t nfds = 0;
		pfds[nfds++] = (struct pollfd){ .fd = pty_fd, .events = POLLIN };
		pfds[nfds++] = (struct pollfd){ .fd = srv_fd, .events = POLLIN };
		if (cli_fd >= 0)
			pfds[nfds++] = (struct pollfd){ .fd = cli_fd, .events = POLLIN };
		(void)poll(pfds, nfds, 50);

		if (pfds[0].revents & POLLIN) {
			char buf[2048];
			ssize_t n;
			while ((n = read(pty_fd, buf, sizeof(buf))) > 0) {
				for (ssize_t i = 0; i < n; i++)
					term_put_byte(&t, (uint8_t)buf[i]);
			}
		}
		if (pfds[1].revents & POLLIN) {
			int nfd = accept_input_client(srv_fd);
			if (nfd >= 0) {
				if (cli_fd >= 0)
					close(cli_fd);
				cli_fd = nfd;
				rxlen = 0;
			}
		}
		if (nfds == 3 && (pfds[2].revents & (POLLIN | POLLHUP | POLLERR)))
			read_input_client(&cli_fd, rx, &rxlen, &t, pty_fd);
		if (pfds[0].revents & (POLLHUP | POLLERR))
			break;
	}
	term_flush_utf8(&t);

	if (dump_path) {
		FILE *fp = fopen(dump_path, "w");
		if (!fp)
			perror("fopen dump");
		else {
			term_dump(fp, &t);
			fclose(fp);
		}
	}
	if (child > 0) {
		(void)kill(-child, SIGTERM);
		int st = 0;
		bool reaped = false;
		for (unsigned int attempt = 0; attempt < 20; attempt++) {
			pid_t result = waitpid(child, &st, WNOHANG);
			if (result == child || (result < 0 && errno != EINTR)) {
				reaped = true;
				break;
			}
			usleep(10000);
		}
		if (!reaped) {
			(void)kill(-child, SIGKILL);
			while (waitpid(child, &st, 0) < 0 && errno == EINTR)
				;
		}
	}
	if (cli_fd >= 0)
		close(cli_fd);
	close(pty_fd);
	close(srv_fd);
	(void)unlink(sock_path);
	free(t.cells);
	font_destroy(&fonts);
	return 0;
}

static int64_t monotonic_ms(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (int64_t)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

int main(int argc, char **argv)
{
	if (!setlocale(LC_CTYPE, "C.UTF-8") &&
	    (!setlocale(LC_CTYPE, "") || MB_CUR_MAX < 4)) {
		fprintf(stderr, "tb330fu-tty: a UTF-8 LC_CTYPE locale is required\n");
		return 1;
	}
	const char *drm_dev = "/dev/dri/card0";
	const char *input_sock = "/run/tb330fu-tty/input.sock";
	const char *test_sock = NULL;
	const char *dump_path = NULL;
	unsigned int rotate = 1;
	bool cursor_steady = false;
	for (int i = 1; i < argc; i++) {
		if (strcmp(argv[i], "--headless-test") == 0)
			return run_headless_test();
		if (strcmp(argv[i], "--unicode-test") == 0)
			return run_unicode_test();
		if (strncmp(argv[i], "--test-pty-sock=", 16) == 0)
			test_sock = argv[i] + 16;
		if (strncmp(argv[i], "--dump=", 7) == 0)
			dump_path = argv[i] + 7;
		if (strncmp(argv[i], "--drm=", 6) == 0)
			drm_dev = argv[i] + 6;
		if (strncmp(argv[i], "--input-sock=", 13) == 0)
			input_sock = argv[i] + 13;
		if (strncmp(argv[i], "--rotate=", 9) == 0)
			rotate = (unsigned int)atoi(argv[i] + 9) & 3u;
		if (strcmp(argv[i], "--cursor-steady") == 0)
			cursor_steady = true;
	}
	if (test_sock)
		return run_pty_sock_test(test_sock, dump_path);

#ifndef HAVE_DRM
	fprintf(stderr, "Built without DRM support\n");
	return 1;
#else
	uint32_t fb_w = 0, fb_h = 0, fb_pitch = 0, fb_id = 0;
	uint8_t *fb_map = NULL;
	size_t fb_map_size = 0;
	int drm_fd = setup_drm(drm_dev, &fb_w, &fb_h, &fb_pitch, &fb_id, &fb_map, &fb_map_size);
	if (drm_fd < 0) {
		perror("setup_drm");
		return 1;
	}

	unsigned int cw = (rotate & 1u) ? fb_h : fb_w;
	unsigned int ch = (rotate & 1u) ? fb_w : fb_h;
	struct font_state fonts;
	if (font_init(&fonts) < 0) {
		munmap(fb_map, fb_map_size);
		close(drm_fd);
		return 1;
	}
	struct term t;
	if (term_init_screen(&t, &fonts, cw, ch) < 0) {
		font_destroy(&fonts);
		munmap(fb_map, fb_map_size);
		close(drm_fd);
		return 1;
	}
	uint32_t *shadow = calloc((size_t)cw * ch, sizeof(uint32_t));
	struct cell *prev_cells = calloc((size_t)t.cols * t.rows, sizeof(*t.cells));
	if (!shadow || !prev_cells) {
		free(prev_cells);
		free(shadow);
		free(t.cells);
		font_destroy(&fonts);
		munmap(fb_map, fb_map_size);
		close(drm_fd);
		return 1;
	}

	struct kbd_state ks;
	memset(&ks, 0, sizeof(ks));
	kbd_scan(&ks);

	pid_t child = -1;
	int pty_fd = spawn_login(t.cols, t.rows, &child);
	if (pty_fd < 0) {
		perror("spawn_login");
		return 1;
	}
	int srv_fd = setup_input_sock(input_sock);
	if (srv_fd < 0)
		perror("setup_input_sock (continuing without remote socket)");
	int cli_fd = -1;
	uint8_t rx[512];
	size_t rxlen = 0;

	const int64_t CURSOR_BLINK_MS = 500;
	const int64_t KBD_SCAN_MS = 2000;
	int64_t last_scan_ms = monotonic_ms();
	int64_t last_blink_ms = last_scan_ms;
	bool cursor_on = true;
	bool prev_cursor_on = true;
	bool rendered_once = false;
	unsigned int prev_cur_x = t.cur_x;
	unsigned int prev_cur_y = t.cur_y;
	t.dirty = true;
	for (;;) {
		int st = 0;
		while (waitpid(-1, &st, WNOHANG) > 0)
			;

		struct pollfd pfds[2 + MAX_KBD];
		nfds_t nfds = 0;
		pfds[nfds++] = (struct pollfd){ .fd = pty_fd, .events = POLLIN };
		int srv_idx = -1, cli_idx = -1;
		if (srv_fd >= 0) {
			srv_idx = (int)nfds;
			pfds[nfds++] = (struct pollfd){ .fd = srv_fd, .events = POLLIN };
		}
		if (cli_fd >= 0) {
			cli_idx = (int)nfds;
			pfds[nfds++] = (struct pollfd){ .fd = cli_fd, .events = POLLIN };
		}
		int kbd_base = (int)nfds;
		for (int i = 0; i < ks.nfds && nfds < (nfds_t)(2 + MAX_KBD); i++)
			pfds[nfds++] = (struct pollfd){ .fd = ks.fds[i], .events = POLLIN };

		int64_t now_ms = monotonic_ms();
		int64_t next_scan_in = KBD_SCAN_MS - (now_ms - last_scan_ms);
		if (next_scan_in < 0)
			next_scan_in = 0;
		int64_t timeout_ms = next_scan_in;
		if (!cursor_steady) {
			int64_t next_blink_in = CURSOR_BLINK_MS - (now_ms - last_blink_ms);
			if (next_blink_in < 0)
				next_blink_in = 0;
			if (next_blink_in < timeout_ms)
				timeout_ms = next_blink_in;
		}
		(void)poll(pfds, nfds, (int)timeout_ms);

		bool activity = false;
		if (pfds[0].revents & POLLIN) {
			char buf[2048];
			ssize_t n;
			while ((n = read(pty_fd, buf, sizeof(buf))) > 0) {
				for (ssize_t i = 0; i < n; i++)
					term_put_byte(&t, (uint8_t)buf[i]);
				activity = true;
			}
		}
		if (srv_idx >= 0 && (pfds[srv_idx].revents & POLLIN)) {
			int nfd = accept_input_client(srv_fd);
			if (nfd >= 0) {
				if (cli_fd >= 0)
					close(cli_fd);
				cli_fd = nfd;
				rxlen = 0;
			}
		}
		if (cli_idx >= 0 && (pfds[cli_idx].revents & (POLLIN | POLLHUP | POLLERR))) {
			read_input_client(&cli_fd, rx, &rxlen, &t, pty_fd);
			activity = true;
		}
		if (pfds[0].revents & (POLLHUP | POLLERR)) {
			(void)waitpid(child, &st, WNOHANG);
			term_flush_utf8(&t);
			close(pty_fd);
			for (unsigned int r = 0; r < t.rows; r++)
				term_clear_row(&t, r);
			t.cur_x = 0;
			t.cur_y = 0;
			t.sb_count = 0;
			t.sb_head = 0;
			t.view_offset = 0;
			t.utf8_remaining = 0;
			t.esc_state = 0;
			t.dirty = true;
			activity = true;
			pty_fd = spawn_login(t.cols, t.rows, &child);
			if (pty_fd < 0)
				break;
		}
		for (int i = 0; i < ks.nfds && (kbd_base + i) < (int)nfds; i++) {
			if (pfds[kbd_base + i].revents & POLLIN) {
				struct input_event ev;
				while (read(ks.fds[i], &ev, sizeof(ev)) == (ssize_t)sizeof(ev)) {
					kbd_handle_event(&ks, &ev, &t, pty_fd);
					activity = true;
				}
			}
		}

		now_ms = monotonic_ms();
		if (now_ms - last_scan_ms >= KBD_SCAN_MS) {
			kbd_scan(&ks);
			last_scan_ms = now_ms;
		}
		if (activity || t.cur_x != prev_cur_x || t.cur_y != prev_cur_y) {
			if (!cursor_on)
				t.dirty = true;
			cursor_on = true;
			last_blink_ms = now_ms;
		} else if (!cursor_steady && now_ms - last_blink_ms >= CURSOR_BLINK_MS) {
			cursor_on = !cursor_on;
			last_blink_ms = now_ms;
			t.dirty = true;
		}

		bool cursor_visible = cursor_on && (t.view_offset == 0) && !t.cursor_hidden;
		if (t.dirty || !rendered_once || cursor_visible != prev_cursor_on ||
		    t.cur_x != prev_cur_x || t.cur_y != prev_cur_y) {
			unsigned int min_row = t.rows;
			unsigned int max_row = 0;
			bool cursor_changed = (!rendered_once || cursor_visible != prev_cursor_on ||
					       t.cur_x != prev_cur_x || t.cur_y != prev_cur_y);
			for (unsigned int r = 0; r < t.rows; r++) {
				const struct cell *vrow = term_visible_row(&t, r);
				bool row_dirty = !rendered_once || !vrow ||
					memcmp(vrow, &prev_cells[r * t.cols],
					       t.cols * sizeof(struct cell)) != 0 ||
					(cursor_changed && (r == prev_cur_y || r == t.cur_y));
				if (row_dirty) {
					if (r < min_row)
						min_row = r;
					if (r > max_row)
						max_row = r;
				}
			}
			if (!rendered_once) {
				term_render(&t, shadow, cursor_visible);
				for (unsigned int r = 0; r < t.rows; r++) {
					const struct cell *vrow = term_visible_row(&t, r);
					if (vrow)
						memcpy(&prev_cells[r * t.cols], vrow, t.cols * sizeof(struct cell));
				}
				blit_rotated(fb_map, fb_pitch, fb_w, fb_h, shadow, cw, rotate);
				struct drm_mode_fb_dirty_cmd dirty = { .fb_id = fb_id };
				(void)ioctl(drm_fd, DRM_IOCTL_MODE_DIRTYFB, &dirty);
				rendered_once = true;
			} else if (min_row <= max_row) {
				for (unsigned int r = min_row; r <= max_row; r++) {
					const struct cell *vrow = term_visible_row(&t, r);
					bool row_dirty = !vrow ||
						memcmp(vrow, &prev_cells[r * t.cols],
						       t.cols * sizeof(struct cell)) != 0 ||
						(cursor_changed && (r == prev_cur_y || r == t.cur_y));
					if (row_dirty) {
						term_render_rows(&t, shadow, cursor_visible, r, r);
						if (vrow)
							memcpy(&prev_cells[r * t.cols], vrow,
							       t.cols * sizeof(struct cell));
					}
				}
				unsigned int ry = min_row * t.gh;
				unsigned int rh = (max_row - min_row + 1) * t.gh;
				unsigned int fx = 0, fy = 0, fw = fb_w, fh = fb_h;
				blit_rotated_rect(fb_map, fb_pitch, fb_w, fb_h, shadow, cw, ch, rotate,
						  ry, rh, &fx, &fy, &fw, &fh);
				struct drm_clip_rect clip = {
					.x1 = (uint16_t)fx,
					.y1 = (uint16_t)fy,
					.x2 = (uint16_t)(fx + fw),
					.y2 = (uint16_t)(fy + fh),
				};
				struct drm_mode_fb_dirty_cmd dirty = {
					.fb_id = fb_id,
					.clips_ptr = (uint64_t)(uintptr_t)&clip,
					.num_clips = 1,
				};
				if (ioctl(drm_fd, DRM_IOCTL_MODE_DIRTYFB, &dirty) < 0) {
					struct drm_mode_fb_dirty_cmd full_dirty = { .fb_id = fb_id };
					(void)ioctl(drm_fd, DRM_IOCTL_MODE_DIRTYFB, &full_dirty);
				}
			}
			prev_cur_x = t.cur_x;
			prev_cur_y = t.cur_y;
			prev_cursor_on = cursor_visible;
			t.dirty = false;
		}
	}
	free(prev_cells);
	free(t.alt_cells);
	free(t.scrollback);
	free(t.cells);
	free(shadow);
	font_destroy(&fonts);
	munmap(fb_map, fb_map_size);
	close(drm_fd);
	return 0;
#endif
}
