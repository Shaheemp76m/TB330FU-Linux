// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * tb330fu-kbd: Unprivileged laptop-side remote keyboard client.
 * Puts the local terminal in raw mode, forwards keystrokes over authenticated
 * ssh -T to tb330fu-kbd-server on the tablet, and detaches cleanly on Ctrl+].
 */
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>

static struct termios orig_termios;
static bool termios_saved;

static void restore_tty(void)
{
	if (termios_saved) {
		tcsetattr(STDIN_FILENO, TCSANOW, &orig_termios);
		termios_saved = false;
	}
}

static void on_sig(int sig)
{
	(void)sig;
	restore_tty();
	_exit(0);
}

int main(int argc, char **argv)
{
	const char *target = "tb330fu@192.168.7.2";
	const char *key = NULL;
	const char *remote_bin = "/dev/shm/stage26/tb330fu-kbd-server";
	bool pipe_only = false;

	for (int i = 1; i < argc; i++) {
		if (strncmp(argv[i], "--target=", 9) == 0)
			target = argv[i] + 9;
		else if (strncmp(argv[i], "--key=", 6) == 0)
			key = argv[i] + 6;
		else if (strncmp(argv[i], "--remote-bin=", 13) == 0)
			remote_bin = argv[i] + 13;
		else if (strcmp(argv[i], "--pipe-only") == 0)
			pipe_only = true;
		else if (strcmp(argv[i], "-h") == 0 || strcmp(argv[i], "--help") == 0) {
			printf("Usage: %s [--target=user@host] [--key=path] [--remote-bin=path]\n", argv[0]);
			return 0;
		}
	}

	char default_key[256];
	if (!key) {
		const char *home = getenv("HOME");
		if (home) {
			snprintf(default_key, sizeof(default_key), "%s/.ssh/id_ed25519_tb330fu", home);
			if (access(default_key, R_OK) == 0)
				key = default_key;
		}
	}

	int pfd[2] = { -1, -1 };
	pid_t ssh_pid = -1;
	int out_fd = STDOUT_FILENO;

	if (!pipe_only) {
		if (pipe(pfd) < 0) {
			perror("pipe");
			return 1;
		}
		ssh_pid = fork();
		if (ssh_pid < 0) {
			perror("fork");
			return 1;
		}
		if (ssh_pid == 0) {
			close(pfd[1]);
			dup2(pfd[0], STDIN_FILENO);
			close(pfd[0]);
			if (key) {
				char *args[] = {
					"ssh", "-T", "-o", "BatchMode=yes",
					"-i", (char *)key,
					(char *)target, (char *)remote_bin, NULL
				};
				execvp("ssh", args);
			} else {
				char *args[] = {
					"ssh", "-T", (char *)target, (char *)remote_bin, NULL
				};
				execvp("ssh", args);
			}
			_exit(127);
		}
		close(pfd[0]);
		out_fd = pfd[1];
	}

	if (isatty(STDIN_FILENO)) {
		if (tcgetattr(STDIN_FILENO, &orig_termios) == 0) {
			struct termios raw = orig_termios;
			cfmakeraw(&raw);
			if (tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0) {
				termios_saved = true;
				atexit(restore_tty);
				signal(SIGINT, on_sig);
				signal(SIGTERM, on_sig);
			}
		}
		fprintf(stderr, "Connected to TB330FU tablet display (%s). Type here; press Ctrl+] to detach.\r\n",
			target);
	}

	uint8_t buf[250];
	for (;;) {
		ssize_t n = read(STDIN_FILENO, buf, sizeof(buf));
		if (n < 0) {
			if (errno == EINTR)
				continue;
			break;
		}
		if (n == 0)
			break;

		bool detach = false;
		size_t send_n = (size_t)n;
		for (size_t i = 0; i < send_n; i++) {
			if (buf[i] == 0x1d) { /* Ctrl+] */
				send_n = i;
				detach = true;
				break;
			}
		}
		if (send_n > 0) {
			size_t off = 0;
			while (off < send_n) {
				ssize_t w = write(out_fd, buf + off, send_n - off);
				if (w < 0) {
					if (errno == EINTR)
						continue;
					detach = true;
					break;
				}
				off += (size_t)w;
			}
		}
		if (detach)
			break;
	}

	restore_tty();
	if (!pipe_only) {
		close(out_fd);
		int st = 0;
		(void)waitpid(ssh_pid, &st, 0);
		fprintf(stderr, "\nDetached from TB330FU remote keyboard bridge (tablet session kept alive).\n");
	}
	return 0;
}
