# Bodymorph Alterations · Where to take Mastery next

Planning draft · 13 December 2026 · Baseline [Mastery 2026.12.13.3](PLAYTHROUGH-GUIDE.md) · Five existing forms

**Start with Cowform and Rabbitform.** Give Cowform a reason to visit a working dairy and give Rabbitform a private journal that responds to Fertility Mode. Both should change the choices a character makes during a normal day. Keep every route optional, with the current five mastery paths always available.

These are proposals for after the [current playtest](FIELD-TEST.md). The [integration notes](INTEGRATION-NOTES.md) distinguish what the installed mods actually expose from what needs proving.

For current appearance priorities, Trollform balance and the proposed sixth form, see the [form expansion plan](FORM-EXPANSION-PLAN.md).

## An evening in Whiterun

You arrive with a letter from the Missives board, sore from the road. The innkeeper asks if you'll play tonight. A successful tune in Dollform earns you a different line from Tolfdir when you next visit the College. If instead you finish a shift at a milk pump, you can keep the proceeds or sell through Milk Mod Economy. The next morning your notebook remembers which work you chose. Neither job needs a new quest giver.

A different character can keep their studies private. Leave the inn before dawn in Rabbitform, avoid a patrol and reach shelter. If you enabled Fertility Mode observations, the journal can reflect how the journey felt that day. The patrol and the innkeeper know only what they witnessed.

## What to build, in order

| Order | Deliverable | Ready to ship when |
| --- | --- | --- |
| 1 | Clear integration settings, an observation-only MME mode and a private event log | A player can tell what will persist before their first cast. Observation never registers a maid or changes supplies. |
| 2 | **A Morning at the Dairy** and **The Quiet Mile** | Real MME and FM signals pass the checks below. Both lessons work without those mods. |
| 3 | Tolfdir debriefs, a field notebook and less HUD chatter | Every form has one choice the game remembers, with an ordinary dialogue fallback. |
| 4 | One bard performance, one courier route and one cold-weather journey | Each activity can be distinguished from an interruption, a reload and a second mod changing the same value. |
| 5 | Optional witness reactions and cross-mod stories | Reactions stay local and infrequent. Private information never enters dialogue or AI context. |

### Cowform · A Morning at the Dairy

Tolfdir asks how the student knows when enough is enough. Choose a trade shift or a quiet rest. Either earns the same lesson entry. A shift can finish at a pump or by another MME-supported method. Let MME handle payment, storage and inventory.

- **Offer three explicit modes.** Off retains peaceful practice. Observe recognizes a player already registered with MME. Assisted keeps today's registration and production features, with separate permission for registration and lactacid. Preserve existing saves' choices during migration. Tell new players before enrollment that fading does not undo it.
- **Make one completed shift count once.** A positive player bottle result earns a notebook entry and an alternate way to complete the Cow challenge at tier 3. Never count the same stock again as fresh production or create a second reserve. For the first version, cap shift credit at one per game day. A zero result can get sympathetic text and no credit.
- **Give the uniform a purpose.** Recognize one of the installed MilkMaid aprons if already worn. Offer a line about a professional shift. No outfit requirement, forced equipment or better prices. Check clipping first.
- **Let the player define the lesson.** “I learned to earn my keep” or “I learned when to stop.” Remember the answer in Tolfdir's next greeting. Either route gives the existing reward.

### Rabbitform · The Quiet Mile

Offer a new field note for completing a stretch of the existing stealth challenge and reaching safety. Use one normal cast. Record the first qualifying journey of the day. A player can always pursue the current escape or stealth route.

- **Private observation, off by default.** With permission and a fresh Fertility Mode reading, offer a different journal line or a choice to rest. During recovery, a safe night's rest after the walk can finish the note. An unknown reading uses the ordinary travel text. No stage, pregnancy or outcome is required for mastery.
- **Respect what the player knows.** A hidden FM widget should never become a surprise reveal. Default to neutral language. Only show explicit cycle details in a separate, player-opened view if requested. Never give NPCs or SkyrimNet the reading.
- **Let alchemy carry the stronger choice.** A later elective could ask the player to investigate FM's existing potions at the College. Let the player obtain and use their chosen item through FM. A written observation is equally valid. Avoid automatic doses, altered global odds and permanent cycle changes.

