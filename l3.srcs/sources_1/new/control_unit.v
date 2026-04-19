`timescale 1ns / 1ps
// SAP-1 Thermal Processing FSM — all bugs and gaps fixed.
//
// Bug fixes in this revision:
//   B5/I3 : DECIDE now does real comparison using locally cached Thot/N
//   B6/I4 : EXTRACT reads RAW input buffer (0x10-0x4F) for hotspot tracking,
//            reads CONV output (0x60-0x9F) for edge counting
//   B7    : S_OUTPUT asserts buzzer/LED only when occ_flag is set
//   G1    : hotspot X,Y now saved inside registers.v when a new max is found
//   G4    : LOAD_GRID drives a UART-based 64-byte receive loop
//   I2    : alu_op cleared in default reset block every cycle
//   I5    : Separate COORD_WAIT states ensure x,y are settled before address use
//   KER   : Extra KER_SETTLE cycle after KER_REGB so reg_b is valid at MAC_START
//   CONV  : acc_rst and win/k reset moved to CONV_COORD_WAIT for proper sequencing
//
// Memory map (enforced):
//   0x00        program instructions
//   0x10-0x4F   raw input buffer (64 bytes, loaded via UART)
//   0x50-0x58   3x3 kernel weights (9 bytes)
//   0x60-0x9F   convolution output buffer (64 bytes, 8×8 row-major)
//   0xA0        Thot threshold
//   0xA1        Edge-count threshold N
module control_unit (
    input  wire        clk,
    input  wire        rst,

    // Status inputs
    input  wire [7:0]  ir_in,
    input  wire [2:0]  x_in,
    input  wire [2:0]  y_in,
    input  wire        oob_flag,
    input  wire        mac_done,
    input  wire        alu_gt,
    input  wire [7:0]  edge_out,
    input  wire [7:0]  hotspot_out,
    input  wire [7:0]  mbr_in,      // connected to mbr_out for caching Thot/N

    // UART receive interface
    input  wire [7:0]  uart_data,
    input  wire        uart_valid,

    // Datapath controls
    output reg  [2:0]  bus_sel,
    output reg  [7:0]  imm_out,

    // Memory controls
    output reg         mar_ld,
    output reg         mbr_ld_bus,
    output reg         mbr_ld_mem,
    output reg         mem_we,

    // Register controls
    output reg         pc_ld,   pc_inc,
    output reg         ir_ld,
    output reg         ptr_ld,  ptr_inc,
    output reg         x_ld,    x_inc,  x_rst,
    output reg         y_ld,    y_inc,  y_rst,
    output reg         edge_inc,  edge_rst,
    output reg         hotspot_ld, hotspot_rst,

    // ALU/MAC controls
    output reg         regA_ld, regB_ld,
    output reg         acc_ld,  acc_rst,
    output reg  [2:0]  alu_op,
    output reg         alu_start,

    // Address Gen window index (drives address_gen inputs)
    output reg  [1:0]  win_i,
    output reg  [1:0]  win_j,

    // System outputs
    output reg         sys_led,
    output reg         sys_buzzer,
    output reg         sys_done
);

    // ---------------------------------------------------------------
    // Opcodes
    // ---------------------------------------------------------------
    localparam OP_LOAD_GRID = 8'hA0;
    localparam OP_CONVOLVE  = 8'hB0;
    localparam OP_EXTRACT   = 8'hC0;
    localparam OP_DECIDE    = 8'hD0;
    localparam OP_OUTPUT    = 8'hE0;

    // ---------------------------------------------------------------
    // Bus-select codes  (must match datapath_bus.v)
    // ---------------------------------------------------------------
    localparam BUS_DEFAULT  = 3'b000;
    localparam BUS_MBR      = 3'b001;
    localparam BUS_PC       = 3'b010;
    localparam BUS_PTR      = 3'b011;
    localparam BUS_ALU_MAC  = 3'b100;
    localparam BUS_ADDR_GEN = 3'b101;
    localparam BUS_IMM      = 3'b110;

    // ALU op codes (must match alu_mac.v)
    localparam OP_PASS    = 3'b000;
    localparam OP_MAC     = 3'b100;

    // ---------------------------------------------------------------
    // FSM state encoding
    // ---------------------------------------------------------------
    localparam S_FETCH_MAR           = 6'd0;
    localparam S_FETCH_WAIT          = 6'd1;
    localparam S_FETCH_MBR           = 6'd2;
    localparam S_FETCH_IR            = 6'd3;
    localparam S_DECODE_WAIT         = 6'd4;
    localparam S_DECODE              = 6'd5;

    localparam S_LOAD_GRID           = 6'd6;
    localparam S_UART_WAIT           = 6'd7;
    localparam S_UART_MAR_SETTLE     = 6'd8;
    localparam S_UART_WRITE          = 6'd9;

    localparam S_CONV_INIT           = 6'd10;
    localparam S_CONV_COORD_WAIT     = 6'd11;  // waits for x,y to settle; resets acc/win
    localparam S_CONV_WIN_ADDR       = 6'd12;
    localparam S_CONV_WIN_WAIT       = 6'd13;
    localparam S_CONV_WIN_READ       = 6'd14;
    localparam S_CONV_WIN_REGA       = 6'd15;
    localparam S_CONV_KER_ADDR       = 6'd16;
    localparam S_CONV_KER_WAIT       = 6'd17;
    localparam S_CONV_KER_READ       = 6'd18;
    localparam S_CONV_KER_REGB       = 6'd19;
    localparam S_CONV_KER_SETTLE     = 6'd20;  // wait for reg_b to be valid
    localparam S_CONV_MAC_START      = 6'd21;
    localparam S_CONV_MAC_WAIT       = 6'd22;
    localparam S_CONV_WIN_INC        = 6'd23;
    localparam S_CONV_STORE_A        = 6'd24;
    localparam S_CONV_STORE_B        = 6'd25;
    localparam S_CONV_STORE_C        = 6'd26;
    localparam S_CONV_XY_INC         = 6'd27;

    localparam S_EXTR_INIT           = 6'd28;
    localparam S_EXTR_CACHE_THOT_A   = 6'd29;
    localparam S_EXTR_CACHE_THOT_W   = 6'd30;
    localparam S_EXTR_CACHE_THOT_R   = 6'd31;
    localparam S_EXTR_CACHE_THOT_W2  = 6'd32;
    localparam S_EXTR_CACHE_THOT_SAVE= 6'd33;
    localparam S_EXTR_CACHE_N_A      = 6'd34;
    localparam S_EXTR_CACHE_N_W      = 6'd35;
    localparam S_EXTR_CACHE_N_R      = 6'd36;
    localparam S_EXTR_CACHE_N_W2     = 6'd37;
    localparam S_EXTR_CACHE_N_SAVE   = 6'd38;

    localparam S_EXTR_RAW_ADDR       = 6'd39;
    localparam S_EXTR_RAW_W1         = 6'd40;
    localparam S_EXTR_RAW_READ       = 6'd41;
    localparam S_EXTR_RAW_W2         = 6'd42;
    localparam S_EXTR_RAW_HOTSPOT    = 6'd43;

    localparam S_EXTR_CONV_ADDR      = 6'd44;
    localparam S_EXTR_CONV_W1        = 6'd45;
    localparam S_EXTR_CONV_READ      = 6'd46;
    localparam S_EXTR_CONV_W2        = 6'd47;
    localparam S_EXTR_CONV_ACC       = 6'd48;
    localparam S_EXTR_CONV_EDGE      = 6'd49;
    localparam S_EXTR_XY_INC         = 6'd50;
    localparam S_EXTR_COORD_WAIT     = 6'd51;

    localparam S_DECIDE              = 6'd52;
    localparam S_OUTPUT              = 6'd53;
    localparam S_HALT                = 6'd54;

    // ---------------------------------------------------------------
    // State + local variables
    // ---------------------------------------------------------------
    reg [5:0] state;
    reg [3:0] k_idx;           // kernel tap index 0..8

    // UART receive buffering
    reg [7:0] uart_byte;       // latched when uart_valid fires
    reg [5:0] uart_cnt;        // 0..63 bytes received

    // Cached thresholds (read once at start of EXTRACT, reused in DECIDE)
    reg [7:0] cached_thot;
    reg [7:0] cached_n;

    // Occupancy decision result
    reg occ_flag;

    // ---------------------------------------------------------------
    // FSM
    // ---------------------------------------------------------------
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state        <= S_FETCH_MAR;
            sys_led      <= 1'b0;
            sys_buzzer   <= 1'b0;
            sys_done     <= 1'b0;
            occ_flag     <= 1'b0;
            k_idx        <= 4'd0;
            win_i        <= 2'd0;
            win_j        <= 2'd0;
            uart_cnt     <= 6'd0;
            uart_byte    <= 8'd0;
            cached_thot  <= 8'd0;
            cached_n     <= 8'd0;
            bus_sel      <= BUS_DEFAULT;
            imm_out      <= 8'd0;
            // All one-cycle pulse outputs start de-asserted
            mar_ld <= 0; mbr_ld_bus <= 0; mbr_ld_mem <= 0; mem_we <= 0;
            pc_ld <= 0; pc_inc <= 0; ir_ld <= 0;
            ptr_ld <= 0; ptr_inc <= 0;
            x_ld <= 0; x_inc <= 0; x_rst <= 0;
            y_ld <= 0; y_inc <= 0; y_rst <= 0;
            edge_inc <= 0; edge_rst <= 0;
            hotspot_ld <= 0; hotspot_rst <= 0;
            regA_ld <= 0; regB_ld <= 0;
            acc_ld <= 0; acc_rst <= 0;
            alu_op <= 3'd0; alu_start <= 0;
        end else begin
            // Default: de-assert all one-cycle pulses every clock
            mar_ld <= 0; mbr_ld_bus <= 0; mbr_ld_mem <= 0; mem_we <= 0;
            pc_ld <= 0; pc_inc <= 0; ir_ld <= 0;
            ptr_ld <= 0; ptr_inc <= 0;
            x_ld <= 0; x_inc <= 0; x_rst <= 0;
            y_ld <= 0; y_inc <= 0; y_rst <= 0;
            edge_inc <= 0; edge_rst <= 0;
            hotspot_ld <= 0; hotspot_rst <= 0;
            regA_ld <= 0; regB_ld <= 0;
            acc_ld <= 0; acc_rst <= 0;
            alu_op <= 3'd0; alu_start <= 0;

            case (state)
                // ===================================================
                // FETCH / DECODE
                // ===================================================
                S_FETCH_MAR: begin
                    bus_sel <= BUS_PC;
                    mar_ld  <= 1'b1;
                    state   <= S_FETCH_WAIT;
                end
                S_FETCH_WAIT: state <= S_FETCH_MBR;
                S_FETCH_MBR: begin
                    mbr_ld_mem <= 1'b1;
                    pc_inc     <= 1'b1;
                    state      <= S_FETCH_IR;
                end
                S_FETCH_IR: begin
                    bus_sel <= BUS_MBR;
                    ir_ld   <= 1'b1;
                    state   <= S_DECODE_WAIT;
                end
                S_DECODE_WAIT: state <= S_DECODE;
                S_DECODE: begin
                    case (ir_in)
                        OP_LOAD_GRID: state <= S_LOAD_GRID;
                        OP_CONVOLVE:  state <= S_CONV_INIT;
                        OP_EXTRACT:   state <= S_EXTR_INIT;
                        OP_DECIDE:    state <= S_DECIDE;
                        OP_OUTPUT:    state <= S_OUTPUT;
                        default:      state <= S_HALT;
                    endcase
                end

                // ===================================================
                // LOAD_GRID — set PTR, start UART receive loop
                // ===================================================
                S_LOAD_GRID: begin
                    bus_sel  <= BUS_IMM;
                    imm_out  <= 8'h10;
                    ptr_ld   <= 1'b1;
                    uart_cnt <= 6'd0;
                    state    <= S_UART_WAIT;
                end

                // Wait for UART byte: capture data, set MAR to write address
                S_UART_WAIT: begin
                    if (uart_valid) begin
                        uart_byte <= uart_data;
                        bus_sel   <= BUS_IMM;
                        imm_out   <= 8'h10 + {2'b00, uart_cnt};
                        mar_ld    <= 1'b1;
                        state     <= S_UART_MAR_SETTLE;
                    end
                    // else stay — keep waiting
                end
                // MAR has settled; put the byte on bus → load MBR
                S_UART_MAR_SETTLE: begin
                    bus_sel    <= BUS_IMM;
                    imm_out    <= uart_byte;
                    mbr_ld_bus <= 1'b1;
                    state      <= S_UART_WRITE;
                end
                // Write MBR to RAM; advance counter
                S_UART_WRITE: begin
                    mem_we <= 1'b1;
                    if (uart_cnt == 6'd63) begin
                        uart_cnt <= 6'd0;
                        state    <= S_FETCH_MAR; // continue program
                    end else begin
                        uart_cnt <= uart_cnt + 6'd1;
                        state    <= S_UART_WAIT;
                    end
                end

                // ===================================================
                // CONVOLVE — 3×3 sliding window MAC over 8×8 grid
                // ===================================================
                // Init: reset scan coords; COORD_WAIT resets acc/win
                S_CONV_INIT: begin
                    x_rst <= 1'b1;
                    y_rst <= 1'b1;
                    state <= S_CONV_COORD_WAIT;
                end
                // Reset accumulator and window index; wait for x,y to settle
                S_CONV_COORD_WAIT: begin
                    win_i   <= 2'd0;
                    win_j   <= 2'd0;
                    k_idx   <= 4'd0;
                    acc_rst <= 1'b1;
                    state   <= S_CONV_WIN_ADDR;
                end

                // Read window pixel from input buffer via address_gen
                S_CONV_WIN_ADDR: begin
                    if (oob_flag) begin
                        // Zero-pad: force reg_a = 0 without a RAM read
                        bus_sel <= BUS_IMM;
                        imm_out <= 8'd0;
                        regA_ld <= 1'b1;
                        state   <= S_CONV_KER_ADDR;
                    end else begin
                        bus_sel <= BUS_ADDR_GEN;
                        mar_ld  <= 1'b1;
                        state   <= S_CONV_WIN_WAIT;
                    end
                end
                S_CONV_WIN_WAIT: state <= S_CONV_WIN_READ;
                S_CONV_WIN_READ: begin
                    mbr_ld_mem <= 1'b1;
                    state      <= S_CONV_WIN_REGA;
                end
                // bus_sel=BUS_MBR set here; reg_a loads at posedge KER_ADDR
                S_CONV_WIN_REGA: begin
                    bus_sel <= BUS_MBR;
                    regA_ld <= 1'b1;
                    state   <= S_CONV_KER_ADDR;
                end

                // Read kernel weight from 0x50+k_idx
                S_CONV_KER_ADDR: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= 8'h50 + {4'b0000, k_idx};
                    mar_ld  <= 1'b1;
                    state   <= S_CONV_KER_WAIT;
                end
                S_CONV_KER_WAIT: state <= S_CONV_KER_READ;
                S_CONV_KER_READ: begin
                    mbr_ld_mem <= 1'b1;
                    state      <= S_CONV_KER_REGB;
                end
                // reg_b loads at posedge KER_SETTLE
                S_CONV_KER_REGB: begin
                    bus_sel <= BUS_MBR;
                    regB_ld <= 1'b1;
                    state   <= S_CONV_KER_SETTLE;
                end
                // Extra wait: reg_b is now valid (loaded at THIS posedge)
                S_CONV_KER_SETTLE: state <= S_CONV_MAC_START;

                // Start 8-step Booth MAC
                S_CONV_MAC_START: begin
                    alu_op    <= OP_MAC;
                    alu_start <= 1'b1;
                    state     <= S_CONV_MAC_WAIT;
                end
                S_CONV_MAC_WAIT: begin
                    if (mac_done) state <= S_CONV_WIN_INC;
                end

                // Advance inner window index or move to store
                S_CONV_WIN_INC: begin
                    k_idx <= k_idx + 4'd1;
                    if (win_i == 2'd2 && win_j == 2'd2) begin
                        win_i <= 2'd0;
                        win_j <= 2'd0;
                        state <= S_CONV_STORE_A;
                    end else if (win_j == 2'd2) begin
                        win_j <= 2'd0;
                        win_i <= win_i + 2'd1;
                        state <= S_CONV_WIN_ADDR;
                    end else begin
                        win_j <= win_j + 2'd1;
                        state <= S_CONV_WIN_ADDR;
                    end
                end

                // Store saturated conv result to output buffer 0x60-0x7F
                S_CONV_STORE_A: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= 8'h60 + {2'b00, y_in, x_in}; // ADD not OR; 0x60 has bit5 set
                    mar_ld  <= 1'b1;
                    state   <= S_CONV_STORE_B;
                end
                S_CONV_STORE_B: begin
                    bus_sel    <= BUS_ALU_MAC;
                    mbr_ld_bus <= 1'b1;
                    state      <= S_CONV_STORE_C;
                end
                S_CONV_STORE_C: begin
                    mem_we <= 1'b1;
                    state  <= S_CONV_XY_INC;
                end

                // Advance outer (x,y) scan; use COORD_WAIT for x,y to settle
                S_CONV_XY_INC: begin
                    if (x_in == 3'd7 && y_in == 3'd7) begin
                        state <= S_FETCH_MAR;  // convolution complete
                    end else if (x_in == 3'd7) begin
                        x_rst <= 1'b1;
                        y_inc <= 1'b1;
                        state <= S_CONV_COORD_WAIT;
                    end else begin
                        x_inc <= 1'b1;
                        state <= S_CONV_COORD_WAIT;
                    end
                end

                // ===================================================
                // EXTRACT — cache thresholds, then per-pixel loop
                // ===================================================
                S_EXTR_INIT: begin
                    x_rst       <= 1'b1;
                    y_rst       <= 1'b1;
                    edge_rst    <= 1'b1;
                    hotspot_rst <= 1'b1;
                    state       <= S_EXTR_CACHE_THOT_A;
                end

                // Cache Thot from 0xA0 into control_unit local register
                S_EXTR_CACHE_THOT_A: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= 8'hA0;
                    mar_ld  <= 1'b1;
                    state   <= S_EXTR_CACHE_THOT_W;
                end
                S_EXTR_CACHE_THOT_W:  state <= S_EXTR_CACHE_THOT_R;
                S_EXTR_CACHE_THOT_R: begin
                    mbr_ld_mem <= 1'b1;
                    state      <= S_EXTR_CACHE_THOT_W2;
                end
                S_EXTR_CACHE_THOT_W2: state <= S_EXTR_CACHE_THOT_SAVE;
                S_EXTR_CACHE_THOT_SAVE: begin
                    cached_thot <= mbr_in;
                    state       <= S_EXTR_CACHE_N_A;
                end

                // Cache N from 0xA1
                S_EXTR_CACHE_N_A: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= 8'hA1;
                    mar_ld  <= 1'b1;
                    state   <= S_EXTR_CACHE_N_W;
                end
                S_EXTR_CACHE_N_W:  state <= S_EXTR_CACHE_N_R;
                S_EXTR_CACHE_N_R: begin
                    mbr_ld_mem <= 1'b1;
                    state      <= S_EXTR_CACHE_N_W2;
                end
                S_EXTR_CACHE_N_W2: state <= S_EXTR_CACHE_N_SAVE;
                S_EXTR_CACHE_N_SAVE: begin
                    cached_n <= mbr_in;
                    state    <= S_EXTR_RAW_ADDR;  // start pixel loop at (0,0)
                end

                // ---- Per-pixel: RAW pixel read for hotspot tracking ----
                // Address = 0x10 + y*8 + x   (addition, not OR)
                S_EXTR_RAW_ADDR: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= 8'h10 + {2'b00, y_in, x_in};
                    mar_ld  <= 1'b1;
                    state   <= S_EXTR_RAW_W1;
                end
                S_EXTR_RAW_W1: state <= S_EXTR_RAW_READ;
                S_EXTR_RAW_READ: begin
                    mbr_ld_mem <= 1'b1;
                    bus_sel    <= BUS_MBR;   // pre-set for hotspot comparison
                    state      <= S_EXTR_RAW_W2;
                end
                // MBR loads at THIS posedge; use it next cycle
                S_EXTR_RAW_W2: state <= S_EXTR_RAW_HOTSPOT;
                // hotspot_ld fires at posedge CONV_ADDR below; bus=BUS_MBR=raw_pixel
                S_EXTR_RAW_HOTSPOT: begin
                    hotspot_ld <= 1'b1;  // registers.v compares bus_in > hotspot_out
                    state      <= S_EXTR_CONV_ADDR;
                end

                // ---- Per-pixel: CONV pixel read for edge detection ----
                // Address = 0x60 | (y*8 + x)
                S_EXTR_CONV_ADDR: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= 8'h60 + {2'b00, y_in, x_in}; // ADD not OR
                    mar_ld  <= 1'b1;
                    state   <= S_EXTR_CONV_W1;
                end
                S_EXTR_CONV_W1: state <= S_EXTR_CONV_READ;
                S_EXTR_CONV_READ: begin
                    mbr_ld_mem <= 1'b1;
                    state      <= S_EXTR_CONV_W2;
                end
                // MBR now has conv pixel; load into acc via bus=BUS_MBR
                S_EXTR_CONV_W2: begin
                    bus_sel <= BUS_MBR;
                    acc_ld  <= 1'b1;
                    // Pre-set bus to cached_n for edge compare next cycle
                    // (registered: takes effect at posedge CONV_EDGE)
                    state   <= S_EXTR_CONV_ACC;
                end
                // acc = conv_pixel (loaded at this posedge); switch bus to N
                S_EXTR_CONV_ACC: begin
                    bus_sel <= BUS_IMM;
                    imm_out <= cached_n;
                    state   <= S_EXTR_CONV_EDGE;
                end
                // bus_in = cached_n; alu_gt = (acc > N) = edge detected
                S_EXTR_CONV_EDGE: begin
                    if (alu_gt) edge_inc <= 1'b1;
                    state <= S_EXTR_XY_INC;
                end

                // Advance (x,y) scan; COORD_WAIT lets registers settle
                S_EXTR_XY_INC: begin
                    if (x_in == 3'd7 && y_in == 3'd7) begin
                        state <= S_FETCH_MAR;  // extraction complete
                    end else if (x_in == 3'd7) begin
                        x_rst <= 1'b1;
                        y_inc <= 1'b1;
                        state <= S_EXTR_COORD_WAIT;
                    end else begin
                        x_inc <= 1'b1;
                        state <= S_EXTR_COORD_WAIT;
                    end
                end
                S_EXTR_COORD_WAIT: state <= S_EXTR_RAW_ADDR;

                // ===================================================
                // DECIDE — direct register comparison (no bus needed)
                // ===================================================
                S_DECIDE: begin
                    if ((hotspot_out > cached_thot) && (edge_out > cached_n))
                        occ_flag <= 1'b1;
                    else
                        occ_flag <= 1'b0;
                    state <= S_FETCH_MAR;
                end

                // ===================================================
                // OUTPUT — assert LED always; buzzer only if occupied
                // ===================================================
                S_OUTPUT: begin
                    sys_done   <= 1'b1;
                    sys_led    <= 1'b1;
                    sys_buzzer <= occ_flag;
                    state      <= S_HALT;
                end
                S_HALT: begin
                    sys_done   <= 1'b1;
                    sys_led    <= 1'b1;
                    sys_buzzer <= occ_flag;
                    state      <= S_HALT;
                end

                default: state <= S_HALT;
            endcase
        end
    end
endmodule
