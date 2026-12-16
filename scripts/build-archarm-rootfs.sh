#!/usr/bin/env bash
set -euo pipefail

# Bootstrap a minimal Arch Linux ARM (aarch64) rootfs image for TB330FU-Linux
# using host pacman + fakeroot + mke2fs (zero sudo required, zero tablet modification).
# Output: build/archarm-rootfs.ext4
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DL_DIR="$ROOT_DIR/build/downloads"
PKG_CACHE="$DL_DIR/pkg-cache"
PACMAN_WORK="$ROOT_DIR/build/archarm-pacman"
ROOTFS_OUT="$ROOT_DIR/build/archarm-rootfs"
ROOTFS_DIR=""
OUT_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"
OUT_IMG_TMP=""
FONT_ARCHIVE_PKG="ttf-jetbrains-mono-nerd"
PACMAN_CONFIG="$PACMAN_WORK/pacman-bootstrap.conf"
BUILD_ID="$(date -u +%Y%m%dT%H%M%SZ).$$"

for cmd in uname pacman fakeroot mke2fs e2fsck debugfs truncate df openssl \
           systemd-sysusers systemd-tmpfiles bwrap qemu-aarch64 \
           sha256sum aarch64-linux-gnu-gcc aarch64-linux-gnu-readelf \
           pkg-config tic mktemp; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done

HOST_ARCH="$(uname -m)"
if [ "$HOST_ARCH" != "x86_64" ]; then
  echo "ERROR: this rootfs build must run on an x86_64 host (found $HOST_ARCH)" >&2
  exit 1
fi
echo "Build host: $HOST_ARCH; target rootfs: aarch64"

AVAIL_KB="$(df -Pk "$ROOT_DIR" | awk 'NR==2 {print $4}')"
if [ "$AVAIL_KB" -lt 3145728 ]; then
  echo "ERROR: need at least 3 GiB free disk space (have $((AVAIL_KB / 1024)) MiB)" >&2
  exit 1
fi

PKGS=(
  filesystem
  bash
  bash-completion
  coreutils
  systemd
  systemd-sysvcompat
  pacman
  archlinuxarm-keyring
  ca-certificates
  ca-certificates-utils
  util-linux
  procps-ng
  iproute2
  iptables
  iputils
  openssh
  shadow
  sudo
  grep
  sed
  gawk
  findutils
  tar
  gzip
  xz
  zstd
  nano
  which
  file
  less
  kmod
  diffutils
  psmisc
  tree
  htop
  lsof
  rsync
  unzip
  zip
  usbutils
  freetype2
  fontconfig
  ttf-dejavu
)

mkdir -p "$PKG_CACHE" "$PACMAN_WORK"
ROOTFS_DIR="$(mktemp -d "$ROOT_DIR/build/archarm-rootfs.work.XXXXXX")"
OUT_IMG_TMP="$(mktemp "$ROOT_DIR/build/archarm-rootfs.ext4.tmp.XXXXXX")"
mkdir -p "$ROOTFS_DIR/var/lib/pacman" "$ROOTFS_DIR/var/cache/pacman/pkg"
chmod 0755 "$ROOTFS_DIR"
chmod 0644 "$OUT_IMG_TMP"

cleanup_build() {
  local status=$?
  trap - EXIT
  if [ -n "$ROOTFS_DIR" ] && [ -d "$ROOTFS_DIR" ]; then
    if ! chmod -R u+rwX -- "$ROOTFS_DIR"; then
      echo "ERROR: could not make staging rootfs removable: $ROOTFS_DIR" >&2
      status=1
    fi
    if ! rm -rf -- "$ROOTFS_DIR"; then
      echo "ERROR: could not remove staging rootfs: $ROOTFS_DIR" >&2
      status=1
    fi
  fi
  if [ -n "$OUT_IMG_TMP" ] && [ -f "$OUT_IMG_TMP" ]; then
    rm -f -- "$OUT_IMG_TMP"
  fi
  exit "$status"
}
trap cleanup_build EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

cat > "$PACMAN_CONFIG" <<'EOF'
[options]
Architecture = aarch64
# Host pacman lacks the Arch Linux ARM GPG keyring; package payloads are still
# SHA-256 verified against the synced repository databases. Inside the target
# rootfs (/etc/pacman.conf), standard SigLevel = Required DatabaseOptional stays enabled.
SigLevel = Never

[core]
Server = http://hu.mirror.archlinuxarm.org/$arch/$repo
Server = http://de4.mirror.archlinuxarm.org/$arch/$repo
Server = http://mi.us.mirror.archlinuxarm.org/$arch/$repo
Server = http://de.mirror.archlinuxarm.org/$arch/$repo
Server = http://gr.mirror.archlinuxarm.org/$arch/$repo
Server = https://mirror.yandex.ru/archlinux-arm/$arch/$repo