*Example note — “I heard the patrol long before I saw their torches. For once I let them pass. I was home before the rain.”*

### An optional link between the two

**A Season of Rest.** If FM reports recovery and the player already works with MME, offer a private choice between a quiet day and a normal shift. Either finishes the same note. The character may return to work on their own terms. No automatic registration, free stock, production multiplier or obligation. FM recovery, MME inventory and Bodymorph reserves remain independent.

## Give the other three forms a life outside combat

| Form | Scene and decision | Evidence needed | Current fallback |
| --- | --- | --- | --- |
| Doll | **A Room of One's Own.** Play a set with Skyrim's Got Talent. Choose to take a bow or leave quietly. A difficult performance still makes a good story. | A player performance completed during the cast. An applause flag alone is insufficient. | A trade or persuasion prompts a note about winning someone's trust. |
| Horse | **Letters Through the Snow.** Carry one Whiterun Missives letter. Keep a promise to deliver it, even if the form fades en route. | Confirm a real job, meaningful travel in form and a successful hand-in. Keep only a pending journey note across casts. | The existing loaded delivery earns the same debrief. |
| Troll | **The Warmest Stone.** Return from a cold stretch of road to shelter. Decide whether to spend the night by the fire or press on. | SunHelm cold active, a credible warming trend and a tested shelter or rest cue. Warming alone cannot identify a campfire. | A lull after combat and a safe rest prompt the reflection. |

## How Tolfdir could remember the player

A debrief can fit in two short lines. For the dairy lesson, start with “When the spell began to fade, what made you decide to stop?”

| Player answer | Tolfdir's reply | Later callback |
| --- | --- | --- |
| “I had earned enough to pay for the next lesson.” | “Then I shall have to think of a harder question for you.” | At the next lesson he asks whether the road paid better than the College. |
| “I was tired. I wanted to see whether I could let the spell go.” | “Good. You heard yourself over the spell. That's rather difficult.” | At graduation he asks the student to teach a novice how to end a spell. |

Use only what the player chose to tell him. A tome-trained character can volunteer a story on their first visit. A quiet character can decline without losing XP or blocking graduation.

## Quality work that pays for every form

- **Make Tolfdir a teacher.** Give each lesson an opening question and two short reflections. Store one answer per form. At graduation, recall the first lesson and the last choice. Keep the current fee, XP and quest IDs. Test with Obscure's College and College tuition enabled.
- **Write a small notebook.** Keep the latest five entries plus one choice per form, visible from Progression. Record meaningful moments only. Add a quiet HUD option that keeps failures and expiry warnings. Stop after one optional comment per scene.
- **Keep the shape readable.** Add a preset that softens only Bodymorph's belly and bust contributions when FM, MME or other morphs overlap. Compare the same outfit, pose and lighting before, during and after. Preserve ongoing changes made by other mods.
- **Treat defeat as an interruption.** While Acheron controls the player, suppress chatter, rehearsal starts and false escape credit. Keep cleanup running. Resume quietly after rescue. A rescue should never count as a successful escape.
- **Make failures explain themselves.** Show missing, disabled, waiting for data, observing or assisted for each provider. Keep the last accepted or rejected event reason in Diagnostics. Store no raw FM text. A single screenshot should tell us why a lesson failed to advance.

## Keep testing short

For the current build, use the [two quick rehearsals](FIELD-TEST.md). Rehearsals deliberately skip provider progression. If you have time during ordinary play, note whether any outfit clips, which message repeats, and whether the character feels different to play after the visual change.

For future builds, test one integration per session. Add a developer-only event replay that feeds examples to the decision logic without sending real mod events, awarding progress or touching inventory. Check duplicates, interrupted sessions, stale saves and missing providers offline first. Then verify just one real event and one rejection in game. Keep a known-good save before changing any provider settings.
