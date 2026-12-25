# A short Bodymorph playtest

Use a separate save. If upgrading, finish any transformation with the old build first and keep that save for rollback. Enable **[NoDelete] Bodymorph Alterations - Mastery** and **Dollform.esp** in MO2. For the accessory checks, enable ILoveUmamusume.esp, HorseTailUmamusume.esp and calyps-animal-ears.esp. Let SkyUI finish registering the menu.

- Compare **Progression** to **Status** after casting. At base Alteration 50 expect 80% bonuses, such as +16% speed for tier 0 Horseform. Check that a skill increase applies on the next cast and that fading removes the exact bonus.

- Test Cowform in third person with Progressive fur and Tattoos enabled. Check matching tail and coat, then use the tier 4 rehearsal to check the face. Walk in eight directions with weapons sheathed, sneak and stop, then draw a weapon. Check for sliding, missing textures, seams, and return to normal movement on fade. Check that only your own markings remain after recovery.
- With BodymorphCowAccessories.esp enabled and bac.esp disabled, rehearse Cowform barefoot. Verify the tail, bell, ring, horns and hooves. Repeat in boots and a circlet, then verify both survive the fade. Test the optional udder with MME above and below 75% capacity and a MilkMaid top. Check for clipping, missing textures and leftover items after recovery.
- Check Horseform ears and tail and Cowform ears with horns. Save and reload, then fade. Verify no duplicates or second horn set. With Horseform restrictions on, ordinary pre-existing slot 40 or 43 equipment may be removed; check optional outfit restoration on fade. The form's own horse ears and tail should stay visible.
- In a normal Horseform cast, try hand spells, both weapons, a shield, ordinary clothing and jewelry. Check locked devices and form accessories remain; test both the outfit-restoration setting and restrictions-off case. Try unarmed attacks, power dismissal, reload and fade. Rehearsals leave equipment alone.
- In Cowform, test MME Observe with an unregistered player: no registration, added milk or lactacid. Repeat with an already registered player, then test Assisted with registration disabled and enabled. Verify any MME enrollment persists on fade. Confirm the optional supplement switch still controls lactacid.
- On a separate save, trigger player defeat and rescue while Rabbitform is active. No escape reward should be awarded for rescue; activity should resume only after leaving combat. A follower's defeat must not interrupt player practice. Verify form expiry and recovery during defeat.
- Enable the Morphs overlap switch for one form. Compare its own bust and belly morphs with the switch off, and verify another mod's morph remains through cast and fade. Save and reload the form preset.
- During one normal Rabbitform cast, sneak 6,000 units outside combat and reach an inn or player home. Check the newest field notebook entry in Progression, then repeat the same game day and check it is not duplicated. Turn on quiet practice progress and verify completion and failure messages still appear.
- With private FM recovery notes off, complete the Quiet Mile and expect ordinary text. On a separate game day, enable the option with the FM fixes and visible widget, then test a fresh recovery indication. Hide the widget, reload or wait over six game hours and verify the ordinary fallback. FM values and inventory should not change. Already written notebook entries remain until replaced.
- In live Cowform use **Milk Myself** with at least one full unit. Check for a single award of 3 base practice and 10 Alteration XP on completion. Check that an empty session gives no reward.

If **Rehearse tier 4** is greyed out, read **Rehearsal status** on the same page. Rabbit needs more than 90 current health to start its rehearsal. A queued request is discarded on reload. **Cancel or end rehearsal** leaves normal casts alone.

## Two checks first

1. Start at full health, outside combat, with no Bodymorph or Feral form active. Note your maximum health and current appearance.
2. Open **MCM → Bodymorph Alterations → Field Tests**. Click **Selected form** to choose Troll, select **Rehearse tier 4**, then close the menus. Wait for the change. Open **Magic → Powers** and select **Primal Roar**. Close the menu and press your shout/power button once. Let the 30 seconds expire. Check that maximum health and appearance return to baseline and Primal Roar disappears.
3. Repeat with Cow. Sprint briefly to spend stamina and use **Nourishing Reserves**. Check stamina recovery, then try **Cancel or end rehearsal** and close the menu. Confirm the form fades, the power disappears and **Progression** stays unchanged.

If those pass, repeat with Horse (**Second Wind**, carry weight), Rabbit (**Evasive Leap**, movement speed) and Doll (**Captivate**, Speech). Allow the fade to finish between tests. All five timers total about 2½ minutes, plus menu and transition time.