[extra]
Server = http://hu.mirror.archlinuxarm.org/$arch/$repo
Server = http://de4.mirror.archlinuxarm.org/$arch/$repo
Server = http://mi.us.mirror.archlinuxarm.org/$arch/$repo
Server = http://de.mirror.archlinuxarm.org/$arch/$repo
Server = http://gr.mirror.archlinuxarm.org/$arch/$repo
Server = https://mirror.yandex.ru/archlinux-arm/$arch/$repo
EOF

if ! grep -Eq '^Architecture[[:space:]]*=[[:space:]]*aarch64[[:space:]]*$' "$PACMAN_CONFIG"; then
  echo "ERROR: bootstrap pacman config is not targeting aarch64" >&2
  exit 1
fi

echo "Syncing Arch Linux ARM (aarch64) databases and downloading packages..."
fakeroot -- pacman --noconfirm --config "$PACMAN_CONFIG" \
  --root "$ROOTFS_DIR" \
  --dbpath "$ROOTFS_DIR/var/lib/pacman" \
  --cachedir "$PKG_CACHE" \
  -Syw "${PKGS[@]}" "$FONT_ARCHIVE_PKG"

echo "Installing and configuring Arch Linux ARM rootfs under fakeroot..."
fakeroot -- bash -euo pipefail -c '
  ROOT_DIR="$1"
  PACMAN_WORK="$2"
  PKG_CACHE="$3"
  ROOTFS_DIR="$4"
  OUT_IMG="$5"
  FONT_ARCHIVE_PKG="$6"
  SSH_PUBKEY="$7"
  shift 7
  PKGS=("$@")
  export ROOT_DIR PACMAN_WORK PKG_CACHE ROOTFS_DIR OUT_IMG FONT_ARCHIVE_PKG SSH_PUBKEY

  pacman --noconfirm --noscriptlet --config "$PACMAN_WORK/pacman-bootstrap.conf" \
    --root "$ROOTFS_DIR" \
    --dbpath "$ROOTFS_DIR/var/lib/pacman" \
    --cachedir "$PKG_CACHE" \
    -S "${PKGS[@]}"

  FONT_ARCHIVE_NAME="$(pacman --noconfirm --config "$PACMAN_WORK/pacman-bootstrap.conf" \
    --root "$ROOTFS_DIR" --dbpath "$ROOTFS_DIR/var/lib/pacman" \
    --cachedir "$PKG_CACHE" -Sp --print-format "%f" "$FONT_ARCHIVE_PKG")"
  FONT_ARCHIVE="$PKG_CACHE/$FONT_ARCHIVE_NAME"
  [ -f "$FONT_ARCHIVE" ] || {
    echo "ERROR: expected font archive missing: $FONT_ARCHIVE" >&2
    exit 1
  }
  install -d "$ROOTFS_DIR/usr/share/fonts/TTF" \
    "$ROOTFS_DIR/usr/share/licenses/JetBrainsMonoNerdFont"
  tar -xOf "$FONT_ARCHIVE" usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf \
    > "$ROOTFS_DIR/usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf"
  tar -xOf "$FONT_ARCHIVE" usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Bold.ttf \
    > "$ROOTFS_DIR/usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Bold.ttf"
  tar -xOf "$FONT_ARCHIVE" usr/share/licenses/ttf-jetbrains-mono-nerd/OFL.txt \
    > "$ROOTFS_DIR/usr/share/licenses/JetBrainsMonoNerdFont/OFL.txt"
  chmod 0644 "$ROOTFS_DIR/usr/share/fonts/TTF/"JetBrainsMonoNerdFontMono-*.ttf \
    "$ROOTFS_DIR/usr/share/licenses/JetBrainsMonoNerdFont/OFL.txt"
  [ -s "$ROOTFS_DIR/usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf" ] || {
    echo "ERROR: extracted JetBrains Mono Nerd Font is empty" >&2
    exit 1
  }
  install -d "$ROOTFS_DIR/etc/fonts"
  install -m 0644 "$ROOT_DIR/rootfs/overlay/etc/fonts/local.conf" "$ROOTFS_DIR/etc/fonts/local.conf"

  # Apply the offline setup actions whose package hooks cannot chroot into an
  # AArch64 rootfs from the unprivileged x86_64 fakeroot build.
  systemd-sysusers --root="$ROOTFS_DIR"
  systemd-tmpfiles --create --root="$ROOTFS_DIR"

  TRUST_OUT="$ROOTFS_DIR/etc/ca-certificates/extracted"
  install -d "$TRUST_OUT"
  run_target_trust() {
    env -u LD_PRELOAD -u FAKEROOTKEY bwrap \
      --bind "$ROOTFS_DIR" / \
      --ro-bind /usr /host/usr \
      --setenv P11_KIT_NO_USER_CONFIG 1 \
      -- /host/usr/lib/ld-linux-x86-64.so.2 \
        --library-path /host/usr/lib \
        /host/usr/bin/qemu-aarch64 -L / /usr/bin/trust "$@"
  }
  run_target_trust extract --overwrite --comment --format=pem-bundle \
    --filter=ca-anchors --purpose=server-auth \
    /etc/ca-certificates/extracted/tls-ca-bundle.pem
  run_target_trust extract --overwrite --comment --format=pem-bundle \
    --filter=ca-anchors --purpose=email \
    /etc/ca-certificates/extracted/email-ca-bundle.pem
  run_target_trust extract --overwrite --comment --format=pem-bundle \
    --filter=ca-anchors --purpose=code-signing \
    /etc/ca-certificates/extracted/objsign-ca-bundle.pem
  run_target_trust extract --overwrite --comment --format=openssl-bundle \
    --filter=certificates \
    /etc/ca-certificates/extracted/ca-bundle.trust.crt
  run_target_trust extract --overwrite --format=edk2-cacerts \
    --filter=ca-anchors --purpose=server-auth \
    /etc/ca-certificates/extracted/edk2-cacerts.bin
  run_target_trust extract --overwrite --format=java-cacerts \
    --filter=ca-anchors --purpose=server-auth \
    /etc/ca-certificates/extracted/java-cacerts.jks
  run_target_trust extract --overwrite --format=pem-directory-hash \
    --filter=ca-anchors --purpose=server-auth \
    /etc/ca-certificates/extracted/cadir
  chown -R 0:0 "$TRUST_OUT"
  for cert in "$TRUST_OUT"/cadir/*; do
    ln -fsr -t "$ROOTFS_DIR/etc/ssl/certs" "$cert"
  done
  find -L "$ROOTFS_DIR/etc/ssl/certs" -maxdepth 1 -type l -delete
  install -d "$ROOTFS_DIR/etc/ssl/certs/java"
  ln -fsr "$TRUST_OUT/java-cacerts.jks" \
    "$ROOTFS_DIR/etc/ssl/certs/java/cacerts"
  chown -h 0:0 "$ROOTFS_DIR/etc/ssl/certs/java/cacerts"

  # Ensure essential base accounts & passwords (user: tb330fu / pass: tb330fu)
  PW_HASH="$(openssl passwd -6 "tb330fu")"
  if ! grep -q "^root:" "$ROOTFS_DIR/etc/passwd"; then
    echo "root:x:0:0::/root:/bin/bash" >> "$ROOTFS_DIR/etc/passwd"
  fi
  if ! grep -q "^tb330fu:" "$ROOTFS_DIR/etc/passwd"; then
    echo "tb330fu:x:1000:1000:TB330FU User:/home/tb330fu:/bin/bash" >> "$ROOTFS_DIR/etc/passwd"
  fi
  if ! grep -q "^wheel:" "$ROOTFS_DIR/etc/group"; then
    echo "wheel:x:998:tb330fu" >> "$ROOTFS_DIR/etc/group"
  elif ! grep -q "^wheel:.*tb330fu" "$ROOTFS_DIR/etc/group"; then
    if grep -qE "^wheel:[^:]*:[^:]*:$" "$ROOTFS_DIR/etc/group"; then
      sed -i "s/^\(wheel:[^:]*:[^:]*:\)$/\1tb330fu/" "$ROOTFS_DIR/etc/group"
    else
      sed -i "s/^\(wheel:[^:]*:[^:]*:.*\)$/\1,tb330fu/" "$ROOTFS_DIR/etc/group"
    fi
  fi
  if ! grep -q "^tb330fu:" "$ROOTFS_DIR/etc/group"; then
    echo "tb330fu:x:1000:" >> "$ROOTFS_DIR/etc/group"
  fi

  chmod 0755 "$ROOTFS_DIR/etc"
  touch "$ROOTFS_DIR/etc/shadow" "$ROOTFS_DIR/etc/gshadow"
  chmod 0640 "$ROOTFS_DIR/etc/shadow" "$ROOTFS_DIR/etc/gshadow"
  sed -i "/^root:/d;/^tb330fu:/d" "$ROOTFS_DIR/etc/shadow"
  printf "root:%s:20000:0:99999:7:::\n" "$PW_HASH" >> "$ROOTFS_DIR/etc/shadow"
  printf "tb330fu:%s:20000:0:99999:7:::\n" "$PW_HASH" >> "$ROOTFS_DIR/etc/shadow"
  chmod 0000 "$ROOTFS_DIR/etc/shadow" "$ROOTFS_DIR/etc/gshadow"

  install -d -m 0750 -o 1000 -g 1000 "$ROOTFS_DIR/home/tb330fu"
  install -d -m 0750 "$ROOTFS_DIR/etc/sudoers.d"
  cat > "$ROOTFS_DIR/etc/sudoers.d/10-wheel" <<'\''EOF'\''
%wheel ALL=(ALL:ALL) ALL
EOF
  chmod 0440 "$ROOTFS_DIR/etc/sudoers.d/10-wheel"

  # Distribution identity: TB330FU-Linux (Arch Linux ARM base)
  for os_release_path in "$ROOTFS_DIR/usr/lib/os-release" "$ROOTFS_DIR/etc/os-release"; do
    cat > "$os_release_path" <<'\''EOF'\''
NAME="TB330FU-Linux"
PRETTY_NAME="TB330FU-Linux (Arch Linux ARM aarch64)"
ID=tb330fu-linux
ID_LIKE="archarm arch"
VERSION_ID="0.1-dev"
ANSI_COLOR="0;36"
HOME_URL="https://github.com/Shaheemp76m/TB330FU-Linux"
EOF
  done

  echo "tb330fu" > "$ROOTFS_DIR/etc/hostname"
  cat > "$ROOTFS_DIR/etc/hosts" <<'\''EOF'\''
127.0.0.1 localhost
127.0.1.1 tb330fu
::1       localhost ip6-localhost ip6-loopback
EOF
  echo "LANG=C.UTF-8" > "$ROOTFS_DIR/etc/locale.conf"
  ln -sf ../usr/share/zoneinfo/UTC "$ROOTFS_DIR/etc/localtime"
  echo "uninitialized" > "$ROOTFS_DIR/etc/machine-id"
  chmod 0444 "$ROOTFS_DIR/etc/machine-id"
  if [ -f "$ROOTFS_DIR/etc/login.defs" ]; then
    sed -i "s/^#\?LOGIN_TIMEOUT.*/LOGIN_TIMEOUT 300/" "$ROOTFS_DIR/etc/login.defs"
    grep -q "^LOGIN_TIMEOUT" "$ROOTFS_DIR/etc/login.defs" || echo "LOGIN_TIMEOUT 300" >> "$ROOTFS_DIR/etc/login.defs"
  fi

  # Protect device-specific kernel from generic Arch ARM kernel updates and
  # disable Landlock/user-namespace download sandbox unsupported on Android GKI.
  if [ -f "$ROOTFS_DIR/etc/pacman.conf" ]; then
    sed -i "s|^#\?IgnorePkg.*|IgnorePkg = linux-aarch64 linux-aarch64-headers tb330fu-kernel|" "$ROOTFS_DIR/etc/pacman.conf"
    sed -i "s|^#Color|Color|" "$ROOTFS_DIR/etc/pacman.conf"
    sed -i "s|^DownloadUser.*|#DownloadUser = alpm|" "$ROOTFS_DIR/etc/pacman.conf"
    grep -q "^DisableSandbox" "$ROOTFS_DIR/etc/pacman.conf" || sed -i "/^\[options\]/a DisableSandbox" "$ROOTFS_DIR/etc/pacman.conf"
  fi

  install -d "$ROOTFS_DIR/etc/pacman.d"
  cat > "$ROOTFS_DIR/etc/pacman.d/mirrorlist" <<'\''EOF'\''
