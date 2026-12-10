# Schválené nápady – malé FPGA pro bastlíře

Schváleno 10. 12. 2026. Dělá se vždy jeden; další až po tom, co je zadavatel s předchozím spokojen. Pořadí: 1, 4, 2, 3.

Společné podmínky:
- Deska: iCESugar s iCE40UP5K-SG48, programátor iCELink (disk `E:`, COM12). Flash smí být přepsána.
- Toolchain: hotové binárky v `tools/` (OSS CAD Suite, záloha YoWASP), nic se nekompiluje ani neinstaluje do systému.
- Hlavní model jen rozděluje práci a zpracovává výstupy; kód píší subagenti (Opus, Sonnet, Haiku).
- Každé téma: 60 minut, vlastní adresář, záznam v `JOURNAL.md`, na konci `REPORT.md`.

## 1. Hello world bez jediného hradla (první v pořadí)

Návrh, který po UARTu vysílá „Hello, world!“ a po place & route nepoužije žádnou logickou buňku, jen blokové paměti zapojené jako stavové automaty (výstup paměti adresuje ji samu). Jedna paměť dělí 12 MHz na 115 200 Bd, druhá drží zprávu.

- Výstup: bitstream, zdroják, záznam z COM12 ze skutečné desky, stránka s vysvětlením; případně žebříček dalších věcí bez LUT (blikač, melodie, čítač).
- Kritérium zahození: když do 15 minut nevyjde nula buněk, otázka se mění na „kolik nejméně“.
- Rizika: konstanta 1 stojí v nextpnr buňku; paměť po konfiguraci chvíli vrací nuly.
- Novost netvrdit (ROM jako automat je učebnicová věc).

## 4. Který procesor se vejde na kterou desku (druhý v pořadí)

Zhruba dvanáct volně dostupných jader (6502, Z80, 8080, SERV, PicoRV32, FemtoRV a další) přeložených pro HX1K, UP5K, HX8K a GW2A-18 (Tang Primer 20K). U každého počet buněk, pamětí a Fmax; bonus: kolikrát rychleji než originál běží.

- Riziko: je to tabulka, dílčí srovnání existují. Hledat pointu (co se nevejde, kde je zlom).

## 2. Kolik váš čip doopravdy snese (třetí v pořadí)

Kruhové oscilátory různých délek na skutečné desce, kmitočet měřený proti 12 MHz a posílaný po UARTu; srovnání s časovým modelem nástrojů. Výsledek: jak velká rezerva je v hlášce „max X MHz“.

- Kritérium zahození: když do 20 minut nepotečou data z desky.
- Rizika: nástroje se brání kombinačním smyčkám; jeden kus není statistika.

## 3. Loterie se seedem (čtvrtý v pořadí)

Stejný návrh rozmístěný se stovkami seedů na iCE40 a GW2A-18, čtyři typické návrhy. Výsledek: rozdělení Fmax a pravidlo, kolik seedů má smysl zkusit.

- Známo z rešerše: rozptyl 2–11 % podle návrhu, nejlepší ze čtyř seedů asi +3 %; histogram ani pravidlo nenalezeny.
- Potřebuje nativní nextpnr (WASM je pomalý).

## Vyřazeno

- 5. FPGA bez instalace (stránka s překladem v prohlížeči) – zadavatel už má hotové.