Rehearsals apply real temporary stats and cosmetics. Restored health and stamina can remain. They skip lesson and progression credit, clothing removal, normal signature costs and cooldowns, milk integrations and enemy targeting. Reload the original test save when done.

## Check the lessons in normal play

Accept the relevant lesson from Tolfdir or use a character with practice underway. Use **Magic → Powers** and press the shout button to transform. Skip Field Tests rehearsals for these checks.

1. Cast **Rabbitform**. After the change, sneak forward for about 15 seconds. Check for practice feedback, at least one whole point in the journal and a fractional count in **Progression → Mentor lesson**. Recast to end the form and wait for the fade.
2. Cast **Dollform** before opening a merchant's barter window. Buy or sell one item for gold and exit barter. Expect two trade points, plus any separate public activity. A second immediate trade should explain the cooldown. Allow 25 seconds outside menus and try again. A visit with no gold change should explain why it earned no trade credit.
3. At ten points, check that the objective changes to returning to Tolfdir. Reloading should keep your practice without replaying the point notifications.
4. Save with two lessons underway and a third turned in. Reload, close the menus for a few seconds and reopen **Studies in Living Alteration**. Both unfinished tasks should remain visible. Check again with one ready to turn in.
5. Cast **Trollform** and fight for at least ten seconds. Check for a practice point and extra credit from melee swings. Check the short power description for the current tier and fire weakness. Confirm that a rehearsal is labeled separately.

6. In **Horseform**, travel at half carry capacity or more until the sale prompt appears. Close barter without buying or selling. Check the retry hint and the available bonus on **Progression**. Sell any item and leave barter with more gold. Check for +5 points and a reset distance counter.
7. In **Cowform**, walk or stand outside combat. Check the delay on **Progression**. Milk production should earn points and restart the delay. With no active milk provider, expect about one point per 12 seconds immediately.

## Check Rabbitform ears

1. In **Forms**, select **Rabbitform** and set **Viera ears** to **Standard**. Try a 30-second rehearsal. Check both ears in third person and confirm that they disappear on fade. Check hair, face, tattoos and headgear too.
2. Try **SMP** and **Short SMP**. Check movement, clipping and color. With **Off**, casting should leave your original head unchanged.
3. On a test save, cast normally, save in another slot and reload while transformed. Confirm that the ears still show and that ending Rabbitform restores the previous appearance. Repeat with an existing Viera style.

## Check Horseform and Cowform

- Check Horseform speed at rest, after running for 10 seconds and after stopping. Confirm it returns to baseline on fade.
- In Cowform, eat a carrot with Stamina missing. Expect 15 Stamina and normal meal credit. A second meal within 30 seconds should give no form reward. Check movement below 75% milk, at full capacity and again after milking.
- Use a signature power. Check for one sound on success and silence during cooldown or with form sounds disabled.
- Pick a Tier 4 hair color between casts, then cast and dismiss. Check for the selected shade and restoration of your original color. Check an unmastered form for no Tier 4 option.
- Try talking to a follower in sight and out of sight. Form remarks should be optional and limited to visible transformations.

1. Load an untransformed character with old form markings. Check that all five progression marks clear with default settings and unrelated tattoos remain.
   Enable **Keep mark after fading** for an earned Rabbitform mark. End Horseform, Rabbitform and Trollform in turn. Only the Rabbitform mark should remain. Toggle it off and repeat with Trollform.
2. In Cowform at tier 1 or higher with restrictions enabled, try an ordinary shirt, a MilkMaid top and a MilkMaid one-piece in turn. Only the ordinary shirt should come off. Check the bonus in **Progression** with the top alone (+25%), apron alone (+25%), both (+50%) and neither (+0%). Check for clipping.
3. Take each form near a horse and a cow outside combat. Only the matching species should trigger the notice, once per cast. Check player exposure again after 25 seconds. Repeat with the selected form's attraction toggle off.

## Check Dollform

With restrictions enabled at tier 1 or higher, cast Dollform near an observer in a location where the covering pose usually triggers. Check idle, movement, sneaking and drawn magic. The clothing rule should still apply, with no covering pose or lines at the neck. With Tattoos enabled, check nails and blush, plus lip tint from tier 2. Disable face makeup between casts and check that personal makeup survives. Check the covering pose in Horseform and Cowform too. Recast to end Dollform. Normal modesty rules should resume when their conditions are met. On a save made in an older active Dollform, allow an update for the old lines to clear.

