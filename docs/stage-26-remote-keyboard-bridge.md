# Stage 26 — Remote Keyboard Input Bridge (`tb330fu-kbd`)

**Status:** `PHASE A HOST IMPLEMENTATION & VALIDATION COMPLETE / AWAITING APPROVAL FOR PHASE B DEPLOYMENT`
**Date:** `2026-12-15`

---

## 1. Existing Terminal Input Architecture

- [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c) renders a `120x37` landscape ANSI terminal onto `/dev/dri/card0` (`simpledrm`) and spawns `/bin/login` on a single PTY (`pty_fd` via `posix_openpt`).
- Previously, `tb330fu-tty` only read keyboard events from `/dev/input/event*` (evdev). It does not use `CONFIG_VT` or `fbcon`.

---

## 2. Chosen Bridge Architecture

```text
Laptop physical keyboard
  -> build/stage26/tb330fu-kbd (raw local tty, Ctrl+] detach)
  -> ssh -T -i ~/.ssh/id_ed25519_tb330fu tb330fu@192.168.7.2
  -> /dev/shm/stage26/tb330fu-kbd-server (unprivileged tb330fu user)
  -> /run/tb330fu-tty/input.sock (AF_UNIX, 0660 root:1000, SO_PEERCRED + framed 'K')
  -> tb330fu-tty -> existing pty_fd -> /bin/login & shell on tablet display
```

- Preserves the single `tb330fu-tty` DRM/KMS instance and `/bin/login` + PAM authentication.
- Detaching (`Ctrl+]`) or losing USB/SSH closes only the transient `cli_fd`, leaving `pty_fd` and the tablet session alive.

---

## 3. Security Model

- **Authentication & encryption:** OpenSSH over USB-NCM (`192.168.7.2:22`); no TCP listener is opened.
- **Socket isolation:** `/run/tb330fu-tty/` (`0750`, `root:1000`) and `input.sock` (`0660`, `root:1000`). `tb330fu-tty` verifies `SO_PEERCRED` (`uid == 0 || uid == 1000`).
- **Input validation:** Framed `['K', len (1..250), payload]` packets; invalid magic or `len == 0` / `len > 250` immediately disconnects the offending client without touching `pty_fd`.
- **Least privilege:** Neither laptop client (`tb330fu-kbd`) nor tablet bridge (`tb330fu-kbd-server`) uses root privileges, `/dev/uinput`, or `/dev/input/event*` injection; no shell command interpolation occurs.

---

## 4. Files Created / Modified & Build Hashes (`build/stage26/`)

- [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c) — Added `input.sock` (`SO_PEERCRED`, `'K'` framing), child zombie reaping, full OSC/DCS/APC/PM/SOS (`OSC 3008` / `OSC 0`) & charset `ESC (`/`)/`/`*`/`+` state machine + `G`/`d`/`X`/`P`/`@` CSI handling, and `--test-pty-sock` host test mode (`aarch64` SHA-256: `f8ab87e5c6bb1660a50f4537efa44135f7abaff424ca0d98e7b9d910ab888d5b`).
- [tb330fu-kbd-server.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd-server.c) — Tablet-side `tb330fu` forwarder (`aarch64` SHA-256: `5d51506e85e8d29b58ded91ae74e2cdc66fa1431380aefabf526905ada9bf5dc`).
- [tb330fu-kbd.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd.c) — Laptop client (`x86_64` SHA-256: `7c9d474598b7744cf5914897bfa588c322290ff67e06d0a44ad7e08b678fa381`).
- [test-remote-kbd.sh](file:///home/ross/projects/TB330FU-Linux/tests/test-remote-kbd.sh) — Automated host test suite.

---

## 5. Host Test Results (`./tests/test-remote-kbd.sh`)

- `TB330FU_TTY_HEADLESS_TEST: PASS (120x37 cells)`
- `Ctrl+]` client detach truncation: `PASS`
- Unix socket permissions (`660`): `PASS`
- PTY + socket end-to-end (`STAGE26_OK_ABC_123`, 300-byte sequence, UTF-8, Backspace, `Ctrl+C`, `Ctrl+Z`, arrows/F1, `OSC 3008` / `OSC 0` / `DCS` / `ESC ( B`, malformed frame rejection, disconnect + reconnect): `PASS`
- `clear` (`ESC[H ESC[J`): `PASS`
- **`TEST_REMOTE_KBD_SUITE: VERIFIED`**

---

## 6. Phase B Deployment Commands (Awaiting Approval)

```bash
# 1. Stage Stage 26 binaries in tablet RAM (/dev/shm/stage26)
ssh -i ~/.ssh/id_ed25519_tb330fu tb330fu@192.168.7.2 "mkdir -p /dev/shm/stage26"
scp -i ~/.ssh/id_ed25519_tb330fu \
  build/stage26/tb330fu-tty \
  build/stage26/tb330fu-kbd-server \
  tb330fu@192.168.7.2:/dev/shm/stage26/

# 2. Restart tb330fu-tty with the updated binary (on tablet SSH)
sudo systemctl stop tb330fu-tty
sudo systemctl reset-failed tb330fu-tty 2>/dev/null || true
sudo systemd-run --unit=tb330fu-tty --remain-after-exit /dev/shm/stage26/tb330fu-tty

# 3. Run the laptop keyboard bridge (unprivileged, on Arch laptop)
./build/stage26/tb330fu-kbd
```

**Rollback:** `sudo systemctl stop tb330fu-tty && sudo systemd-run --unit=tb330fu-tty --remain-after-exit /dev/shm/stage25/tb330fu-tty` (or `sudo rm -rf /dev/shm/stage26`).

---

## 7. Remaining Limitations

- Physical keyboard typing into `/bin/login` on the live tablet display is pending Phase B approval.
- `/dev/shm/stage26` lives in RAM (`tmpfs`) for safe testing; persistence into `rootfs` is deferred until Phase B passes.
