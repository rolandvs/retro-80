#!/usr/bin/env python3
"""bin2ihex.py - raw binary -> Intel HEX (16-bit addresses)
usage: python3 bin2ihex.py file.bin [load_address] > file.hex

load_address formats:
  decimal : 16384
  hex     : 4000h  0x4000  $4000  #4000
  octal   : 40000o  40000q  0o40000  040000 (leading zero)
  binary  : 100000000000000b  0b100000000000000  %100000000000000
"""
import sys

def parse_num(s):
    t = s.strip().lower().replace('_', '')
    try:
        if t.endswith('h'):                 return int(t[:-1], 16)
        if t.startswith('0x'):              return int(t[2:], 16)
        if t.startswith(('$', '#')):        return int(t[1:], 16)
        if t.endswith(('o', 'q')):          return int(t[:-1], 8)
        if t.startswith('0o'):              return int(t[2:], 8)
        if t.startswith('0b'):              return int(t[2:], 2)
        if t.startswith('%'):               return int(t[1:], 2)
        if t.endswith('b'):                 return int(t[:-1], 2)
        if len(t) > 1 and t.startswith('0'): return int(t, 8)   # C-style octal
        return int(t, 10)
    except ValueError:
        sys.exit(f"bad number: {s!r}")

data = open(sys.argv[1], 'rb').read()
addr0 = parse_num(sys.argv[2]) if len(sys.argv) > 2 else 0
if not 0 <= addr0 <= 0xFFFF:
    sys.exit(f"address {addr0:#x} outside 0000h-FFFFh")
if addr0 + len(data) > 0x10000:
    sys.exit(f"data runs past FFFFh ({len(data)} bytes from {addr0:04X}h)")

for i in range(0, len(data), 16):
    chunk = data[i:i+16]
    a = addr0 + i
    rec = bytes([len(chunk), a >> 8, a & 0xFF, 0]) + chunk
    print(':' + rec.hex().upper() + '%02X' % (-sum(rec) & 0xFF))
print(':00000001FF')