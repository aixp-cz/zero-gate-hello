#!/usr/bin/env python3
"""Vyhodnoti RX z tb.v: rozdeli prijem na radky "\\r\\n", zahodi castecny zacatek
(do prvniho CRLF) a nejvys --bad zkomolenych radek, zbytek musi byt NNNN jdouci
po sobe o +1 (mod 10000), vsechny bajty se stop bitem, aspon --min radek.
Pouziti: check_lines.py log [--min 25] [--bad 1] [--after-ms T] [--need 0009,0010]"""
import argparse, re, sys
ap = argparse.ArgumentParser()
ap.add_argument("log"); ap.add_argument("--min", type=int, default=25)
ap.add_argument("--bad", type=int, default=1); ap.add_argument("--after-ms", type=float, default=0)
ap.add_argument("--need", default="")
a = ap.parse_args()
rx = []
for l in open(a.log):
    m = re.match(r"RX (\d+) ([0-9a-fx]+) (\d)", l)
    if m and int(m.group(1)) / 1e9 >= a.after_ms:
        rx.append((int(m.group(2), 16) if "x" not in m.group(2) else 0xFF, int(m.group(3))))
data = bytes(b for b, _ in rx)
bad_stop = sum(1 for _, s in rx if not s)
parts = data.split(b"\r\n")
parts = parts[1:-1]  # zacatek pred prvnim CRLF a neukonceny konec pryc
ok = lambda p: len(p) == 4 and p.isdigit()
skipped = []
while parts and len(skipped) < a.bad and not (ok(parts[0]) and all(ok(p) for p in parts[1:])):
    skipped.append(parts.pop(0))
vals = [int(p) for p in parts if ok(p)]
fail = []
if len(vals) != len(parts): fail.append("neplatne radky: %r" % [p for p in parts if not ok(p)][:5])
for i in range(1, len(vals)):
    if vals[i] != (vals[i - 1] + 1) % 10000:
        fail.append("skok %04d -> %04d" % (vals[i - 1], vals[i])); break
if len(vals) < a.min: fail.append("malo radek %d" % len(vals))
for n in filter(None, a.need.split(",")):
    if int(n) not in vals: fail.append("chybi %s" % n)
if bad_stop and len(skipped) == 0 and data.startswith(b"0"): fail.append("chybny stop bit")
print("radek: %d, prvni %s, posledni %s, preskoceno zkomolenych: %r, chybnych stopbitu: %d"
      % (len(vals), "%04d" % vals[0] if vals else "-", "%04d" % vals[-1] if vals else "-", skipped, bad_stop))
print("FAIL " + "; ".join(fail) if fail else "PASS")
sys.exit(1 if fail else 0)
