`timescale 1ns/1ps
module amiga_fdd_wiring_tb;
    reg [3:0] mask = 0;
    reg [3:0] sel_n = 4'b1111;
    reg wprot_n = 0;
    wire wprot;

    paula_floppy dut(
        .phys_mask(mask), .phys_wprot_n(wprot_n), ._sel(sel_n), ._wprot(wprot)
    );

    initial begin
        force dut.disk_writable = 4'b1111;
        sel_n = 4'b1101;
        #10;
        if (wprot !== 1'b1) $fatal(1, "simulated unit must use simulated writable status");
        mask = 4'b0010;
        #10;
        if (wprot !== 1'b0) $fatal(1, "physical write-protect did not reach selected df1");
        wprot_n = 1;
        #10;
        if (wprot !== 1'b1) $fatal(1, "physical writable status did not reach selected df1");
        wprot_n = 0;
        sel_n = 4'b1110;
        #10;
        if (wprot !== 1'b1) $fatal(1, "physical status affected another selected unit");
        mask = 4'b0001;
        #10;
        if (wprot !== 1'b0) $fatal(1, "physical write-protect did not reach selected df0");
        sel_n = 4'b1011;
        mask = 4'b0100;
        #10;
        if (wprot !== 1'b0) $fatal(1, "physical write-protect did not reach selected df2");
        sel_n = 4'b1111;
        #10;
        if (wprot !== 1'b1) $fatal(1, "deselected drive asserted write-protect");
        $display("PASS: physical and simulated write-protect selection");
        $finish;
    end
endmodule
