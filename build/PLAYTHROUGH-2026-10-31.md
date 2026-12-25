# Bodymorph Alterations: playthrough features

Update the existing Bodymorph Alterations mod. Keep Dollform.esp enabled in the
same load-order slot. Existing form IDs and learned powers are preserved.
New features use a start-enabled training/recovery quest and player alias.

## Controls and preview

The MCM now has Status, Debug, Diagnostics, Tuning, Forms, Appearance, Progression,
and Integrations pages. Click **Selected form** to cycle through the five forms.

Forms provides independent enable, hair, tattoo, clothing-restriction, effects,
and relevant horn/aura/SGO/MME toggles. Change settings between casts. Appearance
provides strength plus bust, belly, muscle, legs, hips, waist, and arms sliders
from 0 to 2. Shared tuning still multiplies the individual form's morph strength.

Appearance preview uses the same morph preset with separate preview keys. It
expires after eight seconds of update time and is cleared on load or a new cast.
It changes appearance only. It does not apply stats, strip clothing, add tattoos,
grant progression, or apply SGO modifiers. Closing and reopening MCM is allowed.

Reset defaults affects only the selected form. Save/load preset stores each form
independently in `SKSE/Plugins/Dollform/UserPreset.json`; deployment preserves that
file. Settings also persist with the save through PapyrusUtil.

## Progression and status

The Status page shows sampled remaining time, the next tier, the mentor task,
and journalled active stat contributions. Existing active effects from older
versions are identified as legacy casts until recast; their cleanup still uses
their saved local deltas.

Active time remains the baseline. The following activities also earn points:

| Form | Activities |
|---|---|
| Doll | Successful enemy aura distractions/staggers; unclothed presence in towns, cities, or inns |
| Horse | Sprinting and carrying at least 75% of carry capacity |
| Cow | Actual MME/SGO milk increases and SGO milking events; peaceful resting when neither provider is enabled/available |
| Rabbit | Sprinting, jumps, SGO incubation and gem-birth events |
| Troll | Combat time and melee swing events |

By default a point contributes three extra use seconds. Activities accelerate
attunement without making an optional provider mandatory. Progression can disable
that bonus or enable secondary gates for tiers 2, 3, and 4 at 30, 60, and 90 total
activity points. Previously earned tiers are retained when gates are enabled.

## Tolfdir lessons

Tolfdir offers five new dialogue lessons at 100 gold each. Accepting a lesson
teaches the practice power and adds an objective under **Studies in Living
Alteration**. Earn ten new points for that form after accepting, then return to
Tolfdir. Completing the lesson awards Alteration experience and at least tier-one
attunement. Each lesson charges once and can be completed once. Progression shows
the current task; the return objective points toward Tolfdir.

Existing powers and vendor tomes remain usable. Lessons are an additional
acquisition/training route and do not remove knowledge from an existing save.
The dialogue is original unvoiced dialogue with forced subtitles and no lip-file
requirement. The profile's silent-dialogue support handles display duration.

## Soulgem Oven Integration Fork

The adapter detects `SGO4IF.esp` and uses the installed fork's named modifier API.
Rabbitform adds 25% gem-maturation rate plus 10% per attunement tier (65% at tier
four). Cowform applies the same scaling to milk-production rate. Modifiers have
per-cast keys and are removed on fade, dispel, or journal recovery. Other providers'
modifiers and the user's SGO configuration are preserved.

Conception and pregnancy remain governed by SGO. This integration does not force
insemination, create pregnancies, or rewrite cycle/storage arrays. SGO milking and
gem-birth events award form activity only for the player while the matching form
is active. SGO and MME toggles are independent; disable the provider you do not
want Cowform to use. Fertility Mode is not required by this adapter.

## Presentation and recovery

Entry/fade feedback uses short optional vanilla shaders and a transformation
sound. Trollform has dedicated grayhide, stone-scar, and attunement textures;
Rabbitform has dedicated leap sigils. All are original transparent body overlays.
The vector recipe under `assets/` reproduces the DDS files.

New casts record exact owned stat contributions, original hair/scale, owned horn
state, elapsed duration and cast token. Load-time recovery repairs a pending
journal only when no Bodymorph effect remains. The MCM recovery action uses the
same record. Repeated or late cleanup cannot subtract a newer cast's values.
Feral ownership is respected. Recovery preserves permanent marks and unrelated
modifiers. Historical changes made before journalled casts cannot be reconstructed
from an unknown baseline.

## Build and validation

`Build-And-Validate.ps1` compiles all scripts and normalizes build-machine metadata.
Set `NEFARAM_MO2_ROOT`, `NEFARAM_PAPYRUS_COMPILER`, and optionally
`NEFARAM_VANILLA_SOURCE`. `build/Build-Plugin.ps1` uses `NEFARAM_GAME_DATA` and
`NEFARAM_MUTAGEN_LIB` to regenerate the training records while preserving IDs.
`assets/Generate-Marks.ps1` takes `NEFARAM_TEXCONV`.

