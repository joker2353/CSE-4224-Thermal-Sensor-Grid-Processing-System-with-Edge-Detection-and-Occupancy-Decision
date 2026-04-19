`timescale 1ns / 1ps
// G1 fix: added hotspot_x_out and hotspot_y_out.
// When hotspot_ld fires and the new value is a true maximum, both the value
// and the current (x,y) scan coordinates are latched together.
module registers (
    input  wire        clk,
    input  wire        rst,
    input  wire [7:0]  bus_in,

    // PC
    input  wire        pc_ld,
    input  wire        pc_inc,
    output reg  [7:0]  pc_out,

    // IR
    input  wire        ir_ld,
    output reg  [7:0]  ir_out,

    // PTR — base address pointer
    input  wire        ptr_ld,
    input  wire        ptr_inc,
    output reg  [7:0]  ptr_out,

    // Scan coordinates (3-bit, 0..7)
    input  wire        x_ld,
    input  wire        x_inc,
    input  wire        x_rst,
    output reg  [2:0]  x_out,

    input  wire        y_ld,
    input  wire        y_inc,
    input  wire        y_rst,
    output reg  [2:0]  y_out,

    // Edge count
    input  wire        edge_inc,
    input  wire        edge_rst,
    output reg  [7:0]  edge_out,

    // Hotspot: value + coordinates latched together
    input  wire        hotspot_ld,
    input  wire        hotspot_rst,
    output reg  [7:0]  hotspot_out,
    output reg  [2:0]  hotspot_x_out,
    output reg  [2:0]  hotspot_y_out
);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pc_out        <= 8'd0;
            ir_out        <= 8'd0;
            ptr_out       <= 8'd0;
            x_out         <= 3'd0;
            y_out         <= 3'd0;
            edge_out      <= 8'd0;
            hotspot_out   <= 8'd0;
            hotspot_x_out <= 3'd0;
            hotspot_y_out <= 3'd0;
        end else begin
            // PC
            if      (pc_ld)  pc_out <= bus_in;
            else if (pc_inc) pc_out <= pc_out + 8'd1;

            // IR
            if (ir_ld) ir_out <= bus_in;

            // PTR
            if      (ptr_ld)  ptr_out <= bus_in;
            else if (ptr_inc) ptr_out <= ptr_out + 8'd1;

            // X coordinate
            if      (x_rst) x_out <= 3'd0;
            else if (x_ld)  x_out <= bus_in[2:0];
            else if (x_inc) x_out <= x_out + 3'd1;

            // Y coordinate
            if      (y_rst) y_out <= 3'd0;
            else if (y_ld)  y_out <= bus_in[2:0];
            else if (y_inc) y_out <= y_out + 3'd1;

            // Edge count
            if      (edge_rst) edge_out <= 8'd0;
            else if (edge_inc) edge_out <= edge_out + 8'd1;

            // Hotspot max — capture value AND current scan position together
            if (hotspot_rst) begin
                hotspot_out   <= 8'd0;
                hotspot_x_out <= 3'd0;
                hotspot_y_out <= 3'd0;
            end else if (hotspot_ld) begin
                if (bus_in > hotspot_out) begin
                    hotspot_out   <= bus_in;
                    hotspot_x_out <= x_out;   // save scan x at time of new max
                    hotspot_y_out <= y_out;   // save scan y at time of new max
                end
            end
        end
    end

endmodule
