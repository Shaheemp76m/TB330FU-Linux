// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * tb330fu-uinput-server: Tablet-side virtual keyboard bridge over authenticated SSH.
 * Reads fixed 8-byte binary event frames from stdin and injects EV_KEY events
 * into /dev/uinput so Wayland/Hyprland sees a normal physical keyboard.
 *
 * Frame format (8 bytes, little-endian):
 *   [0] magic: 'E' (0x45) for EV_KEY event, 'R' (0x52) for release-all
 *   [1] type:  1 (EV_KEY) for 'E', 0 for 'R'
 *   [2..3] code: u16 keycode (1..248 for 'E', 0 for 'R')
 *   [4..7] value: i32 (0=release, 1=press, 2=repeat for 'E', 0 for 'R')
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

#define KVM_MAGIC_EVENT   0x45u /* 'E' */
#define KVM_MAGIC_RELEASE 0x52u /* 'R' */
#define KVM_MAX_KEYCODE   248u
#define KVM_BTN_FIRST     0x110u /* BTN_LEFT */
#define KVM_BTN_LAST      0x117u /* BTN_TASK */
#define KVM_HELD_MAX      (KVM_BTN_LAST + 1u)

static volatile sig_atomic_t g_stop = 0;

static void on_sig(int sig)
{
	(void)sig;
	g_stop = 1;
}

static int emit_ev(int fd, uint16_t type, uint16_t code, int32_t value)
{
	struct input_event ev;
	memset(&ev, 0, sizeof(ev));
	ev.type = type;
	ev.code = code;
	ev.value = value;
	ssize_t n = write(fd, &ev, sizeof(ev));
	return (n == (ssize_t)sizeof(ev)) ? 0 : -1;
}

static bool is_valid_key_or_btn(uint16_t code)
{
	return (code >= 1u && code <= KVM_MAX_KEYCODE) ||
	       (code >= KVM_BTN_FIRST && code <= KVM_BTN_LAST);
}

static bool is_valid_rel(uint16_t code)
{
	switch (code) {
	case REL_X:
	case REL_Y:
	case REL_HWHEEL:
	case REL_WHEEL:
	case REL_WHEEL_HI_RES:
	case REL_HWHEEL_HI_RES:
		return true;
	default:
		return false;
	}
}

static void release_all_held(int fd, uint8_t *held)
{
	bool any = false;
	for (unsigned int code = 1; code < KVM_HELD_MAX; code++) {
		if (held[code]) {
			emit_ev(fd, EV_KEY, (uint16_t)code, 0);
			held[code] = 0;
			any = true;
		}
	}
	if (any)
		emit_ev(fd, EV_SYN, SYN_REPORT, 0);
}

static int setup_uinput(int fd)
{
	if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0)
		return -1;
	if (ioctl(fd, UI_SET_EVBIT, EV_REL) < 0)
		return -1;
	if (ioctl(fd, UI_SET_EVBIT, EV_SYN) < 0)
		return -1;
	if (ioctl(fd, UI_SET_EVBIT, EV_REP) < 0)
		return -1;

	for (unsigned int code = 1; code <= KVM_MAX_KEYCODE; code++) {
		if (ioctl(fd, UI_SET_KEYBIT, code) < 0)
			return -1;
	}
	for (unsigned int code = KVM_BTN_FIRST; code <= KVM_BTN_LAST; code++) {
		if (ioctl(fd, UI_SET_KEYBIT, code) < 0)
			return -1;
	}

	static const uint16_t rels[] = {
		REL_X, REL_Y, REL_HWHEEL, REL_WHEEL,
		REL_WHEEL_HI_RES, REL_HWHEEL_HI_RES,
	};
	for (size_t i = 0; i < sizeof(rels) / sizeof(rels[0]); i++) {
		if (ioctl(fd, UI_SET_RELBIT, rels[i]) < 0)
			return -1;
	}

	struct uinput_setup usetup;
	memset(&usetup, 0, sizeof(usetup));
	usetup.id.bustype = BUS_VIRTUAL;
	usetup.id.vendor = 0x17ef;  /* Lenovo */
	usetup.id.product = 0x330f; /* TB330FU virtual KVM */
	usetup.id.version = 1;
	snprintf(usetup.name, sizeof(usetup.name), "TB330FU Virtual Keyboard");

	if (ioctl(fd, UI_DEV_SETUP, &usetup) < 0)
		return -1;
	if (ioctl(fd, UI_DEV_CREATE) < 0)
		return -1;

	return 0;
}

