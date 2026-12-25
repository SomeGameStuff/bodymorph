Scriptname cfl_BodymorphRuntime Hidden

cfl_DollformMCM Function Menu() Global
	Return Game.GetFormFromFile(0x00081E, "Dollform.esp") as cfl_DollformMCM
EndFunction

cfl_BodymorphLedger Function Ledger() Global
	Return Game.GetFormFromFile(0x000900, "Dollform.esp") as cfl_BodymorphLedger
EndFunction

; ModActorValue changes current Health along with maximum Health. Remove the
; whole bonus, but first repair just enough damage to avoid crossing zero.
; Never restore after the deduction (death can trigger immediately), or cap
; the deduction itself (that would leave a permanent maximum Health bonus).
Function ApplyStatChange(Actor akActor, String asValue, Float previous, Float desired) Global
	Float delta = desired - previous
	If asValue == "Health" && previous > 0.0 && desired >= 0.0 && delta < 0.0 && !akActor.IsDead()
		Float hp = akActor.GetActorValue("Health")
		If hp > 0.0 && hp + delta < 1.0
			akActor.RestoreActorValue("Health", (1.0 - delta) - hp)
		EndIf
	EndIf
	akActor.ModActorValue(asValue, delta)
EndFunction

; Only the base skill counts. Snapshot it once in Ledger.Begin so promotions,
; fire suppression, reloads and cleanup agree about the size of this cast.
Float Function AlterationFactor(Actor who) Global
	Float skill = PapyrusUtil.ClampFloat(who.GetBaseActorValue("Alteration"), 0.0, 100.0)
	Return (60.0 + 0.4 * skill) / 100.0
EndFunction

Float Function CastFactor(Actor who) Global
	; A cast saved before scaling was introduced owns the full old amounts.
	Return StorageUtil.GetFloatValue(who, "Bodymorph.Journal.AlterationFactor", 1.0)
EndFunction

Float Function FormFactor(Actor who, Int id) Global
	If StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") == 1 && StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") == id
		Return CastFactor(who)
	EndIf
	Return AlterationFactor(who)
EndFunction

Function SetStat(Actor akActor, Int aiToken, String asValue, Float afDesired, Float afPrevious, Bool abJournalled) Global
	If abJournalled
		Ledger().SetStat(akActor, aiToken, asValue, afDesired)
	Else
		; Already-active effects from older saves retain their original local deltas.
		ApplyStatChange(akActor, asValue, afPrevious, afDesired)
	EndIf
EndFunction

Function ClearStat(Actor akActor, Int aiToken, String asValue, Float afLegacy, Bool abJournalled) Global
	If abJournalled
		; A completed/replaced journal returns false: never subtract a late owner's
		; cached amount again after recovery or after a newer cast starts.
		Ledger().SetStat(akActor, aiToken, asValue, 0.0)
	Else
		ApplyStatChange(akActor, asValue, afLegacy, 0.0)
	EndIf
EndFunction

Int Function StartSession(Actor who, Int id, Bool rehearsal) Global
	cfl_DollformMCM controller = Menu()
	cfl_BodymorphLedger journal = Ledger()
	If !controller || !journal
		Debug.Notification("Bodymorph could not find its training or settings quest.")
		Return 0
	EndIf
	Int owner = controller.ClaimActiveForm(id)
	If owner == 0
		Debug.Notification("Another transformation is in progress.")
		Return 0
	EndIf
	Int token = controller.ActiveToken(owner)
	Float duration = 420.0
	If rehearsal
		duration = 30.0
	EndIf
	If !journal.Begin(who, id, token, duration)
		If controller.cfl_BodymorphActiveForm.GetValueInt() == owner
			controller.cfl_BodymorphActiveForm.SetValue(0)
		EndIf
		Debug.Notification("Bodymorph is still busy. Let the previous form finish fading.")
		Return 0
	EndIf
	If !journal.BeginWrite(token)
		Debug.Notification("Could not start the transformation. Use form recovery.")
		Return 0
	EndIf
	StorageUtil.UnsetIntValue(who, "Bodymorph.Cancel")
	cfl_BodymorphOptions.Prepare(who, id, rehearsal)
	If !rehearsal
		StorageUtil.SetFloatValue(who, "Bodymorph.CastStart", Activity(id))
		StorageUtil.SetIntValue(who, "Bodymorph.CastOwner", owner)
		cfl_BodymorphJourney.Begin(who, id)
	EndIf
	Return token
EndFunction

Bool Function CowFurAvailable() Global
	Return CowPack() && JContainers.fileExistsAtPath("Data\\Textures\\Actors\\Character\\slavetats\\BodymorphAlterations\\CowFur\\spots_phase_01.dds")
EndFunction

Function ClearCowFur(Actor who) Global
	SlaveTats.simple_remove_tattoo(who, "Cowform Fur", "Temporary coat Body", false, true)
	SlaveTats.simple_remove_tattoo(who, "Cowform Fur", "Temporary coat Hands", false, true)
	SlaveTats.simple_remove_tattoo(who, "Cowform Fur", "Temporary coat Feet", false, true)
	SlaveTats.simple_remove_tattoo(who, "Cowform Fur", "Temporary coat Face", false, true)
EndFunction

Bool Function CowPack() Global
	Return Game.IsPluginInstalled("BodymorphCowAccessories.esp") && !Game.IsPluginInstalled("bac.esp")
EndFunction

Function Ready(Actor who, Int id, Int tier, Int token) Global
	If token <= 0
		Return
	EndIf
	Ledger().ApplyAccessories(who, id, token, false, tier)
	If id == 3
		Ledger().ApplyCowGear(who, token, tier)
	EndIf
	cfl_BodymorphPowers.EquipPower(who, id, tier, token)
	Float took = Utility.GetCurrentRealTime() - StorageUtil.GetFloatValue(who, "Bodymorph.Journal.Start")
	StorageUtil.SetFloatValue(who, "Bodymorph.ApplySeconds", PapyrusUtil.ClampFloat(took, 0.0, 120.0))
EndFunction

