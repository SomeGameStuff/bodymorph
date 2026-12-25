# Bodymorph Mastery expansion plan

25 December 2026 | [Play guide](PLAYTHROUGH-GUIDE.md) | [Field checks](FIELD-TEST.md) | [Lesson and integration roadmap](ROADMAP.md)

## Current priority

Make each form recognizable as it progresses from tier 0 to 4. Start with assets that already win on NEF-ORD-Asha-Test. Keep mature looks intact, make early changes deliberate and leave no residual marks. Cat Form is a design for a sixth form. It is not yet a playable spell.

### First visual pass and balance

- Dollform gradually blends the player's original skin toward the existing porcelain tone. Trollform builds toward the existing moss green. Use 20%, 40%, 60%, 80% and 100% of the color difference. Never recolor shared game forms.
- Horseform wears the short tail at tiers 0 and 1, normal at 2 and 3, and long at 4. Keep the player's own equipment if slot 40 is occupied. Only replace a tail the cast still owns.
- Offer a per-form switch to keep the previous constant color or normal tail. Respect existing feature switches and presets. Rehearsals show the mastered look.
- Normal Trollform blocks hand spells from tier 0. Leave weapons, shouts, powers, Primal Roar and the ability to dismiss the form available. Keep this rule separate from equipment and clothing preferences.
- Acceptance requires correct appearance on entry, promotion, reload and recast, including recovery with a third-party skin or equipment change. Compare under the same light in third person. Check neck, wrists and ankles as well as the face.

### Following visual passes

| Form | Already available | Next visual work and acceptance |
| --- | --- | --- |
| Doll | Crystal eyes, porcelain tint, polish, blush and lip color | Test a glassier eye option at mastery. Only add articulated joints if the hand, neck and body textures meet cleanly. No generic body stripes. |
| Horse | Ears and three tail lengths | Test a mane compatible with the ears, then restrained hoof sounds at a gallop. Confirm the player's hair returns and audio stops on fade. |
| Cow | Progressive BAC fur, tail, bell, horns, hooves and optional udder | Compare a second coat pattern and horn silhouette. Keep MilkMaid outfits and boots compatible. Never stack a white mark over the coat. |
| Rabbit | Viera ear growth, pink eyes and fluffy tail | Try a small nose tint and short whiskers on a face-only layer. Keep ear growth visible without a helmet and reject facial seams. |
| Troll | Amber eyes, larger build and green tone | Test short tusks and claws before rough skin. Reject pieces that clip during speech, weapon grips or blocking. Check heavy muscle sliders against armor. |

Use installed items first. Verify record, model, slots, skeleton and race support before adding a dependency. Test helmet, hood, satchel, gloves and boots. If an asset fails or is absent, skip only that feature. Keep cosmetic settings independent of buffs. No new permanent skin, dialogue or equipment changes by default.

## Cat Form design

**Role.** A patient infiltrator who chooses when to cross a lit room. Rabbitform wins by speed and escape. Cat Form wins through quiet, deliberate movement, vision in darkness and a short window to slip past a sentry. Avoid a race swap, automatic crimes, free invisibility and unbounded Sneak bonuses.

### Visual prototype

| Tier | Look | Mechanical milestone |
| --- | --- | --- |
| 0 | Green slit pupils and pointed ears | Crouch-walking reduces footstep noise. Heavy armor weakens the benefit. |
| 1 | Add a slim matching tail | Two seconds motionless in sneak prepares a quiet approach. |
| 2 | Subtle nose tint and short whiskers if compatible | Unlock **Night Prowl**. |
| 3 | Paw-like nails, optional faint markings at the temples | Complete **The Silent Crossing** for mastery. |
| 4 | Choose **Midnight** with black accents and pale gold eyes or **Wildwood** with warm brown accents and green eyes | Longer Night Prowl and a choice of look. |

**Verified local candidates.** The records and meshes below exist on the test profile. Fit, clipping, tint and physics still need an in-game fitting. IDs are local to the named plugins. Both Feral Eyes choices use HeadPartsAllRacesMinusBeast. Keep a beast character's native eyes, ears and tail. Check the actual race at cast time and skip occupied slots.

| Part | Plugin and local ID | Check |
| --- | --- | --- |
| Khajiit ears | calyps-animal-ears.esp 0xD62 | Slot 43. Test against human ears, hair and helmets. |
| Cosplay Cat Tail | [Caenarvon] Cosplay Pack.esp 0xE49 | Slot 40. Female world model. Check crouch, sitting, physics and color match. |
| Green eyes | FeralEyes.esp 0x82D | Female eye head part. Save original and restore only if still owned. |
| Pale yellow eyes | FeralEyes.esp 0x80F | Alternate for Midnight. Check compatibility and low light. |

