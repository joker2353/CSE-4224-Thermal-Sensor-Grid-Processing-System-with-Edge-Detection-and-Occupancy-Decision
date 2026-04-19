// SAP-1-style memory subsystem: MAR + MBR + 256x8 RAM.
//
// Memory map (thermal pipeline — enforced by control_unit FSM):
//   0x00        program instructions (opcodes A0/B0/C0/D0/E0)
//   0x10–0x4F   raw input buffer (64 bytes loaded by UART)
//   0x50–0x58   3×3 kernel weights (9 bytes)
//   0x60–0x9F   convolution output buffer (64 bytes, 8×8 row-major)
//   0xA0        Thot threshold
//   0xA1        Edge-count threshold N
//
// Micro-operations (assert for one cycle unless noted):
//   mar_ld        — MAR <= bus_in
//   mbr_ld_bus    — MBR <= bus_in
//   mbr_ld_mem    — MBR <= RAM[MAR]  (read data registered this clock from addr=MAR)
//   mem_we        — RAM[MAR] <= MBR  (write)
//
// Typical read sequence: load MAR, wait one cycle if MAR changed, then mbr_ld_mem.
// Typical write sequence: load MAR, load MBR from bus (or ALU), then mem_we.
module MemoryUnit (
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] bus_in,
    output wire [7:0] mbr_out,
    input  wire       mar_ld,
    input  wire       mbr_ld_bus,
    input  wire       mbr_ld_mem,
    input  wire       mem_we
);
    wire [7:0] ram_rdata;
    wire [7:0] mar_out;   // internal only — feeds RAM address and is not exposed

    MarReg8 u_mar (
        .clk(clk),
        .rst(rst),
        .ld (mar_ld),
        .d  (bus_in),
        .q  (mar_out)
    );

    MbrReg8 u_mbr (
        .clk    (clk),
        .rst    (rst),
        .ld_bus (mbr_ld_bus),
        .ld_mem (mbr_ld_mem),
        .bus_in (bus_in),
        .mem_in (ram_rdata),
        .q      (mbr_out)
    );

    Ram256x8 u_ram (
        .clk   (clk),
        .we    (mem_we),
        .addr  (mar_out),
        .wdata (mbr_out),
        .rdata (ram_rdata)
    );
endmodule
