`timescale 1ns/1ps

module denise_aga_scroll_tb;
    reg clk = 0;
    reg [8:0] hpos = 0;
    always #5 clk = ~clk;
    denise_bitplanes dut (
        .clk(clk), .hold(1'b0), .clk7_en(1'b0), .reset(1'b0), .c1(1'b0), .c3(1'b0),
        .aga(1'b1), .reg_address_in(8'hff), .data_in(16'b0),
        .chip48(48'b0), .hires(1'b0), .shres(1'b0), .hpos(hpos)
    );

    initial begin
        for (int pos = 0; pos < 64; pos++) begin
            hpos = pos;
            #2;
            if (dut.extra_delay_f12 !== (((-(pos / 4)) & 7) * 16))
                $fatal(1, "32-bit scroll delay incorrect at hpos %0d", pos);
            if (dut.extra_delay_f3 !== (((-(pos / 4)) & 15) * 16))
                $fatal(1, "64-bit scroll delay incorrect at hpos %0d", pos);
        end
        $display("PASS: AGA wide-fetch scroll alignment");
        $finish;
    end
endmodule

module denise_rgb_hold_tb;
    reg clk = 0, reset_n = 0, busy = 0, aga = 1;
    reg [7:0] addr = 8'hff;
    reg [15:0] data = 0;
    wire ce, cen, c1, c3, cck, hold;
    wire [7:0] red, green, blue;
    reg [23:0] reference [0:47];
    integer held = 0;
    always #5 clk = ~clk;
    always @(posedge clk) if (hold) held <= held + 1;
    Amiga_Clk clocker (
        .clk_28(clk), .reset_n(reset_n), .ram_waitrequest_i(busy),
        .ram_valid_i(~busy), .ram_dma_i(1'b1), .clk7_en(ce),
        .clk7n_en(cen), .c1(c1), .c3(c3), .cck(cck), .hold_o(hold)
    );
    denise dut (
        .clk(clk), .hold(hold), .clk7_en(ce), .c1(c1), .c3(c3), .cck(cck),
        .reset(~reset_n), .strhor(1'b0), .reg_address_in(addr),
        .data_in(data), .chip48(48'b0), .blank(1'b0),
        .red(red), .green(green), .blue(blue), .a1k(1'b0),
        .ecs(aga), .aga(aga)
    );
    task write_color(input [7:0] address, input [15:0] value);
        @(negedge clk);
        while (!ce) @(negedge clk);
        addr = address; data = value;
        @(negedge clk);
        addr = 8'hff;
    endtask
    task run(input bit store_reference, input integer wait_length, input integer mode, input bit chipset_aga);
        integer n, hold_start, white, black;
        bit inserted;
        inserted = 0; reset_n = 0; busy = 0; addr = 8'hff; aga = chipset_aga;
        repeat (12) @(negedge clk);
        reset_n = 1;
        write_color(8'hc0, 16'h0000);
        write_color(8'hc1, 16'h0fff);
        if (mode == 0) force dut.bplcon0 = 16'h1000;
        else if (mode == 1) force dut.bplcon0 = 16'h9000;
        else force dut.bplcon0 = 16'h1040;
        force dut.l_bpu = 1;
        force dut.window_ena = 1;
        force dut.sprsel = 0;
        force dut.bplxor = 0;
        if (chipset_aga) force dut.bplm0.fmode = 3;
        else force dut.bplm0.fmode = 0;
        force dut.bplm0.pf1h_del = 0;
        force dut.bplm0.load = 0;
        force dut.bplm0.bplshft1.shifter = 64'hD6A59173C582B64F;
        force dut.bplm0.bplshft1.scroller = 64'hD6A59173C582B64F;
        force dut.bplm0.bplshft1.sh_scroller = 8'h96;
        repeat (2) @(negedge clk);
        release dut.bplm0.bplshft1.shifter;
        release dut.bplm0.bplshft1.scroller;
        release dut.bplm0.bplshft1.sh_scroller;
        n = 0;
        while (n < 48) begin
            @(negedge clk);
            if ((ce || cen) && !hold) begin
                if (store_reference) reference[n] = {red, green, blue};
                else if ({red, green, blue} !== reference[n])
                    $fatal(1, "RGB aga=%0d mode=%0d hold=%0d sample=%0d got=%h expected=%h",
                           chipset_aga, mode, wait_length, n, {red, green, blue}, reference[n]);
                n++;
            end
            if (wait_length != 0 && !inserted && n >= 8 && cen) begin
                inserted = 1; busy = 1;
                wait (hold === 1'b1);
                hold_start = held;
                repeat (wait_length) @(posedge clk);
                @(negedge clk);
                busy = 0;
                if (held - hold_start != wait_length) $fatal(1, "wrong RGB hold length");
            end
        end
        if (wait_length != 0 && !inserted) $fatal(1, "RGB hold not inserted");
        if (store_reference) begin
            white = 0; black = 0;
            for (int i = 0; i < 48; i++)
                if ($isunknown(reference[i])) $fatal(1, "unknown RGB reference");
                else if (reference[i] == 24'hffffff) white++;
                else if (reference[i] == 0) black++;
            if (white == 0 || black == 0) $fatal(1, "RGB reference lacks both colors");
        end
    endtask
    initial begin
        for (int mode = 0; mode < 3; mode++) begin
            run(1, 0, mode, 1); run(0, 0, mode, 1); run(0, 3, mode, 1); run(0, 7, mode, 1);
        end
        for (int mode = 0; mode < 2; mode++) begin
            run(1, 0, mode, 0); run(0, 0, mode, 0); run(0, 3, mode, 0); run(0, 7, mode, 0);
        end
        $display("PASS: Denise RGB pixel sequence across RAM holds");
        $finish;
    end
    initial begin #200000; $fatal(1, "RGB hold test timed out"); end
endmodule

module denise_sprite_hold_tb;
    reg clk = 0, reset_n = 0, busy = 0, superhires = 0;
    wire ce, cen, c1, c3, cck, hold;
    wire [1:0] sprite;
    reg [1:0] reference [0:47];
    integer held = 0;
    always #5 clk = ~clk;
    always @(posedge clk) if (hold) held <= held + 1;
    Amiga_Clk clocker (
        .clk_28(clk), .reset_n(reset_n), .ram_waitrequest_i(busy),
        .ram_valid_i(~busy), .ram_dma_i(1'b1), .clk7_en(ce),
        .clk7n_en(cen), .c1(c1), .c3(c3), .cck(cck), .hold_o(hold)
    );
    denise_sprites_shifter dut (
        .clk(clk), .hold(hold), .clk7_en(ce), .clk7n_en(cen), .reset(~reset_n),
        .aen(1'b0), .address(2'b00), .hpos(9'b0), .aga(1'b1),
        .fmode(16'h000c), .shift(superhires ? 1'b1 : (~c1 ^ c3)), .chip48(48'b0),
        .data_in(16'b0), .sprdata(sprite)
    );
    task run(input bit store_reference, input integer wait_length, input bit shres);
        integer n, hold_start, zeros, ones;
        bit inserted;
        inserted = 0; reset_n = 0; busy = 0; superhires = shres;
        repeat (12) @(negedge clk);
        reset_n = 1;
        force dut.load = 0;
        force dut.hstart_lo = 2;
        force dut.hstart_lo_l = 2;
        force dut.shifta = 64'hD6A59173C582B64F;
        force dut.shiftb = 0;
        force dut.sprdata_r = 8'h96;
        repeat (2) @(negedge clk);
        release dut.shifta; release dut.shiftb; release dut.sprdata_r;
        n = 0;
        while (n < 48) begin
            @(negedge clk);
            if ((ce || cen) && !hold) begin
                if (store_reference) reference[n] = sprite;
                else if (sprite !== reference[n])
                    $fatal(1, "sprite shres=%0d hold=%0d sample=%0d got=%h expected=%h",
                           shres, wait_length, n, sprite, reference[n]);
                n++;
            end
            if (wait_length != 0 && !inserted && n >= 8 && cen) begin
                inserted = 1; busy = 1;
                wait (hold === 1'b1);
                hold_start = held;
                repeat (wait_length) @(posedge clk);
                @(negedge clk);
                busy = 0;
                if (held - hold_start != wait_length) $fatal(1, "wrong sprite hold length");
            end
        end
        if (wait_length != 0 && !inserted) $fatal(1, "sprite hold not inserted");
        if (store_reference) begin
            zeros = 0; ones = 0;
            for (int i = 0; i < 48; i++)
                if ($isunknown(reference[i])) $fatal(1, "unknown sprite reference");
                else if (reference[i] == 0) zeros++;
                else if (reference[i] == 1) ones++;
            if (zeros == 0 || ones == 0) $fatal(1, "sprite reference lacks both values");
        end
    endtask
    initial begin
        run(1, 0, 0); run(0, 0, 0); run(0, 3, 0); run(0, 7, 0);
        run(1, 0, 1); run(0, 0, 1); run(0, 3, 1); run(0, 7, 1);
        $display("PASS: Denise sprite pixel sequence across RAM holds");
        $finish;
    end
    initial begin #200000; $fatal(1, "sprite hold test timed out"); end
endmodule

module denise_color_hold_tb;
    reg clk = 0, hold = 0, ce = 0;
    reg [7:0] addr = 8'hff, csel = 0, hsel = 0;
    reg [11:0] data = 0;
    wire [23:0] color, ham;
    always #5 clk = ~clk;
    denise_colortable clut (
        .clk(clk), .hold(hold), .clk7_en(ce), .reg_address_in(addr),
        .data_in(data), .rdram(1'b0), .select(csel), .bplxor(8'b0),
        .bank(3'b0), .loct(1'b0), .ehb_en(1'b0), .rgb(color)
    );
    denise_hamgenerator hamgen (
        .clk(clk), .hold(hold), .clk7_en(ce), .reg_address_in(addr),
        .data_in(data), .select(hsel), .bplxor(8'b0), .bank(3'b0),
        .loct(1'b0), .ham8(1'b0), .rgb(ham)
    );
    initial begin
        @(negedge clk); addr = 8'hc1; data = 12'hfff; ce = 1;
        @(negedge clk); addr = 8'hff; ce = 0;
        repeat (3) @(negedge clk);
        if (color !== 0 || ham !== 0) $fatal(1, "color/HAM reference is not black");
        csel = 1; hsel = 8'h21; hold = 1;
        repeat (5) begin
            @(negedge clk);
            if (color !== 0) $fatal(1, "palette read advanced during hold");
            if (ham !== 0) $fatal(1, "HAM history advanced during hold");
        end
        hold = 0;
        @(negedge clk);
        if (color !== 24'hffffff || ham !== 24'h110000)
            $fatal(1, "palette/HAM did not resume after hold");
        $display("PASS: Denise palette and HAM pipelines hold and resume");
        $finish;
    end
    initial begin #2000; $fatal(1, "color hold test timed out"); end
endmodule

module denise_aga_sprite_tb;
    reg clk = 0;
    reg [1:0] phase = 0;
    reg aga = 0;
    reg [8:1] address = 8'hff;
    reg [15:0] data = 0;
    always #5 clk = ~clk;
    always @(posedge clk) phase <= phase + 1'b1;
    wire clk7_en = phase == 0;

    denise_sprites dut (
        .clk(clk), .hold(1'b0), .clk7_en(clk7_en), .reset(1'b0), .c1(phase[0]),
        .c3(phase[1]), .aga(aga), .reg_address_in(address), .hpos(9'b0),
        .data_in(data), .chip48(48'b0), .sprena(1'b1), .esprm(4'b0),
        .osprm(4'b0), .spres(2'b00)
    );

    task check_position(input bit is_aga, input int fine, input int expected);
        force dut.sps0.load = 1'b0;
        repeat (12) @(negedge clk);
        aga = is_aga;
        while (!clk7_en) @(negedge clk);
        address = 8'ha1;
        data = fine << 3;
        @(negedge clk);
        address = 8'hff;
        repeat (8) @(negedge clk);
        force dut.sps0.shifta = 64'b0;
        force dut.sps0.datla = 64'h8000000000000000;
        @(negedge clk);
        release dut.sps0.shifta;
        while (!clk7_en) @(negedge clk);
        force dut.sps0.load = 1'b1;
        for (int cycle = 0; cycle <= expected + 4; cycle++) begin
            @(posedge clk);
            #2;
            if (dut.sps0.shifta !== ((cycle >= expected && cycle < expected + 4)
                                     ? 64'h8000000000000000 : 64'b0))
                $fatal(1, "sprite timing aga=%0d fine=%0d cycle=%0d data=%h",
                       is_aga, fine, cycle, dut.sps0.shifta);
            if (cycle == 0) force dut.sps0.load = 1'b0;
        end
        release dut.sps0.datla;
    endtask

    initial begin
        for (int fine = 0; fine < 4; fine++) begin
            check_position(1, fine, fine);
            check_position(0, fine, 0);
        end
        $display("PASS: AGA sprite fine position and pixel width");
        $finish;
    end
endmodule
