`timescale 1ns / 1ps
// ============================================================
// Top-Level: SAP-1 Thermal Processing System
// Target: Basys3 (xc7a35ticpg236-1L)
//
// 7-Segment layout (left → right):
//   AN3 : Hotspot X coordinate (0-7)
//   AN2 : Hotspot Y coordinate (0-7)
//   AN1 : Hotspot temperature — upper nibble
//   AN0 : Hotspot temperature — lower nibble
// ============================================================
module top (
    input  wire        clk,         // 100 MHz board clock
    input  wire        reset,       // Center button (active high)
    input  wire        uart_rxd,    // USB-UART bridge RX → FPGA (pin B18 = UART_TXD_IN)

    // 7-Segment Display
    output wire [6:0]  seg,         // Active-low segments CA-CG (Basys3 common-anode digit drivers)
    output reg  [3:0]  an,          // Digit anodes (active low)
    output wire        dp,          // Decimal point (always off)

    // Status outputs
    output wire        done_led,    // LD15 — lit when processing complete (see below)
    output wire        occ_buzzer   // JA1  — occupancy detected
);

    // Basys3 LEDs are active-low: driving 0 lights the LED. FSM uses sys_led=1 for "done".
    wire processing_done;
    assign done_led = ~processing_done;

    assign dp = 1'b1;

    // ---------------------------------------------------------------
    // UART receiver
    // ---------------------------------------------------------------
    wire        uart_valid;
    wire [7:0]  uart_data;

    uart_rx #(
        .CLK_FREQ(100_000_000),
        .BAUD    (115_200)
    ) u_uart (
        .clk  (clk),
        .rst  (reset),
        .rx   (uart_rxd),
        .data (uart_data),
        .valid(uart_valid)
    );

    // ---------------------------------------------------------------
    // System bus
    // ---------------------------------------------------------------
    wire [7:0]  sys_bus;
    wire [2:0]  bus_sel;
    wire [7:0]  imm_out;

    // ---------------------------------------------------------------
    // Register file
    // ---------------------------------------------------------------
    wire [7:0]  pc_out, ir_out, ptr_out;
    wire [2:0]  x_out, y_out;
    wire [7:0]  edge_out, hotspot_out;
    wire [2:0]  hotspot_x_out, hotspot_y_out;  // NEW
    wire        pc_ld, pc_inc, ir_ld, ptr_ld, ptr_inc;
    wire        x_ld, x_inc, x_rst, y_ld, y_inc, y_rst;
    wire        edge_inc, edge_rst, hotspot_ld, hotspot_rst;

    registers u_regs (
        .clk          (clk),
        .rst          (reset),
        .bus_in       (sys_bus),
        .pc_ld        (pc_ld),     .pc_inc       (pc_inc),    .pc_out(pc_out),
        .ir_ld        (ir_ld),                                .ir_out(ir_out),
        .ptr_ld       (ptr_ld),    .ptr_inc      (ptr_inc),   .ptr_out(ptr_out),
        .x_ld         (x_ld),     .x_inc        (x_inc),     .x_rst(x_rst),    .x_out(x_out),
        .y_ld         (y_ld),     .y_inc        (y_inc),     .y_rst(y_rst),    .y_out(y_out),
        .edge_inc     (edge_inc),  .edge_rst     (edge_rst),  .edge_out(edge_out),
        .hotspot_ld   (hotspot_ld),.hotspot_rst  (hotspot_rst),
        .hotspot_out  (hotspot_out),
        .hotspot_x_out(hotspot_x_out),
        .hotspot_y_out(hotspot_y_out)
    );

    // ---------------------------------------------------------------
    // Memory unit
    // ---------------------------------------------------------------
    wire        mar_ld, mbr_ld_bus, mbr_ld_mem, mem_we;
    wire [7:0]  mbr_out;

    MemoryUnit u_mem (
        .clk       (clk),    .rst      (reset),
        .bus_in    (sys_bus),
        .mbr_out   (mbr_out),
        .mar_ld    (mar_ld),  .mbr_ld_bus(mbr_ld_bus),
        .mbr_ld_mem(mbr_ld_mem), .mem_we(mem_we)
    );

    // ---------------------------------------------------------------
    // Address generator (sliding window)
    // ---------------------------------------------------------------
    wire [1:0]  win_i, win_j;
    wire [7:0]  addr_gen_out;
    wire        oob_flag;

    address_gen u_addr_gen (
        .base_addr(ptr_out),
        .x        (x_out),   .y   (y_out),
        .win_i    (win_i),   .win_j(win_j),
        .address  (addr_gen_out),
        .oob_flag (oob_flag)
    );

    // ---------------------------------------------------------------
    // ALU & MAC
    // ---------------------------------------------------------------
    wire        regA_ld, regB_ld, acc_ld, acc_rst, alu_start;
    wire [2:0]  alu_op;
    wire [7:0]  alu_mac_out;
    wire        mac_done, alu_gt;

    alu_mac u_alu_mac (
        .clk         (clk),   .rst       (reset),
        .bus_in      (sys_bus),
        .regA_ld     (regA_ld), .regB_ld (regB_ld),
        .acc_ld      (acc_ld),  .acc_rst (acc_rst),
        .alu_op      (alu_op),  .alu_start(alu_start),
        .datapath_out(alu_mac_out),
        .mac_done    (mac_done), .alu_gt  (alu_gt)
    );

    // ---------------------------------------------------------------
    // Datapath bus mux
    // ---------------------------------------------------------------
    datapath_bus u_bus (
        .bus_sel    (bus_sel),
        .mbr_out    (mbr_out),      .pc_out     (pc_out),
        .ptr_out    (ptr_out),      .alu_mac_out(alu_mac_out),
        .addr_gen_out(addr_gen_out),.imm_out    (imm_out),
        .bus_out    (sys_bus)
    );

    // ---------------------------------------------------------------
    // Control unit
    // ---------------------------------------------------------------
    control_unit u_control (
        .clk         (clk),   .rst        (reset),
        // Status
        .ir_in       (ir_out),  .x_in       (x_out),    .y_in     (y_out),
        .oob_flag    (oob_flag),.mac_done   (mac_done),
        .alu_gt      (alu_gt),  .edge_out   (edge_out),  .hotspot_out(hotspot_out),
        .mbr_in      (mbr_out), // for caching Thot/N
        // UART
        .uart_data   (uart_data), .uart_valid(uart_valid),
        // Datapath
        .bus_sel     (bus_sel), .imm_out    (imm_out),
        // Memory
        .mar_ld      (mar_ld),  .mbr_ld_bus (mbr_ld_bus),
        .mbr_ld_mem  (mbr_ld_mem), .mem_we  (mem_we),
        // Registers
        .pc_ld       (pc_ld),   .pc_inc     (pc_inc),   .ir_ld    (ir_ld),
        .ptr_ld      (ptr_ld),  .ptr_inc    (ptr_inc),
        .x_ld        (x_ld),    .x_inc      (x_inc),    .x_rst    (x_rst),
        .y_ld        (y_ld),    .y_inc      (y_inc),    .y_rst    (y_rst),
        .edge_inc    (edge_inc),.edge_rst   (edge_rst),
        .hotspot_ld  (hotspot_ld), .hotspot_rst(hotspot_rst),
        // ALU/MAC
        .regA_ld     (regA_ld), .regB_ld    (regB_ld),
        .acc_ld      (acc_ld),  .acc_rst    (acc_rst),
        .alu_op      (alu_op),  .alu_start  (alu_start),
        // Address Gen
        .win_i       (win_i),   .win_j      (win_j),
        // System output
        .sys_led     (processing_done),.sys_buzzer  (occ_buzzer), .sys_done()
    );

    // ---------------------------------------------------------------
    // 4-Digit Time-Multiplexed 7-Segment Display
    // 100 MHz / 2^18 ≈ 381 Hz per digit — smooth to the eye
    //
    //  AN3 (leftmost) : Hotspot X coordinate  (0-7)
    //  AN2            : Hotspot Y coordinate  (0-7)
    //  AN1            : Hotspot temperature upper nibble
    //  AN0 (rightmost): Hotspot temperature lower nibble
    // ---------------------------------------------------------------
    reg [17:0] refresh_ctr;
    always @(posedge clk or posedge reset) begin
        if (reset) refresh_ctr <= 18'd0;
        else       refresh_ctr <= refresh_ctr + 18'd1;
    end

    wire [1:0] digit_phase = refresh_ctr[17:16];

    reg [3:0] digit_sel;
    always @(*) begin
        case (digit_phase)
            2'd0: begin an = 4'b1110; digit_sel = hotspot_out[3:0];           end // AN0: temp LSN
            2'd1: begin an = 4'b1101; digit_sel = hotspot_out[7:4];           end // AN1: temp MSN
            2'd2: begin an = 4'b1011; digit_sel = {1'b0, hotspot_y_out};      end // AN2: Y coord
            2'd3: begin an = 4'b0111; digit_sel = {1'b0, hotspot_x_out};      end // AN3: X coord
            default: begin an = 4'b1111; digit_sel = 4'd0; end
        endcase
    end

    // SevenSegDisplay: seg_enc[6]=A … seg_enc[0]=G (A = MSB in each 7-bit pattern).
    // basys3.xdc maps FPGA seg[0]→pin CA (segment A) … seg[6]→CG (G); permute to match.
    wire [6:0] seg_enc;
    SevenSegDisplay u_seg (
        .digit(digit_sel),
        .seg  (seg_enc)
    );
    assign seg = { seg_enc[0], seg_enc[1], seg_enc[2], seg_enc[3],
                   seg_enc[4], seg_enc[5], seg_enc[6] };

endmodule