## TB330FU-Linux Arch Linux ARM (aarch64) verified mirrors
Server = http://hu.mirror.archlinuxarm.org/$arch/$repo
Server = http://de4.mirror.archlinuxarm.org/$arch/$repo
Server = http://mi.us.mirror.archlinuxarm.org/$arch/$repo
Server = http://de.mirror.archlinuxarm.org/$arch/$repo
Server = http://gr.mirror.archlinuxarm.org/$arch/$repo
Server = https://mirror.yandex.ru/archlinux-arm/$arch/$repo
Server = http://mirror.archlinuxarm.org/$arch/$repo
EOF

  # Basic Bash interactive environment & prompt
  cat > "$ROOTFS_DIR/etc/profile.d/tb330fu.sh" <<'\''EOF'\''
export HISTSIZE=5000
export HISTFILESIZE=10000
export HISTCONTROL=ignoreboth:erasedups
if [ -n "${BASH_VERSION:-}" ]; then
  PS1="\[\033[01;36m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ "
fi
EOF
  chmod 0644 "$ROOTFS_DIR/etc/profile.d/tb330fu.sh"

  # Networking (systemd-networkd DHCP on wired/QEMU eth0/en* and static USB-C NCM usb*)
  install -d "$ROOTFS_DIR/etc/systemd/network"
  cat > "$ROOTFS_DIR/etc/systemd/network/10-usb-ncm.network" <<'\''EOF'\''
