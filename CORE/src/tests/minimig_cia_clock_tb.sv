`timescale 1ns/1ps
module minimig_cia_clock_tb;
    reg clk = 0;
    reg [9:0] eclk = 0;
    always #5 clk = ~clk;
    minimig_m65A dut(.clk(clk), .eclk(eclk));

    initial begin
        eclk = 10'b0000000001;
        #2;
        if (dut.CIAA_inst.eclk !== 1'b0 || dut.CIAB_inst.eclk !== 1'b0)
            $fatal(1, "CIA clocks incorrectly follow E-clock phase 0");
        eclk = 10'b0100000000;
        #2;
        if (dut.CIAA_inst.eclk !== 1'b1 || dut.CIAB_inst.eclk !== 1'b1)
            $fatal(1, "CIA clocks do not follow E-clock phase 8");
        $display("PASS: both Minimig CIA clocks follow E-clock phase 8");
        $finish;
    end
endmodule

module minimig_denise_hold_wiring_tb;
    reg hold = 0;
    minimig_m65A dut(.phase_hold(hold));
    initial begin
        #10;
        if (dut.DENISE_inst.hold !== 0) $fatal(1, "Denise hold is not deasserted");
        hold = 1;
        #10;
        if (dut.DENISE_inst.hold !== 1) $fatal(1, "Denise hold is not connected");
        $display("PASS: Minimig RAM hold reaches Denise");
        $finish;
    end
endmodule

module minimig_blitter_priority_tb;
    reg clk = 0;
    reg as_n = 1;
    reg read_cycle = 0;
    reg nasty = 0;
    reg [23:1] address = 0;
    wire dtack_n;
    always #5 clk = ~clk;
    minimig_m68k_bridge dut (
        .clk(clk), .clk7_en(1'b1), .clk7n_en(1'b1), .c1(1'b0), .c3(1'b0),
        .eclk(10'b0), .vpa(1'b0), .dbr(1'b0), .dbs(1'b0), .xbs(1'b0),
        .nrdy(1'b0), .cck(1'b1), .memory_config(4'b0), .blit_nasty(nasty),
        ._as(as_n), ._lds(1'b0), ._uds(1'b0), .r_w(read_cycle), ._dtack(dtack_n),
        .address(address), .cpudatain(16'b0), .data_in(16'b0),
        ._cpu_reset(1'b1), .cpu_halt(1'b0), .host_cs(1'b0),
        .host_adr(23'b0), .host_we(1'b0), .host_bs(2'b0), .host_wdat(16'b0)
    );
    task check_cycle(input [23:0] byte_address, input bit is_read, input bit blocked);
        @(negedge clk);
        as_n = 1;
        address = byte_address[23:1];
        read_cycle = is_read;
        nasty = 1;
        repeat (3) @(negedge clk);
        as_n = 0;
        repeat (3) @(negedge clk);
        if (dtack_n !== blocked)
            $fatal(1, "blitter priority: address=%h read=%0d dtack_n=%b",
                   byte_address, is_read, dtack_n);
        if (blocked) begin
            nasty = 0;
            repeat (2) @(negedge clk);
            if (dtack_n !== 0) $fatal(1, "blitter write did not resume");
        end
    endtask
    initial begin
        check_cycle(24'hdff040, 0, 1);
        check_cycle(24'hdff074, 0, 1);
        check_cycle(24'hdff040, 1, 0);
        check_cycle(24'hdff076, 0, 0);
        check_cycle(24'hc00040, 0, 0);
        $display("PASS: priority blit register write hold and release");
        $finish;
    end
endmodule

module minimig_blitter_priority_wiring_tb;
    reg clk = 0;
    always #5 clk = ~clk;
    minimig_m65A dut(.clk(clk));
    initial begin
        force dut.AGNUS_inst.agnus_sim_inst.dmacon = 13'h640;
        force dut.AGNUS_inst.agnus_sim_inst.bl1.busy = 0;
        force dut.AGNUS_inst.agnus_sim_inst.bl1.blt_state = 5'b00001;
        #10;
        if (dut.M68K_BRIDGE_inst.m68k_bridge.blit_nasty !== 1)
            $fatal(1, "active priority blit did not reach CPU bridge");
        force dut.AGNUS_inst.agnus_sim_inst.bl1.blt_state = 5'b11111;
        #10;
        if (dut.M68K_BRIDGE_inst.m68k_bridge.blit_nasty !== 0)
            $fatal(1, "frozen blit incorrectly holds CPU bridge");
        force dut.AGNUS_inst.agnus_sim_inst.bl1.blt_state = 5'b00001;
        force dut.AGNUS_inst.agnus_sim_inst.dmacon = 13'h240;
        #10;
        if (dut.M68K_BRIDGE_inst.m68k_bridge.blit_nasty !== 0)
            $fatal(1, "non-priority blit incorrectly holds CPU bridge");
        force dut.AGNUS_inst.agnus_sim_inst.dmacon = 13'h440;
        #10;
        if (dut.M68K_BRIDGE_inst.m68k_bridge.blit_nasty !== 0)
            $fatal(1, "disabled blit incorrectly holds CPU bridge");
        $display("PASS: priority blit wiring and qualification");
        $finish;
    end
endmodule

module minimig_aga_blitter_flush_tb;
    reg clk = 0;
    reg aga = 0;
    wire dbr;
    always #5 clk = ~clk;
    agnus dut (
        .clk(clk), .clk7_en(1'b0), .cck(1'b0), .reset(1'b0),
        .aen(1'b0), .rd(1'b0), .hwr(1'b0), .lwr(1'b0),
        .data_in(16'b0), .address_in(8'hff), .dbr(dbr),
        .audio_dmal(4'b0), .audio_dmas(4'b0), .disk_dmal(1'b0),
        .disk_dmas(1'b0), .bls(1'b0), .ntsc(1'b0), .a1k(1'b0),
        .ecs(1'b1), .aga(aga), .floppy_speed(1'b0)
    );
    initial begin
        force dut.dma_ref = 0;
        force dut.dma_dsk = 0;
        force dut.dma_aud = 0;
        force dut.dma_spr = 0;
        force dut.dma_bpl = 0;
        force dut.dma_cop = 0;
        force dut.req_blt = 1;
        force dut.dmacon = 13'h240;
        force dut.bls_cnt = 3;
        force dut.bl1.blt_state = 5'b00100;
        #2;
        if (dbr !== 0 || dut.ena_blt !== 0)
            $fatal(1, "OCS/ECS must preserve blitter slowdown");
        aga = 1;
        #2;
        if (dbr !== 1 || dut.ack_blt !== 1 || dut.ena_blt !== 1)
            $fatal(1, "AGA final D write lost its blitter slot");
        force dut.bl1.blt_state = 5'b01100;
        #2;
        if (dbr !== 1 || dut.ack_blt !== 1 || dut.ena_blt !== 1)
            $fatal(1, "AGA blitter flush lost its pipeline slot");
        force dut.dma_bpl = 1;
        #2;
        if (dut.ack_blt !== 0 || dut.ena_blt !== 0)
            $fatal(1, "AGA flush displaced higher-priority bitplane DMA");
        force dut.dma_bpl = 0;
        force dut.bl1.blt_state = 5'b00000;
        #2;
        if (dbr !== 0 || dut.ena_blt !== 0)
            $fatal(1, "AGA non-flush blits must respect slowdown");
        $display("PASS: AGA blitter final-write arbitration");
        $finish;
    end
endmodule

module minimig_aga_fetch_tb;
    reg clk = 0;
    reg [1:0] phase = 0;
    always #5 clk = ~clk;
    always @(posedge clk) phase <= phase + 1'b1;
    wire clk7_en = phase == 0;
    reg reset = 1;
    reg [5:0] chipset = 6'h10;
    reg [8:1] address = 8'hff;
    reg [15:0] data = 0;
    reg dma = 0;
    wire [1:0] fetch_words;
    minimig_m65A dut (
        .clk(clk), .clk7_en(clk7_en), .c1(phase[0]), .c3(phase[1]),
        .cpu_reset_in_n(~reset), .ram_fetch_words(fetch_words),
        .chip48(48'h56789abcdef0), .ramdata_in(data)
    );

    task write_custom(input [8:1] regaddr, input [15:0] value);
        @(negedge clk);
        while (!clk7_en) @(negedge clk);
        address = regaddr;
        data = value;
        @(negedge clk);
        address = 8'hff;
        repeat (6) @(negedge clk);
    endtask

    task check_fetch(input [8:1] regaddr, input bit owner, input [1:0] expected);
        address = regaddr;
        dma = owner;
        #1;
        if (fetch_words !== expected)
            $fatal(1, "DMA width at register %h: got %d expected %d",
                   regaddr, fetch_words, expected);
    endtask

    function [1:0] extra_words(input [1:0] mode);
        return mode == 0 ? 0 : mode == 3 ? 3 : 1;
    endfunction

    initial begin
        // Drive below the language boundary; XSim cannot force VHDL-connected ports.
        force dut.SYSTEM_CONTROL_inst.rst_cnt = 3'b111;
        force dut.USERIO_inst.userio_inst.chipset_config = chipset;
        force dut.AGNUS_inst.agnus_sim_inst.reg_address = address;
        force dut.AGNUS_inst.agnus_sim_inst.dbr = dma;
        force dut.AGNUS_inst.agnus_sim_inst.dbwe = 1'b0;
        force dut.M68K_BRIDGE_inst.m68k_bridge.lr_w = 1'b0;
        force dut.M68K_BRIDGE_inst.m68k_bridge.halt = 1'b0;
        force dut.M68K_BRIDGE_inst.m68k_bridge.cpudatain_r = data;
        force dut.RAM_BRIDGE_inst.minimig_sram_bridge_sim_inst.enable = 1'b1;
        repeat (12) @(negedge clk);
        reset = 0;
        for (int mode = 0; mode < 16; mode++) begin
            dma = 0;
            write_custom(8'hfe, mode);
            for (int plane = 0; plane < 8; plane++)
                check_fetch(8'h88 + plane, 1, extra_words(mode[1:0]));
            for (int sprite = 0; sprite < 8; sprite++) begin
                check_fetch(8'ha0 + 4 * sprite, 1, 0);
                check_fetch(8'ha1 + 4 * sprite, 1, 0);
                check_fetch(8'ha2 + 4 * sprite, 1, extra_words(mode[3:2]));
                check_fetch(8'ha3 + 4 * sprite, 1, extra_words(mode[3:2]));
            end
            check_fetch(8'h88, 0, 0);
            check_fetch(8'ha2, 0, 0);
            check_fetch(8'h04, 1, 0);
            check_fetch(8'hd0, 1, 0);
            check_fetch(8'h10, 1, 0);
            chipset = 6'h08;
            check_fetch(8'h88, 1, 0);
            check_fetch(8'ha2, 1, 0);
            chipset = 6'h10;
            dma = 0;
            write_custom(8'h88, 16'h1234);
            case (mode[1:0])
                0: if (dut.DENISE_inst.bplm0.bpl1dat !== 64'h1234000000000000)
                       $fatal(1, "Denise FMODE 0 packing failed");
                3: if (dut.DENISE_inst.bplm0.bpl1dat !== 64'h123456789abcdef0)
                       $fatal(1, "Denise FMODE 3 packing failed");
                default: if (dut.DENISE_inst.bplm0.bpl1dat !== 64'h1234567800000000)
                       $fatal(1, "Denise FMODE 1/2 packing failed");
            endcase
        end
        dma = 1;
        write_custom(8'hfe, 16'h000f);
        check_fetch(8'h88, 1, 3);
        check_fetch(8'ha2, 1, 3);
        reset = 1;
        repeat (8) @(negedge clk);
        reset = 0;
        check_fetch(8'h88, 1, 0);
        check_fetch(8'ha2, 1, 0);
        $display("PASS: AGA FMODE decode, DMA ownership, OCS/ECS exclusion, reset and real Denise packing");
        $finish;
    end
    initial begin
        #100000;
        $fatal(1, "AGA fetch decoder test timed out");
    end
endmodule
