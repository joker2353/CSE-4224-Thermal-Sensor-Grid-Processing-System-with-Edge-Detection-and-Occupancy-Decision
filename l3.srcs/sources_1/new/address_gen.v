`timescale 1ns / 1ps

module address_gen (
    input wire [7:0] base_addr,
    input wire [2:0] x,           // current pixel column (0..7)
    input wire [2:0] y,           // current pixel row    (0..7)
    // NOTE: win_i is the COLUMN offset (applied to x) and win_j is the ROW offset
    // (applied to y).  This is the opposite of the conventional matrix (i=row, j=col)
    // notation, but matches the control_unit iteration where win_j is the inner
    // (fast) loop and win_i is the outer (slow) loop.
    input wire [1:0] win_i,       // column offset: 0→-1, 1→0, 2→+1  (applied to x)
    input wire [1:0] win_j,       // row    offset: 0→-1, 1→0, 2→+1  (applied to y)
    output wire [7:0] address,
    output wire oob_flag
);

    // Use unsigned 8-bit arithmetic. Negative offsets wrap to 255/254 which are > 7,
    // so a single cur > 7 comparison handles both lower and upper OOB with no signed logic.
    // Example: x=0, win_i=0 → cur_x = 0+0-1 = 255 → OOB.  x=7, win_i=2 → 8 → OOB.
    wire [7:0] cur_x = {5'b00000, x} + {6'b000000, win_i} - 8'd1;  // column
    wire [7:0] cur_y = {5'b00000, y} + {6'b000000, win_j} - 8'd1;  // row

    assign oob_flag = (cur_x > 8'd7) || (cur_y > 8'd7);

    // Offset = cur_y*8 + cur_x; only lower 3 bits of each are valid when in-bounds.
    wire [7:0] offset_addr = {2'b00, cur_y[2:0], cur_x[2:0]};

    assign address = base_addr + offset_addr;

endmodule
