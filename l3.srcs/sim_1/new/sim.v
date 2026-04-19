`timescale 1ns / 1ps
// Legacy note: this file was originally a multiplier testbench (multiplier_tb)
// targeting an older version of top.v that had ports start/sw_*/seg_digit*/product_out.
// Those ports no longer exist in the current SAP-1 thermal design.
// The module has been updated to match the current top.v port list.
// For full system testing use tb_system.v instead.

module sim;

    reg        clk;
    reg        reset;
    reg        uart_rxd;
    wire [6:0] seg;
    wire [3:0] an;
    wire       dp;
    wire       done_led;
    wire       occ_buzzer;

    top uut (
        .clk       (clk),
        .reset     (reset),
        .uart_rxd  (uart_rxd),
        .seg       (seg),
        .an        (an),
        .dp        (dp),
        .done_led  (done_led),
        .occ_buzzer(occ_buzzer)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        uart_rxd = 1'b1;
        reset    = 1'b1;
        #40;
        reset = 1'b0;

        // Placeholder: wait and observe reset behaviour.
        // For functional stimulus refer to tb_system.v which drives UART
        // and pre-loads RAM with a thermal scenario.
        #200;
        $display("sim: basic reset/release check complete (no UART stimulus).");
        $finish;
    end

endmodule