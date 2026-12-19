// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * tb330fu-kvm: Toggle-based laptop/tablet software KVM over authenticated SSH.
 *
 * Mode 1 (LAPTOP): Physical keyboard(s) are NOT grabbed; all keys work locally.
 * Mode 2 (TABLET): Physical keyboard(s) are grabbed via EVIOCGRAB and EV_KEY
 *                  events are forwarded over ssh -T to tb330fu-uinput-server
 *                  (/dev/uinput) on TB330FU-Linux.
 *
 * Default global toggle hotkey: Ctrl + Alt + Space (configurable via --hotkey).
 */
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <netinet/in.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define KVM_MAGIC_EVENT   0x45u /* 'E' */
#define KVM_MAGIC_RELEASE 0x52u /* 'R' */
#define KVM_MAX_KEYCODE   248u
#define MAX_KBDS          16

enum kvm_mode {
	MODE_LAPTOP = 0,
	MODE_TABLET = 1,
};

enum pending_switch {
	PEND_NONE = 0,
	PEND_TO_TABLET = 1,
	PEND_TO_LAPTOP = 2,
};

struct hotkey_cfg {
	const char *name;
	bool need_ctrl;
	bool need_alt;
	bool need_super;
	bool need_rctrl_ralt;
	uint16_t trigger_code;
};

struct kbd_dev {
	int fd;
	char path[64];
	char name[128];
	bool grabbed;
};

static struct kbd_dev g_kbds[MAX_KBDS];
static int g_num_kbds = 0;
static pid_t g_ssh_pid = -1;
static int g_ssh_fd = -1;
static char g_active_target[256] = "";
static enum kvm_mode g_mode = MODE_LAPTOP;
static volatile sig_atomic_t g_quit = 0;
static volatile sig_atomic_t g_child_died = 0;
static bool g_notify = true;

static uint64_t now_ms(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000ULL + (uint64_t)ts.tv_nsec / 1000000ULL;
}

static void set_grab_all(bool grab)
{
	for (int i = 0; i < g_num_kbds; i++) {
		if (g_kbds[i].fd < 0)
			continue;
		if (grab && !g_kbds[i].grabbed) {
			if (ioctl(g_kbds[i].fd, EVIOCGRAB, 1) == 0)
				g_kbds[i].grabbed = true;
		} else if (!grab && g_kbds[i].grabbed) {
			ioctl(g_kbds[i].fd, EVIOCGRAB, 0);
			g_kbds[i].grabbed = false;
		}
	}
}

static void close_ssh(void)
{
	if (g_ssh_fd >= 0) {
		uint8_t rel[8] = { KVM_MAGIC_RELEASE, 0, 0, 0, 0, 0, 0, 0 };
		ssize_t unused = write(g_ssh_fd, rel, sizeof(rel));
		(void)unused;
		close(g_ssh_fd);
		g_ssh_fd = -1;
	}
	if (g_ssh_pid > 0) {
		int status = 0;
		for (int i = 0; i < 10; i++) {
			if (waitpid(g_ssh_pid, &status, WNOHANG) == g_ssh_pid) {
				g_ssh_pid = -1;
				break;
			}
			usleep(20000);
		}
		if (g_ssh_pid > 0) {
			kill(g_ssh_pid, SIGTERM);
			waitpid(g_ssh_pid, &status, 0);
			g_ssh_pid = -1;
		}
	}
}

static void cleanup_all(void)
{
	set_grab_all(false);
	close_ssh();
	for (int i = 0; i < g_num_kbds; i++) {
		if (g_kbds[i].fd >= 0) {
			close(g_kbds[i].fd);
			g_kbds[i].fd = -1;
		}
	}
	g_num_kbds = 0;
}

static void on_signal(int sig)
{
	if (sig == SIGCHLD) {
		g_child_died = 1;
		return;
	}
	g_quit = 1;
}

