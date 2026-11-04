# add_sources.tcl
#
# Add the files / sources to the project.

# todo: will be passed in as a parm when calling this script
set BOARD "R6"
# set BOARD "R3"
#temp - should come thru create_project when that is run prior???


# Set the reference directory for source file relative paths (by default the value is script directory path)
# set origin_dir "."
set origin_dir "d:/Retro/SourceTree/Repos/Amiga-Core"

#set proj_name "Core-R6"
set proj_name "Core-$BOARD"
set proj_dir "${origin_dir}/CORE/Project_XPR"
set fpga_part "xc7a200tfbg484-2"

# Delete old project if exists
file delete -force $proj_dir

# Create new project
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
set_property -name "target_simulator" 			-value "XSim" 				-objects $obj
set_property -name "default_lib" 				-value "xil_defaultlib" 	-objects $obj
set_property -name "xpm_libraries" 				-value "" 					-objects $obj
set_property -name "enable_vhdl_2008" 			-value "1" 					-objects $obj

puts "Project created at $proj_dir"


# Create the File Sets and Runs
if {[string equal [get_filesets -quiet sources_1] ""]} {
  create_fileset -srcset sources_1
}

if {[string equal [get_filesets -quiet utils_1] ""]} {
  create_fileset -srcset utils_1
}

if {[string equal [get_filesets -quiet constrs_1] ""]} {
	create_fileset -constrset constrs_1
}

if {[string equal [get_runs synth_1] ""]} {
  create_run -flow {Vivado Synthesis 2026}
}


set fs [get_filesets sources_1]

# Top Level Module
# Disable auto-update so that the top file can be defined.
set_property source_mgmt_mode None [current_project]
add_files -fileset $fs "${origin_dir}/CORE/src/top/top_mega65-$BOARD.vhd"
# Top module name (entity), NOT filename
set_property top "mega65_$BOARD" $fs
# Top file path
set_property top_file {"${origin_dir}/CORE/src/top/top_mega65-$BOARD.vhd"} $fs
# Re-enable hierarchy updating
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
	[file normalize "${origin_dir}/CORE/m2m-rom/synth_pre.tcl"]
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
	[file normalize "${origin_dir}/M2M/vhdl/vdrives.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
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
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/video_overlay.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/av_pipeline/audio_out.v"]
]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "SystemVerilog" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/hdmi_tx_encoder.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/serialiser_10to1_selectio.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/sync_reg.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/types_pkg.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/vga_to_hdmi.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/HDMI/video_out_clock.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_config.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_ctrl.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_errata.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_fifo.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_rx.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/hyperram/hyperram_tx.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/kb_matrix_ram.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/matrix_to_keynum.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/mega65kbd_to_matrix.vhdl"] \
	[file normalize "${origin_dir}/M2M/vhdl/controllers/M65/mouse_input.vhdl"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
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

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/cpu_to_i2c_master.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/i2c_controller.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/i2c_master.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/rtc_controller.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/rtc_master.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/i2c/rtc_wrapper.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_arbit.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_arbit_general.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_decrease.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_fifo.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/axi_fifo.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

set files [list \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/qnice.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/qnice_globals.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/qnice_mmio.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/QNICE/sdmux.vhd"]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

#[file normalize "${origin_dir}/M2M/QNICE/vhdl/env1_globals.vhd"]
set files [list \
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
	[file normalize "${origin_dir}/CORE/vhdl/globals.vhd" ]
	]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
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
	[file normalize "${origin_dir}/CORE/src/vhdl/physical_fdd/physical_fdd_writer.vhd"]
]
add_files -norecurse -fileset $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}

# Orig MiSTer RTL files
set files [list \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/amiga_clk.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cpu_wrapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/fx68k.sv"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/microrom.mem"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/nanorom.mem"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/uaddrPla.sv"] \
	[file normalize "${origin_dir}/CORE/src/RTL/fx68k/fx68kAlu.sv"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_m65.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig.v"] \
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
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio_channel.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio_mixer.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_audio_volume.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_floppy.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_floppy_fifo.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_intcontroller.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/paula_uart.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/userio.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/ciaa.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_int.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_timera.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_timerb.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cia_timerd.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/ciab.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_m68k_bridge.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_bankmapper.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_sram_bridge.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/minimig_syscontrol.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/cart.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/gary.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/gayle.v"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/ide.v"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/audio_filters.vhd"] \

]
add_files -norecurse -fileset  $obj $files

set files [list \
	[file normalize "${origin_dir}/CORE/src/vhdl/amiga_config.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/adf_track_engine.vhd"] \
	[file normalize "${origin_dir}/CORE/src/vhdl/adf_mount_wrapper.vhd"] \
	[file normalize "${origin_dir}/M2M/vhdl/memory/avm_cache.vhd"] \
	[file normalize "${origin_dir}/CORE/src/RTL/verilog/bram.vhd"] \

]
add_files -norecurse -fileset  $obj $files
foreach f $files {
	set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	set_property -name "file_type" -value "VHDL 2008" -objects $file_obj
}


# add_files -fileset sources_1 [glob ${origin_dir}/CORE/src/verilog/*.*v*]
# add_files -fileset sources_1 [glob ${origin_dir}/CORE/src/verilog/**/*.*v*]
# add_files -fileset sources_1 [glob ${origin_dir}/CORE/src/verilog/**/**/*.*v*]

# Orig MiSTer RTL files
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/ao486/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/ao486/memory/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/ao486/pipeline/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/ao486/autogen/defines.v]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/common/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/soc/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/soc/**/*.*v*]
# add_file -fileset sources_1 [glob ${origin_dir}/CORE/src/RTL/soc/**/**/*.*v*]


# set files [list \
	# [file normalize "${origin_dir}/CORE/src/RTL/system.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/ao486.v"]	\
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/exception.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/global_regs.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/memory.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/link_dcacheread.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/link_dcachewrite.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/avalon_mem.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/icache.v"] \
	# [file normalize "${origin_dir}/CORE/src/verilog/cache/l1_icache.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/memory_read.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/memory_write.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/memory_read.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/prefetch.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/prefetch_fifo.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/common/simple_fifo.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/prefetch_control.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/tlb.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/tlb_memtype.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/memory/tlb_regs.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/pipeline.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/fetch.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/decode.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/decode_ready.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/decode_prefix.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/decode_regs.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/decode_commands.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/microcode.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/microcode_commands.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/read.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/read_segment.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/read_effective_address.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/read_debug.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/read_commands.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/read_mutex.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/execute.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/execute_offset.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/execute_shift.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/execute_multiply.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/common/simple_mult.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/execute_divide.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/execute_commands.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/condition.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/write.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/write_commands.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/write_debug.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/write_register.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/write_stack.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/pipeline/write_string.v"] \

# ]



# foreach f $files {
	# set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	# set_property -name "file_type" -value "SystemVerilog" -objects $file_obj
# }

# set files [list \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/startup_default.v"] \
	# [file normalize "${origin_dir}/CORE/src/RTL/ao486/defines.v"]
# ]

# foreach f $files {
	# set file_obj [get_files -of_objects [get_filesets sources_1] [list $f]]
	# set_property -name "file_type" -value "Verilog Header" -objects $file_obj
# }

# Add Constraints
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/MEGA65-$BOARD.xdc"
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/common.xdc"
add_files -fileset constrs_1 "${origin_dir}/CORE/src/constraints/CORE.xdc"

update_compile_order -fileset sources_1

puts "Sources and Constraints added."

close_project
