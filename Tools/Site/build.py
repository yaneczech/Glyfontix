"""Builds site/index.html (English) and site/cs/index.html (Czech). Run: python3 Tools/Site/build.py"""
import html, os
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REPO="https://github.com/yaneczech/Glyfontix"
import re as _re
VER=_re.search(r'MARKETING_VERSION = ([\d.]+);',open(ROOT+'/Glyfontix.xcodeproj/project.pbxproj').read()).group(1)
L={}
L['en']=dict(
 lang='en', path='', other='cs/', other_label='Česky', css='', title='Glyfontix: the font manager you deserve and desire',
 desc='Glyfontix is a free, open font manager for macOS. Every family is a live card set in the font itself. Switch fonts on with one click, search like a typographer, pair and compare.',
 nav=[('#features','Features'),('#tour','Tour'),('#care','Privacy'),(REPO+'/blob/main/docs/MANUAL.md','Manual')],
 kicker='Free font manager for macOS',
 h1='The font manager you deserve and desire.',
 lead='Find the right typeface in seconds, switch it on with one move. No subscription, no freemium, no catch.<br>Just free.',
 dl='Download for macOS', gh='View on GitHub',
 fine='Version <span data-version>'+VER+'</span> · macOS 14 Sonoma or later · free and open source (GPL v3)',
 why_h='Choose by seeing. Activate by dropping.',
 why=[('palette', 'See it, don’t guess it', 'Every card is a live specimen, set in a sentence in a language the font fully covers, or in your own text.'), ('folder-sync', 'Activate where you already are', 'Drop fonts or whole folders on the Dock icon, or choose Activate with Glyfontix in the Finder context menu. No need to open the app first.'), ('zap', 'Automatic activation', 'When an app such as InDesign asks for a font you have not switched on, Glyfontix switches it on at that moment.'), ('book-open', 'Learn while you choose', 'A built-in Typography tab with short articles and right and wrong examples, linking straight to the filters that find fonts able to do what the article asks.')],
 feats=[
  ('zap','library','Activation that respects your system','Activate while Glyfontix runs, until logout or permanently: a whole family or <strong>only the styles you need</strong>. Bring back yesterday’s fonts at launch. <strong>Automatic activation</strong> switches on a missing font the moment an app such as InDesign asks for it.','Drop fonts or whole folders on the Dock icon to import and activate them, or use Activate with Glyfontix right from Finder.'),
  ('scan-search','filters','Search that thinks like a typographer','Search by family, style, PostScript or file name. Filter by <strong>language coverage</strong>, exact characters, <strong>OpenType features</strong>, foundry, tag or one of nine automatic typeface groups.','Narrow by weight, width, x-height and contrast, measured from the outlines. Save any search as a smart set and activate the whole set with one bolt.'),
  ('compass','similar','Similar fonts, explained','Love a face but need an alternative? <strong>Similar</strong> lists the 40 closest families from your library, judged by letter construction, proportions and darkness.',''),
  ('handshake','pairing','Pairing Studio','Pick a heading and get ranked body-text partners, or the other way round, each with short reasons: contrast between groups, matching x-height, a calm text face, italics available.','See them set as heading, lead, paragraph and caption. Rate pairs and the scoring learns your taste.'),
  ('palette','compare','Compare under real conditions','Pin styles side by side and test them on real copy: headlines, paragraphs, interface labels, prices, dates and quotes, in Czech and English.','Try them on 20 preset ink and paper palettes, or your own colours, with a live <strong>WCAG contrast</strong> check.'),
  ('microscope','glyphs','Every glyph, up close','Open a card to see every style and every encoded glyph with metrics, side bearings and Unicode details, plus licence, designer and OpenType features.','Tweak alignment, case, discretionary features and <strong>variable axes</strong> per card.'),
  ('book-open','typo','Typography, built in','A Typography tab with short, practical articles: spacing, legibility, quotes, dashes and numerals, with right and wrong examples set in real type. Czech and English, written to be read in a few minutes.','Where a rule depends on language, the article links straight to the filter that finds fonts that can do it.'),
  ('globe','foundries','Foundries, projects and free fonts','Every foundry gets its own tile and folder. <strong>Projects</strong> keep the exact styles of a job together. <strong>Watched folders</strong> import new fonts for you, and <strong>Duplicates and conflicts</strong> shows every copy of a style.','Browse nearly 2,000 Google Fonts as live cards and add them with one click. It stays off until you turn it on.'),
 ],
 tour_h='See how it works', tour_p='A short first-run tour of the library. It starts by itself the first time, and any time from Help.',
 care_h='Made with care',
 care=[('Your fonts stay yours.','Glyfontix keeps a managed copy of each font, skips byte-identical duplicates and never uploads your fonts anywhere.'),
       ('Private by default.','Nothing is requested from the internet unless you switch on Google Fonts, and then Google only sees the sorted characters of your preview text.'),
       ('Safe by design.','Batch activation rolls back on failure, destructive actions ask first, and stored sets that cannot be read are kept aside instead of lost.'),
       ('Back up in one file.','Export your library, tags, projects, sets and settings to a single ZIP. Restoring only adds what is missing and never overwrites anything.'),
       ('Czech and English.','The interface comes in both, with automatic samples in 28 languages and sample groups you can edit, import and export. Open to more translations: contributions are welcome on GitHub.')],
 get_h='Free, and it stays free.',
 get_p='Glyfontix is open source under the GNU GPL v3. If it saves you time, you can buy me a coffee.',
 dl2='Download the latest release', manual='Read the manual', coffee='Buy me a coffee',
 foot='Glyfontix is free software, © 2026 Jan Janeček, licensed under the <a href="'+REPO+'/blob/main/LICENSE">GNU General Public License v3</a>. It includes <a href="https://lucide.dev">Lucide</a> icons (ISC), language data from <a href="https://github.com/rosettatype/hyperglot">Hyperglot</a> and <a href="https://cldr.unicode.org">Unicode CLDR</a>. This site is set in <a href="fonts/LICENSE.txt">Inter and EB Garamond</a> (SIL Open Font License), hosted here, so visiting it contacts no one else.',
 links=[(REPO,'GitHub'),(REPO+'/issues/new','Report a bug'),(REPO+'/blob/main/CHANGELOG.md','Changelog'),(REPO+'/blob/main/docs/MANUAL.md','Manual (EN)'),(REPO+'/blob/main/docs/MANUAL.cs.md','Manual (CZ)')],
 alt='Screenshot: ', note_shots='')
