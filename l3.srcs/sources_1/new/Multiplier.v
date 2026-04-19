// Signed 4 x 4 -> 8-bit product via radix-2 Booth (one iteration per clock).
// Aligns with SAP-1 MAC roadmap; can widen to 8 x 8 -> 16 for convolution.
module Multiplier(
    input wire clk,
    input wire reset,
    input wire qm,
    input wire signed [3:0] multiplicand,
    input wire signed [3:0] multiplier,
    output reg signed [7:0] product,
    output reg done
);
    localparam S_IDLE = 2'd0;
    localparam S_LOOP = 2'd1;
    localparam S_DONE = 2'd2;

    reg [1:0] state;
    reg signed [4:0] A;
    reg [3:0] Q;
    reg Qm1;
    reg signed [4:0] M;
    reg [2:0] cnt;

    reg signed [4:0] An;
    reg signed [9:0] sh;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            done <= 1'b0;
            product <= 8'd0;
            A <= 5'sd0;
            Q <= 4'd0;
            Qm1 <= 1'b0;
            M <= 5'sd0;
            cnt <= 3'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    done <= 1'b0;
                    if (qm) begin
                        M <= {multiplicand[3], multiplicand};
                        Q <= multiplier;
                        A <= 5'sd0;
                        Qm1 <= 1'b0;
                        cnt <= 3'd4;
                        state <= S_LOOP;
                    end
                end
                S_LOOP: begin
                    case ({Q[0], Qm1})
                        2'b10: An = A - M;
                        2'b01: An = A + M;
                        default: An = A;
                    endcase
                    sh = $signed({An, Q, Qm1}) >>> 1;
                    A <= sh[9:5];
                    Q <= sh[4:1];
                    Qm1 <= sh[0];
                    if (cnt == 3'd1) begin
                        state <= S_DONE;
                        done <= 1'b1;
                        product <= {sh[8:5], sh[4:1]};
                    end else
                        cnt <= cnt - 3'd1;
                end
                S_DONE: begin
                    if (qm) begin
                        M <= {multiplicand[3], multiplicand};
                        Q <= multiplier;
                        A <= 5'sd0;
                        Qm1 <= 1'b0;
                        cnt <= 3'd4;
                        done <= 1'b0;
                        state <= S_LOOP;
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
