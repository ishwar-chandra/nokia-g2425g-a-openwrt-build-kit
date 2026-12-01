# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Build kit (not a standalone project) for compiling upstream OpenWrt for the Econet/Airoha EN7528 SoC, targeted at the Nokia G-2425G-A (`HWVer 3TN00562AABA`, PCB `G-1425G-D`) as a 5 GHz WDS wireless repeater. The actual OpenWrt source tree is not vendored — `scripts/build-openwrt-en7528.sh` clones it into `./openwrt/` at build time and applies the kit's configs and overlay files onto it.

## Build commands

```bash
# Safe RAM-only initramfs (en7528_generic) — test over UART without touching flash
./scripts/build-openwrt-en7528.sh --mode generic

# Board-specific Nokia TRX image
./scripts/build-openwrt-en7528.sh --mode nokia

# Env overrides
OPENWRT_DIR=./openwrt JOBS=8 ./scripts/build-openwrt-en7528.sh --mode nokia
```

Artifacts land in `$OPENWRT_DIR/bin/targets/econet/en7528/`. There is no test suite; the only verification is booting the initramfs image and inspecting the device.

The script pipeline: clone/update OpenWrt → `feeds update -a && feeds install -a` → copy overlay files (nokia mode only) and diffconfig to `.config` → `make defconfig` → `make download` → `make -j$(nproc)`.

## Architecture

The kit is three layers applied onto upstream OpenWrt:

- `configs/` — OpenWrt **diffconfigs** (fragment configs, not full `.config`). Copied to `openwrt/.config` and expanded by `make defconfig`. `generic-initramfs` selects `en7528_generic` + `CONFIG_TARGET_ROOTFS_INITRAMFS`; `nokia-g2425g-a-repeater` selects the custom device and WDS/mesh/relayd packages.
- `overlay/` — files copied into the OpenWrt tree verbatim:
  - `dts/en7528_nokia_g-2425g-a.dts` → `target/linux/econet/dts/`
  - `image/en7528.mk.snippet` → appended to `target/linux/econet/image/en7528.mk` (guarded by a `grep` for `Device/nokia_g-2425g-a`; the build never removes it on rerun)
- `scripts/` + `uci-repeater/` — host-side tooling and on-device configuration.

The DTS is a **template with placeholder partition offsets**. The real flow is: capture UART bootlog → `python3 scripts/parse-uart-mtd.py bootlog.txt` → paste generated `partition@` nodes into the DTS → build. The Kconfig symbol is `CONFIG_TARGET_econet_en7528_DEVICE_nokia_g-2425g-a`, which `make defconfig` only accepts after the DTS and image stanza exist in the tree.

`uci-repeater/setup-wireless-repeater.sh` is POSIX `sh` run **on the router**, not the host: static LAN IP, DHCP/firewall/odhcpd disabled, 5 GHz `radio1` in `mode=sta` with `wds=1` bridged to `lan`. Variables at the top must be edited by the user before running.

## Conventions / pitfalls

- Never write to SPI NAND until the initramfs image is verified — the README treats this as a hardware-safety rule. Preserve `bootloader`, `romfile`, and `reservearea` (Wi-Fi calibration) partitions.
- DTS partition `reg = <offset size>` values must match the unit's own bootlog; the shipped values are explicitly placeholders.
- `build-openwrt-en7528.sh` uses `set -euo pipefail` and resolves paths relative to its own location (`KIT_ROOT`); run it from anywhere.
- EcoNet flash quirks relevant to edits: `econet,bmt` / `econet,bbt-table-size = <250>`, and `econet,enable-remap` on the `tclinux` partition (emitted by the parser for that partition name).
- `parse-uart-mtd.py` expects kernel lines of the form `0x<start>-0x<end> : "<name>"` and marks a fixed set of names read-only (`bootloader`, `tcboot`, `romfile`, `reservearea`, `art`, `factory`, `ri`).