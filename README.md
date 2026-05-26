# SAP-1 Thermal Grid Processor with Edge Detection & Occupancy Decision

A specialized 8-bit Harvard-style processor inspired by the SAP-1 architecture, implemented in Verilog HDL and optimized for spatial thermal processing, noise reduction, hotspot tracking, and occupant decision-making. 

Designed and tested for the **Digilent Basys3 (Xilinx Artix-7 xc7a35t)** FPGA board, it processes an $8 \times 8$ thermal sensor grid (64 bytes) received via a USB-UART bridge.

---

## 🛠️ System Architecture

The hardware pipeline utilizes a shared 8-bit bidirectional data bus connected to a single-port RAM, a program counter, registers, an address generator, and a multi-cycle Booth multiplier.

### Data Flow Diagram

```mermaid
graph TD
    subgraph PC_Client [PC / Python Serial Client]
        PY[Python Scripts] -->|64-byte Grid| UART_TX[USB-UART TX]
    end

    subgraph FPGA_Hardware [Basys3 FPGA Hardware]
        UART_RX[uart_rx.v] -->|uart_valid, uart_data| CTRL[control_unit.v]
        
        CTRL -->|Control Signals| REGS[registers.v]
        CTRL -->|Control Signals| MEM[MemoryUnit.v]
        CTRL -->|Control Signals| ALU[alu_mac.v]
        CTRL -->|win_i, win_j| ADDR_GEN[address_gen.v]
        
        BUS[datapath_bus.v] <-->|8-bit System Bus| REGS
        BUS <-->|8-bit System Bus| MEM
        BUS <-->|8-bit System Bus| ALU
        BUS <-->|8-bit System Bus| ADDR_GEN
        
        REGS -->|x_out, y_out| ADDR_GEN
        ADDR_GEN -->|address_gen_out, oob_flag| BUS
        
        MEM -->|mar_out, wdata| RAM[Ram256x8.v]
        RAM -->|rdata| MEM
        
        REGS -->|hotspot_x_out, hotspot_y_out, hotspot_out| SEG[SevenSegDisplay.v]
        SEG -->|seg, an| BASYS_DISP[4-Digit 7-Seg Display]
        
        CTRL -->|sys_buzzer| PMOD_BUZZER[JA1 Occupancy Buzzer]
        CTRL -->|sys_led| LED_DONE[LD15 Done LED]
    end
    
    style PC_Client fill:#1f2937,stroke:#4b5563,stroke-width:2px,color:#f9fafb
    style FPGA_Hardware fill:#111827,stroke:#3b82f6,stroke-width:2px,color:#f9fafb
    style CTRL fill:#1e3a8a,stroke:#3b82f6,color:#f9fafb
    style ALU fill:#581c87,stroke:#a855f7,color:#f9fafb
```

---

## 🔄 Sequence of Operation

The system operates based on a sequential state machine in the control unit, executing opcodes fetched from memory.

```mermaid
sequenceDiagram
    autonumber
    actor PC as Python Client (UART)
    participant FSM as control_unit FSM
    participant RAM as Memory/RAM
    participant REG as Registers
    participant ADDR as address_gen
    participant ALU as alu_mac (Booth MAC)

    Note over FSM, RAM: FETCH & DECODE Instruction
    FSM->>RAM: Fetch Instruction (PC)
    RAM-->>FSM: Opcode (LOAD_GRID / CONVOLVE / EXTRACT / DECIDE / OUTPUT)
    
    rect rgb(30, 41, 59)
        Note over FSM, REG: OP_LOAD_GRID (0xA0)
        PC->>FSM: 64 Bytes serial stream (115200 Baud)
        loop For 64 Bytes
            FSM->>REG: Set PTR = 0x10 + count
            FSM->>RAM: Write received byte to RAM[PTR]
        end
    end

    rect rgb(88, 28, 135)
        Note over FSM, ALU: OP_CONVOLVE (0xB0)
        loop y = 0..7, x = 0..7
            FSM->>ALU: Reset Accumulator
            loop win_j = 0..2, win_i = 0..2
                FSM->>ADDR: Send current x,y and offsets win_i, win_j
                ADDR-->>FSM: Address / oob_flag
                alt in-bounds
                    FSM->>RAM: Read Pixel Value (addr)
                    RAM-->>ALU: Load to RegA
                else out-of-bounds (zero padding)
                    FSM->>ALU: Load 0 to RegA
                end
                FSM->>RAM: Read Kernel Weight (0x50 + k_idx)
                RAM-->>ALU: Load to RegB
                FSM->>ALU: Start 8-cycle Booth MAC
                ALU-->>FSM: Done (Product accumulated)
            end
            FSM->>ALU: Get saturated/scaled value (acc/16)
            FSM->>RAM: Write result to 0x60 + y*8 + x
        end
    end

    rect rgb(20, 83, 45)
        Note over FSM, REG: OP_EXTRACT (0xC0)
        FSM->>RAM: Fetch cached_thot (0xA0), cached_n (0xA1)
        RAM-->>FSM: Load thresholds
        loop y = 0..7, x = 0..7
            FSM->>RAM: Read Raw Pixel (0x10 + y*8 + x)
            RAM-->>REG: Load and check if new maximum
            Note over REG: Latch hotspot_out, hotspot_x_out, hotspot_y_out
            FSM->>RAM: Read Convolved Pixel (0x60 + y*8 + x)
            RAM-->>ALU: Compare convolved pixel > cached_n (using alu_gt)
            alt alu_gt is true
                FSM->>REG: Increment edge_out
            end
        end
    end

    rect rgb(127, 29, 29)
        Note over FSM, REG: OP_DECIDE (0xD0)
        FSM->>REG: Read hotspot_out, edge_out
        Note over FSM: occ_flag = (hotspot_out > cached_thot) && (edge_out > cached_n)
    end

    rect rgb(31, 41, 55)
        Note over FSM, REG: OP_OUTPUT (0xE0) & HALT
        FSM->>REG: Continuously display Hotspot details on 7-Seg
        FSM->>FSM: Drive Done LED (LD15) ON
        alt occ_flag == 1
            FSM->>FSM: Assert Occupancy Buzzer (JA1)
        end
    end
```

