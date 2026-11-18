set test_dir [file dirname [file normalize [info script]]]
source [file join $test_dir .. scripts capture_memory_profile.tcl]
proc current_hw_device {} { return device }
proc get_hw_ilas {args} { return ila }
proc get_hw_probes {args} {
    if {[string match *prof_trigger* [lindex $args end]]} { return trigger }
    return trace
}
proc list_property {probe} {
    if {$probe eq "trigger" && $::trigger_capable} { return TRIGGER_COMPARE_VALUE }
    return NAME
}
proc reset_hw_ila {ila} { set ::properties [dict create]; set ::saved 0 }
proc get_property {name object} {
    if {$name eq "CONTROL.DATA_DEPTH"} { return 1024 }
    if {$name eq "NAME" && $object eq "trigger"} { return "core/prof_trigger" }
    if {$name eq "PROBE_PORT_BIT_COUNT" && $object eq "trigger"} { return $::width }
    error "Unexpected property $name"
}
proc set_property {name value object} {
    if {$name eq "TRIGGER_COMPARE_VALUE" && $object ne "trigger"} {
        error "Cannot set comparison on a data-only probe"
    }
    dict set ::properties $name $value
}
proc run_hw_ila {ila} {}
proc wait_on_hw_ila {args} {
    if {$::fail_wait} { error "Simulated capture timeout" }
}
proc upload_hw_ila_data {ila} { return data }
proc write_hw_ila_data {args} { set ::saved 1 }
set fail_wait 0
set width 7
set trigger_capable 1
set output [file join $test_dir owner-test-not-written.csv]
foreach {kind expected} {audio eq7'bXX1XXXX audio_other_fill eq7'bX1XXXXX held eq7'b1XXXXXX} {
    capture_memory_owner_trace $output $kind
    set comparison [dict get $properties TRIGGER_COMPARE_VALUE]
    if {$comparison ne $expected} { error "Wrong $kind trigger comparison: $comparison" }
    if {!$saved || [dict get $properties CONTROL.CAPTURE_MODE] ne "ALWAYS" ||
        [dict get $properties CONTROL.TRIGGER_POSITION] != 256} {
        error "Owner trace not captured with expected window"
    }
    capture_memory_read_trace $output other_line
    if {[dict get $properties TRIGGER_COMPARE_VALUE] ne {eq7'bXXXXX1X}} {
        error "New image no longer supports legacy other-line trigger"
    }
}
set width 4
foreach {kind expected} {dma eq4'b1XXX other_line eq4'bXX1X} {
    capture_memory_read_trace $output $kind
    if {[dict get $properties TRIGGER_COMPARE_VALUE] ne $expected} {
        error "Old image with a bare probe name no longer supports the $kind trigger"
    }
}
if {![catch {capture_memory_owner_trace $output audio} message] ||
    ![string match {*updated seven-bit-trigger*} $message]} {
    error "Old image did not reject the audio-only trigger explicitly"
}
set width 5
if {![catch {capture_memory_read_trace $output other_line} message] ||
    ![string match {*Unexpected trigger probe width*} $message]} {
    error "Unexpected width not rejected explicitly"
}
set width 7
set trigger_capable 0
if {![catch {capture_memory_owner_trace $output audio} message] ||
    ![string match {*not trigger-capable*} $message]} {
    error "Data-only probe did not reject the audio-only trigger explicitly"
}
set trigger_capable 1
set fail_wait 1
if {![catch {capture_memory_owner_trace $output audio} message] ||
    $message ne "Simulated capture timeout" || $saved} {
    error "Capture timeout did not propagate before saving"
}
if {![catch {capture_memory_owner_trace $output unknown}]} {
    error "Invalid owner trigger accepted"
}
puts "PASS: owner capture comparisons, window and timeout handling"
