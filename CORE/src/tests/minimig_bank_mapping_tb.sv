`timescale 1ns/1ps
module minimig_bank_mapping_tb;
    reg clk = 0;
    always #5 clk = ~clk;
    reg [23:1] cpu_address = 0;
    reg [20:1] dma_address = 0;
    reg [3:0] config_bits = 0;
    reg dma = 0, overlay = 0, hdc_ena = 0;
    wire [23:1] bus_address;
    wire [3:0] chip;
    wire [2:0] slow;
    wire kick, kick1mb, kickmirror;
    wire sel_reg, sel_ide, sel_gayle, sel_rtc;
    wire [7:0] bank;
    wire [22:1] ram_address;
    wire oe_n;

    gary decode (
        .clk(clk), .reset(1'b1), .cpu_address_in(cpu_address), .dma_address_in(dma_address),
        .cpu_data_out(16'd0), .custom_data_out(16'd0), .ram_data_out(16'd0),
        .a1k(1'b0), .bootrom(1'b0), .cpu_rd(1'b1), .cpu_hwr(1'b0), .cpu_lwr(1'b0),
        .cpu_hlt(1'b0), .ovl(overlay), .dbr(dma), .dbwe(1'b0), .memory_config(config_bits),
        .ecs(1'b0), .hdc_ena(hdc_ena), .toccata_ena(1'b0), .toccata_base(8'd0),
        .ram_address_out(bus_address), .sel_chip(chip), .sel_slow(slow),
        .sel_kick(kick), .sel_kick1mb(kick1mb), .sel_kick256kmirror(kickmirror),
        .sel_reg(sel_reg), .sel_ide(sel_ide), .sel_gayle(sel_gayle), .sel_rtc(sel_rtc)
    );
    minimig_bankmapper mapper (
        .chip0(chip[0]), .chip1(chip[1]), .chip2(chip[2]), .chip3(chip[3]),
        .slow0(slow[0]), .slow1(slow[1]), .slow2(slow[2]),
        .kick(kick), .kick1mb(kick1mb), .kick256kmirror(kickmirror), .cart(1'b0),
        .memory_config(config_bits[1:0]), .bank(bank)
    );
    minimig_sram_bridge bridge (
        .clk(clk), .c1(1'b0), .c3(1'b0), .bank(bank), .address_in(bus_address),
        .data_in(16'd0), .rd(1'b1), .hwr(1'b0), .lwr(1'b0),
        .address(ram_address), ._oe(oe_n), .ramdata_in(16'd0)
    );

    task check_address(input [23:0] expected, input active);
        #2;
        if ({ram_address,1'b0} !== expected[22:0] || oe_n !== !active)
            $fatal(1,"Bank map mismatch: cfg=%h CPU=%h DMA=%b address=%h expected=%h OE=%b",
                   config_bits,{cpu_address,1'b0},dma,{ram_address,1'b0},expected,oe_n);
    endtask

    task check_decode(input [23:0] address, input expected_reg,
                      input expected_ide, input expected_gayle, input expected_rtc);
        cpu_address = address >> 1;
        #2;
        if ({sel_reg, sel_ide, sel_gayle, sel_rtc} !==
            {expected_reg, expected_ide, expected_gayle, expected_rtc})
            $fatal(1, "Gary decode mismatch: addr=%h slow=%b hdc=%b got=%b",
                   address, config_bits[3:2], hdc_ena,
                   {sel_reg, sel_ide, sel_gayle, sel_rtc});
    endtask

    integer size, block_index, mapped_block, ss, hdc;
    initial begin
        #20;
        // Check real CPU and DMA mirroring at the ends of every 512 KB Chip bank.
        for (size = 0; size < 4; size = size + 1) begin
            config_bits = size;
            for (block_index = 0; block_index < 4; block_index = block_index + 1) begin
                case (size)
                    0: mapped_block = 0;
                    1: mapped_block = block_index % 2;
                    2: mapped_block = block_index == 3 ? 0 : block_index;
                    3: mapped_block = block_index;
                endcase
                cpu_address = (block_index * 'h80000) >> 1;
                dma = 0;
                check_address(mapped_block * 'h80000, 1);
                cpu_address = (block_index * 'h80000 + 'h7FFFE) >> 1;
                check_address(mapped_block * 'h80000 + 'h7FFFE, 1);
                dma_address = (block_index * 'h80000) >> 1;
                dma = 1;
                check_address(mapped_block * 'h80000, 1);
                dma_address = (block_index * 'h80000 + 'h7FFFE) >> 1;
                check_address(mapped_block * 'h80000 + 'h7FFFE, 1);
            end
        end
        dma = 0;
        // SS=00/01/10/11 exposes zero/one/two/three Slow banks.
        for (ss = 0; ss < 4; ss = ss + 1) begin
            config_bits = (ss << 2) | 3;
            for (block_index = 0; block_index < 3; block_index = block_index + 1) begin
                cpu_address = ('hC00000 + block_index * 'h80000) >> 1;
                check_address('h400000 + block_index * 'h80000, block_index < ss);
                cpu_address = ('hC00000 + block_index * 'h80000 + 'h7FFFE) >> 1;
                check_address('h400000 + block_index * 'h80000 + 'h7FFFE, block_index < ss);
            end
        end
        cpu_address = 0;
        overlay = 1;
        check_address('h780000, 1);
        overlay = 0;
        cpu_address = 'hF80000 >> 1;
        check_address('h780000, 1);
        cpu_address = 'hFFFFFE >> 1;
        check_address('h7FFFFE, 1);
        for (ss = 0; ss < 4; ss = ss + 1) begin
            config_bits = (ss << 2) | 3;
            for (hdc = 0; hdc < 2; hdc = hdc + 1) begin
                hdc_ena = hdc;
                for (block_index = 0; block_index < 3; block_index = block_index + 1) begin
                    check_decode('hC00080 + block_index * 'h80000, block_index >= ss, 0, 0, 0);
                    check_decode('hC7FFFE + block_index * 'h80000, block_index >= ss, 0, 0, 0);
                end
                check_decode('hD80080, 0, 0, 0, 0);
                check_decode('hDA0080, 0, hdc, 0, 0);
                check_decode('hDB0080, 0, 0, 0, 0);
                check_decode('hDC0080, 0, 0, 0, 1);
                check_decode('hDD0080, 0, 0, 0, 0);
                check_decode('hDE0080, 0, 0, 0, 0);
                check_decode('hDE1080, 0, 0, hdc, 0);
                check_decode('hDE2080, 0, 0, 0, 0);
                check_decode('hDF0080, 1, 0, 0, 0);
            end
        end
        $display("PASS: real Gary/bankmapper/SRAM bridge covers 2 MB Chip, 1.5 MB Slow, smaller configurations and ROM overlay");
        $finish;
    end
endmodule
