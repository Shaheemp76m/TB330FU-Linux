#!/usr/bin/env bash
set -euo pipefail

# Bootstrap a minimal Arch Linux ARM (aarch64) rootfs image for TB330FU-Linux
# using host pacman + fakeroot + mke2fs (zero sudo required, zero tablet modification).
# Output: build/archarm-rootfs.ext4
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DL_DIR="$ROOT_DIR/build/downloads"
PKG_CACHE="$DL_DIR/pkg-cache"
PACMAN_WORK="$ROOT_DIR/build/archarm-pacman"
ROOTFS_DIR="$ROOT_DIR/build/archarm-rootfs"
OUT_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"

for cmd in pacman fakeroot mke2fs e2fsck truncate df openssl systemd-sysusers sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done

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
)

mkdir -p "$PKG_CACHE" "$PACMAN_WORK/var/lib/pacman"
rm -rf "$ROOTFS_DIR"
mkdir -p "$ROOTFS_DIR/var/lib/pacman" "$ROOTFS_DIR/var/cache/pacman/pkg"

cat > "$PACMAN_WORK/pacman-bootstrap.conf" <<'EOF'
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

echo "Syncing Arch Linux ARM (aarch64) databases and downloading packages..."
fakeroot -- pacman --noconfirm --config "$PACMAN_WORK/pacman-bootstrap.conf" \
  --root "$ROOTFS_DIR" \
  --dbpath "$ROOTFS_DIR/var/lib/pacman" \
  --cachedir "$PKG_CACHE" \
  -Syw "${PKGS[@]}"

echo "Installing and configuring Arch Linux ARM rootfs under fakeroot..."
fakeroot -- bash -euo pipefail -c '
  ROOT_DIR="'"$ROOT_DIR"'"
  PACMAN_WORK="'"$PACMAN_WORK"'"
  PKG_CACHE="'"$PKG_CACHE"'"
  ROOTFS_DIR="'"$ROOTFS_DIR"'"
  OUT_IMG="'"$OUT_IMG"'"
  PKGS=('"${PKGS[*]}"')

  pacman --noconfirm --noscriptlet --config "$PACMAN_WORK/pacman-bootstrap.conf" \
    --root "$ROOTFS_DIR" \
    --dbpath "$ROOTFS_DIR/var/lib/pacman" \
    --cachedir "$PKG_CACHE" \
    -S ${PKGS[*]}

  # Populate system users/groups from installed sysusers.d definitions
  systemd-sysusers --root="$ROOTFS_DIR" || true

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
  cat > "$ROOTFS_DIR/etc/os-release" <<'\''EOF'\''
NAME="TB330FU-Linux"
PRETTY_NAME="TB330FU-Linux (Arch Linux ARM aarch64)"
ID=tb330fu-linux
ID_LIKE="archarm arch"
VERSION_ID="0.1-dev"
ANSI_COLOR="0;36"
HOME_URL="https://github.com/Shaheemp76m/TB330FU-Linux"
EOF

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
  SSH_PUBKEY="${TB330FU_SSH_PUBKEY:-/home/ross/.ssh/id_ed25519_tb330fu.pub}"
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

  # Create disposable 2.5 GiB sparse ext4 image with deterministic UUID/LABEL
  rm -f "$OUT_IMG"
  truncate -s 2560M "$OUT_IMG"
  mke2fs -t ext4 -U 7b330f01-a111-4000-8000-000000000001 -L TB330FU_ROOT -d "$ROOTFS_DIR" -F -q "$OUT_IMG"
  e2fsck -fn "$OUT_IMG" >/dev/null
  # Optimize htree directories so metadata_csum has leaf checksum space
  e2fsck -fyD "$OUT_IMG"
'

du -sh "$ROOTFS_DIR"
ls -lh "$OUT_IMG"
sha256sum "$OUT_IMG"
echo "ARCH_ARM_ROOTFS_BUILD: VERIFIED"
