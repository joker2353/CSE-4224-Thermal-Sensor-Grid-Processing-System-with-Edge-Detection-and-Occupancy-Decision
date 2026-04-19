module control_top (
    input clk,      
    input reset,  
    input Pz,       
    input qm,      
    output [3:0] T  
);
    
    wire Q1, Q2;    
    wire [3:0] J_inputs, K_inputs;

    JK ff1 (
        .J(J_inputs[0]),
        .K(K_inputs[0]),
        .clk(clk),
        .reset(reset),
        .Q(Q1)
    );
    
    JK ff2 (
        .J(J_inputs[1]),
        .K(K_inputs[1]),
        .clk(clk),
        .reset(reset),
        .Q(Q2)
    );


    decoder dec (
        .in({Q2, Q1}),
        .out(T)
    );

 
    assign J_inputs[0] = (qm & T[0]) | T[2];   
    assign K_inputs[0] = 1'b1;                 
    
    assign J_inputs[1] = T[1] ;  
    assign K_inputs[1] = (T[3] & Pz);  

endmodule