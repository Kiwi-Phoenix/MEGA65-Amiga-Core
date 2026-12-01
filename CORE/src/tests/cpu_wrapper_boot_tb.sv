`timescale 1ns/1ps
// LATE_DATA models the real Minimig path: DTACK is prompt, Amiga_Clk holds the
// C3 data phase until RAM data is valid, and the CPU only sees data through the
// m68k bridge latch (!c1 && c3), which holds garbage until the hold releases.
module cpu_wrapper_boot_tb #(parameter STALL_CLOCK = 0, parameter USE_68020 = 0, parameter LATE_DATA = 0);
    reg clk = 0;
    always #17.621 clk = ~clk;
    reg reset_n = 0;
    reg reset_clock_n = 0;
    wire c1, c3, clk7_en, clk7n_en, cck;
    wire [9:0] eclk;
    reg ph1 = 0, ph2 = 0;
    wire [23:1] addr;
    wire [15:0] dout;
    reg [15:0] din = 0;
    wire as_n, uds_n, lds_n, rw, reset_out, ramsel;
    reg dtack_n = 1;
    wire toccata_ena, a2065_ena;
    wire [1:0] cpustate;
    integer completed = 0, delay_count = 0;
    reg bus_seen = 0;
    reg [15:0] chip_ram = 0, slow_ram = 0;
    reg saw_vectors = 0, saw_chip = 0, saw_slow = 0, saw_dd = 0, saw_autoconfig = 0;
    reg saw_dd_data = 0, saw_autoconfig_data = 0;
    integer reset_edges = 0;
    integer held_cycles = 0;
    reg previous_reset_out = 1;
    integer late_count = 0;
    wire br_dtack, br_rd, br_hwr, br_lwr;
    wire [15:0] br_data;
    wire ram_req = br_rd | br_hwr | br_lwr;
    wire late_wait = LATE_DATA && ram_req && late_count < 6 + completed % 13;
    wire memory_wait = LATE_DATA ? late_wait :
                       STALL_CLOCK && !as_n && dtack_n &&
                       (addr[23:16] == 8'h00 || addr[23:16] == 8'hC0);
    wire clock_hold;
    wire [15:0] cpu_data  = LATE_DATA ? br_data : din;
    wire        cpu_dtack = LATE_DATA ? br_dtack : dtack_n;

    Amiga_Clk timing (
        .clk_28(clk), .reset_n(reset_clock_n),
        .ram_waitrequest_i(memory_wait), .ram_valid_i(~memory_wait), .ram_dma_i(1'b0),
        .clk7_en(clk7_en), .clk7n_en(clk7n_en), .c1(c1), .c3(c3),
        .cck(cck), .eclk(eclk), .hold_o(clock_hold)
    );
    // The real CPU-side Minimig bridge; RAM data is garbage until the wait ends.
    minimig_m68k_bridge bridge (
        .blit_nasty(1'b0),
        .clk(clk), .clk7_en(clk7_en), .clk7n_en(clk7n_en), .c1(c1), .c3(c3), .eclk(eclk),
        .vpa(1'b0), .dbr(1'b0), .dbs(1'b0), .xbs(1'b0), .nrdy(1'b0), .bls(), .cck(cck),
        .memory_config(4'd0), ._as(as_n), ._lds(lds_n), ._uds(uds_n), .r_w(rw),
        ._dtack(br_dtack), .rd(br_rd), .hwr(br_hwr), .lwr(br_lwr),
        .address(addr), .address_out(), .data(br_data), .cpudatain(dout), .data_out(),
        .data_in(late_wait ? 16'hDEAD : din), .rd_cyc(),
        ._cpu_reset(1'b1), .cpu_halt(1'b0), .host_cs(1'b0), .host_adr(23'd0), .host_we(1'b0),
        .host_bs(2'b00), .host_wdat(16'h0000), .host_rdat(), .host_ack()
    );
    reg late_write = 0;
    always @(posedge clk) begin
        late_count <= ram_req ? late_count + 1 : 0;
        late_write <= late_wait & (br_hwr | br_lwr);
        if (LATE_DATA && late_write && !(br_hwr | br_lwr))
            $fatal(1, "CPU dropped a write strobe while RAM was still busy");
    end
    always @(posedge clk) begin
        if (!reset_n) begin
            ph1 <= 0; ph2 <= 0;
        end else begin
            ph1 <= c1 & c3;
            ph2 <= ~c1 & ~c3;
        end
    end
    wire fastchip_sel;
    cpu_wrapper #(.A500_ONLY(1), .A500_68020(1)) dut (
        .reset(reset_n), .reset_out(reset_out), .clk(clk), .ph1(ph1), .ph2(ph2), .phase_hold(clock_hold),
        .cpucfg(USE_68020 ? 5'b00011 : 5'b00000), .ntsc(1'b0), .fastramcfg(3'b000), .cachecfg(3'b000),
        .bootrom(1'b0),
        .chip_addr(addr), .chip_dout(cpu_data), .chip_din(dout),
        .chip_as(as_n), .chip_uds(uds_n), .chip_lds(lds_n), .chip_rw(rw),
        .chip_dtack(cpu_dtack), .chip_ipl(3'b111), .chip32_en(1'b0), .chip_dout2(16'h0000),
        .fastchip_dout(16'h0000), .fastchip_sel(fastchip_sel), .fastchip_selack(1'b0), .fastchip_ready(1'b0),
        .ramsel(ramsel), .ramdout(16'h0000), .ramdout2(16'h0000), .ramready(1'b0),
        .toccata_ena(toccata_ena), .a2065_ena(a2065_ena),
        .cdtv_mode(1'b0), .ar_on(1'b0), .cdtv_din(16'h0000), .cdtv_selack(1'b0),
        .cpustate(cpustate), .ramdout_hi(16'h0000), .ramready_l(1'b0)
    );

    // Original test program, not a Kickstart image. SSP=$07FF00, PC=$F80008.
    function [15:0] rom(input [23:0] address);
        case (address)
            24'h000000: rom = 16'h0007;
            24'h000002: rom = 16'hFF00;
            24'h000004: rom = 16'h00F8;
            24'h000006: rom = 16'h0008;
            // MOVE.W #$1234,$000100
            24'hF80008: rom = 16'h33FC;
            24'hF8000A: rom = 16'h1234;
            24'hF8000C: rom = 16'h0000;
            24'hF8000E: rom = 16'h0100;
            // MOVE.W $000100,D0
            24'hF80010: rom = 16'h3039;
            24'hF80012: rom = 16'h0000;
            24'hF80014: rom = 16'h0100;
            // MOVE.W D0,$C00100
            24'hF80016: rom = 16'h33C0;
            24'hF80018: rom = 16'h00C0;
            24'hF8001A: rom = 16'h0100;
            // MOVE.W $C00100,D1
            24'hF8001C: rom = 16'h3239;
            24'hF8001E: rom = 16'h00C0;
            24'hF80020: rom = 16'h0100;
            // MOVE.W $DF4000,D2 (custom-register mirror, not a dedicated RAM port)
            24'hF80022: rom = 16'h3439;
            24'hF80024: rom = 16'h00DF;
            24'hF80026: rom = 16'h4000;
            // MOVE.W $E80000,D3 (no expansion devices)
            24'hF80028: rom = 16'h3639;
            24'hF8002A: rom = 16'h00E8;
            24'hF8002C: rom = 16'h0000;
            // Return D2/D3 through the bus so the test checks CPU data selection.
            24'hF8002E: rom = 16'h33C2;
            24'hF80030: rom = 16'h0000;
            24'hF80032: rom = 16'h0202;
            24'hF80034: rom = 16'h33C3;
            24'hF80036: rom = 16'h0000;
            24'hF80038: rom = 16'h0204;
            // RESET; MOVE.W #$600D,$000200; BRA.S *
            24'hF8003A: rom = 16'h4E70;
            24'hF8003C: rom = 16'h33FC;
            24'hF8003E: rom = 16'h600D;
            24'hF80040: rom = 16'h0000;
            24'hF80042: rom = 16'h0200;
            default: rom = 16'h60FE;
        endcase
    endfunction

    always @(negedge clk) begin
        if (!reset_n || as_n) begin
            dtack_n = 1;
            delay_count = 0;
            bus_seen = 0;
        end else begin
            delay_count = delay_count + 1;
            // Deliberately use variable memory latency; the CPU must wait for DTACK.
            if (delay_count >= (LATE_DATA ? 2 : 5 + completed % 37)) begin
                case ({addr,1'b0})
                    24'h000100: din = chip_ram;
                    24'hC00100: din = slow_ram;
                    24'hDF4000: din = 16'hA55A;
                    24'hE80000: din = 16'hFFFF;
                    default: din = rom({addr,1'b0});
                endcase
                dtack_n = 0;
                if (!bus_seen && (!uds_n || !lds_n)) begin
                    bus_seen = 1;
                    completed = completed + 1;
                    if (rw) begin
                        case ({addr,1'b0})
                            24'h000006: saw_vectors = 1;
                            24'h000100: begin
                                if (din !== 16'h1234) $fatal(1,"Chip RAM read failed");
                                saw_chip = 1;
                            end
                            24'hC00100: begin
                                if (din !== 16'h1234) $fatal(1,"Slow RAM read failed");
                                saw_slow = 1;
                            end
                            24'hDF4000: saw_dd = 1;
                            24'hE80000: begin
                                if (dut.sel_autoconfig || toccata_ena || a2065_ena)
                                    $fatal(1,"Disconnected expansion card advertised to CPU");
                                saw_autoconfig = 1;
                            end
                        endcase
                    end else begin
                        case ({addr,1'b0})
                            24'h000100: chip_ram = dout;
                            24'hC00100: slow_ram = dout;
                            24'h000202: begin
                                if (dout !== 16'hA55A) $fatal(1,"Custom mirror used wrong CPU data source");
                                saw_dd_data = 1;
                            end
                            24'h000204: begin
                                if (dout !== 16'hFFFF) $fatal(1,"Autoconfig used wrong CPU data source");
                                saw_autoconfig_data = 1;
                            end
                            24'h000200: begin
                                if (dout !== 16'h600D || !saw_vectors || !saw_chip ||
                                    !saw_slow || !saw_dd || !saw_autoconfig || !saw_dd_data ||
                                    !saw_autoconfig_data || reset_edges == 0 ||
                                    (STALL_CLOCK && held_cycles == 0))
                                    $fatal(1,"Program did not complete required bus/reset checks");
                                $display("PASS: selected CPU boots, accesses Chip/Slow/custom mirrors, sees no phantom cards and executes RESET");
                                $finish;
                            end
                        endcase
                    end
                end
            end
        end
    end
    always @(posedge clk) begin
        if (memory_wait) held_cycles <= held_cycles + 1;
        if (reset_n && (ramsel !== 1'b0 || fastchip_sel !== 1'b0))
            $fatal(1,"A500 access selected an alternate CPU memory port");
        if (reset_n && dut.use_tg68 !== (USE_68020 != 0))
            $fatal(1,"Wrong CPU selected");
        if (previous_reset_out && !reset_out) reset_edges <= reset_edges + 1;
        previous_reset_out <= reset_out;
    end
    initial begin
        #300;
        reset_clock_n = 1;
        #3000;
        reset_n = 1;
        #500000;
        $fatal(1,"CPU boot timed out: ASn=%b addr=%h ramsel=%b completed=%0d vectors=%b chip=%b slow=%b DD=%b",
               as_n,{addr,1'b0},ramsel,completed,saw_vectors,saw_chip,saw_slow,saw_dd);
    end
endmodule

module cpu_wrapper_stall_boot_tb;
    cpu_wrapper_boot_tb #(.STALL_CLOCK(1)) test();
endmodule

module cpu_wrapper_68020_boot_tb;
    cpu_wrapper_boot_tb #(.STALL_CLOCK(1), .USE_68020(1)) test();
endmodule

module cpu_wrapper_late_data_boot_tb;
    cpu_wrapper_boot_tb #(.STALL_CLOCK(1), .LATE_DATA(1)) test();
endmodule

module cpu_wrapper_68020_late_data_boot_tb;
    cpu_wrapper_boot_tb #(.STALL_CLOCK(1), .USE_68020(1), .LATE_DATA(1)) test();
endmodule