[Match]
Name=usb*

[Network]
Address=192.168.7.2/24
ConfigureWithoutCarrier=yes
IgnoreCarrierLoss=yes
EOF
  cat > "$ROOTFS_DIR/etc/systemd/network/20-wired.network" <<'\''EOF'\''
[Match]
Name=en* eth*

[Network]
DHCP=yes
EOF

  # Post-boot vendor_dlkm module loading list for physical TB330FU
  install -d "$ROOTFS_DIR/etc/modules-load.d"
  cat > "$ROOTFS_DIR/etc/modules-load.d/tb330fu.conf" <<'\''EOF'\''
wmt_drv
wlan_drv_gen4m_6768
bt_drv_connac1x
snd-soc-mt6768-afe
snd-soc-mt6358
mt6768-mt6358
snd-soc-aw883xx
mt6358-accdet
mali_kbase_mt6768_r49
musb_boost
EOF

  # Configure sshd cleanly (non-root login allowed; key auth preferred; bound to USB-NCM)
  if [ -f "$ROOTFS_DIR/etc/ssh/sshd_config" ]; then
    sed -i "s|^#\?PermitRootLogin.*|PermitRootLogin no|" "$ROOTFS_DIR/etc/ssh/sshd_config"
    sed -i "s|^#\?PasswordAuthentication.*|PasswordAuthentication yes|" "$ROOTFS_DIR/etc/ssh/sshd_config"
    install -d "$ROOTFS_DIR/etc/ssh/sshd_config.d"
    cat > "$ROOTFS_DIR/etc/ssh/sshd_config.d/10-tb330fu.conf" <<'\''EOF'\''