Function CloseSession(Actor who, Int id, Int token, Bool journalled, Bool rehearsal) Global
	EndSession(who, id, token, journalled)
	cfl_BodymorphLedger bookkeeper = Ledger()
	If journalled
		bookkeeper.EndWrite(token)
	EndIf
	cfl_DollformMCM controller = Menu()
	Int owner = controller.cfl_BodymorphActiveForm.GetValueInt()
	If controller.ActiveFormId(owner) != id || controller.ActiveToken(owner) != token || (journalled && bookkeeper.Pending())
		Return
	EndIf
	If !rehearsal && StorageUtil.GetIntValue(who, "Bodymorph.Fatigue") == 1
		StorageUtil.SetFloatValue(who, "Bodymorph.RestBetween", Utility.GetCurrentGameTime() + 0.02083333)
	EndIf
	If !rehearsal && owner == StorageUtil.GetIntValue(who, "Bodymorph.CastOwner")
		StorageUtil.UnsetIntValue(who, "Bodymorph.CastOwner")
		If Enabled(id, "Summary")
			Float earned = Activity(id) - StorageUtil.GetFloatValue(who, "Bodymorph.CastStart", Activity(id))
			Debug.Notification(FormName(id) + " ended. " + PracticeEarned(earned))
		EndIf
	EndIf
	cfl_BodymorphOptions.LogEvent(who, "End " + FormName(id))
	If controller.cfl_BodymorphActiveForm.GetValueInt() == owner
		controller.cfl_BodymorphActiveForm.SetValue(0)
	EndIf
	cfl_BodymorphOptions.RefreshTraces(who)
EndFunction

Function EndSession(Actor akActor, Int aiForm, Int aiToken, Bool abJournalled) Global
	If aiForm == 3 || aiForm == 4
		cfl_BodymorphSGO.Remove(akActor, aiToken)
	EndIf
	If abJournalled
		Ledger().Complete(aiToken)
	EndIf
	cfl_BodymorphDescriptions.Refresh(aiForm, TierGlobal(aiForm).GetValueInt())
EndFunction

String Function Key(Int aiForm, String asSetting) Global
	Return "Bodymorph.Settings." + aiForm + "." + asSetting
EndFunction

Float Function Setting(Int aiForm, String asSetting, Float afDefault = 1.0) Global
	Return StorageUtil.GetFloatValue(Game.GetPlayer(), Key(aiForm, asSetting), afDefault)
EndFunction

Bool Function Enabled(Int aiForm, String asSetting) Global
	Return Setting(aiForm, asSetting) > 0.5
EndFunction

Function SetSetting(Int aiForm, String asSetting, Float afValue) Global
	StorageUtil.SetFloatValue(Game.GetPlayer(), Key(aiForm, asSetting), afValue)
EndFunction

String Function FormName(Int aiForm) Global
	If aiForm == 1
		Return "Dollform"
	ElseIf aiForm == 2
		Return "Horseform"
	ElseIf aiForm == 3
		Return "Cowform"
	ElseIf aiForm == 4
		Return "Rabbitform"
	ElseIf aiForm == 5
		Return "Trollform"
	EndIf
	Return "None"
EndFunction

Int Function ActiveForm() Global
	cfl_DollformMCM config = Menu()
	If !config
		Return 0
	EndIf
	Return config.ActiveFormId(config.cfl_BodymorphActiveForm.GetValueInt())
EndFunction

GlobalVariable Function TierGlobal(Int aiForm) Global
	cfl_DollformMCM config = Menu()
	If aiForm == 1
		Return config.cfl_DollformMarkTier
	ElseIf aiForm == 2
		Return config.cfl_HorseformMarkTier
	ElseIf aiForm == 3
		Return config.cfl_CowformMarkTier
	ElseIf aiForm == 4
		Return config.cfl_RabbitformMarkTier
	ElseIf aiForm == 5
		Return config.cfl_TrollformMarkTier
	EndIf
	Return None
EndFunction

GlobalVariable Function UseGlobal(Int aiForm) Global
	Return Menu().UseCounterForTier(TierGlobal(aiForm))
EndFunction

Spell Function FormSpell(Int aiForm) Global
	cfl_DollformMCM config = Menu()
	If aiForm == 1
		Return config.cfl_SpellDollform
	ElseIf aiForm == 2
		Return config.cfl_SpellHorseform
	ElseIf aiForm == 3
		Return config.cfl_SpellCowform
	ElseIf aiForm == 4
		Return config.cfl_SpellRabbitform
	ElseIf aiForm == 5
		Return config.cfl_SpellTrollform
	EndIf
	Return None
EndFunction

Bool Function HasLiveForm() Global
	Actor player = Game.GetPlayer()
	Int i = 1
	While i <= 5
		MagicEffect practice = Game.GetFormFromFile(0xA70 + i, "Dollform.esp") as MagicEffect
		If practice && player.HasMagicEffect(practice)
			Return true
		EndIf
		Spell power = FormSpell(i)
		If power && player.HasMagicEffect(power.GetNthEffectMagicEffect(0))
			Return true
		EndIf
		i += 1
	EndWhile
	Return false
EndFunction

String Function Region(String asMorph) Global
	If StringUtil.Find(asMorph, "Breast") >= 0 || StringUtil.Find(asMorph, "Melon") >= 0 || StringUtil.Find(asMorph, "Nipple") >= 0 || StringUtil.Find(asMorph, "Areola") >= 0
		Return "Bust"
	ElseIf StringUtil.Find(asMorph, "Belly") >= 0
		Return "Belly"
	ElseIf StringUtil.Find(asMorph, "Muscle") >= 0 || asMorph == "Back" || asMorph == "ShoulderWidth"
		Return "Muscle"
	ElseIf StringUtil.Find(asMorph, "Thigh") >= 0 || StringUtil.Find(asMorph, "Calf") >= 0 || StringUtil.Find(asMorph, "Leg") >= 0
		Return "Legs"
	ElseIf StringUtil.Find(asMorph, "Butt") >= 0 || StringUtil.Find(asMorph, "Ass") >= 0 || StringUtil.Find(asMorph, "Hip") >= 0
		Return "Hips"
	ElseIf StringUtil.Find(asMorph, "Waist") >= 0
		Return "Waist"
	ElseIf StringUtil.Find(asMorph, "Arm") >= 0
		Return "Arms"
	EndIf
	Return "Other"
EndFunction

Function WriteMorph(Actor akActor, Int aiForm, String asMorph, String asKey, Float afValue, Float afRegionFactor = -1.0, Float afBlend = 1.0) Global
	If afRegionFactor < 0.0
		afRegionFactor = PapyrusUtil.ClampFloat(Setting(aiForm, Region(asMorph)), 0.0, 2.0)
	EndIf
	Float amount = afValue * afRegionFactor
	NiOverride.SetBodyMorph(akActor, asMorph, asKey, PapyrusUtil.ClampFloat(amount, -2.0, 3.0) * afBlend)
EndFunction

Float Function RegionValue(Int id, Int level, String regionName) Global
	If level >= 0 && level <= 4
		Float overrideValue = Setting(id, "At" + level + "." + regionName, -1.0)
		If overrideValue >= 0.0
			Return overrideValue
		EndIf
	EndIf
	Return Setting(id, regionName)
EndFunction

