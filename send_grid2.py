#!/usr/bin/env python3
"""
Send 64 bytes (8x8 thermal grid) to the Basys3 over USB-UART for LOAD_GRID.

1. pip install pyserial
2. COM port: Device Manager -> Ports -> USB Serial (e.g. COM9)

IMPORTANT - Basys3 LEDs (active-low):
  LD15 = leftmost LED. It is OFF while idle/waiting; it turns ON when processing is done.

Before demo:
  - Regenerate BITSTREAM in Vivado *after* thermal_ram_init.mem was added
    (otherwise first instruction is 0x00 and CPU halts - UART does nothing useful).
  - In Vivado synthesis log, search for "readmemh" / "thermal_ram" - should not error.

Grid pattern:
  Background = 50 everywhere except one hot pixel at column 6, row 1 = 210.

  x: 0   1   2   3   4   5   6   7
  y0:[ 50][ 50][ 50][ 50][ 50][ 50][ 50][ 50]
  y1:[ 50][ 50][ 50][ 50][ 50][ 50][210][ 50]  <-- hotspot here
  y2:[ 50][ 50][ 50][ 50][ 50][ 50][ 50][ 50]
  ...rest all 50...

Expected 7-segment display (left to right):
  [6] [1] [D] [2]
   X   Y   temp high nibble   temp low nibble
  (210 decimal = 0xD2 hex)

LD15 lights when done. Buzzer fires (210 > Thot=100 AND edges > N=5).

Usage:
  python send_grid2.py COM9
  python send_grid2.py COM9 --wait
"""

import argparse
import sys
import time

try:
    import serial
except ImportError:
    print("Install pyserial:  pip install pyserial", file=sys.stderr)
    sys.exit(1)


def build_grid() -> bytes:
    """Background 50, single hot pixel at (x=6, y=1) = 210."""
    g = bytearray([50] * 64)
    g[1 * 8 + 6] = 210   # row 1, col 6
    return bytes(g)


def main() -> None:
    p = argparse.ArgumentParser(description="Send 64-byte grid over UART (115200 8N1)")
    p.add_argument("port", help=r"Serial port, e.g. COM9")
    p.add_argument(
        "--wait",
        action="store_true",
        help="Wait for Enter so you can reset the board first, then send",
    )
    args = p.parse_args()

    payload = build_grid()

    if args.wait:
        print(
            "\n--- Basys3 demo ---\n"
            "1. Program the FPGA (Generate Bitstream + Program Device).\n"
            "2. Press and RELEASE the center button (reset) once.\n"
            "3. Press ENTER here to send 64 bytes.\n"
            "\n"
            "Then look at the LEFTmost LED (LD15): ON = done. OFF = still running or waiting for UART.\n"
            "---\n"
        )
        try:
            input("Press ENTER to send UART...")
        except EOFError:
            pass

    # Opening the port can glitch some bridges; settle, then send one burst.
    with serial.Serial(
        port=args.port,
        baudrate=115_200,
        bytesize=serial.EIGHTBITS,
        parity=serial.PARITY_NONE,
        stopbits=serial.STOPBITS_ONE,
        timeout=1,
        write_timeout=5,
        rtscts=False,
        dsrdtr=False,
    ) as ser:
        time.sleep(0.15)
        ser.reset_input_buffer()
        ser.reset_output_buffer()
        time.sleep(0.05)
        n = ser.write(payload)
        ser.flush()
        # ~6 ms of wire time for 64*10 bits; wait so the last byte leaves the USB-UART
        time.sleep(0.08)

    print(f"Sent {n} bytes to {args.port} @ 115200 8N1")
    print("If LD15 never lights after sending: check bitstream has thermal_ram_init.mem; try COM port closed elsewhere.")


if __name__ == "__main__":
    main()
