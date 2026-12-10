# JOURNAL

## Téma 1: Hello world bez jediného hradla

Start 10. 12. 2026 18:33, konec nejpozději 19:33.

### Před startem (návrh témat)

- Zadavatel jako „grantová komise“ chtěl pět návrhů pro bastlíře s malými FPGA (iCE40, Tang Primer 20K).
- Průzkum: v `_experiments` není žádné FPGA téma. Na USB nalezen programátor iCELink (1d50:602b, disk `E:`, COM12) – zadavatel potvrdil iCESugar s iCE40UP5K a dovolil přepsat flash.
- Sonda syntézy před schválením neproběhla (instalaci nástrojů zablokoval klasifikátor oprávnění; správně, před schválením jen orientační průzkum). Premisa „nula buněk“ je tedy při startu neověřená.
- Schváleno: témata 1, 4, 2, 3 v tomto pořadí, páté má zadavatel hotové. Zápis v `IDEAS.md`.
- Podmínka zadavatele: hlavní model nekóduje, jen rozděluje práci; kód píší subagenti (Opus, Sonnet, Haiku).

### 18:33 Rozdělení práce

- Sonnet: stáhnout OSS CAD Suite do `tools/` (záloha YoWASP přes pip), ověřit nástroje, kouřový test blikače. Důvod volby: nativní binárky, obsahuje i simulátor; nic se nekompiluje.
- Opus: návrh a kód v `01-hello-bez-hradla/` – dvě paměti SB_RAM40_4K jako automaty, generátor obsahu, post-PnR simulace. Zadaná rizika: konstanta 1 jako LUT, nuly z paměti po konfiguraci (automaty musí být samozotavné), ověření pinů v repozitáři desky.
- Oba běží souběžně; návrhář čeká na toolchain. Nahrání do desky až po simulaci post-PnR netlistu.
- Kritérium zahození: nula buněk do zhruba 15 minut od hotového toolchainu, jinak otázka „kolik nejméně“.

### Toolchain hotov (hlášení subagenta Sonnet, čas zápisu viz níže)

- OSS CAD Suite 20261209 v `tools/oss-cad-suite/`. Stažení 590 MB za 72 s, rozbalení 24 s, na disku 1 985 MB. Obava z hodiny spálené na toolchain se nepotvrdila.
- Odchylka od zadání: release z 10. 12. nemá balík pro Windows, použit release z 9. 12.; je to `.tgz`, ne samorozbalovací `.exe`.
- Ověřeno spuštěním: yosys 0.71+220, nextpnr-ice40 0.11.1-147, nextpnr-himbaechel (jen `--version`), icepack, icetime, icebox_vlog, iverilog 14.0 (devel), vvp.
- Kouřový test: blikač pro UP5K-SG48 přeložen až do `blink.bin` (104 090 B), nenahráno.
- Neověřeno: celý řetězec pro Gowin (`gowin_pack` nespuštěn) – týká se až témat 4 a 3.
- Záložní cesta YoWASP nebyla potřeba.
zapsáno 18:36

### 18:55 Návrh hotov (hlášení subagenta Opus, 22 minut práce)

- Výsledek: `ICESTORM_LC 0/5280`, `ICESTORM_RAM 5/30`, `SB_IO 3`, `SB_GB 1`, Fmax 199,12 MHz (nextpnr). Kritérium zahození splněno, otázka „kolik nejméně“ nebyla potřeba.
- Proti mému zadání (2–3 paměti) jich je pět: dělič 104, předdělička 225 a čítač 256 pro pauzu, bezstavová povolovací tabulka, zpráva. Pátou (tabulku) přidal subagent sám, aby zpráva startovala jen z klidového stavu.
- Konstanty: nextpnr vkládá buňku pro Vcc vždy, pokud v netlistu není síť `$PACKER_VCC_NET`. Jednička se proto bere z pinu 13 s pull-upem pojmenovaného tímto jménem, nula z bitu 15 pamětí. Pokusy, které nevyšly (2 LC, 1 LC), jsou v `exp/`.
- TX jde přes invertovaný registrovaný výstup SB_IO, v paměti je uložen negovaný bit – nulové slovo po startu dá klid linky.
- Simulace post-PnR netlistu (icebox_vlog + iverilog): 8 scénářů včetně nul z pamětí po startu a náhodných stavů, vše PASS, nejvýš jedna zkomolená zpráva.
- Vlastní kontrola: řádky využití jsem si v logu ověřil, sha256 bitstreamu sedí se zprávou.