Function TierPreset(Int id, Int operation, Int onlyTier = -1) Global
	; operation 0 clears, 1 exports, 2 restores. Missing keys in older presets inherit the base.
	String path = "../Dollform/UserPreset"
	String[] regions = StringUtil.Split("Strength|Bust|Belly|Muscle|Legs|Hips|Waist|Arms", "|")
	Int level = 0
	While level <= 4
		If onlyTier < 0 || onlyTier == level
			Int i = 0
			While i < regions.Length
				String field = "At" + level + "." + regions[i]
				If operation == 1
					JsonUtil.SetFloatValue(path, Key(id, field), Setting(id, field, -1.0))
				ElseIf operation == 2
					Float value = JsonUtil.GetFloatValue(path, Key(id, field), -1.0)
					SetSetting(id, field, PapyrusUtil.ClampFloat(value, -1.0, 2.0))
				Else
					StorageUtil.UnsetFloatValue(Game.GetPlayer(), Key(id, field))
				EndIf
				i += 1
			EndWhile
		EndIf
		level += 1
	EndWhile
EndFunction

Int Function Palette(Int id, String field) Global
	Return PapyrusUtil.ClampInt(Setting(id, field, 0.0) as Int, 0, 3)
EndFunction

Int Function Tint(Int id, String field, Int normal, Int second, Int third, Int fourth) Global
	Int index = Palette(id, field)
	If index == 1
		Return second
	ElseIf index == 2
		Return third
	ElseIf index == 3
		Return fourth
	EndIf
	Return normal
EndFunction

Float Function Opacity(Int id, Float baseAlpha, Bool face = false) Global
	String field = "TattooStrength"
	If face
		field = "MakeupStrength"
	EndIf
	Int intensity = PapyrusUtil.ClampInt(Setting(id, field) as Int, 0, 2)
	If intensity == 0
		Return baseAlpha * 0.50
	ElseIf intensity == 2
		Return PapyrusUtil.ClampFloat(baseAlpha * 1.40, 0.0, 1.0)
	EndIf
	Return baseAlpha
EndFunction

Bool Function SoundEnabled(Int id) Global
	; Preserve the combined FX choice until the player separates the controls.
	Return Setting(id, "Sounds", Setting(id, "FX")) > 0.5
EndFunction

Int Function HairShade(Int id) Global
	return PapyrusUtil.ClampInt(Setting(id, "HairShade", 0.0) as Int, 0, 5)
EndFunction

Int Function MasterShade(Int id) Global
	Return PapyrusUtil.ClampInt(Setting(id, "MasterShade", 0.0) as Int, 0, 5)
EndFunction

ColorForm Function FormHair(Int id, ColorForm original) Global
	Int shade = HairShade(id)
	Int alternate = MasterShade(id)
	If alternate > 0 && TierGlobal(id).GetValueInt() >= 4
		shade = alternate
	EndIf
	If shade > 0
		ColorForm chosenShade = Game.GetFormFromFile(0x80C + shade, "Dollform.esp") as ColorForm
		If chosenShade
			Return chosenShade
		EndIf
	EndIf
	Return original
EndFunction

Bool Function KeepMark(Int id) Global
	Return id >= 4 && id <= 5 && Enabled(id, "Tattoos") && Setting(id, "KeepMark", 0.0) > 0.5
EndFunction

Int Function VieraStyle() Global
	; Off, standard, SMP, short SMP, by tier. Keep this separate from the 0..2 morph sliders.
	Return PapyrusUtil.ClampInt(Setting(4, "VieraEars", 4.0) as Int, 0, 4)
EndFunction

String[] Function PresetFields() Global
	Return StringUtil.Split("Enabled|Strength|Bust|Belly|Muscle|Legs|Hips|Waist|Arms|Hair|Tattoos|Makeup|FormEyes|FormTone|RabbitTail|HorseEars|HorseTail|CowEars|CowFur|CowLongHorns|CowTail|CowBell|CowRing|CowHooves|Horns|Restrictions|Aura|FX|SGO|MME|Blend|Warning|Supplements|Signature|Tier0|Tier1|Tier2|Tier3|Tier4|TattooStrength|MakeupStrength|Summary|ReadyNotice|Technique|TierLook", "|")
EndFunction

Function ResetSettings(Int aiForm) Global
	If aiForm == 4
		SetSetting(4, "VieraEars", 4.0)
	EndIf
	TierPreset(aiForm, 0)
	SetSetting(aiForm, "HairShade", 0.0)
	SetSetting(aiForm, "MasterShade", 0.0)
	SetSetting(aiForm, "Sounds", 1.0)
	SetSetting(aiForm, "Nails", 0.0)
	SetSetting(aiForm, "Lips", 0.0)
	SetSetting(aiForm, "Spots", 0.0)
	SetSetting(aiForm, "KeepMark", 0.0)
	SetSetting(aiForm, "CowUdder", 0.0)
	SetSetting(aiForm, "SoftOverlap", 0.0)
	String[] names = PresetFields()
	Int i = 0
	While i < names.Length
		SetSetting(aiForm, names[i], 1.0)
		i += 1
	EndWhile
EndFunction

Function SavePreset(Int aiForm) Global
	String path = "../Dollform/UserPreset"
	String[] names = PresetFields()
	Int i = 0
	While i < names.Length
		JsonUtil.SetFloatValue(path, Key(aiForm, names[i]), Setting(aiForm, names[i]))
		i += 1
	EndWhile
	TierPreset(aiForm, 1)
	JsonUtil.SetFloatValue(path, Key(aiForm, "Sounds"), Setting(aiForm, "Sounds", Setting(aiForm, "FX")))
	JsonUtil.SetIntValue(path, Key(aiForm, "Nails"), Palette(aiForm, "Nails"))
	JsonUtil.SetIntValue(path, Key(aiForm, "Lips"), Palette(aiForm, "Lips"))
	JsonUtil.SetIntValue(path, Key(aiForm, "Spots"), Palette(aiForm, "Spots"))
	JsonUtil.SetFloatValue(path, Key(aiForm, "CowUdder"), Setting(aiForm, "CowUdder", 0.0))
	JsonUtil.SetFloatValue(path, Key(aiForm, "SoftOverlap"), Setting(aiForm, "SoftOverlap", 0.0))
	JsonUtil.SetIntValue(path, Key(aiForm, "HairShade"), HairShade(aiForm))
	JsonUtil.SetIntValue(path, Key(aiForm, "MasterShade"), MasterShade(aiForm))
	JsonUtil.SetFloatValue(path, Key(aiForm, "KeepMark"), Setting(aiForm, "KeepMark", 0.0))
	If aiForm == 4
		JsonUtil.SetIntValue(path, Key(4, "VieraEars"), VieraStyle())
	EndIf
	JsonUtil.SetIntValue(path, "Form." + aiForm, 1)
	JsonUtil.Save(path)
EndFunction

