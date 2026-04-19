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
  Background = 15 everywhere.
  Top-left 2x2 block (rows 0-1, cols 0-1) = 90  (warm, below Thot=100)
  Bottom-left 2x2 block (rows 6-7, cols 0-1) = 180 (HOT, above Thot=100)

  x: 0   1   2   3   4   5   6   7
  y0:[90][90][ 15][ 15][ 15][ 15][ 15][ 15]
  y1:[90][90][ 15][ 15][ 15][ 15][ 15][ 15]
  y2:[15][15][ 15][ 15][ 15][ 15][ 15][ 15]
  y3:[15][15][ 15][ 15][ 15][ 15][ 15][ 15]
  y4:[15][15][ 15][ 15][ 15][ 15][ 15][ 15]
  y5:[15][15][ 15][ 15][ 15][ 15][ 15][ 15]
  y6:[180][180][15][ 15][ 15][ 15][ 15][ 15]  <-- hotspot row
  y7:[180][180][15][ 15][ 15][ 15][ 15][ 15]  <-- hotspot row

  Scan order: y=0..7, x=0..7. First 180 appears at x=0, y=6.

Expected 7-segment display (left to right):
  [0] [6] [B] [4]
   X   Y   temp high nibble   temp low nibble
  (180 decimal = 0xB4 hex)

LD15 lights when done. Buzzer fires (180 > Thot=100 AND edges > N=5).

Usage:
  python send_grid3.py COM9
  python send_grid3.py COM9 --wait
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
    """bg=15, warm top-left 2x2=90, hot bottom-left 2x2=180."""
    g = bytearray([15] * 64)
    for y in range(2):
        for x in range(2):
            g[y * 8 + x] = 90    # warm block (below Thot)
    for y in range(6, 8):
        for x in range(2):
            g[y * 8 + x] = 180   # hot block (above Thot)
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
