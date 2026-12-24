"""Builds site/index.html (English) and site/cs/index.html (Czech). Run: python3 Tools/Site/build.py

Texts are in TEXT below, the full feature list in features.py. Everything the page says about the app has to be true of the released version."""
import html, importlib.util, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE); sys.dont_write_bytecode = True
from features import ALL
_spec = importlib.util.spec_from_file_location('bind_spaces', ROOT + '/Tools/bind-spaces.py')
_bind = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_bind)

REPO = 'https://github.com/yaneczech/Glyfontix'
SITE = 'https://yaneczech.github.io/Glyfontix/'
REL = REPO + '/releases/latest'
VER = re.search(r'MARKETING_VERSION = ([\d.]+);', open(ROOT + '/Glyfontix.xcodeproj/project.pbxproj').read()).group(1)
e = html.escape


def typeset(doc, lang):
    """Binds spaces in the visible text; tags, their attributes, scripts and styles stay as written."""
    extra = [r'(macOS|GPL|Glyfontix) (?=v?\d)'] + ([r'(\d) (?=[a-zá-ž])'] if lang == 'cs' else [])
    def text(t):
        t = _bind.bind(t, lang)
        for rule in extra: t = re.sub(rule, lambda m: m.group(1) + '\u00a0', t)
        return t
    return ''.join(p if p.startswith('<') else text(p) for p in re.split(r'(<script.*?</script>|<[^>]*>)', doc, flags=re.S))


