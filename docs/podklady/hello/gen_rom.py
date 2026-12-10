#!/usr/bin/env python3
"""Generator obsahu blokovych pameti pro "Hello world bez jedineho hradla".

Pet pameti SB_RAM40_4K v rezimu 256x16, kazda je Mooreuv automat:
    RDATA[7:0] = stav (veden zpet na RADDR[7:0]), ostatni bity = vystupy.
Slovo na adrese a obsahuje stav nasledujici po stavu a a vystupy toho
nasledujiciho stavu. Kod 0 je "bootovaci" stav: po konfiguraci vraci BRAM
nuly, takze vystupy stavu 0 jsou nutne vsechny 0.

  D  delic hodin:   cyklus DIV stavu (12e6/115200 -> 104), bit 8 = tick
  P1 predelicka:    krok na tick, cyklus N1 stavu, bit 8 = carry
  P2 pomaly citac:  krok na tick & carry (RCLKE=tick, RE=carry), N2 stavu, bit 8 = trig
  E  "LUT":         bezstavova tabulka, en = !parked | (trig & carry)
  M  zprava:        krok na tick & en, bity UART ramcu, bit 8 = NOT TX, bit 9 = parked
                    (TX pin = registrovany invertovany vystup SB_IO, takze nulove
                    slovo po startu znamena klid linky = 1)

Pouziti:
  py -3 gen_rom.py                      # "Hello, world!\\r\\n", perioda 500 ms
  py -3 gen_rom.py --text "Ahoj\\r\\n" --period-ms 1000
Vystup: rom_init.vh (makra <X>_INITS s parametry INIT_0..F), rom_info.txt (shrnuti).
"""
import argparse
import os
import sys

WORDS = 256


def parse_text(s):
    # povolene escape sekvence: \r \n \t \\ \xHH
    return s.encode("ascii").decode("unicode_escape").encode("latin-1")


def table_to_init(words):
    """256 slov po 16 bitech -> INIT_0..INIT_F (shodne s cells_sim.v:
    memory[k*16+i] = INIT_k[16*i +: 16])."""
    assert len(words) == WORDS
    out = []
    for k in range(16):
        val = 0
        for i in range(16):
            w = words[k * 16 + i]
            assert 0 <= w < 1 << 16
            val |= w << (16 * i)
        out.append(val)
    return out


def counter(n, flag_state, flag_bit=8):
    """Cyklus 0 -> 1 -> ... -> n-1 -> 0, nepouzite kody -> 0.
    Vystupni bit flag_bit je 1 ve stavu flag_state."""
    assert 2 <= n <= 256 and flag_state != 0
    words = []
    for a in range(WORDS):
        nxt = (a + 1) % n if a < n else 0
        w = nxt
        if nxt == flag_state:
            w |= 1 << flag_bit
        words.append(w)
    return words


def uart_bits(data):
    bits = []
    for byte in data:
        bits.append(0)                                 # start
        bits += [(byte >> i) & 1 for i in range(8)]    # data, LSB first
        bits.append(1)                                 # stop
    return bits


def message_rom(bits):
    """Stavy 1..L vysilaji bits[c-1], PARK = L+1 (TX=1, parked=1).
    Kod 0 a vsechny nepouzite kody vedou do PARK."""
    L = len(bits)
    park = L + 1
    if park > 255:
        raise SystemExit(f"zprava je moc dlouha: {L} bitu, vejde se nejvys 254 (25 znaku)")

    def word(nxt):
        if nxt == park:
            tx, parked = 1, 1
        else:
            tx, parked = bits[nxt - 1], 0
        return nxt | ((1 - tx) << 8) | (parked << 9)   # bit 8 = NOT TX

    words = []
    for a in range(WORDS):
        if a == park:
            nxt = 1
        elif 1 <= a < L:
            nxt = a + 1
        else:                       # a == L, a == 0, nepouzite
            nxt = park
        words.append(word(nxt))
    return words, park


def enable_lut():
    """Adresa: [0]=parked (M), [1]=trig (P2), [2]=carry (P1), zbytek nepodstatny
    (tabulka je replikovana). Vystup [0] = en."""
    words = []
    for a in range(WORDS):
        parked, trig, carry = a & 1, (a >> 1) & 1, (a >> 2) & 1
        en = (not parked) or (trig and carry)
        words.append(int(en))
    return words


# ---------------------------------------------------------------- kontroly
def check_reaches(words, name, targets, max_steps):
    """Z kazdeho kodu se automat (vstupy povoleny) dostane do mnoziny targets."""
    worst = 0
    for s in range(WORDS):
        x, n = s, 0
        while x not in targets:
            x = words[x] & 0xFF
            n += 1
            if n > max_steps:
                raise SystemExit(f"{name}: kod {s} se nedostal do cyklu")
        worst = max(worst, n)
    return worst


