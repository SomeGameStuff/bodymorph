Scriptname cfl_HorseformEffect extends ActiveMagicEffect

Import NiOverride

GlobalVariable Property cfl_HorseformMarkTier Auto
GlobalVariable Property cfl_BodymorphActiveForm Auto
GlobalVariable Property cfl_HorseformUseSeconds Auto
GlobalVariable Property cfl_BodymorphMorphScale Auto
GlobalVariable Property cfl_BodymorphProgressionScale Auto
Spell Property cfl_SpellHorseform Auto
ColorForm Property cfl_HorseformHairColor Auto
Actor Property PlayerRef Auto
Bool Property PracticeCast = false Auto

Float Property UpdateSeconds = 5.0 Auto
String Property MorphKey = "Dollform.BodymorphAlterations" Auto
String Property VisibleMorphKey = "Dollform.BodymorphAlterations.Visible" Auto
Float Property Tier1Seconds = 120.0 Auto
Float Property Tier2Seconds = 360.0 Auto
Float Property Tier3Seconds = 900.0 Auto
Float Property Tier4Seconds = 1800.0 Auto

Bool _running = false
Bool _ownsForm = false
Bool _usesJournal = false
Bool _entered = false
; Finish can arrive while a latent appearance operation is in progress.
Bool _transitioning = false
Bool _finishRequested = false
Bool _finished = false
Bool _elapsedClockReady = false
Float _lastElapsed = 0.0
Int _activeToken = 0
Int _tier = 0
Int _startupRefreshes = 0

Float _breasts
Float _butt
Float _hips
Float _thighs
Float _waist
Float _arms
Float _belly
Float _calves
Float _muscleButt
Float _muscleLegs
ColorForm _previousHairColor

Float _speedMod
Float _staminaMod
Float _staminaRateMod
Float _carryWeightMod
Float _unarmedMod
Float _magickaRateMod