Bool Function LoadPreset(Int aiForm) Global
	String path = "../Dollform/UserPreset"
	If JsonUtil.GetIntValue(path, "Form." + aiForm) != 1
		Return false
	EndIf
	TierPreset(aiForm, 2)
	SetSetting(aiForm, "Sounds", JsonUtil.GetFloatValue(path, Key(aiForm, "Sounds"), JsonUtil.GetFloatValue(path, Key(aiForm, "FX"), 1.0)))
	SetSetting(aiForm, "Nails", PapyrusUtil.ClampInt(JsonUtil.GetIntValue(path, Key(aiForm, "Nails"), 0), 0, 3) as Float)
	SetSetting(aiForm, "Lips", PapyrusUtil.ClampInt(JsonUtil.GetIntValue(path, Key(aiForm, "Lips"), 0), 0, 3) as Float)
	SetSetting(aiForm, "Spots", PapyrusUtil.ClampInt(JsonUtil.GetIntValue(path, Key(aiForm, "Spots"), 0), 0, 3) as Float)
	SetSetting(aiForm, "MasterShade", PapyrusUtil.ClampInt(JsonUtil.GetIntValue(path, Key(aiForm, "MasterShade"), 0), 0, 5) as Float)
	SetSetting(aiForm, "HairShade", PapyrusUtil.ClampInt(JsonUtil.GetIntValue(path, Key(aiForm, "HairShade"), 0), 0, 5) as Float)
	SetSetting(aiForm, "CowUdder", PapyrusUtil.ClampFloat(JsonUtil.GetFloatValue(path, Key(aiForm, "CowUdder"), 0.0), 0.0, 1.0))
	SetSetting(aiForm, "SoftOverlap", PapyrusUtil.ClampFloat(JsonUtil.GetFloatValue(path, Key(aiForm, "SoftOverlap"), 0.0), 0.0, 1.0))
	SetSetting(aiForm, "KeepMark", PapyrusUtil.ClampFloat(JsonUtil.GetFloatValue(path, Key(aiForm, "KeepMark"), 0.0), 0.0, 1.0))
	If aiForm == 4
		SetSetting(4, "VieraEars", PapyrusUtil.ClampInt(JsonUtil.GetIntValue(path, Key(4, "VieraEars"), 4), 0, 4) as Float)
	EndIf
	String[] names = PresetFields()
	Int i = 0
	While i < names.Length
		SetSetting(aiForm, names[i], PapyrusUtil.ClampFloat(JsonUtil.GetFloatValue(path, Key(aiForm, names[i]), 1.0), 0.0, 2.0))
		i += 1
	EndWhile
	Return true
EndFunction

Function ClearPreview() Global
	Actor player = Game.GetPlayer()
	NiOverride.ClearBodyMorphKeys(player, "Bodymorph.Preview.Main")
	NiOverride.ClearBodyMorphKeys(player, "Bodymorph.Preview.Visible")
	NiOverride.UpdateModelWeight(player)
EndFunction

Float Function Activity(Int aiForm) Global
	Return StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.Activity." + aiForm)
EndFunction

String Function ActivityName(Int aiForm) Global
	If aiForm == 1
		Return "Trade / persuade / public presence"
	ElseIf aiForm == 2
		Return "Travel / sprint / sale bonus"
	ElseIf aiForm == 3
		Return "Milk or time out of combat"
	ElseIf aiForm == 4
		Return "Sneak / flee / sprint / jump"
	ElseIf aiForm == 5
		Return "Melee attacks / combat"
	EndIf
	Return ""
EndFunction

Function RecordActivity(Int aiForm, Float afPoints) Global
	If ActiveForm() != aiForm || afPoints <= 0.0 || cfl_BodymorphPowers.Practice(Game.GetPlayer()) || Defeated(Game.GetPlayer()) || StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Interrupted") == 1
		Return
	EndIf
	Actor player = Game.GetPlayer()
	afPoints = PapyrusUtil.ClampFloat(afPoints, 0.0, 5.0)
	If aiForm == 3
		; Apply after the base award cap so large milk events also benefit.
		afPoints *= 1.0 + 0.25 * cfl_BodymorphJourney.UniformPieces(player)
	EndIf
	Float total = StorageUtil.AdjustFloatValue(player, "Bodymorph.Activity." + aiForm, afPoints)
	; The first movement sample often earns only half a point.
	If afPoints < 1.0 && StorageUtil.GetIntValue(player, "Bodymorph.Training." + aiForm) == 1
		Float progress = total - StorageUtil.GetFloatValue(player, "Bodymorph.TrainingStart." + aiForm)
		If progress > 0.0 && progress < 1.0 && progress <= afPoints + 0.0001 && !QuietProgress()
			Debug.Notification(FormName(aiForm) + " practice started. " + PracticeCount(progress))
		EndIf
	EndIf
	If aiForm == 3
		cfl_BodymorphJourney.Advance(3, afPoints)
		Float reserves = StorageUtil.GetFloatValue(player, "Bodymorph.Reserves")
		StorageUtil.SetFloatValue(player, "Bodymorph.Reserves", PapyrusUtil.ClampFloat(reserves + afPoints * 0.2, 0.0, 3.0))
	EndIf
	If StorageUtil.GetIntValue(player, "Bodymorph.ActivityBonuses", 1) == 1
		GlobalVariable useCounter = UseGlobal(aiForm)
		useCounter.SetValue(useCounter.GetValue() + (afPoints * cfl_BodymorphOptions.Number("activityseconds", 3.0, 0.0, 10.0)))
	EndIf
	UpdateTraining(aiForm)
EndFunction

; Private, bounded notes contain only events the player personally completed.
Function AddFieldNote(Int id, String note) Global
	If id < 1 || id > 5 || note == ""
		Return
	EndIf
	Actor who = Game.GetPlayer()
	Int next = StorageUtil.GetIntValue(who, "Bodymorph.Notebook.Next")
	If next < 0 || next >= 5
		next = 0
	EndIf
	StorageUtil.SetStringValue(who, "Bodymorph.Notebook." + next, FormName(id) + ": " + note)
	StorageUtil.SetIntValue(who, "Bodymorph.Notebook.Next", (next + 1) % 5)
	Int count = StorageUtil.GetIntValue(who, "Bodymorph.Notebook.Count")
	If count < 5
		StorageUtil.SetIntValue(who, "Bodymorph.Notebook.Count", count + 1)
	EndIf
EndFunction

String Function FieldNote(Int offset) Global
	Actor who = Game.GetPlayer()
	Int count = PapyrusUtil.ClampInt(StorageUtil.GetIntValue(who, "Bodymorph.Notebook.Count"), 0, 5)
	If offset < 0 || offset >= count
		Return ""
	EndIf
	Int next = PapyrusUtil.ClampInt(StorageUtil.GetIntValue(who, "Bodymorph.Notebook.Next"), 0, 4)
	Int index = (next + 4 - offset) % 5
	Return StorageUtil.GetStringValue(who, "Bodymorph.Notebook." + index)
