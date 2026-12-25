Scriptname cfl_BodymorphDescriptions Hidden

; Presentation only: never changes actor values, spells, or progression.
; Description Framework is already installed in NEFARAM. Its scripted text is
; session-local, so the player alias reapplies it on every load.
String Function StatLabel(String asStat) Global
    If asStat == "DamageResist"
        Return "Armor"
    ElseIf asStat == "SpeedMult"
        Return "Movement speed"
    ElseIf asStat == "JumpingBonus"
        Return "Jump height"
    ElseIf asStat == "MagickaRateMult"
        Return "Magicka regeneration"
    ElseIf asStat == "StaminaRateMult"
        Return "Stamina regeneration"
    ElseIf asStat == "HealRate"
        Return "Health regeneration"
    ElseIf asStat == "Speechcraft"
        Return "Speech"
    ElseIf asStat == "CarryWeight"
        Return "Carry weight"
    ElseIf asStat == "MeleeDamage"
        Return "Melee damage"
    ElseIf asStat == "UnarmedDamage"
        Return "Unarmed damage"
    ElseIf asStat == "TwoHanded"
        Return "Two-handed"
    ElseIf asStat == "WeaponSpeedMult"
        Return "Right weapon speed"
    ElseIf asStat == "LeftWeaponSpeedMult"
        Return "Left weapon speed"
    ElseIf asStat == "FireResist"
        Return "Fire resistance"
    ElseIf asStat == "Marksman"
        Return "Archery"
    EndIf
    Return asStat
EndFunction

String Function StatValue(String asStat, Float afValue) Global
    String suffix = ""
    If asStat == "WeaponSpeedMult" || asStat == "LeftWeaponSpeedMult"
        afValue *= 100.0
        suffix = "% base"
    ElseIf asStat == "JumpingBonus" || asStat == "SpeedMult" || asStat == "MagickaRateMult" || asStat == "StaminaRateMult"
        suffix = "% base"
    ElseIf asStat == "FireResist"
        suffix = " points"
    ElseIf asStat == "HealRate"
        suffix = "% max health/s"
    EndIf
    ; HealRate can include quarters.
    ; Round to avoid -0.15 * 100 displaying as -14 from float truncation.
    If asStat == "HealRate" && afValue > 0.0
        Int whole = Math.Floor(afValue)
        Int fraction = Math.Floor((afValue - whole) * 100 + 0.5)
        If fraction > 0
            Return "+" + whole + "." + fraction + suffix
        EndIf
    EndIf
    Int amount = Math.Floor(afValue + 0.5)
    If amount > 0
        Return "+" + amount + suffix
    EndIf
    Return (amount as String) + suffix
EndFunction

