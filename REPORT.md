# REPORT – Téma 1: Hello world bez jediného hradla

10. 12. 2026, 18:33–19:33. Deska iCESugar (iCE40UP5K-SG48), toolchain OSS CAD Suite 20261209.

## Co jsem si vybral a proč

Zadavatel jako „grantová komise“ chtěl návrhy pro bastlíře s malými FPGA. Z pěti návrhů schválil čtyři (`IDEAS.md`) a tento šel první. Vybral jsem ho, protože má pointu na jednu větu – FPGA vysílá „Hello, world!“ a nepoužívá žádnou logickou buňku – a protože se dal ověřit na desce, která byla zapojená v počítači.

Princip: bloková paměť s registrovaným výstupem, který je přiveden zpět na její adresu, je stavový automat. Obsah paměti je přechodová tabulka. Novost netvrdím, ROM jako automat je učebnicová technika; konkrétní provedení pro iCE40 jsem při rešerši nenašel.

## Co vzniklo

Vše je v `01-hello-bez-hradla/`.

- **Návrh** (`hello.v`, `gen_rom.py`, `hello.pcf`, `build.sh`): pět pamětí 256×16. Dělič 104 pro 115 200 Bd, předdělička a čítač pro půlsekundovou pauzu, bezstavová povolovací tabulka a paměť se zprávou. Text a perioda se mění parametrem generátoru (nejvýš 25 znaků, 568 ms).
- **Využití po place & route:** 0 logických buněk z 5 280, 5 pamětí z 30, 3 IO, 1 globální buffer. Fmax 199,12 MHz podle nextpnr.
- **Kontrola bitstreamu** (`check_asc.py`): čte přímo `.asc` a hledá použité buňky; na pokusu se dvěma buňkami je najde.
- **Simulace netlistu po place & route** (`sim/`): osm scénářů včetně nul z pamětí po startu a náhodných počátečních stavů, všechny prošly, nejvýš jedna zkomolená zpráva.
- **Skutečná deska** (`hw/`): 40 kopií zprávy za 20 s, žádný bajt navíc.
- **Stránka** (`docs/index.html`): vysvětlení s interaktivní ukázkou paměti, která adresuje sama sebe, a schématem pěti pamětí. Obsahuje i čítač, port na iCEstick a seznam neověřeného.
- **Poznámky** (`NOTES.md`): stavové diagramy, formát slov, čísla z logů, rizika.

### Rozšíření: čítač bez buněk

V `01-hello-bez-hradla/citac/`. Pevný text je jen přehrávač, proto druhý návrh počítá: vypisuje čtyřmístné desítkové číslo 0000–9999, zhruba čtyři řádky za sekundu, a nejnižším bitem bliká LED.

- **Využití:** 0 logických buněk z 5 280, 15 pamětí z 30, 4 IO. Fmax 137,01 MHz podle nextpnr.
- **Zapojení:** čtyři paměti jako desítkové číslice, tabulka počítající přenosy, sekvencer řádku, čtyři paměti vybírající bit k odeslání a dvě pomocné na srovnání časování; dělič a pauza jsou převzaté z prvního návrhu.
- **Simulace po place & route:** sedm scénářů ve zrychlené variantě, včetně přechodů 0009→0010, 0099→0100 a 9999→0000 z přednastavených stavů.
- **Nuly po startu:** čtyři další scénáře (50 a 400 taktů, dvakrát náhodně pro každou paměť zvlášť) prošly bez zkomoleného řádku. Že vnucené nuly v simulaci opravdu působí, je doloženo: první hrana na TX se posune přesně o 50, resp. 400 taktů.
- **Deska:** 1 081 řádků za 270 s (0259 až 1339), všechny po jedné, žádný chybný, včetně přechodu 0999→1000. Na řádek vychází 249,8 ms, simulace dává 249,6 ms.

### Port na iCEstick (jen překlad a simulace)

V `01-hello-bez-hradla/icestick/`. První návrh přeložený pro iCE40HX1K-TQ144, nejrozšířenější bastlířskou desku: 0 logických buněk z 1 280, 5 pamětí z 16, Fmax 236,13 MHz. Simulace po place & route prošla v základním scénáři i se 400 takty nul po startu. **Na hardwaru to neběželo**, iCEstick tu nebyl.

## Co bylo těžší, než jsem čekal

