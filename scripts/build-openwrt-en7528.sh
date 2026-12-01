#!/usr/bin/env bash
set -euo pipefail

# OpenWrt EcoNet EN7528 Automated Build Script
# Usage:
#   ./scripts/build-openwrt-en7528.sh --mode generic   # Safe RAM-only initramfs
#   ./scripts/build-openwrt-en7528.sh --mode nokia     # Custom Nokia G-2425G-A TRX

MODE="generic"
OPENWRT_DIR="${OPENWRT_DIR:-./openwrt}"
JOBS="${JOBS:-$(nproc)}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode)
      MODE="$2"
      shift 2
      ;;
    --dir)
      OPENWRT_DIR="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      echo "Usage: $0 [--mode generic|nokia] [--dir ./openwrt]"
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ ! -d "$OPENWRT_DIR/.git" ]]; then
  echo "[1/5] Cloning upstream OpenWrt main branch into $OPENWRT_DIR..."
  git clone --depth=1 https://github.com/openwrt/openwrt.git "$OPENWRT_DIR"
else
  echo "[1/5] Updating existing OpenWrt checkout in $OPENWRT_DIR..."
  git -C "$OPENWRT_DIR" pull --ff-only
fi

echo "[2/5] Updating and installing OpenWrt feeds..."
(cd "$OPENWRT_DIR" && ./scripts/feeds update -a && ./scripts/feeds install -a)

if [[ "$MODE" == "nokia" ]]; then
  echo "[3/5] Applying Nokia G-2425G-A DTS and image recipe overlay..."
  cp "$KIT_ROOT/overlay/target/linux/econet/dts/en7528_nokia_g-2425g-a.dts" \
     "$OPENWRT_DIR/target/linux/econet/dts/en7528_nokia_g-2425g-a.dts"

  MK_FILE="$OPENWRT_DIR/target/linux/econet/image/en7528.mk"
  if ! grep -q "Device/nokia_g-2425g-a" "$MK_FILE"; then
    cat "$KIT_ROOT/overlay/target/linux/econet/image/en7528.mk.snippet" >> "$MK_FILE"
  fi

  cp "$KIT_ROOT/configs/diffconfig-nokia-g2425g-a-repeater" "$OPENWRT_DIR/.config"
else
  echo "[3/5] Applying en7528_generic RAM-only initramfs diffconfig..."
  cp "$KIT_ROOT/configs/diffconfig-generic-initramfs" "$OPENWRT_DIR/.config"
fi

echo "[4/5] Expanding .config with make defconfig..."
(cd "$OPENWRT_DIR" && make defconfig)

echo "[5/5] Downloading sources and building with -j${JOBS}..."
(cd "$OPENWRT_DIR" && make download -j"${JOBS}" && make -j"${JOBS}")

echo ""
echo "Build complete! Artifacts are in: $OPENWRT_DIR/bin/targets/econet/en7528/"
ls -lh "$OPENWRT_DIR/bin/targets/econet/en7528/"
