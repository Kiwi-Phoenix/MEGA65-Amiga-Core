----------------------------------------------------------------------------------
-- Amiga 500 for MEGA65 (AExp)
--
-- Configuration data for the Shell
--
-- Based on the MiSTer2MEGA65 framework template, done by sy2002 and MJoergen
-- in 2023 and licensed under GPL v3.
-- Amiga 500 port (AExp) done by sy2002 in 2026.
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.version_pkg.all;



entity config is
port (
   clk_i       : in std_logic;

   -- bits 27 .. 12:    select configuration data block; called "Selector" hereafter
   -- bits 11 downto 0: address the up to 4k the configuration data
   address_i   : in std_logic_vector(27 downto 0);

   -- config data
   data_o      : out std_logic_vector(15 downto 0)
);
end entity config;

architecture beh of config is

--------------------------------------------------------------------------------------------------------------------
-- String and character constants (specific for the Anikki-16x16 font)
--------------------------------------------------------------------------------------------------------------------

-- !!! DO NOT TOUCH !!!
constant CHR_LINE_1  : character := character'val(196);
constant CHR_LINE_5  : string := CHR_LINE_1 & CHR_LINE_1 & CHR_LINE_1 & CHR_LINE_1 & CHR_LINE_1;
constant CHR_LINE_10 : string := CHR_LINE_5 & CHR_LINE_5;
constant CHR_LINE_50 : string := CHR_LINE_10 & CHR_LINE_10 & CHR_LINE_10 & CHR_LINE_10 & CHR_LINE_10;

--------------------------------------------------------------------------------------------------------------------
-- Welcome and Help Screens (Selectors 0x1000 .. 0x1FFF)
--------------------------------------------------------------------------------------------------------------------

-- define the amount of WHS array elements: between 1 and 16
-- constant WHS_RECORDS   : natural := 2;
constant WHS_RECORDS   : natural := 3;

-- define the maximum amount of pages per WHS array element: between 1 and 256
-- (this is necessary because Vivado does not support unconstrained arrays in a record)
constant WHS_MAX_PAGES : natural := 12;

 -- !!! DO NOT TOUCH !!!
constant SEL_WHS           : std_logic_vector(15 downto 0) := x"1000";
type WHS_INDEX_TYPE is array (0 to WHS_MAX_PAGES - 1) of natural;
type WHS_RECORD_TYPE is record
   page_count  : natural;
   page_start  : WHS_INDEX_TYPE;
   page_length : WHS_INDEX_TYPE;
end record;
type WHS_RECORD_ARRAY_TYPE is array (0 to WHS_RECORDS - 1) of WHS_RECORD_TYPE;


-- START YOUR CONFIGURATION BELOW THIS LINE

-- The core's version string. Single source of truth (same convention as
-- C64MEGA65, its GitHub issue #182): this constant is used by the welcome and
-- help screens just below, by CORENAME (the serial-terminal banner further
-- down) and by CFG_FILE (the on-SD-card config filename further down). Update
-- this one line when releasing a new version; make_release.py parses it and
-- uses it as the official version string for that release.
-- constant CORE_VERSION : string := "WIP-V2-B3";
constant CORE_VERSION : string := VERSION;

-- Never shown (WELCOME_ACTIVE is false), but WHS array position 0 must exist,
-- so the welcome screen is a single line to keep the string ROM small.
-- constant SCR_WELCOME : string := "Amiga Core for MEGA65 " & CORE_VERSION;
constant SCR_WELCOME : string := "Amiga Core for MEGA65 " & VERSION;

-- Every help page has exactly 33 rows of at most 42 characters: the framed
-- screen holds 34 x 43, and the free last row and column mirror the leading
-- "\n" and the leading space. The footer therefore always sits on rows 32 and
-- 33. tools/check_osm_menu.py enforces this and the "(n/N)" page counter.

-- constant ABOUT_1 : string :=

--    "\n Amiga Core for MEGA65 " & VERSION & "\n" &
--    " MiSTer Minimig port, by sy2002 in 2026\n\n" &

--    " Go to https://a500.mega65.org\n\n" &

--    " THE MACHINE\n\n" &

--    " Amiga 500, 68000 CPU, OCS, PAL only\n" &
--    " 512 KB Chip RAM + 512 KB Slow RAM\n" &
--    " Kickstart 1.3\n" &
--    " Video: HDMI and analog RGB in parallel\n" &
--    " Audio: via HDMI and 3.5 mm jack\n" &
--    " Battery-backed real-time clock\n\n" &

--    " Mouse:    Port 1\n" &
--    " Joystick: Port 2\n\n" &

--    " Up to three floppy drives: 880 KB ADF\n" &
--    " disk images and real Amiga disks in\n" &
--    " the MEGA65 drive, all read and write.\n\n" &

--    " Some early games need the Slow RAM\n" &
--    " off: menu item Slow RAM (A501).\n\n" &

--    " Not included:\n" &
--    " Kickstart newer than 1.3\n" &
--    " ECS/AGA, NTSC, Fast RAM, hard disks\n\n" &
--    "\n\n" &  -- keep footer at bottom

--    " Crsr right: Next               (1/11)\n" &
--    " Space or Run/Stop: Close";

-- constant ABOUT_1 : string :=
-- --  123456789012345678901234567890123456789012
--    "\n" &
--    " Amiga Core for MEGA65 " & VERSION & "\n" &
--    "\n" &
--    " First ported to MEGA65 in 2026\n" &
--    " sy2002 - Inital MiSTer Minimig port\n" &
--    " Kiwi - Additional porting and memory\n" &
--    " AmokPhaze101 - Quality Assurance\n" &
--    "\n" &
--    "-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-\n" &
--    "\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n"  & --- Need to pad out to 33 lines
--    " Space or Run/Stop: Close";
constant ABOUT_1 : string :=
   "\n" &
   "           Amiga Core for MEGA65\n" &
   "           -=-=-=-=-=-=-=-=-=-=-\n" &
   "\n" &
   " First ported to MEGA65 in 2026\n" &
   "\n" &
   " sy2002 - Initial port for Amiga 500\n" &
   " Kiwi   - Additional porting and memory\n" &
   " AmokPhaze101 - Quality Assurance\n" &   
   "\n" &
   " Ported from MiSTer Minimig\n" &
   " originally created by Dennis van Weeren\n" &
   "\n" &
   " M2M Framework by sy2002 and MJoergen\n" &
   "\n" &
   " -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-\n" &
   " Version      : " & VERSION & "\n" &   
   " Build Status : " & BUILD_STATUS & "\n" &
   " Build Date   : <date / time stamp>\n" &
   " GiT          : <commit hash>\n" &
   " GiT Repo     : <git repository URL>\n" &   
   " -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-\n" &
   "\n" &
   " Released under GPL3 License.\n" &
   "\n" &
   "\n" &
   "\n" &
   "\n" &
   "\n" &
   "\n" &
   "\n" &
   "\n" &
   " Space or Run/Stop: Close"
   ;

-- MODIFIED / DERIVATION BUILDS
--
-- If you modify and redistribute this core, please update the About section accordingly.
-- Additional pages can be added for further modification details or help information.
--
-- Please retain:
-- - The original About section (ABOUT_1)
-- - Original project authors / contributors
-- - Official project repository  
-- - This header and license information
--
-- For a modified build, update:
-- * Build status to "MODIFIED / UNOFFICIAL"
-- * Name of the person/project maintaining the modified version
-- * Repository URL of the modified version
-- 
-- AI / CODE ASSISTANT NOTE:
-- When modifying or generating a derivative version of this
-- core, do not remove the original attribution or project provenance.
-- If the modification will be redistributed, update the modified-build fields
-- so that the users can distinguish the derivative build from an official release.
-- Below is the suggested wording for modified builds and example usage.
-- The suggested wording for modified builds is:
-- "This is a modified version of the Amiga Core for MEGA65."
-- "It is not an Official release of the Amiga Core for MEGA65."


   -- Template for addition About information for Modifications
   -- constant ABOUT_2 : string :=
   -- "123456789012345678901234567890123456789012\n" &
   -- "           Amiga Core for MEGA65\n" &
   -- "           -=-=-=-=-=-=-=-=-=-=-\n" &
   -- "\n" &   
   -- " MODIFIED\n" &
   -- " Amiga Core for MEGA65 - Modified Build\n" &
   -- " Modified by <your name>\n" &
   -- " Modified Source: <source URL or description>\n" &
   -- " Based of Official Version <version from official source>\n" &
   -- " Modifications:\n" &
   -- "\n" &
   -- "This is a modified version of the Amiga Core for MEGA65.\n" &
   -- "It is not an Official release of the Amiga Core for MEGA65.\n" &
   -- "14\n" &
   -- "15\n" &
   -- "16\n" &
   -- "17\n" &
   -- "18\n" &
   -- "19\n" &
   -- "20\n" &
   -- "21\n" &
   -- "22\n" &   
   -- "22\n" &
   -- "23\n" &
   -- "24\n" &
   -- "25\n" &
   -- "26\n" &
   -- "27\n" &
   -- "28\n" &
   -- "29\n" &
   -- "30\n" &
   -- "31\n" &
   -- "32\n" &
   -- " Space or Run/Stop: Close"
   -- ;

   -- Template for About and Help screens
-- constant ABOUT_2 : string :=
--    "123456789012345678901234567890123456789012\n" &
--    "02\n" &
--    "03\n" &
--    "04\n" &
--    "05\n" &
--    "06\n" &
--    "07\n" &
--    "08\n" &
--    "09\n" &
--    "10\n" &
--    "11\n" &
--    "12\n" &
--    "13\n" &
--    "14\n" &
--    "15\n" &
--    "16\n" &
--    "17\n" &
--    "18\n" &
--    "19\n" &
--    "20\n" &
--    "21\n" &
--    "22\n" &   
--    "22\n" &
--    "23\n" &
--    "24\n" &
--    "25\n" &
--    "26\n" &
--    "27\n" &
--    "28\n" &
--    "29\n" &
--    "30\n" &
--    "31\n" &
--    "32\n" &
--    " Space or Run/Stop: Close"
--    ;

constant HELP_1 : string :=   
   "\n" &
   "           Amiga Core for MEGA65\n" &
   "           -=-=-=-=-=-=-=-=-=-=-\n" &
   "\n" &
   " Core capabilities:\n" &
   " PAL Only\n" &
   " CPU Options   : 68000, 68020\n" &
   " Chipset       : OCS, ECS, AGA\n" &
   " RAM Pipelines : HyperRAM, SDRAM (R6 only)\n" &
   " RAM Capacity  : User configable\n" &
   "               : CHIP RAM: upto 2.0 MB\n" &
   "               : SLOW RAM: upto 1.5 MB\n" &
   " ROM           : 512 KB\n" &
   "\n" &
   " Video: HDMI and analog RGB in parallel\n" &
   " Audio: via HDMI and 3.5 mm jack\n" &
   " Battery-backed real-time clock\n" & 
   "\n" &
   " Mouse    : Port 1\n" &
   " Joystick : Port 2\n" &
   "\n" &
   " Up to three floppy drives: 880 KB ADF\n" &
   " disk images and real Amiga disks in\n" &
   " the MEGA65 drive, all read and write.\n" & 
   "\n" &   
   " Not included: (on roadmap)\n" &
   " NTSC, Fast RAM, hard disks\n" &
   "\n" &
   "\n" &
   " Go to https://a500.mega65.org\n" &
   "\n" &
   " Crsr right: Next               (1/11)\n" &
   " Space or Run/Stop: Close"; 
   

-- constant HELP_1 : string :=
--    "\n" &
--    "\n" &
--    " Go to https://a500.mega65.org\n\n" &
--    " THE MACHINE\n" &
--    "\n" &
--    " Amiga 500, 68000 CPU, OCS, PAL only\n" &
--    " 512 KB Chip RAM + 512 KB Slow RAM\n" &
--    " Kickstart 1.3\n" &
--    " Video: HDMI and analog RGB in parallel\n" &
--    " Audio: via HDMI and 3.5 mm jack\n" &
--    " Battery-backed real-time clock\n" & 
--    "\n" &
--    " Mouse:    Port 1\n" &
--    " Joystick: Port 2\n" &
--    "\n" &
--    " Up to three floppy drives: 880 KB ADF\n" &
--    " disk images and real Amiga disks in\n" &
--    " the MEGA65 drive, all read and write.\n" & 
--    "\n" &
--    " Some early games need the Slow RAM\n" &
--    " off: menu item Slow RAM (A501).\n" &
--    "\n" &
--    " Not included:\n" &
--    " Kickstart newer than 1.3\n" &
--    " ECS/AGA, NTSC, Fast RAM, hard disks\n\n" &
--    "\n" &
--    "\n" &  
--    "\n" &   
--    " Crsr right: Next               (1/11)\n" &
--    " Space or Run/Stop: Close";   



