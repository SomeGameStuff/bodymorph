# Playthrough feature implementation

Requested scope: per-form controls and preview; readable status; themed activity
progression; Tolfdir initiation quests; persistent recovery; custom markings and
entry/fade feedback; Rabbitform integration with the active SGO4 Integration Fork.

Existing mod name and existing record IDs remain stable. New records use the
reserved 0x900+ range in Dollform.esp. Optional integrations have no added masters.
SGO uses its named actor-modifier API and published resource events. Pregnancy
and conception remain governed by SGO's own settings.

Implementation checklist:

- [x] Settings, presets, region controls, independent temporary preview.
- [x] Form status, time remaining, modifier ledger and next-tier information.
- [x] Activity bonuses and optional gates with visible progress.
- [x] Five Tolfdir training tasks with objectives and dialogue.
- [x] Token-aware stat/appearance journal and player-load repair.
- [x] Dedicated Troll/Rabbit markings and optional entry/fade sound/shader.
- [x] SGO Rabbit growth and Cow milk modifiers, resource-event progression.
- [ ] Compile, plugin round-trip validation, behavioral checks, install and merge.

Validation must distinguish offline checks from live Skyrim testing. Test legacy
effect cleanup as well as journalled casts, settings changes, preview cancellation,
SGO removal on fade/recovery, and all five dialogue objective paths.