static void send_notify(const char *title, const char *body)
{
	if (!g_notify)
		return;
	if (!getenv("DISPLAY") && !getenv("WAYLAND_DISPLAY"))
		return;
	pid_t pid = fork();
	if (pid == 0) {
		int devnull = open("/dev/null", O_RDWR);
		if (devnull >= 0) {
			dup2(devnull, STDIN_FILENO);
			dup2(devnull, STDOUT_FILENO);
			dup2(devnull, STDERR_FILENO);
			if (devnull > 2)
				close(devnull);
		}
		execlp("notify-send", "notify-send", "-a", "tb330fu-kvm", "-t", "1500", title, body, (char *)NULL);
		_exit(127);
	}
}

static void print_mode(const char *reason)
{
	if (g_mode == MODE_TABLET) {
		printf("\033[1;32m[tb330fu-kvm] MODE: TABLET\033[0m -> %s%s%s\n",
		       g_active_target, reason ? " " : "", reason ? reason : "");
		send_notify("TB330FU KVM: TABLET MODE", g_active_target);
	} else {
		printf("\033[1;34m[tb330fu-kvm] MODE: LAPTOP\033[0m%s%s\n",
		       reason ? " " : "", reason ? reason : "");
		send_notify("TB330FU KVM: LAPTOP MODE", reason ? reason : "Local keyboard active");
	}
	fflush(stdout);
}

static bool tcp_probe(const char *ip, uint16_t port, int timeout_ms)
{
	int fd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
	if (fd < 0)
		return false;
	struct sockaddr_in sa;
	memset(&sa, 0, sizeof(sa));
	sa.sin_family = AF_INET;
	sa.sin_port = htons(port);
	if (inet_pton(AF_INET, ip, &sa.sin_addr) != 1) {
		close(fd);
		return false;
	}
	int rc = connect(fd, (struct sockaddr *)&sa, sizeof(sa));
	bool ok = false;
	if (rc == 0) {
		ok = true;
	} else if (errno == EINPROGRESS) {
		struct pollfd pfd = { .fd = fd, .events = POLLOUT };
		if (poll(&pfd, 1, timeout_ms) == 1) {
			int err = 0;
			socklen_t len = sizeof(err);
			if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len) == 0 && err == 0)
				ok = true;
		}
	}
	close(fd);
	return ok;
}

static void resolve_target(const char *cli_target, char *out, size_t out_sz)
{
	if (cli_target && cli_target[0]) {
		if (strchr(cli_target, '@'))
			snprintf(out, out_sz, "%s", cli_target);
		else
			snprintf(out, out_sz, "max@%s", cli_target);
		return;
	}
	if (tcp_probe("192.168.7.2", 22, 150)) {
		snprintf(out, out_sz, "max@192.168.7.2");
		return;
	}
	const char *env_t = getenv("TB330FU_TARGET");
	if (env_t && env_t[0]) {
		if (strchr(env_t, '@'))
			snprintf(out, out_sz, "%s", env_t);
		else
			snprintf(out, out_sz, "max@%s", env_t);
		return;
	}
	const char *home = getenv("HOME");
	if (home) {
		char cfg_path[256];
		snprintf(cfg_path, sizeof(cfg_path), "%s/.config/tb330fu-kbd.target", home);
		FILE *f = fopen(cfg_path, "r");
		if (f) {
			char line[256];
			if (fgets(line, sizeof(line), f)) {
				size_t len = strcspn(line, " \t\r\n");
				line[len] = '\0';
				if (len > 0) {
					if (strchr(line, '@'))
						snprintf(out, out_sz, "%s", line);
					else
						snprintf(out, out_sz, "max@%.*s", (int)(out_sz - 5), line);
					fclose(f);
					return;
				}
			}
			fclose(f);
		}
	}
	snprintf(out, out_sz, "max@10.210.133.68");
}

