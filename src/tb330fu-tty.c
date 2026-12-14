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
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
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

#ifdef HAVE_DRM
#include <drm/drm.h>
#include <drm/drm_mode.h>
#endif

#include "../kernel-modules/console/fonts.h"

#define MAX_KBD 8

static const uint32_t ansi_pal[16] = {
	0xff000000u, 0xffcc3333u, 0xff44bb55u, 0xffddaa33u,
	0xff4488eeu, 0xffbb55ccu, 0xff44bbbbu, 0xffd8d8d8u,
	0xff666666u, 0xffff5555u, 0xff66ee77u, 0xffffdd55u,
	0xff66aaffu, 0xffee77ffu, 0xff66eeeeu, 0xffffffffu,
};

struct cell {
	uint8_t ch;
	uint8_t fg;
	uint8_t bg;
};

struct term {
	unsigned int cw, ch;
	unsigned int gw, gh;
	unsigned int cols, rows;
	unsigned int cur_x, cur_y;
	uint8_t cur_fg, cur_bg;
	bool bold;
	int esc_state; /* 0=normal, 1=ESC, 2=CSI */
	char csi[64];
	size_t csi_len;
	struct cell *cells;
	const unsigned char *font;
	bool dirty;
};

static void term_clear_row(struct term *t, unsigned int r)
{
	for (unsigned int c = 0; c < t->cols; c++) {
		t->cells[r * t->cols + c].ch = ' ';
		t->cells[r * t->cols + c].fg = t->cur_fg;
		t->cells[r * t->cols + c].bg = t->cur_bg;
	}
}

