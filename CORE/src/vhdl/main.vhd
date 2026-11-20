----------------------------------------------------------------------------------
-- Amiga 500 for MEGA65 (AExp)
--
-- Wrapper for the MiSTer Minimig core that runs exclusively in the core's
-- clock domain (28.375 MHz). This file replaces MiSTer's emu module
-- (Minimig.sv): clocking enables, CPU phase generation, host configuration,
-- ADF floppy service, keyboard, video and audio glue.
--
-- doc/developers/architecture.md, section 2 (From the board to the Amiga
-- chips), describes how this file connects Minimig, fx68k and the framework.
--
-- Based on the MiSTer2MEGA65 framework template, done by sy2002 and MJoergen
-- in 2022 and licensed under GPL v3.
-- Amiga 500 port (AExp) done by sy2002 in 2026.
-- Module update by David Raynor (Kiwi) Nov 2026
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.video_modes_pkg.all;
use work.sdram_pkg.all;

entity main is
   generic (
      G_VDNUM                 : natural;                    -- amount of virtual drives
      G_ADF_BASE_DF0          : std_logic_vector(21 downto 0);  -- df0 image HyperRAM word base
      G_ADF_BASE_DF1          : std_logic_vector(21 downto 0);  -- df1 image HyperRAM word base
      G_ADF_BASE_DF2          : std_logic_vector(21 downto 0);  -- df2 image HyperRAM word base
      G_SDRAM                 : boolean := false
   );
   port (
      clk_main_i              : in  std_logic;
      hr_clk_i                : in  std_logic;
      hr_rst_i                : in  std_logic;
      ram_hyperram_i          : in std_logic := '1';
      ram_backend_ready_o     : out std_logic;
      sdram_clk_i             : in std_logic := '0';
      sdram_sample_clk_i      : in std_logic := '0';
      sdram_rst_i             : in std_logic := '1';
      sdram_dq_i              : in std_logic_vector(15 downto 0) := (others => '0');
      sdram_o                 : out sdram_output_t;
      reset_soft_i            : in  std_logic;
      reset_hard_i            : in  std_logic;
      pause_i                 : in  std_logic;

      -- MiSTer core main clock speed:
      -- Make sure you pass very exact numbers here, because they are used for avoiding clock drift at derived clocks
      clk_main_speed_i        : in  natural;

      -- Analog (VGA) output configuration: '1' = one of the retro 15 kHz OSM
      -- modes is selected, i.e. the framework's scandoubler is bypassed; the
      -- OSM overlay sampling rate follows suit (see video_ce_ovl_o)
      video_retro15khz_i      : in  std_logic;

      -- Video output
      video_ce_o              : out std_logic;
      video_ce_ovl_o          : out std_logic;
      video_red_o             : out std_logic_vector(7 downto 0);
      video_green_o           : out std_logic_vector(7 downto 0);
      video_blue_o            : out std_logic_vector(7 downto 0);
      video_vs_o              : out std_logic;
      video_hs_o              : out std_logic;
      video_hblank_o          : out std_logic;
      video_vblank_o          : out std_logic;
      video_fl_o              : out std_logic;   -- interlace field flag: toggles per field
                                                 -- while the Amiga sets BPLCON0 LACE, constant
                                                 -- '0' otherwise; drives ascal's weave deinterlacer

      -- Master volume from the OSM "Volume" radio (5% steps): 0 = mute .. 20 = 100%.
      -- Applied below as a perceptual, loudness-linear attenuation on the final
      -- Paula mix, so it affects the HDMI and analog audio outputs equally.
      audio_volume_i          : in  natural range 0 to 20;
      -- OSM "Mute Sound" toggle; ORed with the CTRL+MEGA+M keyboard mute
      audio_mute_i            : in  std_logic;

      -- Paula output filters + stereo crossfeed (OSM "Audio" section): static
      -- bits from mega65.vhd, applied in audio_filters.vhd between Paula and
      -- the master volume (see audio_filters.vhd for the semantics)
      audio_a500_filter_i     : in  std_logic;
      audio_led_filter_i      : in  std_logic;
      audio_stereo_mix_i      : in  std_logic_vector(1 downto 0);

      -- Audio output (Signed PCM)
      audio_left_o            : out signed(15 downto 0);
      audio_right_o           : out signed(15 downto 0);

      -- LEDs of the simulated Amiga
      pwr_led_o               : out std_logic;
      fdd_led_o               : out std_logic;

      -- ADF floppy mount status (from adf_mount_wrapper via mega65.vhd,
      -- already CDC'd to clk_main)
      adf_mounted_i           : in  std_logic_vector( 2 downto 0);
      adf_tracks_i            : in  std_logic_vector(23 downto 0);

      -- ADF write-back: arming flag (CDC'd like the mount status) and the
      -- dirty-track event channel (two-phase toggle handshake towards
      -- adf_mount_wrapper; the cdc_stable instances live in mega65.vhd)
      adf_writable_i          : in  std_logic_vector(2 downto 0);
      adf_wr_track_o          : out std_logic_vector(7 downto 0);
      adf_wr_req_o            : out std_logic_vector(2 downto 0);
      adf_wr_ack_i            : in  std_logic_vector(2 downto 0);

      -- ADF floppy image read/write port: Avalon-MM master in the clk_main
      -- domain (post avm_cache; mega65.vhd crosses it to the HyperRAM clock)
      adf_avm_write_o         : out std_logic;
      adf_avm_read_o          : out std_logic;
      adf_avm_address_o       : out std_logic_vector(31 downto 0);
      adf_avm_writedata_o     : out std_logic_vector(15 downto 0);
      adf_avm_byteenable_o    : out std_logic_vector( 1 downto 0);
      adf_avm_burstcount_o    : out std_logic_vector( 7 downto 0);
      adf_avm_readdata_i      : in  std_logic_vector(15 downto 0);
      adf_avm_readdatavalid_i : in  std_logic;
      adf_avm_waitrequest_i   : in  std_logic;

      chip_avm_write_o          : out std_logic;
      chip_avm_read_o           : out std_logic;
      chip_avm_address_o        : out std_logic_vector(31 downto 0);
      chip_avm_writedata_o      : out std_logic_vector(15 downto 0);
      chip_avm_byteenable_o     : out std_logic_vector(1 downto 0);
      chip_avm_burstcount_o     : out std_logic_vector(7 downto 0);
      chip_avm_readdata_i       : in std_logic_vector(15 downto 0);
      chip_avm_readdatavalid_i  : in std_logic;
      chip_avm_waitrequest_i    : in std_logic;



      -- M2M Keyboard interface
      kb_key_num_i            : in  integer range 0 to 79;    -- cycles through all MEGA65 keys
      kb_key_pressed_n_i      : in  std_logic;                -- low active: debounced feedback: is kb_key_num_i pressed right now?

      -- Keyboard mapping mode: '1' = Amiga (pure positional), '0' = MEGA65
      -- (semantic "cap is law"; default). Static OSM bit, see keyboard.vhd (GitHub #6).
      keyboard_mode_i         : in  std_logic;

      -- Slow RAM (A501) toggle: '1' = 512 KB Slow RAM at $C00000 present (default),
      -- '0' = chip-RAM-only A500. Static OSM bit, sampled by amiga_config while the
      -- Amiga is in reset and encoded in the replayed userio memory config (GitHub #20).
      slow_ram_i              : in  std_logic;

      -- Chip RAM configuration based on the OSM RAMCHIP selection.
      chip_ram_cfg_i          : in std_logic_vector(1 downto 0);
      -- SLOW RAM configuration based on the OSM RAMSLOW selection.
      slow_ram_cfg_i          : in std_logic_vector(1 downto 0);

      -- Chipset configuration based on the OSM CHIPSET selection.
      chipset_cfg_i            : in std_logic_vector(4 downto 0);
      -- CPU configuration based on the OSM CPU selection.
      cpu_cfg_i                : in std_logic_vector(7 downto 0);

      -- Hardware Floppy (the MEGA65's real internal drive as an Amiga unit).
      -- Drive map from the OSM "Drive Settings" submenu (static in clk_main;
      -- changes trigger the amiga_cold_boot reset in mega65.vhd):
      drv_count_i             : in  std_logic_vector(1 downto 0);  -- Amiga units minus one
      hwf_adf_en_i            : in  std_logic_vector(2 downto 0);  -- unit is a simulated drive
      hwf_phys_unit_i         : in  std_logic_vector(1 downto 0);  -- unit of the physical drive
      hwf_phys_en_i           : in  std_logic;                     -- '1' = physical unit exists
      -- CIA-B drive-control taps towards the connector (pin driving lives in
      -- mega65.vhd next to the f_* ports):
      hwf_fdd_ctrl_o          : out std_logic_vector(7 downto 0);  -- {motor_n,sel3..0_n,side,direc,step_n}
      hwf_motor_on_o          : out std_logic_vector(3 downto 0);  -- per-unit motor latches
      -- conditioned real drive status (synced to clk_main in mega65.vhd):
      hwf_change_n_i          : in  std_logic;
      hwf_wprot_n_i           : in  std_logic;
      hwf_track0_n_i          : in  std_logic;
      hwf_ready_n_i           : in  std_logic;
      hwf_index_i             : in  std_logic;
      hwf_present_i           : in  std_logic;
      -- reconstructed MFM word stream (read side of the front-end FIFO):
      hwf_rd_data_i           : in  std_logic_vector(15 downto 0);
      hwf_rd_empty_i          : in  std_logic;
      hwf_rd_en_o             : out std_logic;
      -- live DSKSYNC towards the front-end bit-aligner:
      hwf_dsksync_o           : out std_logic_vector(15 downto 0);
      -- diag: Gray-coded count of physical data words served into Paula:
      hwf_served_gray_o       : out std_logic_vector(15 downto 0);
      -- diag: store-signature pair (engine-served vs Paula-stored, first
      -- 1024 words after the sync match of each read attempt) + counters:
      hwf_eng_sig_o           : out std_logic_vector(15 downto 0);
      hwf_eng_ses_o           : out std_logic_vector(7 downto 0);
      hwf_eng_done_o          : out std_logic;
      hwf_eng_c64_o           : out std_logic_vector(15 downto 0);
      hwf_eng_c256_o          : out std_logic_vector(15 downto 0);
      -- diag: '1' while a physical read stream session is open (gates the
      -- margin instrumentation in physical_fdd_top):
      hwf_serving_o           : out std_logic;
      -- '1' while that session streams words past its serve-start sync
      -- (gates the WORDSYNC-conditional framing hold, see
      -- doc/developers/hardware-floppy.md, section 4.4):
      hwf_serving_data_o      : out std_logic;
      hwf_pau_sig_o           : out std_logic_vector(15 downto 0);
      hwf_pau_att_o           : out std_logic_vector(7 downto 0);
      hwf_pau_c64_o           : out std_logic_vector(15 downto 0);
      hwf_pau_c256_o          : out std_logic_vector(15 downto 0);
      hwf_pau_tap_o           : out std_logic_vector(127 downto 0);
      hwf_pau_ws_o            : out std_logic;
      -- DSKBYTR observation surface A/B revert bit (diag 0x35 bit 8), synced
      -- to clk_main in mega65.vhd; 1 = disable the surface (see paula_floppy.v):
      hwf_obs_legacy_i        : in  std_logic := '0';

      -- Hardware Floppy write datapath (doc/developers/hardware-floppy.md,
      -- section 6). The tap and the FIFO level are pure core-domain wires to
      -- physical_fdd_top; the writer's status levels and the precomp mode
      -- arrive already cdc_stable'd from the 50 MHz domain in mega65.vhd.
      hwf_wr_valid_o          : out std_logic;
      hwf_wr_data_o           : out std_logic_vector(15 downto 0);
      hwf_wr_session_o        : out std_logic;
      hwf_wr_abort_o          : out std_logic;
      hwf_wr_precomp_o        : out std_logic;
      hwf_wr_track_o          : out std_logic_vector(7 downto 0);
      hwf_wr_level_i          : in  unsigned(2 downto 0) := (others => '0');
      hwf_wr_busy_i           : in  std_logic := '0';
      hwf_wr_ok_i             : in  std_logic := '0';
      hwf_selected_i          : in  std_logic := '0';   -- real per-drive /SEL
      hwf_wr_precmode_i       : in  std_logic_vector(1 downto 0) := "00";

      -- MEGA65 joysticks and paddles/mouse/potentiometers
      joy_1_up_n_i            : in  std_logic;
      joy_1_down_n_i          : in  std_logic;
      joy_1_left_n_i          : in  std_logic;
      joy_1_right_n_i         : in  std_logic;
      joy_1_fire_n_i          : in  std_logic;

      joy_2_up_n_i            : in  std_logic;
      joy_2_down_n_i          : in  std_logic;
      joy_2_left_n_i          : in  std_logic;
      joy_2_right_n_i         : in  std_logic;
      joy_2_fire_n_i          : in  std_logic;

      pot1_x_i                : in  std_logic_vector(7 downto 0);
      pot1_y_i                : in  std_logic_vector(7 downto 0);
      pot2_x_i                : in  std_logic_vector(7 downto 0);
      pot2_y_i                : in  std_logic_vector(7 downto 0);

        -- QNICE Interface for RAM scrub and ROM load data
     qnice_clk_i             : in std_logic;
     qnice_rst_i             : in std_logic;
     qnice_dev_id_i          : in std_logic_vector(15 downto 0);
     qnice_dev_ce_i          : in std_logic;
     qnice_dev_we_i          : in std_logic;
     qnice_dev_addr_i        : in std_logic_vector(27 downto 0);
     qnice_dev_data_i        : in std_logic_vector(15 downto 0);
     qnice_dev_data_o        : out std_logic_vector(15 downto 0);
     amiga_chip_scrub        : in std_logic;                                         -- Amiga Chip RAM scrub input (active high)
     amiga_chip_scrub_addr   : in std_logic_vector(17 downto 0);                     -- Amiga Chip RAM scrub address input (22-bit) 



      -- Current date/time from the MEGA65 battery-backed RTC.
      -- MiSTer 65-bit format (see minimig.v / rtc_controller.vhd): bits 63-0 =
      -- MSM6242B BCD nibbles, bit 64 = "new value" toggle. Already CDC'd to
      -- clk_main_i by the framework, so it needs no further synchronisation
      -- (GitHub #13).
      rtc_i                   : in  std_logic_vector(64 downto 0)
   );
end entity main;

architecture synthesis of main is

-- Define the Signal Record types -------------------------------------------------------------------------------------------------------------
-- Record type for In Ports of the entity. 
-- This is used to group all input signals into a single record for easier handling and passing to submodules.
type ip_type is record
      clk_main_i              : std_logic;
      reset_soft_i            : std_logic;
      reset_hard_i            : std_logic;
      pause_i                 : std_logic;   
      clk_main_speed_i        : natural;
      video_retro15khz_i      : std_logic;
      audio_volume_i          : natural range 0 to 20;
      audio_mute_i            : std_logic;
      audio_a500_filter_i     : std_logic;
      audio_led_filter_i      : std_logic;
      audio_stereo_mix_i      : std_logic_vector(1 downto 0);
      adf_mounted_i           : std_logic_vector( 2 downto 0);
      adf_tracks_i            : std_logic_vector(23 downto 0);
      adf_writable_i          : std_logic_vector(2 downto 0);
      adf_wr_ack_i            : std_logic_vector(2 downto 0);
      adf_avm_readdata_i      : std_logic_vector(15 downto 0);
      adf_avm_readdatavalid_i : std_logic;
      adf_avm_waitrequest_i   : std_logic;
      -- M2M Keyboard interface
      kb_key_num_i            : integer range 0 to 79;    -- cycles through all MEGA65 keys
      kb_key_pressed_n_i      : std_logic;                -- low active: debounced feedback: is kb_key_num_i pressed right now?
      -- Keyboard mapping mode: '1' = Amiga (pure positional), '0' = MEGA65
      keyboard_mode_i         : std_logic;
      -- Slow RAM (A501) toggle: '1' = 512 KB Slow RAM at $C00000 present (default), '0' = not present
      slow_ram_i              : std_logic;
      -- Chip RAM configuration based on the OSM RAMCHIP selection.
      chip_ram_cfg_i           : std_logic_vector(1 downto 0);
      -- SLOW RAM configuration based on the OSM RAMSLOW selection.
      slow_ram_cfg_i           : std_logic_vector(1 downto 0);
      -- Configuration of the Amiga chipset (C_MENU_CHIPSET)
      chipset_cfg_i            : std_logic_vector(4 downto 0);
      -- CPU configuration based on the OSM CPU selection.
      cpu_cfg_i                : std_logic_vector(7 downto 0);

      -- Hardware Floppy (the MEGA65's real internal drive as an Amiga unit).      
      drv_count_i             : std_logic_vector(1 downto 0);  -- Amiga units minus one
      hwf_adf_en_i            : std_logic_vector(2 downto 0);  -- unit is a simulated drive
      hwf_phys_unit_i         : std_logic_vector(1 downto 0);  -- unit of the physical drive
      hwf_phys_en_i           : std_logic;                     -- '1' = physical unit exists
      hwf_change_n_i          : std_logic;
      hwf_wprot_n_i           : std_logic;
      hwf_track0_n_i          : std_logic;
      hwf_ready_n_i           : std_logic;
      hwf_index_i             : std_logic;
      hwf_present_i           : std_logic;
      hwf_rd_data_i           : std_logic_vector(15 downto 0);
      hwf_rd_empty_i          : std_logic;
      hwf_obs_legacy_i        : std_logic;
      hwf_wr_level_i          : unsigned(2 downto 0);
      hwf_wr_busy_i           : std_logic;
      hwf_wr_ok_i             : std_logic;
      hwf_selected_i          : std_logic;   -- real per-drive /SEL
      hwf_wr_precmode_i       : std_logic_vector(1 downto 0);
      -- MEGA65 joysticks and paddles/mouse/potentiometers
      joy_1_up_n_i            : std_logic;
      joy_1_down_n_i          : std_logic;
      joy_1_left_n_i          : std_logic;
      joy_1_right_n_i         : std_logic;
      joy_1_fire_n_i          : std_logic;
      joy_2_up_n_i            : std_logic;
      joy_2_down_n_i          : std_logic;
      joy_2_left_n_i          : std_logic;
      joy_2_right_n_i         : std_logic;
      joy_2_fire_n_i          : std_logic;
      pot1_x_i                : std_logic_vector(7 downto 0);
      pot1_y_i                : std_logic_vector(7 downto 0);
      pot2_x_i                : std_logic_vector(7 downto 0);
      pot2_y_i                : std_logic_vector(7 downto 0);
      rtc_i                   : std_logic_vector(64 downto 0);      
end record;

-- Record type for Out Ports of the entity
-- This is used to group all output signals into a single record for easier handling and passing to submodules.
type op_type is record
      -- Video output
      video_ce_o              : std_logic;
      video_ce_ovl_o          : std_logic;
      video_red_o             : std_logic_vector(7 downto 0);
      video_green_o           : std_logic_vector(7 downto 0);
      video_blue_o            : std_logic_vector(7 downto 0);
      video_vs_o              : std_logic;
      video_hs_o              : std_logic;
      video_hblank_o          : std_logic;
      video_vblank_o          : std_logic;
      video_fl_o              : std_logic;  
      -- Audio output (Signed PCM)
      audio_left_o            : signed(15 downto 0);
      audio_right_o           : signed(15 downto 0);
      -- LEDs of the simulated Amiga
      pwr_led_o               : std_logic;
      fdd_led_o               : std_logic;
      adf_wr_track_o          : std_logic_vector(7 downto 0);
      adf_wr_req_o            : std_logic_vector(2 downto 0);
      adf_avm_write_o         : std_logic;
      adf_avm_read_o          : std_logic;
      adf_avm_address_o       : std_logic_vector(31 downto 0);
      adf_avm_writedata_o     : std_logic_vector(15 downto 0);
      adf_avm_byteenable_o    : std_logic_vector( 1 downto 0);
      adf_avm_burstcount_o    : std_logic_vector( 7 downto 0);
      hwf_fdd_ctrl_o          : std_logic_vector(7 downto 0);  -- {motor_n,sel3..0_n,side,direc,step_n}
      hwf_motor_on_o          : std_logic_vector(3 downto 0);  -- per-unit motor latches
      hwf_rd_en_o             : std_logic;
      hwf_dsksync_o           : std_logic_vector(15 downto 0);
      hwf_served_gray_o       : std_logic_vector(15 downto 0);
      hwf_eng_sig_o           : std_logic_vector(15 downto 0);
      hwf_eng_ses_o           : std_logic_vector(7 downto 0);
      hwf_eng_done_o          : std_logic;
      hwf_eng_c64_o           : std_logic_vector(15 downto 0);
      hwf_eng_c256_o          : std_logic_vector(15 downto 0);
      hwf_serving_o           : std_logic;
      hwf_serving_data_o      : std_logic;
      hwf_pau_sig_o           : std_logic_vector(15 downto 0);
      hwf_pau_att_o           : std_logic_vector(7 downto 0);
      hwf_pau_c64_o           : std_logic_vector(15 downto 0);
      hwf_pau_c256_o          : std_logic_vector(15 downto 0);
      hwf_pau_tap_o           : std_logic_vector(127 downto 0);
      hwf_pau_ws_o            : std_logic;
      hwf_wr_valid_o          : std_logic;
      hwf_wr_data_o           : std_logic_vector(15 downto 0);
      hwf_wr_session_o        : std_logic;
      hwf_wr_abort_o          : std_logic;
      hwf_wr_precomp_o        : std_logic;
      hwf_wr_track_o          : std_logic_vector(7 downto 0);
end record;



   ---------------------------------------------------------------------------
   -- Signals
   ---------------------------------------------------------------------------
    signal ip          : ip_type;
    signal op          : op_type;    

   -- Reset mapping, replacing the reset_d synchronizer of MiSTer's Minimig.sv.
   -- Modelled on the "RESET SEMANTICS" of C64MEGA65 main.vhd, but simpler:
   -- there is no prevent_reset, because the core uses no vdrives, and the hard
   -- and the soft reset both reset the whole Amiga. The CTRL+MEGA+RESTORE
   -- warm-boot pulse of keyboard.vhd is a third source, like the reset line of
   -- the keyboard controller in a real Amiga.
   signal amiga_rst        : std_logic := '1';
   signal kbd_core_reset   : std_logic;

   -- amiga_clk outputs
   signal clk7_en          : std_logic;
   signal clk7n_en         : std_logic;
   signal c1               : std_logic;
   signal c3               : std_logic;
   signal cck              : std_logic;
   signal eclk             : std_logic_vector(9 downto 0);

   -- CPU <-> minimig chip bus
   signal cpu_addr         : std_logic_vector(23 downto 1);
   signal cpu_dout         : std_logic_vector(15 downto 0);   -- minimig -> CPU
   signal cpu_din          : std_logic_vector(15 downto 0);   -- CPU -> minimig
   signal cpu_ipl_n        : std_logic_vector(2 downto 0);
   signal cpu_as_n         : std_logic;
   signal cpu_uds_n        : std_logic;
   signal cpu_lds_n        : std_logic;
   signal cpu_rw           : std_logic;
   signal cpu_dtack_n      : std_logic;
   signal cpu_reset_n      : std_logic;                       -- minimig -> CPU reset
   signal cpu_reset_out_n  : std_logic;                       -- fx68k RESET instruction feedback
   signal cpu_nmi_addr     : std_logic_vector(31 downto 0);

   -- fx68k phase enables:
   -- one clk28 wide each, 7.09 MHz rate, 180 degrees apart, aligned to c1/c3
   signal cpu_ph1          : std_logic := '0';
   signal cpu_ph2          : std_logic := '0';

   -- shared minimig host bus: amiga_config (userio channel, enable io_uio) and
   -- adf_track_engine (floppy channel, enable io_fpga) share IO_STROBE/IO_DIN.
   -- The enables are mutually exclusive by construction: amiga_config owns the
   -- bus from reset until it parks in ST_DONE (cfg_done), the engine only runs
   -- while cfg_done='1' and drops everything the moment amiga_rst asserts.
   signal io_uio           : std_logic;
   signal io_fpga          : std_logic;
   signal io_strobe        : std_logic;
   signal io_din           : std_logic_vector(15 downto 0);
   signal io_dout          : std_logic_vector(15 downto 0);
   signal io_wait          : std_logic;

   signal cfg_strobe       : std_logic;
   signal cfg_din          : std_logic_vector(15 downto 0);
   signal cfg_done         : std_logic;

   signal eng_strobe       : std_logic;
   signal eng_din          : std_logic_vector(15 downto 0);

   -- adf_track_engine -> avm_cache (raw single-word Avalon reads)
   signal flp_avm_write         : std_logic;
   signal flp_avm_read          : std_logic;
   signal flp_avm_address       : std_logic_vector(31 downto 0);
   signal flp_avm_writedata     : std_logic_vector(15 downto 0);
   signal flp_avm_byteenable    : std_logic_vector( 1 downto 0);
   signal flp_avm_burstcount    : std_logic_vector( 7 downto 0);
   signal flp_avm_readdata      : std_logic_vector(15 downto 0);
   signal flp_avm_readdatavalid : std_logic;
   signal flp_avm_waitrequest   : std_logic;

   -- The cache is reset with the Amiga and flushed after every change of the
   -- mount vector (p_adf_cache_flush below); in-flight HyperRAM responses of
   -- an aborted fetch are discarded (the C64MEGA65 REU pattern). amiga_rst can
   -- be as short as 64 cycles (keyboard warm boot), shorter than a worst-case
   -- in-flight burst, so the reset duration is not what protects the engine:
   -- (a) avm_cache ignores readdatavalid outside its refill state, and (b)
   -- after a reset the engine issues no read before its bus grant plus one
   -- poll delay (more than 1 ms), long after any residue has drained.
   signal adf_cache_rst    : std_logic;
   signal adf_avm_busy     : std_logic;
   signal adf_avm_write_int : std_logic;
   signal adf_avm_read_int  : std_logic;
   signal adf_mounted_q    : std_logic_vector(2 downto 0) := (others => '0');
   signal adf_flush_req    : std_logic := '1';   -- flush once after power-up
   constant C_ADF_QUIET    : natural := 15;      -- quiet clocks before a flush
   signal adf_quiet        : natural range 0 to C_ADF_QUIET := 0;
   signal adf_quiet_s      : std_logic;

   -- keyboard
   signal kbd_mouse_data   : std_logic_vector(7 downto 0);
   signal kbd_mouse_type   : std_logic_vector(1 downto 0);
   signal kms_level        : std_logic;
   -- CIA-A "keyboard SDR read" back-channel (from minimig_m65) driving keyboard.vhd's
   -- send-then-wait-for-ack flow control (real keyboard handshake, see keyboard.vhd)
   signal kbd_ack          : std_logic;

   -- video
   signal vid_hsync_n      : std_logic;
   signal vid_vsync_n      : std_logic;
   signal vid_hblank       : std_logic;
   signal vid_vblank       : std_logic;
   signal vid_res          : std_logic_vector(1 downto 0);
   signal vid_vs           : std_logic;                       -- active high vsync

   -- Frame-locked pixel clock enable, taken from the ce_out generator of
   -- MiSTer's Minimig.sv and moved onto the single core clock. MiSTer runs
   -- that generator at 113.5 MHz; here the hires rate is half of video_clk,
   -- which the analog scandoubler only accepts as a plain line doubler
   -- (VGA_LINEDOUBLER in globals.vhd). There is no 28 MHz (SHRES) rate: OCS
   -- has no SHRES mode, and the M2M pipeline could not take it (the line
   -- doubler needs two clocks per pixel, ascal accepts at most IHRES=1024
   -- pixels per line).
   signal fs_res           : std_logic_vector(1 downto 0) := "00";
   signal frame_hires      : std_logic := '0';
   signal vid_vs_d         : std_logic := '0';

   -- divide-by-2 enable (14.19 MHz) for the OSM overlay sampling in the
   -- retro 15 kHz VGA modes
   signal vid_ce_ovl_half  : std_logic := '0';

   -- audio
   signal aud_ldata        : std_logic_vector(14 downto 0);
   signal aud_rdata        : std_logic_vector(14 downto 0);
   signal aud_ce           : std_logic;                        -- 14.19 MHz filter enable
   signal flt_audio_l      : signed(15 downto 0);              -- post filters + crossfeed
   signal flt_audio_r      : signed(15 downto 0);

   -- CIA-A PA1 (power LED / audio filter bit): consumed by audio_filters and
   -- exported on pwr_led_o
   signal pwr_led          : std_logic;

   -- Master-volume LUT (used by audio_volume_proc at the bottom of this file):
   -- perceptual, loudness-linear attenuation for the OSM "Volume" radio. Each 5%
   -- step is a 5 percentage-point change in perceived loudness, so 50% sounds
   -- half as loud as 100% (-10 dB), 25% a quarter (-20 dB), and so on. The
   -- amplitude gain therefore follows (percent/100)^1.661, stored as unsigned
   -- Q15 (0x8000 = gain 1.0). Index 0 = 0% (mute) .. index 20 = 100%
   -- (bit-transparent). Same values as C64MEGA65's C_VOL_LUT, so both cores
   -- sound alike at the same slider position.
   type vol_lut_t is array (0 to 20) of unsigned(15 downto 0);
   constant C_VOL_LUT : vol_lut_t := (
      x"0000", x"00E2", x"02CB", x"057B", x"08D6", x"0CCD", x"1154", x"1662",
      x"1BF1", x"21FB", x"287A", x"2F6C", x"36CB", x"3E96", x"46C8", x"4F60",
      x"585C", x"61B8", x"6B73", x"758C", x"8000");

   -- joysticks in minimig format: active low {...,fire2,fire,up,down,left,right}
   signal joy1_n           : std_logic_vector(15 downto 0);
   signal joy2_n           : std_logic_vector(15 downto 0);

   -- Amiga mouse buttons in minimig format: active high {middle, right, left}
   signal mouse_btn        : std_logic_vector(2 downto 0);
   signal kbd_mouse_rmb    : std_logic;   -- right mouse button substitute key held
                                          -- (RUN/STOP, or ARROW-UP in Amiga mode)
   signal kbd_mute_toggle  : std_logic;   -- CTRL+MEGA+M pressed (one-cycle pulse)
   signal kbd_mute         : std_logic := '0';

   -- Hardware Floppy: one-hot mask of the physical unit for paula_floppy's
   -- status muxes (0000 whenever the feature is off = bit-identical core)
   signal hwf_phys_mask    : std_logic_vector(3 downto 0);

   -- DSKBYTR observation surface (Copylock): the pops of the engine from the
   -- front-end FIFO are the reconstructed real-disk word stream at true flux
   -- pace. s_hwf_rd_en is the engine pop strobe (also driving the hwf_rd_en_o
   -- port); on it the current FWFT word is captured and pulsed to Paula as
   -- obs_word/obs_stb.
   signal s_hwf_rd_en      : std_logic;
   signal hwf_obs_word     : std_logic_vector(15 downto 0) := (others => '0');
   signal hwf_obs_stb      : std_logic := '0';

   -- POT-line mouse buttons for active adapters that drive the lines, see the
   -- comment block at the mouse_btn assignment and doc/developers/architecture.md,
   -- section Mouse and joystick.
   -- Watchdog: 30 s at 28.375 MHz; releases a phantom "pressed" after the
   -- adapter has been unplugged (floating line reads like a held button)
   constant C_POT_BTN_TIMEOUT : natural := 30 * 28_375_000;
   signal rmb_capable      : std_logic := '0';
   signal mmb_capable      : std_logic := '0';
   signal rmb_watchdog     : natural range 0 to C_POT_BTN_TIMEOUT := 0;
   signal mmb_watchdog     : natural range 0 to C_POT_BTN_TIMEOUT := 0;
   signal pot_rmb          : std_logic;
   signal pot_mmb          : std_logic;

begin

    -- Map the entity ports to the input and output records for easier handling in the architecture.
    -- IN Ports Mapping
      ip.clk_main_i              <= clk_main_i;
      ip.reset_soft_i            <= reset_soft_i;
      ip.reset_hard_i            <= reset_hard_i;
      ip.pause_i                 <= pause_i;             -- Not used in the current implementation
      ip.clk_main_speed_i        <= clk_main_speed_i;    -- Not used in the current implementation
      ip.video_retro15khz_i      <= video_retro15khz_i;
      ip.audio_volume_i          <= audio_volume_i;
      ip.audio_mute_i            <= audio_mute_i;
      ip.audio_a500_filter_i     <= audio_a500_filter_i;
      ip.audio_led_filter_i      <= audio_led_filter_i;
      ip.audio_stereo_mix_i      <= audio_stereo_mix_i;
      ip.adf_mounted_i           <= adf_mounted_i;
      ip.adf_tracks_i            <= adf_tracks_i;
      ip.adf_writable_i          <= adf_writable_i;
      ip.adf_wr_ack_i            <= adf_wr_ack_i;
      ip.adf_avm_readdata_i      <= adf_avm_readdata_i;
      ip.adf_avm_readdatavalid_i <= adf_avm_readdatavalid_i;
      ip.adf_avm_waitrequest_i   <= adf_avm_waitrequest_i;
      ip.kb_key_num_i            <= kb_key_num_i;
      ip.kb_key_pressed_n_i      <= kb_key_pressed_n_i;
      ip.keyboard_mode_i         <= keyboard_mode_i;
      ip.slow_ram_i              <= slow_ram_i;
      ip.chip_ram_cfg_i          <= chip_ram_cfg_i;
      ip.slow_ram_cfg_i          <= slow_ram_cfg_i;
      ip.chipset_cfg_i           <= chipset_cfg_i;
      ip.cpu_cfg_i               <= cpu_cfg_i;
      ip.drv_count_i             <= drv_count_i;
      ip.hwf_adf_en_i            <= hwf_adf_en_i;
      ip.hwf_phys_unit_i         <= hwf_phys_unit_i;
      ip.hwf_phys_en_i           <= hwf_phys_en_i;
      ip.hwf_change_n_i          <= hwf_change_n_i;
      ip.hwf_wprot_n_i           <= hwf_wprot_n_i;
      ip.hwf_track0_n_i          <= hwf_track0_n_i;
      ip.hwf_ready_n_i           <= hwf_ready_n_i;
      ip.hwf_index_i             <= hwf_index_i;
      ip.hwf_present_i           <= hwf_present_i;
      ip.hwf_rd_data_i           <= hwf_rd_data_i;
      ip.hwf_rd_empty_i          <= hwf_rd_empty_i;
      ip.hwf_obs_legacy_i        <= hwf_obs_legacy_i;
      ip.hwf_wr_level_i          <= hwf_wr_level_i;
      ip.hwf_wr_busy_i           <= hwf_wr_busy_i;
      ip.hwf_wr_ok_i             <= hwf_wr_ok_i;
      ip.hwf_selected_i          <= hwf_selected_i;
      ip.hwf_wr_precmode_i       <= hwf_wr_precmode_i;
      ip.joy_1_up_n_i            <= joy_1_up_n_i;
      ip.joy_1_down_n_i          <= joy_1_down_n_i;
      ip.joy_1_left_n_i          <= joy_1_left_n_i;
      ip.joy_1_right_n_i         <= joy_1_right_n_i;
      ip.joy_1_fire_n_i          <= joy_1_fire_n_i;
      ip.joy_2_up_n_i            <= joy_2_up_n_i;
      ip.joy_2_down_n_i          <= joy_2_down_n_i;
      ip.joy_2_left_n_i          <= joy_2_left_n_i;
      ip.joy_2_right_n_i         <= joy_2_right_n_i;
      ip.joy_2_fire_n_i          <= joy_2_fire_n_i;
      ip.pot1_x_i                <= pot1_x_i;
      ip.pot1_y_i                <= pot1_y_i;
      ip.pot2_x_i                <= pot2_x_i;         -- Not used in current implementation
      ip.pot2_y_i                <= pot2_y_i;         -- Not used in current implementation
      ip.rtc_i                   <= rtc_i;

      -- OUT Ports Mapping
      -- Video output
      video_ce_o              <= op.video_ce_o;
      video_ce_ovl_o          <= op.video_ce_ovl_o;
      video_red_o             <= op.video_red_o;
      video_green_o           <= op.video_green_o;
      video_blue_o            <= op.video_blue_o;
      video_vs_o              <= op.video_vs_o;
      video_hs_o              <= op.video_hs_o;
      video_hblank_o          <= op.video_hblank_o;
      video_vblank_o          <= op.video_vblank_o;
      video_fl_o              <= op.video_fl_o;

      -- Audio output (Signed PCM)
      audio_left_o            <= op.audio_left_o;
      audio_right_o           <= op.audio_right_o;


      -- LEDs of the simulated Amiga
      pwr_led_o               <= op.pwr_led_o;
      fdd_led_o               <= op.fdd_led_o;

      adf_wr_track_o          <= op.adf_wr_track_o;
      adf_wr_req_o            <= op.adf_wr_req_o;
      adf_avm_write_o         <= op.adf_avm_write_o;
      adf_avm_read_o          <= op.adf_avm_read_o;
      adf_avm_address_o       <= op.adf_avm_address_o;
      adf_avm_writedata_o     <= op.adf_avm_writedata_o;
      adf_avm_byteenable_o    <= op.adf_avm_byteenable_o;
      adf_avm_burstcount_o    <= op.adf_avm_burstcount_o;

      hwf_fdd_ctrl_o          <= op.hwf_fdd_ctrl_o;
      hwf_motor_on_o          <= op.hwf_motor_on_o;
      hwf_rd_en_o             <= op.hwf_rd_en_o;
      hwf_dsksync_o           <= op.hwf_dsksync_o;
      hwf_served_gray_o       <= op.hwf_served_gray_o;
      hwf_eng_sig_o           <= op.hwf_eng_sig_o;
      hwf_eng_ses_o           <= op.hwf_eng_ses_o;
      hwf_eng_done_o          <= op.hwf_eng_done_o;
      hwf_eng_c64_o           <= op.hwf_eng_c64_o;
      hwf_eng_c256_o          <= op.hwf_eng_c256_o;
      hwf_serving_o           <= op.hwf_serving_o;
      hwf_serving_data_o      <= op.hwf_serving_data_o;
      hwf_pau_sig_o           <= op.hwf_pau_sig_o;
      hwf_pau_att_o           <= op.hwf_pau_att_o;
      hwf_pau_c64_o           <= op.hwf_pau_c64_o;
      hwf_pau_c256_o          <= op.hwf_pau_c256_o;
      hwf_pau_tap_o           <= op.hwf_pau_tap_o;
      hwf_pau_ws_o            <= op.hwf_pau_ws_o;
      hwf_wr_valid_o          <= op.hwf_wr_valid_o;
      hwf_wr_data_o           <= op.hwf_wr_data_o;
      hwf_wr_session_o        <= op.hwf_wr_session_o;
      hwf_wr_abort_o          <= op.hwf_wr_abort_o;
      hwf_wr_precomp_o        <= op.hwf_wr_precomp_o;
      hwf_wr_track_o          <= op.hwf_wr_track_o;

   ---------------------------------------------------------------------------
   -- Reset
   ---------------------------------------------------------------------------

   -- One register on the core clock; minimig_syscontrol stretches the reset
   -- to 4 video frames internally. The core reset also stays asserted until
   -- QNICE finishes the optional Kickstart transaction or selects the splash.
   reset_proc : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         amiga_rst <= ip.reset_hard_i or ip.reset_soft_i or kbd_core_reset;
      end if;
   end process reset_proc;

   ---------------------------------------------------------------------------
   -- Amiga clock enables (7.09 MHz, quadrature, colour clock, E-clock)
   ---------------------------------------------------------------------------

   -- i_amiga_clk : entity work.amiga_clk
   --    port map (
   --       clk_28   => ip.clk_main_i,
   --       clk7_en  => clk7_en,
   --       clk7n_en => clk7n_en,
   --       c1       => c1,
   --       c3       => c3,
   --       cck      => cck,
   --       eclk     => eclk,
   --       reset_n  => not amiga_rst
   --    ); -- i_amiga_clk

   ---------------------------------------------------------------------------
   -- fx68k phase enables
   --
   -- Replicates the semantics of the div[3:0] generator of MiSTer's
   -- Minimig.sv with 4 clk28 ticks per 7.09 MHz cycle: cpu_ph2 is '1' during
   -- the (c1,c3)=(1,0) quarter, cpu_ph1 during the (0,1) quarter; the
   -- condition is evaluated one cycle ahead. Both held '0' in CPU reset.
   ---------------------------------------------------------------------------

   cpu_phase_proc : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         if cpu_reset_n = '0' then
            cpu_ph1 <= '0';
            cpu_ph2 <= '0';
         else
            cpu_ph2 <= (not c1) and (not c3);
            cpu_ph1 <= c1 and c3;
         end if;
      end if;
   end process cpu_phase_proc;

   ---------------------------------------------------------------------------
   -- CPU: fx68k via cpu_wrapper (68000, no caches, no fast RAM)
   ---------------------------------------------------------------------------

   -- i_cpu_wrapper : entity work.cpu_wrapper
   --    port map (
   --        reset           => cpu_reset_n         -- active low, from minimig
   --       ,reset_out       => cpu_reset_out_n     -- fx68k RESET instruction feedback

   --       ,clk             => ip.clk_main_i
   --       ,ph1             => cpu_ph1
   --       ,ph2             => cpu_ph2

   --       ,cpucfg          => "00"                -- 68000; a constant, so that the
   --                                               -- muxes of the removed TG68K fold away
   --       ,fastramcfg      => "000"               -- no Zorro fast RAM
   --       ,cachecfg        => "000"               -- no caches
   --       ,bootrom         => '0'                 -- normal A500 memory map

   --       ,chip_addr       => cpu_addr
   --       ,chip_dout       => cpu_dout
   --       ,chip_din        => cpu_din
   --       ,chip_as         => cpu_as_n
   --       ,chip_uds        => cpu_uds_n
   --       ,chip_lds        => cpu_lds_n
   --       ,chip_rw         => cpu_rw
   --       ,chip_dtack      => cpu_dtack_n
   --       ,chip_ipl        => cpu_ipl_n

   --       ,fastchip_dout   => x"0000"
   --       ,fastchip_sel    => open
   --       ,fastchip_lds    => open
   --       ,fastchip_uds    => open
   --       ,fastchip_rnw    => open
   --       ,fastchip_lw     => open
   --       ,fastchip_selack => '0'
   --       ,fastchip_ready  => '0'

   --       ,ramsel          => open
   --       ,ramaddr         => open
   --       ,ramdin          => open
   --       ,ramdout         => x"0000"
   --       ,ramready        => '0' 
   --       ,ramlds          => open
   --       ,ramuds          => open
   --       ,ramshared       => open

   --       ,toccata_ena     => open
   --       ,toccata_base    => open

   --       ,cpustate        => open
   --       ,cacr            => open
   --       ,nmi_addr        => cpu_nmi_addr
   --    ); -- i_cpu_wrapper

   ---------------------------------------------------------------------------
   -- Host configuration FSM: replays MiSTer's HPS startup configuration
   -- (OCS-A500 PAL, 68000, 512KB chip + OSM-selectable 512KB slow, the drive
   -- count of the Drive Settings menu, no IDE) via minimig's userio protocol
   -- after every reset
   ---------------------------------------------------------------------------

   i_amiga_config : entity work.amiga_config
      port map (
         clk_main_i       => ip.clk_main_i,
         reset_i          => amiga_rst,
         slow_ram_i       => ip.slow_ram_i,
         chip_ram_cfg_i   => ip.chip_ram_cfg_i,
         slow_ram_cfg_i   => ip.slow_ram_cfg_i,
         chipset_cfg_i    => ip.chipset_cfg_i,
         cpu_cfg_i        => ip.cpu_cfg_i,
         -- how many Amiga units the Drive Settings "Drives" radio selects,
         -- minus one (C_MENU_DRIVES_* in mega65.vhd); independent of what
         -- each unit is. The standard configuration is one unit.
         floppy_drives_i  => ip.drv_count_i,
         io_uio_o         => io_uio,
         io_strobe_o      => cfg_strobe,
         io_din_o         => cfg_din,
         io_wait_i        => io_wait,
         cpu_reset_done_o => cfg_done
      ); -- i_amiga_config

   ---------------------------------------------------------------------------
   -- ADF floppy: track engine on the floppy host channel + host-bus mux
   --
   -- The engine replaces MiSTer's ARM-side HandleFDD: it polls Paula over
   -- io_fpga frames, MFM-encodes the mounted ADF's sectors from HyperRAM and
   -- pushes them into Paula's FIFO; Amiga writes are MFM-decoded and committed
   -- back into the HyperRAM image (dirty tracks flushed to SD by the QNICE
   -- firmware). Details and protocol contract in adf_track_engine.vhd /
   -- doc/developers/floppy-adf.md (read path and write path).
   ---------------------------------------------------------------------------

   -- the strobe OR is safe only because the enables are mutually exclusive
   io_strobe <= cfg_strobe or eng_strobe;
   io_din    <= cfg_din when cfg_done = '0' else eng_din;

   i_adf_track_engine : entity work.adf_track_engine
      generic map (
         G_BASE_DF0 => G_ADF_BASE_DF0,
         G_BASE_DF1 => G_ADF_BASE_DF1,
         G_BASE_DF2 => G_ADF_BASE_DF2
      )
      port map (
         clk_main_i          => ip.clk_main_i,
         reset_i             => amiga_rst,
         bus_grant_i         => cfg_done,
         disk_mounted_i      => ip.adf_mounted_i,
         disk_tracks_i       => ip.adf_tracks_i,

         write_en_i          => ip.adf_writable_i,
         wr_track_o          => op.adf_wr_track_o,
         wr_req_o            => op.adf_wr_req_o,
         wr_ack_i            => ip.adf_wr_ack_i,

         -- Drive configuration, real-disk presence and the reconstructed
         -- word stream from the front-end (mega65.vhd)
         adf_en_i            => ip.hwf_adf_en_i,
         phys_unit_i         => ip.hwf_phys_unit_i,
         phys_en_i           => ip.hwf_phys_en_i,
         phys_present_i      => ip.hwf_present_i,
         phys_rd_data_i      => ip.hwf_rd_data_i,
         phys_rd_empty_i     => ip.hwf_rd_empty_i,
         phys_rd_en_o        => s_hwf_rd_en,
         dsksync_o           => op.hwf_dsksync_o,
         phys_served_gray_o  => op.hwf_served_gray_o,
         phys_sig_o          => op.hwf_eng_sig_o,
         phys_sig_ses_o      => op.hwf_eng_ses_o,
         phys_sig_done_o     => op.hwf_eng_done_o,
         phys_sig_c64_o      => op.hwf_eng_c64_o,
         phys_sig_c256_o     => op.hwf_eng_c256_o,
         phys_serving_o      => op.hwf_serving_o,
         phys_data_o         => op.hwf_serving_data_o,

         -- Hardware Floppy write episode (doc/developers/hardware-floppy.md,
         -- section 6.3)
         phys_wr_level_i     => ip.hwf_wr_level_i,
         phys_wr_busy_i      => ip.hwf_wr_busy_i,
         phys_wr_ok_i        => ip.hwf_wr_ok_i,
         phys_sel_i          => ip.hwf_selected_i,
         phys_wr_precmode_i  => ip.hwf_wr_precmode_i,
         phys_wr_valid_o     => op.hwf_wr_valid_o,
         phys_wr_data_o      => op.hwf_wr_data_o,
         phys_wr_session_o   => op.hwf_wr_session_o,
         phys_wr_abort_o     => op.hwf_wr_abort_o,
         phys_wr_precomp_o   => op.hwf_wr_precomp_o,
         phys_wr_track_o     => op.hwf_wr_track_o,

         io_fpga_o           => io_fpga,
         io_strobe_o         => eng_strobe,
         io_din_o            => eng_din,
         io_dout_i           => io_dout,
         io_wait_i           => io_wait,

         avm_busy_o          => adf_avm_busy,
         avm_write_o         => flp_avm_write,
         avm_read_o          => flp_avm_read,
         avm_address_o       => flp_avm_address,
         avm_writedata_o     => flp_avm_writedata,
         avm_byteenable_o    => flp_avm_byteenable,
         avm_burstcount_o    => flp_avm_burstcount,
         avm_readdata_i      => flp_avm_readdata,
         avm_readdatavalid_i => flp_avm_readdatavalid,
         avm_waitrequest_i   => flp_avm_waitrequest
      ); -- i_adf_track_engine

   -- DSKBYTR observation surface (Copylock): drive the engine's pop strobe
   -- out to the front end, and tap it for Paula. Every word the engine pops
   -- from the physical front-end FIFO (idle drain between reads and served
   -- reads alike) is the real disk's reconstructed data, arriving at the
   -- true, density-modulated flux pace. Paula's gated observation receiver
   -- turns this stream into a faithful DSKBYTR (physical unit only; see
   -- paula_floppy.v and doc/developers/hardware-floppy.md, section 5). No
   -- effect when no physical drive is configured: the FIFO stays empty, the
   -- engine never pops, obs_stb never pulses.
   op.hwf_rd_en_o <= s_hwf_rd_en;

   -- The pop is qualified with rd_empty: the engine's ST_IDLE drain
   -- re-asserts phys_rd_en_o for one extra cycle when it drains the last word
   -- (the FIFO's empty flag asserts a cycle late), and the FIFO correctly
   -- ignores that pop (r_do_read = rd_en and not empty). Without the guard the
   -- tap would fire a phantom obs_stb on that cycle carrying the stale FWFT
   -- head (a lap-old word), which Paula's newest-wins receiver would then
   -- publish over the real word, masking WORDEQUAL and the byte stream. With
   -- it, obs_stb mirrors the actual pops of the FIFO, one per real word.
   p_hwf_obs : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         hwf_obs_stb <= '0';
         if s_hwf_rd_en = '1' and ip.hwf_rd_empty_i = '0' then
            hwf_obs_word <= ip.hwf_rd_data_i;    -- FWFT: the word being popped
            hwf_obs_stb  <= '1';
         end if;
      end if;
   end process p_hwf_obs;

   -- single-line cache: turns the engine's sequential single-word reads into
   -- 8-word HyperRAM bursts (the proven C64 REU value). The engine's sector
   -- commits pass through as single-word writes (write-through; a write hit
   -- updates the cache line, so read-back after write stays coherent)
   --
   -- The cache is shared by all three simulated drives, so it must be
   -- invalidated whenever the Shell has streamed a new image into any drive's
   -- pool - the stale line would otherwise serve up to eight words of the
   -- previous image. A mount transition is exactly the observable event
   -- (disk_mounted drops while the wrapper loads and returns when it is
   -- validated), so any change of the mount vector arms a flush.
   --
   -- The flush must not happen while anything is in flight. Two things can be:
   --   * the engine, which avm_cache would leave waiting forever for a burst
   --     response that the reset threw away - avm_busy_o covers that, and it
   --     rises one state before the first read/write is issued, which also
   --     closes the race against an engine that starts fetching in the same
   --     cycle the flush is decided;
   --   * the cache itself, whose master-side write of the last word of a
   --     committed sector may still be waiting for waitrequest to drop. The
   --     reset clears m_avm_write_o, so that word would be silently dropped
   --     and the .adf would end up with a torn sector. adf_quiet therefore
   --     only counts up while the master side is idle as well, and the flush
   --     waits for a run of quiet cycles.
   p_adf_cache_flush : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         adf_mounted_q <= ip.adf_mounted_i;
         if ip.adf_mounted_i /= adf_mounted_q then
            adf_flush_req <= '1';
         elsif adf_flush_req = '1' and adf_quiet = C_ADF_QUIET then
            adf_flush_req <= '0';                 -- the reset below is asserted
         end if;                                  -- during exactly this cycle

         if adf_avm_busy = '1' or adf_avm_write_int = '1' or adf_avm_read_int = '1' then
            adf_quiet <= 0;
         elsif adf_quiet /= C_ADF_QUIET then
            adf_quiet <= adf_quiet + 1;
         end if;
      end if;
   end process p_adf_cache_flush;

   adf_cache_rst <= amiga_rst or (adf_flush_req and adf_quiet_s);
   adf_quiet_s   <= '1' when adf_quiet = C_ADF_QUIET else '0';

   i_avm_cache : entity work.avm_cache
      generic map (
         G_CACHE_SIZE   => 8,
         G_ADDRESS_SIZE => 32,
         G_DATA_SIZE    => 16
      )
      port map (
         clk_i                 => ip.clk_main_i,
         rst_i                 => adf_cache_rst,
         s_avm_waitrequest_o   => flp_avm_waitrequest,
         s_avm_write_i         => flp_avm_write,
         s_avm_read_i          => flp_avm_read,
         s_avm_address_i       => flp_avm_address,
         s_avm_writedata_i     => flp_avm_writedata,
         s_avm_byteenable_i    => flp_avm_byteenable,
         s_avm_burstcount_i    => flp_avm_burstcount,
         s_avm_readdata_o      => flp_avm_readdata,
         s_avm_readdatavalid_o => flp_avm_readdatavalid,
         m_avm_waitrequest_i   => ip.adf_avm_waitrequest_i,
         m_avm_write_o         => adf_avm_write_int,
         m_avm_read_o          => adf_avm_read_int,
         m_avm_address_o       => op.adf_avm_address_o,
         m_avm_writedata_o     => op.adf_avm_writedata_o,
         m_avm_byteenable_o    => op.adf_avm_byteenable_o,
         m_avm_burstcount_o    => op.adf_avm_burstcount_o,
         m_avm_readdata_i      => ip.adf_avm_readdata_i,
         m_avm_readdatavalid_i => ip.adf_avm_readdatavalid_i
      ); -- i_avm_cache

   op.adf_avm_write_o <= adf_avm_write_int;
   op.adf_avm_read_o  <= adf_avm_read_int;

   ---------------------------------------------------------------------------
   -- Keyboard: MEGA65 keys -> raw Amiga scancode events
   ---------------------------------------------------------------------------

   i_keyboard : entity work.keyboard
      port map (
         clk_main_i         => ip.clk_main_i,
         reset_i            => amiga_rst,

         kb_key_num_i       => ip.kb_key_num_i,
         kb_key_pressed_n_i => ip.kb_key_pressed_n_i,
         keyboard_mode_i    => ip.keyboard_mode_i,

         kbd_mouse_data_o   => kbd_mouse_data,
         kbd_mouse_type_o   => kbd_mouse_type,
         kms_level_o        => kms_level,
         kbd_ack_i          => kbd_ack,
         core_reset_o       => kbd_core_reset,
         mute_toggle_o      => kbd_mute_toggle,
         mouse_rmb_o        => kbd_mouse_rmb
      ); -- i_keyboard

   ---------------------------------------------------------------------------
   -- Joysticks and mouse: M2M active-low lines -> minimig active-low format
   -- {...., fire2, fire, up, down, left, right}. Like a real A500: mouse in
   -- port 1, joystick in port 2. userio.v cross-maps its inputs by default
   -- (_sjoy1 takes joy2 unless joy_swap is set), which is why amiga_config
   -- sets joy_swap=1 (cmd 0xF9): together, MEGA65 port N = Amiga port N.
   --
   -- A real Amiga quadrature mouse needs no dedicated mouse path: the
   -- "docking" counters of userio.v (dmouse0dat, dmouse1dat) count the
   -- transitions on the direction pins into JOYxDAT exactly like Denise.
   -- That needs every transition to reach them: the framework's debouncer.vhd
   -- is reduced to plain two-flop synchronizers (a real Amiga does not
   -- debounce its DB9 lines either), and the input synchronizer in userio.v
   -- shifts on clk7_en, the rate at which the counters sample. See
   -- doc/developers/architecture.md, section Mouse and joystick.
   ---------------------------------------------------------------------------

   joy1_n <= "1111111111" & '1' & ip.joy_1_fire_n_i & ip.joy_1_up_n_i & ip.joy_1_down_n_i & ip.joy_1_left_n_i & ip.joy_1_right_n_i;
   joy2_n <= "1111111111" & '1' & ip.joy_2_fire_n_i & ip.joy_2_up_n_i & ip.joy_2_down_n_i & ip.joy_2_left_n_i & ip.joy_2_right_n_i;

   -- Mouse buttons, active high {middle, right, left} (mouse_btn of userio.v).
   -- The left button sits on the fire pin of the mouse port and reaches CIA-A
   -- through joy1_n(4), like on real hardware, so it is not wired here.
   --
   -- Right (DB9 pin 9) and middle (pin 5) button: a passive Amiga mouse only
   -- grounds these POT lines, which Paula would drive high; the MEGA65 can
   -- only sense them, so these buttons of a passive mouse are invisible. The
   -- keyboard right-button substitute (keyboard.vhd) is therefore always ORed
   -- in. Adapters that drive the lines are read with Amiga polarity (low =
   -- pressed), but only once the line has been seen high (presence latch),
   -- because an empty port or a passive mouse reads low too. The watchdog
   -- disarms the latch after C_POT_BTN_TIMEOUT of continuous "pressed", which
   -- is what the floating line of an unplugged adapter looks like; the latch
   -- re-arms within one sampler cycle (about 0.5 ms) once the line is driven
   -- high again. Details: doc/developers/architecture.md, section Mouse and
   -- joystick.
   pot_buttons : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         -- right button, DB9 pin 9: pot1_x in the framework (its POTX), while
         -- the Amiga reads this pin through its "Y" channel DATLY. Bit 7 set
         -- = line driven high (the framework sampler delivers 255-x).
         if ip.pot1_x_i(7) = '1' then
            rmb_capable  <= '1';
            rmb_watchdog <= 0;
         elsif rmb_capable = '1' then
            if rmb_watchdog = C_POT_BTN_TIMEOUT then
               rmb_capable <= '0';
            else
               rmb_watchdog <= rmb_watchdog + 1;
            end if;
         end if;

         -- middle button, DB9 pin 5 (MEGA65: POTY = pot1_y / Amiga: DATLX)
         if ip.pot1_y_i(7) = '1' then
            mmb_capable  <= '1';
            mmb_watchdog <= 0;
         elsif mmb_capable = '1' then
            if mmb_watchdog = C_POT_BTN_TIMEOUT then
               mmb_capable <= '0';
            else
               mmb_watchdog <= mmb_watchdog + 1;
            end if;
         end if;

         if amiga_rst = '1' then
            rmb_capable  <= '0';
            rmb_watchdog <= 0;
            mmb_capable  <= '0';
            mmb_watchdog <= 0;
         end if;
      end if;
   end process pot_buttons;

   pot_rmb   <= rmb_capable and not ip.pot1_x_i(7);
   pot_mmb   <= mmb_capable and not ip.pot1_y_i(7);
   mouse_btn <= pot_mmb & (kbd_mouse_rmb or pot_rmb) & '0';

   ---------------------------------------------------------------------------
   -- Hardware Floppy: one-hot physical-unit mask for paula_floppy's muxes
   ---------------------------------------------------------------------------

   hwf_phys_mask <= "0001" when ip.hwf_phys_en_i = '1' and ip.hwf_phys_unit_i = "00" else
                    "0010" when ip.hwf_phys_en_i = '1' and ip.hwf_phys_unit_i = "01" else
                    "0100" when ip.hwf_phys_en_i = '1' and ip.hwf_phys_unit_i = "10" else
                    "0000";

   ---------------------------------------------------------------------------
   -- The Minimig core itself
   ---------------------------------------------------------------------------

   -- i_minimig : entity work.minimig_m65A
   --    port map (
   --        cpu_address    => cpu_addr
   --       ,cpu_data       => cpu_dout
   --       ,cpudata_in     => cpu_din
   --       ,cpu_ipl_n      => cpu_ipl_n
   --       ,cpu_as_n       => cpu_as_n
   --       ,cpu_uds_n      => cpu_uds_n
   --       ,cpu_lds_n      => cpu_lds_n
   --       ,cpu_r_w        => cpu_rw
   --       ,cpu_dtack_n    => cpu_dtack_n
   --       ,cpu_reset_n    => cpu_reset_n
   --       ,cpu_reset_in_n => cpu_reset_out_n
   --       ,nmi_addr       => cpu_nmi_addr

   --       ,ram_data       => op.ram_data_o
   --       ,ramdata_in     => ip.ram_data_i
   --       ,ram_address    => op.ram_addr_o
   --       ,ram_bhe_n      => op.ram_bhe_n_o
   --       ,ram_ble_n      => op.ram_ble_n_o
   --       ,ram_we_n       => op.ram_we_n_o
   --       ,ram_oe_n       => op.ram_oe_n_o

   --       ,chip48         => (others => '0')

   --       ,rst_ext        => amiga_rst
   --       ,rst_out        => open
   --       ,clk            => ip.clk_main_i
   --       ,clk7_en        => clk7_en
   --       ,clk7n_en       => clk7n_en
   --       ,c1             => c1
   --       ,c3             => c3
   --       ,cck            => cck
   --       ,eclk           => eclk

   --       ,rxd                   => '1'                 -- no serial port
   --       ,txd                   => open                 -- no serial port
   --       ,cts                   => '1'                 -- no serial port
   --       ,rts                   => open                 -- no serial port
   --       ,dtr                   => open                 -- no serial port
   --       ,dsr                   => '1'                 -- no serial port
   --       ,cd                    => '1'                 -- no serial port
   --       ,ri                    => '1'                 -- no serial port


   --       ,joy1_n         => joy1_n
   --       ,joy2_n         => joy2_n
   --       ,joy3_n         => (others => '1')       -- no joystick 3
   --       ,joy4_n         => (others => '1')       -- no joystick 4
   --       ,joya1          => (others => '0')       -- no joystick 1 analog
   --       ,joya2          => (others => '0')       -- no joystick 2 analog
   --       ,mouse_btn      => mouse_btn
   --       ,kms_level      => kms_level
   --       ,kbd_mouse_type => kbd_mouse_type
   --       ,kbd_mouse_data => kbd_mouse_data
   --       ,kbd_ack        => kbd_ack

   --       ,pwr_led        => pwr_led
   --       ,fdd_led        => op.fdd_led_o
   --       ,hdd_led        => open

   --       -- Hardware Floppy: CIA-B taps out, real drive status in (the
   --       -- one-hot mask keeps every mux bit-identical when the feature is
   --       -- off; the status levels are already clk_main-synced in mega65.vhd)
   --       ,fdd_ctrl          => op.hwf_fdd_ctrl_o
   --       ,fdd_motor_on      => op.hwf_motor_on_o
   --       ,fdd_dsig          => op.hwf_pau_sig_o
   --       ,fdd_datt          => op.hwf_pau_att_o
   --       ,fdd_dc64          => op.hwf_pau_c64_o
   --       ,fdd_dc256         => op.hwf_pau_c256_o
   --       ,fdd_dtap          => op.hwf_pau_tap_o
   --       ,fdd_dws           => op.hwf_pau_ws_o
   --       ,fdd_obs_word      => hwf_obs_word
   --       ,fdd_obs_stb       => hwf_obs_stb
   --       ,fdd_obs_legacy    => ip.hwf_obs_legacy_i
   --       ,fdd_phys_mask     => hwf_phys_mask
   --       ,fdd_phys_change_n => ip.hwf_change_n_i
   --       ,fdd_phys_wprot_n  => ip.hwf_wprot_n_i
   --       ,fdd_phys_track0_n => ip.hwf_track0_n_i
   --       ,fdd_phys_ready_n  => ip.hwf_ready_n_i
   --       ,fdd_phys_index    => ip.hwf_index_i

   --       ,rtc            => ip.rtc_i

   --       ,io_uio         => io_uio
   --       ,io_fpga        => io_fpga
   --       ,io_strobe      => io_strobe
   --       ,io_wait        => io_wait
   --       ,io_din         => io_din
   --       ,io_dout        => io_dout

   --       ,hsync_n        => vid_hsync_n
   --       ,vsync_n        => vid_vsync_n
   --       ,hblank         => vid_hblank
   --       ,vblank         => vid_vblank
   --       ,red            => op.video_red_o
   --       ,green          => op.video_green_o
   --       ,blue           => op.video_blue_o
   --       ,ce_pix         => open                 -- we use the frame-locked CE instead
   --       ,res            => vid_res
   --       ,lace           => open                 -- would only gate the analog scandoubler
   --                                               -- (MiSTer: "& ~lace"); VGA keeps bob
   --       ,field1         => op.video_fl_o           -- field identity for ascal's weave deinterlacer
   --                                               -- (as MiSTer: assign VGA_F1 = field1)
   --       ,ldata          => aud_ldata
   --       ,rdata          => aud_rdata

   --       ,toccata_ena           => '0'                 -- Not exposed outside of Amiga Core Module. connect to configurable register in future if needed
   --       ,toccata_base          => (others=>'0')       -- Not Exposed outside of Amiga Core Module. connect to configurable register in future if needed
   --       ,toccata_aud_left      => open                -- Not Exposed outside of Amiga Core Module, if used likely to be  combined with audio mixer module in future, so not exposed outside of Amiga Core Module
   --       ,toccata_aud_right     => open                -- Not Exposed outside of Amiga Core Module, if used likely to be  combined with audio mixer module in future, so not exposed outside of Amiga Core Module

   --       -- No IDE interface connected
   --       ,ide_ena               => open
   --       ,ide_fast              => open
   --       ,ide_ext_irq           => '0'
   --       ,ide_req               => open
   --       ,ide_address           => (others => '0')
   --       ,ide_write             => '0'
   --       ,ide_writedata         => (others => '0')
   --       ,ide_read              => '0'
   --       ,ide_readdata          => open
   -- 
   -- ); -- i_minimig


---------------------------------------------------------------------------
-- Amiga Core
---------------------------------------------------------------------------
Amiga : entity work.amiga_M65
   generic map (G_SDRAM => G_SDRAM)
   port map (
       main_clk            => clk_main_i
      -- ,clk_114             => clk_114_i
      ,amiga_reset         => amiga_rst
      ,m2m_reset           => reset_hard_i
      ,hr_clk              => hr_clk_i
      -- ,dbg_hr_i            => dbg_hr_i
      ,hr_reset            => hr_rst_i
      ,ram_hyperram_i      => ram_hyperram_i
      ,ram_backend_ready_o => ram_backend_ready_o
      ,sdram_clk_i         => sdram_clk_i
      ,sdram_sample_clk_i  => sdram_sample_clk_i
      ,sdram_rst_i         => sdram_rst_i
      ,sdram_dq_i          => sdram_dq_i
      ,sdram_o             => sdram_o
      ,chip_avm_write      => chip_avm_write_o
      ,chip_avm_read       => chip_avm_read_o
      ,chip_avm_address    => chip_avm_address_o
      ,chip_avm_writedata  => chip_avm_writedata_o
      ,chip_avm_byteenable => chip_avm_byteenable_o
      ,chip_avm_burstcount => chip_avm_burstcount_o
      ,chip_avm_readdata   => chip_avm_readdata_i
      ,chip_avm_readdatavalid => chip_avm_readdatavalid_i
      ,chip_avm_waitrequest   => chip_avm_waitrequest_i
      -- ,dbg_cold_reset      => dbg_cold_reset
      -- ,dbg_slow_ram        => dbg_slow_ram
      ,clk7_en             => clk7_en
      ,clk7n_en            => clk7n_en
      -- LEDs
      ,pwr_led             => pwr_led
      ,fdd_led             => fdd_led_o  
      ,hdd_led             => open             -- No HDD at this time

   --       -- Hardware Floppy: CIA-B taps out, real drive status in (the
   --       -- one-hot mask keeps every mux bit-identical when the feature is
   --       -- off; the status levels are already clk_main-synced in mega65.vhd)
         ,fdd_ctrl          => op.hwf_fdd_ctrl_o
         ,fdd_motor_on      => op.hwf_motor_on_o
         ,fdd_dsig          => op.hwf_pau_sig_o
         ,fdd_datt          => op.hwf_pau_att_o
         ,fdd_dc64          => op.hwf_pau_c64_o
         ,fdd_dc256         => op.hwf_pau_c256_o
         ,fdd_dtap          => op.hwf_pau_tap_o
         ,fdd_dws           => op.hwf_pau_ws_o
         ,fdd_obs_word      => hwf_obs_word
         ,fdd_obs_stb       => hwf_obs_stb
         ,fdd_obs_legacy    => ip.hwf_obs_legacy_i
         ,fdd_phys_mask     => hwf_phys_mask
         ,fdd_phys_change_n => ip.hwf_change_n_i
         ,fdd_phys_wprot_n  => ip.hwf_wprot_n_i
         ,fdd_phys_track0_n => ip.hwf_track0_n_i
         ,fdd_phys_ready_n  => ip.hwf_ready_n_i
         ,fdd_phys_index    => ip.hwf_index_i


      -- Audio
      ,audio_l             => aud_ldata
      ,audio_r             => aud_rdata
      ,rdata_okk           => open             -- Not used in Mega65
      ,ldata_okk           => open             -- Not used in Mega65
      ,aud_mix             => open             -- Not used in Mega65

      -- Video
      ,vga_hsync           => vid_hsync_n
      ,vga_vsync           => vid_vsync_n
      ,vga_csync           => open                 -- Not used in Mega65
      ,hblank              => vid_hblank
      ,vblank              => vid_vblank
      ,ce_pix              => open                 -- we use the frame-locked CE instead   
      ,vga_r               => video_red_o
      ,vga_g               => video_green_o
      ,vga_b               => video_blue_o
      ,vid_res             => vid_res
      ,lace                => open                 -- would only gate the analog scandoubler
      ,field1              => video_fl_o           -- field identity for ascal's weave deinterlacer
                                          -- (as MiSTer: assign VGA_F1 = field1)
      -- Joysticks                        
      ,joy1_n              => joy1_n
      ,joy2_n              => joy2_n
      ,kbd_mouse_type      => kbd_mouse_type
      ,kbd_mouse_data      => kbd_mouse_data
      ,kms_level           => kms_level
      ,mouse_btn           => mouse_btn
      ,kbd_ack             => kbd_ack

      -- RTC
      ,rtc                 => rtc_i

      ,io_uio              => io_uio
      ,io_fpga             => io_fpga
      ,io_strobe           => io_strobe
      ,io_wait             => io_wait
      ,io_din              => io_din
      ,io_dout             => io_dout

      -- RAM

      -- QNICE Interface for ROM data
      ,amiga_chip_scrub       => amiga_chip_scrub
      ,amiga_chip_scrub_addr  => amiga_chip_scrub_addr
      ,qnice_clk_i            => qnice_clk_i
      ,qnice_rst_i            => qnice_rst_i
      ,qnice_dev_id_i         => qnice_dev_id_i
      ,qnice_dev_ce_i         => qnice_dev_ce_i
      ,qnice_dev_we_i         => qnice_dev_we_i
      ,qnice_dev_addr_i       => qnice_dev_addr_i
      ,qnice_dev_data_i       => qnice_dev_data_i
      ,qnice_dev_data_o       => qnice_dev_data_o


      );




   ---------------------------------------------------------------------------
   -- Video output towards the M2M framework
   --
   -- M2M expects active-high sync pulses (video_mixer.sv "Positive pulses.",
   -- ascal start-of-frame on rising i_vs); minimig outputs active-low =>
   -- invert. Blanking is active high from Agnus and fully covers the syncs =>
   -- pass through.
   ---------------------------------------------------------------------------

   vid_vs         <= not vid_vsync_n;

   op.video_hs_o     <= not vid_hsync_n;
   op.video_vs_o     <= vid_vs;
   op.video_hblank_o <= vid_hblank;
   op.video_vblank_o <= vid_vblank;

   -- frame-locked pixel clock enable: 7.09 MHz for all-lores frames,
   -- 14.19 MHz for frames that contained any hires line. 14.19 MHz is half of
   -- video_clk, so the analog scandoubler runs as a plain line doubler
   -- (VGA_LINEDOUBLER in globals.vhd); MiSTer's Hq2x needs four clocks per
   -- pixel and would drop every second hires pixel.
   video_ce_proc : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         if vid_hblank = '0' and vid_vblank = '0' then
            fs_res <= fs_res or vid_res;
         end if;
         vid_vs_d <= vid_vs;
         if vid_vs = '1' and vid_vs_d = '0' then      -- start of vsync
            frame_hires <= fs_res(0);
            fs_res      <= "00";
         end if;
      end if;
   end process video_ce_proc;

   op.video_ce_o     <= clk7_en or (clk7n_en and frame_hires);

   -- OSM overlay / analog sampling: full 28.375 MHz post-scandoubler rate in
   -- the Standard VGA mode; half rate (14.19 MHz) when the scandoubler is
   -- bypassed in the retro 15 kHz modes (same scheme as C64MEGA65 main.vhd)
   ce_ovl_proc : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         vid_ce_ovl_half <= not vid_ce_ovl_half;
      end if;
   end process ce_ovl_proc;

   op.video_ce_ovl_o <= '1' when ip.video_retro15khz_i = '0' else vid_ce_ovl_half;

   ---------------------------------------------------------------------------
   -- Audio: Paula 15-bit signed -> A500/LED output filters + stereo crossfeed
   -- (audio_filters.vhd, faithful to MiSTer's Minimig.sv output stage) ->
   -- OSM master volume
   ---------------------------------------------------------------------------

   op.pwr_led_o <= pwr_led;

   -- Both channels are time-multiplexed through each IIR on this enable pair,
   -- so every channel updates at the 7.09 MHz rate the coefficients expect
   aud_ce <= clk7_en or clk7n_en;

   i_audio_filters : entity work.audio_filters
      port map (
         clk_main_i    => ip.clk_main_i,
         reset_i       => amiga_rst,
         ce_i          => aud_ce,
         ldata_i       => aud_ldata,
         rdata_i       => aud_rdata,
         a500_filter_i => ip.audio_a500_filter_i,
         led_filter_i  => ip.audio_led_filter_i,
         stereo_mix_i  => audio_stereo_mix_i,
         pwr_led_i     => pwr_led,
         audio_left_o  => flt_audio_l,
         audio_right_o => flt_audio_r
      ); -- i_audio_filters

   -- Apply the OSM master-volume attenuation to the filtered Paula mix.
   -- Registered on the main clock so Vivado maps the two 16x17 products to
   -- pipelined DSP48 slices; the one-cycle latency (~35 ns) is inaudible. At
   -- 100% (Q15 gain 0x8000) the multiply is bit-transparent, and the gain is
   -- always <= 1.0 so the result can never clip. This is the single point
   -- ahead of the framework's split into the HDMI and analog audio paths, so
   -- the volume affects both outputs equally. Paula's own per-channel volume
   -- registers and the 4-channel mix stay untouched upstream: this stage is
   -- the volume knob on the monitor, not part of the simulated machine.
   -- Keyboard mute (CTRL+MEGA+M) flips on each press. It survives soft, warm
   -- and OSM-triggered cold boots and is cleared only by the M2M hard reset,
   -- so the core never powers up silent unless the OSM "Mute Sound" says so.
   kbd_mute_proc : process (ip.clk_main_i)
   begin
      if rising_edge(ip.clk_main_i) then
         if kbd_mute_toggle = '1' then
            kbd_mute <= not kbd_mute;
         end if;
         if ip.reset_hard_i = '1' then
            kbd_mute <= '0';
         end if;
      end if;
   end process kbd_mute_proc;

   audio_volume_proc : process (ip.clk_main_i)
      variable gain   : signed(16 downto 0);
      variable prod_l : signed(32 downto 0);
      variable prod_r : signed(32 downto 0);
   begin
      if rising_edge(ip.clk_main_i) then
         gain          := signed('0' & std_logic_vector(C_VOL_LUT(ip.audio_volume_i)));
         if ip.audio_mute_i = '1' or kbd_mute = '1' then
            gain := (others => '0');
         end if;
         prod_l        := flt_audio_l * gain;               -- signed(16) x signed(17) = signed(33)
         prod_r        := flt_audio_r * gain;
         op.audio_left_o  <= prod_l(30 downto 15);             -- arithmetic >>15: back to signed(16)
         op.audio_right_o <= prod_r(30 downto 15);
      end if;
   end process audio_volume_proc;

end architecture synthesis;
