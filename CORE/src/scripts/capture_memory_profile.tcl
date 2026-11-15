proc memory_profile_target {csv_file} {
    set csv_file [file normalize $csv_file]
    if {[file exists $csv_file]} { error "Refusing to overwrite $csv_file" }
    if {![file isdirectory [file dirname $csv_file]]} { error "Capture directory does not exist" }
    set device [current_hw_device]
    if {[llength $device] != 1} { error "Select the programmed R6 device and matching LTX first" }
    set ila [get_hw_ilas -of_objects $device -filter {CELL_NAME =~ *u_memory_profile_ila*}]
    if {[llength $ila] != 1} { error "Expected exactly one memory profiling ILA; check BIT/LTX pairing" }
    return [list $csv_file $ila]
}

proc capture_memory_profile {csv_file} {
    lassign [memory_profile_target $csv_file] csv_file ila
    set tick [get_hw_probes -of_objects $ila -filter {NAME =~ *prof_tick*}]
    if {[llength $tick] != 1} { error "Memory profiling sample tick is missing" }
    reset_hw_ila $ila
    if {[get_property CONTROL.DATA_DEPTH $ila] != 1024} {
        error "Expected a 1024-sample memory ILA; check BIT/LTX pairing"
    }
    set_property CONTROL.CAPTURE_MODE BASIC $ila
    set_property TRIGGER_COMPARE_VALUE {eq1'b1} $tick
    set_property CAPTURE_COMPARE_VALUE {eq1'b1} $tick
    puts "Arming memory counters now; capture takes approximately 76 seconds."
    run_hw_ila $ila
    wait_on_hw_ila -timeout 2 $ila
    set data [upload_hw_ila_data $ila]
    if {[llength $data] != 1} { error "Expected one completed memory ILA capture" }
    write_hw_ila_data -csv_file $csv_file $data
    puts "Memory profile saved to $csv_file"
}

proc capture_memory_read_trace {csv_file {kind dma}} {
    set comparisons [dict create dma {eq4'b1XXX} critical {eq4'bXXX1} \
        other_line {eq4'bXX1X} no_strobe {eq4'bX1XX}]
    if {![dict exists $comparisons $kind]} {
        error "Unknown trace kind $kind; choose dma, critical, other_line or no_strobe"
    }
    lassign [memory_profile_target $csv_file] csv_file ila
    set trace [get_hw_probes -of_objects $ila -filter {NAME =~ *prof_trace*}]
    set trigger [get_hw_probes -of_objects $ila -filter {NAME =~ *prof_trigger*}]
    if {[llength $trace] != 1 || [llength $trigger] != 1} {
        error "Read-stall trace probes are missing; program the targeted trace BIT and matching LTX"
    }
    reset_hw_ila $ila
    if {[get_property CONTROL.DATA_DEPTH $ila] != 1024} {
        error "Expected a 1024-sample memory ILA; check BIT/LTX pairing"
    }
    set_property CONTROL.CAPTURE_MODE ALWAYS $ila
    set_property CONTROL.TRIGGER_POSITION 256 $ila
    set_property TRIGGER_COMPARE_VALUE [dict get $comparisons $kind] $trigger
    puts "Arming $kind read-stall trace: 256 pre-trigger and 768 trigger/post-trigger clocks."
    run_hw_ila $ila
    wait_on_hw_ila -timeout 2 $ila
    set data [upload_hw_ila_data $ila]
    if {[llength $data] != 1} { error "Expected one completed memory ILA capture" }
    write_hw_ila_data -csv_file $csv_file $data
    puts "Read-stall trace saved to $csv_file"
}
