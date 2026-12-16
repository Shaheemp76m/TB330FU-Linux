#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="$ROOT_DIR/src/tb330fu-tty.c"
TERMINFO_SOURCE="$ROOT_DIR/rootfs/terminfo/tb330fu.src"
HOST_OUT="$ROOT_DIR/build/stage26/tb330fu-tty-host"
HOST_TERMINFO="$ROOT_DIR/build/stage26/terminfo"
SYSROOT="$ROOT_DIR/build/archarm-rootfs"
TARGET_OUT="$SYSROOT/usr/local/bin/tb330fu-tty"
TARGET_TERMINFO="$SYSROOT/usr/share/terminfo"
HOST_ONLY=0

usage() {
	echo "Usage: $0 [--host-only | --sysroot DIR] [--target-output FILE] [--terminfo-output DIR]"
}

while [ "$#" -gt 0 ]; do
	case "$1" in
	--host-only)
		HOST_ONLY=1
		shift
		;;
	--sysroot)
		[ "$#" -ge 2 ] || { usage >&2; exit 2; }
		SYSROOT="$2"
		TARGET_OUT="$SYSROOT/usr/local/bin/tb330fu-tty"
		TARGET_TERMINFO="$SYSROOT/usr/share/terminfo"
		shift 2
		;;
	--target-output)
		[ "$#" -ge 2 ] || { usage >&2; exit 2; }
		TARGET_OUT="$2"
		shift 2
		;;
	--terminfo-output)
		[ "$#" -ge 2 ] || { usage >&2; exit 2; }
		TARGET_TERMINFO="$2"
		shift 2
		;;
	-h|--help)
		usage
		exit 0
		;;
	*)
		echo "Unknown argument: $1" >&2
		usage >&2
		exit 2
		;;
	esac
done

for cmd in cc aarch64-linux-gnu-gcc aarch64-linux-gnu-readelf pkg-config tic mkdir; do
	command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -r "$SOURCE" ] || { echo "ERROR: missing $SOURCE" >&2; exit 1; }
[ -r "$TERMINFO_SOURCE" ] || { echo "ERROR: missing $TERMINFO_SOURCE" >&2; exit 1; }

mkdir -p "$(dirname "$HOST_OUT")" "$HOST_TERMINFO"
read -r -a HOST_CFLAGS <<<"$(pkg-config --cflags fontconfig freetype2)"
read -r -a HOST_LIBS <<<"$(pkg-config --libs fontconfig freetype2)"
COMMON_FLAGS=(-std=gnu11 -O2 -Wall -Wextra -Wformat=2 -Wshadow -Werror -DHAVE_DRM)
cc "${COMMON_FLAGS[@]}" "${HOST_CFLAGS[@]}" -o "$HOST_OUT" "$SOURCE" "${HOST_LIBS[@]}"
tic -x -o "$HOST_TERMINFO" "$TERMINFO_SOURCE"

if [ "$HOST_ONLY" -eq 1 ]; then
	echo "Built host test renderer: $HOST_OUT"
	echo "Compiled host terminfo: $HOST_TERMINFO/t/tb330fu"
	exit 0
fi

[ -d "$SYSROOT/usr/include/fontconfig" ] || {
	echo "ERROR: target sysroot lacks Fontconfig headers; install rootfs packages first" >&2
	exit 1
}
[ -d "$SYSROOT/usr/include/freetype2" ] || {
	echo "ERROR: target sysroot lacks FreeType headers; install rootfs packages first" >&2
	exit 1
}
mkdir -p "$(dirname "$TARGET_OUT")" "$TARGET_TERMINFO"
read -r -a TARGET_CFLAGS <<<"$(PKG_CONFIG_SYSROOT_DIR="$SYSROOT" \
	PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig" \
	pkg-config --cflags fontconfig freetype2)"
read -r -a TARGET_LIBS <<<"$(PKG_CONFIG_SYSROOT_DIR="$SYSROOT" \
	PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig" \
	pkg-config --libs fontconfig freetype2)"
aarch64-linux-gnu-gcc --sysroot="$SYSROOT" -idirafter /usr/include \
	"${COMMON_FLAGS[@]}" -Wno-error=type-limits \
	"${TARGET_CFLAGS[@]}" -o "$TARGET_OUT" "$SOURCE" "${TARGET_LIBS[@]}"
tic -x -o "$TARGET_TERMINFO" "$TERMINFO_SOURCE"

echo "Built AArch64 renderer: $TARGET_OUT"
echo "Compiled target terminfo: $TARGET_TERMINFO/t/tb330fu"
if ! aarch64-linux-gnu-readelf -h "$TARGET_OUT" | grep -Eq 'Machine:[[:space:]]+AArch64$'; then
	echo "ERROR: target renderer is not an AArch64 ELF: $TARGET_OUT" >&2
	exit 1
fi
echo "Verified target renderer ELF machine: AArch64"
