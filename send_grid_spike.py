#!/usr/bin/env python3
"""
Background level everywhere except one 'spike' pixel (default: 255 at (7,7)).

Scan order is y then x, so the spike is placed where you want the hotspot to latch.

Examples:
  python send_grid_spike.py COM9
  python send_grid_spike.py COM9 --x 5 --y 2 --bg 20 --peak 240 --wait

Expected display:
  Left→right:  [X] [Y] [temp high hex] [temp low hex]
  Default peak 255 at (7,7):  digits  7  7  F  F
"""
from __future__ import annotations

import argparse

from thermal_grid_util import add_uart_args, send_grid


def main() -> None:
    p = argparse.ArgumentParser(description="One hot pixel on a flat background")
    add_uart_args(p)
    p.add_argument("--x", type=int, default=7, help="Spike column 0-7 (default 7)")
    p.add_argument("--y", type=int, default=7, help="Spike row 0-7 (default 7)")
    p.add_argument("--bg", type=int, default=10, help="Background value 0-255 (default 10)")
    p.add_argument("--peak", type=int, default=255, help="Spike value 0-255 (default 255)")
    args = p.parse_args()

    x = max(0, min(7, args.x))
    y = max(0, min(7, args.y))
    bg = max(0, min(255, args.bg))
    peak = max(0, min(255, args.peak))
    if peak <= bg:
        print("Warning: peak should be > bg for a visible unique maximum.", flush=True)

    g = bytearray([bg] * 64)
    g[y * 8 + x] = peak
    payload = bytes(g)
    send_grid(args.port, payload, wait_enter=args.wait)


if __name__ == "__main__":
    main()
