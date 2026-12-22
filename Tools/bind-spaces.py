#!/usr/bin/env python3
"""Puts non-breaking spaces into the interface strings, by the rules the typography articles give.

Czech is the source language, so a Czech string that needs them gets a `cs` value of its own and
its key keeps plain spaces. Run after adding strings: python3 Tools/bind-spaces.py
"""
import json, re
from pathlib import Path

PATH = Path(__file__).resolve().parent.parent / "Glyfontix/Resources/Localizable.xcstrings"
NBSP = "\u00a0"
NUMBER = r"(?:\d|%(?:\d\$)?l?l?[du])"
UNIT = r"(?:%%|[‰€$£]|°[CF]?|(?:Kč|kg|mg|g|t|km/h|km|cm|mm|m|ml|l|h|min|s|pt|px|em|kB|MB|GB|bod(?:u|y|ů|ech)?)(?![^\W_]))"


def bind(text: str, language: str) -> str:
    rules = [rf"({NUMBER}) (?={UNIT})", r"(\d) (?=[×=+:] \d)", r"(\d[ \u00a0][×=+:]) (?=\d)", r"([§©]) (?=\S)"]
    if language == "cs":
        rules += [
            r"(?<![^\W_])([ksvzouaiKSVZOUAI]) (?=\S)",
            r"(\d) (?=\d{3}(?!\d))",
            r"(?<![\d.])(\d{1,2}\.) (?=[\da-záčďéěíňóřšťúůýž])",
            r"(?<![^\W\d_])((?:Ing|Mgr|Bc|Dr|doc|prof|č|s|str|tj|tzv)\.) (?=[A-ZÁ-Ž\d])",
            r"() (?=– )",
        ]
    for rule in rules:
        text = re.sub(rule, lambda m: m.group(1) + NBSP, text)
    return text


def units(node):
    """Every stringUnit under a localization, plural variations included."""
    if isinstance(node, dict):
        if "stringUnit" in node:
            yield node["stringUnit"]
        for key, child in node.items():
            if key != "stringUnit":
                yield from units(child)


def main():
    data = json.loads(PATH.read_text())
    changed = 0
    for key, entry in data["strings"].items():
        localizations = entry.get("localizations", {})
        for language, localization in localizations.items():
            for unit in units(localization):
                new = bind(unit["value"], language)
                changed += new != unit["value"]
                unit["value"] = new
        if "cs" not in localizations and bind(key, "cs") != key:
            entry.setdefault("localizations", {})["cs"] = {"stringUnit": {"state": "translated", "value": bind(key, "cs")}}
            entry["localizations"] = dict(sorted(entry["localizations"].items()))
            changed += 1
    PATH.write_text(json.dumps(data, ensure_ascii=False, indent=2, separators=(",", " : ")))
    print(f"{changed} strings bound")


if __name__ == "__main__":
    main()
