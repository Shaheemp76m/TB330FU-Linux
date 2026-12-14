// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * tb330fu-kbd-server: Unprivileged tablet-side input forwarder (runs as tb330fu
 * over SSH). Reads raw keystroke bytes from stdin and forwards bounded frames
 * ('K', len 1..250, bytes) to tb330fu-tty's local Unix-domain socket.
 */
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#define KBD_FRAME_MAGIC 0x4bu /* 'K' */
#define KBD_FRAME_MAX 250u

static int write_all(int fd, const uint8_t *buf, size_t len)
{
	size_t off = 0;
	while (off < len) {
		ssize_t n = write(fd, buf + off, len - off);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			return -1;
		}
		off += (size_t)n;
	}
	return 0;
}

int main(int argc, char **argv)
{
	const char *sock_path = "/run/tb330fu-tty/input.sock";
	for (int i = 1; i < argc; i++) {
		if (strncmp(argv[i], "--sock=", 7) == 0)
			sock_path = argv[i] + 7;
	}
	if (strlen(sock_path) >= sizeof(((struct sockaddr_un *)0)->sun_path)) {
		fprintf(stderr, "tb330fu-kbd-server: socket path too long\n");
		return 1;
	}

	int sfd = socket(AF_UNIX, SOCK_STREAM, 0);
	if (sfd < 0) {
		perror("socket");
		return 1;
	}
	struct sockaddr_un addr;
	memset(&addr, 0, sizeof(addr));
	addr.sun_family = AF_UNIX;
	snprintf(addr.sun_path, sizeof(addr.sun_path), "%s", sock_path);

	if (connect(sfd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
		perror("connect");
		close(sfd);
		return 1;
	}

	uint8_t buf[2 + KBD_FRAME_MAX];
	for (;;) {
		ssize_t n = read(STDIN_FILENO, buf + 2, KBD_FRAME_MAX);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			break;
		}
		if (n == 0)
			break;
		buf[0] = KBD_FRAME_MAGIC;
		buf[1] = (uint8_t)n;
		if (write_all(sfd, buf, (size_t)(2 + n)) < 0)
			break;
	}
	close(sfd);
	return 0;
}
