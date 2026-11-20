`timescale 1ns/1ps
module splash_cpu_tb;
    reg clk = 0;
    always #17.621 clk = ~clk;
    reg reset_n = 0, reset_clock_n = 0, ph1 = 0, ph2 = 0;
    wire c1, c3, clk7_en, clk7n_en, cck;
    wire [9:0] eclk;
    wire [23:1] addr;
    wire [15:0] dout;
    reg [15:0] din = 0;
    wire as_n, uds_n, lds_n, rw, reset_out, ramsel;
    reg dtack_n = 1, bus_seen = 0, overlay = 1;
    wire toccata_ena, a2065_ena;
    wire [1:0] cpustate;
    reg [15:0] rom [0:262143];
    integer copied = 0;

    Amiga_Clk timing (
        .clk_28(clk), .reset_n(reset_clock_n),
        .ram_waitrequest_i(1'b0), .ram_valid_i(1'b1), .ram_dma_i(1'b0),
        .clk7_en(clk7_en), .clk7n_en(clk7n_en), .c1(c1), .c3(c3),
        .cck(cck), .eclk(eclk)
    );
    always @(posedge clk) begin
        if (!reset_n) begin ph1 <= 0; ph2 <= 0; end
        else begin ph1 <= c1 & c3; ph2 <= ~c1 & ~c3; end
    end
    cpu_wrapper #(.A500_ONLY(1)) dut (
        .reset(reset_n), .reset_out(reset_out), .clk(clk), .ph1(ph1), .ph2(ph2), .phase_hold(1'b0),
        .cpucfg(5'b0), .ntsc(1'b0), .fastramcfg(3'b0), .cachecfg(3'b0),
        .bootrom(1'b0), .chip_addr(addr), .chip_dout(din), .chip_din(dout),
        .chip_as(as_n), .chip_uds(uds_n), .chip_lds(lds_n), .chip_rw(rw),
        .chip_dtack(dtack_n), .chip_ipl(3'b111), .chip32_en(1'b0),
        .chip_dout2(16'b0), .fastchip_dout(16'b0), .fastchip_selack(1'b0),
        .fastchip_ready(1'b0), .ramsel(ramsel), .ramdout(16'b0),
        .ramdout2(16'b0), .ramready(1'b0), .toccata_ena(toccata_ena),
        .a2065_ena(a2065_ena), .cdtv_mode(1'b0), .ar_on(1'b0),
        .cdtv_din(16'b0), .cdtv_selack(1'b0), .cpustate(cpustate),
        .ramdout_hi(16'b0), .ramready_l(1'b0)
    );

    always @(negedge clk) begin
        if (!reset_n || as_n) begin
            dtack_n = 1;
            bus_seen = 0;
        end else begin
            dtack_n = 0;
            if (overlay && addr[23:3] == 0) din = rom[addr[18:1]];
            else if (addr[23:19] == 5'b11111) din = rom[addr[18:1]];
            else din = 0;
            if (!bus_seen && (!uds_n || !lds_n)) begin
                bus_seen = 1;
                if (!rw && {addr,1'b0} == 24'hBFE000) overlay = 0;
                if (!rw && {addr,1'b0} >= 24'h010000 && {addr,1'b0} < 24'h01CC00) begin
                    if (overlay || dout !== rom[512 + copied])
                        $fatal(1, "Splash copy mismatch at word %0d, got %h expected %h",
                               copied, dout, rom[512 + copied]);
                    copied = copied + 1;
                    if (copied % 4096 == 0) $display("Copied %0d words", copied);
                end
                if (!rw && {addr,1'b0} == 24'hDFF096 && dout == 16'h8380) begin
                    if (copied != 26112) $fatal(1, "Expected 26112 copied words, got %0d", copied);
                    $display("PASS: splash reset, overlay, bitmap copy and DMA enable");
                    $finish;
                end
            end
        end
    end
    initial begin
        $readmemh("splash.mem", rom);
        #300; reset_clock_n = 1;
        #3000; reset_n = 1;
        #80000000;
        $fatal(1, "Splash CPU timed out, copied %0d words", copied);
    end
endmodule
