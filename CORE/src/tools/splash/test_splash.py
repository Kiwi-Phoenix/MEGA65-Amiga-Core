import struct
import tempfile
import unittest
from pathlib import Path

from PIL import Image

import make_splash_rom as splash
import rom_to_mem


class SplashTests(unittest.TestCase):
    def test_rom_vectors_and_bitmap(self):
        image = Image.new("RGB", (320, 256), "black")
        image.putpixel((0, 0), (255, 255, 255))
        rom = splash.build_rom(image)
        self.assertEqual(len(rom), 512 * 1024)
        self.assertEqual(struct.unpack_from(">II", rom), (0x7FF00, 0xF80008))
        indexed = splash.indexed_image(image)
        expected = indexed.getpixel((0, 0))
        bitmap = 2 * splash.DATA_OFFSET
        decoded = sum(
            ((rom[bitmap + plane * splash.PLANE_SIZE] >> 7) & 1) << plane
            for plane in range(splash.PLANES)
        )
        self.assertEqual(decoded, expected)
        self.assertNotEqual(indexed.getpixel((0, 0)), indexed.getpixel((1, 0)))

    def test_bad_image_dimensions_and_alpha(self):
        with self.assertRaises(ValueError):
            splash.build_rom(Image.new("RGB", (320, 255)))
        with self.assertRaises(ValueError):
            splash.build_rom(Image.new("RGBA", (320, 256), (0, 0, 0, 0)))
        indexed = Image.new("P", (320, 256))
        indexed.info["transparency"] = 0
        with self.assertRaises(ValueError):
            splash.build_rom(indexed)

    def test_black_border_keeps_image_colours(self):
        image = Image.new("RGB", (320, 256), "black")
        for x in range(1, 32):
            image.putpixel((x, 0), ((x % 16) * 16, (x // 16) * 16, 0))
        indexed = splash.indexed_image(image)
        colours = splash.palette(indexed)
        self.assertEqual(colours[0], 0)
        for x in range(32):
            self.assertEqual(colours[indexed.getpixel((x, 0))],
                             ((x % 16) << 8) | ((x // 16) << 4))

        rom = splash.build_rom(image)
        self.assertEqual(rom[12:20], splash.move_word(0, 0xDFF180))
        self.assertIn(splash.move_word(0, 0xDFF180), rom[:splash.DATA_OFFSET])

    def test_black_border_when_all_palette_colours_are_nonblack(self):
        image = Image.new("RGB", (320, 256), (16, 16, 16))
        for x in range(32):
            image.putpixel((x, 0), ((x % 16) * 16, (x // 16 + 1) * 16, 16))
        indexed = splash.indexed_image(image)
        self.assertEqual(splash.palette(indexed)[0], 0)
        self.assertNotIn(0, {index for _, index in indexed.getcolors()})
        self.assertLessEqual(len(indexed.getcolors()), 31)

    def test_xpm_words_are_big_endian_and_exact_size(self):
        with tempfile.TemporaryDirectory() as directory:
            rom = Path(directory) / "test.rom"
            mem = Path(directory) / "test.mem"
            rom.write_bytes(bytes.fromhex("1234abcd") + bytes(rom_to_mem.ROM_SIZE - 4))
            rom_to_mem.convert(rom, mem)
            words = mem.read_text(encoding="ascii").splitlines()
            self.assertEqual(len(words), 262144)
            self.assertEqual(words[:2], ["1234", "ABCD"])
            rom.write_bytes(b"short")
            with self.assertRaises(ValueError):
                rom_to_mem.convert(rom, mem)


if __name__ == "__main__":
    unittest.main()
