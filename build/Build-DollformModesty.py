"""Build a profile-specific OAR override from the active Advanced Nudity Detection config."""
import argparse
import copy
import json
from pathlib import Path

FOLDER = Path("Meshes/actors/character/animations/OpenAnimationReplacer/KP_nudePC")
MASTER = "Modesty PC Master settings"
EFFECTS = ("812", "A71", "816", "A72", "818", "A73")  # Doll, Horse and Cow, including rehearsal


def read(file):
    return json.loads(file.read_text(encoding="utf-8-sig"))


def master(data):
    preset, = (p for p in data["conditionPresets"] if p["name"] == MASTER)
    return preset["conditions"]


def check_coverage(original, detection):
    covered = 0
    for config in original.glob("*/config.json"):
        override = detection / config.parent.name / "user.json"
        data = read(override if override.exists() else config)
        if not any(config.parent.rglob("*.hkx")) and not data.get("overrideAnimationsFolder"):
            continue  # settings switches have no animation files
        if not any(c["condition"] == "PRESET" and c.get("Preset") == MASTER
                   and not c.get("disabled") and not c.get("negated") for c in data["conditions"]):
            raise ValueError(f"Missing active PC master condition in {config.parent.name}")
        covered += 1
    if covered < 30:
        raise ValueError(f"Expected at least 30 player animation groups, got {covered}")
    return covered


def verify(data, source):
    # OAR replaces the whole document. The new guards must be the only change.
    clone = copy.deepcopy(data)
    conditions = master(clone)
    guards = conditions[:len(EFFECTS)]
    del conditions[:len(EFFECTS)]
    if clone != source:
        raise ValueError("The upstream detection settings changed")
    for active, expected in ((set(), True), ({"812"}, False), ({"A71"}, False),
                             ({"812", "A71"}, False), ({"A74", "A75"}, True), *(({fx}, False) for fx in EFFECTS)):
        allowed = all(g["negated"] and g["condition"] == "HasMagicEffect"
                      and g["Active effects only"] and g["Magic effect"]["pluginName"] == "Dollform.esp"
                      and g["Magic effect"]["formID"] not in active for g in guards)
        if allowed != expected:
            raise ValueError(f"Unexpected form guard for {active}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mo2", type=Path)
    parser.add_argument("output", type=Path, help="Staging folder, or installed add-on with --check")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    mods = args.mo2 / "mods"
    original = mods / "Dynamic Feminine Female Modesty Animations OAR" / FOLDER
    detection = mods / "Advanced Nudity Detection" / FOLDER
    source = read(detection / "user.json")
    covered = check_coverage(original, detection)
    patched = copy.deepcopy(source)
    master(patched)[:0] = [
        {"condition": "HasMagicEffect", "requiredVersion": "1.0.0.0", "negated": True,
         "Magic effect": {"pluginName": "Dollform.esp", "formID": local},
         "Active effects only": True}
        for local in EFFECTS
    ]
    target = args.output / FOLDER / "user.json"
    if not args.check:
        if target.resolve().is_relative_to(mods.resolve()):
            raise ValueError("Build in staging before deploying the add-on")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(patched, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    installed = read(target)
    verify(installed, source)
    if installed != patched:
        raise ValueError("Unexpected override")
    print(f"Verified Doll, Horse and Cow exclusions across {covered} player animation groups.")


if __name__ == "__main__":
    main()