## Test the five form abilities

Use ordinary casts. Check each switch under **Forms** between casts. A disabled ability should leave the usual form and signature power intact.

- **Doll**. Aim Captivate at one of two attackers. The chosen attacker should be the first target.
- **Horse**. On level ground, sprint toward a hostile bandit targeting you and use Second Wind at close range. Check for a shove. Repeat while standing still after cooldown. Only the usual self-buff should apply.
- **Cow**. Aim Nourishing Reserves at an injured follower in sight. Both of you should recover Health for one reserve.
- **Rabbit**. Compare jumps on level ground before, during and after a cast with the same gear. Avoid testing near cliffs. Check jump height again after saving and reloading during the cast.
- **Troll**. Block two sword strikes in quick succession. Check for one Stamina refund. Repeat after 10 seconds. A fire hit should temporarily prevent the refund.

## Check progressive appearance and Trollform spells

- Compare Dollform and Trollform under the same light at tiers 0, 2 and 4. Expect a light tint, a stronger tint and the full color. Reload mid-cast, then end it and check for your normal tone. Turn off tier tinting for a constant full tint.
- Check Horseform tail lengths at tiers 0, 2 and 4. A tail equipped before the cast should stay in place. Manually replacing the form tail should prevent later growth from displacing your choice. Check inventory after fade for extra copies.
- Start a normal Trollform cast with spells in both hands. Try equipping via Magic, Favorites and a hotkey. Check again after reload. Test Primal Roar and dismiss the form. Original spells should return with empty hands. Repeat with a weapon equipped during the cast and confirm the weapon stays equipped. Rehearsals should leave spells alone.

## Check the new bonuses and appearance

- Compare Rabbitform at tiers 1 and 2 with **Grow at tier 2**. Watch the short ears grow on promotion. Compare Health lost on the same small, survivable drop with and without a normal cast.
- Compare a repeatable intimidation check from a separate save with and without Trollform. Check growth, then confirm scale restoration on fade.
- Eat in Cowform, immediately drink, then try again after 35 seconds of play. Check for two awards of 2 points, or 3 with the full MilkMaid bonus. A healing potion should give none. Check Horseform with missing Stamina near a friendly horse.
- Cycle hair shades, save and restore a preset, and check entry and exit sounds in each form. Check the original hair and overlays after recovery.
- Talk to a nearby SkyrimNet NPC while transformed. Check for a fitting reaction if the topic comes up. Check that the form cue disappears after fading or leaving sight.

## Check appearance settings and feedback

1. Choose a face palette and different polish in Dollform. Try soft face makeup with bold polish, save the preset, reset and reload. Verify that the two intensities and colors are independent. Repeat with Cowform spots.
2. Test particles alone, sounds alone and both off. Check entry and fade. Compare several forms and verify that no effect lingers.
3. Start with missing Stamina and compare Horseform walking with running and Rabbitform sneaking with standing. Compare the same merchant's prices before and during Dollform. Test stagger against a repeatable hit in Trollform.
4. In Cowform with no outfit bonus, drink a Hearthfire jug after the food cooldown. Check for one additional reserve and two practice points. Consume a second item immediately and check that it gives no extra practice.
5. Spend a signature charge in a normal cast. Save and reload before it recharges. Expect one ready alert at the next sampling interval after the cooldown and resource requirements are met. End the form and compare the summary with the change in activity points. Repeat with notices off and in rehearsal.
6. Check conversations in normal casts at several tiers, including a merchant in Dollform, a follower in Horseform and an innkeeper in Cowform. The context should change with the observer without forcing a greeting.

## Check a normal cast across a reload

On a separate test save with no ongoing damage, note your normal maximum Health. End Trollform while your remaining Health is below its temporary bonus. You should survive at 1 HP before regeneration and your normal maximum should return. Repeat at full Health and check that there is no permanent increase. Cowform uses the same protection.

If you have time, use a learned form normally. Save in a new slot while transformed, reload it, then recast the same power to end it. Check that bonuses disappear once and you can start another form. Enemy reactions, dialogue and provider integrations also need normal gameplay.

If anything sticks, capture **Diagnostics** and **Field Tests → Recent activity** before using **Debug → Run form recovery**. Note the form, rehearsal or normal cast, and whether you reloaded. A screenshot of each page is enough.