EndFunction

Bool Function QuietProgress() Global
	Return StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.QuietProgress") == 1
EndFunction

; Default preserves the behavior of saves made before modes were introduced.
Bool Function MMEAssisted() Global
	Return StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.MMEObserve") == 0
EndFunction

Bool Function FMRecoveryVisible(Actor who) Global
	If StorageUtil.GetIntValue(who, "Bodymorph.FM.Observe") != 1 || StorageUtil.GetIntValue(who, "Bodymorph.FM.Recovery") != 1
		Return false
	EndIf
	Float age = Utility.GetCurrentGameTime() - StorageUtil.GetFloatValue(who, "Bodymorph.FM.At", -1.0)
	Return age >= 0.0 && age <= 0.25
EndFunction

Bool Function Defeated(Actor who) Global
	Return who && who.HasKeywordString("AcheronDefeated")
EndFunction

Bool Function Interrupted(Actor who) Global
	If Defeated(who)
		StorageUtil.SetIntValue(who, "Bodymorph.Interrupted", 1)
		StorageUtil.SetIntValue(who, "Bodymorph.WasFighting", 0)
		Return true
	EndIf
	If StorageUtil.GetIntValue(who, "Bodymorph.Interrupted") == 1
		StorageUtil.SetIntValue(who, "Bodymorph.WasFighting", 0)
		If !who.IsInCombat()
			StorageUtil.SetIntValue(who, "Bodymorph.Interrupted", 0)
		EndIf
		Return true
	EndIf
	Return false
EndFunction

Int Function GateTier(Int aiForm, Int aiProposed) Global
	If !cfl_BodymorphJourney.Gates()
		Return aiProposed
	EndIf
	Int permitted = PapyrusUtil.ClampInt(1 + ((Activity(aiForm) / 30.0) as Int), 1, 4)
	If permitted == 4 && cfl_BodymorphJourney.Progress(aiForm) < cfl_BodymorphJourney.Goal(aiForm)
		permitted = 3
	EndIf
	Return PapyrusUtil.ClampInt(aiProposed, 0, permitted)
EndFunction

Function Tick(Actor akActor, Int aiForm, Int aiToken, Float afElapsed, Float afDelta) Global
	cfl_BodymorphLedger journal = Ledger()
	If journal
		journal.Sample(aiToken, afElapsed)
	EndIf
	; Recovery and expiry still run; only activity and optional feedback pause.
	If Interrupted(akActor)
		Return
	EndIf
	afDelta = PapyrusUtil.ClampFloat(afDelta, 0.0, 15.0)
	If aiForm == 2 || aiForm == 4
		If akActor.IsSprinting()
			RecordActivity(aiForm, afDelta / 10.0)
		EndIf
	EndIf
	cfl_BodymorphJourney.Sample(akActor, aiForm, afElapsed, afDelta)
	cfl_BodymorphOptions.Update(akActor, aiForm, afElapsed, afDelta)
	cfl_BodymorphPowers.CheckReady(akActor, aiForm, aiToken)
	If afElapsed >= 420.0 - cfl_BodymorphOptions.Number("warningseconds", 30.0, 5.0, 90.0) && StorageUtil.GetIntValue(akActor, "Bodymorph.Journal.Warned") == 0 && Enabled(aiForm, "Warning")
		StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.Warned", 1)
		Debug.Notification(FormName(aiForm) + " will fade soon.")
	EndIf
	If aiForm == 2 && akActor.GetActorValue("InventoryWeight") >= akActor.GetActorValue("CarryWeight") * 0.75
		RecordActivity(2, afDelta / 20.0)
	ElseIf aiForm == 5 && akActor.IsInCombat()
		RecordActivity(5, afDelta / 10.0)
	EndIf
	cfl_BodymorphSGO.Sample(akActor, aiForm, afDelta)
	If aiForm == 3 && !akActor.IsInCombat()
		Float dry = StorageUtil.AdjustFloatValue(akActor, "Bodymorph.Dry", afDelta)
		; Count actual increases. An installed but idle, full or unavailable provider cannot block practice.
		If CowDelay(akActor, dry) <= 0.0
			RecordActivity(3, afDelta / 12.0)
		EndIf
	EndIf
EndFunction

Float Function CowDelay(Actor who, Float dry) Global
	If dry >= 36.0 || (StorageUtil.GetIntValue(who, "Bodymorph.MMEReady") == 0 && !cfl_BodymorphSGO.Ready())
		Return 0.0
	EndIf
	Return 36.0 - dry
EndFunction

Function Produced(Actor who, Float amount) Global
	If amount > 0.0 && ActiveForm() == 3
		StorageUtil.SetFloatValue(who, "Bodymorph.Dry", 0.0)
		StorageUtil.AdjustFloatValue(who, "Bodymorph.Produced", amount)
		RecordActivity(3, amount * 12.0)
	EndIf
EndFunction

Function Feedback(Actor akActor, Int aiForm, Bool abEnding = false) Global
	If Enabled(aiForm, "FX")
		; Particle shaders without embedded ambient sounds. Use a shorter burst on fade.
		Int shaderID = 0x073321 ; IllusionPositiveFXS
		If aiForm == 2
			shaderID = 0x0ABF07 ; AbsorbGreenFXS
		ElseIf aiForm == 3
			shaderID = 0x04E220 ; HealMysticFXS
		ElseIf aiForm == 4
			shaderID = 0x091870 ; GreybeardPlayerPowerAbsorbFXS
		ElseIf aiForm == 5
			shaderID = 0x07D450 ; IllusionFearFXS
		EndIf
		EffectShader effect = Game.GetForm(shaderID) as EffectShader
		If effect
			If abEnding
				effect.Play(akActor, 0.50)
			Else
				effect.Play(akActor, 1.25)
			EndIf
		EndIf
	EndIf
	If !SoundEnabled(aiForm)
		Return
	EndIf
	Int marker = 0x00042F6D ; MAGLightFire
	If aiForm == 2
		marker = 0x0007717F
	ElseIf aiForm == 3
		marker = 0x00055FB8
	ElseIf aiForm == 4
		marker = 0x00058E0F
	ElseIf aiForm == 5
		marker = 0x00067187
	EndIf
	If abEnding
		marker = 0x0007C722 ; MAGIllusionNightEyeOff
		If aiForm == 2
			marker = 0x0007717E
		ElseIf aiForm == 3
			marker = 0x0004E207
		ElseIf aiForm == 4
			marker = 0x00058E11
		ElseIf aiForm == 5
			marker = 0x00038A30
		EndIf
	EndIf
	Sound soundFX = Game.GetForm(marker) as Sound
	If soundFX
		soundFX.Play(akActor)
	EndIf
