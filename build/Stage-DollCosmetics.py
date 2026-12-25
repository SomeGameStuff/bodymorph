"""Local compatibility assets only. Never package the generated files."""
import argparse
import json
from pathlib import Path
from shutil import copyfile

parser = argparse.ArgumentParser()
parser.add_argument("mo2", type=Path)
parser.add_argument("stage", type=Path)
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
root = args.mo2 / "mods"
target = args.stage / "Textures/Actors/Character/slavetats"
if not args.check and target.resolve().is_relative_to(root.resolve()):
    raise ValueError("Use a staging folder outside MO2")
entries = []
for label, area, name, mod, src in [
    ("Doll Hand Polish", "Hands", "nails", "Simple Nail Polish",
     "character assets/overlays/SimpleNailPolish/SimpleNailPolishDefault3BA.dds"),
    ("Doll Blush", "Face", "blush", "Lovely Makeup 2 - Racemenu Overlays",
     "overlays/(SDZ21) Lovely Makeup 2/SDZ21 Lovely Makeup 2 Blush Cheeks 1 Soft.dds"),
    ("Doll Lip Tint", "Face", "lips", "[NoDelete] Lovely Makeup - Racemenu Overlays",
     "overlays/(SDZ21) Lovely Makeup/SDZ21 Lovely Makeup Lipstick Soft.dds")
]:
    source = root / mod / "Textures/Actors/Character" / src
    local = Path("BodymorphAlterations") / f"doll_local_{name}.dds"
    dest = target / local
    if not args.check:
        dest.parent.mkdir(parents=True, exist_ok=True)
        copyfile(source, dest)
    data = dest.read_bytes()
    if data[:4] != b"DDS " or data != source.read_bytes():
        raise ValueError(f"Unexpected overlay {dest}")
    entries.append(dict(name=label, section="Dollform Cosmetics", area=area, texture=str(local)))
catalog = target / "dollform_local.json"
if not args.check:
    catalog.write_text(json.dumps(entries, indent=4) + "\n", encoding="utf-8")
if json.loads(catalog.read_text(encoding="utf-8")) != entries:
    raise ValueError("Local catalog mismatch")
print("Verified makeup and nail overlays against all three local sources.")
