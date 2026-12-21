---
id: czech-spaces
title: Mezery: obyčejná, pevná, úzká i vlasová
summary: Různé šířky mezer a kdy které použít.
category: Čeština
scope: language
order: 94
links:
- Unicode UAX #14 | https://www.unicode.org/reports/tr14/ | Line breaking
- Knihy a typografie | https://www.book-design.eu/portfolio/knihy-a-typografie.html | Martin Pecina, Host (3. vydání 2017)
- Typomil | https://typomil.com/category/typografie/ | Blog Martina Peciny o typografii a češtině
- Typokniha | https://typokniha.cz/ | Filip Blažek
- Typofix | https://typofix.org/ | Doplňuje pevné mezery v textu
---
Mezera není jen mezera. Má šířku a rozhoduje, jestli se na ní smí zalomit řádek.

| Mezera | Unicode | Šířka | Zalomení |
| --- | --- | --- | --- |
| obyčejná | U+0020 | podle písma | ano |
| pevná | U+00A0 | jako obyčejná | ne |
| úzká pevná | U+202F | podobná tenké | ne |
| tenká | U+2009 | asi pětina (někdy šestina) čtverčíku | ano |
| vlasová | U+200A | tenčí než tenká | ano |
| půlčtverčíková | U+2002 | půl čtverčíku | ano |
| čtverčíková | U+2003 | celý čtverčík | ano |
| číslicová | U+2007 | šířka číslice | ne |

## Pevná mezera

Na Macu **⌥ Mezerník**. Dává se:

- za jednopísmenná slova (k, s, v, z, o, u, a, i),
- mezi číslo a jednotku, značku nebo měnu: 20 °C, 5 kg, 10 %, 500 Kč. Správně je **5 kg**, ne ~~5kg~~.
- ve zkráceném datu (1. 1. 2026) a u řadových číslovek (3. vydání),
- mezi titul nebo iniciálu a příjmení,
- před pomlčku, která je pauzou.

V ručně psaném HTML můžete pevnou mezeru vložit entitou `&nbsp;`, například `v&nbsp;Praze`. V běžném textovém editoru vložte přímo znak **U+00A0**.

## Úzká a tenká mezera

Pro jemnější odstup: tisíce v číslech (1 000 000, tenká mezera se doporučuje pro jednotky SI), kolem znaku × v rozměrech, před jednotkou, kde plná mezera působí děravě. Úzká pevná mezera má podobnou šířku jako tenká, ale nezalamuje se. Šířka tenké mezery se při sazbě může upravovat, kdežto šířku ostatních pevně určuje písmo.

## Vlasová mezera

Nejtenčí. Odděluje sousedící znaky, aby se nelepily, například dvojici dvojité a jednoduché uvozovky. Podle ÚJČ se v takovém případě používá **tenká** mezera nebo úprava rozestupu.

## Čtverčíková a číslicová

Čtverčíková a půlčtverčíková mezera se používají k odsazení a v pevných výpisech. **Číslicová** má šířku číslice a hodí se ke zarovnání čísel pod sebou.

## Jak je poznat a vložit

Většina aplikací umí zobrazit skryté znaky. Samotné mezery se vkládají z Emoji a symboly (⌃⌘Space) nebo z klávesnice (⌥ Mezerník pro pevnou). Glyfontix v kartě písma ukáže, které z těchto znaků písmo obsahuje.

Postup pro macOS, Windows a Linux najdete v oddílu **Jak vložit speciální znaky** v článku **Čísla, jednotky a značky**.

[Otevřít seznam písem](glyfontix:workspace?name=fonts)
