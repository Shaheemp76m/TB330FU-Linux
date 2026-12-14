# TB330FU `vendor_boot` v4 Offline Engineering Guide (Stage 12D / 12F)

**Status:** `VERIFIED ON HOST` (`scripts/repack-vendor-boot-v4.py`, `scripts/validate-vendor-boot-v4.sh`, `tests/test-vendor-boot-v4.sh`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Tooling

- **Repacker:** [repack-vendor-boot-v4.py](file:///home/ross/projects/TB330FU-Linux/scripts/repack-vendor-boot-v4.py)
  - Enforces `VNDRBOOT` v4 (`hdr_size=2128`, `page_size=4096`, `vrt_entry_size=108`), valid fragment types (`1=PLATFORM`, `2=RECOVERY`, `3=DLKM`), non-overlapping offsets, and `<= 64 MiB` partition ceiling.
  - Refuses to overwrite existing outputs without `--force`.
- **Validator:** [validate-vendor-boot-v4.sh](file:///home/ross/projects/TB330FU-Linux/scripts/validate-vendor-boot-v4.sh)
  - Verifies header, bounds, fragment table, SHA-256 parity of DTB, bootconfig, and all unreplaced fragments against the reference image, and runs `unpack_bootimg` round-trip extraction.
- **Test Suite:** [test-vendor-boot-v4.sh](file:///home/ross/projects/TB330FU-Linux/tests/test-vendor-boot-v4.sh) (`TEST_VENDOR_BOOT_V4_SUITE: VERIFIED`)
  - Covers synthetic valid v4, 9 negative corruption cases (truncated header/body, bad magic, bad alignment, 0 fragments, overlapping/out-of-bounds/empty fragments, unknown fragment type), working-copy no-op round-trip, and `vendor_ramdisk02` (`init_boot`) swap with `build/boot/stage1.cpio.lz4`.
