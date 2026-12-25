# Bodymorph integration research

[Design roadmap](ROADMAP.md) · 13 December 2026 · NEF-ORD-Asha-Test · Mastery baseline f22f787

This is a source and load-order review. It establishes record identities, script calls and likely test cases. Live event timing, MCM settings, appearance and quest transitions still require in-game checks. The candidate build was inactive during inspection.

**Evidence conventions.** IDs below are local to the named plugin. Resolve by filename and local ID, never by the profile's runtime prefix. “Observed” means the winning record or script contains the behavior. “Proposed” describes future work. Recheck the winning copy after changing profiles or updating mods.

## What is active here

| Enabled in this profile | What the current build does |
| --- | --- |
| Fertility Mode.esm and Fertility Mode 3 Fixes and Updates.esp | Rabbit's [DetectFertilityMode](Source/Scripts/cfl_RabbitformEffect.psc) is an empty legacy function. The [MCM](Source/Scripts/cfl_DollformMCM.psc) helper probes an unrelated record at 0xD62. Replace that probe before advertising support. |
| MilkModNEW.esp, MilkMod_MilkPumpsBasic.esp, CF and ZaZ patches | [Cowform](Source/Scripts/cfl_CowformEffect.psc) can enroll the player, apply production and supplements, then request a size refresh. [Player alias](Source/Scripts/cfl_BodymorphPlayerAlias.psc) listens for SGO milk and gem events. MME session completion is currently unhandled. |
| [Odd] MilkMaid.esp | Clothing records. This is separate from MME's registration and inventory. |
| SLIF NG, Aroused BodyMorphs, Skyrim's Got Talent, Missives, SunHelm, Campfire, Acheron and SkyrimNet | Candidates for visual compatibility, stories or interruption handling. Presence alone cannot establish whether their features are running in a save. |

SGO4 Integration Fork scripts and assets, Feral Bodymorph Addon, RaceMenu Appearance Slots, Higher Fertility and Lola Milk Economy are disabled here. Retain existing SGO/Feral compatibility. Avoid building a required objective on any of these. Submissive Lola itself is enabled. Revisit the [separate milk economy add-on](../lola-milk-economy/README.md) only on a profile using it, to avoid double assignment or payment.

## 1 · Milk Mod Economy

**Observed in MilkModNEW.bsa** — `MilkQUEST.MilkingCycle` creates `MME_MilkingDone` at the end of the session. The payload is a Form followed by three Ints. Consume the actor and bottle count. Accept the final two counters in the callback signature and discard them. Bottle handling can route through a container, sale or other outcome before dispatch. A positive result indicates session output. It cannot prove an inventory increase, a sale or use of a specific pump.

- `MME_MilkCycleComplete` is a broad cycle notification with no player yield. It can invalidate a display cache. Never award activity from it.
- `MME_MilkQUEST` is 0x00E209 in MilkModNEW.esp. Check it is running, and use the current registration checks for both arrays. Never call `AssignSlot` in Observe mode.
- In this build of `MME_Storage`, `getMilkCurrent`, `getMaidLevel` and `getLactacidCurrent` read existing values. **getMilkMaximum can initialize storage.** Omit capacity from a strictly observational display until a side-effect-free path is proven. Sample status only on page open or a meaningful event.
- `MilkQUEST.isPregnant` checks the legacy key `_JSW_FM_PregnantDay` among other sources. The separate `MME_FM.IsPregnant` implementation returns false. Neither proves that this FM build keeps that key current. Avoid mirroring pregnancy into MME or applying extra production based on that key.

**Proposed first patch.** Register on the existing player alias at init and reload. Accept only a player result with bottles above zero during an eligible, settled, normal Cow cast. Capture the current owner and recheck before committing. The provider sends no cast ID. Duplicate suppression needs a saved last-credit day plus a per-cast flag. A delayed callback crossing casts is ambiguous. Reject uncertain cases and first run diagnostics without credit. Keep current [Produced](Source/Scripts/cfl_BodymorphRuntime.psc) accounting separate. It already converts measured growth to activity and reserves. Use a separate optional challenge completion flag for a shift.

**Short test.** Compare a normal player session with an empty or cancelled one. Repeat after reloading mid-session. Check that only one shift is recorded and that Bodymorph adds no items or gold. In Observe mode, an unregistered character must remain unregistered. Test the peaceful fallback with a full provider.

**Uniform.** In [Odd] MilkMaid.esp, the four apron records 0x807, 0x81D, 0x820 and 0xD6E use slot 52. Cowform's own restrictions target 32, 30 and 31. Check the actual worn record against this small list. Do not infer an apron from the slot or force a swap. Verify with the body mesh and other equipment in game.

## 2 · Fertility Mode 3 Fixes and Updates

**Observed in the winning patch archive.** The most useful passive signal is `FMPatchWidgetUpdate`. The sender is `_JSW_SUB_MiscUtilQuest.OnUpdateWidgetContent`. The consumer is `_JSW_SUB_WidgetCycle.OnFMPUpdateContent`. The payload order is Float alpha, String text, Int stateID, Float percent, Float left, Float top. This is a version-specific UI event. Treat a future signature change as unsupported.