ListenAddress 192.168.7.2
PermitRootLogin no
PubkeyAuthentication yes
EOF
  fi
  if [ -r "$SSH_PUBKEY" ]; then
    install -d -m 0700 -o 1000 -g 1000 "$ROOTFS_DIR/home/tb330fu/.ssh"
    install -m 0600 -o 1000 -g 1000 "$SSH_PUBKEY" "$ROOTFS_DIR/home/tb330fu/.ssh/authorized_keys"
  fi

  # Persistent journald directory & 128 MiB cap (Stage 11J)
  install -d -m 2755 "$ROOTFS_DIR/var/log/journal"
  install -d -m 0755 "$ROOTFS_DIR/etc/systemd/journald.conf.d"
  cat > "$ROOTFS_DIR/etc/systemd/journald.conf.d/tb330fu.conf" <<'\''EOF'\''
[Journal]
Storage=persistent
SystemMaxUse=128M
EOF

  # Integrate stock 6.6.118 vendor modules & firmware blobs (if extracted locally)
  KMOD_REL="6.6.118-android15-8-g0393b5aebcd1-4k"
  if [ -d "$ROOT_DIR/firmware-analysis/extracted/vendor_ramdisk00/lib/modules" ]; then
    install -d "$ROOTFS_DIR/usr/lib/modules/$KMOD_REL/vendor"
    cp -a "$ROOT_DIR/firmware-analysis/extracted/vendor_ramdisk00/lib/modules/"*.ko \
      "$ROOTFS_DIR/usr/lib/modules/$KMOD_REL/vendor/" 2>/dev/null || true
    cp -a "$ROOT_DIR/firmware-analysis/extracted/vendor_dlkm/lib/modules/"*.ko \
      "$ROOTFS_DIR/usr/lib/modules/$KMOD_REL/vendor/" 2>/dev/null || true
    for sysko in rfkill.ko libarc4.ko; do
      [ -f "$ROOT_DIR/firmware-analysis/extracted/system_dlkm/lib/modules/$sysko" ] && \
        cp -a "$ROOT_DIR/firmware-analysis/extracted/system_dlkm/lib/modules/$sysko" \
          "$ROOTFS_DIR/usr/lib/modules/$KMOD_REL/vendor/"
    done
    : > "$ROOTFS_DIR/usr/lib/modules/$KMOD_REL/modules.order"
    : > "$ROOTFS_DIR/usr/lib/modules/$KMOD_REL/modules.builtin"
    if command -v depmod >/dev/null 2>&1; then
      depmod -b "$ROOTFS_DIR" "$KMOD_REL" 2>/dev/null || true
    fi
  fi
  if [ -d "$ROOT_DIR/firmware-analysis/extracted/vendor/firmware/firmware" ]; then
    install -d "$ROOTFS_DIR/usr/lib/firmware" "$ROOTFS_DIR/vendor"
    cp -a "$ROOT_DIR/firmware-analysis/extracted/vendor/firmware/firmware/"* \
      "$ROOTFS_DIR/usr/lib/firmware/"
    ln -sf ../usr/lib/firmware "$ROOTFS_DIR/vendor/firmware"
  fi

  # Install TB330FU helpers and systemd units
  if [ -x "$ROOT_DIR/build/userspace/tb330fu-devd" ]; then
    install -d "$ROOTFS_DIR/usr/local/sbin"
    install -m 0755 "$ROOT_DIR/build/userspace/tb330fu-devd" "$ROOTFS_DIR/usr/local/sbin/tb330fu-devd"
  fi
  if [ -d "$ROOT_DIR/rootfs/overlay/usr/libexec" ]; then
    install -d "$ROOTFS_DIR/usr/libexec"
    install -m 0755 "$ROOT_DIR/rootfs/overlay/usr/libexec/"* "$ROOTFS_DIR/usr/libexec/"
  fi
  if [ -d "$ROOT_DIR/rootfs/overlay/usr/local/sbin" ]; then
    install -d "$ROOTFS_DIR/usr/local/sbin"
    install -m 0755 "$ROOT_DIR/rootfs/overlay/usr/local/sbin/"* "$ROOTFS_DIR/usr/local/sbin/"
  fi
  if [ -d "$ROOT_DIR/rootfs/overlay/usr/local/bin" ]; then
    install -d "$ROOTFS_DIR/usr/local/bin"
    install -m 0755 "$ROOT_DIR/rootfs/overlay/usr/local/bin/"* "$ROOTFS_DIR/usr/local/bin/"
  fi

  install -d "$ROOTFS_DIR/etc/systemd/system" \
    "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants" \
    "$ROOTFS_DIR/etc/systemd/system/getty.target.wants" \
    "$ROOTFS_DIR/etc/systemd/system/sysinit.target.wants"

  install -m 0644 "$ROOT_DIR/systemd/"*.service "$ROOTFS_DIR/etc/systemd/system/"
  install -m 0644 "$ROOT_DIR/rootfs/overlay/etc/systemd/system/tb330fu-display.service" \
    "$ROOTFS_DIR/etc/systemd/system/tb330fu-display.service"
  install -m 0644 "$ROOT_DIR/rootfs/overlay/etc/systemd/system/tb330fu-tty.service" \
    "$ROOTFS_DIR/etc/systemd/system/tb330fu-tty.service"
  install -d "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants"
  if [ -f "$ROOT_DIR/build/stage25/tb330fu_fb.ko" ] && \
     [ -f "$ROOT_DIR/build/stage25/simpledrm.ko" ]; then
    KMOD_REL="6.6.118-android15-8-g0393b5aebcd1-4k"
    install -d "$ROOTFS_DIR/usr/local/lib/modules/$KMOD_REL/extra"
    install -m 0644 "$ROOT_DIR/build/stage25/tb330fu_fb.ko" \
      "$ROOTFS_DIR/usr/local/lib/modules/$KMOD_REL/extra/tb330fu_fb.ko"
    install -m 0644 "$ROOT_DIR/build/stage25/simpledrm.ko" \
      "$ROOTFS_DIR/usr/local/lib/modules/$KMOD_REL/extra/simpledrm.ko"
    ln -sf /etc/systemd/system/tb330fu-display.service \
      "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/tb330fu-display.service"
    ln -sf /etc/systemd/system/tb330fu-tty.service \
      "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/tb330fu-tty.service"
  else
    echo "INFO: display modules absent; installing terminal units but leaving them disabled"
  fi

  "$ROOT_DIR/scripts/build-tb330fu-tty.sh" --sysroot "$ROOTFS_DIR"

  # First-boot initialization script (fast native aarch64 SSH host keygen)
  cat > "$ROOTFS_DIR/usr/libexec/tb330fu-firstboot" <<'\''EOF'\''
