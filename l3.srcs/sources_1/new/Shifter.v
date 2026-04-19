module Shifter(
    input wire clk,
    input wire [1:0] sel,    
    input wire serial_in,    
    input wire [3:0] data_in,
    output reg [3:0] data_out
);

always @(posedge clk) begin
    case (sel)
        2'b00: data_out <= data_out;                    
        2'b01: data_out <= {serial_in, data_out[3:1]}; 
        2'b10: data_out <= data_in;                     
        2'b11: data_out <= {data_out[2:0], serial_in}; 
    endcase
end

endmodule