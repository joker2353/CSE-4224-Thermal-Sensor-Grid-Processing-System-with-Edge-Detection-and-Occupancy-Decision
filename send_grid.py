#!/usr/bin/env python3
"""
Send 64 bytes (8x8 thermal grid) to the Basys3 over USB-UART for LOAD_GRID.

1. pip install pyserial
2. COM port: Device Manager -> Ports -> USB Serial (e.g. COM9)

IMPORTANT — Basys3 LEDs (active-low):
  LD15 = leftmost LED. It is OFF while idle/waiting; it turns ON when processing is done.

Before demo:
  - Regenerate BITSTREAM in Vivado *after* thermal_ram_init.mem was added
    (otherwise first instruction is 0x00 and CPU halts — UART does nothing useful).
  - In Vivado synthesis log, search for "readmemh" / "thermal_ram" — should not error.

Usage:
  python send_grid.py COM9              # send immediately
  python send_grid.py COM9 --wait       # press Enter after reset (recommended first time)
"""

import argparse
import sys
import time

try:
    import serial
except ImportError:
    print("Install pyserial:  pip install pyserial", file=sys.stderr)
    sys.exit(1)


def grid_tb_system() -> bytes:
    """Same 8x8 pattern as tb_system.v: bg=30, 3x3 hotspot at rows 3-5 cols 3-5 = 200."""
    out = bytearray(64)
    for idx in range(64):
        y, x = divmod(idx, 8)
        out[idx] = 200 if (3 <= y <= 5 and 3 <= x <= 5) else 30
    return bytes(out)


def grid_flat(value: int) -> bytes:
    """All 64 cells the same (0-255)."""
    v = max(0, min(255, value))
    return bytes([v]) * 64


def main() -> None:
    p = argparse.ArgumentParser(description="Send 64-byte grid over UART (115200 8N1)")
    p.add_argument("port", help=r"Serial port, e.g. COM9")
    p.add_argument(
        "--pattern",
        choices=("tb", "flat"),
        default="tb",
        help="tb = hotspot like simulation; flat = one value (--value)",
    )
    p.add_argument("--value", type=int, default=30, help="With --pattern flat, byte 0-255")
    p.add_argument(
        "--wait",
        action="store_true",
        help="Wait for Enter so you can reset the board first, then send",
    )
    args = p.parse_args()

    payload = grid_tb_system() if args.pattern == "tb" else grid_flat(args.value)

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
