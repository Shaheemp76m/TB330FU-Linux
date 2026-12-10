// SPDX-License-Identifier: GPL-3.0-or-later
/*
 * Minimal static PID 1 wrapper for TB330FU vendor_boot stage1.
 * Logs diagnostics to stderr and /dev/kmsg, then execs BusyBox stage1.
 */

#include <errno.h>
#include <fcntl.h>
#include <stddef.h>
#include <unistd.h>

extern char **environ;

static void write_all(int fd, const char *buf, size_t len)
{
	while (len > 0) {
		ssize_t n = write(fd, buf, len);
		if (n <= 0)
			return;
		buf += n;
		len -= (size_t)n;
	}
}

static void write_str(int fd, const char *s)
{
	size_t len = 0;

	while (s[len] != '\0')
		len++;
	write_all(fd, s, len);
}

static void klog(const char *s)
{
	int fd;

	write_str(STDERR_FILENO, s);
	fd = open("/dev/kmsg", O_WRONLY | O_CLOEXEC);
	if (fd >= 0) {
		write_str(fd, s);
		close(fd);
	}
}

static void log_errno(int err)
{
	char buf[16];
	size_t pos = sizeof(buf);
	unsigned int v = (err < 0) ? (unsigned int)(-err) : (unsigned int)err;

	buf[--pos] = '\n';
	do {
		buf[--pos] = (char)('0' + (v % 10));
		v /= 10;
	} while (v != 0);
	if (err < 0)
		buf[--pos] = '-';
	write_all(STDERR_FILENO, buf + pos, sizeof(buf) - pos);
}

int main(void)
{
	char *const argv[] = {
		"/bin/busybox",
		"sh",
		"/etc/stage1.sh",
		NULL
	};
	int saved_errno;

	klog("TB330FU INIT: exec BusyBox stage1\n");
	execve(argv[0], argv, environ);

	saved_errno = errno;
	klog("TB330FU INIT: execve failed, errno=");
	log_errno(saved_errno);

	/* If PID 1 exits, the kernel panics; halt cleanly if execve fails. */
	if (getpid() == 1) {
		for (;;)
			pause();
	}
	return 127;
}
