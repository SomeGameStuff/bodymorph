# Bodymorph Alterations

<img align="right" src="assets/Bodymorph.png" width="180" alt="A shapeshifter with a rabbit ear, a blue crystal eye and a green troll face">

Learn five transformation powers from Tolfdir at the College of Winterhold in Skyrim Special Edition. Bargain as a doll, haul goods as a horse, build reserves as a cow, escape as a rabbit or fight as a troll.

Each transformation lasts **7 minutes**. Cast the same power again to end it early. Practice in each form to unlock its signature power at tier 2 and earn a mastery perk at tier 4. Use the SkyUI Mod Configuration Menu (MCM) to adjust the body shape, appearance and gameplay of each form.

## Default effects

All five forms are **implemented** in this download. Each pair of values shows **tier 0 → tier 4**, including the mastery perk. Bonuses assume base Alteration 100. At skill 15 you get 66% of the listed stat bonuses, and at 50 you get 80%. Penalties stay the same.

| Form | Benefits | Trade-offs | Signature power at tier 2 |
| --- | --- | --- | --- |
| **Dollform** | +10 → +37 Speech, +60 → +108 armor and 5% better buying and selling prices | −12% → −24% speed, −10 → −22 melee damage and −15% → −31% Magicka regeneration | **Captivate** boosts Speech and distracts attackers. |
| **Horseform** | +50 → +150 Stamina, 0 → +250 carry weight and up to +20% → +60% speed. Walking restores 2 Stamina per second. | Unequips weapons, shields and hand spells. −10% → −26% Magicka regeneration. | **Second Wind** restores Stamina and briefly boosts carry weight and Stamina regeneration. Sprint toward an attacker to shove them. |
| **Cowform** | +25 → +125 Health, +25 → +65 Stamina and +30 → +110 carry weight. Meals and time outside combat build reserves. | −8% → −16% speed and −10% → −26% Magicka regeneration. Milk Mod Economy can ease the speed penalty. | **Nourishing Reserves** spends one reserve to restore Health and Stamina. Aim at a nearby follower to heal them too. |
| **Rabbitform** | +30% → +58% speed, +15 → +55 Sneak and half fall damage. Sneaking restores 1.5 Stamina per second. | −35 → −83 Health, −35 → −75 carry weight, −25 → −57 armor and −5% → −13% Magicka regeneration | **Evasive Leap** restores Stamina and briefly boosts speed and Sneak. |
| **Trollform** | +250 → +390 Health, +40 → +60 melee damage, +40 → +130 armor and 3% → 5% Health regeneration per second outside combat (1% → 2% in combat) | −20% → −24% speed, −100 fire resistance and no hand spells. Fire stops bonus healing for 10 seconds. Default recovery after fading is one game hour. | **Primal Roar** boosts melee damage and frightens weaker attackers. |

Horseform and Rabbitform also increase Stamina regeneration by 25% → 65% and 55% → 115% respectively. Horseform reaches full speed after about 10 seconds of running or sprinting on foot. Rabbitform jumps 15% → 35% higher at full skill with the Jumping Bonus Fix in powerofthree's Tweaks. See the [playthrough guide](PLAYTHROUGH-GUIDE.md) for all stat changes, equipment restrictions and practice objectives.

## Appearance and movement

The five released forms change body shape and hair color, apply temporary markings or makeup and play effects on entry and fade. The GitHub ZIP includes the scripts and markings for the five released forms. **Optional** effects such as movement clips and Cowform fur require separate assets. **Local prototype** refers to the separate Cat Form add-on for the NEFARAM test build.