static bool connect_ssh(const char *cli_target, const char *key_path, const char *remote_bin)
{
	close_ssh();
	resolve_target(cli_target, g_active_target, sizeof(g_active_target));

	char default_key[256];
	if (!key_path) {
		const char *home = getenv("HOME");
		if (home) {
			snprintf(default_key, sizeof(default_key), "%s/.ssh/id_ed25519_tb330fu", home);
			if (access(default_key, R_OK) == 0)
				key_path = default_key;
		}
	}

	int pfd[2];
	if (pipe(pfd) < 0) {
		perror("pipe");
		return false;
	}

	pid_t pid = fork();
	if (pid < 0) {
		perror("fork");
		close(pfd[0]);
		close(pfd[1]);
		return false;
	}
	if (pid == 0) {
		dup2(pfd[0], STDIN_FILENO);
		close(pfd[0]);
		close(pfd[1]);

		const char *argv[24];
		int idx = 0;
		argv[idx++] = "ssh";
		argv[idx++] = "-T";
		argv[idx++] = "-o";
		argv[idx++] = "BatchMode=yes";
		argv[idx++] = "-o";
		argv[idx++] = "ExitOnForwardFailure=yes";
		argv[idx++] = "-o";
		argv[idx++] = "ConnectTimeout=3";
		argv[idx++] = "-o";
		argv[idx++] = "ServerAliveInterval=3";
		argv[idx++] = "-o";
		argv[idx++] = "ServerAliveCountMax=2";
		if (key_path) {
			argv[idx++] = "-i";
			argv[idx++] = key_path;
		}
		argv[idx++] = g_active_target;
		argv[idx++] = remote_bin;
		argv[idx] = NULL;
		execvp("ssh", (char *const *)argv);
		_exit(127);
	}

	close(pfd[0]);
	g_ssh_pid = pid;
	g_ssh_fd = pfd[1];
	g_child_died = 0;

	/* Verify SSH process did not immediately exit */
	usleep(120000);
	int status = 0;
	if (waitpid(g_ssh_pid, &status, WNOHANG) == g_ssh_pid) {
		g_ssh_pid = -1;
		close(g_ssh_fd);
		g_ssh_fd = -1;
		return false;
	}
	return true;
}

static bool write_frame(const uint8_t frame[8])
{
	if (g_ssh_fd < 0)
		return false;
	size_t off = 0;
	while (off < 8) {
		ssize_t n = write(g_ssh_fd, frame + off, 8 - off);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			return false;
		}
		off += (size_t)n;
	}
	return true;
}

static bool send_key_event(uint16_t code, int32_t value)
{
	if (code == 0 || code > KVM_MAX_KEYCODE)
		return true;
	uint8_t frame[8];
	frame[0] = KVM_MAGIC_EVENT;
	frame[1] = EV_KEY;
	frame[2] = (uint8_t)(code & 0xffu);
	frame[3] = (uint8_t)((code >> 8) & 0xffu);
	uint32_t uv = (uint32_t)value;
	frame[4] = (uint8_t)(uv & 0xffu);
	frame[5] = (uint8_t)((uv >> 8) & 0xffu);
	frame[6] = (uint8_t)((uv >> 16) & 0xffu);
	frame[7] = (uint8_t)((uv >> 24) & 0xffu);
	return write_frame(frame);
}

static bool send_release_all(void)
{
	uint8_t frame[8] = { KVM_MAGIC_RELEASE, 0, 0, 0, 0, 0, 0, 0 };
	return write_frame(frame);
}

#define TEST_BIT(arr, bit) (((arr)[(bit) / 8] >> ((bit) % 8)) & 1)

static bool is_real_keyboard(int fd, char *name_out, size_t name_sz)
{
	uint8_t evbits[(EV_MAX + 7) / 8] = { 0 };
	uint8_t keybits[(KEY_MAX + 7) / 8] = { 0 };

	if (ioctl(fd, EVIOCGBIT(0, sizeof(evbits)), evbits) < 0)
		return false;
	if (!TEST_BIT(evbits, EV_KEY))
		return false;
	if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(keybits)), keybits) < 0)
		return false;
	if (!TEST_BIT(keybits, KEY_A) || !TEST_BIT(keybits, KEY_ENTER) ||
	    !TEST_BIT(keybits, KEY_LEFTCTRL))
		return false;

	if (ioctl(fd, EVIOCGNAME(name_sz), name_out) < 0)
		snprintf(name_out, name_sz, "unknown");
	if (strstr(name_out, "TB330FU Virtual Keyboard") != NULL)
		return false;
	return true;
}