#!/bin/bash
set -euo pipefail
mkdir -p /var/lib/tb330fu /run/sshd
if [ ! -f /etc/ssh/ssh_host_ed25519_key ]; then
  ssh-keygen -t ed25519 -f /etc/ssh/ssh_host_ed25519_key -N "" >/dev/null
fi
touch /var/lib/tb330fu/initialized
EOF
  chmod 0755 "$ROOTFS_DIR/usr/libexec/tb330fu-firstboot"

  cat > "$ROOTFS_DIR/etc/systemd/system/tb330fu-firstboot.service" <<'\''EOF'\''
[Unit]
Description=TB330FU-Linux first-boot initialization
ConditionPathExists=!/var/lib/tb330fu/initialized
After=local-fs.target systemd-tmpfiles-setup.service
Before=sshd.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/libexec/tb330fu-firstboot
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

  # Mask systemd-coredump units (QEMU virt minimal kernel lacks CONFIG_COREDUMP)
  for u in systemd-coredump.socket systemd-coredumpd.service systemd-coredump-register.service; do
    ln -sf /dev/null "$ROOTFS_DIR/etc/systemd/system/$u"
  done

  ln -sf /etc/systemd/system/tb330fu-firstboot.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/tb330fu-firstboot.service"
  ln -sf /etc/systemd/system/tb330fu-devd.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/tb330fu-devd.service"
  ln -sf /etc/systemd/system/tb330fu-zram.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/tb330fu-zram.service"
  ln -sf /etc/systemd/system/tb330fu-usb-ncm.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/tb330fu-usb-ncm.service"
  ln -sf /usr/lib/systemd/system/systemd-networkd.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/systemd-networkd.service"
  ln -sf /usr/lib/systemd/system/systemd-resolved.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/systemd-resolved.service"
  ln -sf /usr/lib/systemd/system/sshd.service "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/sshd.service"
  cat > "$ROOTFS_DIR/etc/systemd/system/serial-getty@ttyAMA0.service" <<'\''EOF'\''
