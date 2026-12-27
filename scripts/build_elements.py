#!/usr/bin/env python3
"""Builds elements.json, the one data file both apps ship.

Measured properties: PubChem's periodic table (public domain, scripts/data/pubchem.json).
Atomic weights: IUPAC abridged values, or the mass number of the longest-lived isotope.
Descriptions, uses, history and safety text: scripts/data/content.txt (our own writing).

Usage (from the iOS repo root): python3 scripts/build_elements.py
"""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT.parent.parent / "Android" / "lahlahelementsapp"

WEIGHTS = {1: 1.008, 2: 4.0026, 3: 6.94, 4: 9.0122, 9: 18.998, 11: 22.990, 13: 26.982, 15: 30.974, 16: 32.06, 18: 39.95,
           19: 39.098, 20: 40.078, 21: 44.956, 23: 50.942, 25: 54.938, 26: 55.845, 27: 58.933, 29: 63.546, 30: 65.38, 32: 72.630, 33: 74.922,
           34: 78.971, 35: 79.904, 36: 83.798, 39: 88.906, 40: 91.224, 41: 92.906, 44: 101.07, 45: 102.91, 47: 107.87,
           48: 112.414, 49: 114.82, 52: 127.60, 53: 126.90, 54: 131.293, 55: 132.91, 56: 137.327, 57: 138.91, 58: 140.12, 59: 140.91,
           60: 144.242, 62: 150.36, 63: 151.96, 65: 158.93, 67: 164.93, 68: 167.259, 69: 168.93, 70: 173.045, 71: 174.97, 73: 180.95, 75: 186.21,
           76: 190.23, 77: 192.217, 78: 195.084, 79: 196.97, 80: 200.592, 81: 204.38, 82: 207.2, 83: 208.98,
           90: 232.04, 91: 231.04, 92: 238.03}
ISOTOPE = {43: 97, 61: 145, 84: 209, 85: 210, 86: 222, 87: 223, 88: 226, 89: 227, 93: 237, 94: 244, 95: 243, 96: 247,
           97: 247, 98: 251, 99: 252, 100: 257, 101: 258, 102: 259, 103: 262, 104: 267, 105: 268, 106: 269, 107: 270,
           108: 269, 109: 277, 110: 281, 111: 282, 112: 285, 113: 286, 114: 290, 115: 290, 116: 293, 117: 294, 118: 294}
NAMES = {13: ("Aluminium", ["Aluminum"]), 55: ("Caesium", ["Cesium"]), 16: ("Sulfur", ["Sulphur"])}
CATEGORY = {"Alkali metal": "alkali", "Alkaline earth metal": "alkalineEarth", "Transition metal": "transition",
            "Post-transition metal": "postTransition", "Metalloid": "metalloid", "Nonmetal": "nonmetal", "Halogen": "halogen",
            "Noble gas": "nobleGas", "Lanthanide": "lanthanide", "Actinide": "actinide"}
USES = {"energy", "farming", "space", "industry", "medicine", "science", "transport", "home", "nuclear", "defence",
        "electronics", "water", "jewellery", "food", "lighting", "construction", "art"}
NOBLE = {"He": (2, "1s2"), "Ne": (10, "[He]2s2 2p6"), "Ar": (18, "[Ne]3s2 3p6"), "Kr": (36, "[Ar]4s2 3d10 4p6"),
         "Xe": (54, "[Kr]5s2 4d10 5p6"), "Rn": (86, "[Xe]6s2 4f14 5d10 6p6")}


def shells(config):
    out = [0] * 7
    core = re.match(r"\[(\w+)\]", config)
    if core:
        out = shells(NOBLE[core.group(1)][1])
        config = config[core.end():]
    for n, _, count in re.findall(r"(\d)([spdf])(\d+)", config):
        out[int(n) - 1] += int(count)
    return out


def position(z):
    """(group or None, period, column 0-17, row 0-9) in the standard IUPAC 18-column layout."""
    for period, first in reversed(list(enumerate([1, 3, 11, 19, 37, 55, 87], 1))):
        if z >= first:
            break
    i = z - first
    if period == 1: group = 1 if z == 1 else 18
    elif period <= 3: group = i + 1 if i < 2 else i + 11
    elif period <= 5: group = i + 1
    else:
        if 2 <= i <= 16: return None, period, i + 1, period + 2      # the two detached rows
        group = i + 1 if i < 2 else i - 13
    return group, period, group - 1, period - 1


def content():
    items, current = {}, None
    for line in (ROOT / "scripts/data/content.txt").read_text().splitlines():
        if line.startswith("#"):
            z, year, by, origin = line[1:].split("|")
            current = items[int(z)] = {"year": int(year), "by": by, "origin": origin, "uses": [], "safety": None}
        elif line:
            key, text = line.split("|", 1)
            if key == "U":
                parts = text.split("|")
                assert len(parts) % 3 == 0, line
                for a in range(0, len(parts), 3):
                    assert parts[a] in USES, parts[a]
                    current["uses"].append({"area": parts[a], "title": parts[a + 1], "text": parts[a + 2]})
            else:
                current[{"S": "summary", "W": "found", "F": "fact", "X": "safety"}[key]] = text
    return items


def number(text):
    return float(text) if text else None


def main():
    text = content()
    out = []
    for row in json.loads((ROOT / "scripts/data/pubchem.json").read_text())["Table"]["Row"]:
        (z, symbol, name, weight, _, config, en, radius, ion, affinity, oxidation, state, melt, boil, density, block, _) = row["Cell"]
        z = int(z)
        name, aliases = NAMES.get(z, (name, []))
        predicted = "(" in config or z >= 109
        config = re.sub(r"\s*\(.*\)", "", config).replace("] ", "]")
        if z == 103: config = "[Rn]7s2 5f14 7p1"
        electrons = shells(config)
        assert sum(electrons) == z, (z, electrons)
        while electrons[-1] == 0: electrons.pop()
        group, period, x, y = position(z)
        melt, boil = number(melt), number(boil)
        if z in (6, 33): melt = None        # both turn straight to gas at normal pressure
        kind = "Gas" if "Gas" in state else "Liquid" if state == "Liquid" else "Solid"
        orbital = "s" if group in (1, 2) or z == 2 else "f" if group is None and z not in (71, 103) else "d" if group is None or group <= 12 else "p"
        out.append({"number": z, "symbol": symbol, "name": name, "aliases": aliases,
                    "mass": ISOTOPE.get(z) or WEIGHTS.get(z) or float(weight), "massIsIsotope": z in ISOTOPE,
                    "category": CATEGORY[block], "group": group, "period": period, "block": orbital, "column": x, "row": y,
                    "config": config, "shells": electrons, "predicted": predicted,
                    "electronegativity": number(en), "radius": number(radius), "ionization": number(ion),
                    "affinity": number(affinity), "oxidation": re.sub(r",\s*", ", ", oxidation) or None,
                    "state": kind, "melt": melt, "boil": boil, "sublimes": z in (6, 33), "density": number(density),
                    **text[z]})
    assert len(out) == 118 and len({(e["column"], e["row"]) for e in out}) == 118
    for e in out:
        assert e["uses"] and e["summary"] and e["found"] and e["fact"], e["name"]
    payload = json.dumps(out, ensure_ascii=False, separators=(",", ":"))
    targets = [ROOT / "LahLahElements/Resources/elements.json"]
    if ANDROID.exists(): targets.append(ANDROID / "app/src/main/assets/elements.json")
    for target in targets:
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(payload)
        print(f"Wrote {target} ({len(payload) // 1024} KB)")


if __name__ == "__main__":
    sys.exit(main())
