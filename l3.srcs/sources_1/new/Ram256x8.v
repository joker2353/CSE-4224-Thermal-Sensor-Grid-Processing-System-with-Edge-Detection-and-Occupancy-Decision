// 256 x 8 synchronous single-port RAM (inferred block RAM on Xilinx when possible).
//
// thermal_ram_init.mem — one 8-bit hex value per line (256 lines = addresses 0..255).
// Preloads program (0x00..), Gaussian kernel (0x50..0x58), Thot/N (0xA0..0xA1) like tb_system.
// Add thermal_ram_init.mem to your Vivado project (same Sources hierarchy as this file) so
// synthesis and simulation can find it.
module Ram256x8 (
    input  wire       clk,
    input  wire       we,
    input  wire [7:0] addr,
    input  wire [7:0] wdata,
    output reg  [7:0] rdata
);
    reg [7:0] mem [0:255];

    initial
        $readmemh("thermal_ram_init.mem", mem);

    always @(posedge clk) begin
        if (we)
            mem[addr] <= wdata;
        rdata <= mem[addr];
    end
endmodule
