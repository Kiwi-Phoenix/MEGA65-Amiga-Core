`timescale 1ns/1ps
module agnus_dma_owner_tb;
    reg [6:0] requests = 0;
    reg [7:0] audio_destination = 8'h55;
    wire [4:0] owner;
    wire dbr;
    integer mask, channel, expected;
    agnus dut (
        .clk(1'b0), .clk7_en(1'b0), .cck(1'b0), .reset(1'b1),
        .aen(1'b0), .rd(1'b0), .hwr(1'b0), .lwr(1'b0),
        .data_in(16'b0), .address_in(8'b0),
        .audio_dmal(4'b0), .audio_dmas(4'b0),
        .disk_dmal(1'b0), .disk_dmas(1'b0), .bls(1'b0),
        .ntsc(1'b0), .a1k(1'b0), .ecs(1'b0), .aga(1'b0),
        .floppy_speed(1'b0), .dma_owner(owner), .dbr(dbr)
    );
    initial begin
        force dut.dma_dsk = requests[0];
        force dut.dma_ref = requests[1];
        force dut.dma_aud = requests[2];
        force dut.dma_bpl = requests[3];
        force dut.dma_spr = requests[4];
        force dut.dma_cop = requests[5];
        force dut.dma_blt = requests[6];
        force dut.reg_address_aud = audio_destination;
        force dut.bls_cnt = 2'b00;
        for (channel = 0; channel < 4; channel = channel + 1) begin
            audio_destination = (8'haa + channel * 16) >> 1;
            for (mask = 0; mask < 128; mask = mask + 1) begin
                requests = mask;
                if (requests[0]) expected = 2;
                else if (requests[1]) expected = 1;
                else if (requests[2]) expected = (channel << 3) | 3;
                else if (requests[3]) expected = 4;
                else if (requests[4]) expected = 5;
                else if (requests[5]) expected = 6;
                else if (requests[6]) expected = 7;
                else expected = 0;
                #1;
                if (owner !== expected[4:0] || dbr !== (mask != 0))
                    $fatal(1, "Owner mismatch: mask=%h channel=%d owner=%h expected=%h",
                           mask, channel, owner, expected);
            end
        end
        requests = 7'b1000000;
        force dut.bls_cnt = 2'b11;
        #1;
        if (owner !== 0 || dbr !== 0)
            $fatal(1, "Blocked blitter incorrectly classified as selected");
        $display("PASS: Agnus selected-owner priority, four audio channels and blocked blitter");
        $finish;
    end
endmodule
