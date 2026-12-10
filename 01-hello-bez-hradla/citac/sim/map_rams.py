#!/usr/bin/env python3
"""Priradi RAM bloky v .asc (ram40_X_Y v netlistu icebox_vlog) jmenum tabulek
podle obsahu. Vypise `define RAM_<jmeno> ram40_X_Y. Pouziti: map_rams.py asc n1 n2"""
import os, shutil, sys
exe = shutil.which("icebox_stat") or shutil.which("icebox_stat.exe")
sys.path.insert(0, os.path.dirname(exe))
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import icebox
from gen_rom import gen
ic = icebox.iceconfig(); ic.read_file(sys.argv[1])
t, _ = gen(int(sys.argv[2]), int(sys.argv[3]))
def words(lines):
    # 16 radku po 256 bitech hex (64 znaku), slovo i radku k = memory[k*16+i]
    out = []
    for l in lines:
        v = int(l, 16)
        out += [(v >> (16 * i)) & 0xFFFF for i in range(16)]
    return out
found = {}
for (x, y), lines in ic.ram_data.items():
    w = words(lines)
    names = [n for n, tw in t.items() if tw == w]
    if names:
        assert len(names) == 1, names
        found[names[0]] = "ram40_%d_%d" % (x, y)
assert len(found) == len(t), (sorted(found), sorted(t))
for n, i in sorted(found.items()):
    print("`define RAM_%s %s" % (n, i))