`build/BodymorphPexTests.java` executes selected shipped PEX bytecode with native
API mocks using ReSaver's parser. It covers journal ownership/idempotence, legacy
cleanup, SGO modifier isolation, region settings, all five lesson paths and timed
preview cleanup. These tests do not emulate Skyrim's scheduler or renderer.

The Windows UI automation runtime failed to initialize during implementation, so
a live Skyrim launch/load and dialogue/visual playtest remains required. First
check cast/recast, natural expiry, save/load while active, recovery, preview, a
Tolfdir lesson, and SGO modifiers on entry and removal on fade. No existing save
was edited as part of implementation.

## October 31 presentation update

Transformation notifications appear before the expensive appearance work and show
the tier plus a level-up hint. Description Framework (already enabled in NEFARAM)
adds signed current-tier statistics to Powers/Active Effects cards. Active values
come from the cast journal, including zeroed Troll regeneration while fire-suppressed.
Descriptions are reapplied after loading because the framework does not save them.
Without the framework the native spell descriptions remain; MCM numeric status
still works. MCM also explains the RP lesson loop and automatic progression even
when no form is active, and reports activity points still needed by optional gates.

Offline validation: 18 scripts compile with zero errors/warnings; 1,559 existing
review checks and 115 compiled-script behavioral assertions pass. Rendering,
notification latency under the live VM, and unvoiced dialogue still need playtesting.
The source update is consolidated into the main Bodymorph installation. Use
`build/Deploy.ps1` after closing Skyrim and MO2. Dollform.esp stays in its existing
load-order slot; the temporary playtest override is archived outside MO2.

Playtest: inspect both Powers and Active Effects; cast all forms; tier up; burn
Trollform and wait ten seconds; save/reload; expire/recast; complete each Tolfdir
lesson. Check the long Troll description fits the UI and that optional integrations
and restriction toggles behave as configured. No save editing is needed.
## Implemented RP lessons - October 31

On first load, the journal's **Studies in Living Alteration** objective points to
Tolfdir at the College of Winterhold. Ask for a named form lesson (100 gold).
Each form now has its own teaching and recognition dialogue. The practice power
is granted immediately; the journal shows a live 0/10 practice counter. Only new
activity in the matching form after enrolling counts. Return to Tolfdir when the
objective changes to receive 150 Alteration XP and at least tier-one attunement.
Use and activities continue developing that form through tier four.

Lessons preserve already-known powers and higher tiers, charge/reward once, reject
disabled forms or insufficient gold, and restore journal/dialogue progress after
loading. Completing all five does not stop the shared recovery quest. Vendor tomes
remain an alternate route to the base powers, as in the plan.

Dialogue is unvoiced with forced subtitles; NEFARAM includes Fuz Ro D-oh. Cowform's
peaceful-rest fallback applies when no milk provider is enabled/available. Disable
an unused provider in Forms if you want that fallback instead of milk practice.

The user requested one consolidated mod. `build/Deploy.ps1 -Mo2Root C:\games\nefaram`
updates the existing `[NoDelete] Bodymorph Alterations` installation from repo
sources and archives temporary overrides. `Install-PlaytestPatch.ps1` now forwards
to that same deployer and no longer creates an extra mod. Close Skyrim and MO2
first. Backups are stored under the repo's `artifacts/bodymorph-install-backups`.
## Restart acquisition on an existing save

Open **MCM > Bodymorph Alterations > Progression**. Choose the form using
**Selected form**, then click **Reset selected form progression**. To start all
five from scratch, choose **Reset all five forms**. Both show a confirmation.

A reset unlearns the affected base power(s), sets attunement and accumulated use
to zero, clears activity and enrollment counters, reopens the matching Tolfdir
lesson(s), clears old practice/return objective completion, and removes only the
affected forms' progression marks, including legacy tier marks. All-form reset
also restores the initial journal objective pointing to Tolfdir. A selected reset
leaves the other forms' lessons, powers, and progression intact.

End any Bodymorph or Feral transformation first. Pending stat/visual cleanup must
finish before a reset is allowed; use form recovery if needed. Reset temporarily
blocks new Bodymorph casts and lesson transactions while it completes, and cancels
the temporary appearance preview. It does not stop or reset the recovery quest,
rewrite saves on disk, or clear the shared cast-token history.

Appearance settings/presets, other mods' morphs and provider progression, earned
Alteration XP, and spent gold are kept. Repeating a lesson after resetting charges
its normal fee and can award its normal XP again. This is a deliberate testing
and restart action affecting the current save. Use a separate test save if you
want to keep an established character's progression.

Validation: all 18 scripts compile with zero errors/warnings; 1,569 review checks
and 238 compiled-script behavioral assertions pass. Reset-specific checks cover
confirmation cancellation, page dispatch, selected/all isolation, active/Feral
and pending-journal protection, missing-record preflight, lesson-lock contention,
mark ownership, appearance/XP/gold preservation, load persistence, and re-enrollment.
Live MCM layout and a reset/relearn cycle still require in-game playtesting.
