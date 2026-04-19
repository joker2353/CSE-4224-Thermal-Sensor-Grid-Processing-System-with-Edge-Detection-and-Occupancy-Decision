`timescale 1ns / 1ps

module datapath_bus (
    input wire [2:0] bus_sel,
    input wire [7:0] mbr_out,
    input wire [7:0] pc_out,
    input wire [7:0] ptr_out,
    input wire [7:0] alu_mac_out,
    input wire [7:0] addr_gen_out,
    input wire [7:0] imm_out,
    output reg [7:0] bus_out
);

    localparam BUS_DEFAULT    = 3'b000;
    localparam BUS_MBR        = 3'b001;
    localparam BUS_PC         = 3'b010;
    localparam BUS_PTR        = 3'b011;
    localparam BUS_ALU_MAC    = 3'b100;
    localparam BUS_ADDR_GEN   = 3'b101;
    localparam BUS_IMM        = 3'b110;

    always @(*) begin
        case (bus_sel)
            BUS_MBR:      bus_out = mbr_out;
            BUS_PC:       bus_out = pc_out;
            BUS_PTR:      bus_out = ptr_out;
            BUS_ALU_MAC:  bus_out = alu_mac_out;
            BUS_ADDR_GEN: bus_out = addr_gen_out;
            BUS_IMM:      bus_out = imm_out;
            default:      bus_out = 8'd0;
        endcase
    end

endmodule
