# Čítač 0000–9999 bez jediného hradla

Rozšíření `../hello`: po UARTu 115200 8N1 posílá řádky `0001\r\n`, `0002\r\n`, … `9999\r\n`,
`0000\r\n`, … — 4,01 řádku/s (perioda 225 × 128 bitových dob = 249,6 ms). LED na pinu 39
(jedna barva RGB, aktivní v nule) bliká nejnižším bitem jednotek (svítí při sudé hodnotě).
Konstanty (1 z pull-up pinu 13 jako síť `$PACKER_VCC_NET`, 0 z `RDATA[15]`), invertovaný
registrovaný TX v `SB_IO` a D/P1/P2/M převzato beze změny principu z `../NOTES.md`.

```
Info:          ICESTORM_LC:       0/   5280     0%
Info:         ICESTORM_RAM:      15/     30    50%
Info:                SB_IO:       4/     39    10%
Info:                SB_GB:       1/      8    12%
Info: Max frequency for clock 'clk$SB_IO_IN_$glb_clk': 137.01 MHz (PASS at 12.00 MHz)
```
(`build/nextpnr.log`). `check_asc.py build/citac.asc`: 0 použitých LC, 15 RAM s obsahem.
icetime: `Total path delay: 8.48 ns (117.89 MHz)`. `build/citac.bin` 104 090 B,
sha256 `4a876b40…950b9ce6`. Nic nenahráno do desky.

## Soubory
| soubor | co |
|---|---|
| `gen_rom.py` | obsah všech 15 pamětí → `rom_init.vh` (`--n1/--n2` = perioda řádku) |
| `citac.v`, `citac.pcf` | top (makro `RAM(...)` = SB_RAM40_4K 256×16 se zápisem vypnutým bitem 15) |
| `build.sh` | gen → yosys → nextpnr → kontrola LC=0 → check_asc → icepack; `N1 N2 OUT` |
| `sim/tb.v`, `sim/check_lines.py`, `sim/map_rams.py`, `sim/run_sims.sh` | post-PnR simulace |

## Paměti (všechny 256×16, RCLK = 12 MHz, slovo[a] = {výstupy(next), next})
| paměť | RCLKE & RE | adresa | výstupy |
|---|---|---|---|
| D | 1 & 1 | stav | [8] tick (1 takt z 104) |
| P1 | tick & 1 | stav | [8] carry (stav 224) |
| P2 | tick & carry | stav | [8] trig (stav 127) |
| E (tabulka) | 1 & 1 | {c2is9, c1is9, c0is9, parked, trig, carry} | [0] en = !parked \| trig&carry, [1] go0 = parked&trig&carry, [2] go1 = go0&c0is9, [3] go2 = go1&c1is9, [4] go3 = go2&c2is9 |
| C0..C3 (číslice) | tick & 1 | {go_k, stav[3:0]} | [3:0] hodnota, [8] is9, [9] LSB (LED), [11:10] = k (jen aby šly tabulky v .asc rozlišit) |
| M (sekvencer) | tick & en | stav | stavy 1..60 = 6 znaků × 10 bitů, 61 = PARK; [8] pevný NOT TX, [9] parked, [10] isdig, [12:11] pozice číslice, [14:13] index bitu |
| S0..S3 (tabulka) | 1 & 1 | {pos, bitidx, číslice_k} | [0] = (pos==k) & číslice_k[bitidx] |
| X (tabulka) | 1 & 1 | {isdig, NOT TX pevný} | totéž o takt později |
| F (tabulka) | 1 & 1 | {isdig, fix, s3..s0} | [8] NOT TX = isdig ? !(s0\|s1\|s2\|s3) : fix → IO registr TX |

Znak číslice = 0x30 + d: bity 0–3 jsou bity číslice (isdig=1), bity 4–7 a start/stop pevné z M.
Pozice 3 (tisíce) jde první.

## Časování
- Přenosy: číslice krokují na stejném ticku, kdy M opouští PARK (go_k z E, okno go je
  carry → 104 taktů posunutých o 1 takt latence E, obsahuje přesně jeden tick). go1..go3 se
  počítají ze **starých** is9 → synchronní přenos bez zvlnění, 0009→0010 i 9999→0000 na jednom ticku.
  Číslice se mění ~1 bitovou dobu před prvním bitem číslice (mezitím jde start bit).
- Cesta k TX: M (hrana ticku) → S, X (+1 takt) → F (+2) → IO registr (+3). S i X mají stejnou
  latenci, takže pevné bity a bity číslic se přepínají ve stejném taktu (žádné jednotaktové
  zákmity na hranách bitů). Konstantní zpoždění 3 takty z 104 je pro UART bez významu.
- LED je neregistrovaný výstup SB_IO z C0[9].

