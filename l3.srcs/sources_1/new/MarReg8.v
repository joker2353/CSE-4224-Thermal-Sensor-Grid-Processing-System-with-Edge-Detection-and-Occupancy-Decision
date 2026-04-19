// Memory Address Register — holds the byte address presented to RAM.
module MarReg8 (
    input  wire       clk,
    input  wire       rst,
    input  wire       ld,
    input  wire [7:0] d,
    output reg  [7:0] q
);
    always @(posedge clk or posedge rst) begin
        if (rst)
            q <= 8'd0;
        else if (ld)
            q <= d;
    end
endmodule
