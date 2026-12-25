Scriptname cfl_BodymorphOptions Hidden

Float Function Number(String asKey, Float fallback, Float low, Float high) Global
	Return PapyrusUtil.ClampFloat(JsonUtil.GetFloatValue("../Dollform/Balance", asKey, fallback), low, high)
EndFunction

Int Function Budget(Actor who) Global
	Int frames = StorageUtil.GetIntValue(who, "Bodymorph.Frames")
	If frames == 0
		frames = JsonUtil.GetIntValue("../Dollform/Balance", "steps", 4)
	EndIf
	Return PapyrusUtil.ClampInt(frames, 2, 6)
EndFunction

Function LogEvent(Actor who, String asMessage) Global
	Int slot = (StorageUtil.GetIntValue(who, "Bodymorph.LogHead") + 1) % 5
	StorageUtil.SetStringValue(who, "Bodymorph.Log." + slot, asMessage)
	StorageUtil.SetIntValue(who, "Bodymorph.LogHead", slot)
EndFunction

String Function Slider(Int id) Global
	If id == 1
		Return "Waist"
	ElseIf id == 2
		Return "MuscleLegs"
	ElseIf id == 3
		Return "Hips"
	ElseIf id == 4
		Return "CalfSize"
	EndIf
	Return "MuscleArms"
EndFunction

Float Function Direction(Int id) Global
	If id == 1
		Return -1.0
	EndIf
	Return 1.0
EndFunction

Float Function Remaining(Actor who, Int id) Global
	If StorageUtil.GetIntValue(who, "Bodymorph.Adapt." + id) != 1
		Return 0.0
	EndIf
	Float elapsed = Utility.GetCurrentGameTime() - StorageUtil.GetFloatValue(who, "Bodymorph.Last." + id, Utility.GetCurrentGameTime())
	Float amount = StorageUtil.GetFloatValue(who, "Bodymorph.Trace." + id)
	Return PapyrusUtil.ClampFloat(amount - PapyrusUtil.ClampFloat(elapsed, 0.0, 2.0) * 0.12, 0.0, 0.12)
EndFunction

Function Forget(Actor who, Int id) Global
	StorageUtil.UnsetFloatValue(who, "Bodymorph.Trace." + id)
	StorageUtil.UnsetFloatValue(who, "Bodymorph.Last." + id)
	NiOverride.ClearBodyMorphKeys(who, "Bodymorph.Adaptation." + id)
EndFunction

Function RefreshTraces(Actor who) Global
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If !journal || cfl_BodymorphRuntime.ActiveForm() != 0 || journal.Pending()
		Return
	EndIf
	Int id = 1
	Bool keep = false
	Bool changed = false
	While id <= 5
		If StorageUtil.GetFloatValue(who, "Bodymorph.Trace." + id) > 0.0
			Float value = Remaining(who, id)
			If value > 0.001
				NiOverride.SetBodyMorph(who, Slider(id), "Bodymorph.Adaptation." + id, Direction(id) * value)
				keep = true
			Else
				Forget(who, id)
			EndIf
			changed = true
		EndIf
		id += 1
	EndWhile
	If changed
		NiOverride.UpdateModelWeight(who)
	EndIf
	If keep
		journal.RegisterForSingleUpdateGameTime(1.0)
	EndIf
EndFunction

Function Prepare(Actor who, Int id, Bool rehearsal) Global
	StorageUtil.SetIntValue(who, "Bodymorph.Journal.Practice", rehearsal as Int)
	StorageUtil.SetIntValue(who, "Bodymorph.Journal.Tried", 0)
	StorageUtil.SetIntValue(who, "Bodymorph.Journal.Fatigued", 0)
	StorageUtil.SetFloatValue(who, "Bodymorph.Journal.Surge", 0.0)
	StorageUtil.SetFloatValue(who, "Bodymorph.Journal.Start", Utility.GetCurrentRealTime())
	Float feralSeconds = StorageUtil.GetFloatValue(who, "Feral.FatigueUntil") - Utility.GetCurrentRealTime()
	Bool feralRest = feralSeconds > 0.0 && feralSeconds <= 15.0 && Game.GetModByName("Feral.esp") != 255
	If !rehearsal && StorageUtil.GetIntValue(who, "Bodymorph.Fatigue") == 1 && (feralRest || Utility.GetCurrentGameTime() < StorageUtil.GetFloatValue(who, "Bodymorph.RestBetween"))
		StorageUtil.SetIntValue(who, "Bodymorph.Journal.Fatigued", 1)
		Debug.Notification("Rapid recast. Signature recovery takes 25% longer.")
	EndIf
	Int other = 1
	While other <= 5
		If StorageUtil.GetFloatValue(who, "Bodymorph.Trace." + other) > 0.0
			NiOverride.ClearBodyMorphKeys(who, "Bodymorph.Adaptation." + other)
		EndIf
		other += 1
	EndWhile
	LogEvent(who, "Start " + cfl_BodymorphRuntime.FormName(id))