L['cs']=dict(
 lang='cs', path='cs/', other='../', other_label='English', css='../', title='Glyfontix: font manager, jaký si zasloužíme',
 desc='Glyfontix je svobodný font manager pro macOS zdarma. Každá rodina je živá karta vysazená vlastním písmem. Zapnete ji jedním klikem, hledáte jako typograf, párujete a porovnáváte.',
 nav=[('#features','Funkce'),('#tour','Prohlídka'),('#care','Soukromí'),(REPO+'/blob/main/docs/MANUAL.cs.md','Manuál')],
 kicker='Font manager pro macOS zdarma',
 h1='Font manager, jaký si zasloužíme.',
 lead='Najděte to pravé písmo za pár vteřin a zapněte ho jediným pohybem. Žádné předplatné, žádné freemium, žádný háček.<br>Prostě zdarma.',
 dl='Stáhnout pro macOS', gh='Zobrazit na GitHubu',
 fine='Verze <span data-version>'+VER+'</span> · macOS 14 Sonoma nebo novější · zdarma a open source (GPL v3)',
 why_h='Vybírejte očima. Aktivujte přetažením.',
 why=[('palette', 'Vidíte, nehádáte', 'Každá karta je živá ukázka, vysazená větou v jazyce, který písmo plně pokrývá, nebo vaším vlastním textem.'), ('folder-sync', 'Aktivujte tam, kde jste', 'Přetáhněte písma nebo celé složky na ikonu v Docku, nebo zvolte Aktivovat v Glyfontixu v kontextové nabídce Finderu. Aplikaci nemusíte nejdřív otevírat.'), ('zap', 'Automatická aktivace', 'Když si aplikace jako InDesign řekne o písmo, které nemáte zapnuté, Glyfontix ho zapne ve chvíli, kdy ho potřebuje.'), ('book-open', 'Učte se při výběru', 'Záložka Typografie s krátkými články a správnými i špatnými příklady, která odkazuje rovnou na filtry hledající písma, jež zvládnou, co článek radí.')],
 feats=[
  ('zap','library','Aktivace, která respektuje váš systém','Aktivujte po dobu běhu Glyfontixu, do odhlášení nebo trvale: celou rodinu nebo <strong>jen řezy, které potřebujete</strong>. Při spuštění vrátí včerejší písma. <strong>Automatická aktivace</strong> zapne chybějící písmo ve chvíli, kdy si o ně řekne třeba InDesign.','Soubory i celé složky stačí přetáhnout na ikonu v Docku, nebo použít Aktivovat v Glyfontixu přímo z Finderu.'),
  ('scan-search','filters','Hledání, které myslí jako typograf','Hledejte podle rodiny, řezu, názvu PostScript nebo souboru. Filtrujte podle <strong>pokrytí jazyka</strong>, přesných znaků, <strong>funkcí OpenType</strong>, písmolijny, tagu nebo jedné z devíti automatických skupin.','Zužujte podle tloušťky, šířky, střední výšky a kontrastu, změřených z obrysů. Každé hledání uložte jako chytrou sadu a celou ji zapněte jedním bleskem.'),
  ('compass','similar','Podobná písma, i s vysvětlením','Líbí se vám písmo, ale potřebujete alternativu? <strong>Podobná</strong> vypíše 40 nejbližších rodin z vaší knihovny podle stavby písmen, proporcí a šedi.',''),
  ('handshake','pairing','Párovací studio','Vyberte nadpis a dostanete seřazené partnery pro text, nebo naopak, každého s krátkým zdůvodněním: kontrast skupin, shodná střední výška, klidné textové písmo, dostupná kurziva.','Uvidíte je vysazené jako nadpis, perex, odstavec a popisek. Páry hodnoťte a bodování určuje váš vkus.'),
  ('palette','compare','Porovnání v reálných podmínkách','Připněte řezy vedle sebe a vyzkoušejte je na skutečném textu: nadpisy, odstavce, popisky rozhraní, ceny, data a citace, česky i anglicky.','Vyzkoušejte je na 20 přednastavených barevných kombinacích inkoustu a papíru, nebo na vlastních, s živou kontrolou kontrastu <strong>WCAG</strong>.'),
  ('microscope','glyphs','Každý znak zblízka','Otevřete kartu a uvidíte každý řez a každý kódovaný znak s metrikami, bočními mezerami a údaji Unicode, k tomu licenci, autora a funkce OpenType.','Upravte zarovnání, velikost písmen, volitelné funkce a <strong>variabilní osy</strong> zvlášť pro každou kartu.'),
  ('book-open','typo','Typografie přímo v aplikaci','Záložka Typografie s krátkými praktickými články: mezery, čitelnost, uvozovky, pomlčky a číslice, se správnými i špatnými příklady vysazenými skutečným písmem. Česky i anglicky, k přečtení za pár minut.','Kde pravidlo závisí na jazyce, odkáže článek rovnou na filtr, který najde písma, jež ho zvládnou.'),
  ('globe','foundries','Písmolijny, projekty a písma zdarma','Každá písmolijna má vlastní dlaždici a složku. <strong>Projekty</strong> drží pohromadě přesné řezy zakázky. <strong>Sledované složky</strong> importují nová písma za vás a <strong>Duplicity a konflikty</strong> ukáže každou kopii řezu.','Procházejte téměř 2 000 písem Google Fonts jako živé karty a přidejte je jedním klikem. Dokud to nezapnete, zůstává vypnuté.'),
 ],
 tour_h='Podívejte se, jak to funguje', tour_p='Krátká prohlídka knihovny při prvním spuštění. Spustí se sama a kdykoli ji najdete v Nápovědě.',
 care_h='Dělané s péčí',
 care=[('Vaše písma zůstávají vaše.','Glyfontix drží spravovanou kopii každého písma, přeskakuje bajt po bajtu shodné duplicity a vaše písma nikam nenahrává.'),
       ('Soukromí z výroby.','Z internetu se nenačítá nic, dokud nezapnete Google Fonts. A i potom Google vidí jen seřazené znaky vašeho textu náhledu.'),
       ('Bezpečné od základu.','Hromadná aktivace se při chybě vrátí zpět, destruktivní akce se předem zeptají a uložené sady, které nejdou přečíst, se odloží místo ztráty.'),
       ('Záloha jedním souborem.','Exportujte knihovnu, tagy, projekty, sady a nastavení do jednoho ZIPu. Obnovení jen přidává, co chybí, a nic nepřepisuje.'),
       ('Česky a anglicky.','Rozhraní je v obou jazycích, s automatickými ukázkami ve 28 jazycích a skupinami ukázek, které můžete upravovat, importovat a exportovat. Otevřeno dalším překladům: příspěvky jsou vítané na GitHubu.')],
 get_h='Zdarma a zůstane to tak.',
 get_p='Glyfontix je open source pod licencí GNU GPL v3. Pokud vám ušetří čas, můžete mi koupit kávu.',
 dl2='Stáhnout nejnovější vydání', manual='Číst manuál', coffee='Koupit kávu',
 foot='Glyfontix je svobodný software, © 2026 Jan Janeček, pod licencí <a href="'+REPO+'/blob/main/LICENSE">GNU General Public License v3</a>. Obsahuje ikony <a href="https://lucide.dev">Lucide</a> (ISC), jazyková data z <a href="https://github.com/rosettatype/hyperglot">Hyperglotu</a> a <a href="https://cldr.unicode.org">Unicode CLDR</a>. Tento web je vysazený písmy <a href="../fonts/LICENSE.txt">Inter a EB Garamond</a> (SIL Open Font License), která jsou uložená tady, takže jeho návštěva nikoho dalšího nekontaktuje.',
 links=[(REPO,'GitHub'),(REPO+'/issues/new','Nahlásit chybu'),(REPO+'/blob/main/CHANGELOG.md','Změny'),(REPO+'/blob/main/docs/MANUAL.cs.md','Manuál (CZ)'),(REPO+'/blob/main/docs/MANUAL.md','Manual (EN)')],
 alt='Snímek obrazovky: ')