**Fitting checklist.** Start with the ears and tail together on the current character using a separate test save. Inspect the base of the ears through the hair, the tail root while crouching and the silhouette from behind. Fit the eyes last. The two eye textures resolve to Feral Eyes on this profile. Check them at night and by a torch before picking a default. Keep whiskers and nails out of the first prototype until clean layers are available.

**Proposed balance.** Start at +5 Sneak and reach +15 at mastery while crouched. Scale positive bonuses with the same base Alteration snapshot as the other forms. Give up 30 carry weight and 15 armor for the duration. No permanent fall protection or sprint bonus. Sprinting, attacking or detection breaks a prepared approach. The first draft should tune sound reduction against the installed stealth perks and Muffle before adding numerical bonuses.

**Night Prowl.** At tier 2, use the power for 12 seconds of night vision and quieter footsteps. Tier 4 extends it to 16 seconds. Use the existing 15-game-minute cooldown. Avoid adding another screen effect when night vision is already active. Stop only the effect owned by this cast.

**Lesson.** Tolfdir asks the player to cross guarded space quietly. Suggested journal line is "Move unseen in sneak for 60 seconds near watchful enemies. 0/60." Earn one point per six qualifying seconds, ten total. Require actual crouched travel on foot near a living hostile observer who has not detected the player. No credit for idling, followers, dead actors, loading doors, teleporting or rehearsals. Show progress and direct the player back to Tolfdir when complete. Use the existing lesson reward once. Provide an open practice route with no trespass, pickpocket or combat requirement.

**The Silent Crossing.** At tier 3, pass two distinct hostile sentries undetected in one cast. Use a proximity entry, meaningful travel and exit for each witness, with a clear success cue. Detection resets only the current attempt. If witness tracking proves unreliable, use 30 continuous seconds of qualifying travel instead. Keep the objective and counter aligned with the actual trigger.

**Build sequence.** Fit the three existing assets in a reversible preview. Test movement and detection against the active stealth mods. Prototype the power and penalties. Only then add the sixth form, lesson, MCM and dialogue. Audit five-element arrays, token bounds, globals, graduation, recovery, descriptions, SkyrimNet and save migration. Preserve previous graduates and reward claims. Validate fresh and existing saves, occupied slots, disabled assets and full removal.

**Record allocation constraint.** The existing graduation branch, topic and response occupy local IDs `0x94A`, `0x96A` and `0x98A`. Extending the current lesson ID arithmetic to a sixth form would collide with those records. Allocate Cat Form's lesson records separately and preserve the graduation IDs for existing saves; update the builder's removal and validation logic to match.

## Later gameplay work

| Form | Ability experiments | Environmental incentive | Tier 4 choice |
| --- | --- | --- | --- |
| Doll | Stillness reduces detection. Successful persuasion briefly improves enchantment effectiveness. | Shops, palaces and populated settlements | Enchantress or Living Construct |
| Horse | Gallop dust and a stronger charge when loaded. Keep the existing nearby horse Stamina recovery. | Roads and stables | Warhorse or Packhorse |
| Cow | Better milk quality at higher tiers. Extend current grazing to production. Restore reserves after safe sleep. | Farms and pastures | Dairy Queen or Nurturer |
| Rabbit | Sense nearby enemies in sneak. Explore chained jumps and an escape speed burst without extra jump XP. | Forests and wilderness | Fleetfoot or Shadow Hare |
| Troll | Stagger on heavy attacks, capped wounded regeneration and a roar that scares wildlife. Reassess after the hand-spell restriction. | Caves, mountains and cold weather | Berserker or Regenerator |
| Cat | Test detection, deliberate steps and Night Prowl before expanding. | Dark interiors and nighttime streets | Decide after the stealth prototype |

Tolfdir should offer one specialization per mastered form. Make the choice persist, apply its effects only while transformed and provide a clear way to retrain. Test existing graduates first.

## Integrations and order

1. Finish the visual pass, compare screenshots at all five tiers, then fit Cat Form accessories.
2. Validate Trollform balance and prototype Cat Form stealth. Test one environmental bonus per form using location and weather signals already available. Avoid repeated polling when untransformed.
3. Use Open Animation Replacer for form-specific idles, walks and runs. Keep the existing Cowform movement rules. Require player-only conditions and a clean return to normal animations.
4. Add specialization choices and advanced Tolfdir lessons with visible requirements and a concrete turn-in reward.
5. Extend SkyrimNet companion memory to witnessed forms and favorites. Keep private information out of dialogue. Explore optional MME production, SunHelm hunger, warmth and fatigue, and Rabbitform Fertility Mode notes using the separate roadmap. Each integration needs a working fallback without its provider.