---

## 💾 Memory Layout & Instruction Set

### Memory Mapping (RAM 256x8)
The memory space (`Ram256x8.v`) is partitioned as follows:
- **`0x00 - 0x0F`:** Program Memory (stores instructions sequentially).
- **`0x10 - 0x4F`:** Raw Input Frame Buffer (64 bytes in row-major order, loaded via UART).
- **`0x50 - 0x58`:** Gaussian Blur Kernel weights ($3 \times 3$ kernel, 9 bytes).
- **`0x60 - 0x9F`:** Convolution Output Buffer (64 bytes in row-major order).
- **`0xA0`:** Hotspot Temperature Threshold ($T_{hot}$).
- **`0xA1`:** Edge Count Threshold ($N$).

### Instruction Set Opcodes
| Opcode | Instruction | Operation |
| :---: | :--- | :--- |
| **`0xA0`** | `OP_LOAD_GRID` | Stream 64 bytes over UART and write to address range `0x10 - 0x4F`. |
| **`0xB0`** | `OP_CONVOLVE` | Perform $3 \times 3$ Gaussian smoothing over the 64 raw pixels. Store outputs in `0x60 - 0x9F`. |
| **`0xC0`** | `OP_EXTRACT` | Latch maximum raw temperature & coordinate $(X,Y)$ and count convolved pixels $> N$. |
| **`0xD0`** | `OP_DECIDE` | Check if space is occupied: $T_{max} > T_{hot} \land EdgeCount > N$. |
| **`0xE0`** | `OP_OUTPUT` | Signal done, drive buzzer if occupied, and display hotspot on 7-segment display. |

---

## 🔌 Peripheral Mapping & Interfaces

### 7-Segment Display (Basys3 multiplexed layout)
The four digits (common anode, active-low) are driven at a refresh rate of **381 Hz** (from $100 \text{ MHz} \div 2^{18}$) to prevent flickering:
- **`AN3` (Leftmost Digit):** Hotspot X-coordinate ($0 - 7$).
- **`AN2` (Second Digit):** Hotspot Y-coordinate ($0 - 7$).
- **`AN1` (Third Digit):** Hotspot Temperature (Upper Hex Nibble).
- **`AN0` (Rightmost Digit):** Hotspot Temperature (Lower Hex Nibble).

### I/O Port Map (FPGA to Basys3 Pin Out)
* **`clk`**: 100 MHz board clock.
* **`reset`**: Center pushbutton (active-high).
* **`uart_rxd`**: USB-to-UART RX bridge (Basys3 Pin `B18`).
* **`done_led`**: Active-low LED `LD15` (lights up when FSM halts).
* **`occ_buzzer`**: Pmod Header `JA1` (outputs high when occupied).
* **`seg[6:0]` / `an[3:0]`**: Displays coordinates and hotspot temperature.

---

## 📁 Source Code Structure

* **`top.v`**: Top-level block linking registers, memory, FSM, and peripherals.
* **`control_unit.v`**: Core FSM (55 states) orchestrating the bus transactions.
* **`alu_mac.v`**: Arithmetic Unit featuring Booth Multiplication (unsigned multiplicand, signed multiplier) with accumulation, scaling ($\div 16$), and saturation ($0-255$).
* **`address_gen.v`**: Column and row offset address index calculator. Includes boundary checking for zero-padded borders.
* **`registers.v`**: System register file, housing the conditional maximum tracking registers for hotspot coordinates.
* **`MemoryUnit.v` / `Ram256x8.v`**: SAP-1 system memory.
* **`uart_rx.v`**: 115200 baud UART receiver using double-flopped synchronization and mid-bit sampling.
* **`SevenSegDisplay.v`**: Active-low 7-segment hex decoder.

---

## 🚀 How to Run & Verify

### 1. Verification in Simulation
You can compile and run the full-system testbench using Xilinx Vivado simulator (`xsim`):
```bash
# In the Vivado TCL Console, run:
source sim_tb_system.tcl
```
The testbench (`tb_system.v`) loads a raw thermal frame with a $3 \times 3$ hotspot of $200$ centered at $(4,4)$ on a flat background of $30$, performs Gaussian blur, tracks the hotspot, and validates that occupancy is successfully triggered.

### 2. Physical Deployment
1. Program the Basys3 FPGA using the bitstream generated in Vivado.
2. Ensure the RAM pre-load initialization file (`thermal_ram_init.mem`) is added to the project fileset.
3. Once programmed, press the center button (**reset**) on the board once.
4. Run the Python transmission utilities to send custom thermal grids over the serial port:
   ```bash
   # Send standard simulation pattern
   python send_grid.py COM9 --wait

   # Test hotspot coordinate latching (Single peak 210 at col 6, row 1)
   python send_grid2.py COM9

   # Test competing hotspot winner (220 at col 5, row 3 wins over 150 and 190)
   python send_grid4.py COM9
   ```
   *(Replace `COM9` with your actual serial port identifier)*
