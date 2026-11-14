# Built-in splash ROM

The original splash ROM is a standalone 68000 program, not a Kickstart ROM.
The FPGA initializes the existing 512 KiB writable ROM store from `splash.mem`.
At startup the firmware holds the Amiga in reset and stages a complete
`/amiga/kick.rom` in the otherwise idle machine-RAM HyperRAM region. Only a
fully readable, exactly 256 KiB or 512 KiB file replaces the splash. A
correct-size corrupt file is not detected. A 256 KiB file is mirrored.

The splash uses an OCS PAL 320 x 256, five-bitplane display and a 32-colour
12-bit RGB palette. Palette colour 0 is black, giving the display a black
background and border. Supply an opaque 320 x 256 PNG. The image can use
black plus up to 31 other colours; images exceeding that palette are quantized.
Four bits per colour component are retained.

Install the image dependency and regenerate both synthesis inputs from the
repository root:

```powershell
python -m pip install -r CORE\src\tools\splash\requirements.txt
python CORE\src\tools\splash\make_splash_rom.py CORE\src\RTL\rom\splash.rom --image path\to\image.png
python CORE\src\tools\splash\rom_to_mem.py CORE\src\RTL\rom\splash.rom CORE\src\RTL\rom\splash.mem
```

Omit `--image` to generate the included placeholder. The ROM is exactly
524,288 bytes. The `.mem` file contains 262,144 big-endian 16-bit hexadecimal
words. Rebuild the FPGA bitstream after changing it. The ROM and memory image
must be regenerated together; neither contains a proprietary Kickstart.

The placeholder and loader require synthesis and hardware verification.
To repeat the fx68k boot simulation on Windows with Vivado installed, run
`CORE\src\tests\run_cpu_tests.ps1 -IncludeSplash`. This runs the normal CPU
regressions as well; the splash test copies the entire bitmap before checking
that display DMA is enabled.