EndFunction

Float Function TrainingProgress(Int aiForm) Global
    Actor player = Game.GetPlayer()
    Int lessonState = StorageUtil.GetIntValue(player, "Bodymorph.Training." + aiForm)
    If lessonState >= 2
        Return 10.0
    ElseIf lessonState != 1
        Return 0.0
    EndIf
    Return PapyrusUtil.ClampFloat(Activity(aiForm) - StorageUtil.GetFloatValue(player, "Bodymorph.TrainingStart." + aiForm), 0.0, 10.0)
EndFunction

Function UpdateLessonCounter(Int aiForm, Bool abForce = false) Global
    GlobalVariable counter = Game.GetFormFromFile(0x000920 + aiForm, "Dollform.esp") as GlobalVariable
    If !counter
        Return
    EndIf
    Int points = Math.Floor(TrainingProgress(aiForm))
    If abForce || counter.GetValueInt() != points
        counter.SetValue(points)
        ; The journal keeps its own snapshot of text replacement globals.
        Ledger().UpdateCurrentInstanceGlobal(counter)
        If !abForce && points > 0 && points < 10 && !QuietProgress()
            Debug.Notification(FormName(aiForm) + " practice " + points + "/10")
        EndIf
    EndIf
EndFunction

; Setting completion to false can clear the displayed state. Only undo a
; real completion, then restore visibility last for an unfinished objective.
Function SyncObjective(cfl_BodymorphLedger trainingQuest, Int index, Bool visible, Bool done) Global
    Bool wasDone = trainingQuest.IsObjectiveCompleted(index)
    If wasDone && (!done || !visible)
        trainingQuest.SetObjectiveCompleted(index, false)
    EndIf
    If !visible
        If trainingQuest.IsObjectiveDisplayed(index)
            trainingQuest.SetObjectiveDisplayed(index, false)
        EndIf
    ElseIf !wasDone || !done
        If !trainingQuest.IsObjectiveDisplayed(index)
            trainingQuest.SetObjectiveDisplayed(index, true, true)
        EndIf
        If done
            trainingQuest.SetObjectiveCompleted(index, true)
        EndIf
    EndIf
EndFunction

Function SyncLesson(cfl_BodymorphLedger trainingQuest, Int id, Int phase) Global
    SyncObjective(trainingQuest, id * 10, phase >= 1, phase >= 2)
    SyncObjective(trainingQuest, id * 10 + 1, phase >= 2, phase == 3)
EndFunction

; Point back to Tolfdir between lessons, without marking him during practice.
Function SyncMentor(cfl_BodymorphLedger trainingQuest, Actor who) Global
    Bool lessonAvailable = false
    Int id = 1
    While id <= 5
        Int phase = StorageUtil.GetIntValue(who, "Bodymorph.Training." + id)
        If phase == 1 || phase == 2
            SyncObjective(trainingQuest, 5, true, true)
            Return
        EndIf
        If phase == 0
            lessonAvailable = true
        EndIf
        id += 1
    EndWhile
    SyncObjective(trainingQuest, 5, true, !lessonAvailable)
EndFunction

Function InitializeTraining() Global
    cfl_BodymorphLedger controller = Ledger()
    If !controller || !controller.IsRunning() || !controller.EnterLesson()
        Return
    EndIf
    Actor player = Game.GetPlayer()
    Int formId = 1
    While formId <= 5
        Int lessonState = StorageUtil.GetIntValue(player, "Bodymorph.Training." + formId)
        If lessonState == 1 && TrainingProgress(formId) >= 10.0
            lessonState = 2
            StorageUtil.SetIntValue(player, "Bodymorph.Training." + formId, lessonState)
        EndIf
        GlobalVariable ready = Game.GetFormFromFile(0x000910 + formId, "Dollform.esp") as GlobalVariable
        If ready
            If lessonState == 0
                ready.SetValue(0.0)
            ElseIf lessonState == 1
                ready.SetValue(3.0)
            ElseIf lessonState == 2
                ready.SetValue(1.0)
            Else
                ready.SetValue(2.0)
            EndIf
        EndIf
        UpdateLessonCounter(formId, true)
        SyncLesson(controller, formId, lessonState)
        If lessonState > 0
            ; Repair an underway lesson whose practice power was lost externally.
            If lessonState < 3
                Spell power = FormSpell(formId)
                If power && !player.HasSpell(power)
                    player.AddSpell(power, false)
                EndIf
            EndIf
        EndIf
        formId += 1
    EndWhile
    SyncMentor(controller, player)
    controller.LeaveLesson()
EndFunction

Function StartTraining(Int aiForm) Global
    If aiForm < 1 || aiForm > 5 || !Enabled(aiForm, "Enabled")
        Debug.Notification("Enable that form in Bodymorph settings before taking its lesson.")
        Return
    EndIf
    cfl_BodymorphLedger controller = Ledger()
    Spell power = FormSpell(aiForm)
    GlobalVariable readiness = Game.GetFormFromFile(0x000910 + aiForm, "Dollform.esp") as GlobalVariable
    If !controller || !controller.IsRunning() || !power || !readiness || !controller.EnterLesson()
        Return
    EndIf
    Actor player = Game.GetPlayer()
    If StorageUtil.GetIntValue(player, "Bodymorph.Training." + aiForm) != 0
        controller.LeaveLesson()
        Debug.Notification("That training is already underway or completed.")
        Return
    EndIf
    MiscObject gold = Game.GetForm(0xF) as MiscObject
    If player.GetItemCount(gold) < 100
        controller.LeaveLesson()
        Debug.Notification("Tolfdir's initiation lesson costs 100 gold.")
        Return
    EndIf
    If !player.HasSpell(power) && !player.AddSpell(power, false)
        controller.LeaveLesson()
        Debug.Notification("The practice power could not be taught. No gold was taken.")
        Return
    EndIf
    StorageUtil.SetFloatValue(player, "Bodymorph.TrainingStart." + aiForm, Activity(aiForm))
    StorageUtil.SetIntValue(player, "Bodymorph.Training." + aiForm, 1)
    readiness.SetValue(3.0)
    player.RemoveItem(gold, 100, true)
    UpdateLessonCounter(aiForm, true)
    SyncObjective(controller, 5, true, true)
    SyncLesson(controller, aiForm, 1)
    controller.SetActive(true)
    controller.LeaveLesson()
    Debug.Notification("Select " + FormName(aiForm) + " in Magic > Powers. Press Shout to transform.")
EndFunction