Event OnEffectStart(Actor akTarget, Actor akCaster)
	If akTarget != PlayerRef
		Dispel()
		Return
	EndIf

	If !cfl_BodymorphRuntime.Enabled(2, "Enabled")
		Debug.Notification("Horseform is disabled in its settings.")
		Dispel()
		Return
	EndIf

	If StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") != 0
		Debug.Notification("Bodymorph cleanup is still running.")
		Dispel()
		Return
	EndIf

	Int activeForm = ActiveFormId(cfl_BodymorphActiveForm.GetValueInt())
	If activeForm != 0
		If activeForm == 2 && !PracticeCast
			If !cfl_BodymorphRuntime.Enabled(2, "Summary") || cfl_BodymorphPowers.Practice(PlayerRef)
				Debug.Notification("Horseform fades.")
			EndIf
			PlayerRef.DispelSpell(cfl_SpellHorseform)
			PlayerRef.DispelSpell(cfl_BodymorphPowers.LocalSpell(0xA60 + 2))
			Return
		EndIf
		Debug.Notification("Another bodymorph alteration is already active.")
		Dispel()
		Return
	EndIf

	_transitioning = true
	_running = true
	_ownsForm = true
	_startupRefreshes = 0
	_lastElapsed = GetTimeElapsed()
	_elapsedClockReady = true
	If !BeginActiveForm(2)
		_running = false
		_ownsForm = false
		_transitioning = false
		Dispel()
		Return
	EndIf
	If PracticeCast
		_tier = 4
		Debug.Notification("30-second Horseform rehearsal. Try " + cfl_BodymorphPowers.Title(2) + " in Powers.")
	Else
		_tier = PapyrusUtil.ClampInt(cfl_HorseformMarkTier.GetValueInt(), 0, 4)
		Debug.Notification(cfl_BodymorphDescriptions.CastMessage(2, _tier))
	EndIf

	If !PracticeCast && _usesJournal
		cfl_BodymorphRuntime.Ledger().BlockTrollSpells(PlayerRef, _activeToken, true)
	EndIf
	EnsureMCMQuestStarted()
	SaveMorphs(PlayerRef)
	SaveHairColor(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	cfl_BodymorphRuntime.Feedback(PlayerRef, 2)
	cfl_BodymorphRuntime.BlendPreset(PlayerRef, 2, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, false)
	If !ContinueApplying()
		Return
	EndIf
	_entered = true
	ApplyHairColor(PlayerRef)
	ApplyActorValueChanges(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	If !PracticeCast
		ApplyProgressTattoo(PlayerRef)
	EndIf
	ApplyCosmetics(PlayerRef)
	If !PracticeCast
		EnforceRestrictions(PlayerRef)
	EndIf

	If !_finishRequested && _running
		cfl_BodymorphRuntime.Ready(PlayerRef, 2, _tier, _activeToken)
	EndIf
	CompleteTransition(UpdateSeconds)
EndEvent

Bool Function ContinueApplying()
	If _running && !_finishRequested && IsActiveInstance(2) && StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") == 0
		Return true
	EndIf
	FinishForm()
	Return false
EndFunction

Event OnUpdate()
	If !_running
		Return
	EndIf
	If !IsActiveInstance(2)
		FinishForm()
		Dispel()
		Return
	EndIf
	If _transitioning
		; A fire callback can overlap this one-shot poll. Replace only a consumed timer.
		If _running && !_finishRequested
			RegisterForSingleUpdate(0.25)
		EndIf
		Return
	EndIf
	_transitioning = true
	If _usesJournal && !cfl_BodymorphRuntime.Ledger().BeginWrite(_activeToken)
		CompleteTransition(0.5)
		Return
	EndIf
	If PracticeCast
		cfl_BodymorphRuntime.Ledger().Sample(_activeToken, GetTimeElapsed())
		CompleteTransition(UpdateSeconds)
		Return
	EndIf

	If !PracticeCast
		EnforceRestrictions(PlayerRef)
	EndIf

	If cfl_HorseformUseSeconds
		Float useDelta = ElapsedUseSeconds()
		cfl_BodymorphRuntime.Tick(PlayerRef, 2, _activeToken, _lastElapsed, useDelta)
		cfl_HorseformUseSeconds.SetValue(cfl_HorseformUseSeconds.GetValue() + useDelta)
		CheckProgression(PlayerRef)
		If _usesJournal
			_speedMod = cfl_BodymorphJourney.Pace(PlayerRef, 2, _tier, _activeToken, _speedMod)
		EndIf
	EndIf

	CompleteTransition(UpdateSeconds)
EndEvent

Event OnEffectFinish(Actor akTarget, Actor akCaster)
	_running = false
	_finishRequested = true
	If _transitioning && !_entered && _activeToken > 0
		StorageUtil.SetIntValue(PlayerRef, "Bodymorph.Cancel", _activeToken)
	EndIf
	; The native effect can already be unbound here. Do not call its natives.
	If !_transitioning
		FinishForm()
	EndIf
EndEvent

Event OnObjectEquipped(Form akBaseObject, ObjectReference akReference)
	If !_running || _finishRequested || PracticeCast || !IsActiveInstance(2)
		Return
	EndIf
	If akBaseObject as Spell
		cfl_BodymorphRuntime.Ledger().BlockTrollSpells(PlayerRef, _activeToken)
	ElseIf akBaseObject as Weapon || akBaseObject as Armor
		EnforceRestrictions(PlayerRef)
	EndIf
EndEvent

Function CompleteTransition(Float afDelay)
	If _usesJournal && !_finishRequested && _running
		cfl_BodymorphRuntime.Ledger().EndWrite(_activeToken)
	EndIf
	_transitioning = false
	If _finishRequested || !_running
		FinishForm()
	Else
		RegisterForSingleUpdate(afDelay)
	EndIf
EndFunction

Function FinishForm()
	If _finished || !_ownsForm
		Return
	EndIf
	_finished = true
	_running = false
	_transitioning = true
	; These deltas belong to this instance even if a debug action changed the lock.
	If _usesJournal
		cfl_BodymorphRuntime.Ledger().Ending(_activeToken)
	EndIf
	RestoreActorValueChanges(PlayerRef)
	If IsActiveInstance(2)
		cfl_BodymorphRuntime.Feedback(PlayerRef, 2, true)
		If _usesJournal
			If _entered
				cfl_BodymorphRuntime.BlendPreset(PlayerRef, 2, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, true)
			EndIf
			cfl_BodymorphRuntime.Ledger().CleanupVisuals(_activeToken)
		Else
		RestoreMorphs(PlayerRef)
		RestoreHairColor(PlayerRef)
		RemoveCosmetics(PlayerRef)
		EndIf
	EndIf
	cfl_BodymorphRuntime.CloseSession(PlayerRef, 2, _activeToken, _usesJournal, PracticeCast)
	_ownsForm = false
	_transitioning = false
EndFunction

Float Function ElapsedUseSeconds()
	; The effect clock follows actual effect time, including delayed VM updates,
	; and does not count time spent paused in menus. It survives save/load.
	Float elapsed = GetTimeElapsed()
	Float delta = 0.0
	If _elapsedClockReady
		delta = elapsed - _lastElapsed
	EndIf
	_lastElapsed = elapsed
	_elapsedClockReady = true
	Return PapyrusUtil.ClampFloat(delta, 0.0, 420.0)
EndFunction

Bool Function BeginActiveForm(Int aiFormId)
	_activeToken = cfl_BodymorphRuntime.StartSession(PlayerRef, aiFormId, PracticeCast)
	_usesJournal = _activeToken > 0
	Return _usesJournal
EndFunction

Bool Function IsActiveInstance(Int aiFormId)
	Int activeValue = cfl_BodymorphActiveForm.GetValueInt()
	Return ActiveFormId(activeValue) == aiFormId && ActiveToken(activeValue) == _activeToken
EndFunction

Int Function ActiveFormId(Int aiActiveValue)
	If aiActiveValue >= 100000
		Return aiActiveValue / 100000
	EndIf
	Return aiActiveValue
EndFunction

Int Function ActiveToken(Int aiActiveValue)
	If aiActiveValue >= 100000
		Return aiActiveValue - ((aiActiveValue / 100000) * 100000)
	EndIf
	Return 0
EndFunction

Function SaveMorphs(Actor akActor)
	NiOverride.ClearBodyMorphKeys(akActor, MorphKey)
	NiOverride.ClearBodyMorphKeys(akActor, VisibleMorphKey)
EndFunction

Function SaveHairColor(Actor akActor)
	_previousHairColor = akActor.GetActorBase().GetHairColor()
	If !_previousHairColor
		_previousHairColor = PO3_SKSEFunctions.GetHairColor(akActor)
	EndIf
EndFunction

Function ApplyHairColor(Actor akActor)
	If cfl_HorseformHairColor && cfl_BodymorphRuntime.Enabled(2, "Hair")
		If _usesJournal
			StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HairChanged", 1)
		EndIf
		PO3_SKSEFunctions.SetHairColor(akActor, cfl_BodymorphRuntime.FormHair(2, cfl_HorseformHairColor))
	EndIf
EndFunction

Function RestoreHairColor(Actor akActor)
	If _previousHairColor
		PO3_SKSEFunctions.SetHairColor(akActor, _previousHairColor)
	EndIf
EndFunction

Function ApplyHorseMorphs(Actor akActor)
	cfl_BodymorphRuntime.ApplyPreset(akActor, 2, _tier, MorphScale(), MorphKey, VisibleMorphKey)
EndFunction

Function RestoreMorphs(Actor akActor)
	NiOverride.ClearBodyMorphKeys(akActor, MorphKey)
	NiOverride.ClearBodyMorphKeys(akActor, VisibleMorphKey)
	RefreshAppearance(akActor)
EndFunction

Function ApplyDirectHorseMorphs(Actor akActor, Float afScale)
	SetDirectMorph(akActor, "Thighs", _thighs, 0.55 * afScale)
	SetDirectMorph(akActor, "CalfSize", _calves, 0.42 * afScale)
	SetDirectMorph(akActor, "MuscleLegs", _muscleLegs, 0.75 * afScale)
	SetDirectMorph(akActor, "MuscleButt", _muscleButt, 0.55 * afScale)
	SetDirectMorph(akActor, "Butt", _butt, 0.65 * afScale)
	SetDirectMorph(akActor, "Hips", _hips, 0.35 * afScale)
	SetDirectMorph(akActor, "Waist", _waist, -0.20 * afScale)
	SetDirectMorph(akActor, "Arms", _arms, -0.18 * afScale)
	SetDirectMorph(akActor, "Belly", _belly, -0.15 * afScale)
	SetDirectMorph(akActor, "Breasts", _breasts, -0.15 * afScale)
EndFunction

Function SetDirectMorph(Actor akActor, String asMorph, Float afBaseValue, Float afDelta)
	NiOverride.SetBodyMorph(akActor, asMorph, VisibleMorphKey, PapyrusUtil.ClampFloat(afDelta * 1.75, -2.0, 3.0))
EndFunction

Function RestoreDirectMorph(Actor akActor, String asMorph, Float afValue)
	NiOverride.ClearBodyMorph(akActor, asMorph, VisibleMorphKey)
EndFunction

Function SetMorph(Actor akActor, String asMorph, Float afValue)
	NiOverride.SetBodyMorph(akActor, asMorph, MorphKey, PapyrusUtil.ClampFloat(afValue, -2.0, 3.0))
EndFunction

Function RefreshAppearance(Actor akActor)
	NiOverride.UpdateModelWeight(akActor)
EndFunction

Function EnsureMCMQuestStarted()
	Quest mcmQuest = Game.GetFormFromFile(0x00081E, "Dollform.esp") as Quest
	If mcmQuest && !mcmQuest.IsRunning()
		mcmQuest.Start()
	EndIf
EndFunction

Function CheckProgression(Actor akActor)
	Int newTier = cfl_BodymorphRuntime.GateTier(2, TierForUseSeconds(cfl_HorseformUseSeconds.GetValue()))
	If !_running || _finishRequested || !IsActiveInstance(2) || newTier <= _tier
		Return
	EndIf

	_tier = newTier
	cfl_HorseformMarkTier.SetValue(newTier)
	If _usesJournal
		cfl_BodymorphPowers.EquipPower(akActor, 2, newTier, _activeToken)
		cfl_BodymorphRuntime.Ledger().PromoteLook(akActor, 2, _activeToken, newTier)
	EndIf
	If newTier >= 3
		cfl_BodymorphOptions.Research(akActor)
	EndIf
	If newTier == 3 && cfl_BodymorphJourney.Gates()
		Debug.Notification("Mastery challenge: " + cfl_BodymorphJourney.Trial(2))
	ElseIf newTier == 4
		Debug.Notification("Mastered: " + cfl_BodymorphJourney.Perk(2))
	EndIf
	ApplyActorValueChanges(akActor)
	ApplyHorseMorphs(akActor)
	ApplyProgressTattoo(akActor)
	ApplyCosmetics(akActor)
	EnforceRestrictions(akActor)
	Game.AdvanceSkill("Alteration", 35.0 + (newTier * 20.0))
	Debug.Notification("Horseform deepens to tier " + newTier + ".")
EndFunction

Int Function TierForUseSeconds(Float afSeconds)
	Float scale = ProgressionScale()
	If afSeconds >= Tier4Seconds * scale
		Return 4
	ElseIf afSeconds >= Tier3Seconds * scale
		Return 3
	ElseIf afSeconds >= Tier2Seconds * scale
		Return 2
	ElseIf afSeconds >= Tier1Seconds * scale
		Return 1
	EndIf
	Return 0
EndFunction

Float Function MorphScale()
	If !cfl_BodymorphMorphScale
		Return 1.0
	EndIf
	Return PapyrusUtil.ClampFloat(cfl_BodymorphMorphScale.GetValue(), 0.25, 2.0)
EndFunction

Float Function ProgressionScale()
	If !cfl_BodymorphProgressionScale
		Return 1.0
	EndIf
	Return PapyrusUtil.ClampFloat(cfl_BodymorphProgressionScale.GetValue(), 0.25, 4.0)
EndFunction

Function ApplyProgressTattoo(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(2, "Tattoos")
		Return
	EndIf
	If _tier < 1
		Return
	EndIf

	Float alpha = PapyrusUtil.ClampFloat(0.35 + (_tier * 0.15), 0.35, 0.95)
	SlaveTats.simple_remove_tattoo(akActor, "Horseform", "Horseform Seed Brand", false, true)
	SlaveTats.simple_add_tattoo(akActor, "Horseform", "Horseform Seed Brand", 0xFF8A4F24, false, true, cfl_BodymorphRuntime.Opacity(2, alpha, false))
EndFunction

Function ApplyCosmetics(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(2, "Tattoos")
		Return
	EndIf
	RemoveCosmetics(akActor, false)
	SlaveTats.simple_add_tattoo(akActor, "Horseform Cosmetics", "Horse Hoof Tint", 0xFF2A160B, false, true, cfl_BodymorphRuntime.Opacity(2, 0.40 + 0.10 * _tier, false))
	If _tier >= 2
		SlaveTats.simple_add_tattoo(akActor, "Horseform Cosmetics", "Horse Body Mark", 0xFF5A351E, false, true, cfl_BodymorphRuntime.Opacity(2, 0.45, false))
	EndIf
	If _tier >= 3
		SlaveTats.simple_add_tattoo(akActor, "Horseform Cosmetics", "Horse Stride Mark", 0xFF7A4A24, false, true, cfl_BodymorphRuntime.Opacity(2, 0.45, false))
	EndIf
	SlaveTats.synchronize_tattoos(akActor, true)
EndFunction

Function RemoveCosmetics(Actor akActor, Bool abSynchronize = true)
	If abSynchronize
		SlaveTats.simple_remove_tattoo(akActor, "Horseform", "Horseform Seed Brand", false, true)
	EndIf
	SlaveTats.simple_remove_tattoo(akActor, "Horseform Cosmetics", "Horse Hand Mark", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Horseform Cosmetics", "Horse Hoof Tint", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Horseform Cosmetics", "Horse Body Mark", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Horseform Cosmetics", "Horse Stride Mark", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(akActor, true)
	EndIf
EndFunction

Function ApplyActorValueChanges(Actor akActor)

	If _usesJournal && !PracticeCast
		_speedMod = cfl_BodymorphJourney.Pace(akActor, 2, _tier, _activeToken, _speedMod)
	Else
		cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "SpeedMult", (20.0 + (_tier * 10.0)), _speedMod, _usesJournal)
		_speedMod = 20.0 + (_tier * 10.0)
	EndIf
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Stamina", (50.0 + (_tier * 25.0)), _staminaMod, _usesJournal)
	_staminaMod = 50.0 + (_tier * 25.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "StaminaRateMult", (25.0 + (_tier * 10.0)), _staminaRateMod, _usesJournal)
	_staminaRateMod = 25.0 + (_tier * 10.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "CarryWeight", (_tier * 50.0 + cfl_BodymorphJourney.Bonus(_tier, 50.0)), _carryWeightMod, _usesJournal)
	_carryWeightMod = _tier * 50.0 + cfl_BodymorphJourney.Bonus(_tier, 50.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "UnarmedDamage", (_tier * 5.0), _unarmedMod, _usesJournal)
	_unarmedMod = _tier * 5.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MagickaRateMult", (-10.0 - (_tier * 4.0)), _magickaRateMod, _usesJournal)
	_magickaRateMod = -10.0 - (_tier * 4.0)
	cfl_BodymorphDescriptions.Refresh(2, _tier, _activeToken)
EndFunction

Function RestoreActorValueChanges(Actor akActor)
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "SpeedMult", _speedMod, _usesJournal)
	_speedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Stamina", _staminaMod, _usesJournal)
	_staminaMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "StaminaRateMult", _staminaRateMod, _usesJournal)
	_staminaRateMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "CarryWeight", _carryWeightMod, _usesJournal)
	_carryWeightMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "UnarmedDamage", _unarmedMod, _usesJournal)
	_unarmedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MagickaRateMult", _magickaRateMod, _usesJournal)
	_magickaRateMod = 0.0