[Unit]
Description=Serial Getty on %I
After=systemd-user-sessions.service getty-pre.target

[Service]
ExecStart=-/sbin/agetty -o '\''-p -- \u'\'' --keep-baud 115200,57600,38400,9600 - $TERM
Type=idle
Restart=always
UtmpIdentifier=%I
StandardInput=tty
StandardOutput=tty
TTYPath=/dev/%I
TTYReset=yes
TTYVHangup=yes
IgnoreSIGPIPE=no
SendSIGHUP=yes

[Install]
WantedBy=getty.target
EOF
  ln -sf /etc/systemd/system/serial-getty@ttyAMA0.service "$ROOTFS_DIR/etc/systemd/system/getty.target.wants/serial-getty@ttyAMA0.service"
  ln -sf /usr/lib/systemd/system/getty@.service "$ROOTFS_DIR/etc/systemd/system/getty.target.wants/getty@tty1.service"

  # Ensure /run, /tmp, /var/tmp, /dev, /proc, /sys exist and have safe modes
  install -d -m 0755 "$ROOTFS_DIR/dev" "$ROOTFS_DIR/proc" "$ROOTFS_DIR/sys" "$ROOTFS_DIR/run"
  install -d -m 1777 "$ROOTFS_DIR/tmp" "$ROOTFS_DIR/var/tmp"

  # Ensure /bin/sh points to bash and /sbin/init points to systemd (merged /usr)
  [ -e "$ROOTFS_DIR/usr/bin/sh" ] || ln -sf bash "$ROOTFS_DIR/usr/bin/sh"
  [ -e "$ROOTFS_DIR/usr/bin/init" ] || ln -sf ../lib/systemd/systemd "$ROOTFS_DIR/usr/bin/init"

  # Ensure /etc/resolv.conf points to systemd-resolved stub or fallback cleanly
  ln -sf ../run/systemd/resolve/stub-resolv.conf "$ROOTFS_DIR/etc/resolv.conf"

  # Deterministic /etc/fstab for native eMMC/QEMU ext4 rootfs
  cat > "$ROOTFS_DIR/etc/fstab" <<'\''EOF'\''
# TB330FU-Linux static filesystem table
UUID=7b330f01-a111-4000-8000-000000000001  /  ext4  rw,noatime  0  1
EOF

  verify_aarch64_elf() {
    local path="$1"
    local machine
    machine="$(aarch64-linux-gnu-readelf -h "$path" |
      sed -n "s/^[[:space:]]*Machine:[[:space:]]*//p")"
    if [ "$machine" != "AArch64" ]; then
      echo "ERROR: expected AArch64 ELF at $path (found ${machine:-unknown})" >&2
      return 1
    fi
  }

  for required in \
    etc/os-release \
    usr/lib/os-release \
    etc/pacman.conf \
    etc/ca-certificates/extracted/tls-ca-bundle.pem \
    etc/fonts/local.conf \
    etc/systemd/system/tb330fu-tty.service \
    usr/bin/bash \
    usr/lib/systemd/systemd \
    usr/local/bin/tb330fu-tty \
    usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf \
    usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Bold.ttf \
    usr/share/terminfo/t/tb330fu; do
    [ -s "$ROOTFS_DIR/$required" ] || {
      echo "ERROR: required rootfs file missing or empty: $required" >&2
      exit 1
    }
  done
  verify_aarch64_elf "$ROOTFS_DIR/usr/bin/bash"
  verify_aarch64_elf "$ROOTFS_DIR/usr/lib/systemd/systemd"
  verify_aarch64_elf "$ROOTFS_DIR/usr/local/bin/tb330fu-tty"
  pacman --config "$PACMAN_WORK/pacman-bootstrap.conf" \
    --root "$ROOTFS_DIR" --dbpath "$ROOTFS_DIR/var/lib/pacman" -Qi bash |
    grep -Eq "^Architecture[[:space:]]*:[[:space:]]*aarch64$"

  # Create a staged 2.5 GiB ext4 image. Publish only after every check succeeds.
  truncate -s 2560M "$OUT_IMG"
  mke2fs -t ext4 -U 7b330f01-a111-4000-8000-000000000001 \
    -L TB330FU_ROOT -d "$ROOTFS_DIR" -F -q "$OUT_IMG"
  e2fsck -fn "$OUT_IMG" >/dev/null
  # Optimize htree directories so metadata_csum has leaf checksum space
  e2fsck -fyD "$OUT_IMG"
