#!/usr/bin/env python3
"""fixlst.py - realign a GNU z80asm listing into fixed columns (no tabs)
usage: python3 fixlst.py blink.lst > blink.txt
"""
import re, sys
pat = re.compile(r'^([0-9a-fA-F]{4})((?: [0-9a-fA-F]{2})*)\t+(.*)$')
for line in open(sys.argv[1]):
    line = line.rstrip('\r\n')
    m = pat.match(line)
    if m:
        addr, code, src = m.groups()
        print(f"{addr}  {code.strip():<12}  {src.expandtabs(8)}".rstrip())
    else:
        print(line.expandtabs(8).rstrip())
