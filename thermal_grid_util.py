"""
Shared helpers for 8x8 UART grids (row-major: index = y*8 + x).
Hotspot rule matches registers.v: first cell in scan order (y=0..7, x=0..7)
where value > current max updates max and (x,y).
"""

from __future__ import annotations

import argparse
import sys
import time

try:
    import serial
except ImportError:
    serial = None  # type: ignore


def fpga_hotspot(grid: bytes) -> tuple[int, int, int]:
    if len(grid) != 64:
        raise ValueError("grid must be 64 bytes")
    hot = 0
    hx = hy = 0
    for y in range(8):
        for x in range(8):
            v = grid[y * 8 + x]
            if v > hot:
                hot = v
                hx, hy = x, y
    return hx, hy, hot


def expected_7seg_message(grid: bytes) -> str:
    """Human-readable expected multiplexed display (left to right: X, Y, temp high, temp low hex)."""
    x, y, t = fpga_hotspot(grid)
    hi, lo = (t >> 4) & 0xF, t & 0xF
    hx = f"{hi:X}{lo:X}"
    return (
        f"Expected 7-seg (left to right):  X={x}  Y={y}  temp=0x{hx} ({t} decimal)\n"
        f"  Four digits:  [{x}] [{y}] [{hi:X}] [{lo:X}]  (hex nibbles for temperature)"
    )


def send_grid(port: str, payload: bytes, wait_enter: bool = False) -> None:
    if serial is None:
        print("pip install pyserial", file=sys.stderr)
        sys.exit(1)
    if len(payload) != 64:
        raise ValueError("payload must be 64 bytes")

    print(expected_7seg_message(payload))
    if wait_enter:
        print("\nProgram FPGA, pulse reset, then press ENTER to send...")
        try:
            input()
        except EOFError:
            pass

    with serial.Serial(
        port=port,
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
        ser.write(payload)
        ser.flush()
        time.sleep(0.08)

    print(f"Sent {len(payload)} bytes to {port} @ 115200 8N1")


def add_uart_args(p: argparse.ArgumentParser) -> None:
    p.add_argument("port", help="Serial port, e.g. COM9")
    p.add_argument(
        "--wait",
        action="store_true",
        help="Print expectation then wait for Enter before sending",
    )
