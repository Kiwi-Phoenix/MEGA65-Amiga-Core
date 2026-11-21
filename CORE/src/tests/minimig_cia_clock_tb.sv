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