TEXT = {
'cs': dict(
    path='cs/', root='../', other='../', other_lang='en', other_label='English', manual=REPO + '/blob/main/docs/MANUAL.cs.md',
    title='Glyfontix: font manager pro macOS zdarma',
    desc='Font manager pro grafiky a designéry na macOS. Výběr na vlastním textu, filtry podle tvaru písma, automatická aktivace a kontrola diakritiky. Zdarma, bez účtu, open source.',
    skip='Přeskočit na obsah', nav_label='Hlavní', nav=[('#choose', 'Výběr'), ('#pair', 'Párování'), ('#activate', 'Aktivace'), ('#accents', 'Diakritika'), ('#faq', 'Otázky')],
    manual_label='Manuál', get_short='Stáhnout',
    h1='Font manager, jaký si zasloužíme.',
    lead='Pro grafiky a designéry, kteří pracují s velkou knihovnou písem. Rychle najdete vhodné písmo, ověříte jeho češtinu a zapnete ho, aniž byste odešli od rozdělané práce.',
    dl='Stáhnout pro macOS', gh='Zdrojový kód',
    fine=f'Verze <span data-version>{VER}</span> · macOS 14 Sonoma nebo novější · Apple silicon i Intel',
    why=('Proč Glyfontix', [
        ('Výběr na vlastním textu', 'Celou knihovnu vidíte vysazenou titulkem nebo názvem, na kterém právě pracujete.'),
        ('Aktivní jen to, co potřebujete', 'Po řezech, rodinách i celých zakázkách. Chybějící písmo v dokumentu se může zapnout samo.'),
        ('Chyby najdete před klientem', 'Glyfontix označí chybějící znaky a změří, jestli písmu sedí diakritika.'),
        ('Zdarma a bez účtu', 'Žádné předplatné ani placená verze. Zdrojový kód je otevřený a písma zůstávají na vašem Macu.')]),
    choose=('Najděte písmo podle vlastností, ne podle názvu', 'Filtry čtou přímo soubory písem. Zúžíte výběr na to, co zakázka opravdu potřebuje, a porovnáte jen vhodné kandidáty.', [
        ('Tvar', 'Tloušťka, šířka, střední výška a kontrast tahů, změřené z obrysů.'),
        ('Jazyky a znaky', 'Pokrytí konkrétního jazyka, jednotlivé znaky nebo kódy Unicode.'),
        ('Funkce OpenType', 'Kapitálky, skákavé číslice, ligatury, stylistické sady a další.'),
        ('Podobná písma', 'Až 40 nejbližších rodin podle stavby písmen, proporcí a tmavosti. Hodí se, když původní písmo nemá potřebné znaky nebo licenci.'),
        ('Chytré sady', 'Uložené hledání, které se samo doplňuje o nová písma.')]),
    grid_alt='Knihovna v Glyfontixu: karty rodin, každá vysazená vlastním písmem', shape_alt='Filtry funkcí OpenType, tloušťky, šířky, střední výšky a kontrastu',
    act=('Aktivace, která nezdržuje', 'Zapnete přesně ty řezy, které potřebujete, a ostatní nezatěžují nabídky písem.',
         'Jak písmo zapnout', [
        ('V aplikaci', 'Jedním kliknutím řez, rodinu, chytrou sadu nebo celý projekt.'),
        ('Z Finderu', 'Kontextovou nabídkou, nebo přetažením písem či složky na ikonu v Docku.'),
        ('Automaticky', 'Aplikace jako InDesign si o chybějící písmo řekne při otevření dokumentu. Glyfontix přitom musí běžet. Aplikace z App Storu tuhle možnost nemají.')],
         'Co máte pod kontrolou', [
        ('Doba', 'Dokud běží Glyfontix, do odhlášení nebo restartu, nebo natrvalo.'),
        ('Konflikty', 'Když je stejný řez aktivní z jiného souboru, dozvíte se to a vyberete, která kopie platí.'),
        ('Celé dávky', 'Pokud jeden soubor selže, vrátí se zpět i ostatní. Nic nezůstane zapnuté napůl.')]),
    acc=('Kontrola diakritiky ve 14 jazycích', 'Že písmo obsahuje české znaky, ještě neznamená, že jsou dobře nakreslené a vyrovnané. Glyfontix akcenty změří a problém ukáže na skutečných slovech.', [
        ('Optický střed', 'Poloha akcentu vůči optickému středu písmene, ne jen geometrickému.'),
        ('Velikost a síla', 'Poměr háčků, čárek i tečky nad i k písmenům a k sobě navzájem.'),
        ('Srážky a kerning', 'Kontakt s okolními písmeny a dvojice, kterým s akcentem chybí kerning.'),
        ('Háček u ď, ť a ľ', 'Výška proti dotahu, velikost a mezera za ním, například ve slovech Vlaďka a taťka.'),
        ('Značka na kartě', 'Kroužek u názvu písma řekne, zda je připravené k sazbě, chce kontrolu, nebo má vadu. Zapíná se v Nastavení.')],
         'Times New Roman v češtině. Nález je místo, na které se vyplatí podívat: neobvyklý akcent může být záměr.'),
    acc_alt='Záložka Kontrola u písma Times New Roman: výsledek Zkontrolujte před použitím, díra za háčkem ve slovech Naďa hoďme labuťa a těsno ve Vlaďka taťka',
    pair=('Návrhy dvojic i s odůvodněním', 'Zvolte písmo na nadpis a Glyfontix seřadí vhodná písma pro text, nebo naopak. Výsledek hned vidíte v celé sazbě: nadpis, perex, odstavec i popisek.', [
        ('Proč zrovna tohle', 'U návrhu vidíte důvod: shodnou střední výšku, stejného autora nebo kontrast patkového a bezpatkového písma.'),
        ('Podle vašeho vkusu', 'Dvojice hodnotíte a další návrhy se podle toho řadí.'),
        ('Porovnání a kontrast', 'Řezy postavíte vedle sebe na stejném textu, zkusíte barvy a zkontrolujete kontrast podle WCAG.')],
          'Záložka Párování: nadpis z Georgie, text z Verdany a seznam návrhů se skóre a důvody'),
    close=('Od znaku po pravidla sazby', [
        ('glyph', 'Glyfy a metriky', 'Obrys s dotahy, výškou verzálek, střední výškou, šířkou a bočními mezerami. Znak, jeho kód Unicode i HTML entitu zkopírujete jedním klikem.', 'Detail znaku & s metrickými linkami'),
        ('typography', 'Typografická příručka', 'Stručné články o mezerách, uvozovkách, pomlčkách nebo číslicích, se správnými i špatnými příklady. Odkazy vedou na filtr, který najde vhodná písma.', 'Záložka Typografie s krátkými články')]),
    keep=('Pořádek i ve velké knihovně', [
        ('folder-sync', 'Sledované složky', 'Nové písmo ve složce se samo přidá a zapne. Hodí se i při kreslení vlastního písma: nový export nahradí starý.'),
        ('folder-kanban', 'Projekty', 'Přesné řezy jedné zakázky na jednom místě, zapnuté naráz.'),
        ('scan-search', 'Duplicity a konflikty', 'Všechny kopie téhož řezu vedle sebe. Vyberete tu, kterou má macOS používat.'),
        ('landmark', 'Písmolijny', 'Každá má svou dlaždici a složku, klidně i s vlastním logem.'),
        ('globe', 'Google Fonts', 'Téměř 2 000 rodin zdarma jako živé karty. Přidáte je jedním klikem.'),
        ('download', 'Záloha', 'Knihovna, tagy, projekty i sady v jednom ZIPu. Obnovení jen doplní, co chybí.')]),
    priv=('Vaše písma zůstávají na vašem Macu', 'Glyfontix nemá účet ani telemetrii a písma nikam nenahrává. K internetu se sám připojí jen ve dvou případech a oba jsou ve výchozím stavu vypnuté.', [
        ('Google Fonts', 'Až záložku povolíte. U vlastního textu Google dostane jen jeho znaky, seřazené a bez opakování, nikdy celý text.'),
        ('Kontrola aktualizací', 'Když o ni požádáte nebo si zapnete denní kontrolu. Zeptá se GitHubu na poslední verzi a nic sama neinstaluje.')]),
    faq=('Časté otázky', [
        ('Je opravdu celý zdarma?', 'Ano. Nemá placenou verzi, předplatné ani omezené funkce a můžete ho používat i ke komerční práci. Je to svobodný software pod licencí GNU GPL v3 a zdrojový kód je na GitHubu. Licence k jednotlivým písmům si samozřejmě hlídáte sami.'),
        ('Ve kterých aplikacích budou písma fungovat?', 'Aktivované písmo zpřístupní macOS aplikacím na celém Macu. Některé si seznam písem načítají jen při startu, takže je potřeba je restartovat. Automatická aktivace funguje v aplikacích, které si o chybějící písmo umějí říct, například v InDesignu.'),
        ('Co udělá s mými soubory?', 'Do knihovny si uloží vlastní kopii a originály nechá na místě. Když písmo z knihovny odeberete, jeho kopie jde do koše.'),
        ('Zvládne variabilní písma?', 'Ano. Osy nastavíte přímo v náhledu i v porovnání.'),
        ('Můžu mít zároveň jiný font manager?', 'Ano, jen macOS používá od každého řezu vždy jednu kopii. Když je stejný řez už aktivní odjinud, Glyfontix vás upozorní a ukáže všechny kopie vedle sebe.'),
        ('Jak přenesu knihovnu na jiný Mac?', 'Zálohou do jednoho souboru ZIP. Obsahuje písma, tagy, projekty, sady i uložené dvojice. Obnovení jen doplní, co na druhém Macu chybí.'),
        ('Otevře ho macOS bez varování?', 'Aplikace je podepsaná a ověřená Applem (notarizace). Při prvním spuštění se macOS jen zeptá, jestli chcete otevřít aplikaci staženou z internetu.'),
        ('Dají se písma sdílet v týmu?', 'Ano, přes sdílenou složku v cloudu nebo na firemním serveru. Každý si ji přidá mezi sledované složky a nová písma i nové verze mu dorazí samy. Tagy, projekty a chytré sady se takhle nesdílejí. Licence písem musí platit pro celý tým.'),
        ('Co zatím neumí?', 'Kolekce písem TTC a OTC a průběžné sdílení projektů a tagů v týmu. Čte soubory OTF a TTF.')]),
    get=('Zdarma a zůstane to tak.', 'Pokud vám Glyfontix ušetří čas, můžete mi koupit kafe.', 'Stáhnout Glyfontix', 'Číst manuál', 'Koupit kafe'),
    links=[(REPO, 'GitHub'), (REPO + '/issues/new', 'Nahlásit chybu'), (REPO + '/blob/main/CHANGELOG.md', 'Co je nového'), (REPO + '/blob/main/docs/MANUAL.cs.md', 'Manuál')],
    foot='Glyfontix je svobodný software, © 2026 Jan Janeček, pod licencí <a href="' + REPO + '/blob/main/LICENSE">GNU General Public License v3</a>. Obsahuje ikony <a href="https://lucide.dev">Lucide</a> (ISC), jazyková data z <a href="https://github.com/rosettatype/hyperglot">Hyperglotu</a> a <a href="https://cldr.unicode.org">Unicode CLDR</a>. Web je vysazený písmy <a href="../fonts/LICENSE.txt">Inter a EB Garamond</a> (SIL Open Font License). Jsou uložená tady, takže návštěva stránky nikoho dalšího nekontaktuje.'),
'en': dict(
    path='', root='', other='cs/', other_lang='cs', other_label='Česky', manual=REPO + '/blob/main/docs/MANUAL.md',
    title='Glyfontix: free font manager for macOS',
    desc='A font manager for graphic designers on macOS. Choose on your own text, filter by letter shape, activate automatically and check accents. Free, no account, open source.',
    skip='Skip to content', nav_label='Main', nav=[('#choose', 'Choosing'), ('#pair', 'Pairing'), ('#activate', 'Activation'), ('#accents', 'Accents'), ('#faq', 'FAQ')],
    manual_label='Manual', get_short='Download',
    h1='The font manager you deserve and desire.',
    lead='For graphic designers who work with a large font library. Find the right typeface quickly, check its accents and switch it on without leaving the job in hand.',
    dl='Download for macOS', gh='Source code',
    fine=f'Version <span data-version>{VER}</span> · macOS 14 Sonoma or later · Apple silicon and Intel',
    why=('Why Glyfontix', [
        ('Choose on your own text', 'See the whole library set in the headline or name you are working on.'),
        ('Only the fonts you need, active', 'By style, family or whole job. A font missing from a document can switch on by itself.'),
        ('Find faults before the client does', 'Glyfontix marks missing characters and measures whether the accents sit right.'),
        ('Free, with no account', 'No subscription and no paid tier. The source code is open and your fonts stay on your Mac.')]),
    choose=('Find type by its properties, not its name', 'The filters read the font files themselves. Narrow the library to what the job really needs and compare only the fonts that fit.', [
        ('Shape', 'Weight, width, x-height and stroke contrast, measured from the outlines.'),
        ('Languages and characters', 'Coverage of a given language, single characters or Unicode code points.'),
        ('OpenType features', 'Small caps, old-style figures, ligatures, stylistic sets and more.'),
        ('Similar fonts', 'Up to 40 of the closest families by letter construction, proportions and darkness. Useful when the original lacks the characters or the licence you need.'),
        ('Smart sets', 'A saved search that picks up new fonts by itself.')]),
    grid_alt='The Glyfontix library: family cards, each set in its own font', shape_alt='Filters for OpenType features, weight, width, x-height and contrast',
    act=('Activation that stays out of the way', 'Switch on exactly the styles you need and keep the rest out of your font menus.',
         'Ways to switch a font on', [
        ('In the app', 'One click for a style, a family, a smart set or a whole project.'),
        ('From Finder', 'Use the context menu, or drop fonts or a folder on the Dock icon.'),
        ('Automatically', 'Apps such as InDesign ask for a missing font when you open a document. Glyfontix has to be running. App Store apps cannot do this.')],
         'What you control', [
        ('Duration', 'While Glyfontix runs, until logout or restart, or permanently.'),
        ('Conflicts', 'If the same style is active from another file, you are told and choose which copy counts.'),
        ('Whole batches', 'If one file fails, the others are taken back too. Nothing is left half on.')]),
    acc=('Accents checked in 14 languages', 'A font can contain every accented letter and still have them badly drawn or spaced. Glyfontix measures the accents and shows each problem in real words.', [
        ('Optical centre', 'Where the accent sits against the optical centre of the letter, not just the geometric one.'),
        ('Size and weight', 'How carons, acutes and the dot of the i relate to the letters and to one another.'),
        ('Collisions and kerning', 'Contact with neighbouring letters, and pairs that lose their kerning once accented.'),
        ('Caron of ď, ť, ľ', 'Its height against the ascender, its size and the space after it, as in the Czech words Vlaďka and taťka.'),
        ('Mark on the card', 'A circle by the font name says whether it is ready for setting text, needs a check or has a fault. You turn it on in Settings.')],
         'Times New Roman in Czech. A finding is a place worth a look: an unusual accent may be intended.'),
    acc_alt='The Check tab for Times New Roman: the verdict Check before use, a gap after the caron in Naďa hoďme labuťa and a tight fit in Vlaďka taťka',
    pair=('Pairing suggestions with reasons', 'Pick a heading font and Glyfontix ranks fonts for the text, or the other way round. You see the result in a full setting: heading, lead, paragraph and caption.', [
        ('Why this one', 'Each suggestion gives its reason: a matching x-height, the same designer or a contrast of serif and sans serif.'),
        ('Tuned to your taste', 'Rate the pairs, and later suggestions are ranked accordingly.'),
        ('Comparison and contrast', 'Put styles side by side on the same text, try colours and check their contrast against WCAG.')],
          'The Pairing tab: a heading in Georgia, text in Verdana and a list of suggestions with scores and reasons'),
    close=('From single glyphs to the rules of typesetting', [
        ('glyph', 'Glyphs and metrics', 'The outline with ascender, descender, cap height, x-height, advance width and side bearings. Copy the character, its Unicode code point or HTML entity with one click.', 'Detail of the & character with metric lines'),
        ('typography', 'A typography handbook', 'Brief articles on spacing, quotation marks, dashes and numerals, with right and wrong examples. Links lead to the filter that finds suitable fonts.', 'The Typography tab with short articles')]),
    keep=('Order, even in a large library', [
        ('folder-sync', 'Watched folders', 'A new font in the folder is added and switched on by itself. Handy when you draw your own type, too: a new export replaces the old one.'),
        ('folder-kanban', 'Projects', 'The exact styles of one job in one place, switched on together.'),
        ('scan-search', 'Duplicates and conflicts', 'Every copy of a style side by side. You pick the one macOS should use.'),
        ('landmark', 'Foundries', 'Each has its own tile and folder, with its own logo if you like.'),
        ('globe', 'Google Fonts', 'Nearly 2,000 free families as live cards. Add them with one click.'),
        ('download', 'Backup', 'Library, tags, projects and sets in a single ZIP. Restoring only adds what is missing.')]),
    priv=('Your fonts stay on your Mac', 'Glyfontix has no account and no telemetry, and it never uploads your fonts. It goes online by itself in just two cases, and both are off by default.', [
        ('Google Fonts', 'Once you allow the tab. For your own text Google gets only its characters, sorted and without repeats, never the text.'),
        ('Update check', 'When you ask for it or turn on the daily check. It asks GitHub for the latest version and installs nothing on its own.')]),
    faq=('Frequently asked questions', [
        ('Is all of it really free?', 'Yes. There is no paid version, subscription or limited feature, and you can use it for commercial work. It is free software under the GNU GPL v3, with its source code on GitHub. The licences of the fonts themselves remain your responsibility.'),
        ('Which apps will the fonts work in?', 'macOS makes an activated font available to apps across the whole Mac. Some read the font list only at launch and need a restart. Automatic activation works in apps that can ask for a missing font, such as InDesign.'),
        ('What does it do with my files?', 'It keeps its own copy in the library and leaves the originals where they are. When you remove a font from the library, that copy goes to the Trash.'),
        ('Does it handle variable fonts?', 'Yes. You set the axes right in the preview and in the comparison.'),
        ('Can I run another font manager alongside it?', 'Yes, but macOS uses only one copy of each style at a time. If the same style is already active from elsewhere, Glyfontix tells you and shows all the copies side by side.'),
        ('How do I move my library to another Mac?', 'With a backup in a single ZIP file. It holds your fonts, tags, projects, sets and saved pairs. Restoring only adds what the other Mac is missing.'),
        ('Will macOS open it without a warning?', 'The app is signed and notarized by Apple. The first time, macOS only asks whether you want to open an app downloaded from the internet.'),
        ('Can a team share fonts?', 'Yes, through a shared folder in the cloud or on a company server. Everyone adds it to their watched folders, and new fonts and versions arrive by themselves. Tags, projects and smart sets are not shared this way. The font licences have to cover the whole team.'),
        ('What can it not do yet?', 'TTC and OTC font collections, and keeping projects and tags in sync across a team. It reads OTF and TTF files.')]),
    get=('Free, and it stays free.', 'If Glyfontix saves you time, you can buy me a coffee.', 'Download Glyfontix', 'Read the manual', 'Buy me a coffee'),
    links=[(REPO, 'GitHub'), (REPO + '/issues/new', 'Report a bug'), (REPO + '/blob/main/CHANGELOG.md', 'What’s new'), (REPO + '/blob/main/docs/MANUAL.md', 'Manual')],
    foot='Glyfontix is free software, © 2026 Jan Janeček, licensed under the <a href="' + REPO + '/blob/main/LICENSE">GNU General Public License v3</a>. It includes <a href="https://lucide.dev">Lucide</a> icons (ISC), language data from <a href="https://github.com/rosettatype/hyperglot">Hyperglot</a> and <a href="https://cldr.unicode.org">Unicode CLDR</a>. The site is set in <a href="fonts/LICENSE.txt">Inter and EB Garamond</a> (SIL Open Font License). They are hosted here, so visiting the page contacts no one else.'),
}
def icon(name): return f'<span class="ico i-{name}" aria-hidden="true"></span>'
def terms(items): return ''.join(f'<div><h3>{e(a)}</h3><p>{e(b)}</p></div>' for a, b in items)


