Scriptname cfl_BodymorphPowers Hidden

Spell Function LocalSpell(Int id) Global
	Return Game.GetFormFromFile(id, "Dollform.esp") as Spell
EndFunction

String Function Title(Int id) Global
	If id == 1
		Return "Captivate"
	ElseIf id == 2
		Return "Second Wind"
	ElseIf id == 3
		Return "Nourishing Reserves"
	ElseIf id == 4
		Return "Evasive Leap"
	ElseIf id == 5
		Return "Primal Roar"
	EndIf
	Return ""
EndFunction

Bool Function Practice(Actor who) Global
	Return StorageUtil.GetIntValue(who, "Bodymorph.Journal.Practice") == 1
EndFunction

Function EquipPower(Actor who, Int id, Int tier, Int token) Global
	If token <= 0 || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Token") != token || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1
		Return
	EndIf
	If id < 1 || id > 5 || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") != id || cfl_BodymorphRuntime.Menu().cfl_BodymorphActiveForm.GetValueInt() != id * 100000 + token
		Return
	EndIf
	StorageUtil.SetIntValue(who, "Bodymorph.Journal.Tier", tier)
	If tier < 2 || (!Practice(who) && !cfl_BodymorphRuntime.Enabled(id, "Signature"))
		Return
	EndIf
	Spell power = LocalSpell(0xA00 + id)
	If power && !who.HasSpell(power)
		StorageUtil.SetIntValue(who, "Bodymorph.Journal.Power", id)
		If !who.AddSpell(power, false)
			StorageUtil.UnsetIntValue(who, "Bodymorph.Journal.Power")
		Else
			Int left = MinutesLeft(who, id)
			If !Practice(who) && (left > 0 || (id == 3 && StorageUtil.GetFloatValue(who, "Bodymorph.Reserves") < 1.0))
				StorageUtil.SetIntValue(who, "Bodymorph.NotifyReady", token)
			EndIf
			If !Practice(who) && left > 0
				Debug.Notification(Title(id) + " recharges in " + left + " game minutes.")
			ElseIf !Practice(who) && id == 3 && StorageUtil.GetFloatValue(who, "Bodymorph.Reserves") < 1.0
				Debug.Notification("Earn a reserve with 5 Cowform points. Eat, drink, produce milk or avoid combat.")
			Else
				Debug.Notification(Title(id) + " is ready in Powers.")
			EndIf
		EndIf
	EndIf
EndFunction

Function CheckReady(Actor who, Int id, Int token) Global
	If token <= 0 || StorageUtil.GetIntValue(who, "Bodymorph.NotifyReady") != token || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Power") != id
		Return
	EndIf
	If Practice(who) || MinutesLeft(who, id) > 0 || (id == 3 && StorageUtil.GetFloatValue(who, "Bodymorph.Reserves") < 1.0)
		Return
	EndIf
	If StorageUtil.GetIntValue(who, "Bodymorph.Journal.Token") == token && StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") == 1 && who.HasSpell(LocalSpell(0xA00 + id))
		StorageUtil.UnsetIntValue(who, "Bodymorph.NotifyReady")
		If cfl_BodymorphRuntime.Enabled(id, "ReadyNotice")
			Debug.Notification(Title(id) + " is ready.")
		EndIf
	EndIf
EndFunction

Function Retire(Actor who) Global
	StorageUtil.UnsetIntValue(who, "Bodymorph.NotifyReady")
	Int id = StorageUtil.GetIntValue(who, "Bodymorph.Journal.Power")
	If id >= 1 && id <= 5
		Spell power = LocalSpell(0xA00 + id)
		If power && who.HasSpell(power)
			who.RemoveSpell(power)
		EndIf
		StorageUtil.UnsetIntValue(who, "Bodymorph.Journal.Power")
	EndIf
	Int buff = StorageUtil.GetIntValue(who, "Bodymorph.Journal.Buff")
	If (buff >= 0xA21 && buff <= 0xA25) || (buff >= 0xA31 && buff <= 0xA35)
		Spell bonus = LocalSpell(buff)
		If bonus
			who.DispelSpell(bonus)
		EndIf
		StorageUtil.UnsetIntValue(who, "Bodymorph.Journal.Buff")
	EndIf
	StorageUtil.UnsetIntValue(who, "Bodymorph.Journal.Practice")
