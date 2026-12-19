"""Small image catalogue for the isolated level-camera review.
Run with the chronological list of accepted district tour labels. The last
visible pair for each body wins. Only the matching two frames may be used.
"""
import json
import os
from pathlib import Path
import sys

ROOT = Path(os.environ["AO_STUDIO"])
CAST = ("Kael", "Anwen", "Rook", "Mira", "Tor", "Elna", "Toma", "Senn",
        "Edric", "Vale", "Merrow", "Nessa", "Nera")
WILD = ("Ghoulkin", "Stalker", "Bog Wretch", "Gravebound Knight", "Bell-Eater",
        "Rootbound Colossus", "Ashwing", "White Hart", "Silt-Maw", "Millback",
        "Glassmoth", "Knell Leech", "Hearthscale", "Gallows Weaver", "Reed Choir",
        "Inkblind", "Cairn Mother", "Shroud Swimmer", "Raider", "Brute")
SCENES = (
    ("care", "At the heart of Greyfen", "P01 C01 C12 C11"),
    ("workers", "The village at work", "C04 C06 C02 C03 C05"),
    ("hearing", "Road and court", "C07 C08 C09 C10"),
    ("hunted", "Tracks through Wychwood", "M01 M02 M03 M19 M20"),
    ("giants", "The toll of the bell", "M04 M05 M06 M07"),
    ("beyond", "Above the tree line", "M08 M11 M13 M17"),
    ("bank", "On the damp bank", "M09 M10 M12 M15"),
    ("hidden", "Under stone and water", "M14 M16 M18"),
)


def shots(labels):
    found = {}
    for label in labels:
        document = json.loads((ROOT / "out" / (label + "-trip.json")).read_bytes())
        if document.get("fail") or document.get("faults"):
            raise ValueError(f"Review faults in {label}")
        for key, region in document["world"].items():
            for code, review in region.get("inspection", {}).items():
                if not review["shown"]:
                    continue
                stem = label + "-" + key + "_"
                # Kael is seen through his regular shoulder camera opposite
                # Anwen, then in the matching reverse cut on his own line.
                pair = [stem + ("C01" if code == "P01" else code) + "_walk",
                        stem + code + "_portrait"]
                for filename in pair:
                    if not (ROOT / "evidence" / (filename + ".png")).is_file():
                        raise FileNotFoundError(filename)
                found[code] = (pair, key, review["staged"])
    return found


def main(labels):
    pages = []
    evidence = shots(labels)
    seen = set()
    for key, title, ids in SCENES:
        actors = not ids.startswith('M')
        rows = []
        for code in ids.split():
            pair, region, stand = evidence[code]
            place = region.replace("_", " ").title()
            name = "Kael" if code == "P01" else (CAST[int(code[1:])] if actors else WILD[int(code[1:])-1])
            note = "Prepared actor staged for this view" if stand else "Live regional actor"
            rows.append({"label": f"{code}    {name}     /     {place}", "note": note, "frames": pair})
            if code in seen:
                raise ValueError(code)
            seen.add(code)
        pages.append({"name": "company-" + key, "title": title, "left": "Shoulder camera",
                      "right": "Conversation camera" if actors else "Story action camera", "rows": rows})
    if len(seen) != 33:
        raise ValueError("Incomplete roster")
    dest = ROOT / "out/company-index.json"
    dest.write_text(json.dumps({"pages": pages}, indent=2) + "\n", encoding="utf-8")
    print(len(pages), "sheets,", len(seen), "bodies,", len(seen)*2, "views")


if __name__ == "__main__":
    main(sys.argv[1:])
