"""Build the offline Latin orthography catalog from Hyperglot and CLDR archives."""

import argparse
import json
from pathlib import Path
import tarfile
import unicodedata

from hyperglot.languages import Languages
from icu import Locale, UnicodeSet, UnicodeString
import pycountry


def characters(values):
    return sorted({unicodedata.normalize("NFC", value) for value in values if value.strip()})


def hyperglot_catalog():
    languages = Languages(strict=True, validity="todo")
    catalog = {}
    for code in sorted(languages.keys()):
        language = languages[code]
        orthographies = [item for item in language.get("orthographies", []) if item.script == "Latin"]
        if not orthographies:
            continue
        profiles = []
        grouped = []
        for orthography in orthographies:
            required = characters(orthography.base + orthography.required_base_marks)
            if not orthography.base or language.get("validity") == "todo":
                continue
            if orthography.get("preferred_as_group"):
                grouped.extend(required)
            else:
                profiles.append(required)
        if grouped:
            profiles.append(characters(grouped))
        catalog[code] = {
            "id": code,
            "name": language.get("name") or code,
            "autonym": next((item.get("autonym") for item in orthographies if item.get("autonym")), None),
            "orthographies": profiles,
        }
    return catalog


def read_json(archive, path):
    member = archive.extractfile(path)
    if member is None:
        raise ValueError(f"Missing {path}")
    with member:
        return json.load(member)


def supplement_from_cldr(catalog, core_path, misc_path):
    with tarfile.open(core_path) as core, tarfile.open(misc_path) as misc:
        likely = read_json(core, "package/supplemental/likelySubtags.json")["supplemental"]["likelySubtags"]
        profiles = {}
        for name in sorted(misc.getnames()):
            if not name.endswith("/characters.json"):
                continue
            locale = name.split("/")[-2]
            parts = locale.split("-")
            if len(parts) != 1 and (len(parts) != 2 or parts[1] != "Latn"):
                continue
            language = parts[0]
            if locale != "root" and "Latn" in likely.get(locale, likely.get(language, "")).split("-"):
                profiles[language] = locale
        for language, locale in profiles.items():
            info = pycountry.languages.get(alpha_2=language) if len(language) == 2 else pycountry.languages.get(alpha_3=language)
            code = info.alpha_3 if info else language
            if code in catalog and catalog[code]["orthographies"]:
                continue
            data = read_json(misc, f"package/main/{locale}/characters.json")
            pattern = data["main"][locale]["characters"]["exemplarCharacters"]
            letters = list(UnicodeSet(pattern))
            if not letters:
                continue
            upper = [str(UnicodeString(letter).toUpper(Locale(locale))) for letter in letters]
            entry = catalog.setdefault(code, {"id": code, "name": info.name if info else language, "autonym": None})
            entry["orthographies"] = [characters(letters + upper)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cldr_core", type=Path)
    parser.add_argument("cldr_misc", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    catalog = hyperglot_catalog()
    supplement_from_cldr(catalog, args.cldr_core, args.cldr_misc)
    args.output.write_text(json.dumps(list(dict(sorted(catalog.items())).values()), ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{len(catalog)} languages, {sum(bool(entry['orthographies']) for entry in catalog.values())} with a coverage profile")


if __name__ == "__main__":
    main()