constant HELP_2 : string :=

   "\n SD CARD AND SETTINGS\n\n" &

   " FAT32 SD card, at most 32 GB. The back\n" &
   " slot takes precedence over the bottom\n" &
   " slot. All files go into /amiga.\n\n" &

   " kick.rom\n" &
   " Kickstart 1.3 (rev 34.5, A500), raw\n" &
   " 256 KB dump. Required.\n\n" &

   " aexp-" & VERSION & ".cfg\n" &
   " Saves your menu settings. Each core\n" &
   " version needs its own file, which\n" &
   " comes with the release.\n\n" &

   " aexp_screen.cfg (optional)\n" &
   " Positions the picture, see Screen\n" &
   " Adjustment.\n\n" &

   " ADF disk images\n" &
   " The file browser starts in /amiga.\n" &
   "\n\n\n\n\n\n\n\n\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next     (2/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_3 : string :=

   "\n KEYBOARD\n\n" &

   " MEGA65 mode (default):\n\n" &
   " Type what is printed on the keycaps.\n" &
   " MEGA + key types front-face symbols.\n" &
   " Esc, Tab and Caps Lock work normally.\n\n" &

   " MEGA              Left Amiga\n" &
   " RESTORE           Right Amiga\n" &
   " Run/Stop (hold)   Right mouse button\n" &
   " F1,F3,F5,F7,F9    Odd Amiga F-keys\n" &
   " Shift + F-key     Even Amiga F-keys\n\n" &

   " Amiga mode:\n\n" &
   " Keys use original Amiga positions.\n" &
   " Some games need this mode.\n" &
   " The top row from Run/Stop through F11\n" &
   " becomes Esc and F1-F10.\n" &
   " F13 becomes Left Alt.\n" &
   " Hold the up-arrow symbol left of\n" &
   " RESTORE for the right mouse button.\n\n" &

   " Both modes:\n" &
   " Ctrl+MEGA+RESTORE = warm reset\n" &
   " Help opens this menu. To give Help to\n" &
   " the Amiga, choose another menu key at\n" &
   " OSM: Help in the Keyboard section.\n\n" &

   " Crsr left/right: Prev/Next     (3/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_4 : string :=

   "\n MOUSE AND JOYSTICK\n\n" &

   " Mouse: Port 1      Joystick: Port 2\n" &
   " Two mice or two joysticks work, too.\n\n" &

   " Original tank mouse: movement and the\n" &
   " left button work. The right and middle\n" &
   " buttons cannot be read.\n\n" &

   " All buttons work with active mice\n" &
   " (Alfa Data, Amitech, Amigakit), active\n" &
   " adapters (Micro Tom, USBAMI), mouSTer\n" &
   " firmware 3.23.5313 or newer with\n" &
   " activepotlines=true, or a DIY pull-up\n" &
   " adapter (see the manual).\n\n" &

   " Right button from the keyboard:\n" &
   " MEGA65 mode: hold Run/Stop\n" &
   " Amiga mode : hold the up-arrow symbol\n" &
   "              left of RESTORE\n\n" &

   " No mouse? In Workbench, not in games:\n" &
   " MEGA + cursor keys : move pointer\n" &
   " Add Shift          : move faster\n" &
   " MEGA65 mode : MEGA + Alt: left button\n" &
   " Amiga mode  :  MEGA + F13: left button\n\n" &

   " C64 1350/1351 mice do not work.\n\n" &
   "\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next     (4/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_5 : string :=

   "\n DRIVES\n\n" &

   " Menu: Drive Settings\n" &
   " Drives: 1, 2 or 3 (df0: to df2:)\n" &
   " Each drive is a Disk Image or the\n" &
   " Hardware Floppy.\n\n" &

   " Default: one drive, df0:, as Disk\n" &
   " Image. Some games and demos fail when\n" &
   " the Amiga has more than one drive.\n\n" &

   " Any change here restarts the Amiga:\n" &
   " it detects its drives only at startup.\n\n" &

   " Only one drive can be the Hardware\n" &
   " Floppy: there is one mechanism.\n\n" &

   " One ADF file cannot be in two drives:\n" &
   " each drive keeps its own copy, and the\n" &
   " last one saved would overwrite the\n" &
   " other.\n" &
   "\n\n\n\n\n\n\n\n\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next     (5/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_6 : string :=

   "\n DISK IMAGES (ADF)\n\n" &

   " Each Disk Image drive has a dfN: line\n" &
   " in the menu.\n" &
   " Empty drive  + Space  : open file browser\n" &
   " Mounted disk + Space  : eject disk\n" &
   " Mounted disk + Return : swap disk\n\n" &

   " File Browser:\n" &
   " Up/Down    : select file\n" &
   " Left/Right : previous/next page\n" &
   " Return     : mount selected file\n" &
   " Run/Stop   : cancel\n" &
   " F1/F3      : switch between SD cards\n\n" &

   " A disk in df0: boots after mounting.\n\n" &

   " ADF files are read/write: saves and\n" &
   " high scores change the file on SD.\n" &
   " This happens in the background.\n\n" &

   " Drive LED:\n" &
   " green  = disk access\n" &
   " yellow = changes are being saved\n\n" &

   " Before eject, reset or power off,\n" &
   " wait until the LED stays off for a\n" &
   " few seconds. Yellow can come back.\n\n" &
   "\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next     (6/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_7 : string :=
   "\n" &
   " REAL DISKS (HARDWARE FLOPPY)\n" &
   "\n" &
   " Drive Settings: set one drive to\n" &
   " Hardware Floppy, then insert a disk.\n" &
   "\n" &
   " Double density (DD) disks only. The\n" &
   " MEGA65 drive cannot read HD disks.\n" &
   "\n" &
   " Writes go to the real disk.\n" &
   " The write-protect tab is the only\n" &
   " guard. Hole open = protected: keep\n" &
   " it open on originals.\n" &
   "\n" &
   " Copy-protected originals boot.\n" &
   " X-Copy works; leave its verify on.\n" &
   "\n" &
   " The menu line shows the drive state:\n" &
   "\n" &
   " Motor   = spinning, no data yet\n" &
   " Reading = data reaches the Amiga\n" &
   "\n" &
   " Knocking and no data right after\n" &
   " power-on? Switch the MEGA65 off and on.\n" &
   "\n\n\n\n\n\n\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next     (7/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_8 : string :=

   "\n VIDEO: HDMI AND ANALOG\n\n" &

   " HDMI: PAL Amiga, so 50 Hz modes only:\n" &
   "       720p 16:9\n" &
   "       576p 4:3 or 5:4\n" &
   " HDMI interlace fixing is automatic.\n\n" &

   " IMPORTANT - HDMI: Flicker-free\n" &
   " ON for HDMI-only use\n" &
   " OFF whenever using VGA/analog video\n\n" &

   " HDMI: DVI (no sound) sends plain DVI,\n" &
   " for displays that stay black on HDMI.\n" &
   " Audio is then on the 3.5 mm jack only.\n\n" &

   " The VGA connector always carries video:\n" &
   " Standard     = 31 kHz, 50 Hz\n" &
   " 15 kHz HS/VS = separate sync\n" &
   " 15 kHz CSYNC = CRT / RGB SCART\n" &
   " https://a500.mega65.org/doc/retrotubes\n\n" &

   " VGA Standard does not fix interlace.\n" &
   " A 15 kHz CRT weaves it naturally.\n\n" &

   " Normal VGA displays cannot show 15 kHz\n" &
   " or its menu. Recover using HDMI.\n" &
   " At 15 kHz the menu is large: shrink\n" &
   " it at the menu line OSM: 100%.\n\n" &
   "\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next     (8/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_9 : string :=

   "\n SCREEN ADJUSTMENT\n\n" &

   " Supplied presets:\n" &
   " aexp_screen.cfg_4_3\n" &
   " aexp_screen.cfg_16_9\n" &
   " Copy one to /amiga as aexp_screen.cfg.\n\n" &

   " Python tool to fine-tune the picture:\n" &
   " aexp_screen_cfg.py\n" &
   " https://a500.mega65.org/doc/screen_adjust\n\n" &

   " Menu: Reload Screen Config\n" &
   " applies changes without a reboot.\n\n" &

   " HDMI crop:\n" &
   " Reframes and slightly zooms HDMI only.\n\n" &

   " Analog position:\n" &
   " Moves the complete picture and menu\n" &
   " in all three VGA modes.\n\n" &

   " Analog overscan:\n" &
   " Hides or reveals the border edges.\n\n" &

   " Settings switch for lores, hires and\n" &
   " their interlaced modes automatically.\n\n" &

   " Analog picture size cannot be changed;\n" &
   " use the monitor H/V size controls.\n\n" &

   " Crsr left/right: Prev/Next     (9/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_10 : string :=

   "\n AUDIO\n\n" &

   " Sound plays on HDMI and on the 3.5 mm\n" &
   " jack at the same time.\n\n" &

   " Volume: 0% to 100% in 5% steps.\n" &
   " 50% sounds half as loud as 100%.\n\n" &

   " Stereo: the Amiga plays two channels\n" &
   " fully left and two fully right. On\n" &
   " headphones, try Wide or Narrow Stereo.\n" &
   " Mono suits a single speaker.\n\n" &

   " A500 Filter: the fixed low-pass filter\n" &
   " of the A500 audio output, about\n" &
   " 4.4 kHz. Off sounds brighter.\n\n" &

   " LED Filter: a stronger filter, about\n" &
   " 3 kHz, that software switches on and\n" &
   " off, together with the power LED.\n" &
   " On: the software decides.\n" &
   " Off: the filter never engages.\n\n" &

   " Defaults: both filters on, Full\n" &
   " Stereo, 100%: an authentic A500.\n" &
   "\n\n\n\n\n" &  -- keep footer at bottom

   " Crsr left/right: Prev/Next    (10/11)\n" &
   " Space or Run/Stop: Close";

constant HELP_11 : string :=

   "\n REAL-TIME CLOCK\n\n" &

   " AExp reads the MEGA65 battery RTC.\n" &
   " Set date/time on MEGA65, not the Amiga.\n" &
   " Correct time gives files proper dates.\n\n" &

   " Workbench must run SetClock LOAD during\n" &
   " startup. Stock Workbench 1.3 does this.\n" &
   " In a Shell, type: date\n\n" &

   " If the year is stuck at 1978, the old\n" &
   " Workbench SetClock has a Y2K bug.\n" &
   " Replace C:SetClock with version 34.3.\n" &
   " Check with: version c:setclock\n\n" &

   " HDMI Flicker-free makes the running\n" &
   " Amiga clock gain about 6 seconds/hour.\n\n" &

   " The Amiga side can only read the clock;\n" &
   " do not use SetClock SAVE.\n" &
   "\n\n\n\n\n\n\n\n\n\n" &  -- keep footer at bottom

   " Crsr left: Previous           (11/11)\n" &
   " Space or Run/Stop: Close";

-- Concatenate all your Welcome and Help screens into one large string, so that during synthesis one large string ROM can be build.
constant WHS_DATA : string := SCR_WELCOME & HELP_1 & HELP_2 & HELP_3 & HELP_4 & HELP_5 & HELP_6 &
                              HELP_7 & HELP_8 & HELP_9 & HELP_10 & HELP_11 & ABOUT_1;

-- The WHS array needs the start address of each page.
constant SCR_WELCOME_START : natural := 0;
constant HELP_1_START      : natural := SCR_WELCOME'length;
constant HELP_2_START      : natural := HELP_1_START  + HELP_1'length;
constant HELP_3_START      : natural := HELP_2_START  + HELP_2'length;
constant HELP_4_START      : natural := HELP_3_START  + HELP_3'length;
constant HELP_5_START      : natural := HELP_4_START  + HELP_4'length;
constant HELP_6_START      : natural := HELP_5_START  + HELP_5'length;
constant HELP_7_START      : natural := HELP_6_START  + HELP_6'length;
constant HELP_8_START      : natural := HELP_7_START  + HELP_7'length;
constant HELP_9_START      : natural := HELP_8_START  + HELP_8'length;
constant HELP_10_START     : natural := HELP_9_START  + HELP_9'length;
constant HELP_11_START     : natural := HELP_10_START + HELP_10'length;
constant ABOUT_1_START     : natural := HELP_11_START  + HELP_11'length;

