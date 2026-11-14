#!/usr/bin/env python3
"""Convert a 512 KiB big-endian Amiga ROM to XPM 16-bit memory words."""

import argparse
from pathlib import Path

ROM_SIZE = 512 * 1024


def convert(source: Path, destination: Path) -> None:
    data = source.read_bytes()
    if len(data) != ROM_SIZE:
        raise ValueError(f"expected a {ROM_SIZE}-byte ROM, got {len(data)} bytes")
    with destination.open("w", encoding="ascii", newline="\n") as output:
        for offset in range(0, ROM_SIZE, 2):
            output.write(f"{data[offset]:02X}{data[offset + 1]:02X}\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rom", type=Path)
    parser.add_argument("mem", type=Path)
    args = parser.parse_args()
    convert(args.rom, args.mem)


if __name__ == "__main__":
    main()
