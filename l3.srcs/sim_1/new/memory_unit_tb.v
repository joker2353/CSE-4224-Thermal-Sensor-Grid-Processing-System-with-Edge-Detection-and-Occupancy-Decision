`timescale 1ns / 1ps

// Standalone test for MemoryUnit; set simulation top to memory_unit_tb in Vivado when using this.
module memory_unit_tb;

    reg        clk;
    reg        rst;
    reg  [7:0] bus_in;
    wire [7:0] mbr_out;
    reg        mar_ld;
    reg        mbr_ld_bus;
    reg        mbr_ld_mem;
    reg        mem_we;

    // mar_out is internal to MemoryUnit (feeds RAM address only); not a port.
    MemoryUnit dut (
        .clk         (clk),
        .rst         (rst),
        .bus_in      (bus_in),
        .mbr_out     (mbr_out),
        .mar_ld      (mar_ld),
        .mbr_ld_bus  (mbr_ld_bus),
        .mbr_ld_mem  (mbr_ld_mem),
        .mem_we      (mem_we)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        rst = 1;
        bus_in = 0;
        mar_ld = 0;
        mbr_ld_bus = 0;
        mbr_ld_mem = 0;
        mem_we = 0;
        #20 rst = 0;

        // Write 0xAB to address 0x10: MAR=0x10, MBR=0xAB, mem_we
        @(negedge clk);
        bus_in = 8'h10;
        mar_ld = 1;
        @(negedge clk);
        mar_ld = 0;
        bus_in = 8'hAB;
        mbr_ld_bus = 1;
        @(negedge clk);
        mbr_ld_bus = 0;
        mem_we = 1;
        @(negedge clk);
        mem_we = 0;

        // Read back: MAR already 0x10; rdata is registered — capture with mbr_ld_mem
        @(negedge clk);
        mbr_ld_mem = 1;
        @(negedge clk);
        mbr_ld_mem = 0;
        if (mbr_out !== 8'hAB)
            $display("FAIL: expected MBR=0xAB got %h", mbr_out);
        else
            $display("PASS: read 0xAB from 0x10");

        #40 $finish;
    end
endmodule