- **Konstanty.** nextpnr vloží za logickou jedničku buňku vždy, pokud netlist neobsahuje síť jménem `$PACKER_VCC_NET`. Návrh proto tímto jménem pojmenovává síť z pinu 13 s pull-upem. Nula se bere z bitu 15 pamětí, který je ve všech slovech nulový. Čtyři dřívější pokusy skončily na dvou nebo jedné buňce (`exp/`).
- **Hlášení nextpnr nestačí.** Na HX1K s výchozím seedem nextpnr hlásil nula buněk, ale v bitstreamu byly dvě: router si vzal LUT jako průchod pro síť s jedničkou a do statistiky je nepočítá. Ze seedů 1–6 vyšlo v bitstreamu 0, 0, 1, 2, 2, 0 buněk. Rozhodčím proto musí být kontrola přímo z `.asc`. Všechny tři bitstreamy jsem jí na konci sám přeměřil, mají nulu.
- **Počet pamětí.** Odhadoval jsem dvě až tři, je jich pět. Pauza mezi zprávami a start zprávy jen z klidového stavu stojí tři paměti navíc.
- **Start.** Paměť po konfiguraci chvíli vrací nuly, takže každý automat se musí z libovolného stavu vrátit do cyklu. Generátor to hlídá assertem.

## Co nefungovalo nebo zůstalo neověřeno

- Sonda premisy před schválením neproběhla; instalaci nástrojů tehdy zablokovala kontrola oprávnění. Premisa se ověřila až v běhu.
- `icebox_stat` hlásí šest pamětí místo pěti. Podle subagenta je to chyba jeho počítání na UP5K; sám jsem to neověřoval.
- Z desky nejde vyčíst průběh prvních taktů po konfiguraci (délka nulového období, stav IO registru), protože programátor do téhož sériového portu vypisuje průběh nahrávání.
- Port na iCEstick závisí na pevném seedu a na pinu 78 jako zdroji jedničky jen s vnitřním pull-upem. Že pin 78 patří ke konektoru PMOD, potvrzuje soubor s piny v projektu Icestudio (PMOD1 = 78); schéma od Lattice nikdo z nás neotevřel.
- Jeden kus, pokojová teplota, nejvýš pět minut souvislého běhu.
- Přetečení čítače 9999→0000 na desce zachyceno není (přišlo by po 41,6 minuty), jen v simulaci.
- Stránku jsem sám neprohlížel; subagent ji zkontroloval na snímcích, ale tmavý režim a mobilní šířku jen částečně.

## Jak se pracovalo

Hlavní model nekódoval. Toolchain a stránku dělal Sonnet, návrh a rozšíření Opus. Sám jsem jen zadával, kontroloval logy, nahrál bitstream na desku a četl sériový port.

Toolchain: stažení 590 MB trvalo 72 s, rozbalení 24 s. Návrh včetně simulací zabral Opusu 22 minut, čítač 8 minut, port na iCEstick 4 minuty.

Subagent opravil i moji chybu: u třicetisekundového záznamu čítače jsem zahodil první úplný řádek a uvedl 119 řádků místo 120.

## Čemu bych se věnoval další hodinu

- **Start po konfiguraci na skutečném čipu.** Je to jediná část, kterou deska nepotvrdila. Šlo by ji změřit logickým analyzátorem na TX, nebo návrhem, který si první takty sám zaznamená do další paměti a pak je vypíše.
- **Přetečení 9999→0000 na desce.** Stačí nechat čítač běžet 42 minut a zaznamenávat.
- **Generátor automatů z popisu.** Oba návrhy mají obsah pamětí psaný ručně v Pythonu. Malý překladač „stavový automat → paměti“ by z hříčky udělal nástroj, se kterým si bastlíř postaví vlastní věc bez buněk.
- **Kde je hranice.** Zbývá 15 pamětí. Vešel by se do nich přijímač UART, jednoduchý procesor s mikrokódem v paměti, nebo aspoň hodiny s časem?
- **iCEstick naživo a čítač na HX1K.** Port prvního návrhu ověřit na skutečném iCEsticku. Čítač má 15 pamětí a HX1K jich má 16, takže by se měl vejít; neověřeno.
- **Zbavit se závislosti na seedu.** Zjistit, proč router na HX1K občas sáhne po průchozí LUT, a zabránit tomu umístěním, ne losem.

