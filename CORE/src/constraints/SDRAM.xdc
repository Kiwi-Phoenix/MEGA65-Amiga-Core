## R4/R5/R6 only. Disabled in the R3 project, which has no SDRAM ports.
## Keep Tcl control flow out of XDC: Vivado's managed reader does not support it.
## 125 MHz controller, inverted forwarded clock, +135-degree capture clock.
create_generated_clock -name sdram_ctrl_clk [get_pins i_sdram_clock/i_pll/CLKOUT0]
create_generated_clock -name sdram_sample_clk [get_pins i_sdram_clock/i_pll/CLKOUT1]
create_generated_clock -name sdram_ck -source [get_pins i_sdram_clock/i_pll/CLKOUT0] -divide_by 1 -invert [get_ports sdram_clk_o]

## IS42S16320F-6BL at CL3: tAC=5.4 ns, tOH=2.5 ns,
## tIS=1.5 ns, tIH=0.8 ns. Allow 0.3 ns for board skew.
set_input_delay -clock sdram_ck -max 5.7 [get_ports {sdram_dq_io[*]}]
set_input_delay -clock sdram_ck -min 2.2 [get_ports {sdram_dq_io[*]}]

## READs enable capture only at timer_cmd < burstcount. The first
## phase-shifted falling edge after CAS data launch has CE=0; the next
## captures it; subsequent words use consecutive edges. No hold exception:
## check the next beat's earliest change.
set_multicycle_path -setup 2 -end -from [get_ports {sdram_dq_io[*]}] -to [get_clocks sdram_sample_clk]

set_output_delay -clock sdram_ck -max 1.8 [get_ports {sdram_a_o[*] sdram_ba_o[*] sdram_cas_n_o sdram_cke_o sdram_cs_n_o sdram_dqml_o sdram_dqmh_o sdram_ras_n_o sdram_we_n_o sdram_dq_io[*]}]
set_output_delay -clock sdram_ck -min -1.1 [get_ports {sdram_a_o[*] sdram_ba_o[*] sdram_cas_n_o sdram_cke_o sdram_cs_n_o sdram_dqml_o sdram_dqmh_o sdram_ras_n_o sdram_we_n_o sdram_dq_io[*]}]
