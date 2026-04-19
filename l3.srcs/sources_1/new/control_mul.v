// Legacy combinatorial cell from old unsigned datapath; unused by Booth Multiplier.
// Kept as a real module so Vivado does not file it under "Non-module Files".
module control_mul (
    input  wire Pz,
    input  wire qm,
    input  wire Q1,
    output wire L
);
    assign L = Pz & qm & Q1;
endmodule