' _ "$ROOT_DIR" "$PACMAN_WORK" "$PKG_CACHE" "$ROOTFS_DIR" "$OUT_IMG_TMP" \
  "$FONT_ARCHIVE_PKG" "${TB330FU_SSH_PUBKEY:-/home/ross/.ssh/id_ed25519_tb330fu.pub}" \
  "${PKGS[@]}"

e2fsck -fn "$OUT_IMG_TMP" >/dev/null
IMAGE_OS_RELEASE="$(debugfs -R 'cat /usr/lib/os-release' "$OUT_IMG_TMP" 2>/dev/null)"
if ! grep -Fq 'ID=tb330fu-linux' <<<"$IMAGE_OS_RELEASE"; then
  echo "ERROR: built image is missing the expected TB330FU-Linux identity" >&2
  printf 'Image /usr/lib/os-release content:\n%s\n' "$IMAGE_OS_RELEASE" >&2
  exit 1
fi
BASH_STAT="$(debugfs -R 'stat /usr/bin/bash' "$OUT_IMG_TMP" 2>&1)"
TTY_STAT="$(debugfs -R 'stat /usr/local/bin/tb330fu-tty' "$OUT_IMG_TMP" 2>&1)"
grep -q 'Inode:' <<<"$BASH_STAT" || { echo "ERROR: image lacks /usr/bin/bash" >&2; exit 1; }
grep -q 'Inode:' <<<"$TTY_STAT" || { echo "ERROR: image lacks tb330fu-tty" >&2; exit 1; }
for image_elf in bash tty; do
  if [ "$image_elf" = bash ]; then
    image_path=/usr/bin/bash
  else
    image_path=/usr/local/bin/tb330fu-tty
  fi
  extracted="$ROOTFS_DIR/.verify-image-$image_elf"
  debugfs -R "dump $image_path $extracted" "$OUT_IMG_TMP" >/dev/null 2>&1
  image_machine="$(aarch64-linux-gnu-readelf -h "$extracted" |
    sed -n 's/^[[:space:]]*Machine:[[:space:]]*//p')"
  rm -f -- "$extracted"
  if [ "$image_machine" != "AArch64" ]; then
    echo "ERROR: image contains non-AArch64 $image_path (${image_machine:-unknown})" >&2
    exit 1
  fi
done

ROOTFS_BACKUP="$ROOTFS_OUT.previous.$BUILD_ID"
if [ -e "$ROOTFS_OUT" ]; then
  if [ -e "$ROOTFS_BACKUP" ]; then
    echo "ERROR: refusing to overwrite existing backup $ROOTFS_BACKUP" >&2
    exit 1
  fi
  mv -- "$ROOTFS_OUT" "$ROOTFS_BACKUP"
fi
if ! mv -- "$ROOTFS_DIR" "$ROOTFS_OUT"; then
  if [ -d "$ROOTFS_BACKUP" ]; then
    mv -- "$ROOTFS_BACKUP" "$ROOTFS_OUT" ||
      echo "ERROR: could not restore prior rootfs from $ROOTFS_BACKUP" >&2
  fi
  echo "ERROR: could not publish staged rootfs" >&2
  exit 1
fi
if ! mv -f -- "$OUT_IMG_TMP" "$OUT_IMG"; then
  echo "ERROR: could not publish verified ext4 image; restoring previous rootfs" >&2
  if ! mv -- "$ROOTFS_OUT" "$ROOTFS_DIR"; then
    echo "ERROR: could not move staged rootfs back; preserved prior tree at $ROOTFS_BACKUP" >&2
    exit 1
  fi
  if [ -d "$ROOTFS_BACKUP" ] && ! mv -- "$ROOTFS_BACKUP" "$ROOTFS_OUT"; then
    echo "ERROR: could not restore prior rootfs; preserved it at $ROOTFS_BACKUP" >&2
    exit 1
  fi
  exit 1
fi
ROOTFS_DIR=""
OUT_IMG_TMP=""

du -sh "$ROOTFS_OUT"
ls -lh "$OUT_IMG"
sha256sum "$OUT_IMG"
if [ -d "$ROOTFS_BACKUP" ]; then
  echo "Preserved previous rootfs tree at $ROOTFS_BACKUP"
fi
echo "ARCH_ARM_ROOTFS_BUILD: VERIFIED"