; Full stat breakdowns remain in MCM. Keep card text short at every tier.
String Function Highlights(Int id, Int tier, Bool live) Global
    Actor who = Game.GetPlayer()
    Float factor = cfl_BodymorphRuntime.AlterationFactor(who)
    If live
        factor = cfl_BodymorphRuntime.CastFactor(who)
    EndIf
    If id == 1
        Return "+" + Math.Floor((60 + tier * 12) * factor + 0.5) + " Armor, Speech up, 5% better prices. Slower."
    ElseIf id == 2
        Return "Run 10s for +" + Math.Floor((20 + tier * 10) * factor + 0.5) + "% speed. Stamina up, Magicka regen down."
    ElseIf id == 3
        Return "+" + Math.Floor((30 + tier * 20) * factor + 0.5) + " carry weight, Health up. Slower when full."
    ElseIf id == 4
        Int penalty = 35 + tier * 12
        If live
            penalty = Math.Ceiling(-StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.Journal.Stat.Health"))
        EndIf
        String speed = "+" + Math.Floor((30 + tier * 7) * factor + 0.5) + "% speed, better Sneak, half fall damage."
        If cfl_BodymorphRuntime.Enabled(4, "Technique")
            speed = "+" + Math.Floor((30 + tier * 7) * factor + 0.5) + "% speed, +" + Math.Floor((15 + tier * 5) * factor + 0.5) + "% jump, half fall damage."
        EndIf
        If penalty > 0
            Return speed + " -" + penalty + " Health."
        EndIf
        Return speed
    EndIf
    Return "+" + Math.Floor((250 + tier * 35) * factor + 0.5) + " HP. No hand spells. Weak to fire."
EndFunction

String Function CastMessage(Int id, Int tier) Global
    String text = cfl_BodymorphRuntime.FormName(id) + " active. Tier " + tier + "."
    Int phase = StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Training." + id)
    If phase == 2
        Return text + " Return to Tolfdir."
    ElseIf id == 2 && cfl_BodymorphJourney.DeliveryReady(Game.GetPlayer())
        Return cfl_BodymorphJourney.DeliveryHint()
    ElseIf phase != 1
        Return text
    ElseIf id == 1
        Return text + " Buy or sell for gold, then close barter."
    ElseIf id == 2
        Return text + " Travel on foot or sprint."
    ElseIf id == 3
        Return text + " Eat or drink (+2 every 30s), produce milk, or avoid combat for up to 36s."
    ElseIf id == 4
        Return text + " Sprint or sneak forward for 10s per point."
    EndIf
    Return text + " Fight for 10s per point. Melee adds more."
EndFunction

Function Refresh(Int aiForm, Int aiTier, Int aiToken = 0) Global
    If SKSE.GetPluginVersion("DescriptionFramework") < 0
        Return
    EndIf
    Spell power = cfl_BodymorphRuntime.FormSpell(aiForm)
    If !power
        Return
    EndIf
    Actor player = Game.GetPlayer()
    Bool live = aiToken > 0 && StorageUtil.GetIntValue(player, "Bodymorph.Journal.Token") == aiToken && StorageUtil.GetIntValue(player, "Bodymorph.Journal.Form") == aiForm && StorageUtil.GetIntValue(player, "Bodymorph.Journal.State") == 1
    String heading = "Tier " + aiTier + " (7 min). Recast to end."
    If live && cfl_BodymorphPowers.Practice(player)
        heading = "Rehearsal (30s). No progress."
    EndIf
    String summary = Highlights(aiForm, aiTier, live)
    If live && cfl_BodymorphPowers.Practice(player)
        If aiForm == 1
            summary = "More armor and Speech. Slower movement."
        ElseIf aiForm == 2
            summary = "Faster movement and more stamina."
        ElseIf aiForm == 4
            summary = "Fast and quiet. Normal fall damage."
        ElseIf aiForm == 5
            summary = "More Health and melee damage. Weak to fire."
        EndIf
    EndIf
    DescriptionFramework.SetDescription(power, heading + "\n" + summary)
    If live && aiTier >= 2 && aiForm <= 3
        Spell ability = cfl_BodymorphPowers.LocalSpell(0xA00 + aiForm)
        If ability && player.HasSpell(ability)
            Bool extra = !cfl_BodymorphPowers.Practice(player) && cfl_BodymorphRuntime.Enabled(aiForm, "Technique")
            If aiForm == 3 && cfl_BodymorphPowers.Practice(player)
                DescriptionFramework.SetDescription(ability, "Heal and restore stamina. Rehearsal uses no reserve.")
            Else
                DescriptionFramework.SetDescription(ability, PowerHint(aiForm, extra))
            EndIf
        EndIf
    EndIf
EndFunction

String Function PowerHint(Int id, Bool extra) Global
    If id == 1
        If extra
            Return "Boost Speech and distract attackers. Aim at one to choose the first."
        EndIf
        Return "Boost Speech and distract nearby attackers."
    ElseIf id == 2
        If extra
            Return "Restore stamina and boost carry weight. Sprint and aim at a close attacker to shove."
        EndIf
        Return "Restore stamina and boost carry weight and stamina recovery."
    EndIf
    If extra
        Return "Spend 1 reserve to heal and restore stamina. Aim at a follower to heal them too."
    EndIf
    Return "Spend 1 reserve to heal and restore stamina."
EndFunction

Function RefreshAll() Global
    cfl_DollformMCM config = cfl_BodymorphRuntime.Menu()
    If !config || SKSE.GetPluginVersion("DescriptionFramework") < 0
        Return
    EndIf
    Int active = config.cfl_BodymorphActiveForm.GetValueInt()
    Int formId = config.ActiveFormId(active)
    Int i = 1
    While i <= 5
        Int token = 0
        If i == formId
            token = config.ActiveToken(active)
        EndIf
        Int tier = cfl_BodymorphRuntime.TierGlobal(i).GetValueInt()
        If token > 0 && cfl_BodymorphPowers.Practice(Game.GetPlayer())
            tier = 4
        EndIf
        Refresh(i, tier, token)
        i += 1
    EndWhile
EndFunction