static bool have_kbd_path(const char *path)
{
	for (int i = 0; i < g_num_kbds; i++) {
		if (g_kbds[i].fd >= 0 && strcmp(g_kbds[i].path, path) == 0)
			return true;
	}
	return false;
}

static void scan_keyboards(const char *pinned_dev, bool grab_new)
{
	if (pinned_dev) {
		if (have_kbd_path(pinned_dev))
			return;
		int fd = open(pinned_dev, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
		if (fd >= 0) {
			char name[128] = "pinned";
			ioctl(fd, EVIOCGNAME(sizeof(name)), name);
			snprintf(g_kbds[g_num_kbds].path, sizeof(g_kbds[g_num_kbds].path), "%s", pinned_dev);
			snprintf(g_kbds[g_num_kbds].name, sizeof(g_kbds[g_num_kbds].name), "%s", name);
			g_kbds[g_num_kbds].fd = fd;
			g_kbds[g_num_kbds].grabbed = false;
			if (grab_new && ioctl(fd, EVIOCGRAB, 1) == 0)
				g_kbds[g_num_kbds].grabbed = true;
			g_num_kbds++;
		}
		return;
	}

	for (int idx = 0; idx < 64 && g_num_kbds < MAX_KBDS; idx++) {
		char path[64];
		snprintf(path, sizeof(path), "/dev/input/event%d", idx);
		if (have_kbd_path(path))
			continue;
		int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
		if (fd < 0)
			continue;
		char name[128];
		if (!is_real_keyboard(fd, name, sizeof(name))) {
			close(fd);
			continue;
		}
		snprintf(g_kbds[g_num_kbds].path, sizeof(g_kbds[g_num_kbds].path), "%s", path);
		snprintf(g_kbds[g_num_kbds].name, sizeof(g_kbds[g_num_kbds].name), "%s", name);
		g_kbds[g_num_kbds].fd = fd;
		g_kbds[g_num_kbds].grabbed = false;
		if (grab_new && ioctl(fd, EVIOCGRAB, 1) == 0)
			g_kbds[g_num_kbds].grabbed = true;
		printf("[tb330fu-kvm] watching keyboard: %s (%s)\n", path, name);
		g_num_kbds++;
	}
}

static bool parse_hotkey(const char *arg, struct hotkey_cfg *hk)
{
	memset(hk, 0, sizeof(*hk));
	if (!arg || strcmp(arg, "ctrl+alt+space") == 0) {
		hk->name = "Ctrl+Alt+Space";
		hk->need_ctrl = true;
		hk->need_alt = true;
		hk->trigger_code = KEY_SPACE;
		return true;
	}
	if (strcmp(arg, "ctrl+alt+tab") == 0) {
		hk->name = "Ctrl+Alt+Tab";
		hk->need_ctrl = true;
		hk->need_alt = true;
		hk->trigger_code = KEY_TAB;
		return true;
	}
	if (strcmp(arg, "rightctrl+rightalt") == 0) {
		hk->name = "RightCtrl+RightAlt";
		hk->need_rctrl_ralt = true;
		hk->trigger_code = 0;
		return true;
	}
	if (strcmp(arg, "super+grave") == 0) {
		hk->name = "Super+Grave";
		hk->need_super = true;
		hk->trigger_code = KEY_GRAVE;
		return true;
	}
	if (strcmp(arg, "pause") == 0) {
		hk->name = "Pause";
		hk->trigger_code = KEY_PAUSE;
		return true;
	}
	if (strcmp(arg, "scrolllock") == 0) {
		hk->name = "ScrollLock";
		hk->trigger_code = KEY_SCROLLLOCK;
		return true;
	}
	if (strcmp(arg, "f12") == 0) {
		hk->name = "F12";
		hk->trigger_code = KEY_F12;
		return true;
	}
	return false;
}

static bool hotkey_triggered(const struct hotkey_cfg *hk, const uint8_t *held, uint16_t code, int32_t value)
{
	if (value != 1)
		return false;
	if (hk->need_rctrl_ralt) {
		return (code == KEY_RIGHTCTRL && held[KEY_RIGHTALT]) ||
		       (code == KEY_RIGHTALT && held[KEY_RIGHTCTRL]);
	}
	if (code != hk->trigger_code)
		return false;
	bool ctrl_ok = !hk->need_ctrl || held[KEY_LEFTCTRL] || held[KEY_RIGHTCTRL];
	bool alt_ok = !hk->need_alt || held[KEY_LEFTALT] || held[KEY_RIGHTALT];
	bool super_ok = !hk->need_super || held[KEY_LEFTMETA] || held[KEY_RIGHTMETA];
	return ctrl_ok && alt_ok && super_ok;
}

static bool any_key_held(const uint8_t *held)
{
	for (unsigned int i = 1; i <= KVM_MAX_KEYCODE; i++) {
		if (held[i])
			return true;
	}
	return false;
}

int main(int argc, char **argv)
{
	const char *cli_target = NULL;
	const char *key_path = NULL;
	const char *remote_bin = "/usr/local/bin/tb330fu-uinput-server";
	const char *pinned_dev = NULL;
	const char *hotkey_str = "ctrl+alt+space";

	for (int i = 1; i < argc; i++) {
		if (strncmp(argv[i], "--target=", 9) == 0) {
			cli_target = argv[i] + 9;
		} else if (strncmp(argv[i], "--key=", 6) == 0) {
			key_path = argv[i] + 6;
		} else if (strncmp(argv[i], "--remote-bin=", 13) == 0) {
			remote_bin = argv[i] + 13;
		} else if (strncmp(argv[i], "--device=", 9) == 0) {
			pinned_dev = argv[i] + 9;
		} else if (strncmp(argv[i], "--hotkey=", 9) == 0) {
			hotkey_str = argv[i] + 9;
		} else if (strcmp(argv[i], "--no-notify") == 0) {
			g_notify = false;
		} else if (strcmp(argv[i], "-h") == 0 || strcmp(argv[i], "--help") == 0) {
			printf("Usage: %s [options]\n"
			       "  --target=user@host    Override tablet SSH target\n"
			       "  --key=path            Override SSH private key\n"
			       "  --device=/dev/input/eventX  Pin a single keyboard device\n"
			       "  --hotkey=NAME         ctrl+alt+space (default), ctrl+alt+tab,\n"
			       "                        rightctrl+rightalt, super+grave, pause, scrolllock, f12\n"
			       "  --no-notify           Disable desktop notifications\n",
			       argv[0]);
			return 0;
		}
	}

	struct hotkey_cfg hk;
	if (!parse_hotkey(hotkey_str, &hk)) {
		fprintf(stderr, "tb330fu-kvm: unknown hotkey '%s'\n", hotkey_str);
		return 1;
	}

	struct sigaction sa;
	memset(&sa, 0, sizeof(sa));
	sa.sa_handler = on_signal;
	sigaction(SIGINT, &sa, NULL);
	sigaction(SIGTERM, &sa, NULL);
	sigaction(SIGHUP, &sa, NULL);
	sigaction(SIGCHLD, &sa, NULL);
	signal(SIGPIPE, SIG_IGN);
	atexit(cleanup_all);

	scan_keyboards(pinned_dev, false);
	if (g_num_kbds == 0) {
		fprintf(stderr, "tb330fu-kvm: no readable keyboard devices found under /dev/input/event*.\n"
				"Ensure your user is in the 'input' group (sudo usermod -aG input $USER).\n");
		return 1;
	}

	printf("[tb330fu-kvm] ready. Toggle hotkey: %s | Ctrl+C to quit\n", hk.name);
	print_mode("(local keyboard active)");

	uint8_t local_held[KVM_MAX_KEYCODE + 1];
	memset(local_held, 0, sizeof(local_held));
	enum pending_switch pend = PEND_NONE;
	uint64_t pend_deadline = 0;
	uint64_t last_scan = now_ms();

	while (!g_quit) {
		if (g_child_died || (g_mode == MODE_TABLET && g_ssh_fd < 0)) {
			g_child_died = 0;
			bool ssh_dead = (g_ssh_fd < 0);
			int st = 0;
			pid_t reaped;
			while ((reaped = waitpid(-1, &st, WNOHANG)) > 0) {
				if (reaped == g_ssh_pid) {
					g_ssh_pid = -1;
					ssh_dead = true;
				}
			}
			if (ssh_dead) {
				if (g_mode == MODE_TABLET) {
					set_grab_all(false);
					close_ssh();
					g_mode = MODE_LAPTOP;
					pend = PEND_NONE;
					print_mode("(tablet connection lost)");
				} else {
					close_ssh();
				}
			}
		}

		if (pend != PEND_NONE && (!any_key_held(local_held) || now_ms() >= pend_deadline)) {
			if (pend == PEND_TO_TABLET) {
				if (connect_ssh(cli_target, key_path, remote_bin)) {
					set_grab_all(true);
					g_mode = MODE_TABLET;
					print_mode(NULL);
				} else {
					g_mode = MODE_LAPTOP;
					print_mode("(SSH connect failed)");
				}
			} else if (pend == PEND_TO_LAPTOP) {
				send_release_all();
				set_grab_all(false);
				g_mode = MODE_LAPTOP;
				print_mode(NULL);
			}
			pend = PEND_NONE;
		}

		if (now_ms() - last_scan >= 2000) {
			scan_keyboards(pinned_dev, g_mode == MODE_TABLET);
			last_scan = now_ms();
		}

		struct pollfd pfds[MAX_KBDS];
		int pfd_map[MAX_KBDS];
		nfds_t nfds = 0;
		for (int i = 0; i < g_num_kbds; i++) {
			if (g_kbds[i].fd >= 0) {
				pfds[nfds].fd = g_kbds[i].fd;
				pfds[nfds].events = POLLIN;
				pfds[nfds].revents = 0;
				pfd_map[nfds] = i;
				nfds++;
			}
		}

		int timeout = (pend != PEND_NONE) ? 20 : 500;
		int prc = poll(pfds, nfds, timeout);
		if (prc < 0) {
			if (errno == EINTR)
				continue;
			break;
		}

		for (nfds_t p = 0; p < nfds; p++) {
			if (pfds[p].revents & (POLLERR | POLLHUP | POLLNVAL)) {
				int idx = pfd_map[p];
				if (g_kbds[idx].grabbed)
					ioctl(g_kbds[idx].fd, EVIOCGRAB, 0);
				close(g_kbds[idx].fd);
				g_kbds[idx].fd = -1;
				if (g_mode == MODE_TABLET)
					send_release_all();
				continue;
			}
			if (!(pfds[p].revents & POLLIN))
				continue;

			int idx = pfd_map[p];
			struct input_event ev;
			for (;;) {
				ssize_t n = read(g_kbds[idx].fd, &ev, sizeof(ev));
				if (n < 0) {
					if (errno == EAGAIN || errno == EWOULDBLOCK)
						break;
					if (errno == ENODEV) {
						close(g_kbds[idx].fd);
						g_kbds[idx].fd = -1;
						if (g_mode == MODE_TABLET)
							send_release_all();
					}
					break;
				}
				if (n != (ssize_t)sizeof(ev))
					break;
				if (ev.type != EV_KEY || ev.code == 0 || ev.code > KVM_MAX_KEYCODE)
					continue;

				if (ev.value == 0)
					local_held[ev.code] = 0;
				else
					local_held[ev.code] = 1;

				if (pend == PEND_NONE && hotkey_triggered(&hk, local_held, ev.code, ev.value)) {
					if (g_mode == MODE_LAPTOP) {
						pend = PEND_TO_TABLET;
						pend_deadline = now_ms() + 800;
					} else {
						send_release_all();
						pend = PEND_TO_LAPTOP;
						pend_deadline = now_ms() + 800;
					}
					continue;
				}

				if (g_mode == MODE_TABLET && pend == PEND_NONE) {
					if (!send_key_event(ev.code, ev.value)) {
						set_grab_all(false);
						close_ssh();
						g_mode = MODE_LAPTOP;
						print_mode("(transport write failed)");
						break;
					}
				}
			}
		}
	}

	cleanup_all();
	printf("\n[tb330fu-kvm] exited cleanly (local keyboard restored).\n");
	return 0;
}