static void term_scroll(struct term *t)
{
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

static void term_apply_sgr(struct term *t, const char *s)
{
	if (!*s) {
		t->cur_fg = 7;
		t->cur_bg = 0;
		t->bold = false;
		return;
	}
	char buf[64];
	snprintf(buf, sizeof(buf), "%s", s);
	char *p = buf;
	while (p) {
		char *sep = strchr(p, ';');
		if (sep)
			*sep++ = '\0';
		int v = atoi(p);
		if (v == 0) {
			t->cur_fg = 7;
			t->cur_bg = 0;
			t->bold = false;
		} else if (v == 1) {
			t->bold = true;
		} else if (v == 22) {
			t->bold = false;
		} else if (v >= 30 && v <= 37) {
			t->cur_fg = (uint8_t)((v - 30) + (t->bold ? 8 : 0));
		} else if (v == 39) {
			t->cur_fg = 7;
		} else if (v >= 40 && v <= 47) {
			t->cur_bg = (uint8_t)(v - 40);
		} else if (v == 49) {
			t->cur_bg = 0;
		} else if (v >= 90 && v <= 97) {
			t->cur_fg = (uint8_t)(v - 90 + 8);
		} else if (v >= 100 && v <= 107) {
			t->cur_bg = (uint8_t)(v - 100 + 8);
		}
		p = sep;
	}
}

static void term_csi(struct term *t, char final)
{
	t->csi[t->csi_len] = '\0';
	const char *arg = t->csi;
	if (*arg == '?') {
		/* Ignore DEC private modes cleanly */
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
			for (unsigned int c = 0; c <= t->cur_x && c < t->cols; c++)
				t->cells[t->cur_y * t->cols + c] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
		} else if (p1 == 0) {
			for (unsigned int c = t->cur_x; c < t->cols; c++)
				t->cells[t->cur_y * t->cols + c] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
			for (unsigned int r = t->cur_y + 1; r < t->rows; r++)
				term_clear_row(t, r);
		}
		break;
	case 'K':
		if (p1 == 0) {
			for (unsigned int c = t->cur_x; c < t->cols; c++)
				t->cells[t->cur_y * t->cols + c] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
		} else if (p1 == 1) {
			for (unsigned int c = 0; c <= t->cur_x && c < t->cols; c++)
				t->cells[t->cur_y * t->cols + c] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
		} else if (p1 == 2) {
			term_clear_row(t, t->cur_y);
		}
		break;
	case 'X': {
		unsigned int n = (p1 > 0) ? (unsigned int)p1 : 1u;
		for (unsigned int i = 0; i < n && (t->cur_x + i) < t->cols; i++)
			t->cells[t->cur_y * t->cols + t->cur_x + i] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
		break;
	}
	case 'P': {
		unsigned int n = (p1 > 0) ? (unsigned int)p1 : 1u;
		unsigned int row_off = t->cur_y * t->cols;
		if (t->cur_x + n < t->cols) {
			memmove(&t->cells[row_off + t->cur_x],
				&t->cells[row_off + t->cur_x + n],
				(t->cols - t->cur_x - n) * sizeof(struct cell));
		}
		unsigned int clr_from = (t->cols > n) ? (t->cols - n) : t->cur_x;
		if (clr_from < t->cur_x)
			clr_from = t->cur_x;
		for (unsigned int c = clr_from; c < t->cols; c++)
			t->cells[row_off + c] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
		break;
	}
	case '@': {
		unsigned int n = (p1 > 0) ? (unsigned int)p1 : 1u;
		unsigned int row_off = t->cur_y * t->cols;
		if (t->cur_x + n < t->cols) {
			memmove(&t->cells[row_off + t->cur_x + n],
				&t->cells[row_off + t->cur_x],
				(t->cols - t->cur_x - n) * sizeof(struct cell));
		}
		for (unsigned int i = 0; i < n && (t->cur_x + i) < t->cols; i++)
			t->cells[row_off + t->cur_x + i] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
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

static void term_putc(struct term *t, uint8_t ch)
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
			t->cur_fg = 7;
			t->cur_bg = 0;
			t->bold = false;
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
		if (t->cur_x > 0)
			t->cur_x--;
		return;
	}
	if (ch == '\t') {
		unsigned int next = (t->cur_x + 8u) & ~7u;
		while (t->cur_x < next && t->cur_x < t->cols) {
			t->cells[t->cur_y * t->cols + t->cur_x++] = (struct cell){ ' ', t->cur_fg, t->cur_bg };
		}
		return;
	}
	if (ch < 0x20)
		return;
	if (t->cur_x >= t->cols)
		term_newline(t);
	t->cells[t->cur_y * t->cols + t->cur_x++] = (struct cell){ ch, t->cur_fg, t->cur_bg };
}

static void term_render(const struct term *t, uint32_t *shadow, bool cursor_on)
{
	memset(shadow, 0, (size_t)t->cw * t->ch * 4);
	for (unsigned int r = 0; r < t->rows; r++) {
		for (unsigned int c = 0; c < t->cols; c++) {
			struct cell cell = t->cells[r * t->cols + c];
			uint32_t fg = ansi_pal[cell.fg & 15];
			uint32_t bg = ansi_pal[cell.bg & 15];
			const unsigned char *g = t->font + (size_t)cell.ch * 2 * t->gh;
			for (unsigned int y = 0; y < t->gh; y++) {
				unsigned int bits = ((unsigned int)g[2 * y] << 8) | g[2 * y + 1];
				uint32_t *dst = shadow + (size_t)(r * t->gh + y) * t->cw + c * t->gw;
				for (unsigned int x = 0; x < t->gw; x++)
					dst[x] = (bits & (0x8000u >> x)) ? fg : bg;
			}
		}
	}
	if (cursor_on && t->cur_y < t->rows && t->cur_x < t->cols) {
		for (unsigned int y = t->gh - 4; y < t->gh; y++) {
			uint32_t *dst = shadow + (size_t)(t->cur_y * t->gh + y) * t->cw + t->cur_x * t->gw;
			for (unsigned int x = 0; x < t->gw; x++)
				dst[x] = 0xffffffffu;
		}
	}
}

static void blit_rotated(uint8_t *fb_map, uint32_t fb_pitch, unsigned int fb_w, unsigned int fb_h,
			 const uint32_t *shadow, unsigned int cw, unsigned int rotate)
{
	if (rotate == 0) {
		for (unsigned int y = 0; y < fb_h; y++)
			memcpy(fb_map + (size_t)y * fb_pitch, shadow + (size_t)y * cw, (size_t)fb_w * 4);
		return;
	}
	for (unsigned int y = 0; y < fb_h; y++) {
		uint32_t *dst = (uint32_t *)(fb_map + (size_t)y * fb_pitch);
		if (rotate == 1) {
			/* 90 deg clockwise: fb(x, y) = console(y, ch - 1 - x) */
			unsigned int ch = fb_w;
			for (unsigned int x = 0; x < fb_w; x++)
				dst[x] = shadow[(size_t)(ch - 1 - x) * cw + y];
		} else if (rotate == 2) {
			for (unsigned int x = 0; x < fb_w; x++)
				dst[x] = shadow[(size_t)(fb_h - 1 - y) * cw + (fb_w - 1 - x)];
		} else {
			for (unsigned int x = 0; x < fb_w; x++)
				dst[x] = shadow[(size_t)x * cw + (cw - 1 - y)];
		}
	}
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

static void kbd_handle_event(struct kbd_state *ks, const struct input_event *ev, int pty_fd)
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
		setenv("TERM", "linux", 1);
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

static int run_headless_test(void)
{
	struct term t = {
		.cw = 1920, .ch = 1200, .gw = 16, .gh = 32,
		.cols = 1920 / 16, .rows = 1200 / 32,
		.cur_fg = 7, .cur_bg = 0, .font = font_ter16x32,
	};
	t.cells = calloc(t.cols * t.rows, sizeof(struct cell));
	uint32_t *shadow = calloc((size_t)t.cw * t.ch, sizeof(uint32_t));
	uint8_t *fb = calloc((size_t)1200 * 1920, 4);
	if (!t.cells || !shadow || !fb)
		return 1;
	for (unsigned int r = 0; r < t.rows; r++)
		term_clear_row(&t, r);
	const char *msg = "\x1b[2J\x1b[H\x1b[1;32mtb330fu login:\x1b[0m ";
	for (const char *p = msg; *p; p++)
		term_putc(&t, (uint8_t)*p);
	term_render(&t, shadow, true);
	blit_rotated(fb, 1200 * 4, 1200, 1920, shadow, t.cw, 1);
	if (t.cells[0].ch != 't' || t.cur_x != 15 || t.cur_y != 0)
		return 2;
	free(t.cells);
	free(shadow);
	free(fb);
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
			(void)chown(dir, 0, 1000);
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
		(void)chown(sock_path, 0, 1000);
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
	bool ok = (cred.uid == self_uid || cred.uid == 0 || cred.uid == 1000);
	if (!ok) {
		fprintf(stderr, "tb330fu-tty: rejected unauthorized input client uid=%u\n", cred.uid);
		close(cfd);
		return -1;
	}
	return cfd;
}

static void read_input_client(int *cli_fd, uint8_t *rx, size_t *rxlen, int pty_fd)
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
			(void)write(pty_fd, rx + 2, rx[1]);
			memmove(rx, rx + flen, *rxlen - flen);
			*rxlen -= flen;
		}
	}
}

