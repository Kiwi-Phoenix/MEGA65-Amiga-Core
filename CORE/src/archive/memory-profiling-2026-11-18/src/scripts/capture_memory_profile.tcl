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
    set bits [dict create dma 3 critical 0 other_line 1 no_strobe 2]
    if {![dict exists $bits $kind]} {
        error "Unknown trace kind $kind; choose dma, critical, other_line or no_strobe"
    }
    memory_profile_capture_trigger $csv_file $kind [dict get $bits $kind] 0
}

proc capture_memory_owner_trace {csv_file {kind audio}} {
    set bits [dict create audio 4 audio_other_fill 5 held 6]
    if {![dict exists $bits $kind]} {
        error "Unknown owner trace kind $kind; choose audio, audio_other_fill or held"
    }
    memory_profile_capture_trigger $csv_file $kind [dict get $bits $kind] 1
}

proc memory_profile_capture_trigger {csv_file kind bit owner_required} {
    lassign [memory_profile_target $csv_file] csv_file ila
    set trace [get_hw_probes -of_objects $ila -filter {NAME =~ *prof_trace*}]
    set trigger [get_hw_probes -of_objects $ila -filter {NAME =~ *prof_trigger*}]
    if {[llength $trace] != 1 || [llength $trigger] != 1} {
        error "Read-stall trace probes are missing; program the targeted trace BIT and matching LTX"
    }
    set name [get_property NAME $trigger]
    if {{TRIGGER_COMPARE_VALUE} ni [list_property $trigger]} {
        error "Trigger probe $name is not trigger-capable; check BIT/LTX pairing"
    }
    set width [get_property PROBE_PORT_BIT_COUNT $trigger]
    if {$width ni {4 7}} {
        error "Unexpected trigger probe width '$width' for $name; expected 4 or 7 bits"
    }
    if {$owner_required && $width != 7} {
        error "Audio/owner triggers require the updated seven-bit-trigger BIT/LTX. With the existing image use capture_memory_read_trace with dma or other_line."
    }
    reset_hw_ila $ila
    if {[get_property CONTROL.DATA_DEPTH $ila] != 1024} {
        error "Expected a 1024-sample memory ILA; check BIT/LTX pairing"
    }
    set_property CONTROL.CAPTURE_MODE ALWAYS $ila
    set_property CONTROL.TRIGGER_POSITION 256 $ila
    set position [expr {$width - 1 - $bit}]
    set comparison [string replace [string repeat X $width] $position $position 1]
    set_property TRIGGER_COMPARE_VALUE "eq${width}'b$comparison" $trigger
    puts "Arming $kind read-stall trace: 256 pre-trigger and 768 trigger/post-trigger clocks."
    run_hw_ila $ila
    wait_on_hw_ila -timeout 2 $ila
    set data [upload_hw_ila_data $ila]
    if {[llength $data] != 1} { error "Expected one completed memory ILA capture" }
    write_hw_ila_data -csv_file $csv_file $data
    puts "Read-stall trace saved to $csv_file"
}
