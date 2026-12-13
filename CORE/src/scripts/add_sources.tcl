# ============================================================
# Vivado Project Creation Script (GUI‑equivalent behaviour)
# Deterministic MMCM/PLL placement + Performance_Explore strategy
# ============================================================
#
# add_sources.tcl
#
# Add the files / sources to the project.
#
# October 2026 - David Raynor (Kiwi)
#

set BOARD "R6"
# set BOARD "R3"
set origin_dir "d:/Retro/SourceTree/Repos/MEGA65-Amiga-Core"
set proj_name "Core-$BOARD"
set proj_dir "${origin_dir}/CORE/Project_${BOARD}"
set fpga_part "xc7a200tfbg484-2"

# ------------------------------------------------------------
# Clean project directory
# ------------------------------------------------------------
file delete -force $proj_dir

# ------------------------------------------------------------
# Create project FIRST, with part set immediately
# ------------------------------------------------------------
create_project $proj_name $proj_dir -part $fpga_part

# Set project variables
set obj [current_project]
set_property -name "part" 						-value $fpga_part 	-objects $obj
# Do not set a board_part as MEGA65 is a custom board.
# Board parts are only valid for official Xilinx/AMD evaluation boards.
# Custom boards do not have board parts.
# Setting a board part causes Vivado to override the FPGA device and load
# incorrect constraints.  Therefore, board_part is intentionally left empty.
set_property -name "board_part"					-value "" -objects $obj
set_property -name "project_type" 				-value "Default" 			-objects $obj
set_property -name "target_language"			-value "VHDL" 				-objects $obj
# set_property -name "target_language"			-value "Verilog"			-objects $obj
set_property -name "target_simulator" 			-value "XSim" 				-objects $obj
set_property -name "default_lib" 				-value "xil_defaultlib" 	-objects $obj
set_property -name "xpm_libraries" 				-value "" 					-objects $obj
set_property -name "enable_vhdl_2008" 			-value "1" 					-objects $obj

puts "Project created at $proj_dir"


# ------------------------------------------------------------
# Create file sets BEFORE adding sources
# ------------------------------------------------------------
if {[string equal [get_filesets -quiet sources_1] ""]} {
  create_fileset -srcset sources_1
}

if {[string equal [get_filesets -quiet utils_1] ""]} {
  create_fileset -srcset utils_1
}

if {[string equal [get_filesets -quiet constrs_1] ""]} {
	create_fileset -constrset constrs_1
}

# ------------------------------------------------------------
# Create synthesis + implementation runs
# ------------------------------------------------------------
if {[string equal [get_runs synth_1] ""]} {
  create_run -flow {Vivado Synthesis 2026}
}
if {[string equal [get_runs impl_1] ""]} {
    create_run impl_1 -flow {Vivado Implementation 2026}
}

# ------------------------------------------------------------
# *** CRITICAL ***
# Match GUI project behaviour: use Performance_ExplorePostRoutePhysOpt strategy
# Do not flatten hierarchy
# ------------------------------------------------------------
set_property strategy "Vivado Synthesis Defaults" [get_runs synth_1]
set_property STEPS.SYNTH_DESIGN.ARGS.FLATTEN_HIERARCHY none [get_runs synth_1]

set_property strategy Performance_ExplorePostRoutePhysOpt [get_runs impl_1]

puts "Implementation strategy set to Performance_Explore"

# ------------------------------------------------------------
# Add top-level file
# ------------------------------------------------------------
set fs [get_filesets sources_1]

# Top Level Module
# Disable auto-update so that the top file can be defined.
set_property source_mgmt_mode None [current_project]
add_files -fileset $fs "${origin_dir}/CORE/src/top/top_mega65-$BOARD.vhd"
set_property top "mega65_$BOARD" $fs
set_property top_file {"${origin_dir}/CORE/src/top/top_mega65-$BOARD.vhd"} $fs
set_property source_mgmt_mode All [current_project]

set_property verilog_version "Verilog_2001" [current_fileset]


