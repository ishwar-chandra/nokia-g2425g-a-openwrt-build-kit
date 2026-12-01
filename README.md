# Nokia G-2425G-A (`3TN00562AABA` / `G-1425G-D`) — OpenWrt EN7528 Build Recipe Kit

A self-contained build kit for compiling upstream **OpenWrt (`econet/en7528`)** firmware tailored to the external-antenna **Nokia G-2425G-A** (`HWVer: 3TN00562AABA`, PCB silkscreen `G-1425G-D 2024 02 05`), configured for **wireless repeater (WDS / 802.11s Mesh / relayd)** use.

> **Important Safety Notice:** Upstream OpenWrt merged the `econet/en7528` subtarget in February 2026 ([LEDE commit `8440e79c`](http://lists.infradead.org/pipermail/lede-commits/2026-February/029589.html)), and community support for the Nokia G-2425G-A is actively evolving ([r/homelabindia Nov 2026 showcase](https://www.reddit.com/r/homelabindia/comments/1y3r9m4/openwrt_nokia_g2425ga/)). **Always test a RAM-only `initramfs` image first** and verify your exact MTD partition layout from your UART bootlog before ever writing to SPI NAND flash.

---

## 1. Confirmed Hardware Profile (Your Unit)

| Component | Verified Hardware |
| :--- | :--- |
| **Model / HW Revision** | Nokia G-2425G-A (`3TN00562AABA`, PCB `G-1425G-D 2024 02 05`) |
| **SoC** | EcoNet / Airoha EN7528 (Dual-Core MIPS 1004Kc / `mipsel_24kc`) |
| **RAM** | 256 MB (`0x10000000`) |
| **Flash** | Winbond `W25N02KV` series — 256 MB 3.3 V SPI NAND (WSON-8 package, `U430`) |
| **5 GHz Wi-Fi** | MediaTek `MT7613BEN` (PCIe, 2×2 802.11ac, OpenWrt driver: `kmod-mt7615e`) |
| **2.4 GHz Wi-Fi** | MediaTek 2.4 GHz radio (`kmod-mt7603` / `kmod-mt7615e`) |
| **Ethernet Switch** | Internal MediaTek MT7530-class Gigabit DSA switch (4× GbE LAN) |
| **Bootloader** | `Bootbase1.1-Nov-17-2023--19:50:10` (EcoNet `tcboot`) |
| **UART Header** | 3-pin bare through-holes on back of PCB above QR sticker (3.3 V TTL, 115200 8N1) |

---

## 2. What Is Inside This Kit

- `configs/diffconfig-generic-initramfs` — Minimal `.config` seed for building a safe RAM-only `en7528_generic` initramfs image (includes LuCI + `mt76` Wi-Fi + `wpad-mesh-mbedtls`).
- `configs/diffconfig-nokia-g2425g-a-repeater` — Full `.config` seed for a dedicated `nokia_g-2425g-a` wireless-repeater build (WDS, 802.11s Mesh, `relayd`, LuCI SSL).
- `overlay/target/linux/econet/dts/en7528_nokia_g-2425g-a.dts` — Upstream-format Device Tree template modeled on the verified [DASAN H660GM-A EN7528 DTS](http://lists.infradead.org/pipermail/lede-commits/2026-February/029589.html). Fill in your exact SPI NAND partition offsets from your UART bootlog before building a flashable TRX image.
- `overlay/target/linux/econet/image/en7528.mk.snippet` — Image recipe stanza (`append-kernel | lzma | tclinux-trx`) to append to `target/linux/econet/image/en7528.mk`.
- `scripts/build-openwrt-en7528.sh` — Automated Linux/WSL2 build script (clones OpenWrt, installs feeds, applies config/overlay, compiles).
- `scripts/parse-uart-mtd.py` — Parses a captured UART bootlog (`bootlog.txt`) and generates ready-to-paste DTS `partition@` nodes from the kernel MTD table.
- `uci-repeater/setup-wireless-repeater.sh` — OpenWrt UCI script to configure 5 GHz WDS wireless repeater mode once OpenWrt is running.

---

## 3. Host Build Prerequisites (Ubuntu 22.04 / 24.04 or WSL2)

Install OpenWrt's standard build dependencies (at least **25 GB free disk space** and **8 GB RAM** recommended):

```bash
sudo apt update
sudo apt install -y build-essential clang flex bison g++ gawk \
  gcc-multilib g++-multilib gettext git libncurses5-dev libssl-dev \
  python3-setuptools rsync swig unzip zlib1g-dev file wget curl
```

---

## 4. Step-by-Step Build Workflow

### Phase A: Build the Safe RAM-Only Initramfs Image (`en7528_generic`)

Build the generic EN7528 initramfs first—this lets you test OpenWrt in RAM over UART (`xmdm` + `jump 80020000`) without modifying flash ([OpenWrt SmartFiber XP8421-B tcboot reference](https://openwrt.org/toh/smartfiber/xp8421-b)):

```bash
chmod +x scripts/build-openwrt-en7528.sh
./scripts/build-openwrt-en7528.sh --mode generic
```

Output image will appear in:
`openwrt/bin/targets/econet/en7528/`

### Phase B: Capture Your Board's Exact MTD Partition Table via UART

1. Connect your 3.3 V FT232RL USB-to-TTL adapter (**GND, TX→RX, RX→TX; leave VCC disconnected**) at **115200 8N1**.
2. Log the full cold boot to a file named `bootlog.txt`.
3. Run the included parser to generate exact DTS partition entries:

```bash
python3 scripts/parse-uart-mtd.py bootlog.txt
```

4. Paste the generated `partition@` entries into `overlay/target/linux/econet/dts/en7528_nokia_g-2425g-a.dts`, replacing the placeholder offsets.

### Phase C: Build the Board-Specific Nokia G-2425G-A Repeater Image

```bash
./scripts/build-openwrt-en7528.sh --mode nokia
```

This applies your custom DTS + `en7528.mk` device entry and compiles `openwrt-econet-en7528-nokia_g-2425g-a-squashfs-tclinux.trx`.

---

## 5. Known 2026 EcoNet EN7528 OpenWrt Caveats

- **Rootfs overlay fallback (`tmpfs`):** Upstream [OpenWrt Issue #24015](https://github.com/openwrt/openwrt/issues/24015) tracks an EN7528 issue where flashing a TRX image can fall back to non-persistent `tmpfs` if `rootfs_data` / UBIFS overlay is not aligned to the board's partition table. Always verify `df -h` and `mount` after first boot.
- **Bad Block Management Table (BMT):** EcoNet SPI NAND bootloaders use a vendor BMT (`econet,bmt; econet,bbt-table-size = <250>;`) at the end of flash ([OpenWrt Dasan H660GM-A](https://openwrt.org/toh/dasan/h660gm-a)). Never erase the bootloader or `reservearea` / factory Wi-Fi calibration partitions.
- **Wi-Fi STA stability note:** On some MediaTek `mt76` builds, long-running client (STA) mode can occasionally stall if power-save is enabled; disabling Wi-Fi power save in UCI helps stability ([koenieee EcoNet OpenWrt notes](https://github.com/koenieee/VMG8825-T50-Openwrt-support/)).

---

## 6. Key Upstream & Community References

1. [OpenWrt upstream commit `8440e79c` — `econet: en7528: add support for DASAN H660GM-A`](http://lists.infradead.org/pipermail/lede-commits/2026-February/029589.html)
2. [OpenWrt upstream commit — `en7528: split DASAN H660GM-A into Airtel and Generic variants`](http://lists.infradead.org/pipermail/lede-commits/2026-February/029770.html)
3. [cjdelisle/OpenWrt-EN7528-Builds (GitHub Actions snapshot recipe)](https://github.com/cjdelisle/OpenWrt-EN7528-Builds/blob/main/readme.md)
4. [UdayKhare09/jcow414-openwrt (EN7528 + MT7613E + MT7603E reference port)](https://github.com/UdayKhare09/jcow414-openwrt)
5. [OpenWrt Issue #24015 — EcoNet EN7528 rootfs overlay status](https://github.com/openwrt/openwrt/issues/24015)
6. [OpenWrt Wiki — Dasan H660GM-A (Airtel EN7528)](https://openwrt.org/toh/dasan/h660gm-a)
7. [OpenWrt Wiki — SmartFiber XP8421-B (EcoNet tcboot commands)](https://openwrt.org/toh/smartfiber/xp8421-b)
8. [r/homelabindia — OpenWrt Nokia G-2425G-A showcase by `@ditaryx` (Nov 2026)](https://www.reddit.com/r/homelabindia/comments/1y3r9m4/openwrt_nokia_g2425ga/)
