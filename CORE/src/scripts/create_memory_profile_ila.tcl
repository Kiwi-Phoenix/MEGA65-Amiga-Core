if {[llength [get_ips -quiet memory_profile_ila]]} {
    error "memory_profile_ila already exists; use the existing generated IP"
}
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name memory_profile_ila
set_property -dict [list \
    CONFIG.C_NUM_OF_PROBES 5 \
    CONFIG.C_PROBE0_WIDTH 1008 CONFIG.C_PROBE0_TYPE 1 \
    CONFIG.C_PROBE1_WIDTH 8 CONFIG.C_PROBE1_TYPE 1 \
    CONFIG.C_PROBE2_WIDTH 1 CONFIG.C_PROBE2_TYPE 0 \
    CONFIG.C_PROBE3_WIDTH 128 CONFIG.C_PROBE3_TYPE 1 \
    CONFIG.C_PROBE4_WIDTH 4 CONFIG.C_PROBE4_TYPE 0 \
    CONFIG.C_DATA_DEPTH 1024 CONFIG.C_EN_STRG_QUAL true \
    CONFIG.C_ADV_TRIGGER false CONFIG.ALL_PROBE_SAME_MU_CNT 2 \
] [get_ips memory_profile_ila]
generate_target all [get_ips memory_profile_ila]
