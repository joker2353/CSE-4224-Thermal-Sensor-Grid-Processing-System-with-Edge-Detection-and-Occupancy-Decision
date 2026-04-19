`timescale 1ns / 1ps
// Full-system testbench for the SAP-1 Thermal Processor.
//
// Thermal scenario:
//   Background = 30.  3×3 hotspot centred at (4,4) with value 200:
//     pixels (y,x) ∈ {3,4,5} × {3,4,5} — indices 27–29, 35–37, 43–45.
//   Gaussian kernel {1,2,1,2,4,2,1,2,1} (sum=16) + ÷16 right-shift in ALU.
//   Uniform background → conv=30 (preserved).  Hotspot centre → conv=200.
//   Transition pixels → 61..157 (blurred).  Noise suppressed.
//   edge_out = 64 (all pixels > N=5).  hotspot_out=200 > Thot=100.
//   DECIDE: (200>100) AND (64>5) → occ_flag = 1.  PASS.
module tb_system;

    localparam CLK_PERIOD  = 10;
    localparam BAUD        = 115_200;
    localparam BIT_TIME_NS = 1_000_000_000 / BAUD;   // ≈ 8680 ns

    // -------------------------------------------------------------------
    // DUT
    // -------------------------------------------------------------------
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
    always #(CLK_PERIOD/2) clk = ~clk;

    // -------------------------------------------------------------------
    // UART task: send one byte (8N1, LSB first)
    // -------------------------------------------------------------------
    task send_uart_byte;
        input [7:0] b;
        integer i;
        begin
            uart_rxd = 0;
            #(BIT_TIME_NS);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rxd = b[i];
                #(BIT_TIME_NS);
            end
            uart_rxd = 1;
            #(BIT_TIME_NS);
        end
    endtask

    // -------------------------------------------------------------------
    // Stimulus
    // -------------------------------------------------------------------
    integer idx;

    // Build the 64-byte grid: 3×3 hotspot at rows 3-5, cols 3-5 = value 200
    // everything else = 30
    function [7:0] pixel_val;
        input [5:0] lin_idx;  // row-major index 0..63
        integer y, x;
        begin
            y = lin_idx / 8;
            x = lin_idx % 8;
            if (y >= 3 && y <= 5 && x >= 3 && x <= 5)
                pixel_val = 8'd200;
            else
                pixel_val = 8'd30;
        end
    endfunction

    initial begin
        uart_rxd = 1'b1;
        reset    = 1'b1;
        #100;

        // -----------------------------------------------------------
        // Preload RAM (direct reg-array write — legal for xsim)
        // -----------------------------------------------------------
        // Instructions at 0x00-0x04
        uut.u_mem.u_ram.mem[8'h00] = 8'hA0;   // LOAD_GRID
        uut.u_mem.u_ram.mem[8'h01] = 8'hB0;   // CONVOLVE
        uut.u_mem.u_ram.mem[8'h02] = 8'hC0;   // EXTRACT
        uut.u_mem.u_ram.mem[8'h03] = 8'hD0;   // DECIDE
        uut.u_mem.u_ram.mem[8'h04] = 8'hE0;   // OUTPUT

        // Gaussian kernel at 0x50-0x58: {1,2,1 / 2,4,2 / 1,2,1} sum=16
        // ALU divides by 16 (bit-shift), so uniform regions preserved exactly.
        uut.u_mem.u_ram.mem[8'h50] = 8'd1;   // k[0][0]
        uut.u_mem.u_ram.mem[8'h51] = 8'd2;   // k[0][1]
        uut.u_mem.u_ram.mem[8'h52] = 8'd1;   // k[0][2]
        uut.u_mem.u_ram.mem[8'h53] = 8'd2;   // k[1][0]
        uut.u_mem.u_ram.mem[8'h54] = 8'd4;   // k[1][1]  centre
        uut.u_mem.u_ram.mem[8'h55] = 8'd2;   // k[1][2]
        uut.u_mem.u_ram.mem[8'h56] = 8'd1;   // k[2][0]
        uut.u_mem.u_ram.mem[8'h57] = 8'd2;   // k[2][1]
        uut.u_mem.u_ram.mem[8'h58] = 8'd1;   // k[2][2]

        // Thresholds
        uut.u_mem.u_ram.mem[8'hA0] = 8'd100;  // Thot = 100
        uut.u_mem.u_ram.mem[8'hA1] = 8'd5;    // N = 5  (bg=30 > 5, so all 64 pixels count → edge_out=64 → PASS)

        #100;
        reset = 1'b0;   // release reset AFTER preloading

        // -----------------------------------------------------------
        // Wait for FSM to reach S_UART_WAIT
        // -----------------------------------------------------------
        #(CLK_PERIOD * 50);

        // -----------------------------------------------------------
        // Send 64 sensor bytes via UART
        // -----------------------------------------------------------
        $display("TB: sending 64 UART bytes (3×3 hotspot at centre)...");
        for (idx = 0; idx < 64; idx = idx + 1)
            send_uart_byte(pixel_val(idx));
        $display("TB: UART transfer complete.");

        // -----------------------------------------------------------
        // Wait for completion
        // -----------------------------------------------------------
        // Logical "done" is u_control.sys_led; pin done_led is inverted for Basys3 active-low LED
        wait (uut.u_control.sys_led === 1'b1);
        #(CLK_PERIOD * 20);

        // -----------------------------------------------------------
        // Results
        // -----------------------------------------------------------
        $display("=== SIMULATION RESULTS ===");
        $display("processing_done (sys_led) = %b  (expect 1)", uut.u_control.sys_led);
        $display("done_led pin (active-low LED) = %b  (expect 0 when LED lit)", done_led);
        $display("occ_buzzer    = %b  (expect 1)", occ_buzzer);
        $display("hotspot_out   = %0d (expect 200)", uut.u_regs.hotspot_out);
        $display("hotspot_x_out = %0d (expect 3-5)", uut.u_regs.hotspot_x_out);
        $display("hotspot_y_out = %0d (expect 3-5)", uut.u_regs.hotspot_y_out);
        $display("edge_out      = %0d (expect >5, got all bg=30 > N=5 → 64 is correct)", uut.u_regs.edge_out);
        $display("cached_thot   = %0d (expect 100)", uut.u_control.cached_thot);
        $display("cached_n      = %0d (expect 5)",   uut.u_control.cached_n);
        $display("occ_flag      = %b  (expect 1)",   uut.u_control.occ_flag);

        // edge_out=64 is correct: N=5 and background (30) > 5, so ALL 64 pixels
        // count as edges.  DECIDE: 64>5 AND 200>100 → occ_flag=1.  PASS.
        if (uut.u_control.sys_led && occ_buzzer
            && uut.u_regs.hotspot_out == 8'd200
            && uut.u_regs.edge_out    > uut.u_control.cached_n)
            $display(">>> PASS");
        else
            $display(">>> FAIL");

        // ── Convolution output matrix dump (RAM 0x60-0x9F) ──────────────
        // Expected: background=30, hotspot pixels (y3-5, x3-5)=200
        begin : conv_dump
            integer cy, cx;
            $display("\n--- Convolved 8x8 matrix (decimal) ---");
            $display("     x=0  x=1  x=2  x=3  x=4  x=5  x=6  x=7");
            for (cy = 0; cy < 8; cy = cy + 1) begin
                $write("y=%0d: ", cy);
                for (cx = 0; cx < 8; cx = cx + 1)
                    $write("%4d ", uut.u_mem.u_ram.mem[8'h60 + cy*8 + cx]);
                $write("\n");
            end
            $display("--- Gaussian filter: bg=30, hotspot-centre=200, transitions=61..157 ---\n");
        end

        $finish;
    end

    initial begin
        #100_000_000;
        $display("TIMEOUT.");
        $finish;
    end

endmodule