ALT={'library':'Glyfontix library: every family is a live specimen of the font','filters':'The filters panel: language, characters, OpenType features and shape','similar':'Similar fonts: the closest families from the library','pairing':'Pairing Studio: ranked partners with short reasons','compare':'The comparison shelf: styles side by side on real copy','glyphs':'Family details: every glyph with Unicode information','foundries':'Foundries, each with its own tile'}
REL=REPO+'/releases/latest'
def page(c):
    r=c['css']; lang=c['lang']
    def sv(i): return f'<span class="ico i-{i}" aria-hidden="true"></span>'
    nav=''.join(f'<a class="{"hide-s" if i<3 else ""}" href="{u}">{html.escape(t)}</a>' for i,(u,t) in enumerate(c['nav']))
    why=''.join(f'<div class="tile"><div class="badge">{sv(i)}</div><h3>{html.escape(t)}</h3><p>{html.escape(p)}</p></div>' for i,t,p in c['why'])
    EX={'en':[('✓','“Quoted” text','Curly quotation marks.'),('✗','"Quoted" text','Straight typewriter marks.'),('✓','pages 12–14','An en dash for a range.'),('✗','pages 12 - 14','A hyphen is not a dash.')],
        'cs':[('✓','sleva 10 %','Mezera před značkou procenta.'),('✗','sleva 10%','Bez mezery, jako v angličtině.'),('✓','strany 12–14','Půlčtvrtková pomlčka pro rozsah.'),('✗','strany 12 - 14','Spojovník není pomlčka.')]}
    typo='<div class="ex shot" role="img" aria-label="'+('Right and wrong typography examples' if lang=='en' else 'Správné a špatné typografické příklady')+'">'+''.join(f'<div class="exr {"ok" if m=="✓" else "no"}"><span class="mk" aria-hidden="true">{m}</span><b>{html.escape(a)}</b><i>{html.escape(n)}</i></div>' for m,a,n in EX[lang])+'</div>'
    feats=''
    for n,(ic,img,t,p1,p2) in enumerate(c['feats']):
        feats+=f'''<article class="feature{' flip' if n%2 else ''}"><div class="text"><div class="badge">{sv(ic)}</div><h3 style="font:500 clamp(26px,3vw,36px)/1.15 var(--serif);letter-spacing:-.01em">{html.escape(t)}</h3><p>{p1}</p>{f'<p>{p2}</p>' if p2 else ''}</div>{typo if img=='typo' else f'<img class="shot" src="{r}img/{img}.jpg" width="1600" height="1013" loading="lazy" alt="{html.escape(ALT[img])}">'}</article>\n'''
    care=''.join(f'<li><strong>{html.escape(a)}</strong> {html.escape(b)}</li>' for a,b in c['care'])
    links=''.join(f'<a href="{u}">{html.escape(t)}</a>' for u,t in c['links'])
    alt_url={'en':'https://yaneczech.github.io/Glyfontix/','cs':'https://yaneczech.github.io/Glyfontix/cs/'}
    return f'''<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(c['title'])}</title>
<meta name="description" content="{html.escape(c['desc'])}">
<meta name="color-scheme" content="light dark">
<link rel="canonical" href="{alt_url[lang]}">
<link rel="alternate" hreflang="en" href="{alt_url['en']}">
<link rel="alternate" hreflang="cs" href="{alt_url['cs']}">
<link rel="alternate" hreflang="x-default" href="{alt_url['en']}">
<link rel="icon" href="{r}favicon.svg" type="image/svg+xml">
<link rel="preload" href="{r}fonts/inter.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="{r}fonts/ebgaramond.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="{r}style.css">
<meta property="og:type" content="website">
<meta property="og:title" content="{html.escape(c['title'])}">
<meta property="og:description" content="{html.escape(c['desc'])}">
<meta property="og:image" content="https://yaneczech.github.io/Glyfontix/img/og.png">
<meta name="twitter:card" content="summary_large_image">
</head>
<body>
<a class="skip" href="#main">{'Skip to content' if lang=='en' else 'Přeskočit na obsah'}</a>
<header class="top"><div class="wrap">
<a class="brand" href="{r or './'}"><img src="{r}img/icon.png" width="30" height="30" alt="">Glyfontix</a>
<nav aria-label="{'Main' if lang=='en' else 'Hlavní'}">{nav}<a class="lang" href="{c['other']}" hreflang="{'cs' if lang=='en' else 'en'}" lang="{'cs' if lang=='en' else 'en'}">{c['other_label']}</a></nav>
</div></header>
<main id="main">

<div class="hero wrap">
<h1>{html.escape(c['h1'])}</h1>
<p class="lead">{c['lead']}</p>
<div class="cta"><a class="btn primary drop" href="{REL}"><span class="lbl">{html.escape(c['dl'])}</span>{sv('down')}</a><a class="btn ghost" href="{REPO}">{html.escape(c['gh'])}</a></div>
<p class="fine">{c['fine']}</p>
<img class="shot" src="{r}img/library.jpg" width="1600" height="1013" alt="{html.escape(ALT['library'])}">
</div>
<section class="why"><div class="wrap"><h2>{html.escape(c['why_h'])}</h2><div class="grid4">{why}</div></div></section>
<section id="features"><div class="wrap">
{feats}</div></section>
<section id="tour" class="tour"><div class="wrap"><h2>{html.escape(c['tour_h'])}</h2><p class="sub" style="margin-inline:auto">{html.escape(c['tour_p'])}</p><img src="{r}img/tour.gif" width="900" alt="{'Animated first-run tour of the Glyfontix library' if lang=='en' else 'Animovaná prohlídka knihovny Glyfontixu při prvním spuštění'}" loading="lazy"></div></section>
<section id="care" class="care"><div class="wrap"><h2>{html.escape(c['care_h'])}</h2><ul>{care}</ul></div></section>
<section><div class="wrap"><div class="get"><h2>{html.escape(c['get_h'])}</h2><p class="sub">{html.escape(c['get_p'])}</p>
<div class="cta"><a class="btn primary" href="{REL}">{sv('down')}{html.escape(c['dl2'])}</a><a class="btn ghost" href="{c['nav'][3][0]}">{html.escape(c['manual'])}</a><a class="btn ghost" href="https://www.buymeacoffee.com/yaneczech">{sv('coffee')}{html.escape(c['coffee'])}</a></div></div></div></section>
</main>
<footer><div class="wrap"><div class="links">{links}</div><p>{c['foot']}</p></div></footer>
<script src="{r}pill.js" defer></script>
</body>
</html>
'''
import os
base=ROOT+'/site/'
open(base+'index.html','w').write(page(L['en']))
open(base+'cs/index.html','w').write(page(L['cs']))
print('ok')
