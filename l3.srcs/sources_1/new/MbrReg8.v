// Memory Buffer Register — staging between the system data path and RAM.
module MbrReg8 (
    input  wire       clk,
    input  wire       rst,
    input  wire       ld_bus,
    input  wire       ld_mem,
    input  wire [7:0] bus_in,
    input  wire [7:0] mem_in,
    output reg  [7:0] q
);
    always @(posedge clk or posedge rst) begin
        if (rst)
            q <= 8'd0;
        else if (ld_bus)
            q <= bus_in;
        else if (ld_mem)
            q <= mem_in;
    end
endmodule