| Form | Default appearance | Movement animations | Pending work |
| --- | --- | --- | --- |
| **Dollform** | Fuller bust and hips, narrower waist, softer muscle definition, pink hair, blush and nail polish. Porcelain tint deepens each tier. Lip tint starts at tier 2. **Optional** crystal eyes. | Standard movement | Test glassier eyes and articulated joints. |
| **Horseform** | Muscular legs, larger calves, slimmer waist, chestnut hair and hoof tint. **Optional** ears and a tail that grows from short to normal at tier 2 and long at tier 4. | Standard movement | Test a mane and galloping hoof sounds. |
| **Cowform** | Fuller bust, belly and hips, cream hair and spotted markings. With the **optional** accessory pack, progressive fur replaces spots and reaches the face at tier 4. Ears and horns start at tier 0, tail at 1, bell at 2, nose ring at 3 and hooves at 4. | **Optional** slow walk on all fours, sneak idle, sneak walk and sneak run | Test another coat pattern and horn shape. |
| **Rabbitform** | Wider hips, larger thighs and calves, slimmer waist, silver hair and hip markings. **Optional** pink eyes, fluffy tail and short Viera ears that grow at tier 2. | Standard movement | Test nose tint and whiskers. |
| **Trollform** | Broader shoulders, heavier muscles, slate hair, gray-green tint and patches. Body scale grows from 1.22× to 1.40× normal size. **Optional** amber eyes. | Standard movement | Test tusks, claws and rough skin. |
| **Cat Form** · **Local prototype** | Athletic build, yellow-green eyes, tufted ears, tail, temple markings and nail polish. **Fur covers the ears and tail only.** | **Local prototype** relaxed idle and forward, diagonal and sideways walks | Full-body fur, stealth progression, Tolfdir lesson, mastery and Night Prowl. |

Both animation sets use Open Animation Replacer (OAR) for female player characters in third person, outside combat with weapons sheathed. Cowform uses Beastess Sneak SE. Cat Form uses Runway Walk. Cat sneaking and backward walking use the existing animations. Form-specific idles, walks and runs for the other four forms are [planned](FORM-EXPANSION-PLAN.md).

The **Cat Form prototype** gives up to +5 Sneak while sneaking, −30 carry weight and −15 armor. On the test installation, use **Bodymorph Alterations → Cat Prototype → Learn Cat Form**. The [expansion plan](FORM-EXPANSION-PLAN.md) describes the proposed sixth lesson and abilities.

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

Visit Tolfdir at the College of Winterhold and ask about **Studies in Living Alteration**. Each lesson costs 100 gold and teaches its form's power. Select the power under **Magic → Powers**, close the menu and use your power button to transform. Only one form can be active at a time.

Practice in each form to advance its lesson and mastery. The MCM's **Progression** page shows objectives and requirements; **Forms** and **Morphs** let you adjust behavior and appearance. For a short preview, use a rehearsal in the MCM. Rehearsals show the tier 4 appearance and earn no lesson credit.

See the [playthrough guide](PLAYTHROUGH-GUIDE.md) for form abilities, progression, optional integrations and recovery. The [field tests](FIELD-TEST.md) describe ways to try each form on a separate save.

## Optional integrations

Milk Mod Economy and Soulgem Oven Integration Fork add form interactions. The appearance options use Calyps Animal Ears, Umamusume horse ears and tail, Chooey's Viera Ears Edit, the Cosplay Pack and compatible eye packs. Head parts and equipment depend on race, gender and free slots.

For the progressive Cowform coat, use the optional `BodymorphCowAccessories.esp` and its fur textures with **Tattoos** and **Progressive fur** enabled. Keep `bac.esp` disabled. See the [playthrough guide](PLAYTHROUGH-GUIDE.md) for accessory tiers and settings.

## Source and validation

Papyrus source is in `Source/Scripts`; compiled scripts and the plugin are included. Rebuilding requires the Papyrus compiler, dependency sources and the environment variables described in `Build-And-Validate.ps1`. Plugin generation uses `build/Build-Plugin.ps1` and local Mutagen libraries. Development scripts are provided for the NEFARAM environment and may need path adjustments elsewhere.

The project has offline regression checks; live gameplay, dialogue, rendering and save migration still require testing.
