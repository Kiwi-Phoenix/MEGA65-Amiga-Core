#!/usr/bin/env python3
"""Build an original 512 KiB Amiga splash ROM from a 320x256 PNG."""

import argparse
from pathlib import Path
import struct

from PIL import Image, ImageDraw

WIDTH, HEIGHT, PLANES = 320, 256, 5
ROM_SIZE = 512 * 1024
ROM_BASE = 0xF80000
DATA_OFFSET = 0x400
CHIP_BASE = 0x10000
BITMAP_BASE = CHIP_BASE + DATA_OFFSET
PLANE_SIZE = WIDTH * HEIGHT // 8


def placeholder() -> Image.Image:
    image = Image.new("RGB", (WIDTH, HEIGHT), "#102040")
    draw = ImageDraw.Draw(image)
    draw.rectangle((8, 8, 311, 247), outline="#80c0f0", width=2)
    draw.rectangle((24, 80, 295, 175), fill="#204070", outline="#e0e0e0")
    draw.text((76, 105), "AMIGA FOR MEGA65", fill="white")
    draw.text((56, 132), "Add /amiga/kick.rom", fill="#ffffa0")
    return image


def indexed_image(image: Image.Image) -> Image.Image:
    if image.size != (WIDTH, HEIGHT):
        raise ValueError(f"image must be {WIDTH}x{HEIGHT}, got {image.width}x{image.height}")
    if image.convert("RGBA").getchannel("A").getextrema() != (255, 255):
        raise ValueError("image must be opaque")
    rgb = image.convert("RGB")
    rgb = rgb.point(lambda value: value & 0xF0)
    indexed = rgb.quantize(colors=1 << PLANES, method=Image.Quantize.MEDIANCUT,
                           dither=Image.Dither.NONE)
    used = {index for _, index in indexed.getcolors()}
    entries = indexed.getpalette()
    black = next((index for index in used
                  if all(value < 16 for value in entries[index * 3:index * 3 + 3])), None)
    if black is None and len(used) == 1 << PLANES:
        indexed = rgb.quantize(colors=(1 << PLANES) - 1, method=Image.Quantize.MEDIANCUT,
                               dither=Image.Dither.NONE)
        used = {index for _, index in indexed.getcolors()}
        entries = indexed.getpalette()
        black = next((index for index in used
                      if all(value < 16 for value in entries[index * 3:index * 3 + 3])), None)

    if black is not None:
        order = list(range(1 << PLANES))
        order[0], order[black] = order[black], order[0]
    else:
        order = [None] + sorted(used)

    remap = bytearray(range(256))
    new_palette = [0] * 768
    for new_index, old_index in enumerate(order):
        if old_index is not None:
            remap[old_index] = new_index
            new_palette[new_index * 3:new_index * 3 + 3] = entries[old_index * 3:old_index * 3 + 3]
    new_palette[:3] = [0, 0, 0]
    result = Image.frombytes("P", indexed.size, indexed.tobytes().translate(remap))
    result.putpalette(new_palette)
    return result


def planes(image: Image.Image) -> bytes:
    pixels = image.tobytes()
    output = bytearray(PLANE_SIZE * PLANES)
    for y in range(HEIGHT):
        for x in range(WIDTH):
            pixel = pixels[y * WIDTH + x]
            byte = y * (WIDTH // 8) + x // 8
            mask = 0x80 >> (x % 8)
            for plane in range(PLANES):
                if pixel & (1 << plane):
                    output[plane * PLANE_SIZE + byte] |= mask
    return bytes(output)


def palette(image: Image.Image) -> list[int]:
    entries = image.getpalette()
    if entries is None:
        raise ValueError("indexed image has no palette")
    entries = entries + [0] * (96 - len(entries))
    return [
        ((entries[i] >> 4) << 8) | ((entries[i + 1] >> 4) << 4) | (entries[i + 2] >> 4)
        for i in range(0, 96, 3)
    ]


def move_word(value: int, address: int) -> bytes:
    return struct.pack(">HHI", 0x33FC, value, address)


def build_rom(image: Image.Image) -> bytes:
    indexed = indexed_image(image)
    copper = bytearray()
    for plane in range(PLANES):
        address = BITMAP_BASE + plane * PLANE_SIZE
        copper += struct.pack(">HHHH", 0xE0 + plane * 4, address >> 16,
                              0xE2 + plane * 4, address & 0xFFFF)
    copper += struct.pack(">HH", 0xFFFF, 0xFFFE)
    payload = bytes(copper).ljust(DATA_OFFSET, b"\0") + planes(indexed)

    program = bytearray(struct.pack(">II", 0x0007FF00, ROM_BASE + 8))
    program += bytes.fromhex("46FC2700")  # MOVE.W #$2700,SR
    program += move_word(0, 0xDFF180)  # black background before copying the bitmap
    program += bytes.fromhex("13FC000000BFE001")  # MOVE.B #0,$BFE001 (overlay off)
    program += struct.pack(">HI", 0x207C, ROM_BASE + DATA_OFFSET)  # MOVEA.L #source,A0
    program += struct.pack(">HI", 0x227C, CHIP_BASE)  # MOVEA.L #destination,A1
    program += struct.pack(">HH", 0x303C, len(payload) // 4 - 1)
    program += bytes.fromhex("22D851C8FFFC")  # MOVE.L (A0)+,(A1)+; DBRA D0,loop

    custom = 0xDFF000
    for register, value in (
        (0x09A, 0x7FFF), (0x096, 0x7FFF),
        (0x08E, 0x2C81), (0x090, 0x2CC1), (0x092, 0x0038), (0x094, 0x00D0),
        (0x100, 0x5200), (0x102, 0), (0x104, 0), (0x108, 0), (0x10A, 0),
    ):
        program += move_word(value, custom + register)
    for index, value in enumerate(palette(indexed)):
        program += move_word(value, custom + 0x180 + 2 * index)
    for register, value in ((0x080, CHIP_BASE >> 16), (0x082, CHIP_BASE & 0xFFFF),
                            (0x088, 0), (0x096, 0x8380)):
        program += move_word(value, custom + register)
    program += bytes.fromhex("60FE")
    if len(program) > DATA_OFFSET:
        raise ValueError("boot program exceeds ROM data offset")
    rom = bytes(program).ljust(DATA_OFFSET, b"\0") + payload
    return rom.ljust(ROM_SIZE, b"\0")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="output 512 KiB .rom")
    parser.add_argument("--image", type=Path, help="opaque 320x256 PNG; omit for placeholder")
    args = parser.parse_args()
    if args.image:
        with Image.open(args.image) as image:
            if image.format != "PNG":
                raise ValueError("image must be a PNG")
            rom = build_rom(image)
    else:
        rom = build_rom(placeholder())
    args.output.write_bytes(rom)


if __name__ == "__main__":
    main()
