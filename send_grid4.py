#!/usr/bin/env python3
"""
Send 64 bytes (8x8 thermal grid) to the Basys3 over USB-UART for LOAD_GRID.

1. pip install pyserial
2. COM port: Device Manager -> Ports -> USB Serial (e.g. COM9)

IMPORTANT - Basys3 LEDs (active-low):
  LD15 = leftmost LED. It is OFF while idle/waiting; it turns ON when processing is done.

Before demo:
  - Regenerate BITSTREAM in Vivado *after* thermal_ram_init.mem was added.

Grid pattern:
  Three separate hot pixels competing - only the one with the highest value wins.
  Background = 25.
  Pixel at (x=2, y=0) = 150
  Pixel at (x=5, y=3) = 220   <-- WINNER (highest value, also earlier scan position wins ties)
  Pixel at (x=1, y=7) = 190

  x: 0   1   2   3   4   5   6   7
  y0:[25][25][150][25][25][25][25][25]
  y1:[25][25][ 25][25][25][25][25][25]
  y2:[25][25][ 25][25][25][25][25][25]
  y3:[25][25][ 25][25][25][220][25][25]  <-- max pixel
  y4:[25][25][ 25][25][25][25][25][25]
  y5:[25][25][ 25][25][25][25][25][25]
  y6:[25][25][ 25][25][25][25][25][25]
  y7:[25][190][ 25][25][25][25][25][25]

  Scan order: y=0..7, x=0..7.
  150 seen first but 220 is larger -> 220 at (x=5, y=3) is final hotspot.

Expected 7-segment display (left to right):
  [5] [3] [D] [C]
   X   Y   temp high nibble   temp low nibble
  (220 decimal = 0xDC hex)

LD15 lights when done. Buzzer fires (220 > Thot=100 AND edges > N=5).

Usage:
  python send_grid4.py COM9
  python send_grid4.py COM9 --wait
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
    """Three competing hot pixels; 220 at (5,3) wins."""
    g = bytearray([25] * 64)
    g[0 * 8 + 2] = 150   # (x=2, y=0)
    g[3 * 8 + 5] = 220   # (x=5, y=3)  -- winner
    g[7 * 8 + 1] = 190   # (x=1, y=7)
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
        time.sleep(0.08)

    print(f"Sent {n} bytes to {args.port} @ 115200 8N1")
    print("If LD15 never lights after sending: check bitstream has thermal_ram_init.mem; try COM port closed elsewhere.")


if __name__ == "__main__":
    main()
