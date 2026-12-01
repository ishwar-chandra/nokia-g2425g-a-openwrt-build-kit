#!/usr/bin/env python3
"""Parse Linux kernel MTD partition lines from a UART bootlog into OpenWrt DTS format.

Example input lines from EcoNet EN7528 UART bootlog:
  0x000000000000-0x000000040000 : "bootloader"
  0x000000040000-0x000000080000 : "romfile"
  0x000000080000-0x000002080000 : "tclinux"

Usage:
  python3 scripts/parse-uart-mtd.py bootlog.txt
"""

import re
import sys
from pathlib import Path

MTD_RE = re.compile(
    r'0x([0-9a-fA-F]+)\s*-\s*0x([0-9a-fA-F]+)\s*:\s*"([^"]+)"'
)

READ_ONLY_NAMES = {"bootloader", "tcboot", "romfile", "reservearea", "art", "factory", "ri"}


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: python3 scripts/parse-uart-mtd.py <bootlog.txt>")
        return 1

    text = Path(sys.argv[1]).read_text(encoding="utf-8", errors="ignore")
    matches = MTD_RE.findall(text)

    if not matches:
        print("No kernel MTD partition lines found (expected format: 0x0000...-0x0004... : "name").")
        return 2

    print("// Generated from:", sys.argv[1])
    print("partitions {")
    print('\tcompatible = "fixed-partitions";')
    print("\t#address-cells = <1>;")
    print("\t#size-cells = <1>;\n")

    for start_hex, end_hex, name in matches:
        start = int(start_hex, 16)
        end = int(end_hex, 16)
        size = end - start
        print(f"\tpartition@{start:x} {{")
        print(f'\t\tlabel = "{name}";')
        print(f"\t\treg = <0x{start:x} 0x{size:x}>;")
        if name.lower() in READ_ONLY_NAMES:
            print("\t\tread-only;")
        if name.lower() == "tclinux":
            print("\t\teconet,enable-remap;")
        print("\t};\n")

    print("};")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