static int run_pty_sock_test(const char *sock_path, const char *dump_path)
{
	struct term t = {
		.cw = 1920, .ch = 1200, .gw = 16, .gh = 32,
		.cols = 120, .rows = 37,
		.cur_fg = 7, .cur_bg = 0, .font = font_ter16x32,
	};
	t.cells = calloc(t.cols * t.rows, sizeof(struct cell));
	if (!t.cells)
		return 1;
	for (unsigned int r = 0; r < t.rows; r++)
		term_clear_row(&t, r);

	int srv_fd = setup_input_sock(sock_path);
	if (srv_fd < 0) {
		perror("setup_input_sock");
		return 1;
	}
	pid_t child = -1;
	int pty_fd = spawn_pty_cmd(t.cols, t.rows, "/bin/sh", &child);
	if (pty_fd < 0) {
		perror("spawn_pty_cmd");
		close(srv_fd);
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
					term_putc(&t, (uint8_t)buf[i]);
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
			read_input_client(&cli_fd, rx, &rxlen, pty_fd);
		if (pfds[0].revents & (POLLHUP | POLLERR))
			break;
	}

	if (dump_path) {
		FILE *fp = fopen(dump_path, "w");
		if (fp) {
			for (unsigned int r = 0; r < t.rows; r++) {
				for (unsigned int c = 0; c < t.cols; c++)
					fputc(t.cells[r * t.cols + c].ch, fp);
				fputc('\n', fp);
			}
			fclose(fp);
		}
	}
	int st = 0;
	(void)waitpid(child, &st, WNOHANG);
	if (cli_fd >= 0)
		close(cli_fd);
	close(pty_fd);
	close(srv_fd);
	(void)unlink(sock_path);
	free(t.cells);
	return 0;
}