### 18:56 Skutečná deska

- `hello.bin` zkopírován na `E:`, po 10 s žádný `FAIL.TXT`.
- COM12, 115200 8N1: přišel text „Hello, world!“. Na začátku záznamu je výpis programátoru (`@init`, `@cdone`, `@prog` – iCELink píše průběh nahrávání do téhož portu) a smetí z doby nahrávání. Záznam: `hw/com12_raw.bin`.
- Čistý záznam 20 s (`hw/com12_clean_20s.bin`): 600 bajtů = 40 kopií, žádný bajt navíc. Odhad periody 500,3 ms (simulace 499,2 ms; měřeno stopkami PC, rozdíl je v přesnosti měření).
- Nejistota z návrhu „přenese most 115200 Bd bez ztrát“ je tím vyřízena pro tento provoz (15 bajtů za půl sekundy).

### 18:58 Zbytek hodiny

- Opus (limit do 19:17): rozšíření `citac/` – desítkový čítač po UARTu, stále nula buněk. Důvod: pevný text je jen přehrávač; čítač ukáže, že z pamětí jde i počítání s přenosy. Povoleno zmenšit rozsah.
- Sonnet (limit 15 min): stránka `docs/index.html` s vysvětlením a interaktivní ukázkou paměti-automatu, fakta jen z `NOTES.md` a logů.

### 19:00 Stránka

- Sonnet dodal `docs/index.html` za 3 minuty, pak ji doplnil o čistý záznam z desky a opravil překryvy ve schématu podle snímků obrazovky. Tmavý režim a mobilní šířku po poslední opravě zkontroloval jen částečně.
- `NOTES.md` jsem doplnil dodatkem o ověření na desce (původní text tvrdil, že se nic nenahrávalo).

### 19:05 Čítač (hlášení subagenta Opus, 8 minut práce) a deska

- `citac/`: desítkový čítač 0000–9999 po UARTu, `ICESTORM_LC 0/5280`, `ICESTORM_RAM 15/30`, `SB_IO 4`, Fmax 137,01 MHz. Rozsah nebylo třeba zmenšit.
- Poučná chyba z vývoje: číslice krokující jen při přenosu si držela neplatný kód z náhodného startu; oprava – čte každý tick a přenos je adresový bit.
- Post-PnR simulace: sedm scénářů ve zrychlené variantě (včetně 0009→0010, 0099→0100, 9999→0000 z přednastavených stavů), ostrá perioda zkontrolována na pěti řádcích. Scénář „nuly po startu“ subagent u čítače nepouštěl.
- Deska: `citac.bin` nahrán, bez `FAIL.TXT`. Záznam 30 s (`citac/hw/com12_citac_30s.bin`): 119 úplných řádků 0047–0165, všechny po jedné, žádný chybný; 3,97 řádku/s.
- Rozhodnutí: pustil jsem na pozadí 4,5minutový záznam, aby zachytil přenos do tisíců (čítač dojde k 1000 asi 4 minuty po nahrání). Přetečení 9999→0000 by přišlo až za 41,6 minuty od nahrání, tedy po konci hodiny – na desce ho neověřím.
- Sonnet doplňuje na stránku oddíl o čítači.

### 19:11 Dlouhý záznam z desky

