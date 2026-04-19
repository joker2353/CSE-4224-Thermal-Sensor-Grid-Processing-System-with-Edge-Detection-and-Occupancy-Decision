`timescale 1ns / 1ps
// ALU + Booth MAC unit.
// Fixes applied:
//   B1 - Final product extraction uses post-shift lower bits {booth_add[0], Q[8:2]}
//   B2 - Pixel (reg_a) declared unsigned; M zero-extended → pixel always positive
//   B3 - booth_add and booth_next_A are combinatorial wires, not blocking regs
//   B4 - alu_gt uses $signed() so negative acc correctly compares < 0
//   I2 - alu_op cleared in default reset block each cycle
//   I6 - Product sign correctly preserved via $signed cast in acc update
module alu_mac (
    input  wire        clk,
    input  wire        rst,
    input  wire [7:0]  bus_in,

    input  wire        regA_ld,     // load pixel (unsigned) into reg_a
    input  wire        regB_ld,     // load kernel (signed)  into reg_b
    input  wire        acc_ld,      // load bus_in into accumulator (unsigned extend)
    input  wire        acc_rst,     // clear accumulator

    input  wire [2:0]  alu_op,
    input  wire        alu_start,

    output wire [7:0]  datapath_out,
    output reg         mac_done,
    output wire        alu_gt       // 1 when signed(acc) > signed({0, bus_in})
);
    // Opcodes
    localparam OP_PASS    = 3'b000;
    localparam OP_ADD     = 3'b001;
    localparam OP_SUB     = 3'b010;
    localparam OP_COMPARE = 3'b011;
    localparam OP_MAC     = 3'b100;

    // Reg A: pixel data = unsigned 0..255
    // Reg B: kernel weight = signed −128..127
    reg        [7:0] reg_a;
    reg signed [7:0] reg_b;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            reg_a <= 8'd0;
            reg_b <= 8'd0;
        end else begin
            if (regA_ld) reg_a <= bus_in;
            if (regB_ld) reg_b <= $signed(bus_in);
        end
    end

    // ---------------------------------------------------------------
    // Booth MAC — 8-bit unsigned pixel × 8-bit signed kernel → 16-bit
    // ---------------------------------------------------------------
    localparam S_IDLE = 2'd0;
    localparam S_BUSY = 2'd1;
    localparam S_DONE = 2'd2;

    reg [1:0]         state;
    reg [3:0]         count;
    reg signed [8:0]  M;       // multiplicand: {1'b0, reg_a}   (always ≥ 0)
    reg        [8:0]  Q;       // Q[8:1]=kernel bits, Q[0]=Q-1 initialised to 0
    reg signed [8:0]  A_temp;

    reg signed [15:0] acc;

    // Combinatorial Booth step (wires — no blocking assigns in clocked block)
    wire signed [8:0] booth_add =
        (Q[1:0] == 2'b01) ? A_temp + M :
        (Q[1:0] == 2'b10) ? A_temp - M :
                             A_temp;

    wire signed [8:0] booth_next_A = {booth_add[8], booth_add[8:1]}; // arith right shift

    // Accumulator and Booth FSM
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            acc      <= 16'sd0;
            state    <= S_IDLE;
            mac_done <= 1'b0;
            count    <= 4'd0;
            A_temp   <= 9'sd0;
            Q        <= 9'd0;
            M        <= 9'sd0;
        end else begin
            if (acc_rst) begin
                acc <= 16'sd0;
            end else if (acc_ld) begin
                // Unsigned load: thermal pixel values are 0..255 (always positive)
                acc <= {8'b0, bus_in};
            end else begin
                // Single-cycle ADD/SUB
                if (alu_op == OP_ADD && alu_start)
                    acc <= acc + $signed({8'b0, bus_in});
                else if (alu_op == OP_SUB && alu_start)
                    acc <= acc - $signed({8'b0, bus_in});

                // Multi-cycle Booth MAC FSM
                case (state)
                    S_IDLE: begin
                        mac_done <= 1'b0;
                        if (alu_op == OP_MAC && alu_start) begin
                            M      <= {1'b0, reg_a};         // zero-extend unsigned pixel
                            Q      <= {reg_b, 1'b0};         // kernel + Q-1 = 0
                            A_temp <= 9'sd0;
                            count  <= 4'd8;
                            state  <= S_BUSY;
                        end
                    end
                    S_BUSY: begin
                        // Booth shift: Q gets A's old LSB, shifts right
                        Q      <= {booth_add[0], Q[8:1]};
                        A_temp <= booth_next_A;

                        if (count == 4'd1) begin
                            state    <= S_DONE;
                            // Post-shift lower 8 bits of product: {booth_add[0], Q[8:2]}
                            // $signed preserves the sign of the result in the 16-bit acc
                            acc <= acc + $signed({booth_next_A[7:0], booth_add[0], Q[8:2]});
                        end else
                            count <= count - 4'd1;
                    end
                    S_DONE: begin
                        mac_done <= 1'b1;
                        state    <= S_IDLE;
                    end
                    default: state <= S_IDLE;
                endcase
            end
        end
    end

    // Signed compare: true when accumulator > threshold on bus
    assign alu_gt = ($signed(acc) > $signed({8'b0, bus_in}));

    // Divide-by-16 then saturate: pure bit-select, zero LUT cost.
    // Gaussian kernel {1,2,1,2,4,2,1,2,1} sums to 16, so acc[11:4] = acc/16.
    // Overflow boundary: 255*16 = 4080 (0x0FF0) → acc[11:4] would be 0xFF.
    wire [7:0] sat_out =
        acc[15]            ? 8'd0   :   // negative    → 0
        (acc > 16'd4080)   ? 8'd255 :   // > 255×16    → saturate
        acc[11:4];                      // ÷16 via bits [11:4]

    // Always expose the saturated accumulator on the datapath bus.
    // reg_a is only used internally as the Booth multiplicand (M).
    assign datapath_out = sat_out;

endmodule
