#!/usr/bin/env python3
"""Vyhodnoti vystup tb.v (radky "RX <t_ns> <hex> <stop_ok>").
Kriterium: po prvnim vyskytu celeho textu uz kazdy dalsi prijaty bajt patri do
neprerusene rady presnych kopii textu (bez chyb ramce), kopii je aspon --min,
a odstup mezi kopiemi je stale stejny.  Pred prvni celou kopii se toleruji
smeti (rozbehnuti / zotaveni) -- vypisi se.
Pouziti: py -3 check_rx.py sim.log --text 'Hello, world!\\r\\n' --min 2
"""
import argparse
import sys

ap = argparse.ArgumentParser()
ap.add_argument("log")
ap.add_argument("--text", default=r"Hello, world!\r\n")
ap.add_argument("--min", type=int, default=2)
ap.add_argument("--after-ms", type=float, default=0.0,
                help="hodnotit jen bajty po tomto case (napr. po upsetu)")
a = ap.parse_args()
text = a.text.encode("ascii").decode("unicode_escape").encode("latin-1")

rx = []
glitches = 0
for line in open(a.log, encoding="utf-8", errors="replace"):
    p = line.split()
    if p and p[0] == "RX":
        rx.append((float(p[1]), int(p[2], 16), p[3] == "1"))
    elif p and p[0] == "GLITCH":
        glitches += 1

# %t v iverilogu tiskne v jednotkach presnosti simulace (ps)
rx = [(t * 1e-9, b, ok) for (t, b, ok) in rx]       # ps -> ms
pre = [r for r in rx if r[0] < a.after_ms]
rx = [r for r in rx if r[0] >= a.after_ms]
data = bytes(b for _, b, _ in rx)
first = data.find(text)
if first < 0:
    print(f"FAIL: text nenalezen; prijato {data!r}")
    sys.exit(1)
junk = rx[:first]
body = rx[first:]
n = len(body) // len(text)
ok = True
starts = []
for i in range(n):
    chunk = body[i * len(text):(i + 1) * len(text)]
    if bytes(b for _, b, _ in chunk) != text or not all(s for _, _, s in chunk):
        ok = False
        print(f"FAIL: kopie {i} je {bytes(b for _, b, _ in chunk)!r}")
    starts.append(chunk[0][0])
rest = body[n * len(text):]
if rest:
    # neuplna posledni kopie je OK jen pokud je to prefix textu (simulace skoncila)
    if not text.startswith(bytes(b for _, b, _ in rest)):
        ok = False
        print(f"FAIL: zbytek {bytes(b for _, b, _ in rest)!r}")
gaps = [round(starts[i + 1] - starts[i], 3) for i in range(len(starts) - 1)]
if len(set(gaps)) > 1:
    ok = False
if n < a.min:
    ok = False
print(f"smeti pred 1. kopii: {len(junk)} B {bytes(b for _, b, _ in junk)!r}; glitchu: {glitches}")
print(f"kopii: {n}, zacatky [ms]: {[round(s, 3) for s in starts]}, odstupy [ms]: {gaps}")
print(f"text: {text!r}")
print("PASS" if ok else "FAIL")
sys.exit(0 if ok else 1)
