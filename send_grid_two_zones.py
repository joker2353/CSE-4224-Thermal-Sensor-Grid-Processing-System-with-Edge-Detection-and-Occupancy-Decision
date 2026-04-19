#!/usr/bin/env python3
"""
Two-zone thermal grid — demonstrates the FPGA picks the HOTTER region.

Grid layout (8x8):
  Top-left 4x4    (rows 0-3, cols 0-3)  = WARM  zone (100)
  Bottom-right 4x4(rows 4-7, cols 4-7)  = HOT   zone (180)
  Remaining cells                         = background (20)

  x: 0  1  2  3  4  5  6  7
y0: [100][100][100][100][ 20][ 20][ 20][ 20]
y1: [100][100][100][100][ 20][ 20][ 20][ 20]
y2: [100][100][100][100][ 20][ 20][ 20][ 20]
y3: [100][100][100][100][ 20][ 20][ 20][ 20]
y4: [ 20][ 20][ 20][ 20][180][180][180][180]
y5: [ 20][ 20][ 20][ 20][180][180][180][180]
y6: [ 20][ 20][ 20][ 20][180][180][180][180]
y7: [ 20][ 20][ 20][ 20][180][180][180][180]

Hotspot: first cell equal to 180 in scan order (y then x) = (x=4, y=4).
180 decimal = 0xB4 hex.

Expected 7-segment (left to right):  4  4  B  4
  [4] = X coordinate
  [4] = Y coordinate
  [B] = temperature high nibble (hex)
  [4] = temperature low nibble  (hex)

LD15 (leftmost LED) lights up when done.
Buzzer (JA1) fires if hotspot (180) > Thot (100) AND edges > N (5) -- likely YES.

Usage:
  python send_grid_two_zones.py COM9
  python send_grid_two_zones.py COM9 --wait
"""
from __future__ import annotations

import argparse

from thermal_grid_util import add_uart_args, expected_7seg_message, send_grid

WARM = 100
HOT  = 180
BG   = 20


def build_grid() -> bytes:
    g = bytearray(64)
    for y in range(8):
        for x in range(8):
            if y <= 3 and x <= 3:
                g[y * 8 + x] = WARM
            elif y >= 4 and x >= 4:
                g[y * 8 + x] = HOT
            else:
                g[y * 8 + x] = BG
    return bytes(g)


def main() -> None:
    p = argparse.ArgumentParser(description="Two-zone grid: warm top-left, hot bottom-right")
    add_uart_args(p)
    args = p.parse_args()

    payload = build_grid()

    # Print the grid so the user can see it
    print("Grid being sent (decimal values):")
    print("     x=0  x=1  x=2  x=3  x=4  x=5  x=6  x=7")
    for y in range(8):
        row = "  ".join(f"{payload[y*8+x]:3d}" for x in range(8))
        print(f"y={y}: {row}")
    print()
    print(expected_7seg_message(payload))
    print()

    send_grid(args.port, payload, wait_enter=args.wait)


if __name__ == "__main__":
    main()