| Observed state | Suggested interpretation |
| --- | --- |
| 0, 1 | Pre-fertile or ovulation-related state. A state is never a probability or guarantee. |
| 2, 3, 7 | Neutral fallback. The disabled or untracked branch also emits 2, blank text and zero alpha. |
| 4, 5, 6, 20 | Pregnancy-related states. Collapse to one optional private journal category. |
| 8 | Recovery. Offer the optional rest note. |
| Other, blank, hidden or stale | Unknown. Use the ordinary route. |

**Proposed reader.** Listen only after opt-in. Check for blank text without saving or parsing it. Ignore hidden data, coordinates and percent. The meaning of percent varies by stage. Cache a coarse category and game time only. Clear it on load, disabling or time rollback. Start with a six-game-hour expiry and verify actual cadence. Never request an update by firing provider events. `FertilityModeActorsUpdated` carries a Boolean on a regular poll, with no player state. Never credit repeated widget updates or hotkey presses. Let a real walk or rest earn the note.

**Avoid the misleading shortcut.** `_JSW_SUB_FertilityEffect` sends `FertilityModeFertilityBuff` with a Form. In `_JSW_SUB_SpellHandler.FMApplyFertilityBuff` one branch resets a tracked actor's refractory period and the female player branch refreshes the widget. The actual calculation checks effects and keywords in `_JSW_SUB_MiscUtilQuest.CalculateFertility`, with rolls handled by `_JSW_SUB_ScheduledUpdater`. Never send the event as a Rabbit bonus. Do not write cycle arrays, ranks or globals. FM's existing Potion of Fertility (0x58D2) and Potion of Reduced Fertility (0x58D7) are defined in Fertility Mode.esm and overridden by the patch. Keep their use voluntary and entirely provider-owned.

**Short test.** Start in the unknown state, then observe one ordinary FM update. Hide the widget and toggle it twice. Reload and turn integration off. Expect no retained private text, no duplicate credit, no forced refresh and a playable stealth path in every case. Use synthetic events for other stages.

## 3 · Other leads worth prototyping

| Signal observed locally | Proposed use and first rejection test |
| --- | --- |
| `_JSW_SUB_MorphPC`, `MME_BodyMod` and [Bodymorph presets](Source/Scripts/cfl_BodymorphRuntime.psc) share sliders including PregnancyBelly and BreastsSH. FM can use either NiOverride or SLIF. | Offer a reduced-overlap preset. Check another provider changing mid-cast survives fade and recovery. Never clear an entire slider or restore a saved combined silhouette. |
| The Player Reactions Addon wins `_talent_playinstrument.pex`. `MessageAndEXP` sets the ovation global before judging quality. Instrument experience can increase by zero. | For Doll, compare player performance timing and instrument progress. Test an interrupted song, a poor performance and an NPC-only set. If a reliable completion cue cannot be established, keep it journal-only. |
| Missives.esp defines `_M_QuestWhiterunCourierLetterLow` at 0xBA9E. | For Horse, trace accept, success, expiry, abandonment and reuse on this one quest before extending to other holds. A stopped quest or change in gold cannot establish delivery. |
| SunHelmSurvival.esp has `_SHColdActive` at 0x79441D and `_SHCurrentColdLevel` at 0x6A13C5. `_SHColdSystem` maintains them. | For Troll, use a trend sampled on existing updates. Test cold disabled, fast travel and magical warmth. Campfire-specific recognition needs separate proof. Never change exposure. |
| Acheron's local API exposes `IsDefeated`, alias registration for defeat and rescue, and `OnActorDefeated` / `OnActorRescued`. | For Rabbit, distinguish an escape from defeat. Filter to the player, reconcile on load, then require a new combat episode after rescue. Test a follower defeat too. |
| SkyrimNet Core's `SkyrimNetApi` exposes `IsEventTypeRegistered` and `RegisterShortLivedEvent`. | Verify event schema, audience and retention before opting in. Pilot one witnessed public transformation. A short lifetime does not prove privacy. Never send FM data, MME quantities, hidden transformations or rehearsal events. Keep authored dialogue available offline. |

## Verification and maintenance

Use houseCARL load-order status, records and asset winners for the test profile. Inspect the winning PEX when a loose source and loaded archive differ. The script and function names above are the lookup points. No third-party scripts belong in the package. Check optional providers through isolated adapters and test a profile without each dependency. Reuse the existing alias and update cadence. Keep provider detection, user permission, live readiness and successful outcomes distinct.

Extend the [compiled-script tests](build/BodymorphPexTests.java) with duplicate and late callbacks, stale owner tokens, rehearsal isolation, unavailable providers and old saves. Add any new plugin bindings to [record validation](build/Test-Review.ps1). Log only a short reason and event kind. The first live run should have credit and external writes disabled.
