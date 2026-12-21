---
id: tabular-figures
title: Tabulkové číslice
summary: Stejně široké číslice usnadňují zarovnání hodnot ve sloupcích.
category: Praktické tipy
order: 60
links:
- OpenType | https://learn.microsoft.com/en-us/typography/opentype/spec/features_pt | pnum, tnum, onum
- Practical Typography: Numbers | https://practicaltypography.com/ | Anglicky
---
Proporcionální číslice mohou mít různou šířku. Jednička bývá užší než osmička. Ve **sloupcích čísel** je ale potřeba, aby všechny byly stejně široké a pod sebou lícovaly.

OpenType k tomu má vlastnost **tnum** (tabulkové číslice). Opačná je **pnum** (proporcionální). Jiná dvojice je **lnum** a **onum**: verzálkové číslice (stejně vysoké jako velká písmena) a **skákavé** číslice, česky také minuskové, které mají různou výšku a některé zasahují pod účaří. Šířka a kresba jsou dvě nezávislé vlastnosti. Písmo může nabízet i tabulkové skákavé číslice.

## Kdy co

- Tabulky, ceníky, faktury, tabulkové kalkulátory: **tabulkové**.
- Plynulý text s čísly: **proporcionální**, v knižním textu často **skákavé**.
- Datumy a časy v seznamech: tabulkové.

Aplikace musí umět OpenType vlastnosti zapnout. Glyfontix zobrazí náhled s vybranou vlastností.

![Tabulkové číslice stojí v sloupcích pod sebou|proporcionální|tabulkové](figure:numerals)

[Ukázat písma s tabulkovými číslicemi](glyfontix:filter?feature=tnum&sample=0123456789%201%C2%A0111%C2%A0111)

[Ukázat písma se skákavými číslicemi](glyfontix:filter?feature=onum&sample=0123456789)