EndFunction

Int Function MinutesLeft(Actor who, Int id) Global
	Float remaining = StorageUtil.GetFloatValue(who, "Bodymorph.Ready." + id) - Utility.GetCurrentGameTime()
	Return Math.Ceiling(PapyrusUtil.ClampFloat(remaining * 1440.0, 0.0, 60.0))
EndFunction

Function Activate(Actor who, Int id, cfl_BodymorphLedger journal) Global
	If id < 1 || id > 5 || journal.Writing() || !journal.Pending() || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1 || StorageUtil.GetIntValue(who, "BodymorphAlterations.Recovering") != 0
		Return
	EndIf
	Int owner = cfl_BodymorphRuntime.Menu().cfl_BodymorphActiveForm.GetValueInt()
	If owner != id * 100000 + journal.Token() || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") != id || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Power") != id || who.IsDead()
		Return
	EndIf
	Int tier = StorageUtil.GetIntValue(who, "Bodymorph.Journal.Tier")
	Bool rehearsal = Practice(who)
	If tier < 2 || (!rehearsal && !cfl_BodymorphRuntime.Enabled(id, "Signature"))
		Return
	EndIf
	Bool master = tier >= 4
	Int buff = 0
	Spell bonus
	If id != 3
		buff = 0xA20 + id
		If master
			buff += 16
		EndIf
		bonus = LocalSpell(buff)
		If !bonus
			Debug.Notification("Missing " + Title(id) + " effect. Check your Bodymorph installation.")
			Return
		EndIf
	EndIf
	If rehearsal
		If StorageUtil.GetIntValue(who, "Bodymorph.Journal.Tried") == 1
			Debug.Notification("One activation per rehearsal.")
			Return
		EndIf
		StorageUtil.SetIntValue(who, "Bodymorph.Journal.Tried", 1)
	Else
		Int remaining = MinutesLeft(who, id)
		If remaining > 0
			Debug.Notification(Title(id) + " needs " + remaining + " more game minutes.")
			Return
		EndIf
		If id == 3
			Float stock = StorageUtil.GetFloatValue(who, "Bodymorph.Reserves")
			If stock < 1.0
				Debug.Notification("Earn a reserve with 5 Cowform points. Eat, drink, produce milk or avoid combat.")
				Return
			EndIf
			StorageUtil.AdjustFloatValue(who, "Bodymorph.Reserves", -1.0)
		EndIf
		Float minutes = cfl_BodymorphOptions.Number("cooldownminutes", 15.0, 8.0, 45.0)
		If StorageUtil.GetIntValue(who, "Bodymorph.Graduate") == 1
			minutes *= 0.8
		EndIf
		If StorageUtil.GetIntValue(who, "Bodymorph.Journal.Fatigued") == 1
			minutes *= 1.25
		EndIf
		StorageUtil.SetFloatValue(who, "Bodymorph.Ready." + id, Utility.GetCurrentGameTime() + minutes / 1440.0)
		StorageUtil.SetIntValue(who, "Bodymorph.NotifyReady", journal.Token())
	EndIf
	Float factor = 1.0
	If master
		factor = 1.5
	EndIf
	If bonus
		StorageUtil.SetIntValue(who, "Bodymorph.Journal.Buff", buff)
		bonus.Cast(who, who)
	EndIf
	If id == 2
		who.RestoreActorValue("Stamina", 80.0 * factor)
		If !rehearsal && who.IsSprinting() && who.IsInCombat() && cfl_BodymorphRuntime.Enabled(2, "Technique")
			Charge(who, Game.GetCurrentCrosshairRef() as Actor)
		EndIf
	ElseIf id == 3
		who.RestoreActorValue("Health", 40.0 * factor)
		who.RestoreActorValue("Stamina", 60.0 * factor)
		If !rehearsal && cfl_BodymorphRuntime.Enabled(3, "Technique")
			ShareReserve(who, Game.GetCurrentCrosshairRef() as Actor, factor)
		EndIf
	ElseIf id == 4
		who.RestoreActorValue("Stamina", 30.0 * factor)
	ElseIf !rehearsal && who.IsInCombat()
		Pulse(who, id, master)
	EndIf
	PlayCue(who, id)
	cfl_BodymorphOptions.LogEvent(who, Title(id))
	Debug.Notification(Title(id))