- `citac/hw/com12_citac_270s.bin`: 1 081 řádků 0259–1339 za 270 s, žádný chybný, přechod 0999→1000 zachycen. 249,8 ms na řádek proti 249,6 ms v simulaci.
- Oprava vlastní chyby: u třicetisekundového záznamu jsem zahodil první úplný řádek; správně je 120 řádků od 0046 (upozornil subagent, který si číslo přepočítal).
- Stránka doplněna o čítač a o přenos do tisíců. Sám jsem ověřil jen syntaxi skriptu a existenci odkazovaných souborů.

### 19:12 Simulace čítače s nulami po startu

- Sonnet doplnil čtyři scénáře, všechny PASS. Výsledek byl ale totožný s během bez nul, což mohlo znamenat prázdný test. Poslal jsem ho zpět pro důkaz účinnosti.
- Důkaz: při vnucených nulách čtou paměti 0000 a první hrana TX se posune přesně o 50, resp. 400 taktů. Test tedy prázdný není; shoda výstupu plyne z toho, že kontrola zahazuje první řádek a zbytek je jen posunutý v čase.
- Původní sada simulací po úpravě testbenche znovu prošla.

### 19:13 Konec tématu 1

- `REPORT.md` dokončen, dodatky v obou `NOTES.md`.
- Neuděláno: přetečení 9999→0000 na desce (přišlo by až po konci hodiny), start po konfiguraci na skutečném čipu, vlastní prohlídka stránky.
- Na desce zůstává nahraný čítač. Nic necommitováno, nic nezveřejněno.
- Další téma (4, procesory na desky) až po souhlasu zadavatele.

### 19:14 Zbývá 19 minut – změna plánu, téma neuzavírám předčasně

- Důkaz účinnosti testu s nulami přišel dřív, než jsem čekal, takže zbývající čas využívám v rámci tématu.
- Opus (limit 19:25): port prvního návrhu na iCEstick (iCE40HX1K), nejrozšířenější bastlířskou desku. Důvod: iCESugar má málokdo; návrh, který si lidé mohou přeložit pro svou desku, má pro komunitu větší cenu. Na hardwaru to neověřím (iCEstick tu není), jen překladem a simulací – bude to tak označeno.
- Sonnet: oprava stránky (nuly po startu u čítače už simulovány jsou).

### 19:18 Port na iCEstick (hlášení subagenta Opus, 4 minuty)

- `icestick/`: `ICESTORM_LC 0/1280`, `ICESTORM_RAM 5/16`, Fmax 236,13 MHz, simulace base a zeros400 PASS. Na hardwaru neběželo.
- Důležité zjištění: hlášení nextpnr může lhát. S výchozím seedem hlásil nulu, ale `check_asc.py` našel v bitstreamu 2 buňky (LUT jako průchod pro síť s jedničkou; nextpnr je nepočítá). Seedy 1–6 daly 0, 0, 1, 2, 2, 0. Build má pevný seed 1.
- Důsledek pro dřívější výsledky: tvrzení „nula buněk“ u obou návrhů pro UP5K stálo i na `check_asc.py`, ne jen na logu. Přeměřil jsem sám všechny tři `.asc`: hello 0 buněk / 5 RAM, čítač 0 / 15, iCEstick 0 / 5.
- Slabé místo portu: číslo pinu 78 (PMOD, zdroj jedničky) měl subagent z paměti. Sonnet ho ověřuje proti veřejnému pcf a doplňuje stránku.

### 19:19 Uzavření tématu 1

- Pin 78: oficiální `icestick.pcf` v icestorm piny PMOD neobsahuje; potvrzení je z `pinout.json` projektu Icestudio (PMOD1 = 78). Schéma Lattice neověřeno, na stránce je to tak napsáno.
- Stránka doplněna o čtvrtý zádrhel (hlášení nextpnr nestačí) a oddíl o iCEsticku. Po posledních dvou úpravách ji subagent neotevřel v prohlížeči, prošla jen kontrola syntaxe skriptu; sám jsem ověřil existenci odkazovaných souborů.
- `REPORT.md` dokončen. Na desce zůstává nahraný čítač. Nic necommitováno, nic nezveřejněno.
- Další téma (4, procesory na desky) až po souhlasu zadavatele.
