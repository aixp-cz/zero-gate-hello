# Port na iCEstick (iCE40HX1K-TQ144) — jen simulace, na hardwaru NEBĚŽELO

Zdroj: `hello.v` je beze změny zkopírovaný `../hello.v` (komentáře v něm mluví o iCESugar),
`rom_init.vh` generuje `../gen_rom.py --out .`, kontrola `../check_asc.py`,
simulace sdílí `../sim/tb.v` a `../sim/check_rx.py`.

    sh build.sh          # yosys -> nextpnr --hx1k --package tq144 --seed 1 -> check_asc -> icepack
    sh sim/run_sims.sh   # post-PnR (icebox_vlog) + iverilog, scénáře base a zeros400

## Piny (`hello.pcf`)
| signál | pin | zdroj |
|---|---|---|
| clk 12 MHz | 21 | YosysHQ/icestorm `examples/icestick/icestick.pcf` (`set_io clk 21`) |
| tx (FPGA -> FTDI) | 8 | tamtéž (`set_io TX 8`; RX = 9 nepoužit) |
| one_pin (zdroj log. 1) | 78 | PMOD J2, pozice 1 = PIO1_02 podle Lattice iCEstick User's Guide EB82, tab. 3 |

Pin 78: User's Guide uvádí jen jméno PIO1_02, ne číslo pouzdra. Přiřazení PIO1_02 = pin 78
je z komunitních pinoutů / paměti, **primárním zdrojem neověřeno** — před nahráním ověřit
ve schématu (str. se schématy v EB82). Pin je na desce volný (nic na PMOD nezapojeno),
logická 1 stojí jen na **vnitřním pull-upu** SB_IO (PULLUP=1), externí pull-up iCEstick nemá.
Pozor: když se do J2 zasune PMOD modul, který pin 1 táhne dolů, design se zastaví.

## Čísla z logu (`build/nextpnr.log`, seed 1)
- ICESTORM_LC 0/1280, ICESTORM_RAM 5/16, SB_IO 3/96, SB_GB 1/8
- Max frequency 236.13 MHz (PASS at 12 MHz); icetime: 4.56 ns (219.27 MHz)
- `build/hello.bin` 32 220 B
- Konstanty: stejné ošetření jako na UP5K stačí (`$PACKER_VCC_NET` z pinu, 0 z RDATA[15]);
  log: `Packing constants..` bez vložené LC. VCC síť vede i do CLK_EN IO registru TX.

## Past nalezená jen na HX1K: LUT jako průchod (route-through)
S výchozím seedem nextpnr hlásil `ICESTORM_LC: 0`, ale `check_asc.py` našel **2 LC
s nenulovými LUT bity** v dlaždici (2,12). icebox_vlog je ukázal jako
`assign n50 = /* LUT 2 12 4 */ one_pin;` — router použil dvě LUT jako průchod pro síť
`$PACKER_VCC_NET` do RE/RCLKE jedné RAM. nextpnr je do statistiky nepočítá.
Tím je zároveň ověřeno, že `check_asc.py` na HX1K opravdu kontroluje (rozměry bere z .asc).
Seedy 1..6: LC v .asc = 0, 0, 1, 2, 2, 0 -> `build.sh` má napevno `--seed 1`
a kontrola z .asc je povinná (při jiném textu/verzi nextpnr může být potřeba jiný seed).

## Simulace (post-PnR, 1100 ms, výsledek PASS)
- base: 2 kopie `Hello, world!\r\n`, začátky 499.278 / 998.482 ms, odstup 499.204 ms, 0 B smetí
- zeros400 (všechny RAM čtou prvních 400 taktů nuly): PASS, začátky 499.311 / 998.515 ms
- v obou 1 "GLITCH" záznam přijímače (stejně jako v UP5K sadě), check_rx PASS
- Neprovedeno: rand/upset/zerosrand scénáře (potřebují správné mapování ram40_x_y na M/E/P2/P1/D;
  base a zeros400 forcují všechny RAM stejně, mapování na nich nezáleží).

## Neověřeno
Hardware (nic nenahráno), pin 78 = PIO1_02 z primárního zdroje, chování vnitřního pull-upu
na HX1K při startu, FTDI kanál/COM port.
