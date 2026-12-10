# Hello world bez jediného hradla

iCESugar v1.5 (iCE40UP5K-SG48, 12 MHz z iCELinku). Design opakovaně posílá
`Hello, world!\r\n` po UARTu 115200 8N1, dvakrát za sekundu, a po place&route
nepoužije ani jednu logickou buňku:

```
Info:          ICESTORM_LC:       0/   5280     0%
Info:         ICESTORM_RAM:       5/     30    16%
Info:                SB_IO:       3/     39     7%
Info:                SB_GB:       1/      8    12%
```

(řádky z `build/nextpnr.log`, nextpnr-ice40 z OSS CAD Suite 20261209)

## Soubory

| soubor | co to je |
|---|---|
| `gen_rom.py` | generátor obsahu všech pěti pamětí → `rom_init.vh`, `rom_info.txt`; kontroluje vlastnosti automatů (viz Samozotavení) |
| `hello.v` | top: 5× `SB_RAM40_4K`, 2× `SB_IO` instancované přímo |
| `hello.pcf` | piny |
| `build.sh` | generátor → yosys → nextpnr → kontrola LC → icepack → icetime |
| `check_asc.py` | nezávislá kontrola přímo nad `.asc`: počet LC s nenulovými LUT/FF bity |
| `sim/tb.v`, `sim/run_sims.sh`, `sim/check_rx.py` | simulace post-PnR netlistu (icebox_vlog + iverilog + cells_sim.v), UART přijímač, vyhodnocení |
| `sim/run_rtl.sh`, `sim/rtl_chip.v` | stejná simulace nad RTL (pro srovnání modelů IO registru) |
| `exp/` | pokusy c1–c4 k otázce konstant (zdroj + log nextpnr) |
| `build/hello.bin` | bitstream (nic se nenahrává) |

Jiný text / perioda: `TEXT='Ahoj!\r\n' PERIOD_MS=300 sh build.sh`. Vejde se nejvýš
25 znaků (250 bitových stavů + boot + park), perioda nejvýš 568 ms (256 × 256 bitových dob).

## Jak to funguje

Bloková paměť s registrovaným výstupem, jejíž `RDATA[7:0]` vede zpět na `RADDR[7:0]`,
je Mooreův automat: stav = výstupní registr, přechodová funkce = obsah ROM.
Všechny paměti jsou v režimu 256×16 (`READ_MODE=0`), hodiny `RCLK` = 12 MHz.

**Formát slova:** na adrese `a` je uložen *následující* stav a výstupy *toho následujícího* stavu:
`slovo[a] = { výstupy(next(a)), next(a)[7:0] }`. Kód 0 je bootovací stav: po konfiguraci je
výstupní registr nulový (a BRAM první takty čte nuly), takže všechny výstupy stavu 0 jsou
nutně 0 — generátor to tak i hlídá.

| paměť | povolení (`RCLKE` & `RE`) | adresa | data |
|---|---|---|---|
| **D** dělič | 1 & 1 | vlastní stav | `[7:0]` stav, `[8]` tick |
| **P1** předdělička | tick & 1 | vlastní stav | `[8]` carry |
| **P2** pomalý čítač | tick & carry | vlastní stav | `[8]` trig |
| **E** „LUT“ | 1 & 1 | `{carry, trig, parked}` | `[0]` en |
| **M** zpráva | tick & en | vlastní stav | `[8]` NOT TX, `[9]` parked |

Bit `[15]` je ve všech slovech všech pamětí 0 (zdroj nuly, viz Konstanty).

Slovně:

- **D**: cyklus 0→1→…→103→0 (12 MHz / 104 = 115 384,6 Bd, chyba +0,16 %). `tick` = 1 právě
  ve stavu 1, tj. jeden takt z každých 104. Kódy 104–255 vedou do 0.
- **P1**: krokuje jen na tick (`RCLKE = tick`), cyklus 0…224, `carry` = 1 ve stavu 224.
  Kódy 225–255 → 0.
- **P2**: `RCLKE = tick`, `RE = carry`. Paměť čte jen při `RE && RCLKE`, takže vestavěné
  hradlo AND v bloku RAM dá krok přesně jednou za cyklus P1 (carry trvá jednu bitovou dobu
  a obsahuje přesně jeden tick). Cyklus 0…255, `trig` = 1 ve stavu 255.
  Perioda zprávy = 225 × 256 = 57 600 bitových dob = 499,2 ms.
- **E**: bezstavová tabulka (registrovaný LUT, latence 1 takt): `en = !parked | (trig & carry)`.
  Tabulka je replikovaná přes všech 256 adres, horní adresové bity jsou nepodstatné.