EndFunction

Function Update(Actor who, Int id, Float elapsed, Float delta) Global
	If StorageUtil.GetIntValue(who, "Bodymorph.Adapt." + id) == 1 && delta > 0.0
		Float value = Remaining(who, id) + delta * 0.00025
		StorageUtil.SetFloatValue(who, "Bodymorph.Trace." + id, PapyrusUtil.ClampFloat(value, 0.0, 0.12))
		StorageUtil.SetFloatValue(who, "Bodymorph.Last." + id, Utility.GetCurrentGameTime())
	EndIf
	If StorageUtil.GetIntValue(who, "Bodymorph.Surges." + id) == 1
		Float last = StorageUtil.GetFloatValue(who, "Bodymorph.Journal.Surge")
		Int tier = StorageUtil.GetIntValue(who, "Bodymorph.Journal.Tier")
		If last > 0.0
			NiOverride.ClearBodyMorphKeys(who, "Bodymorph.Instability")
			NiOverride.UpdateModelWeight(who)
			StorageUtil.SetFloatValue(who, "Bodymorph.Journal.Surge", -elapsed)
		ElseIf tier < 3 && elapsed + last >= 30.0
			StorageUtil.SetFloatValue(who, "Bodymorph.Journal.Surge", -elapsed)
			If Utility.RandomInt(1, 100) <= 50 - tier * 15
				StorageUtil.SetFloatValue(who, "Bodymorph.Journal.Surge", elapsed)
				NiOverride.SetBodyMorph(who, Slider(id), "Bodymorph.Instability", Direction(id) * 0.08)
				NiOverride.UpdateModelWeight(who)
				LogEvent(who, "Brief instability")
			EndIf
		EndIf
	EndIf
EndFunction

Function Research(Actor who, Bool finish = false) Global
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	GlobalVariable ready = Game.GetFormFromFile(0x930, "Dollform.esp") as GlobalVariable
	If !journal || !ready || !journal.IsRunning() || !journal.EnterLesson()
		Return
	EndIf
	Bool eligible = true
	Bool allLessons = true
	Int id = 1
	While id <= 5
		Int tier = cfl_BodymorphRuntime.TierGlobal(id).GetValueInt()
		Bool completed = tier >= 4 || cfl_BodymorphJourney.Progress(id) >= cfl_BodymorphJourney.Goal(id)
		Bool visible = tier >= 3 && cfl_BodymorphJourney.Gates()
		cfl_BodymorphRuntime.SyncObjective(journal, 60 + id, visible, completed)
		If StorageUtil.GetIntValue(who, "Bodymorph.Training." + id) != 3
			allLessons = false
		EndIf
		If tier < 4 || !allLessons
			eligible = false
		EndIf
		id += 1
	EndWhile
	Bool earned = StorageUtil.GetIntValue(who, "Bodymorph.Graduate") == 1
	If finish && eligible && !earned
		StorageUtil.SetIntValue(who, "Bodymorph.Graduate", 1)
		earned = true
		Debug.Notification("Master of Living Alteration. Signature cooldowns reduced by 20%.")
	EndIf
	cfl_BodymorphRuntime.SyncObjective(journal, 55, allLessons, eligible || earned)
	cfl_BodymorphRuntime.SyncObjective(journal, 70, eligible || earned, earned)
	If eligible && !earned
		ready.SetValue(1.0)
	Else
		ready.SetValue(0.0)
	EndIf
	journal.LeaveLesson()
EndFunction
