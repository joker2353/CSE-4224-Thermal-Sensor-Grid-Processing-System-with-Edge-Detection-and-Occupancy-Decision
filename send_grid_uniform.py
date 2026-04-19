#!/usr/bin/env python3
"""
Every cell the same temperature (0-255). Hotspot latches first pixel (0,0).

Examples:
  python send_grid_uniform.py COM9 200
  python send_grid_uniform.py COM9 30 --wait

Expected display (hex nibbles for temp):
  X=0 Y=0  temp = value as two hex digits (e.g. 200 -> C8 -> digits 0 C 8)
  Left→right four digits:  [0] [0] [high nibble] [low nibble]
"""
from __future__ import annotations

import argparse

from thermal_grid_util import add_uart_args, send_grid


def main() -> None:
    p = argparse.ArgumentParser(description="64 identical bytes (uniform temperature grid)")
    add_uart_args(p)
    p.add_argument("value", type=int, help="Byte 0-255 for every cell")
    args = p.parse_args()

    v = max(0, min(255, args.value))
    payload = bytes([v]) * 64
    send_grid(args.port, payload, wait_enter=args.wait)


if __name__ == "__main__":
    main()