if { $BOARD eq "R6" } {
	add_files -fileset $fs "${origin_dir}/M2M/vhdl/controllers/M65/audio.vhd"
	set file_obj [get_files "${origin_dir}/CORE/src/top/top_mega65-$BOARD.vhd"]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
	set file_obj [get_files "${origin_dir}/M2M/vhdl/controllers/M65/audio.vhd"]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
} elseif { $BOARD eq "R3" } {
	add_files -fileset $fs "${origin_dir}/M2M/vhdl/controllers/M65/max10.vhdl"
	add_files -fileset $fs "${origin_dir}/M2M/vhdl/controllers/M65/pcm_to_pdm.vhdl"
	set file_obj [get_files "${origin_dir}/CORE/src/top/top_mega65-$BOARD.vhd"]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
	set file_obj [get_files "${origin_dir}/M2M/vhdl/controllers/M65/max10.vhdl"]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
	set file_obj [get_files "${origin_dir}/M2M/vhdl/controllers/M65/pcm_to_pdm.vhdl"]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
} else {
	error "Unknown board type: $BOARD"
}

# Add in M2M  Famework files.
# Listing them as there are extra files that are not required, but included.
# But not to be removed from the directory.

set obj [get_filesets utils_1]
set files [list \
	[file normalize "${origin_dir}/CORE/m2m-rom/synth_pre.tcl"] \
	[file normalize "${origin_dir}/CORE/src/scripts/generate_build_info.tcl"]
]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets utils_1] [list $f]]
	set_property -name "file_type" -value "TCL" -objects $file_obj
}
set_property STEPS.SYNTH_DESIGN.TCL.PRE	"${origin_dir}/CORE/m2m-rom/synth_pre.tcl" [get_runs synth_1]


set obj [get_filesets sources_1]
set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/2port2clk_ram.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/2port2clk_ram_byteenable.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/cdc_pulse.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/cdc_stable.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/clk_m2m.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/clock_counter.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/debounce.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/debouncer.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/framework.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/hdmi_flicker_free.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/m2m_keyb.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/qnice_arbit.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/qnice_wrapper.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/qnice2hyperram.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/ram_init.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/reset_manager.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/tdp_ram.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/qnice_csr.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/vdrives.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/analog_pipeline.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/analog_positioner.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/ascal.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/av_pipeline.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/clk_synthetic_enable.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/crop.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/digital_pipeline.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/vga_osm.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/vga_recover_counters.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/video_counters.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/video_modes_pkg.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/video_overlay.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/hdmi_tx_encoder.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/serialiser_10to1_selectio.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/sync_reg.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/types_pkg.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/vga_to_hdmi.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/video_out_clock.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_config.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_ctrl.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_errata.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_fifo.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_rx.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_tx.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/kb_matrix_ram.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/matrix_to_keynum.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/mega65kbd_to_matrix.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/mouse_input.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/cpu_to_i2c_master.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/i2c_controller.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/i2c_master.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/rtc_controller.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/rtc_master.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/rtc_wrapper.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_arbit.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_arbit_general.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_decrease.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_fifo.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/axi_fifo.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/qnice.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/qnice_globals.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/qnice_mmio.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/sdmux.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/basic_uart.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/bus_uart.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/byte_bram.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/cycle_counter.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/EAE.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/fifo.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/kbd_constants.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/sd_spi.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/sdcard.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/qnice_cpu.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/register_file.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/alu.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/alu_shifter.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/block_rom.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/block_ram.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/tools.vhd"] \
	[file normalize "${origin_dir}/M2M/QNICE/vhdl/cpu_constants.vhd"] \

	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}


set files [list \
	[file normalize "${origin_dir}/CORE/src/vhdl/clk.vhd" ] \
	[file normalize "${origin_dir}/CORE/src/vhdl/keyboard.vhd" ] \
	[file normalize "${origin_dir}/CORE/src/vhdl/main.vhd" ] \
	[file normalize "${origin_dir}/CORE/vhdl/mega65.vhd" ] \
	[file normalize "${origin_dir}/CORE/vhdl/config.vhd" ] \
	[file normalize "${origin_dir}/CORE/vhdl/globals.vhd" ] \
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/audio_out.v"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/csync.sv"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/hq2x.sv"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/iir_filter.v"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/scandoubler.v"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/video_freezer.sv"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/gamma_corr.sv"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/MiSTer/video_mixer.sv"]
	]
add_files -norecurse -fileset $obj $files

foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "SystemVerilog" -objects $file_obj
}


# RTL Files
# Amiga Core files
set files [list \
	[file normalize "${origin_dir}/CORE/src/vhdl/amiga_cold_boot.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_top.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_bits.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_diag.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_inputs.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_mfm_gaps.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_mfm_quantise.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_pkg.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_wfifo.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_writer.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/amiga_config.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/adf_track_engine.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/adf_mount_wrapper.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_cache.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/bram.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/amiga_ram_xpm.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/sdram_clock.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/avm_sdram_bridge.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/sdram/sdram.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/sdram/axi_fifo_small.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/sdram/sdram.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/sdram/axi_fifo_small.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/sdram_pkg.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/minimig_m65a.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/chip_ram_cache3.vhd"] \

]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}


set files [list \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/Amiga_m65.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/amiga_clk.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/Compute_ram_cs.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/Amiga_ROM.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/vhdl/ramctrl_hyperram.vhd"] \
]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
}


# [file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig.v"]
# [file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_m65.v"]
# [file normalize "${origin_dir}/CORE/src/RTL/verilog/amiga_clk.v"]

# Orig MiSTer RTL files - Some Modified
set files [list \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/m68k_cyc_pal.vh"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/m68k_ea_pal.vh"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/m68k_misc_030.vh"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/m68k_cyc_idx.mif"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/m68k_ea_idx.mif"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/memory_router.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/fx68k.sv"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/microrom.mem"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/nanorom.mem"] \
	[file normalize "${origin_dir}/CORE/src/RTL/rom/splash.mem"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/uaddrPla.sv"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/fx68kAlu.sv"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/TG68KdotC_kernel.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/TG68K.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/TG68K_ALU.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/TG68K_MMU030.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/tg68k/TG68K_Pack.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_audiodma.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_beamcounter.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_bitplanedma.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_blitter.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_blitter_adrgen.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_blitter_barrelshifter.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_blitter_fill.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_blitter_minterm.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_copper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_diskdma.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_refresh.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/agnus_spritedma.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_bitplanes.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_bitplane_shifter.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_collision.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_colortable.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_colortable_ram_mf.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_hamgenerator.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_playfields.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_sprites.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_spritepriority.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/denise_sprites_shifter.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio_channel.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio_mixer.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio_volume.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_floppy.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_floppy_fifo.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_intcontroller.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_uart.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/userio_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/userio.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/ciaa.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_int.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_timera.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_timerb.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_timerd.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/ciab.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_m68k_bridge_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_m68k_bridge.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_bankmapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_sram_bridge_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_sram_bridge.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_syscontrol.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cart_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cart.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/gary.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/gayle.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/ide.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/rtc.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/fastchip.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/rtg.v"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/audio_filters.vhd"] \

]
add_files -norecurse -fileset  $obj $files

set files [list \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cpu_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/akiko.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cpu_cycles.v"] \

	]
add_files -norecurse -fileset $obj $files

foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "SystemVerilog" -objects $file_obj
}




# Packages
set files [list \
	[file normalize "${origin_dir}/CORE/src/pkg/Amiga_Globals_pkg.vhd"] \
	[file normalize "${origin_dir}/CORE/src/pkg/Amiga_Debug_pkg.vhd"] \
	[file normalize "${origin_dir}/CORE/src/pkg/version_pkg.vhd"] \
	[file normalize "${origin_dir}/CORE/src/pkg/Mega_Board_pkg_$BOARD.vhd"] \
	[file normalize "${origin_dir}/CORE/src/generated/build_info_pkg.vhd"] \

]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
}



# Add Constraints
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/MEGA65-$BOARD.xdc"
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/common.xdc"
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/CORE.xdc"
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/SDRAM.xdc"
set_property IS_ENABLED [expr {$BOARD ne "R3"}] [get_files "${origin_dir}/CORE/src/constraints/SDRAM.xdc"]


update_compile_order -fileset sources_1

puts "Sources and Constraints added."

# ------------------------------------------------------------
# *** DO NOT CLOSE PROJECT ***
# Vivado must keep project open so runs inherit settings
# ------------------------------------------------------------
puts "Project setup complete. Ready for synthesis/implementation."

