Scriptname cfl_RabbitformEffect extends ActiveMagicEffect

Import NiOverride

GlobalVariable Property cfl_RabbitformMarkTier Auto
GlobalVariable Property cfl_BodymorphActiveForm Auto
GlobalVariable Property cfl_RabbitformUseSeconds Auto
GlobalVariable Property cfl_BodymorphMorphScale Auto
GlobalVariable Property cfl_BodymorphProgressionScale Auto
Spell Property cfl_SpellRabbitform Auto
ColorForm Property cfl_RabbitformHairColor Auto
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
Float _belly
Float _calves
ColorForm _previousHairColor

Float _speedMod
Float _staminaMod
Float _staminaRateMod
Float _healthMod
Float _carryWeightMod
Float _magickaRateMod
Float _sneakMod
Float _damageResistMod

Event OnEffectStart(Actor akTarget, Actor akCaster)
	If akTarget != PlayerRef
		Dispel()
		Return
	EndIf

	If !cfl_BodymorphRuntime.Enabled(4, "Enabled")
		Debug.Notification("Rabbitform is disabled in its settings.")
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
		If activeForm == 4 && !PracticeCast
			If !cfl_BodymorphRuntime.Enabled(4, "Summary") || cfl_BodymorphPowers.Practice(PlayerRef)
				Debug.Notification("Rabbitform fades.")
			EndIf
			PlayerRef.DispelSpell(cfl_SpellRabbitform)
			PlayerRef.DispelSpell(cfl_BodymorphPowers.LocalSpell(0xA60 + 4))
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
	If !BeginActiveForm(4)
		_running = false
		_ownsForm = false
		_transitioning = false
		Dispel()
		Return
	EndIf
	If PracticeCast
		_tier = 4
		Debug.Notification("30-second Rabbitform rehearsal. Try " + cfl_BodymorphPowers.Title(4) + " in Powers.")
	Else
		_tier = PapyrusUtil.ClampInt(cfl_RabbitformMarkTier.GetValueInt(), 0, 4)
		Debug.Notification(cfl_BodymorphDescriptions.CastMessage(4, _tier))
	EndIf

	EnsureMCMQuestStarted()
	SaveMorphs(PlayerRef)
	SaveHairColor(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	cfl_BodymorphRuntime.Feedback(PlayerRef, 4)
	cfl_BodymorphRuntime.BlendPreset(PlayerRef, 4, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, false)
	If !ContinueApplying()
		Return
	EndIf
	_entered = true
	ApplyHairColor(PlayerRef)
	If _usesJournal
		cfl_BodymorphRuntime.Ledger().ApplyVieraEars(PlayerRef, _activeToken)
	EndIf
	If !PracticeCast
		cfl_BodymorphSGO.Apply(PlayerRef, 4, _tier, _activeToken)
	EndIf
	ApplyActorValueChanges(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	If !PracticeCast
		ApplyProgressTattoo(PlayerRef)
	EndIf
	ApplyCosmetics(PlayerRef)
	DetectFertilityMode()

	If !_finishRequested && _running
		cfl_BodymorphRuntime.Ready(PlayerRef, 4, _tier, _activeToken)
	EndIf
	CompleteTransition(UpdateSeconds)
EndEvent

Bool Function ContinueApplying()
	If _running && !_finishRequested && IsActiveInstance(4) && StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") == 0
		Return true
	EndIf
	FinishForm()
	Return false
EndFunction

Event OnUpdate()
	If !_running
		Return
	EndIf
	If !IsActiveInstance(4)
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


	If cfl_RabbitformUseSeconds
		Float useDelta = ElapsedUseSeconds()
		cfl_BodymorphRuntime.Tick(PlayerRef, 4, _activeToken, _lastElapsed, useDelta)
		cfl_RabbitformUseSeconds.SetValue(cfl_RabbitformUseSeconds.GetValue() + useDelta)
		CheckProgression(PlayerRef)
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
	If IsActiveInstance(4)
		cfl_BodymorphRuntime.Feedback(PlayerRef, 4, true)
		If _usesJournal
			If _entered
				cfl_BodymorphRuntime.BlendPreset(PlayerRef, 4, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, true)
			EndIf
			cfl_BodymorphRuntime.Ledger().CleanupVisuals(_activeToken)
		Else
		RestoreMorphs(PlayerRef)
		RestoreHairColor(PlayerRef)
		RemoveCosmetics(PlayerRef)
		EndIf
	EndIf
	cfl_BodymorphRuntime.CloseSession(PlayerRef, 4, _activeToken, _usesJournal, PracticeCast)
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
	If cfl_RabbitformHairColor && cfl_BodymorphRuntime.Enabled(4, "Hair")
		If _usesJournal
			StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HairChanged", 1)
		EndIf
		PO3_SKSEFunctions.SetHairColor(akActor, cfl_BodymorphRuntime.FormHair(4, cfl_RabbitformHairColor))
	EndIf
EndFunction

Function RestoreHairColor(Actor akActor)
	If _previousHairColor
		PO3_SKSEFunctions.SetHairColor(akActor, _previousHairColor)
	EndIf
EndFunction

Function ApplyRabbitMorphs(Actor akActor)
	cfl_BodymorphRuntime.ApplyPreset(akActor, 4, _tier, MorphScale(), MorphKey, VisibleMorphKey)
EndFunction

Function RestoreMorphs(Actor akActor)
	NiOverride.ClearBodyMorphKeys(akActor, MorphKey)
	NiOverride.ClearBodyMorphKeys(akActor, VisibleMorphKey)
	RefreshAppearance(akActor)
EndFunction

Function SetMorph(Actor akActor, String asMorph, Float afValue)
	NiOverride.SetBodyMorph(akActor, asMorph, MorphKey, PapyrusUtil.ClampFloat(afValue, -2.0, 3.0))
EndFunction

Function SetDirectMorph(Actor akActor, String asMorph, Float afBaseValue, Float afDelta)
	NiOverride.SetBodyMorph(akActor, asMorph, VisibleMorphKey, PapyrusUtil.ClampFloat(afDelta * 1.75, -2.0, 3.0))
EndFunction

Function RestoreDirectMorph(Actor akActor, String asMorph, Float afValue)
	NiOverride.ClearBodyMorph(akActor, asMorph, VisibleMorphKey)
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
	Int newTier = cfl_BodymorphRuntime.GateTier(4, TierForUseSeconds(cfl_RabbitformUseSeconds.GetValue()))
	If !_running || _finishRequested || !IsActiveInstance(4) || newTier <= _tier
		Return
	EndIf

	_tier = newTier
	cfl_RabbitformMarkTier.SetValue(newTier)
	If _usesJournal
		cfl_BodymorphPowers.EquipPower(akActor, 4, newTier, _activeToken)
	EndIf
	If newTier >= 3
		cfl_BodymorphOptions.Research(akActor)
	EndIf
	If newTier == 3 && cfl_BodymorphJourney.Gates()
		Debug.Notification("Mastery challenge: " + cfl_BodymorphJourney.Trial(4))
	ElseIf newTier == 4
		Debug.Notification("Mastered: " + cfl_BodymorphJourney.Perk(4))
	EndIf
	cfl_BodymorphSGO.Apply(akActor, 4, _tier, _activeToken)
	ApplyActorValueChanges(akActor)
	ApplyRabbitMorphs(akActor)
	If _usesJournal
		cfl_BodymorphRuntime.Ledger().ApplyVieraEars(akActor, _activeToken)
	EndIf
	ApplyProgressTattoo(akActor)
	ApplyCosmetics(akActor)
	Game.AdvanceSkill("Alteration", 35.0 + (newTier * 20.0))
	Debug.Notification("Rabbitform deepens to tier " + newTier + ".")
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

Function ApplyProgressTattoo(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(4, "Tattoos")
		Return
	EndIf
	If _tier < 1
		Return
	EndIf

	Float alpha = PapyrusUtil.ClampFloat(0.35 + (_tier * 0.15), 0.35, 0.95)
	SlaveTats.simple_remove_tattoo(akActor, "Rabbitform", "Rabbitform Moon Mark", false, true)
	SlaveTats.simple_add_tattoo(akActor, "Rabbitform", "Rabbitform Moon Mark", 0xFFE8E2F6, false, true, cfl_BodymorphRuntime.Opacity(4, alpha, false))
EndFunction

Function ApplyCosmetics(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(4, "Tattoos")
		Return
	EndIf
	RemoveCosmetics(akActor, false)
	SlaveTats.simple_add_tattoo(akActor, "Rabbitform Cosmetics", "Rabbit Hip Mark", 0xFFE8E2F6, false, true, cfl_BodymorphRuntime.Opacity(4, 0.45, false))
	If _tier >= 2
		SlaveTats.simple_add_tattoo(akActor, "Rabbitform Cosmetics", "Rabbit Leap Mark", 0xFFFFFFFF, false, true, cfl_BodymorphRuntime.Opacity(4, 0.40, false))
	EndIf
	SlaveTats.synchronize_tattoos(akActor, true)
EndFunction

Function RemoveCosmetics(Actor akActor, Bool abSynchronize = true)
	SlaveTats.simple_remove_tattoo(akActor, "Rabbitform Cosmetics", "Rabbit Hip Mark", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Rabbitform Cosmetics", "Rabbit Leap Mark", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(akActor, true)
	EndIf
EndFunction

Function ApplyActorValueChanges(Actor akActor)
	; po3 Tweaks reads this per-actor value. Preserve perk and boot bonuses.
	If _usesJournal && !PracticeCast && cfl_BodymorphRuntime.Enabled(4, "Technique")
		cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "JumpingBonus", 15.0 + 5.0 * _tier, 0.0, true)
	EndIf

	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "SpeedMult", (30.0 + (_tier * 7.0)), _speedMod, _usesJournal)
	_speedMod = 30.0 + (_tier * 7.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Stamina", (25.0 + (_tier * 10.0)), _staminaMod, _usesJournal)
	_staminaMod = 25.0 + (_tier * 10.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "StaminaRateMult", (55.0 + (_tier * 15.0)), _staminaRateMod, _usesJournal)
	_staminaRateMod = 55.0 + (_tier * 15.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Health", (-35.0 - (_tier * 12.0)), _healthMod, _usesJournal)
	_healthMod = -35.0 - (_tier * 12.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "CarryWeight", (-35.0 - (_tier * 10.0)), _carryWeightMod, _usesJournal)
	_carryWeightMod = -35.0 - (_tier * 10.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MagickaRateMult", (-5.0 - (_tier * 2.0)), _magickaRateMod, _usesJournal)
	_magickaRateMod = -5.0 - (_tier * 2.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Sneak", (15.0 + (_tier * 5.0) + cfl_BodymorphJourney.Bonus(_tier, 20.0)), _sneakMod, _usesJournal)
	_sneakMod = 15.0 + (_tier * 5.0) + cfl_BodymorphJourney.Bonus(_tier, 20.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "DamageResist", (-25.0 - (_tier * 8.0)), _damageResistMod, _usesJournal)
	_damageResistMod = -25.0 - (_tier * 8.0)
	cfl_BodymorphDescriptions.Refresh(4, _tier, _activeToken)
EndFunction

Function RestoreActorValueChanges(Actor akActor)
	If _usesJournal
		cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "JumpingBonus", 0.0, true)
	EndIf
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "SpeedMult", _speedMod, _usesJournal)
	_speedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Stamina", _staminaMod, _usesJournal)
	_staminaMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "StaminaRateMult", _staminaRateMod, _usesJournal)
	_staminaRateMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Health", _healthMod, _usesJournal)
	_healthMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "CarryWeight", _carryWeightMod, _usesJournal)
	_carryWeightMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MagickaRateMult", _magickaRateMod, _usesJournal)
	_magickaRateMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Sneak", _sneakMod, _usesJournal)
	_sneakMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "DamageResist", _damageResistMod, _usesJournal)
	_damageResistMod = 0.0
EndFunction

Function DetectFertilityMode()
	; Legacy entry point retained. Active integration is the SGO adapter.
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