EndFunction

Function EnforceRestrictions(Actor akActor)
	cfl_BodymorphRuntime.Ledger().BlockTrollSpells(akActor, _activeToken)
	Weapon rightWeapon = akActor.GetEquippedWeapon(false)
	If rightWeapon
		akActor.UnequipItem(rightWeapon, false, true)
	EndIf

	Weapon leftWeapon = akActor.GetEquippedWeapon(true)
	If leftWeapon
		akActor.UnequipItem(leftWeapon, false, true)
	EndIf
	Armor shield = akActor.GetEquippedShield()
	If shield && !IsLockedArmor(shield)
		cfl_BodymorphJourney.Remember(akActor, shield, _activeToken)
		akActor.UnequipItem(shield, false, true)
	EndIf
	If cfl_BodymorphRuntime.Enabled(2, "Restrictions")
		Int slot = 30
		While slot <= 61
			SafeUnequipSlot(akActor, slot)
			slot += 1
		EndWhile
	EndIf
EndFunction

Function SafeUnequipSlot(Actor akActor, Int aiSlot)
	Armor wornArmor = akActor.GetWornForm(Armor.GetMaskForSlot(aiSlot)) as Armor
	If !wornArmor
		Return
	EndIf
	If IsLockedArmor(wornArmor) || IsHorseAccessory(wornArmor)
		Return
	EndIf
	cfl_BodymorphJourney.Remember(akActor, wornArmor, _activeToken)
	akActor.UnequipItem(wornArmor, false, true)
EndFunction

Bool Function IsHorseAccessory(Armor item)
	Return item == Game.GetFormFromFile(0xD62, "ILoveUmamusume.esp") || item == Game.GetFormFromFile(0x3, "HorseTailUmamusume.esp") || item == Game.GetFormFromFile(0xD63, "HorseTailUmamusume.esp") || item == Game.GetFormFromFile(0x5, "HorseTailUmamusume.esp")
EndFunction

Bool Function IsLockedArmor(Armor akArmor)
	Return akArmor.HasKeywordString("zad_Lockable") || akArmor.HasKeywordString("zad_DeviousDevice") || akArmor.HasKeywordString("zad_InventoryDevice")
EndFunction