int main(int argc, char **argv)
{
	const char *drm_dev = "/dev/dri/card0";
	const char *input_sock = "/run/tb330fu-tty/input.sock";
	const char *test_sock = NULL;
	const char *dump_path = NULL;
	unsigned int rotate = 1;
	for (int i = 1; i < argc; i++) {
		if (strcmp(argv[i], "--headless-test") == 0)
			return run_headless_test();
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
	struct term t = {
		.cw = cw, .ch = ch, .gw = 16, .gh = 32,
		.cols = cw / 16, .rows = ch / 32,
		.cur_fg = 7, .cur_bg = 0, .font = font_ter16x32,
	};
	t.cells = calloc(t.cols * t.rows, sizeof(struct cell));
	uint32_t *shadow = calloc((size_t)cw * ch, sizeof(uint32_t));
	for (unsigned int r = 0; r < t.rows; r++)
		term_clear_row(&t, r);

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

	time_t last_scan = time(NULL);
	bool cursor_on = true;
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
		(void)poll(pfds, nfds, 200);

		if (pfds[0].revents & POLLIN) {
			char buf[2048];
			ssize_t n;
			while ((n = read(pty_fd, buf, sizeof(buf))) > 0) {
				for (ssize_t i = 0; i < n; i++)
					term_putc(&t, (uint8_t)buf[i]);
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
		if (cli_idx >= 0 && (pfds[cli_idx].revents & (POLLIN | POLLHUP | POLLERR)))
			read_input_client(&cli_fd, rx, &rxlen, pty_fd);
		if (pfds[0].revents & (POLLHUP | POLLERR)) {
			(void)waitpid(child, &st, WNOHANG);
			close(pty_fd);
			for (unsigned int r = 0; r < t.rows; r++)
				term_clear_row(&t, r);
			t.cur_x = 0;
			t.cur_y = 0;
			t.dirty = true;
			pty_fd = spawn_login(t.cols, t.rows, &child);
			if (pty_fd < 0)
				break;
		}
		for (int i = 0; i < ks.nfds && (kbd_base + i) < (int)nfds; i++) {
			if (pfds[kbd_base + i].revents & POLLIN) {
				struct input_event ev;
				while (read(ks.fds[i], &ev, sizeof(ev)) == (ssize_t)sizeof(ev))
					kbd_handle_event(&ks, &ev, pty_fd);
			}
		}

		time_t now = time(NULL);
		if (now - last_scan >= 2) {
			kbd_scan(&ks);
			last_scan = now;
			cursor_on = !cursor_on;
			t.dirty = true;
		}
		if (t.dirty) {
			term_render(&t, shadow, cursor_on);
			blit_rotated(fb_map, fb_pitch, fb_w, fb_h, shadow, cw, rotate);
			struct drm_mode_fb_dirty_cmd dirty = { .fb_id = fb_id };
			(void)ioctl(drm_fd, DRM_IOCTL_MODE_DIRTYFB, &dirty);
			t.dirty = false;
		}
	}
	munmap(fb_map, fb_map_size);
	close(drm_fd);
	return 0;
#endif
}