## Samozotavení
- D, P1, P2 jako hello (z libovolného kódu do ≤1 kroku v cyklu), E/S/X/F bezstavové (1 takt).
- M: z libovolného kódu do PARK ≤ 60 kroků, start jen na trig&carry → nejvýš jedna zkomolená řádka.
- Číslice: **první verze nefungovala**: C_k krokovala jen při go_k (RE = go_k), takže neplatný
  kód (10–255) z náhodného stavu přežil, dokud nepřišel přenos (simulace rand1: řádky `7?33`,
  `7?34`, …; rand2 `?:03`…). Oprava: C_k čte **každý tick** (RE = 1), go_k je adresový bit
  (0 = drž normalizovaný stav, 1 = krok), kódy 10–15 → 0. Výstupní registr (i is9 pro E) se tak
  obnovuje každou bitovou dobu; náhodný obsah zmizí do 1 bitové doby.
- Po startu (vše 0) je první řádka `0001`.

## Ověření (spuštěno)
Post-PnR: `icebox_vlog` z .asc → iverilog s `cells_sim.v`; `map_rams.py` přiřadí `ram40_X_Y`
tabulkám podle obsahu v .asc. `check_lines.py` zahodí část před prvním CRLF, nejvýš `--bad`
zkomolených řádek, zbytek musí být `NNNN` po sobě o +1 (mod 10000).

1. **Zrychlená varianta** (`sh sim/run_sims.sh`: tentýž design, jen N1=10, N2=8 → 0,693 ms/řádek,
   21 ms simulace, vlastní build `build_fast/`, také LC 0 / RAM 15). Výsledek:
   | scénář | řádek | první – poslední | výsledek |
   |---|---|---|---|
   | base (vše 0) | 28 | 0002 – 0029 (obsahuje 0009→0010) | PASS |
   | +start=9990 (předvolba registrů číslic) | 28 | 9992 – 0019 (9999→0000) | PASS |
   | +start=95 | 28 | 0097 – 0124 (0099→0100) | PASS |
   | rand1/2/3 (náhodné registry všech 15 RAM) | 28/27/28 | 7036…, 0034…, 6532… | PASS, 0 přeskočených řádek |
   | upset v 7,3 ms (náhodné přepsání všech registrů) | 16 po upsetu | 6133 – 6148 | PASS |
   LED v base: 31 přechodů za 21 ms (≈ 1 za řádek).
   (Čísla „první“ jsou až po zahozené části před prvním CRLF.)
2. **Skutečná perioda** (`build/`, 1,3 s simulace, ~2,3 min běhu): řádky `0001`–`0005` v časech
   249,68 / 499,28 / 748,88 / 998,48 / 1248,08 ms (odstup 249,6 ms), stop bity OK, PASS.

## Neověřeno
- Na desce neběželo (nic se nenahrávalo).
- Scénář „RAM čte prvních N taktů nuly“ (`+zeros` z hello) jsem tu nepouštěl; argument je stejný
  jako u hello plus to, že číslice se obnovují každý tick.
- Přenos do tisíců ověřen jen předvolbou registrů v simulaci (9990→0019), ne během od nuly.
- Pin LED: 39 dle zadání; která barva to je, ani open-drain chování jsem neověřoval.

## Dodatek: deska a doplněné simulace (10. 12. 2026, 19:05–19:15)

Tento oddíl je novější než zbytek poznámek; kde výše stojí, že návrh na desce neběžel nebo že scénář s nulami nebyl puštěn, platí tento dodatek.

- `build/citac.bin` (sha256 4a876b40…9ce6) nahrán do iCESugar zkopírováním na disk iCELink, `FAIL.TXT` nevznikl.
- `hw/com12_citac_30s.bin`: 720 B = 120 řádků 0046 až 0165, všechny po jedné, včetně 0099→0100.
- `hw/com12_citac_270s.bin`: 6 486 B za 270,004 s = 1 081 řádků 0259 až 1339, všechny po jedné, včetně 0999→1000. 249,8 ms na řádek (simulace 249,6 ms).
- Přetečení 9999→0000 na desce zachyceno není.
- Simulace s nulami po startu (`sim/run_zeros.sh`, `sim/out_zeros.txt`): z50, z400, zrand1, zrand2 – vše PASS, žádný zkomolený řádek. Kontrola účinnosti (`+probe`): při vnucených nulách čtou paměti D a M 0000 a první sestupná hrana TX se posune o 4 167 ns (50 taktů), resp. 33 334 ns (400 taktů).
- Původní sada `sim/run_sims.sh` po úpravě testbenche znovu celá PASS (`sim/out_sims_rerun.txt`); u scénářů rand2 a upset je jeden chybný stop bit, což kritérium připouští.

