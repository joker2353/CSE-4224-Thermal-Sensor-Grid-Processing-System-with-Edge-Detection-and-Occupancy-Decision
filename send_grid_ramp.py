#!/usr/bin/env python3
"""
Row ramps: row y has all cells = base + y*step (clamped 0-255).
First strict maximum in scan order appears at the end of the last row that increases.

Default base=40, step=20 -> row7 = 40+7*20 = 180 is highest; first time 180 appears is (0,7).

Examples:
  python send_grid_ramp.py COM9
  python send_grid_ramp.py COM9 --base 10 --step 30 --wait

Expected display (defaults base=40, step=20):
  Max value 180 = 0xB4 at first occurrence (x=0, y=7)
  Left→right:  [0] [7] [B] [4]
"""
from __future__ import annotations

import argparse

from thermal_grid_util import add_uart_args, send_grid


def main() -> None:
    p = argparse.ArgumentParser(description="Each row constant; value increases with row index")
    add_uart_args(p)
    p.add_argument("--base", type=int, default=40, help="Row 0 value (default 40)")
    p.add_argument("--step", type=int, default=20, help="Added per row (default 20)")
    args = p.parse_args()

    g = bytearray(64)
    for y in range(8):
        v = args.base + y * args.step
        v = max(0, min(255, v))
        for x in range(8):
            g[y * 8 + x] = v
    payload = bytes(g)
    send_grid(args.port, payload, wait_enter=args.wait)


if __name__ == "__main__":
    main()
