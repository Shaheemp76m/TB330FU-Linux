#!/usr/bin/env bash
set -euo pipefail

# Build an Ed25519-signed TB330FU-Linux update bundle (.tar.gz).
# Usage: make-update-bundle.sh <version> <category> <payload_dir> <privkey.pem> <out.tar.gz>

[ "$#" -eq 5 ] || {
  echo "Usage: $0 <version> <category> <payload_dir> <privkey.pem> <out.tar.gz>" >&2
  exit 1
}

VERSION="$1"
CATEGORY="$2"
PAYLOAD_DIR="$3"
PRIVKEY="$4"
OUT_TAR="$5"

[ -d "$PAYLOAD_DIR" ] || { echo "ERROR: missing payload_dir $PAYLOAD_DIR" >&2; exit 1; }
[ -f "$PRIVKEY" ] || { echo "ERROR: missing privkey $PRIVKEY" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/payload"
cp -a "$PAYLOAD_DIR"/. "$WORK/payload/"

MANIFEST="$WORK/manifest.txt"
{
  echo "# TB330FU-Linux Signed Update Manifest"
  echo "DEVICE=TB330FU"
  echo "VERSION=$VERSION"
  echo "CATEGORY=$CATEGORY"
  echo "CREATED_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  (
    cd "$WORK/payload"
    find . -type f | sort | while IFS= read -r f; do
      rel="${f#./}"
      sha="$(sha256sum "$rel" | awk '{print $1}')"
      mode="$(stat -c '%a' "$rel")"
      printf "FILE|%s|%s|%s\n" "$sha" "$mode" "$rel"
    done
  )
} > "$MANIFEST"

openssl pkeyutl -sign -inkey "$PRIVKEY" -rawin -in "$MANIFEST" -out "$WORK/manifest.sig"
mkdir -p "$(dirname "$OUT_TAR")"
tar -czf "$OUT_TAR" -C "$WORK" manifest.txt manifest.sig payload
echo "BUNDLE_CREATED $OUT_TAR"