EndFunction

Function PlayCue(Actor who, Int id) Global
	If !cfl_BodymorphRuntime.SoundEnabled(id)
		Return
	EndIf
	Int marker = 0x07C723 ; Night Eye on
	If id == 2
		marker = 0x05F719 ; Horse hoof
	ElseIf id == 3
		marker = 0x055ABC ; Cow chewing
	ElseIf id == 4
		marker = 0x058E0F ; Invisibility in
	ElseIf id == 5
		marker = 0x0674C0 ; Troll intimidation
	EndIf
	Sound cue = Game.GetForm(marker) as Sound
	If cue
		cue.Play(who)
	EndIf
EndFunction

Bool Function InReach(Actor who, Actor target, Float radius) Global
	Return target && target != who && !target.IsDisabled() && !target.IsDead() && !target.IsChild() && who.GetDistance(target) <= radius && who.HasLOS(target)
EndFunction

Bool Function Attacking(Actor who, Actor target) Global
	Return !target.IsPlayerTeammate() && target.IsHostileToActor(who) && target.GetCombatTarget() == who
EndFunction

Function Charge(Actor who, Actor target) Global
	If who.IsOnMount() || who.IsSwimming() || !InReach(who, target, 220.0) || !Attacking(who, target)
		Return
	EndIf
	If target.HasKeywordString("ActorTypeNPC") && !target.IsOnMount() && !target.IsInKillMove() && !target.IsBleedingOut() && !target.GetCurrentScene()
		who.PushActorAway(target, 2.0)
	EndIf
EndFunction

Function ShareReserve(Actor who, Actor target, Float factor) Global
	If InReach(who, target, 600.0) && target.IsPlayerTeammate() && !target.IsHostileToActor(who)
		target.RestoreActorValue("Health", 20.0 * factor * cfl_BodymorphRuntime.CastFactor(who))
	EndIf
EndFunction

Function Pulse(Actor who, Int id, Bool master) Global
	Spell pulse = LocalSpell(0x814)
	If id == 5
		pulse = LocalSpell(0xA40)
	EndIf
	If !pulse
		Return
	EndIf
	Int limit = 2
	If master
		limit = 3
	EndIf
	Actor[] seen = new Actor[3]
	Int count = 0
	If id == 1 && cfl_BodymorphRuntime.Enabled(1, "Technique")
		Actor focus = Game.GetCurrentCrosshairRef() as Actor
		If InReach(who, focus, 850.0) && Attacking(who, focus)
			seen[0] = focus
			count = 1
			pulse.Cast(who, focus)
		EndIf
	EndIf
	Int tries = 0
	While tries < 8 && count < limit
		Actor enemy = Game.FindRandomActorFromRef(who, 850.0)
		If enemy && seen.Find(enemy) < 0 && InReach(who, enemy, 850.0) && Attacking(who, enemy)
			If id == 1 || enemy.GetLevel() < who.GetLevel()
				seen[count] = enemy
				count += 1
				pulse.Cast(who, enemy)
			EndIf
		EndIf
		tries += 1
	EndWhile
EndFunction
