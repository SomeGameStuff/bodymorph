# Bodymorph Alterations

Bodymorph Alterations adds five transformation powers to Skyrim Special Edition: Dollform, Horseform, Cowform, Rabbitform and Trollform. Each form changes your appearance and abilities and has its own progression, mastery challenge and signature power. The mod includes a SkyUI menu for appearance, gameplay and recovery settings.

## Requirements

- Skyrim Special Edition / Anniversary Edition and a matching SKSE64
- SkyUI
- RaceMenu, with a body and outfits built with body morphs enabled in BodySlide
- PapyrusUtil, JContainers, and powerofthree's Papyrus Extender
- SlaveTats and the OAroused API
- Description Framework for dynamic spell descriptions

The mod was built and checked against the NEFARAM setup on Skyrim 1.6.1170. Compatibility with other setups has not been verified.

## Installation

1. Install the requirements for your game version.
2. Download this repository as a ZIP using **Code → Download ZIP**, and install it with your mod manager. The mod root contains `Dollform.esp`, `Scripts`, `SEQ`, `SKSE`, and `Textures`.
3. Enable the mod and `Dollform.esp` in your load order. Install only one copy of Bodymorph Alterations.
4. Start the game through SKSE and allow SkyUI time to register **Bodymorph Alterations** in the Mod Configuration Menu.

When updating an existing save, end any active transformation and make a separate save first. Keep the old version and save for rollback. Preserve your existing `UserPreset.json` if you use presets.

If the MCM does not appear on an existing save, open the console while untransformed and enter `bat BodymorphStartMCM`.

## Getting started

Visit Tolfdir at the College of Winterhold and ask about **Studies in Living Alteration**. Each lesson costs 100 gold and teaches its form's power. Select the power under **Magic → Powers**, close the menu and use your power button to transform. Use the same power again to end the transformation. Only one form can be active at a time.

Practice in each form to advance its lesson and mastery. The MCM's **Progression** page shows objectives and requirements; **Forms** and **Morphs** let you adjust behavior and appearance. From tier 2, each form also has a signature power available while transformed.

See the [playthrough guide](PLAYTHROUGH-GUIDE.md) for form abilities, progression, optional integrations and recovery. The [field tests](FIELD-TEST.md) describe ways to try each form on a separate save.

## Optional integrations

Milk Mod Economy, Soulgem Oven Integration Fork and other supported mods provide additional form interactions. Appearance options can use Calyps Animal Ears, the Umamusume horse ear and tail plugins, and the optional Cowform accessories when installed separately. Open Animation Replacer and compatible animations can provide Cowform movement. These third-party assets are not included here; see the playthrough guide for details.

## Source and validation

Papyrus source is in `Source/Scripts`; compiled scripts and the plugin are included. Rebuilding requires the Papyrus compiler, dependency sources and the environment variables described in `Build-And-Validate.ps1`. Plugin generation uses `build/Build-Plugin.ps1` and local Mutagen libraries. Development scripts are provided for the NEFARAM environment and may need path adjustments elsewhere.

The project has offline regression checks; live gameplay, dialogue, rendering and save migration still require testing.