- **M**: stavy 1…150 vysílají bity rámců (start 0, 8 datových LSB first, stop 1) pro 15 znaků,
  stav 151 = PARK (TX = 1, parked = 1). Krokuje na tick, když `en`. Mimo PARK je `en = 1`,
  takže zpráva doběhne celá; v PARKu `en = 1` jen v jediné bitové době za periodu
  (P2 ve stavu 255 **a** P1 ve stavu 224) → start zprávy přesně jednou za 499,2 ms.
  Slovo[PARK] = stav 1, slovo[150] = PARK, kód 0 a nepoužité kódy 152–255 → PARK.
- **TX**: `SB_IO` s `PIN_TYPE[5:2] = 0111` (výstup registrovaný, invertovaný); registr v IO
  buňce není LC. V paměti je proto uložen invertovaný TX. Po startu je RDATA i IO registr 0 →
  na pinu 1 = klid linky, takže po konfiguraci nevzniká break (viz Rizika k modelu inverze).

Latence E (1 takt) nevadí: mezi dvěma ticky je 104 taktů.

## Konstanty (riziko 1)

Zjištěno pokusy (`exp/`) a ze zdrojáku `nextpnr/ice40/pack.cc` (funkce `pack_constants`,
`set_net_constant`):

1. **c1** – `RE=1'b1, RCLKE=1'b1, WCLK=0, WE=0…` → `ICESTORM_LC: 2`: `$PACKER_VCC` (LUT_INIT=1)
   pro RE/RCLKE a `$PACKER_GND` pro WCLK/WCLKE (GND na hodinovém pinu se navíc povýšil na SB_GB).
2. **c2** – piny nezapojené → stále 2 LC. Yosys doplní výchozí hodnoty z `cells_sim.v`
   (`RCLKE`, `WCLKE` = 1, `RE`, `WE`, `MASK` = 0) a ty se stanou konstantami. Navíc `RE` nezapojené
   = 0 → paměť by nikdy nečetla.
3. V `pack_constants` je: *„Vcc cell always inserted for now“* — LC `$PACKER_VCC` se vkládá
   **vždy**, i když ho nic nepoužívá, ledaže už v netlistu existuje síť jménem `$PACKER_VCC_NET`
   (pak ji použije jako VCC). GND LC se vloží, jakmile je v netlistu jakákoli konstanta 0
   (u RAM pak nultých vstupů — kromě hodin a clock-enable — síť odpojí, protože nezapojený
   vstup RAM v hardwaru čte 0).
4. **c3** – síť `\$PACKER_VCC_NET` buzená vstupním `SB_IO` s pull-upem → VCC LC zmizel, zbyl 1 LC
   (GND). **c4** – pokus o nebuzenou síť `\$PACKER_GND_NET`: yosys nebuzený vodič nahradí
   konstantou 0 → GND LC zůstal (1 LC). Nefunguje.

**Řešení:**
- **Logická 1** = vstup `one_pin` (pin 13, IOB_24A = FLASH_IO3/HOLD# SPI flash, na desce 10k
  pull-up (R22/R23 u flash), navíc zapnutý vnitřní pull-up `SB_IO PULLUP=1`). Síť se jmenuje
  `$PACKER_VCC_NET`, takže nextpnr na ni připojí i všechny ostatní jedničky (výchozí
  `CLOCK_ENABLE` IO registru TX) a žádný VCC LC nevloží.
- **Logická 0** = bit `RDATA[15]` každé paměti (ve všech slovech 0; po startu je registr také 0).
  Vede na `WE`, `WCLKE`, `MASK`, `WADDR`, `WDATA` a `RADDR[10:8]` téže paměti. V netlistu tak
  není jediná konstanta → nextpnr nevloží GND LC.
  Pojistka: i kdyby byl registr náhodně 1 (SEU, simulovaný „upset“), je současně `MASK = 0xFFFF`
  (maskované všechny bity) → zápis nic nezmění.
- Pozn.: icetime uvádí jako nejdelší „cestu“ `$PACKER_VCC_NET` (pin → RE/RCLKE, 6,4 ns); je to
  statická jednička, ne skutečná časová cesta.

Rozhodčí v `.asc`: `check_asc.py` čte konfigurační bity všech 8 LC v každé ze 660 logických
dlaždic (20 bitů LUT/FF na buňku): **0 použitých LC**, RAM s obsahem 5 (dlaždice x=6, y=1,3,5,7,9).
Kontrola funguje: na `exp/c1` (2 LC) najde VCC LUT (`LUT_INIT=1`). `$PACKER_GND` má všechny bity
nulové, takže v bitstreamu není vidět — proto se hlídá i řádek nextpnr. `icebox_stat` hlásí
`LUTs: 0`, ale `BRAMs: 6`: to je jeho chyba párování dlaždic (`y - y%2`), na UP5K začínají RAM
bloky na lichém y; pět bloků rozdělí do šesti „buněk“.

