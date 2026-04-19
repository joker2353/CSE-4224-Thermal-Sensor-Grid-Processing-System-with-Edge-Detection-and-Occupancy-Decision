`timescale 1ns / 1ps
// 8N1 UART Receiver — 115200 baud at 100 MHz (868 clocks/bit).
// Samples the centre of each bit; double-flop synchronises the input pin.
module uart_rx #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD     = 115_200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg  [7:0] data,
    output reg        valid   // 1-cycle pulse when data is ready
);
    localparam CLKS_PER_BIT  = CLK_FREQ / BAUD;        // 868
    localparam HALF_BIT      = CLKS_PER_BIT / 2;       // 434

    localparam S_IDLE  = 2'd0;
    localparam S_START = 2'd1;
    localparam S_DATA  = 2'd2;
    localparam S_STOP  = 2'd3;

    // Double-flop synchroniser for RX pin
    reg rx1, rx2;
    always @(posedge clk) begin rx1 <= rx; rx2 <= rx1; end

    reg [1:0]  state;
    reg [9:0]  cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shift;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state   <= S_IDLE;
            cnt     <= 10'd0;
            bit_idx <= 3'd0;
            shift   <= 8'd0;
            data    <= 8'd0;
            valid   <= 1'b0;
        end else begin
            valid <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (!rx2) begin          // falling edge = start bit
                        cnt   <= 10'd1;
                        state <= S_START;
                    end
                end

                S_START: begin               // wait to centre of start bit
                    if (cnt == HALF_BIT[9:0]) begin
                        if (!rx2) begin      // start bit confirmed
                            cnt     <= 10'd1;
                            bit_idx <= 3'd0;
                            state   <= S_DATA;
                        end else
                            state   <= S_IDLE; // glitch — abort
                    end else
                        cnt <= cnt + 10'd1;
                end

                S_DATA: begin
                    if (cnt == CLKS_PER_BIT[9:0]) begin
                        cnt                 <= 10'd1;
                        shift[bit_idx]      <= rx2; // LSB first
                        if (bit_idx == 3'd7)
                            state   <= S_STOP;
                        else
                            bit_idx <= bit_idx + 3'd1;
                    end else
                        cnt <= cnt + 10'd1;
                end

                S_STOP: begin
                    if (cnt == CLKS_PER_BIT[9:0]) begin
                        cnt   <= 10'd0;
                        if (rx2) begin       // valid stop bit (high)
                            data  <= shift;
                            valid <= 1'b1;
                        end
                        state <= S_IDLE;
                    end else
                        cnt <= cnt + 10'd1;
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