int main(void)
{
	struct sigaction sa;
	memset(&sa, 0, sizeof(sa));
	sa.sa_handler = on_sig;
	sigaction(SIGINT, &sa, NULL);
	sigaction(SIGTERM, &sa, NULL);
	sigaction(SIGHUP, &sa, NULL);
	signal(SIGPIPE, SIG_IGN);

	int ufd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (ufd < 0) {
		perror("tb330fu-uinput-server: open /dev/uinput");
		return 1;
	}

	if (setup_uinput(ufd) < 0) {
		perror("tb330fu-uinput-server: uinput setup");
		close(ufd);
		return 1;
	}

	/* Give libinput/Hyprland a brief moment to enumerate the new keyboard */
	struct timespec ts = { .tv_sec = 0, .tv_nsec = 150000000L };
	nanosleep(&ts, NULL);

	uint8_t held[KVM_HELD_MAX];
	memset(held, 0, sizeof(held));

	uint8_t buf[4096];
	size_t rem = 0;
	while (!g_stop) {
		ssize_t n = read(STDIN_FILENO, buf + rem, sizeof(buf) - rem);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			break;
		}
		if (n == 0)
			break; /* EOF */

		size_t total = rem + (size_t)n;
		size_t off = 0;
		bool need_syn = false;
		bool bad = false;

		while (off + 8 <= total) {
			const uint8_t *frame = buf + off;
			off += 8;

			uint8_t magic = frame[0];
			uint8_t type = frame[1];
			uint16_t code = (uint16_t)frame[2] | ((uint16_t)frame[3] << 8);
			int32_t value = (int32_t)((uint32_t)frame[4] |
						  ((uint32_t)frame[5] << 8) |
						  ((uint32_t)frame[6] << 16) |
						  ((uint32_t)frame[7] << 24));

			if (magic == KVM_MAGIC_RELEASE) {
				if (type != 0 || code != 0 || value != 0) {
					bad = true;
					break;
				}
				if (need_syn) {
					if (emit_ev(ufd, EV_SYN, SYN_REPORT, 0) < 0) {
						bad = true;
						break;
					}
					need_syn = false;
				}
				release_all_held(ufd, held);
				continue;
			}

			if (magic != KVM_MAGIC_EVENT) {
				fprintf(stderr, "tb330fu-uinput-server: invalid frame magic\n");
				bad = true;
				break;
			}

			if (type == EV_KEY) {
				if (!is_valid_key_or_btn(code) || value < 0 || value > 2) {
					fprintf(stderr, "tb330fu-uinput-server: invalid key frame\n");
					bad = true;
					break;
				}
				held[code] = (value == 0) ? 0 : 1;
				if (emit_ev(ufd, EV_KEY, code, value) < 0 ||
				    emit_ev(ufd, EV_SYN, SYN_REPORT, 0) < 0) {
					bad = true;
					break;
				}
				need_syn = false;
			} else if (type == EV_REL) {
				if (!is_valid_rel(code)) {
					fprintf(stderr, "tb330fu-uinput-server: invalid rel frame\n");
					bad = true;
					break;
				}
				if (emit_ev(ufd, EV_REL, code, value) < 0) {
					bad = true;
					break;
				}
				need_syn = true;
			} else {
				fprintf(stderr, "tb330fu-uinput-server: invalid frame type\n");
				bad = true;
				break;
			}
		}

		if (bad)
			break;
		if (need_syn && emit_ev(ufd, EV_SYN, SYN_REPORT, 0) < 0)
			break;

		rem = total - off;
		if (rem > 0)
			memmove(buf, buf + off, rem);
	}

	release_all_held(ufd, held);
	ioctl(ufd, UI_DEV_DESTROY);
	close(ufd);
	return 0;
}