## Samozotavení (riziko 2, 3)

Po konfiguraci vrací BRAM několik taktů nuly → každý automat se může ocitnout ve stavu 0,
a to v libovolné kombinaci a v různých časech. Argument:

- **D**: kód 0 je v cyklu; každý z 256 kódů je nejvýš po 1 kroku v cyklu (`rom_info.txt`:
  `D<= 1`). Fázi D nic nepotřebuje.
- **P1, P2**: totéž (`P1<= 1`, `P2<= 0` — P2 má všech 256 kódů v cyklu). Jejich vzájemná fáze je
  libovolná a nic na ní nezávisí; trig&carry nastane v každé periodě právě jednou.
- **E**: nemá stav, po 1 taktu platí.
- **M**: z libovolného kódu se nejvýš po 150 krocích dostane do PARK (`M<= 150`), z PARK odchází
  jen na `trig & carry`. Synchronizace zprávy na periodu tedy nastane sama: nejhorší případ je
  jedna rozbitá zpráva (start uprostřed), pak už jen správné.
- Uváznutí: `en` nemůže zůstat 0 mimo PARK (E počítá `!parked`), v PARKu přijde start nejpozději
  za 499,2 ms; `RE`/`RCLKE` pamětí D a E jsou trvale 1 z pull-upu (ne z dat paměti — data
  pamětí jako jejich vlastní enable by po startu s nulami uvízla).
- Generátor tyto vlastnosti při každém běhu ověřuje (assert) — pro jakýkoli text.
- **Linka po startu:** výstupy M jsou 0 → NOT TX = 0 → pin TX = 1 (klid). První zpráva přijde
  až po 499 ms klidu, takže přijímač je synchronní.

## Ověření (skutečně spuštěno)

### a) Build
`sh build.sh` → viz tabulka nahoře. `build/hello.bin` 104 090 B,
sha256 a další čísla v `sim/out_suite.txt` (konec souboru).

### b) Simulace post-PnR netlistu
`icebox_vlog -p hello.pcf -n chip -c build/hello.asc` → `build/post_pnr.v` (5× `SB_RAM40_4K` +
IO registr), iverilog s `cells_sim.v`. Přijímač v testbenchi běží na nominálních 115200 Bd
(ne na děliči designu), vzorkuje uprostřed bitu, kontroluje stop bit. `check_rx.py` žádá, aby
po první celé kopii textu byly všechny další bajty přesné kopie s platným stop bitem, aspoň 2
kopie a stejné odstupy. Výsledky (`sim/out_suite.txt`):

| scénář | popis | smetí před 1. kopií | kopie / začátky [ms] | výsledek |
|---|---|---|---|---|
| base | start z nul | 0 B | 2: 499,278; 998,482 | PASS |
| zeros50 | všechny RAM 50 taktů nuly | 0 B | 2: 499,282; 998,486 | PASS |
| zeros400 | všechny RAM 400 taktů (33 µs) nuly | 0 B | 2 | PASS |
| zrand7 | každá RAM jinak dlouho nuly (161/359/350/366/270 taktů) | 0 B | 2 | PASS |
| rand1 | náhodné počáteční registry všech RAM + IO | 2 B `H\xf8` | 3: 389,3; 888,5; 1387,7 | PASS |
| rand2 | dtto | 0 B | 3 | PASS |
| rand3 | dtto | 11 B (useknutá zpráva) | 3 | PASS |
| upset | v 600,123 ms náhodně přepsány registry všech RAM | 1 B `\xfc` | 2: 879,2; 1378,4 | PASS |

Odstup kopií je vždy 499,204 ms. Text přijatý z bitstreamu: `b'Hello, world!\r\n'`.
Kontrola kontroly: `check_rx.py --text 'Hello, World!\r\n'` nad stejným logem → FAIL.

RTL simulace (`sim/run_rtl.sh`, zeros=50): stejné časy (499,282 ms), PASS.

### c) Fmax
- nextpnr (po routování): **199,12 MHz** (PASS at 12 MHz)
- icetime `-d up5k`: **6,92 ns (144,52 MHz)** — započítává statickou cestu z pull-up pinu.

## Co nefungovalo / slepé uličky