def rows(items): return ''.join(f'<div><dt>{e(a)}</dt><dd>{e(b)}</dd></div>' for a, b in items)


def page(lang):
    c = TEXT[lang]; r = c['root']; img = f'{r}img/{lang}'; url = SITE + c['path']
    ch, cl, cp = c['choose']; ah, al, a4, ways, ad, control = c['act']; wh, why = c['why']; dh, dl, checks, shot = c['acc']; ph, pl, pitems, palt = c['pair']; kh, kitems = c['keep']; oh, closer = c['close']; vh, vl, vitems = c['priv']; fh, faq = c['faq']; gh, gp, g1, g2, g3 = c['get']
    all_h, all_p, _, groups = ALL[lang]; total = sum(len(g[1]) for g in groups)
    every = ''.join(f'<div><h3>{e(t)}</h3><ul>' + ''.join(f'<li>{e(x)}</li>' for x in items) + '</ul></div>' for t, items in groups)
    ld = json.dumps({'@context': 'https://schema.org', '@type': 'SoftwareApplication', 'name': 'Glyfontix', 'operatingSystem': 'macOS 14 or later', 'applicationCategory': 'DesignApplication', 'softwareVersion': VER,
                     'description': c['desc'], 'url': url, 'downloadUrl': REL, 'license': 'https://www.gnu.org/licenses/gpl-3.0.html', 'inLanguage': ['cs', 'en'], 'offers': {'@type': 'Offer', 'price': '0', 'priceCurrency': 'USD'},
                     'author': {'@type': 'Person', 'name': 'Jan Janeček'}}, ensure_ascii=False)
    size = {'glyph': (690, 1060), 'typography': (1200, 825)}
    return f'''<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(c['title'])}</title>
<meta name="description" content="{e(c['desc'])}">
<meta name="color-scheme" content="light dark">
<meta name="theme-color" content="#E8EDDF" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#242423" media="(prefers-color-scheme: dark)">
<link rel="canonical" href="{url}">
<link rel="alternate" hreflang="en" href="{SITE}">
<link rel="alternate" hreflang="cs" href="{SITE}cs/">
<link rel="alternate" hreflang="x-default" href="{SITE}">
<link rel="icon" href="{r}favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="{r}img/icon.png">
<link rel="preload" href="{r}fonts/inter.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="{r}fonts/ebgaramond.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="{r}style.css">
<meta property="og:type" content="website">
<meta property="og:url" content="{url}">
<meta property="og:site_name" content="Glyfontix">
<meta property="og:title" content="{e(c['title'])}">
<meta property="og:description" content="{e(c['desc'])}">
<meta property="og:image" content="{SITE}img/{lang}/og.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="{e(c['h1'])}">
<meta name="twitter:card" content="summary_large_image">
<script type="application/ld+json">{ld}</script>
</head>
<body>
<a class="skip" href="#main">{e(c['skip'])}</a>
<header class="top"><div class="wrap">
<a class="brand" href="./"><img src="{r}img/icon.png" width="30" height="30" alt="">Glyfontix</a>
<nav aria-label="{e(c['nav_label'])}">{''.join(f'<a class="wide" href="{u}">{e(t)}</a>' for u, t in c['nav'])}<a class="wide" href="{c['manual']}">{e(c['manual_label'])}</a><a href="{c['other']}" hreflang="{c['other_lang']}" lang="{c['other_lang']}">{c['other_label']}</a><a class="get-s" href="{REL}">{e(c['get_short'])}</a></nav>
</div></header>
<main id="main">
<div class="hero wrap"><h1>{e(c['h1'])}</h1>
<p class="lead">{e(c['lead'])}</p>
<div class="pitch"><div class="cta"><a class="btn drop" href="{REL}"><span class="lbl">{e(c['dl'])}</span>{icon('download')}</a><a class="more" href="{REPO}">{e(c['gh'])}</a></div>
<p class="small">{c['fine']}</p></div></div>
<div class="wrap"><img class="win" src="{img}/grid.jpg" width="1800" height="1140" fetchpriority="high" alt="{e(c['grid_alt'])}"></div>
<section id="why" class="why"><div class="wrap"><h2>{e(wh)}</h2><div class="four">{terms(why)}</div></div></section>
<section id="choose" class="choose"><div class="wrap split"><div><h2>{e(ch)}</h2><p class="sub">{e(cl)}</p><dl>{rows(cp)}</dl></div>
<img class="pane" src="{img}/shape.jpg" width="690" height="906" loading="lazy" alt="{e(c['shape_alt'])}"></div></section>
<section id="pair" class="pair"><div class="wrap"><div class="intro"><h2>{e(ph)}</h2><p>{e(pl)}</p></div>
<img class="win" src="{img}/pairing.jpg" width="1600" height="1013" loading="lazy" alt="{e(palt)}">
<div class="terms three">{terms(pitems)}</div></div></section>
<section id="activate" class="act"><div class="wrap"><div class="intro"><h2>{e(ah)}</h2><p>{e(al)}</p></div>
<div class="two"><div><h3 class="lab">{e(a4)}</h3><dl>{rows(ways)}</dl></div><div><h3 class="lab">{e(ad)}</h3><dl>{rows(control)}</dl></div></div></div></section>
<section id="accents" class="accents"><div class="wrap split"><div><h2>{e(dh)}</h2><p class="sub">{e(dl)}</p><dl>{rows(checks)}</dl></div>
<figure><img class="pane" src="{img}/accents.jpg" width="690" height="990" loading="lazy" alt="{e(c['acc_alt'])}"><figcaption>{e(shot)}</figcaption></figure></div></section>
<section class="closer"><div class="wrap"><h2>{e(oh)}</h2><div class="two">{''.join(f'<article class="{k}"><div class="crop"><img src="{img}/{k}.jpg" width="{size[k][0]}" height="{size[k][1]}" loading="lazy" alt="{e(alt)}"></div><h3>{e(t)}</h3><p>{e(p)}</p></article>' for k, t, p, alt in closer)}</div></div></section>
<section id="library" class="keep"><div class="wrap"><h2>{e(kh)}</h2><div class="six">{''.join(f'<div>{icon(i)}<h3>{e(t)}</h3><p>{e(p)}</p></div>' for i, t, p in kitems)}</div>
<details id="all"><summary><b>{e(all_h)}</b> <span>{total}</span></summary><p>{e(all_p)}</p><div class="cols">{every}</div></details></div></section>
<section id="privacy" class="priv"><div class="wrap two"><div><h2>{e(vh)}</h2><p class="sub">{e(vl)}</p></div><dl>{rows(vitems)}</dl></div></section>
<section id="faq" class="faq"><div class="wrap"><h2>{e(fh)}</h2><div>{''.join(f'<details{" open" if n == 0 else ""}><summary>{e(q)}</summary><p>{e(a)}</p></details>' for n, (q, a) in enumerate(faq))}</div></div></section>
<section class="end"><div class="wrap"><h2>{e(gh)}</h2><p>{e(gp)}</p><div class="cta"><a class="btn" href="{REL}">{icon('download')}{e(g1)}</a><a class="btn line" href="{c['manual']}">{e(g2)}</a><a class="btn line" href="https://www.buymeacoffee.com/yaneczech">{icon('coffee')}{e(g3)}</a></div></div></section>
</main>
<footer><div class="wrap"><div class="links">{''.join(f'<a href="{u}">{e(t)}</a>' for u, t in c['links'])}</div><p>{c['foot']}</p></div></footer>
<script src="{r}pill.js" defer></script>
</body>
</html>
'''


for lang in TEXT:
    path = f"{ROOT}/site/{TEXT[lang]['path']}index.html"
    open(path, 'w').write(typeset(page(lang), lang))
    print(path)
