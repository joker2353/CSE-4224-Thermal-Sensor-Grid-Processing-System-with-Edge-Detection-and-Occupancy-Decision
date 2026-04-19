module mul(
    input clk,
    input reset,
    input T1,      
    input T2,       
    input T3,       
    input [3:0] B_in,
    input [3:0] Q_in,
    output [3:0] A_out,
    output [3:0] Q_out,
    output [3:0] B_out,
    input [3:0] k,  
    output Q1,     
    output Pz       
);
    wire [3:0] sum;
    wire Cout;
    reg [3:0] P;

    assign Q1 = Q_out[0]; 
    assign Pz = (P == 4'b0); 


    CLA_Adder Adder(
        .A(A_out),
        .B(B_out),
        .Cin(1'b0),
        .Sum(sum),
        .Cout(Cout)
    ); 


    Shifter A_reg(
        .clk(clk),
        .sel({(T1 | (T2 & Q1)), T3}), 
        .serial_in(1'b0),
        .data_in(T1 ? 4'b0000 : sum), 
        .data_out(A_out)
    );


    Shifter B_reg(
        .clk(clk),
        .sel({T1, 1'b0}), 
        .serial_in(1'b0),
        .data_in(B_in),
        .data_out(B_out)
    );


    Shifter Q_reg(
        .clk(clk),
        .sel({T1, T3}), 
        .serial_in(A_out[0]), 
        .data_in(Q_in),
        .data_out(Q_out)
    );


    always @(posedge clk or posedge reset) begin
        if (reset)
            P <= 4'b0000; 
        else if (T1)
            P <= k; 
        else if (T2)
            P <= P - 1'b1;
    end
endmodule