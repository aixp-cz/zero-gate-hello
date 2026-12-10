#!/usr/bin/env python3
"""Generator obsahu pameti pro desitkovy citac bez jedineho hradla (ICESTORM_LC = 0).

15x SB_RAM40_4K 256x16, kazda je Mooreuv automat nebo registrovana tabulka.
Slovo[a] = { vystupy(next(a)), next(a)[7:0] }, bit 15 vsude 0 (zdroj nuly).

  D   delic 104, [8] tick
  P1  predelicka (krok na tick), N1 stavu, [8] carry
  P2  pomaly citac (tick & carry), N2 stavu, [8] trig
  E   tabulka, adresa {c2is9,c1is9,c0is9,parked,trig,carry}:
        [0] en  = !parked | (trig & carry)
        [1] go0 = parked & trig & carry
        [2] go1 = go0 & c0is9, [3] go2 = go1 & c1is9, [4] go3 = go2 & c2is9
  Ck  BCD cislice k (k=0 jednotky): cte kazdy tick, adresa {go_k, stav[3:0]}; stavy 0..9
        [3:0] hodnota, [8] is9, [9] nejnizsi bit hodnoty
  M   sekvencer radku (krok na tick & en), stavy 1..60 = bity 6 znaku, PARK = 61
        [8] fixni NOT TX, [9] parked, [10] isdig, [12:11] pozice cislice, [14:13] index bitu
  Sk  tabulka, adresa {pos[1:0], bitidx[1:0], dk[3:0]}: [0] = (pos==k) & dk[bitidx]
  X   tabulka (zpozdeni o 1 takt), adresa {isdig, fixntx}: [0] fixntx, [1] isdig
  F   tabulka, adresa {isdig, fixntx, s3, s2, s1, s0}: [8] NOT TX
        = isdig ? !(s0|s1|s2|s3) : fixntx
"""
import argparse

W = 256


def table_to_init(words):
    out = []
    for k in range(16):
        val = 0
        for i in range(16):
            w = words[k * 16 + i]
            assert 0 <= w < 1 << 15, "bit 15 musi byt 0"
            val |= w << (16 * i)
        out.append(val)
    return out


def counter(n, flag_state, flag_bit=8):
    words = []
    for a in range(W):
        nxt = (a + 1) % n if a < n else 0
        w = nxt | ((1 << flag_bit) if nxt == flag_state else 0)
        words.append(w)
    return words


def gen(n1, n2):
    t = {}
    t["D"] = counter(104, 1)
    t["P1"] = counter(n1, n1 - 1)
    t["P2"] = counter(n2, n2 - 1)
    e = []
    for a in range(W):
        carry, trig, parked = a & 1, (a >> 1) & 1, (a >> 2) & 1
        c0, c1, c2 = (a >> 3) & 1, (a >> 4) & 1, (a >> 5) & 1
        en = (not parked) or (trig and carry)
        g0 = parked and trig and carry
        g1 = g0 and c0
        g2 = g1 and c1
        g3 = g2 and c2
        e.append(int(bool(en)) | g0 << 1 | g1 << 2 | g2 << 3 | g3 << 4)
    t["E"] = [int(x) for x in e]
    # Ck cte KAZDY tick (RE=1, RCLKE=tick), adresa {go_k, stav[3:0]}:
    #   go_k=0 -> drz (normalizovany) stav, go_k=1 -> dalsi stav. Kody 10..15 -> 0.
    #   Diky tomu se vystupni registr (vcetne is9) obnovuje kazdou bitovou dobu.
    c = []
    for a in range(W):
        s, go = a & 15, (a >> 4) & 1
        cur = s if s < 10 else 0
        nxt = (cur + 1) % 10 if go else cur
        if s >= 10:
            nxt = 0
        c.append(nxt | (int(nxt == 9) << 8) | ((nxt & 1) << 9))
    for k in range(4):  # [11:10] = k: jen rozliseni identickych tabulek v .asc
        t["C%d" % k] = [w | (k << 10) for w in c]
    # M: bitove stavy
    bits = []  # (fixntx, isdig, pos, bitidx)
    for ch in range(6):
        pos = 3 - ch  # prvni vysilana je tisicovka
        code = {4: 0x0D, 5: 0x0A}.get(ch, 0x30)
        frame = [0] + [(code >> i) & 1 for i in range(8)] + [1]
        for j, b in enumerate(frame):
            dig = ch < 4 and 1 <= j <= 4
            bits.append((1 - b if not dig else 0, int(dig), pos if dig else 0, (j - 1) if dig else 0))
    PARK = len(bits) + 1  # 61

    def mout(s):
        if s == PARK:
            return 0 << 8 | 1 << 9
        f, d, p, bi = bits[s - 1]
        return f << 8 | d << 10 | p << 11 | bi << 13

    m = []
    for a in range(W):
        if 1 <= a < PARK - 1:
            nxt = a + 1
        elif a == PARK - 1:
            nxt = PARK
        elif a == PARK:
            nxt = 1
        else:
            nxt = PARK
        m.append(nxt | mout(nxt))
    t["M"] = m
    for k in range(4):
        s = []
        for a in range(W):
            d, bi, pos = a & 15, (a >> 4) & 3, (a >> 6) & 3
            s.append(int(pos == k) & ((d >> bi) & 1))
        t["S%d" % k] = s
    t["X"] = [(a & 1) | (((a >> 1) & 1) << 1) for a in range(W)]
    f = []
    for a in range(W):
        s_any = a & 15
        fix, isd = (a >> 4) & 1, (a >> 5) & 1
        ntx = (0 if s_any else 1) if isd else fix
        f.append(ntx << 8)
    t["F"] = f
    # kontroly: kod 0 -> PARK v M; cislice z libovolneho kodu do 1 kroku v cyklu
    assert m[0] & 255 == PARK
    return t, PARK


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--n1", type=int, default=225)
    ap.add_argument("--n2", type=int, default=128)
    ap.add_argument("--out", default="rom_init.vh")
    a = ap.parse_args()
    assert a.n1 * a.n2 >= 62
    t, park = gen(a.n1, a.n2)
    per = a.n1 * a.n2 * 104 / 12e6
    with open(a.out, "w") as fo:
        fo.write("// generovano citac/gen_rom.py, N1=%d N2=%d, perioda radku %.4f s, PARK=%d\n"
                 % (a.n1, a.n2, per, park))
        for name, words in t.items():
            ini = table_to_init(words)
            fo.write("`define %s_INITS \\\n" % name)
            fo.write(", \\\n".join("    .INIT_%X(256'h%064x)" % (i, v) for i, v in enumerate(ini)))
            fo.write("\n")
    print("perioda radku %.4f s (%.2f radku/s), PARK=%d" % (per, 1 / per, park))