Function UpdateTraining(Int aiForm) Global
    Actor player = Game.GetPlayer()
    If StorageUtil.GetIntValue(player, "Bodymorph.Training." + aiForm) != 1
        Return
    EndIf
    UpdateLessonCounter(aiForm)
    If TrainingProgress(aiForm) < 10.0
        Return
    EndIf
    cfl_BodymorphLedger controller = Ledger()
    If !controller || !controller.EnterLesson()
        Return
    EndIf
    ; Another event may have completed the same objective while this call yielded.
    If StorageUtil.GetIntValue(player, "Bodymorph.Training." + aiForm) != 1
        controller.LeaveLesson()
        Return
    EndIf
    StorageUtil.SetIntValue(player, "Bodymorph.Training." + aiForm, 2)
    GlobalVariable ready = Game.GetFormFromFile(0x000910 + aiForm, "Dollform.esp") as GlobalVariable
    ready.SetValue(1.0)
    SyncLesson(controller, aiForm, 2)
    controller.LeaveLesson()
    Debug.Notification(FormName(aiForm) + " practice 10/10. Return to Tolfdir.")
EndFunction

Function FinishTraining(Int aiForm) Global
    If aiForm < 1 || aiForm > 5
        Return
    EndIf
    cfl_BodymorphLedger controller = Ledger()
    If !controller || !controller.EnterLesson()
        Return
    EndIf
    Actor player = Game.GetPlayer()
    If StorageUtil.GetIntValue(player, "Bodymorph.Training." + aiForm) != 2
        controller.LeaveLesson()
        Return
    EndIf
    StorageUtil.SetIntValue(player, "Bodymorph.Training." + aiForm, 3)
    AddFieldNote(aiForm, "Finished Tolfdir's lesson.")
    GlobalVariable ready = Game.GetFormFromFile(0x000910 + aiForm, "Dollform.esp") as GlobalVariable
    ready.SetValue(2.0)
    SyncLesson(controller, aiForm, 3)
    SyncMentor(controller, player)
    Game.AdvanceSkill("Alteration", 150.0)
    GlobalVariable tier = TierGlobal(aiForm)
    If tier.GetValueInt() < 1
        tier.SetValue(1.0)
        GlobalVariable used = UseGlobal(aiForm)
        Float firstTier = Menu().UseSecondsForTier(1)
        If used.GetValue() < firstTier
            used.SetValue(firstTier)
        EndIf
    EndIf
    controller.LeaveLesson()
    cfl_BodymorphOptions.Research(player)
    cfl_BodymorphDescriptions.Refresh(aiForm, tier.GetValueInt())
    Debug.Notification(FormName(aiForm) + " lesson complete. Current tier " + tier.GetValueInt() + ".")
EndFunction

String Function PracticeEarned(Float points) Global
	If points <= 0.0
		Return "No practice earned."
	ElseIf points < 0.1
		Return "Under 0.1 practice earned."
	EndIf
	Int tenths = Math.Floor(points * 10.0 + 0.0001)
	String amount = (tenths / 10) as String
	If tenths % 10 > 0
		amount += "." + (tenths % 10)
	EndIf
	Return "+" + amount + " practice."
EndFunction

String Function PracticeCount(Float progress) Global
    If progress > 0.0 && progress < 0.1
        Return "<0.1/10"
    EndIf
    Int tenths = Math.Floor(progress * 10.0)
    Return (tenths / 10) + "." + (tenths % 10) + "/10"
EndFunction

String Function TrainingStatus(Int aiForm) Global
	Int currentState = StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Training." + aiForm)
	If currentState == 1
		Float progress = TrainingProgress(aiForm)
		If ActiveForm() != aiForm || cfl_BodymorphPowers.Practice(Game.GetPlayer())
			Return "Cast " + FormName(aiForm) + " (" + PracticeCount(progress) + ")"
		EndIf
		Return PracticeCount(progress) + " practice"
	ElseIf currentState == 2
		Return "Return to Tolfdir"
	ElseIf currentState == 3
		Return "Attuned"
	EndIf
	Return "Ask Tolfdir (100 gold)"
EndFunction