- Konstanty `1'b1`/`1'b0` i nezapojené piny → 2 LC (viz c1, c2).
- Nebuzená síť `$PACKER_GND_NET` → yosys z ní udělá konstantu 0 → 1 LC (c4).
- `yosys-config --datdir` v této instalaci vrací nesmyslnou cestu (`C:/Program Files/Git/yosyshq/...`),
  skripty proto berou `cells_sim.v` přímo z `tools/oss-cad-suite/share/yosys/ice40/`.
- iverilog bez `-g2012` nezná výchozí hodnoty portů v `cells_sim.v` → kompiluje se s
  `-DNO_ICE40_DEFAULT_ASSIGNMENTS`.
- Původní verze měla TX přímo z `RDATA` → po startu na pinu 0 (krátký break). Nahrazeno
  invertovaným registrovaným IO výstupem.
- Režim 512×8 (9 adresových bitů, TX zakódovaný v kódu stavu) by ušetřil paměť E, ale mapování
  bitů v tomto režimu znám jen z modelu yosys; zůstal jsem u nejlépe zdokumentovaného 256×16.

## Piny (ověřeno v wuxx/icesugar: `src/common/io.pcf` a `schematic/iCESugar-v1.5.pdf`)

- clk = 35 (IOT_46B_G0, ICE_CLK z MCO STM32 přes jumper **J1**) — potvrzeno.
- TX = 6 (IOB_13B → **J5** → UART3_RX iCELinku), RX = 4 (IOB_8A) — potvrzeno; J5 musí být osazen.
- RGB LED 39/40/41 (RGB0–2, anody na 3V3 přes 470R a J6, aktivní v nule) — potvrzeno; barvy podle
  `io.pcf`: B=39, R=40, G=41 (picosoc pcf je uvádí jinak). V designu nezapojené → open-drain piny
  v klidu → zhasnuto.
- one_pin = 13 (FLASH_IO3/HOLD#, 10k pull-up na desce).

## Rizika pro reálný hardware

- **Inverze IO registru:** cells_sim.v modeluje `pin = !reg` (po startu 1), icebox_vlog
  `reg <= !D` (po startu 0 na 1 takt = 83 ns, testbench to vidí jako odmítnutý glitch).
  Která verze platí v křemíku, nevím; v obou případech je případný impuls ≤ 1 takt, UART ho
  ignoruje. Předpokládám, že IO registr je po konfiguraci 0 (neověřeno na HW).
- **Délka „nulového“ období BRAM** po konfiguraci: otestováno do 400 taktů (33 µs) a v náhodné
  kombinaci; delší období jen posune start, správnost nemění (díky IO inverzi to už nevytváří
  break). Domněnka: skutečné období je kratší.
- **Pin 13 jako zdroj jedničky:** když by ho cokoli stáhlo k zemi (např. flash v QSPI režimu —
  po konfiguraci ale nikdo flash neřídí), D a E se zastaví a TX zůstane v klidu. Jinak
  nevyužité vstupy, které nejsou na PMOD: pin 12 (FLASH_IO2, také 10k pull-up).
- Interní pull-up `PULLUP=1` na pinu 13: nextpnr ho přijal bez varování; HW neověřeno (vnější 10k pull-up podle schématu je tam tak jako tak).
- Jumpery J1 (hodiny) a J5 (UART) na desce musí být nasazené. Baud 115 384,6 (+0,16 %).
- Nic se nenahrávalo do desky; vše výše je simulace a analýza bitstreamu.

## Dodatek: ověření na skutečné desce (10. 12. 2026, 18:56)

Tento oddíl je novější než zbytek poznámek; kde výše stojí, že se do desky nic nenahrávalo, platí tento dodatek.

- `build/hello.bin` (sha256 d0d32722…b712) zkopírován na disk iCELink (`E:`), `FAIL.TXT` nevznikl.
- COM12, 115200 8N1. První záznam `hw/com12_raw.bin` (263 B) začíná výpisem programátoru (`@init`, `@cdone:1`, `@reset`, `@cdone:0`, `@prog […]`, `<OVERFLOW>`) a smetím z doby nahrávání, pak jde text.
- Čistý záznam `hw/com12_clean_20s.bin`: 600 B za 20,011 s = 40 kopií `Hello, world!\r\n`, žádný bajt navíc. Odhad periody 500,3 ms (měřeno stopkami PC; simulace 499,204 ms).
- Co tím je potvrzeno: pin 13 s pull-upem funguje jako zdroj jedničky, jumpery J1 a J5 jsou nasazené, most iCELinku přenáší 115200 Bd.
- Co z toho vyčíst nejde: průběh prvních taktů po konfiguraci (délka nulového období pamětí, stav IO registru) – začátek záznamu překrývá výpis programátoru. Jeden kus, pokojová teplota, desítky sekund běhu.
