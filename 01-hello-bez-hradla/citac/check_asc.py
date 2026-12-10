#!/usr/bin/env python3
"""Nezavisly rozhodci primo nad .asc (bez nextpnr): spocita logicke bunky,
ktere maji v bitstreamu nastaveny jakykoli konfiguracni bit LUT/FF
(20 bitu na bunku, sloupce 36..45 logicke dlazdice), a RAM bloky s obsahem.
Konstantni LUT (napr. $PACKER_VCC) by se tu projevil jako nenulova LUT_INIT,
i kdyz nema zapojene vstupy -- proto nestaci icebox_stat.
Pouziti: py -3 check_asc.py build/hello.asc   (exit 1, pokud je nejaka LC pouzita)
"""
import os
import shutil
import sys

exe = shutil.which("icebox_stat") or shutil.which("icebox_stat.exe")
if exe:
    sys.path.insert(0, os.path.dirname(exe))
import icebox  # noqa: E402  (z OSS CAD Suite bin/)

ic = icebox.iceconfig()
ic.read_file(sys.argv[1])

used = []
for (x, y), tile in sorted(ic.logic_tiles.items()):
    for i in range(8):
        bits = icebox.get_lutff_bits(tile, i)
        if "1" in bits:
            used.append((x, y, i, "".join(bits)))

rams = []
for (x, y), lines in sorted(ic.ram_data.items()):
    if any(c not in "0\n" for l in lines for c in l):
        rams.append((x, y))

print(f"logicke dlazdice v .asc: {len(ic.logic_tiles)}, pouzite LC (nenulove LUT/FF bity): {len(used)}")
for u in used:
    print("  LC", u)
print(f"RAM bloky s nenulovym obsahem: {len(rams)} {rams}")
sys.exit(1 if used else 0)