Function ApplyPreset(Actor akActor, Int aiForm, Int aiTier, Float afGlobalScale, String asMainKey, String asVisibleKey, Float afBlend = 1.0) Global
	afGlobalScale *= PapyrusUtil.ClampFloat(Setting(aiForm, "Tier" + aiTier), 0.0, 2.0)
	Float scale = 1.0
	Float bustFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Bust"), 0.0, 2.0)
	Float bellyFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Belly"), 0.0, 2.0)
	If Setting(aiForm, "SoftOverlap", 0.0) > 0.5
		bustFactor *= 0.5
		bellyFactor *= 0.5
	EndIf
	Float muscleFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Muscle"), 0.0, 2.0)
	Float legsFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Legs"), 0.0, 2.0)
	Float hipsFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Hips"), 0.0, 2.0)
	Float waistFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Waist"), 0.0, 2.0)
	Float armsFactor = PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Arms"), 0.0, 2.0)

	; Fold the original main and visible coefficients together before the clamp.
	NiOverride.ClearBodyMorphKeys(akActor, asVisibleKey)
	If aiForm == 1
		scale = (1.0 + (aiTier * 0.25)) * afGlobalScale * PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Strength"), 0.0, 2.0)
		WriteMorph(akActor, aiForm, "Breasts", asMainKey, 2.4500 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "DoubleMelon", asMainKey, 0.3500 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "Butt", asMainKey, 1.8125 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "BigButt", asMainKey, 0.2500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Hips", asMainKey, 1.3625 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "HipUpperWidth", asMainKey, 0.2500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Thighs", asMainKey, 1.0875 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Waist", asMainKey, -1.1375 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "Arms", asMainKey, -0.6175 * scale, armsFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleAbs", asMainKey, -1.2375 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleArms", asMainKey, -1.0125 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleLegs", asMainKey, -0.7375 * scale, muscleFactor, afBlend)
		If aiTier >= 1
			WriteMorph(akActor, aiForm, "NippleSize", asMainKey, 0.6375 * scale, bustFactor, afBlend)
		EndIf
		If aiTier >= 1
			WriteMorph(akActor, aiForm, "AreolaSize", asMainKey, 0.5100 * scale, bustFactor, afBlend)
		EndIf
	ElseIf aiForm == 2
		scale = (1.0 + (aiTier * 0.15)) * afGlobalScale * PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Strength"), 0.0, 2.0)
		WriteMorph(akActor, aiForm, "Thighs", asMainKey, 1.4125 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ThighOutsideThicc_v2", asMainKey, 0.3500 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ThighInsideThicc_v2", asMainKey, 0.2500 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ThighFBThicc_v2", asMainKey, 0.3500 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyLegs", asMainKey, 0.2000 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "CalfSize", asMainKey, 1.0850 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "CalfFBThicc_v2", asMainKey, 0.5500 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleLegs", asMainKey, 2.0625 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleMoreLegs_v2", asMainKey, 0.5500 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleButt", asMainKey, 1.5125 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "Butt", asMainKey, 1.5875 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "BigButt", asMainKey, 0.5500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "RoundAss", asMainKey, 0.3500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Hips", asMainKey, 0.9125 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "HipUpperWidth", asMainKey, 0.2500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Waist", asMainKey, -0.5500 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "Arms", asMainKey, -0.4950 * scale, armsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Belly", asMainKey, -0.4125 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "Breasts", asMainKey, -0.3825 * scale, bustFactor, afBlend)
	ElseIf aiForm == 3
		scale = (1.0 + (aiTier * 0.15)) * afGlobalScale * PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Strength"), 0.0, 2.0)
		WriteMorph(akActor, aiForm, "Breasts", asMainKey, 1.1375 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastsSH", asMainKey, 0.7750 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastsNewSH", asMainKey, 0.7750 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "DoubleMelon", asMainKey, 0.6175 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastsFantasy", asMainKey, 0.4350 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastWidth", asMainKey, 0.1800 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastUnderDepth", asMainKey, 0.1800 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastGravity", asMainKey, 0.5000 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "BreastGravity2", asMainKey, 0.5000 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "NippleAreola", asMainKey, 0.5000 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "NippleSize", asMainKey, 0.5650 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "AreolaSize", asMainKey, 0.5000 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "NippleLength", asMainKey, 0.1000 * scale, bustFactor, afBlend)
		WriteMorph(akActor, aiForm, "Belly", asMainKey, 0.7250 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "BigBelly", asMainKey, 0.5350 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "PregnancyBelly", asMainKey, 0.5000 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "BellyFrontUpFat_v2", asMainKey, 0.8125 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "BellyFrontDownFat_v2", asMainKey, 0.8125 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "BellySideUpFat_v2", asMainKey, 0.6500 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "BellySideDownFat_v2", asMainKey, 0.6500 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "BellyUnder_v2", asMainKey, 0.6500 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "Hips", asMainKey, 1.1375 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "HipUpperWidth", asMainKey, 0.2500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Butt", asMainKey, 0.8625 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "BigButt", asMainKey, 0.2500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyButt", asMainKey, 0.2000 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "WideWaistLine", asMainKey, 0.2000 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyWaist", asMainKey, 0.1800 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyArms", asMainKey, 0.1500 * scale, armsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Thighs", asMainKey, 0.7250 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyLegs", asMainKey, 0.1500 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Waist", asMainKey, 0.3500 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "Arms", asMainKey, 0.3150 * scale, armsFactor, afBlend)
	ElseIf aiForm == 4
		scale = (1.0 + (aiTier * 0.2)) * afGlobalScale * PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Strength"), 0.0, 2.0)
		WriteMorph(akActor, aiForm, "Hips", asMainKey, 1.6875 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "HipUpperWidth", asMainKey, 0.3500 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Butt", asMainKey, 1.4625 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "BigButt", asMainKey, 0.2000 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Thighs", asMainKey, 1.1150 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyLegs", asMainKey, 0.1200 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "CalfSize", asMainKey, 1.5650 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "CalfFBThicc_v2", asMainKey, 0.4200 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Waist", asMainKey, -0.9325 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "Belly", asMainKey, -0.6050 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "Breasts", asMainKey, 0.2750 * scale, bustFactor, afBlend)
	ElseIf aiForm == 5
		scale = (1.0 + (aiTier * 0.25)) * afGlobalScale * PapyrusUtil.ClampFloat(RegionValue(aiForm, aiTier, "Strength"), 0.0, 2.0)
		WriteMorph(akActor, aiForm, "Arms", asMainKey, 2.7750 * scale, armsFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleArms", asMainKey, 2.9250 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "ChubbyArms", asMainKey, 1.1875 * scale, armsFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleAbs", asMainKey, 1.9625 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "MuscleLegs", asMainKey, 2.2875 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "ShoulderWidth", asMainKey, 0.7500 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "Back", asMainKey, 0.5500 * scale, muscleFactor, afBlend)
		WriteMorph(akActor, aiForm, "Thighs", asMainKey, 1.4125 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "CalfSize", asMainKey, 1.1875 * scale, legsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Waist", asMainKey, 0.6875 * scale, waistFactor, afBlend)
		WriteMorph(akActor, aiForm, "Belly", asMainKey, 0.6375 * scale, bellyFactor, afBlend)
		WriteMorph(akActor, aiForm, "Hips", asMainKey, 0.4125 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Butt", asMainKey, 0.2750 * scale, hipsFactor, afBlend)
		WriteMorph(akActor, aiForm, "Breasts", asMainKey, -0.5500 * scale, bustFactor, afBlend)
	EndIf
	NiOverride.UpdateModelWeight(akActor)
EndFunction

Function BlendPreset(Actor who, Int id, Int tier, Float scale, String main, String oldKey, Int token, Bool ending) Global
	If !Enabled(id, "Blend") || token <= 0
		If !ending
			ApplyPreset(who, id, tier, scale, main, oldKey)
		EndIf
		Return
	EndIf
	Float start = Utility.GetCurrentRealTime()
	Float t = 0.0
	Int frames = cfl_BodymorphOptions.Budget(who)
	Float seconds = cfl_BodymorphOptions.Number("blendseconds", 2.4, 1.0, 4.0)
	Int step = 1
	While step <= frames
		If StorageUtil.GetIntValue(who, "BodymorphAlterations.Recovering") != 0 || Menu().cfl_BodymorphActiveForm.GetValueInt() != id * 100000 + token || StorageUtil.GetIntValue(who, "Bodymorph.Cancel") == token
			Return
		EndIf
		Float waitTime = start + (seconds * step / frames) - Utility.GetCurrentRealTime()
		If waitTime > 0.0
			Utility.WaitMenuMode(waitTime)
		EndIf
		If StorageUtil.GetIntValue(who, "BodymorphAlterations.Recovering") != 0 || StorageUtil.GetIntValue(who, "Bodymorph.Cancel") == token || Menu().cfl_BodymorphActiveForm.GetValueInt() != id * 100000 + token
			Return
		EndIf
		t = PapyrusUtil.ClampFloat((Utility.GetCurrentRealTime() - start) / seconds, 0.0, 1.0)
		If step == frames
			t = 1.0
		EndIf
		Float fraction = t * t * (3.0 - 2.0 * t)
		If ending
			fraction = 1.0 - fraction
		EndIf
		ApplyPreset(who, id, tier, scale, main, oldKey, fraction)
		If t >= 1.0
			Return
		EndIf
		step += 1
	EndWhile
EndFunction