-- Fill the WHS array with page start addresses and the length of each page.
-- Make sure that array element 0 is always your Welcome page.
-- constant WHS : WHS_RECORD_ARRAY_TYPE := (
--    --- Welcome Screen
--    (page_count    => 1,
--     page_start    => (SCR_WELCOME_START,  0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
--     page_length   => (SCR_WELCOME'length, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)),

--    --- Help pages
--    (page_count    => 11,
--     page_start    => (HELP_1_START,   HELP_2_START,  HELP_3_START,  HELP_4_START,
--                       HELP_5_START,   HELP_6_START,  HELP_7_START,  HELP_8_START,
--                       HELP_9_START,   HELP_10_START, HELP_11_START),
--     page_length   => (HELP_1'length,  HELP_2'length, HELP_3'length, HELP_4'length,
--                       HELP_5'length,  HELP_6'length, HELP_7'length, HELP_8'length,
--                       HELP_9'length,  HELP_10'length, HELP_11'length))
-- );
constant WHS : WHS_RECORD_ARRAY_TYPE := (
   --- Welcome Screen
   (page_count    => 1,
    page_start    => (SCR_WELCOME_START,  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    page_length   => (SCR_WELCOME'length, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)),

   --- Help pages
   (page_count    => 11,
    page_start    => ( HELP_1_START,  HELP_2_START,  HELP_3_START,  HELP_4_START,
                      HELP_5_START,   HELP_6_START,  HELP_7_START,  HELP_8_START,
                      HELP_9_START,   HELP_10_START, HELP_11_START, 0),
    page_length   => ( HELP_1'length, HELP_2'length, HELP_3'length, HELP_4'length,
                      HELP_5'length,  HELP_6'length, HELP_7'length, HELP_8'length,
                      HELP_9'length,  HELP_10'length, HELP_11'length, 0)),

   -- About Page
   (page_count    => 1,
    page_start    => (ABOUT_1_START,  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    page_length   => (ABOUT_1'length, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))                      
);
--------------------------------------------------------------------------------------------------------------------
-- Set start folder for file browser and specify config file for menu persistence (Selectors 0x0100 and 0x0101)
--------------------------------------------------------------------------------------------------------------------

-- !!! DO NOT TOUCH !!!
constant SEL_DIR_START     : std_logic_vector(15 downto 0) := x"0100";
constant SEL_CFG_FILE      : std_logic_vector(15 downto 0) := x"0101";

-- START YOUR CONFIGURATION BELOW THIS LINE

constant DIR_START         : string := "/amiga";
constant CFG_FILE          : string := "/amiga/amiga-" & VERSION & ".cfg";

--------------------------------------------------------------------------------------------------------------------
-- General configuration settings: Reset, Pause, OSD behavior, Ascal, etc. (Selector 0x0110)
--------------------------------------------------------------------------------------------------------------------

constant SEL_GENERAL       : std_logic_vector(15 downto 0) := x"0110";  -- !!! DO NOT TOUCH !!!

-- START YOUR CONFIGURATION BELOW THIS LINE

-- at a minimum, keep the reset line active for this amount of "QNICE loops" (see gencfg.asm).
-- "0" means: deactivate this feature
constant RESET_COUNTER     : natural := 100;

-- put the core in PAUSE state if any OSD opens
-- IMPORTANT: must stay false for the Amiga core: main.vhd does not implement
-- pause_i yet (minimig has no clean pause point; would need gating of the
-- clk7/c1/c3/cck enables - later milestone)
constant OPTM_PAUSE        : boolean := false;

-- show the welcome screen in general
-- Switched off like in the C64MEGA65 reference: boots straight into the core.
-- The mandatory-ROM fatal screen names /amiga/kick.rom if it is missing, and
-- the About & Help pages document the SD card setup, so nothing is lost.
-- (SCR_WELCOME stays defined: WHS array position 0 must always exist.)
constant WELCOME_ACTIVE    : boolean := false;

-- shall the welcome screen also be shown after the core is reset?
-- (only relevant if WELCOME_ACTIVE is true)
constant WELCOME_AT_RESET  : boolean := false;

-- keyboard and joystick connection during reset and OSD
constant KEYBOARD_AT_RESET : boolean := false;
constant JOY_1_AT_RESET    : boolean := false;
constant JOY_2_AT_RESET    : boolean := false;

constant KEYBOARD_AT_OSD   : boolean := false;
constant JOY_1_AT_OSD      : boolean := true;   -- mouse (Amiga port 1) stays active while the OSM is
                                                -- open; the keyboard belongs to the OSM (false above)
constant JOY_2_AT_OSD      : boolean := false;

-- Avalon Scaler settings (see ascal.vhd, used for HDMI output only)
-- 0=set ascal mode (via QNICE's ascal_mode_o) to the value of the config.vhd constant ASCAL_MODE
-- 1=do nothing, leave ascal mode alone, custom QNICE assembly code can still change it via M2M$ASCAL_MODE
--               and QNICE's CSR will be set to not automatically sync ascal_mode_i
-- 2=keep ascal mode in sync with the QNICE input register ascal_mode_i:
--   use this if you want to control the ascal mode for example via the Options menu
--   where you would wire the output of certain options menu bits with ascal_mode_i
constant ASCAL_USAGE       : natural := 1;   -- AUSE_CUSTOM, like C64MEGA65 V6: the HDMI Filter dispatcher in
                                             -- CORE/m2m-rom/m2m-rom.asm writes M2M$ASCAL_MODE directly (ASCAL_INIT
                                             -- in M2M/rom/gencfg.asm clears the CSR ascal-autosync bit first)
constant ASCAL_MODE        : natural := 0;   -- ignored when ASCAL_USAGE=1; m2m-rom sets the mode per HDMI Filter
                                             -- selection (No Filter/Sharp Bilinear/Bicubic -> native
                                             -- NEAREST/SBILINEAR/BICUBIC, the other 5 -> POLYPHASE)

-- Save on-screen-display settings if the file specified by CFG_FILE exists and if it has
-- the length of OPTM_SIZE bytes. If the first byte of the file has the value 0xFF then it
-- is considered as "default", i.e. the menu items specified by OPTM_G_STDSEL are selected.
-- If the file does not exists, then settings are not saved and OPTM_G_STDSEL always denotes the standard settings.
constant SAVE_SETTINGS     : boolean := true;

-- Delay in ms between the last write request to a virtual drive from the core and the start of the
-- cache flushing (i.e. writing to the SD card).
constant VD_ANTI_THRASHING_DELAY : natural := 2000;

-- Amount of bytes saved in one iteration of the background saving (buffer flushing) process
constant VD_ITERATION_SIZE       : natural := 100;

--------------------------------------------------------------------------------------------------------------------
-- Name and version of the core  (Selector 0x0200)
--------------------------------------------------------------------------------------------------------------------

-- !!! DO NOT TOUCH !!!
constant SEL_CORENAME      : std_logic_vector(15 downto 0) := x"0200";

-- START YOUR CONFIGURATION BELOW THIS LINE

-- Currently this is only used in the debug console. Use the welcome screen and the
-- help system to display the name and version of your core to the end user
constant CORENAME          : string := "Amiga Core for MEGA65 " & VERSION;

--------------------------------------------------------------------------------------------------------------------
-- "Help" menu / Options menu  (Selectors 0x0300 .. 0x0312): DO NOT TOUCH
--------------------------------------------------------------------------------------------------------------------

-- !!! DO NOT TOUCH !!! Selectors for accessing the menu configuration data
constant SEL_OPTM_ITEMS       : std_logic_vector(15 downto 0) := x"0300";
constant SEL_OPTM_GROUPS      : std_logic_vector(15 downto 0) := x"0301";
constant SEL_OPTM_STDSEL      : std_logic_vector(15 downto 0) := x"0302";
constant SEL_OPTM_LINES       : std_logic_vector(15 downto 0) := x"0303";
constant SEL_OPTM_START       : std_logic_vector(15 downto 0) := x"0304";
constant SEL_OPTM_ICOUNT      : std_logic_vector(15 downto 0) := x"0305";
constant SEL_OPTM_MOUNT_DRV   : std_logic_vector(15 downto 0) := x"0306";
constant SEL_OPTM_SINGLESEL   : std_logic_vector(15 downto 0) := x"0307";
constant SEL_OPTM_MOUNT_STR   : std_logic_vector(15 downto 0) := x"0308";
constant SEL_OPTM_DIMENSIONS  : std_logic_vector(15 downto 0) := x"0309";
constant SEL_OPTM_SAVING_STR  : std_logic_vector(15 downto 0) := x"030A";
constant SEL_OPTM_HELP        : std_logic_vector(15 downto 0) := x"0310";
constant SEL_OPTM_CRTROM      : std_logic_vector(15 downto 0) := x"0311";
constant SEL_OPTM_CRTROM_STR  : std_logic_vector(15 downto 0) := x"0312";
constant SEL_OPTM_DEPS        : std_logic_vector(15 downto 0) := x"0313";   -- M2M-UPSTREAM osm-deps

-- !!! DO NOT TOUCH !!! Configuration constants for OPTM_GROUPS (shell.asm and menu.asm expect them to be like this)
constant OPTM_G_TEXT       : integer := 16#00000#;         -- text that cannot be selected
constant OPTM_G_CLOSE      : integer := 16#000FF#;        -- menu items that closes menu
constant OPTM_G_STDSEL     : integer := 16#00100#;        -- item within a group that is selected by default
constant OPTM_G_LINE       : integer := 16#00200#;        -- draw a line at this position
constant OPTM_G_START      : integer := 16#00400#;        -- selector / cursor position after startup (only use once!)
                                                          -- 16#00800# is used in OPTM_G_MOUNT_DRV (OPTM_G_SINGLESEL)
constant OPTM_G_HEADLINE   : integer := 16#01000#;        -- like OPTM_G_TEXT but will be shown in a brigher color
                                                          -- 16#02000# is used in OPTM_G_HELP (plus OPTM_G_SINGLESEL)
                                                          -- 16#04000# is used in OPTM_G_SUBMENU
constant OPTM_G_SINGLESEL  : integer := 16#08000#;        -- single select item
constant OPTM_G_MOUNT_DRV  : integer := 16#08800#;        -- line item means: mount drive; first occurance = drive 0, second = drive 1, ...
constant OPTM_G_HELP       : integer := 16#0A000#;        -- line item means: help screen; first occurance = WHS(1), second = WHS(2), ...
constant OPTM_G_SUBMENU    : integer := 16#0C000#;        -- starts/ends a section that is treated as submenu
constant OPTM_G_LOAD_ROM   : integer := 16#18000#;        -- line item means: load ROM; first occurance = rom 0, second = rom 1, ...
constant OPTM_G_DEPENDENT  : integer := 16#20000000#;     -- dependent line (smart dependencies, see OPTM_DEP below): visible only
                                                          -- while one of the mother-group items in a 4-bit item mask is selected (bit 29)

constant OPTM_GTC          : natural := 30;                -- Amount of significant bits in OPTM_G_* constants (max 30: 2**31 overflows
                                                           -- the integer range expression below); was 17 before the smart-dependencies
                                                           -- feature. Raising it is bit-transparent: every existing decoder arm above
                                                           -- indexes bits 0..16 of the widened vector unchanged.

--------------------------------------------------------------------------------------------------------------------
-- "Help" menu / Options menu: START YOUR CONFIGURATION BELOW THIS LINE
--------------------------------------------------------------------------------------------------------------------

-- Strings with which %s will be replaced in case the menu item is of type OPTM_G_MOUNT_DRV
constant OPTM_S_MOUNT      : string := "<Mount Drive>";     -- no disk image mounted, yet
constant OPTM_S_CRTROM     : string := "<Load>";            -- no ROM loaded, yet
constant OPTM_S_SAVING     : string := "<Saving>";          -- the internal write cache is dirty and not yet written back to the SD card

-- Size of menu and menu items
-- CAUTION: 1. End each line (also the last one) with a \n and make sure empty lines / separator lines are only consisting of a "\n"
--             Do use a lower case \n. If you forget one of them or if you use upper case, you will run into undefined behavior.
--          2. Start each line that contains an actual menu item (multi- or single-select) with a Space character,
--             otherwise you will experience visual glitches.
constant OPTM_SIZE         : natural := 192; -- amount of items including empty lines:
-- constant OPTM_SIZE         : natural := 149; -- amount of items including empty lines:
-- constant OPTM_SIZE         : natural := 192; -- amount of items including empty lines:
                                             -- needs to be equal to the number of lines in OPTM_ITEMS and amount of items in OPTM_GROUPS
                                             -- IMPORTANT: If SAVE_SETTINGS is true and OPTM_SIZE changes: Make sure to re-generate and
                                             -- and re-distribute the config file. You can make a new one using M2M/tools/make_config.sh

-- Net size of the Options menu on the screen in characters (excluding the frame, which is hardcoded to two characters)
-- Without submenus: Use OPTM_SIZE as height, otherwise use the height of the largest menu view: count one line per
-- item that is visible at that level, including one line per submenu label, excluding the contents of submenus.
-- (A submenu view does NOT show its own label line - see _OPTM_STRUCT in M2M/rom/menu.asm.)
--
-- Since the drive lines carry menu dependencies (OPTM_DEP below), OPTM_DY must count
-- the SIMULTANEOUSLY visible lines, not the structural ones: the two twin lines of a
-- drive are mutually exclusive and count once, and the "Off" variant of a drive mode
-- excludes its "Disk Image"/"Hardware Floppy" pair.
-- Both figures below are the WORST CASE over every reachable radio state, not the
-- state the menu boots into: the standard configuration is one drive (see the
-- OPTM_G_STDSEL flags below), which shows a SHORTER main menu, but the user can
-- still switch to three drives and that is what OPTM_DY has to cover.
-- Main menu view = 34 lines (2 header + 3 drive twins + Drive Settings + 28 others),
-- Drive Settings submenu view = 24 lines (26 structural minus one hidden mode
-- variant for df1 and df2 each), HDMI Settings submenu view = 9 lines,
-- HDMI Filter submenu view = 12 lines, VGA submenu view = 10 lines,
-- OSM Scaling submenu view = 13 lines, Volume submenu view = 25 lines,
-- Stereo Mix submenu view = 8 lines, OSM-open key submenu view = 8 lines.
-- The main view is the tallest, so OPTM_DY tracks it.
--
-- CEILING: OPTM_DY + 2 (frame) must not exceed CHARS_DY = VGA_DY / FONT_DY = 36
-- (globals.vhd); the Shell anchors the options OSM at y = 0 (M2M/rom/screen.asm).
-- 34 + 2 = 36 means the main menu now fills the screen exactly - a further
-- main-menu line needs a line removed elsewhere or a smaller font.
constant OPTM_DX           : natural := 24;    -- 23
constant OPTM_DY           : natural := 34;

constant MAX_MENU_LINES    : natural := OPTM_SIZE;   -- Max Line = 254
constant MAX_MENU_LINE_LEN : natural := OPTM_DX + 2; -- Related to OPTM_DX display width.  +2 for the newline chars.
constant MAX_MENU_TEXT_LEN : natural := MAX_MENU_LINES * MAX_MENU_LINE_LEN;

-- define your own constants here and choose meaningful names
-- make sure that your first group uses the value 1 (0 means "no menu item", such as text and line),
-- and be aware that you can only have a maximum of 254 groups (255 means "Close Menu");
-- also make sure that your group numbers are monotonic increasing (e.g. 1, 2, 3, 4, ...)
-- single-select items and therefore also drive mount items need to have unique identifiers
constant OPTM_G_ADF0       : integer := 1;   -- mount ADF for df0 (manual CRT/ROM load 0)
constant OPTM_G_HDMI       : integer := 2;
constant OPTM_G_FILTER     : integer := 3;   -- HDMI Filter radio; mirrored as OPTM_G_FLT in CORE/m2m-rom/m2m-rom.asm
constant OPTM_G_VGA        : integer := 4;   -- VGA/analog output mode radio (Standard / 15 kHz HS+VS / 15 kHz CSYNC)
constant OPTM_G_ABOUT      : integer := 5;
constant OPTM_G_HELPME     : integer := 6;   -- Help submenu; read in HDL (mega65.vhd)
constant OPTM_G_SCRRELOAD  : integer := 7;   -- momentary: re-read /amiga/aexp_screen.cfg
constant OPTM_G_HDMIFF     : integer := 8;   -- HDMI flicker-free toggle (issue #12); read in HDL (mega65.vhd)
constant OPTM_G_KBD        : integer := 9;   -- keyboard mapping mode radio (issue #6): Amiga / MEGA65; read in HDL (mega65.vhd)
constant OPTM_G_OSMKEY     : integer := 10;   -- OSM-open key radio (issue #8): Help / F11 / F13 / MEGA+Run-Stop; read in HDL (mega65.vhd)
constant OPTM_G_OSM_MODE   : integer := 11;  -- OSM Scaling radio; read in HDL (mega65.vhd)
constant OPTM_G_SLOWRAM    : integer := 12;  -- Slow RAM (A501) toggle (issues #20/#21); read and locally cold-booted in mega65.vhd
constant OPTM_G_VOLUME     : integer := 13;  -- master volume radio (5% steps); read in HDL (mega65.vhd), attenuation applied in main.vhd
constant OPTM_G_STEREO     : integer := 14;  -- stereo crossfeed radio (MiSTer aud_mix blends); read in HDL (mega65.vhd), applied in audio_filters.vhd
constant OPTM_G_A500FILT   : integer := 15;  -- A500 Filter toggle (fixed 4400 Hz low-pass); read in HDL (mega65.vhd)
constant OPTM_G_LEDFILT    : integer := 16;  -- LED Filter toggle (CIA-A PA1 power-LED low-pass); read in HDL (mega65.vhd)
constant OPTM_G_PROFILE    : integer := 17;  -- Amiga profile submenu; read in HDL (mega65.vhd)
constant OPTM_G_CHIPSET    : integer := 18;  -- Chipset options submenu; read in HDL (mega65.vhd)
constant OPTM_G_RAMPIPE    : integer := 19;  -- memory path submenu; read in HDL (mega65.vhd)
constant OPTM_G_CPU        : integer := 20;  -- CPU options submenu; read in HDL (mega65.vhd)
constant OPTM_G_MEMCHIP    : integer := 21;  -- Memory CHIP options submenu; read in HDL (mega65.vhd)
constant OPTM_G_MEMSLOW    : integer := 22;  -- Memory SLOW options submenu; read in HDL (mega65.vhd)
constant OPTM_G_MEMFAST    : integer := 23;  -- Memory FAST options submenu; read in HDL (mega65.vhd)

-- Floppy drives. Every unit that can ever be a simulated ADF drive needs its OWN
-- mount group, because a manual CRT/ROM line is bound to its id by its position in
-- the static array (see the DRIVE LINES comment above).
constant OPTM_G_ADF1       : integer := 24;  -- mount ADF for df1 (manual CRT/ROM load 1)
constant OPTM_G_ADF2       : integer := 25;  -- mount ADF for df2 (manual CRT/ROM load 2)
constant OPTM_G_DRIVES     : integer := 26;  -- how many Amiga units exist (1 / 2 / 3); read in HDL (mega65.vhd)
constant OPTM_G_DF0MODE    : integer := 27;  -- df0 mode radio: Disk Image / Hardware Floppy
constant OPTM_G_DF1MODE    : integer := 28;  -- df1 mode radio: Disk Image / Hardware Floppy / Off
constant OPTM_G_DF2MODE    : integer := 29;  -- df2 mode radio: Disk Image / Hardware Floppy / Off

-- Group numbers must be monotonic increasing, so a later feature lands at the
-- end of the list even when it belongs to an earlier section of the menu.
constant OPTM_G_HDMIDVI    : integer := 30;  -- DVI (no sound) toggle; read in HDL (mega65.vhd)

-- Smart dependencies (M2M-UPSTREAM osm-deps): tag a line so that it is only visible
-- while one of the items of a "mother" group is selected. This is a pure VISIBILITY
-- layer - a dependent line keeps its own osm_control bit, its own saved config-file
-- byte and its own default state, so nothing about the C_MENU_* mapping in mega65.vhd
-- or about osm_const.asm changes.
--
-- OPTM_DEP(m, i)         visible while item i of mother group m is selected
-- OPTM_DEP2(m, i, j)     visible while item i OR item j of mother group m is selected
--
-- Items 0..3 ONLY: the item selector is a 4-bit mask (bits 28..25) and item 4 would
-- collide with OPTM_G_DEPENDENT itself and overflow the integer range below. For a
-- single-select mother, item 0 means "while it is off" and item 1 "while it is on".
--
-- The drive block below uses two constructs that C64MEGA65 does not, and both are
-- covered by the boot validator in M2M/rom/optm_deps.asm (its class 2 and class 3
-- were relaxed accordingly, see the M2M-UPSTREAM note there):
--   * a PARTIALLY VISIBLE radio group - the members of OPTM_G_DF1MODE / DF2MODE
--     carry different masks, so the count radio swaps "Disk Image + Hardware
--     Floppy" against "Off". The masks of one group must reference the same
--     mother and must together cover every mother item, so exactly one variant
--     is on screen in every state.
--   * a two-level CHAIN - those mode radios are dependent themselves AND are the
--     mothers of the main-menu twins. That is sound because visibility is derived
--     from the SELECTED item only, never from another line's visibility, and the
--     firmware keeps the selected mode item inside the visible variant.
function OPTM_DEP(mother : natural; item : natural) return natural is
begin
   return OPTM_G_DEPENDENT + ((2 ** item) * 16#02000000#) + (mother * 16#00020000#);
end function OPTM_DEP;

function OPTM_DEP2(mother : natural; item_a : natural; item_b : natural) return natural is
begin
   return OPTM_G_DEPENDENT + ((2 ** item_a + 2 ** item_b) * 16#02000000#) + (mother * 16#00020000#);
end function OPTM_DEP2;




--------------------------------------------------------------------------------------------------------------------
-- !!! CAUTION: M2M FRAMEWORK CODE !!! DO NOT TOUCH ANYTHING BELOW THIS LINE !!!
--------------------------------------------------------------------------------------------------------------------

--------------------------------------------------------------------------------------------------------------------
-- Address Decoding
--------------------------------------------------------------------------------------------------------------------

begin

addr_decode : process(clk_i)
   type OPTM_GTYPE is array (0 to OPTM_SIZE - 1) of integer range 0 to 2**OPTM_GTC- 1;
   type line_array_t is array (0 to MAX_MENU_LINES-1) of string(1 to MAX_MENU_LINE_LEN);
   type line_len_array_t is array (0 to MAX_MENU_LINES-1) of natural;
   variable line_item  : line_array_t;
   variable line_len   : line_len_array_t;    
   variable line_grp   : OPTM_GTYPE;
   variable total_used : natural := 0;

   procedure menuline (lineIdx : in integer; 
                        lineTxt : in string;
                        lineGrp : in integer) is                               
    begin
        line_item(lineIdx)(1 to lineTxt'length+2) := lineTxt & "\n";
        line_len(lineIdx) := lineTxt'length + 2;
        line_grp(lineIdx) := lineGrp;           
    end procedure menuline;

   -- Flatten the menu items into a single string for streaming the output
   function menuitems_flatten (
    item_cnt : natural;
    ln_item  : line_array_t;
    ln_used  : line_len_array_t
      ) return string is
    variable bval     : string(1 to MAX_MENU_TEXT_LEN);
    variable writepos : natural := 1;
   begin
    -- Copy only the used portion of each line
    for line in 0 to item_cnt-1 loop
        for col in 1 to ln_used(line) loop
            exit when writepos > bval'right;
            bval(writepos) := ln_item(line)(col);
            writepos       := writepos + 1;
        end loop;
    end loop;

    return bval;
   end function menuitems_flatten;




   -- return ASCII value of given string at the position defined by index (zero-based)
   pure function str2data(str : string; index : integer) return std_logic_vector is
   variable strpos : integer;
   begin
      strpos := index + 1;
      if strpos <= str'length then
         return std_logic_vector(to_unsigned(character'pos(str(strpos)), 16));
      else
         return X"0000"; -- zero terminated strings
      end if;
   end function str2data;

   -- return the dimensions of the Options menu
   pure function getDXDY(dx, dy, index: natural) return std_logic_vector is
   begin
      case index is
         when 0 => return std_logic_vector(to_unsigned(dx + 2, 16));
         when 1 => return std_logic_vector(to_unsigned(dy + 2, 16));
         when others => return X"0000";
      end case;
   end function getDXDY;

   -- convert bool to std_logic_vector
   pure function bool2slv(b: boolean) return std_logic_vector is
   begin
      if b then
         return x"0001";
      else
         return x"0000";
      end if;
   end function bool2slv;

   -- return the General Configuration settings
   function getGenConf(index: natural) return std_logic_vector is
   begin
      case index is
         when 1      => return std_logic_vector(to_unsigned(RESET_COUNTER, 16));
         when 2      => return bool2slv(OPTM_PAUSE);
         when 3      => return bool2slv(WELCOME_ACTIVE);
         when 4      => return bool2slv(WELCOME_AT_RESET);
         when 5      => return bool2slv(KEYBOARD_AT_RESET);
         when 6      => return bool2slv(JOY_1_AT_RESET);
         when 7      => return bool2slv(JOY_2_AT_RESET);
         when 8      => return bool2slv(KEYBOARD_AT_OSD);
         when 9      => return bool2slv(JOY_1_AT_OSD);
         when 10     => return bool2slv(JOY_2_AT_OSD);
         when 11     => return std_logic_vector(to_unsigned(ASCAL_USAGE, 16));
         when 12     => return std_logic_vector(to_unsigned(ASCAL_MODE, 16));
         when 13     => return std_logic_vector(to_unsigned(VD_ANTI_THRASHING_DELAY, 16));
         when 14     => return std_logic_vector(to_unsigned(VD_ITERATION_SIZE, 16));
         when 15     => return bool2slv(SAVE_SETTINGS);
         when others => return x"0000";
      end case;
   end function getGenConf;

   variable index           : integer;
   variable whs_page_index  : integer;
   variable whs_array_index : integer;

begin

-- Define menu lines
-- menuline(  0, " Amiga " & VERSION      , OPTM_G_TEXT + OPTM_G_HEADLINE);  
-- menuline(  1, ""                       , OPTM_G_LINE);
-- menuline(  2, " df0:%s"                , OPTM_G_ADF0 + OPTM_G_LOAD_ROM + OPTM_G_START + OPTM_DEP(OPTM_G_DF0MODE, 0));
-- menuline(  3, " df0:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF0MODE, 1));
-- menuline(  4, " df1:%s"                , OPTM_G_ADF1 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF1MODE, 0));
-- menuline(  5, " df1:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF1MODE, 1));
-- menuline(  6, " df2:%s"                , OPTM_G_ADF2 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF2MODE, 0));
-- menuline(  7, " df2:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF2MODE, 1));
-- menuline(  8, " Drive Settings"        , OPTM_G_SUBMENU);
--    menuline(  9, " Drive Settings"        , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 10, ""                       , OPTM_G_LINE);
--    menuline( 11, " Drives"                , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 12, ""                       , OPTM_G_LINE);
--    menuline( 13, " 1"                     , OPTM_G_DRIVES + OPTM_G_STDSEL);
--    menuline( 14, " 2"                     , OPTM_G_DRIVES);
--    menuline( 15, " 3"                     , OPTM_G_DRIVES);
--    menuline( 16, ""                       , OPTM_G_LINE);
--    menuline( 17, " Drive df0"             , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 18, ""                       , OPTM_G_LINE);
--    menuline( 19, " Disk Image"            , OPTM_G_DF0MODE + OPTM_G_STDSEL);
--    menuline( 20, " Hardware Floppy"       , OPTM_G_DF0MODE);
--    menuline( 21, ""                       , OPTM_G_LINE);
--    menuline( 22, " Drive df1"             , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 23, ""                       , OPTM_G_LINE);
--    menuline( 24, " Disk Image"            , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));
--    menuline( 25, " Hardware Floppy"       , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));
--    menuline( 26, " Off"                   , OPTM_G_DF1MODE + OPTM_G_STDSEL + OPTM_DEP(OPTM_G_DRIVES, 0));
--    menuline( 27, ""                       , OPTM_G_LINE);
--    menuline( 28, " Drive df2"             , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 29, ""                       , OPTM_G_LINE);
--    menuline( 30, " Disk Image"            , OPTM_G_DF2MODE+ OPTM_DEP(OPTM_G_DRIVES, 2));
--    menuline( 31, " Hardware Floppy"       , OPTM_G_DF2MODE + OPTM_DEP(OPTM_G_DRIVES, 2));
--    menuline( 32, " Off"                   , OPTM_G_DF2MODE + OPTM_G_STDSEL + OPTM_DEP2(OPTM_G_DRIVES, 0, 1));
--    menuline( 33, ""                       , OPTM_G_LINE);
--    menuline( 34, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline( 35, ""                       , OPTM_G_LINE);
-- menuline( 36, " Display"               , OPTM_G_TEXT + OPTM_G_HEADLINE);
-- menuline( 37, ""                       , OPTM_G_LINE);
-- menuline( 38, " HDMI: %s"              , OPTM_G_SUBMENU);
--    menuline( 39, " HDMI Settings"         , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 40, ""                       , OPTM_G_LINE);
--    menuline( 41, " 720p 50 Hz 16:9"       , OPTM_G_HDMI + OPTM_G_STDSEL);             -- C_MENU_HDMI_16_9_50
--    menuline( 42, " 576p 50 Hz 4:3"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_4_3_50
--    menuline( 43, " 576p 60 Hz 5:4"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_5_4_60 
--    menuline( 44, ""                       , OPTM_G_LINE);
--    menuline( 45, " DVI (no sound)"        , OPTM_G_HDMIDVI + OPTM_G_SINGLESEL);
--    menuline( 46, ""                       , OPTM_G_LINE);
--    menuline( 47, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline( 48, " HDMI: %s"              , OPTM_G_SUBMENU);
--    menuline( 49, " HDMI Filter"           , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 50, ""                       , OPTM_G_LINE);
--    menuline( 51, " No Filter"             , OPTM_G_FILTER);                            -- C_MENU_FLT_NO_FILTER
--    menuline( 52, " Sharp Bilinear"        , OPTM_G_FILTER);                            -- C_MENU_FLT_SHARP
--    menuline( 53, " Bicubic"               , OPTM_G_FILTER);                            -- C_MENU_FLT_BICUBIC
--    menuline( 54, " Smooth"                , OPTM_G_FILTER);                            -- C_MENU_FLT_SMOOTH
--    menuline( 55, " Lanczos"               , OPTM_G_FILTER + OPTM_G_STDSEL);            -- C_MENU_FLT_LANCZOS
--    menuline( 56, " Scanlines"             , OPTM_G_FILTER);                            -- C_MENU_FLT_SCANLINES
--    menuline( 57, " CRT (S-Video)"         , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_SVIDEO
--    menuline( 58, " CRT (Composite)"       , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_COMPOSITE
--    menuline( 59, ""                       , OPTM_G_LINE);
--    menuline( 60, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline( 61, " HDMI: Flicker-free"    , OPTM_G_HDMIFF + OPTM_G_SINGLESEL + OPTM_G_STDSEL);  -- C_MENU_HDMI_FF
-- menuline( 62, " VGA : %s"              , OPTM_G_SUBMENU);
--    menuline( 63, " VGA Display Mode"      , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 64, ""                       , OPTM_G_LINE);
--    menuline( 65, " Standard"              , OPTM_G_VGA + OPTM_G_STDSEL);                -- C_MENU_VGA_STD   
--    menuline( 66, ""                       , OPTM_G_LINE);
--    menuline( 67, " Retro 15 kHz mode"     , OPTM_G_TEXT);
--    menuline( 68, ""                       , OPTM_G_LINE);
--    menuline( 69, " 15 kHz with HS/VS"     , OPTM_G_VGA);                               -- C_MENU_VGA_15_HSVS
--    menuline( 70, " 15 kHz with CSYNC"     , OPTM_G_VGA);                               -- C_MENU_VGA_15_CSYNC  
--    menuline( 71, ""                       , OPTM_G_LINE);
--    menuline( 72, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline( 73, " Reload Screen Config"  , OPTM_G_SCRRELOAD + OPTM_G_SINGLESEL);
-- menuline( 74, " OSM Scale: %s"         , OPTM_G_SUBMENU);
--    menuline( 75, " OSM Scaling"           , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 76, ""                       , OPTM_G_LINE);
--    menuline( 77, " 100%"                  , OPTM_G_OSM_MODE + OPTM_G_STDSEL);          -- C_MENU_OSM_SCALING
--    menuline( 78, " 94%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 79, " 88%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 80, " 81%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING   
--    menuline( 81, " 75%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 82, " 69%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 83, " 63%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 84, " 56%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 85, " 50%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--    menuline( 86, ""                       , OPTM_G_LINE);
--    menuline( 87, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline( 88, ""                       , OPTM_G_LINE);
-- menuline( 89, " Audio"                 , OPTM_G_TEXT + OPTM_G_HEADLINE);
-- menuline( 90, ""                       , OPTM_G_LINE);
-- menuline( 91, " Volume: %s"            , OPTM_G_SUBMENU);
--    menuline( 92, " Volume Control"        , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 93, ""                       , OPTM_G_LINE);
--    menuline( 94, " 100%"                  , OPTM_G_VOLUME + OPTM_G_STDSEL);          -- C_MENU_VOLUME
--    menuline( 95, "  95%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 96, "  90%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 97, "  85%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 98, "  80%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 99, "  75%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(100, "  70%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(101, "  65%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(102, "  60%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(103, "  55%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(104, "  50%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(105, "  45%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(106, "  40%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(107, "  35%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(108, "  30%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(109, "  25%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(110, "  20%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(111, "  15%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(112, "  10%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(113, "   5%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(114, "   0%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline(115, ""                       , OPTM_G_LINE);
--    menuline(116, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline(117, " Stereo: %s"            , OPTM_G_SUBMENU);
--    menuline(118, " Stereo Mix"            , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(119, ""                       , OPTM_G_LINE);
--    menuline(120, " Full Stereo"           , OPTM_G_STEREO + OPTM_G_STDSEL);
--    menuline(121, " Wide Stereo"           , OPTM_G_STEREO);
--    menuline(122, " Narrow Stereo"         , OPTM_G_STEREO);
--    menuline(123, " Mono"                  , OPTM_G_STEREO);
--    menuline(124, ""                       , OPTM_G_LINE);
--    menuline(125, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline(126, " A500 Filter"           , OPTM_G_A500FILT + OPTM_G_SINGLESEL + OPTM_G_STDSEL);
-- menuline(127, " LED  Filter"           , OPTM_G_LEDFILT + OPTM_G_SINGLESEL  + OPTM_G_STDSEL);
-- menuline(128, ""                       , OPTM_G_LINE);
-- menuline(129, " Keyboard"              , OPTM_G_TEXT + OPTM_G_HEADLINE);
-- menuline(130, ""                       , OPTM_G_LINE);
-- menuline(131, " Amiga"                 , OPTM_G_KBD);                              -- C_MENU_KBD_AMIGA
-- menuline(132, " MEGA65"                , OPTM_G_KBD + OPTM_G_STDSEL);
-- menuline(133, " OSM Key: %s"           , OPTM_G_SUBMENU);
--    menuline(134, " Key to open the menu"  , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(135, ""                       , OPTM_G_LINE);
--    menuline(136, " Help"                  , OPTM_G_OSMKEY + OPTM_G_STDSEL);         -- C_MENU_OSMKEY_HELP
--    menuline(137, " F11"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F11
--    menuline(138, " F13"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F13
--    menuline(139, " MEGA + Run/Stop"       , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_COMBO
--    menuline(140, ""                       , OPTM_G_LINE);
--    menuline(141, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
-- menuline(142, ""                       , OPTM_G_LINE);
-- menuline(143, " Slow RAM (A501)"       , OPTM_G_SLOWRAM + OPTM_G_SINGLESEL + OPTM_G_STDSEL);    -- C_MENU_SLOWRAM
-- menuline(144, ""                       , OPTM_G_LINE);
-- menuline(145, " About"                 , OPTM_G_ABOUT + OPTM_G_HELP);
-- menuline(146, " Help"                  , OPTM_G_HELPME + OPTM_G_HELP);
-- menuline(147, ""                       , OPTM_G_LINE);
-- menuline(148, " Close Menu"            , OPTM_G_CLOSE);



-- NOTE: Really import to keep the menu line numbers in sync with the constants defined in mega65.vhd
if VERSION(1 to 3) /= "PRD" then
   menuline(  0, " Amiga Core " & VERSION , OPTM_G_HEADLINE);  
else
   menuline(  0, " Amiga Core "  , OPTM_G_HEADLINE);  
end if;
menuline(  1, ""                       , OPTM_G_LINE);
menuline(  2, " df0:%s"                , OPTM_G_ADF0 + OPTM_G_LOAD_ROM + OPTM_G_START + OPTM_DEP(OPTM_G_DF0MODE, 0)); -- C_MENU_DF0_MOUNT_LN
menuline(  3, " df0:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF0MODE, 1));                                  -- C_MENU_DF0_HW_LN
menuline(  4, " df1:%s"                , OPTM_G_ADF1 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF1MODE, 0));                -- C_MENU_DF1_MOUNT_LN
menuline(  5, " df1:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF1MODE, 1));                                  -- C_MENU_DF1_HW_LN
menuline(  6, " df2:%s"                , OPTM_G_ADF2 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF2MODE, 0));                -- C_MENU_DF2_MOUNT_LN
menuline(  7, " df2:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF2MODE, 1));                                  -- C_MENU_DF2_HW_LN
menuline(  8, " Drive Settings"        , OPTM_G_SUBMENU);  --1
   menuline(  9, " Drive Settings"        , OPTM_G_HEADLINE);
   menuline( 10, ""                       , OPTM_G_LINE);
   menuline( 11, " Drives"                , OPTM_G_HEADLINE);
   menuline( 12, ""                       , OPTM_G_LINE);
   menuline( 13, " 1"                     , OPTM_G_DRIVES + OPTM_G_STDSEL);        -- C_MENU_DRIVES_1
   menuline( 14, " 2"                     , OPTM_G_DRIVES);                        -- C_MENU_DRIVES_2
   menuline( 15, " 3"                     , OPTM_G_DRIVES);                        -- C_MENU_DRIVES_3
   menuline( 16, ""                       , OPTM_G_LINE);
   menuline( 17, " Drive df0"             , OPTM_G_HEADLINE);
   menuline( 18, ""                       , OPTM_G_LINE);
   menuline( 19, " Disk Image"            , OPTM_G_DF0MODE + OPTM_G_STDSEL);        -- C_MENU_DF0_IMG
   menuline( 20, " Hardware Floppy"       , OPTM_G_DF0MODE);                        -- C_MENU_DF0_HW  
   menuline( 21, ""                       , OPTM_G_LINE);
   menuline( 22, " Drive df1"             , OPTM_G_HEADLINE);
   menuline( 23, ""                       , OPTM_G_LINE);
   menuline( 24, " Disk Image"            , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));   -- C_MENU_DF1_IMG
   menuline( 25, " Hardware Floppy"       , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));   -- C_MENU_DF1_HW
   menuline( 26, " Off"                   , OPTM_G_DF1MODE + OPTM_G_STDSEL + OPTM_DEP(OPTM_G_DRIVES, 0));   -- C_MENU_DF1_OFF
   menuline( 27, ""                       , OPTM_G_LINE);
   menuline( 28, " Drive df2"             , OPTM_G_HEADLINE);
   menuline( 29, ""                       , OPTM_G_LINE);
   menuline( 30, " Disk Image"            , OPTM_G_DF2MODE+ OPTM_DEP(OPTM_G_DRIVES, 2));   -- C_MENU_DF2_IMG
   menuline( 31, " Hardware Floppy"       , OPTM_G_DF2MODE + OPTM_DEP(OPTM_G_DRIVES, 2));   -- C_MENU_DF2_HW
   menuline( 32, " Off"                   , OPTM_G_DF2MODE + OPTM_G_STDSEL + OPTM_DEP2(OPTM_G_DRIVES, 0, 1));   -- C_MENU_DF2_OFF
   menuline( 33, ""                       , OPTM_G_LINE);
menuline( 34, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Drive settingsw close 1
menuline( 35, ""                       , OPTM_G_LINE);
menuline( 36, " Volume: %s"            , OPTM_G_SUBMENU); --2
   menuline( 37, " Volume Control"        , OPTM_G_HEADLINE);
   menuline( 38, ""                       , OPTM_G_LINE);
   menuline( 39, " 100%"                  , OPTM_G_VOLUME + OPTM_G_STDSEL);          -- C_MENU_VOLUME
   menuline( 40, "  95%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 41, "  90%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 42, "  85%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 43, "  80%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 44, "  75%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 45, "  70%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 46, "  65%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 47, "  60%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 48, "  55%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 49, "  50%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 50, "  45%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 51, "  40%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 52, "  35%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 53, "  30%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 54, "  25%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 55, "  20%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 56, "  15%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 57, "  10%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 58, "   5%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
   menuline( 59, "   0%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME   
   menuline( 60, ""                       , OPTM_G_LINE);      
menuline( 61, " Back to Volume"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Volume close 2
menuline( 62, " Slow RAM (A501)"       , OPTM_G_SLOWRAM + OPTM_G_SINGLESEL + OPTM_G_STDSEL);    -- C_MENU_SLOWRAM
menuline( 63, ""                       , OPTM_G_LINE);      
menuline( 64, " Preferences"            , OPTM_G_SUBMENU); -- Preferences submenu 3
   menuline( 65, " Preferences"            , OPTM_G_HEADLINE);   
   menuline( 66, " Display"               , OPTM_G_SUBMENU);   -- Display submenu 4
      menuline( 67, " Display"               , OPTM_G_HEADLINE);
      menuline( 68, ""                       , OPTM_G_LINE);      
      menuline( 69, " HDMI: %s"              , OPTM_G_SUBMENU); -- 3
         menuline( 70, " HDMI Settings"         , OPTM_G_HEADLINE);
         menuline( 71, ""                       , OPTM_G_LINE);
         menuline( 72, " 720p 50 Hz 16:9"       , OPTM_G_HDMI + OPTM_G_STDSEL);             -- C_MENU_HDMI_16_9_50
         menuline( 73, " 576p 50 Hz 4:3"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_4_3_50
         menuline( 74, " 576p 60 Hz 5:4"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_5_4_60 
         menuline( 75, ""                       , OPTM_G_LINE);
         menuline( 76, " DVI (no sound)"        , OPTM_G_HDMIDVI + OPTM_G_SINGLESEL);       -- C_MENU_HDMI_DVI
         menuline( 77, ""                       , OPTM_G_LINE);
      menuline( 78, " Back to Display"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Display Close 4
      menuline( 79, " HDMI: %s"              , OPTM_G_SUBMENU);  -- HDMI submenu 5
         menuline( 80, " HDMI Filter"           , OPTM_G_HEADLINE);
         menuline( 81, ""                       , OPTM_G_LINE);
         menuline( 82, " No Filter"             , OPTM_G_FILTER);                            -- C_MENU_FLT_NO_FILTER
         menuline( 83, " Sharp Bilinear"        , OPTM_G_FILTER);                            -- C_MENU_FLT_SHARP
         menuline( 84, " Bicubic"               , OPTM_G_FILTER);                            -- C_MENU_FLT_BICUBIC
         menuline( 85, " Smooth"                , OPTM_G_FILTER);                            -- C_MENU_FLT_SMOOTH
         menuline( 86, " Lanczos"               , OPTM_G_FILTER + OPTM_G_STDSEL);            -- C_MENU_FLT_LANCZOS
         menuline( 87, " Scanlines"             , OPTM_G_FILTER);                            -- C_MENU_FLT_SCANLINES
         menuline( 88, " CRT (S-Video)"         , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_SVIDEO
         menuline( 89, " CRT (Composite)"       , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_COMPOSITE
         menuline( 90, ""                       , OPTM_G_LINE);
      menuline( 91, " Back to Display"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- HDMI filter close 5
      menuline( 92, " HDMI: Flicker-free"    , OPTM_G_HDMIFF + OPTM_G_SINGLESEL + OPTM_G_STDSEL);  -- C_MENU_HDMI_FF
      menuline( 93, " VGA : %s"              , OPTM_G_SUBMENU); -- VGA submenu 6
         menuline( 94, " VGA Display Mode"      , OPTM_G_HEADLINE);
         menuline( 95, ""                       , OPTM_G_LINE);
         menuline( 96, " Standard"              , OPTM_G_VGA + OPTM_G_STDSEL);                -- C_MENU_VGA_STD   
         menuline( 97, ""                       , OPTM_G_LINE);
         menuline( 98, " Retro 15 kHz mode"     , OPTM_G_TEXT);
         menuline( 99, ""                       , OPTM_G_LINE);
         menuline(100, " 15 kHz with HS/VS"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZHSVS
         menuline(101, " 15 kHz with CSYNC"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZCS  
         menuline(102, ""                       , OPTM_G_LINE);
      menuline( 103, " Back to Display", OPTM_G_CLOSE + OPTM_G_SUBMENU); -- VGA Close 6
      menuline( 104, " Reload Screen Config"  , OPTM_G_SCRRELOAD + OPTM_G_SINGLESEL);
      menuline( 105, " OSM Scale: %s"         , OPTM_G_SUBMENU); -- OSM Scale submenu 7
         menuline( 106, " OSM Scaling"           , OPTM_G_HEADLINE);
         menuline( 107, ""                       , OPTM_G_LINE);
         menuline( 108, " 100%"                  , OPTM_G_OSM_MODE );                         -- C_MENU_OSM_SCALING
         menuline( 109, " 94%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline( 110, " 88%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline( 111, " 81%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING   
         menuline( 112, " 75%"                   , OPTM_G_OSM_MODE + OPTM_G_STDSEL);          -- C_MENU_OSM_SCALING
         menuline( 113, " 69%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline( 114, " 63%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline( 115, " 56%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline( 116, " 50%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
         menuline( 117, ""                       , OPTM_G_LINE);
      menuline( 118, " Back to Display"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Scale Close 7            
   menuline(119, ""                       , OPTM_G_LINE);
   menuline( 120, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Display Close 4
   menuline( 121, " Audio"                 , OPTM_G_SUBMENU);   -- Audio 8   
      menuline( 122, " Audio"                 , OPTM_G_HEADLINE);
      menuline( 123, ""                       , OPTM_G_LINE);
      menuline(124, " Stereo: %s"            , OPTM_G_SUBMENU); -- Stereo submenu 9
         menuline(125, ""                       , OPTM_G_LINE);
         menuline(126, " Full Stereo"           , OPTM_G_STEREO + OPTM_G_STDSEL);            -- C_MENU_STEREO
         menuline(127, " Wide Stereo"           , OPTM_G_STEREO);                            -- C_MENU_STEREO
         menuline(128, " Narrow Stereo"         , OPTM_G_STEREO);                            -- C_MENU_STEREO
         menuline(129, " Mono"                  , OPTM_G_STEREO);                            -- C_MENU_STEREO
         menuline(130, ""                       , OPTM_G_LINE);               
      menuline(131, " Back to Stereo"        , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Stereo Close 9
      menuline(132, " A500 Filter"           , OPTM_G_A500FILT + OPTM_G_SINGLESEL + OPTM_G_STDSEL);   -- C_MENU_A500FILT
      menuline(133, " LED  Filter"           , OPTM_G_LEDFILT + OPTM_G_SINGLESEL  + OPTM_G_STDSEL);   -- C_MENU_LEDFILT
      menuline(134, ""                       , OPTM_G_LINE);                                    
   menuline(135, " Back to Audio"         , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Stereo Close 8
      menuline(136, ""                       , OPTM_G_LINE);                                    
   menuline(137, " Back to Audio"         , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Stereo Close 8
      menuline(138, " Keyboard : %s"         , OPTM_G_SUBMENU); -- Keyboard submenu 10
         menuline(139, " Keyboard Layout"       , OPTM_G_HEADLINE);
         menuline(140, " Amiga"                 , OPTM_G_KBD);                              -- C_MENU_KBD_AMIGA
         menuline(141, " MEGA65"                , OPTM_G_KBD + OPTM_G_STDSEL);
         menuline(142, ""                       , OPTM_G_LINE);   
      menuline(143, " Back to Keyboard"      , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Keyboard close 10
      menuline(144, " OSM Key  : %s"         , OPTM_G_SUBMENU); -- OSM Key submenu 11
         menuline(145, " OSM Key"               , OPTM_G_HEADLINE);
         menuline(146, ""                       , OPTM_G_LINE);
         menuline(147, " Help"                  , OPTM_G_OSMKEY + OPTM_G_STDSEL);         -- C_MENU_OSMKEY_HELP
         menuline(148, " F11"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F11
         menuline(149, " F13"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F13
         menuline(150, " MEGA + Run/Stop"       , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_COMBO
         menuline(151, ""                       , OPTM_G_LINE);
      menuline(152, " Back to OSM Key"       , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 11
      menuline(153, ""                       , OPTM_G_LINE);
      menuline(154, " Amiga Configuration"   , OPTM_G_HEADLINE);
      menuline(155, ""                       , OPTM_G_LINE);
      menuline(156, " Pipeline : %s"      , OPTM_G_SUBMENU); --12
         menuline(157, " HyperRAM"               , OPTM_G_RAMPIPE + OPTM_G_STDSEL);
         menuline(158, " SDRAM"                  , OPTM_G_RAMPIPE);
         menuline(159, ""                        , OPTM_G_LINE);
      menuline(160, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- RAM Pipeline Close 12
      menuline(161, " CPU      : %s"       , OPTM_G_SUBMENU); --13
         menuline(162, " 68000"                  , OPTM_G_CPU + OPTM_G_STDSEL);
         menuline(163, " 68020"                  , OPTM_G_CPU );
         menuline(164, ""                        , OPTM_G_LINE);
      menuline(165, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- CPU Close 13
      menuline(166, " Chip Set : %s"       , OPTM_G_SUBMENU); --14
         menuline(167, " OCS"                    , OPTM_G_CHIPSET + OPTM_G_STDSEL);
         menuline(168, " ECS"                    , OPTM_G_CHIPSET );
         menuline(169, " AGA"                    , OPTM_G_CHIPSET );
         menuline(170, ""                        , OPTM_G_LINE);
      menuline(171, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Chip Set Close 14
      menuline(172, " CHIP RAM : %s"         , OPTM_G_SUBMENU); --15
         menuline(173, " 1.0 MB"                  , OPTM_G_MEMCHIP + OPTM_G_STDSEL);
         menuline(174, " 1.5 MB"                    , OPTM_G_MEMCHIP );
         menuline(175, " 2.0 MB"                    , OPTM_G_MEMCHIP );   
         menuline(176, ""                        , OPTM_G_LINE);
      menuline(177, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- CHIP RAM Close 15
      menuline(178, " SLOW RAM : %s"        , OPTM_G_SUBMENU); --16
         menuline(179, " 0.0 MB"               , OPTM_G_MEMSLOW + OPTM_G_STDSEL);
         menuline(180, " 0.5 MB"               , OPTM_G_MEMSLOW );
         menuline(181, " 1.0 MB"               , OPTM_G_MEMSLOW );   
         menuline(182, " 1.5 MB"               , OPTM_G_MEMSLOW );   
         menuline(183, ""                     , OPTM_G_LINE);
      menuline(184, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- SLOW RAM Close 16 
menuline(185, ""                    , OPTM_G_LINE);
menuline(186, " Back to Main Menu"  , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Preference Close 3
menuline(187, ""                    , OPTM_G_LINE);
menuline(188, " Help"               , OPTM_G_HELPME + OPTM_G_HELP);
menuline(189, " About"              , OPTM_G_ABOUT  + OPTM_G_HELP);
menuline(190, ""                    , OPTM_G_LINE);
menuline(191, " Close Menu"         , OPTM_G_CLOSE);







-- menuline(149, " RAM Pipeline: HyperRAM" , OPTM_G_RAMPIPE + OPTM_G_STDSEL);
-- menuline(150, " RAM Pipeline: SDRAM"    , OPTM_G_RAMPIPE);

   -- menuline(145, " Preferences"            , OPTM_G_SUBMENU); -- 10
--    menuline(146, " Preferences"            , OPTM_G_HEADLINE);
--    menuline(147, ""                        , OPTM_G_LINE);
--    menuline(148, " RAM Pipeline : %s"      , OPTM_G_SUBMENU); --11
--       menuline(149, " HyperRAM"               , OPTM_G_RAMPIPE + OPTM_G_STDSEL);
--       menuline(150, " SDRAM"                  , OPTM_G_RAMPIPE);
--       menuline(151, ""                        , OPTM_G_LINE);
--    menuline(152, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 11
--    menuline(153, " CPU : %s"               , OPTM_G_SUBMENU); --12
--       menuline(154, " 68000"                  , OPTM_G_CPU + OPTM_G_STDSEL);
--       menuline(155, " 68020"                  , OPTM_G_CPU );
--       menuline(156, ""                        , OPTM_G_LINE);
--    menuline(157, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 12
--    menuline(158, " Chip Set : %s"         , OPTM_G_SUBMENU); --13
--       menuline(159, " OCS"                    , OPTM_G_CHIPSET + OPTM_G_STDSEL);
--       menuline(160, " ECS"                    , OPTM_G_CHIPSET );
--       menuline(161, " AGA"                    , OPTM_G_CHIPSET );
--       menuline(162, ""                        , OPTM_G_LINE);
--    menuline(163, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 13
--    menuline(164, " CHIP RAM : %s"         , OPTM_G_SUBMENU); --14
--       menuline(165, " 1.0 MB"                  , OPTM_G_MEMCHIP + OPTM_G_STDSEL);
--       menuline(166, " 1.5 MB"                    , OPTM_G_MEMCHIP );
--       menuline(167, " 2.0 MB"                    , OPTM_G_MEMCHIP );   
--       menuline(168, ""                        , OPTM_G_LINE);
--    menuline(169, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 14
--    menuline(170, " SLOW RAM : %s"         , OPTM_G_SUBMENU); --15
--       menuline(171, " 0.0 MB"                  , OPTM_G_MEMSLOW + OPTM_G_STDSEL);
--       menuline(172, " 0.5 MB"                    , OPTM_G_MEMSLOW );
--       menuline(173, " 1.0 MB"                    , OPTM_G_MEMSLOW );   
--       menuline(174, " 1.5 MB"                    , OPTM_G_MEMSLOW );   
--       menuline(175, ""                        , OPTM_G_LINE);
--    menuline(176, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 15
--    menuline(177, ""                        , OPTM_G_LINE);
-- menuline(178, " Back to Main Menu" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 10


-- menuline( 64, " Preferences"           , OPTM_G_SUBMENU); --3   
--    menuline( 65, " Preferences"           , OPTM_G_HEADLINE);
--    menuline( 66, ""                       , OPTM_G_LINE);
--    menuline( 67, " Display"               , OPTM_G_HEADLINE);
--    menuline( 68, ""                       , OPTM_G_LINE);
--       menuline( 69, " HDMI: %s"              , OPTM_G_SUBMENU); --4      
--          menuline( 70, " HDMI Settings"         , OPTM_G_HEADLINE);
--          menuline( 71, ""                       , OPTM_G_LINE);
--          menuline( 72, " 720p 50 Hz 16:9"       , OPTM_G_HDMI + OPTM_G_STDSEL);             -- C_MENU_HDMI_16_9_50
--          menuline( 73, " 576p 50 Hz 4:3"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_4_3_50
--          menuline( 74, " 576p 60 Hz 5:4"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_5_4_60 
--          menuline( 75, ""                       , OPTM_G_LINE);
--          menuline( 76, " DVI (no sound)"        , OPTM_G_HDMIDVI + OPTM_G_SINGLESEL);       -- C_MENU_HDMI_DVI
--          menuline( 77, ""                       , OPTM_G_LINE);
--       menuline( 78, " Back to Preferences"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- HDMI settings close 4
--       menuline( 79, " HDMI: %s"              , OPTM_G_SUBMENU);  --5
--          menuline( 80, " HDMI Filter"           , OPTM_G_HEADLINE);
--          menuline( 81, ""                       , OPTM_G_LINE);
--          menuline( 82, " No Filter"             , OPTM_G_FILTER);                            -- C_MENU_FLT_NO_FILTER
--          menuline( 83, " Sharp Bilinear"        , OPTM_G_FILTER);                            -- C_MENU_FLT_SHARP
--          menuline( 84, " Bicubic"               , OPTM_G_FILTER);                            -- C_MENU_FLT_BICUBIC
--          menuline( 85, " Smooth"                , OPTM_G_FILTER);                            -- C_MENU_FLT_SMOOTH
--          menuline( 86, " Lanczos"               , OPTM_G_FILTER + OPTM_G_STDSEL);            -- C_MENU_FLT_LANCZOS
--          menuline( 87, " Scanlines"             , OPTM_G_FILTER);                            -- C_MENU_FLT_SCANLINES
--          menuline( 88, " CRT (S-Video)"         , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_SVIDEO
--          menuline( 89, " CRT (Composite)"       , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_COMPOSITE
--          menuline( 90, ""                       , OPTM_G_LINE);
--       menuline(91, " Back to Preferences"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- HDMI filter close 5
--       menuline(92, " HDMI: Flicker-free"    , OPTM_G_HDMIFF + OPTM_G_SINGLESEL + OPTM_G_STDSEL);  -- C_MENU_HDMI_FF
--       menuline(93, " VGA : %s"              , OPTM_G_SUBMENU); --6
--          menuline(94, " VGA Display Mode"      , OPTM_G_HEADLINE);
--          menuline(95, ""                       , OPTM_G_LINE);
--          menuline(96, " Standard"              , OPTM_G_VGA + OPTM_G_STDSEL);                -- C_MENU_VGA_STD   
--          menuline(97, ""                       , OPTM_G_LINE);
--          menuline(98, " Retro 15 kHz mode"     , OPTM_G_TEXT);
--          menuline(99, ""                       , OPTM_G_LINE);
--          menuline(100, " 15 kHz with HS/VS"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZHSVS
--          menuline(101, " 15 kHz with CSYNC"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZCS  
--          menuline(102, ""                       , OPTM_G_LINE);
--       menuline(103, " Back to Preferences", OPTM_G_CLOSE + OPTM_G_SUBMENU); -- VGA Close 6
--       menuline(104, " Reload Screen Config"  , OPTM_G_SCRRELOAD + OPTM_G_SINGLESEL);
--       menuline(105, " OSM Scale: %s"         , OPTM_G_SUBMENU); --7
--          menuline(106, " OSM Scaling"           , OPTM_G_HEADLINE);
--          menuline(107, ""                       , OPTM_G_LINE);
--          menuline(108, " 100%"                  , OPTM_G_OSM_MODE );                         -- C_MENU_OSM_SCALING
--          menuline(109, " 94%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(110, " 88%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(111, " 81%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING   
--          menuline(112, " 75%"                   , OPTM_G_OSM_MODE + OPTM_G_STDSEL);          -- C_MENU_OSM_SCALING
--          menuline(113, " 69%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(114, " 63%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(115, " 56%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(116, " 50%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(117, ""                       , OPTM_G_LINE);
--       menuline(118, " Back to Preferences"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Scale Close 7
--       menuline(119, " Audio"                 , OPTM_G_HEADLINE);
--       menuline(120, ""                       , OPTM_G_LINE);
--       menuline(121, " Stereo: %s"            , OPTM_G_SUBMENU); --8
--          menuline(122, " Stereo Mix"            , OPTM_G_HEADLINE);
--          menuline(123, ""                       , OPTM_G_LINE);
--          menuline(124, " Full Stereo"           , OPTM_G_STEREO + OPTM_G_STDSEL);            -- C_MENU_STEREO
--          menuline(125, " Wide Stereo"           , OPTM_G_STEREO);                            -- C_MENU_STEREO
--          menuline(126, " Narrow Stereo"         , OPTM_G_STEREO);                            -- C_MENU_STEREO
--          menuline(127, " Mono"                  , OPTM_G_STEREO);                            -- C_MENU_STEREO
--          menuline(128, ""                       , OPTM_G_LINE);            
--       menuline(129, " Back to Preferences"  , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Audio Close 8
--    menuline(130, " A500 Filter"           , OPTM_G_A500FILT + OPTM_G_SINGLESEL + OPTM_G_STDSEL);   -- C_MENU_A500FILT
--    menuline(131, " LED  Filter"           , OPTM_G_LEDFILT + OPTM_G_SINGLESEL  + OPTM_G_STDSEL);   -- C_MENU_LEDFILT
--    menuline(132, ""                       , OPTM_G_LINE);         
--    menuline(133, " Keyboard"              , OPTM_G_HEADLINE);
--    menuline(134, ""                       , OPTM_G_LINE);
--    menuline(135, " Amiga"                 , OPTM_G_KBD);                              -- C_MENU_KBD_AMIGA
--    menuline(136, " MEGA65"                , OPTM_G_KBD + OPTM_G_STDSEL);
--    menuline(137, " OSM: %s"               , OPTM_G_SUBMENU); -- 9
--       menuline(138, " Help"                  , OPTM_G_OSMKEY + OPTM_G_STDSEL);         -- C_MENU_OSMKEY_HELP
--       menuline(139, " F11"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F11
--       menuline(140, " F13"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F13
--       menuline(141, " MEGA + Run/Stop"       , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_COMBO
--       menuline(142, ""                       , OPTM_G_LINE);
--    menuline(143, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 9
--    menuline(144, ""                       , OPTM_G_LINE);
--    menuline(145, " Help"                  , OPTM_G_HELPME + OPTM_G_HELP);
--    menuline(146, " About"                 , OPTM_G_ABOUT  + OPTM_G_HELP);
--    menuline(147, ""                       , OPTM_G_LINE);
--    menuline(148, " Close Menu"            , OPTM_G_CLOSE);
-- menuline(149, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- close preferences 3
-- menuline(150, ""                       , OPTM_G_LINE);
-- menuline(151, " Help"                  , OPTM_G_HELPME + OPTM_G_HELP);
-- menuline(152, " About"                 , OPTM_G_ABOUT  + OPTM_G_HELP);
-- menuline(153, ""                       , OPTM_G_LINE);
-- menuline(154, " Close Menu"            , OPTM_G_CLOSE);



-- -- NOTE: Really import to keep the menu line numbers in sync with the constants defined in mega65.vhd
-- if VERSION(1 to 3) /= "PRD" then
--    menuline(  0, " Amiga Core " & VERSION , OPTM_G_HEADLINE);  
-- else
--    menuline(  0, " Amiga Core "  , OPTM_G_HEADLINE);  
-- end if;
-- menuline(  1, ""                       , OPTM_G_LINE);
-- menuline(  2, " df0:%s"                , OPTM_G_ADF0 + OPTM_G_LOAD_ROM + OPTM_G_START + OPTM_DEP(OPTM_G_DF0MODE, 0)); -- C_MENU_DF0_MOUNT_LN
-- menuline(  3, " df0:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF0MODE, 1));                                  -- C_MENU_DF0_HW_LN
-- menuline(  4, " df1:%s"                , OPTM_G_ADF1 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF1MODE, 0));                -- C_MENU_DF1_MOUNT_LN
-- menuline(  5, " df1:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF1MODE, 1));                                  -- C_MENU_DF1_HW_LN
-- menuline(  6, " df2:%s"                , OPTM_G_ADF2 + OPTM_G_LOAD_ROM + OPTM_DEP(OPTM_G_DF2MODE, 0));                -- C_MENU_DF2_MOUNT_LN
-- menuline(  7, " df2:Hardware Floppy   ", OPTM_G_TEXT + OPTM_DEP(OPTM_G_DF2MODE, 1));                                  -- C_MENU_DF2_HW_LN
-- menuline(  8, " Drive Settings"        , OPTM_G_SUBMENU);  --1
--    menuline(  9, " Drive Settings"        , OPTM_G_HEADLINE);
--    menuline( 10, ""                       , OPTM_G_LINE);
--    menuline( 11, " Drives"                , OPTM_G_HEADLINE);
--    menuline( 12, ""                       , OPTM_G_LINE);
--    menuline( 13, " 1"                     , OPTM_G_DRIVES + OPTM_G_STDSEL);        -- C_MENU_DRIVES_1
--    menuline( 14, " 2"                     , OPTM_G_DRIVES);                        -- C_MENU_DRIVES_2
--    menuline( 15, " 3"                     , OPTM_G_DRIVES);                        -- C_MENU_DRIVES_3
--    menuline( 16, ""                       , OPTM_G_LINE);
--    menuline( 17, " Drive df0"             , OPTM_G_HEADLINE);
--    menuline( 18, ""                       , OPTM_G_LINE);
--    menuline( 19, " Disk Image"            , OPTM_G_DF0MODE + OPTM_G_STDSEL);        -- C_MENU_DF0_IMG
--    menuline( 20, " Hardware Floppy"       , OPTM_G_DF0MODE);                        -- C_MENU_DF0_HW  
--    menuline( 21, ""                       , OPTM_G_LINE);
--    menuline( 22, " Drive df1"             , OPTM_G_HEADLINE);
--    menuline( 23, ""                       , OPTM_G_LINE);
--    menuline( 24, " Disk Image"            , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));   -- C_MENU_DF1_IMG
--    menuline( 25, " Hardware Floppy"       , OPTM_G_DF1MODE + OPTM_DEP2(OPTM_G_DRIVES, 1, 2));   -- C_MENU_DF1_HW
--    menuline( 26, " Off"                   , OPTM_G_DF1MODE + OPTM_G_STDSEL + OPTM_DEP(OPTM_G_DRIVES, 0));   -- C_MENU_DF1_OFF
--    menuline( 27, ""                       , OPTM_G_LINE);
--    menuline( 28, " Drive df2"             , OPTM_G_HEADLINE);
--    menuline( 29, ""                       , OPTM_G_LINE);
--    menuline( 30, " Disk Image"            , OPTM_G_DF2MODE+ OPTM_DEP(OPTM_G_DRIVES, 2));   -- C_MENU_DF2_IMG
--    menuline( 31, " Hardware Floppy"       , OPTM_G_DF2MODE + OPTM_DEP(OPTM_G_DRIVES, 2));   -- C_MENU_DF2_HW
--    menuline( 32, " Off"                   , OPTM_G_DF2MODE + OPTM_G_STDSEL + OPTM_DEP2(OPTM_G_DRIVES, 0, 1));   -- C_MENU_DF2_OFF
--    menuline( 33, ""                       , OPTM_G_LINE);
-- menuline( 34, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Drive settingsw close 1
-- menuline( 35, ""                       , OPTM_G_LINE);
-- menuline( 36, " Volume: %s"            , OPTM_G_SUBMENU); --2
--    menuline( 37, " Volume Control"        , OPTM_G_HEADLINE);
--    menuline( 38, ""                       , OPTM_G_LINE);
--    menuline( 39, " 100%"                  , OPTM_G_VOLUME + OPTM_G_STDSEL);          -- C_MENU_VOLUME
--    menuline( 40, "  95%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 41, "  90%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 42, "  85%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 43, "  80%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 44, "  75%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 45, "  70%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 46, "  65%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 47, "  60%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 48, "  55%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 49, "  50%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 50, "  45%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 51, "  40%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 52, "  35%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 53, "  30%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 54, "  25%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 55, "  20%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 56, "  15%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 57, "  10%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 58, "   5%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 59, "   0%"                  , OPTM_G_VOLUME);                          -- C_MENU_VOLUME
--    menuline( 60, ""                       , OPTM_G_LINE);
-- menuline( 61, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Volume close 2
-- menuline( 62, " Slow RAM (A501)"       , OPTM_G_SLOWRAM + OPTM_G_SINGLESEL + OPTM_G_STDSEL);    -- C_MENU_SLOWRAM
-- menuline( 63, ""                       , OPTM_G_LINE);
-- menuline( 64, " Preferences"           , OPTM_G_SUBMENU); --3   
--    menuline( 65, " Preferences"           , OPTM_G_HEADLINE);
--    menuline( 66, ""                       , OPTM_G_LINE);
--    menuline( 67, " Display"               , OPTM_G_HEADLINE);
--    menuline( 68, ""                       , OPTM_G_LINE);
--       menuline( 69, " HDMI: %s"              , OPTM_G_SUBMENU); --4      
--          menuline( 70, " HDMI Settings"         , OPTM_G_HEADLINE);
--          menuline( 71, ""                       , OPTM_G_LINE);
--          menuline( 72, " 720p 50 Hz 16:9"       , OPTM_G_HDMI + OPTM_G_STDSEL);             -- C_MENU_HDMI_16_9_50
--          menuline( 73, " 576p 50 Hz 4:3"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_4_3_50
--          menuline( 74, " 576p 60 Hz 5:4"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_5_4_60 
--          menuline( 75, ""                       , OPTM_G_LINE);
--          menuline( 76, " DVI (no sound)"        , OPTM_G_HDMIDVI + OPTM_G_SINGLESEL);       -- C_MENU_HDMI_DVI
--          menuline( 77, ""                       , OPTM_G_LINE);
--       menuline( 78, " Back to Preferences"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- HDMI settings close 4
--       menuline( 79, " HDMI: %s"              , OPTM_G_SUBMENU);  --5
--          menuline( 80, " HDMI Filter"           , OPTM_G_HEADLINE);
--          menuline( 81, ""                       , OPTM_G_LINE);
--          menuline( 82, " No Filter"             , OPTM_G_FILTER);                            -- C_MENU_FLT_NO_FILTER
--          menuline( 83, " Sharp Bilinear"        , OPTM_G_FILTER);                            -- C_MENU_FLT_SHARP
--          menuline( 84, " Bicubic"               , OPTM_G_FILTER);                            -- C_MENU_FLT_BICUBIC
--          menuline( 85, " Smooth"                , OPTM_G_FILTER);                            -- C_MENU_FLT_SMOOTH
--          menuline( 86, " Lanczos"               , OPTM_G_FILTER + OPTM_G_STDSEL);            -- C_MENU_FLT_LANCZOS
--          menuline( 87, " Scanlines"             , OPTM_G_FILTER);                            -- C_MENU_FLT_SCANLINES
--          menuline( 88, " CRT (S-Video)"         , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_SVIDEO
--          menuline( 89, " CRT (Composite)"       , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_COMPOSITE
--          menuline( 90, ""                       , OPTM_G_LINE);
--       menuline(91, " Back to Preferences"   , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- HDMI filter close 5
--       menuline(92, " HDMI: Flicker-free"    , OPTM_G_HDMIFF + OPTM_G_SINGLESEL + OPTM_G_STDSEL);  -- C_MENU_HDMI_FF
--       menuline(93, " VGA : %s"              , OPTM_G_SUBMENU); --6
--          menuline(94, " VGA Display Mode"      , OPTM_G_HEADLINE);
--          menuline(95, ""                       , OPTM_G_LINE);
--          menuline(96, " Standard"              , OPTM_G_VGA + OPTM_G_STDSEL);                -- C_MENU_VGA_STD   
--          menuline(97, ""                       , OPTM_G_LINE);
--          menuline(98, " Retro 15 kHz mode"     , OPTM_G_TEXT);
--          menuline(99, ""                       , OPTM_G_LINE);
--          menuline(100, " 15 kHz with HS/VS"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZHSVS
--          menuline(101, " 15 kHz with CSYNC"     , OPTM_G_VGA);                               -- C_MENU_VGA_15KHZCS  
--          menuline(102, ""                       , OPTM_G_LINE);
--       menuline(103, " Back to Preferences", OPTM_G_CLOSE + OPTM_G_SUBMENU); -- VGA Close 6
--       menuline(104, " Reload Screen Config"  , OPTM_G_SCRRELOAD + OPTM_G_SINGLESEL);
--       menuline(105, " OSM Scale: %s"         , OPTM_G_SUBMENU); --7
--          menuline(106, " OSM Scaling"           , OPTM_G_HEADLINE);
--          menuline(107, ""                       , OPTM_G_LINE);
--          menuline(108, " 100%"                  , OPTM_G_OSM_MODE );                         -- C_MENU_OSM_SCALING
--          menuline(109, " 94%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(110, " 88%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(111, " 81%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING   
--          menuline(112, " 75%"                   , OPTM_G_OSM_MODE + OPTM_G_STDSEL);          -- C_MENU_OSM_SCALING
--          menuline(113, " 69%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(114, " 63%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(115, " 56%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(116, " 50%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--          menuline(117, ""                       , OPTM_G_LINE);
--       menuline(118, " Back to Preferences"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Scale Close 7
--       menuline(119, " Audio"                 , OPTM_G_HEADLINE);
--       menuline(120, ""                       , OPTM_G_LINE);
--       menuline(121, " Stereo: %s"            , OPTM_G_SUBMENU); --8
--          menuline(122, " Stereo Mix"            , OPTM_G_HEADLINE);
--          menuline(123, ""                       , OPTM_G_LINE);
--          menuline(124, " Full Stereo"           , OPTM_G_STEREO + OPTM_G_STDSEL);            -- C_MENU_STEREO
--          menuline(125, " Wide Stereo"           , OPTM_G_STEREO);                            -- C_MENU_STEREO
--          menuline(126, " Narrow Stereo"         , OPTM_G_STEREO);                            -- C_MENU_STEREO
--          menuline(127, " Mono"                  , OPTM_G_STEREO);                            -- C_MENU_STEREO
--          menuline(128, ""                       , OPTM_G_LINE);            
--       menuline(129, " Back to Preferences"  , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- Audio Close 8
--    menuline(130, " A500 Filter"           , OPTM_G_A500FILT + OPTM_G_SINGLESEL + OPTM_G_STDSEL);   -- C_MENU_A500FILT
--    menuline(131, " LED  Filter"           , OPTM_G_LEDFILT + OPTM_G_SINGLESEL  + OPTM_G_STDSEL);   -- C_MENU_LEDFILT
--    menuline(132, ""                       , OPTM_G_LINE);         
--    menuline(133, " Keyboard"              , OPTM_G_HEADLINE);
--    menuline(134, ""                       , OPTM_G_LINE);
--    menuline(135, " Amiga"                 , OPTM_G_KBD);                              -- C_MENU_KBD_AMIGA
--    menuline(136, " MEGA65"                , OPTM_G_KBD + OPTM_G_STDSEL);
--    menuline(137, " OSM: %s"               , OPTM_G_SUBMENU); -- 9
--       menuline(138, " Help"                  , OPTM_G_OSMKEY + OPTM_G_STDSEL);         -- C_MENU_OSMKEY_HELP
--       menuline(139, " F11"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F11
--       menuline(140, " F13"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F13
--       menuline(141, " MEGA + Run/Stop"       , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_COMBO
--       menuline(142, ""                       , OPTM_G_LINE);
--    menuline(143, " Back to Preferences" , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- OSM Key Close 9
--    menuline(144, ""                       , OPTM_G_LINE);
--    menuline(145, " Help"                  , OPTM_G_HELPME + OPTM_G_HELP);
--    menuline(146, " About"                 , OPTM_G_ABOUT  + OPTM_G_HELP);
--    menuline(147, ""                       , OPTM_G_LINE);
--    menuline(148, " Close Menu"            , OPTM_G_CLOSE);
-- menuline(149, " Back to Main Menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- close preferences 3
-- menuline(150, ""                       , OPTM_G_LINE);
-- menuline(151, " Help"                  , OPTM_G_HELPME + OPTM_G_HELP);
-- menuline(152, " About"                 , OPTM_G_ABOUT  + OPTM_G_HELP);
-- menuline(153, ""                       , OPTM_G_LINE);
-- menuline(154, " Close Menu"            , OPTM_G_CLOSE);






-- menuline( 75, " Preferences"           , OPTM_G_SUBMENU);
--    menuline( 76, " Display"               , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 77, ""                       , OPTM_G_LINE);
--    menuline( 78, " HDMI: %s"              , OPTM_G_SUBMENU);
--       menuline( 79, " HDMI Settings"         , OPTM_G_TEXT + OPTM_G_HEADLINE);
--       menuline( 80, ""                       , OPTM_G_LINE);
--       menuline( 81, " 720p 50 Hz 16:9"       , OPTM_G_HDMI + OPTM_G_STDSEL);             -- C_MENU_HDMI_16_9_50
--       menuline( 82, " 576p 50 Hz 4:3"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_4_3_50
--       menuline( 83, " 576p 60 Hz 5:4"        , OPTM_G_HDMI);                             -- C_MENU_HDMI_5_4_60 
--       menuline( 84, ""                       , OPTM_G_LINE);
--       menuline( 85, " DVI (no sound)"        , OPTM_G_HDMIDVI + OPTM_G_SINGLESEL);
--       menuline( 86, ""                       , OPTM_G_LINE);
--       menuline( 87, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline( 88, " HDMI: %s"              , OPTM_G_SUBMENU);
--       menuline( 89, " HDMI Filter"           , OPTM_G_TEXT + OPTM_G_HEADLINE);
--       menuline( 90, ""                       , OPTM_G_LINE);
--       menuline( 91, " No Filter"             , OPTM_G_FILTER);                            -- C_MENU_FLT_NO_FILTER
--       menuline( 92, " Sharp Bilinear"        , OPTM_G_FILTER);                            -- C_MENU_FLT_SHARP
--       menuline( 93, " Bicubic"               , OPTM_G_FILTER);                            -- C_MENU_FLT_BICUBIC
--       menuline( 94, " Smooth"                , OPTM_G_FILTER);                            -- C_MENU_FLT_SMOOTH
--       menuline( 95, " Lanczos"               , OPTM_G_FILTER + OPTM_G_STDSEL);            -- C_MENU_FLT_LANCZOS
--       menuline( 96, " Scanlines"             , OPTM_G_FILTER);                            -- C_MENU_FLT_SCANLINES
--       menuline( 97, " CRT (S-Video)"         , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_SVIDEO
--       menuline( 98, " CRT (Composite)"       , OPTM_G_FILTER);                            -- C_MENU_FLT_CRT_COMPOSITE
--       menuline( 99, ""                       , OPTM_G_LINE);
--       menuline(100, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(101, " HDMI: Flicker-free"    , OPTM_G_HDMIFF + OPTM_G_SINGLESEL + OPTM_G_STDSEL);  -- C_MENU_HDMI_FF
--    menuline(102, " VGA : %s"              , OPTM_G_SUBMENU);
--       menuline(103, " VGA Display Mode"      , OPTM_G_TEXT + OPTM_G_HEADLINE);
--       menuline(104, ""                       , OPTM_G_LINE);
--       menuline(105, " Standard"              , OPTM_G_VGA + OPTM_G_STDSEL);                -- C_MENU_VGA_STD   
--       menuline(106, ""                       , OPTM_G_LINE);
--       menuline(107, " Retro 15 kHz mode"     , OPTM_G_TEXT);
--       menuline(108, ""                       , OPTM_G_LINE);
--       menuline(109, " 15 kHz with HS/VS"     , OPTM_G_VGA);                               -- C_MENU_VGA_15_HSVS
--       menuline(110, " 15 kHz with CSYNC"     , OPTM_G_VGA);                               -- C_MENU_VGA_15_CSYNC  
--       menuline(111, ""                       , OPTM_G_LINE);
--       menuline(112, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(113, " Reload Screen Config"  , OPTM_G_SCRRELOAD + OPTM_G_SINGLESEL);
--    menuline(114, " OSM Scale: %s"         , OPTM_G_SUBMENU);
--       menuline(115, " OSM Scaling"           , OPTM_G_TEXT + OPTM_G_HEADLINE);
--       menuline(116, ""                       , OPTM_G_LINE);
--       menuline(117, " 100%"                  , OPTM_G_OSM_MODE + OPTM_G_STDSEL);          -- C_MENU_OSM_SCALING
--       menuline(118, " 94%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(119, " 88%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(120, " 81%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING   
--       menuline(121, " 75%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(122, " 69%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(123, " 63%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(124, " 56%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(125, " 50%"                   , OPTM_G_OSM_MODE);                          -- C_MENU_OSM_SCALING
--       menuline(126, ""                       , OPTM_G_LINE);
--       menuline(127, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(128, ""                       , OPTM_G_LINE);
--    menuline(129, " Audio"                 , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(130, ""                       , OPTM_G_LINE);
--    menuline(131, " Stereo: %s"            , OPTM_G_SUBMENU);
--       menuline(132, " Stereo Mix"            , OPTM_G_TEXT + OPTM_G_HEADLINE);
--       menuline(133, ""                       , OPTM_G_LINE);
--       menuline(134, " Full Stereo"           , OPTM_G_STEREO + OPTM_G_STDSEL);
--       menuline(135, " Wide Stereo"           , OPTM_G_STEREO);
--       menuline(136, " Narrow Stereo"         , OPTM_G_STEREO);
--       menuline(137, " Mono"                  , OPTM_G_STEREO);
--       menuline(138, ""                       , OPTM_G_LINE);
--       menuline(139, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(140, " A500 Filter"           , OPTM_G_A500FILT + OPTM_G_SINGLESEL + OPTM_G_STDSEL);
--    menuline(141, " LED  Filter"           , OPTM_G_LEDFILT + OPTM_G_SINGLESEL  + OPTM_G_STDSEL);
--    menuline(142, ""                       , OPTM_G_LINE);
--    menuline(143, " Keyboard"              , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(144, ""                       , OPTM_G_LINE);
--    menuline(145, " Amiga"                 , OPTM_G_KBD);                              -- C_MENU_KBD_AMIGA
--    menuline(146, " MEGA65"                , OPTM_G_KBD + OPTM_G_STDSEL);
--    menuline(147, " OSM Key: %s"           , OPTM_G_SUBMENU);
--       menuline(148, " Key to open the menu"  , OPTM_G_TEXT + OPTM_G_HEADLINE);
--       menuline(149, ""                       , OPTM_G_LINE);
--       menuline(150, " Help"                  , OPTM_G_OSMKEY + OPTM_G_STDSEL);         -- C_MENU_OSMKEY_HELP
--       menuline(151, " F11"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F11
--       menuline(152, " F13"                   , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_F13
--       menuline(153, " MEGA + Run/Stop"       , OPTM_G_OSMKEY);                         -- C_MENU_OSMKEY_COMBO
--       menuline(154, ""                       , OPTM_G_LINE);
--       menuline(155, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(156, ""                       , OPTM_G_LINE);
--    menuline(157, " Chipset: %s"           , OPTM_G_SUBMENU);
--    menuline(158, " Chipset Options"       , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(159, ""                       , OPTM_G_LINE);
--    menuline(160, " OCS"                   , OPTM_G_CHIPSET + OPTM_G_STDSEL);
--    menuline(161, " ECS"                   , OPTM_G_CHIPSET);
--    menuline(162, " AGA"                   , OPTM_G_CHIPSET);
--    menuline(163, ""                       , OPTM_G_LINE);
--    menuline(164, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(165, " Memory Path: %s"       , OPTM_G_SUBMENU);
--    menuline(166, ""                       , OPTM_G_LINE);
--    menuline(167, " Set Memory Path"       , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(168, ""                       , OPTM_G_LINE);
--    menuline(169, " HyperRAM"              , OPTM_G_MEMORY_PATH + OPTM_G_STDSEL);
--    menuline(170, " SDRAM"                 , OPTM_G_MEMORY_PATH);
--    menuline(171, ""                       , OPTM_G_LINE);
--    menuline(172, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(173, " Memory"                , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline(174, ""                       , OPTM_G_LINE);
--    menuline(175, " CHIP: %s"              , OPTM_G_SUBMENU);
--    menuline(176, " 0.5Mb"                 , OPTM_G_MEMORY + OPTM_G_STDSEL);
--    menuline(177, " 1.0Mb"                 , OPTM_G_MEMORY );
--    menuline(178, " 1.5Mb"                 , OPTM_G_MEMORY );
--    menuline(179, " 2.0Mb"                 , OPTM_G_MEMORY );
--    menuline(180, ""                       , OPTM_G_LINE);
--    menuline(181, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(182, " SLOW: %s"              , OPTM_G_SUBMENU);
--    menuline(183, " 0.5Mb"                 , OPTM_G_MEMORY + OPTM_G_STDSEL);
--    menuline(184, " 1.0Mb"                 , OPTM_G_MEMORY );
--    menuline(185, " 1.5Mb"                 , OPTM_G_MEMORY );
--    menuline(186, ""                       , OPTM_G_LINE);
--    menuline(187, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);
--    menuline(182, " FAST: %s"              , OPTM_G_SUBMENU);                  -- Placeholders
--    menuline(183, " 4.0Mb"                 , OPTM_G_MEMORY + OPTM_G_STDSEL);   -- Placeholders
--    menuline(184, " 8.0Mb"                 , OPTM_G_MEMORY );                  -- Placeholders
--    menuline(185, ""                       , OPTM_G_LINE);                     -- Placeholders 
--    menuline(186, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);   -- Placeholders
-- menuline(187, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU); -- close preferences


-- menuline( 66, " Profile: %s"           , OPTM_G_SUBMENU);
--    menuline( 67, " Amiga Profile"         , OPTM_G_TEXT + OPTM_G_HEADLINE);
--    menuline( 68, ""                       , OPTM_G_LINE);
--    menuline( 69, " User Defined"          , OPTM_G_PROFILE + OPTM_G_STDSEL);
--    menuline( 70, " A500"                  , OPTM_G_PROFILE);
--    menuline( 71, " A600"                  , OPTM_G_PROFILE);
--    menuline( 72, " A1200"                 , OPTM_G_PROFILE);
--    menuline( 73, ""                       , OPTM_G_LINE);
--    menuline( 74, " Back to main menu"     , OPTM_G_CLOSE + OPTM_G_SUBMENU);



-- Count the total number of characters used in all menu lines
-- Used to avoid sending more characters than necessary, i.e. blank trailing spaces in the menu list
total_used := 0;
for i in 0 to MAX_MENU_LINES-1 loop
   total_used := total_used + line_len(i);
end loop;



   if falling_edge(clk_i) then

      index := to_integer(unsigned(address_i(11 downto 0)));
      whs_page_index  := to_integer(unsigned(address_i(19 downto 12)));
      whs_array_index := to_integer(unsigned(address_i(23 downto 20)));

      data_o <= x"EEEE";

      -----------------------------------------------------------------------------------
      -- Welcome & Help System: upper 4 bits of address equal SEL_WHS' upper 4 bits
      -----------------------------------------------------------------------------------

      if address_i(27 downto 24) = SEL_WHS(15 downto 12) then

         if  whs_array_index < WHS_RECORDS then
            if index = 4095 then
               data_o <= std_logic_vector(to_unsigned(WHS(whs_array_index).page_count, 16));
            else
               if index < WHS(whs_array_index).page_length(whs_page_index) then
                  data_o <= str2data(WHS_DATA, WHS(whs_array_index).page_start(whs_page_index) + index);
               else
                  data_o <= (others => '0'); -- zero-terminated strings
               end if;
            end if;
         end if;

      -----------------------------------------------------------------------------------
      -- All other selectors, which are 16-bit values
      -----------------------------------------------------------------------------------

      else

         case address_i(27 downto 12) is
            when SEL_GENERAL           => data_o <= getGenConf(index);
            when SEL_DIR_START         => data_o <= str2data(DIR_START, index);
            when SEL_CFG_FILE          => data_o <= str2data(CFG_FILE, index);
            when SEL_CORENAME          => data_o <= str2data(CORENAME, index);
            -- when SEL_OPTM_ITEMS        => data_o <= str2data(OPTM_ITEMS, index);
            when SEL_OPTM_ITEMS        => data_o <= str2data(menuitems_flatten(OPTM_SIZE, line_item, line_len)(1 to total_used), index);            
            when SEL_OPTM_MOUNT_STR    => data_o <= str2data(OPTM_S_MOUNT, index);
            when SEL_OPTM_CRTROM_STR   => data_o <= str2data(OPTM_S_CRTROM, index);
            when SEL_OPTM_SAVING_STR   => data_o <= str2data(OPTM_S_SAVING, index);
            
            -- when SEL_OPTM_GROUPS       => data_o <= std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(15)) &
            --                                         std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(14)) & "0" &
            --                                         std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(12)) & "0000" &
            --                                         std_logic_vector(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(7 downto 0));
            -- when SEL_OPTM_STDSEL       => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(8));
            -- when SEL_OPTM_LINES        => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(9));
            -- when SEL_OPTM_START        => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(10));
            -- when SEL_OPTM_MOUNT_DRV    => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(11));
            -- when SEL_OPTM_HELP         => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(13));
            -- when SEL_OPTM_SINGLESEL    => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(15));
            -- when SEL_OPTM_CRTROM       => data_o <= x"000" & "000" & std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(16));

            -- -- Smart dependencies (M2M-UPSTREAM osm-deps). Index 4095 is the feature
            -- -- probe: a config.vhd without this arm falls through to "when others =>
            -- -- null" and keeps the x"EEEE" pre-assignment, which OPTM_DEPS_PROBE reads
            -- -- as "feature not available" - so the firmware stays compatible with an
            -- -- older core. x"2DEF" selects dependency format 2 (4-bit item mask).
            -- -- Served word: bit 12 = dependent flag, bits 11-8 = mother item mask,
            -- -- bits 7-0 = mother group id.

            -- when SEL_OPTM_DEPS         => if index = 4095 then
            --                                  data_o <= x"2DEF";
            --                               else
            --                                  data_o <= "000" &
            --                                     std_logic(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(29)) &
            --                                     std_logic_vector(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(28 downto 25)) &
            --                                     std_logic_vector(to_unsigned(OPTM_GROUPS(index), OPTM_GTC)(24 downto 17));
            --                               end if;



            when SEL_OPTM_GROUPS       => data_o <= std_logic(to_unsigned(line_grp(index), OPTM_GTC)(15)) &
                                                    std_logic(to_unsigned(line_grp(index), OPTM_GTC)(14)) & "0" &
                                                    std_logic(to_unsigned(line_grp(index), OPTM_GTC)(12)) & "0000" &
                                                    std_logic_vector(to_unsigned(line_grp(index), OPTM_GTC)(7 downto 0));
            when SEL_OPTM_STDSEL       => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(8));
            when SEL_OPTM_LINES        => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(9));
            when SEL_OPTM_START        => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(10));
            when SEL_OPTM_MOUNT_DRV    => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(11));
            when SEL_OPTM_HELP         => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(13));
            when SEL_OPTM_SINGLESEL    => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(15));
            when SEL_OPTM_CRTROM       => data_o <= x"000" & "000" & std_logic(to_unsigned(line_grp(index), OPTM_GTC)(16));             
            
            when SEL_OPTM_DEPS         => if index = 4095 then
                                             data_o <= x"2DEF";
                                          else
                                             data_o <= "000" &
                                                std_logic(to_unsigned(line_grp(index), OPTM_GTC)(29)) &
                                                std_logic_vector(to_unsigned(line_grp(index), OPTM_GTC)(28 downto 25)) &
                                                std_logic_vector(to_unsigned(line_grp(index), OPTM_GTC)(24 downto 17));
                                          end if;


            when SEL_OPTM_ICOUNT       => data_o <= x"00" & std_logic_vector(to_unsigned(OPTM_SIZE, 8));
            when SEL_OPTM_DIMENSIONS   => data_o <= getDXDY(OPTM_DX, OPTM_DY, index);      

            when others                => null;
         end case;
      end if;
   end if;
end process;

end architecture beh;