def cycle_of(words, start=0):
    seen, x = [], start
    while x not in seen:
        seen.append(x)
        x = words[x] & 0xFF
    return seen[seen.index(x):]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--text", default=r"Hello, world!\r\n")
    ap.add_argument("--clk", type=float, default=12e6)
    ap.add_argument("--baud", type=float, default=115200)
    ap.add_argument("--period-ms", type=float, default=500.0,
                    help="perioda opakovani zpravy (N1*N2 bitovych dob)")
    ap.add_argument("--out", default=os.path.dirname(os.path.abspath(__file__)))
    a = ap.parse_args()

    data = parse_text(a.text)
    div = round(a.clk / a.baud)
    if not 2 <= div <= 256:
        raise SystemExit(f"delitel {div} mimo rozsah 2..256")
    baud_real = a.clk / div
    bits = uart_bits(data)

    ticks = round(a.period_ms * 1e-3 * baud_real)
    if ticks > 256 * 256:
        raise SystemExit(f"perioda {a.period_ms} ms je moc dlouha: P1 x P2 dava nejvys "
                         f"65536 bitovych dob = {65536 / baud_real * 1e3:.1f} ms "
                         "(delsi pauza by chtela dalsi pamet jako treti stupen citace)")
    n2 = 256 if ticks >= 512 else max(2, ticks // 2)
    n1 = max(2, min(256, round(ticks / n2)))
    if n1 * n2 <= len(bits) + 2:
        raise SystemExit("perioda je kratsi nez zprava")

    D = counter(div, 1)               # tick ve stavu 1 (hned po bootu)
    P1 = counter(n1, n1 - 1)          # carry v poslednim stavu
    P2 = counter(n2, n2 - 1)          # trig v poslednim stavu
    E = enable_lut()
    M, park = message_rom(bits)

    # --- kontroly vlastnosti, na kterych stoji samozotaveni
    for name, w in (("D", D), ("P1", P1), ("P2", P2), ("M", M)):
        assert all((x >> 15) & 1 == 0 for x in w), f"{name}: bit 15 musi byt 0 (WE)"
    assert all(x >> 1 == 0 for x in E)
    cD, c1, c2 = cycle_of(D), cycle_of(P1), cycle_of(P2)
    assert len(cD) == div and 0 in cD
    assert len(c1) == n1 and 0 in c1
    assert len(c2) == n2 and 0 in c2
    wD = check_reaches(D, "D", set(cD), 256)
    w1 = check_reaches(P1, "P1", set(c1), 256)
    w2 = check_reaches(P2, "P2", set(c2), 256)
    wM = check_reaches(M, "M", {park}, 256)
    assert sum((D[s] >> 8) & 1 for s in cD) == 1, "tick prave jednou za cyklus"
    assert sum((P1[s] >> 8) & 1 for s in c1) == 1
    assert sum((P2[s] >> 8) & 1 for s in c2) == 1
    # vystupy stavu 0 musi byt nulove (boot) -> slovo, ktere vede do 0, nesmi nest flag
    for name, w in (("D", D), ("P1", P1), ("P2", P2)):
        assert all((x >> 8) == 0 for x in w if (x & 0xFF) == 0), name
    # prehrani M z parku: zprava + navrat do PARK s TX=1
    tx_seq, s = [], park
    for _ in range(len(bits) + 1):
        w = M[s]
        tx_seq.append(1 - ((w >> 8) & 1))
        s = w & 0xFF
    assert tx_seq == bits + [1], "M nevysila spravne bity"

    lines = ["// generovano gen_rom.py -- needitovat rucne",
             f"// text: {data!r}  ({len(data)} znaku, {len(bits)} bitu)",
             f"// DIV={div} (baud {baud_real:.1f}), N1={n1}, N2={n2}, perioda {n1*n2} bitu"
             f" = {n1*n2/baud_real*1e3:.1f} ms, PARK={park}"]
    for name, w in (("D", D), ("P1", P1), ("P2", P2), ("E", E), ("M", M)):
        parts = [f".INIT_{k:X}(256'h{v:064x})" for k, v in enumerate(table_to_init(w))]
        lines.append(f"`define {name}_INITS \\\n    " + ", \\\n    ".join(parts))
    with open(os.path.join(a.out, "rom_init.vh"), "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")

    info = [f"text       {data!r}",
            f"bitu       {len(bits)} (+PARK={park})",
            f"DIV        {div}  -> {baud_real:.1f} Bd (chyba {100*(baud_real/a.baud-1):+.2f} %)",
            f"N1 x N2    {n1} x {n2} = {n1*n2} bitovych dob = {n1*n2/baud_real*1e3:.1f} ms",
            f"zotaveni   D<= {wD}, P1<= {w1}, P2<= {w2} kroku do cyklu; M<= {wM} kroku do PARK"]
    with open(os.path.join(a.out, "rom_info.txt"), "w", newline="\n") as f:
        f.write("\n".join(info) + "\n")
    print("\n".join(info))


if __name__ == "__main__":
    main()
