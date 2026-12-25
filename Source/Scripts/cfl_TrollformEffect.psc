Scriptname cfl_TrollformEffect extends ActiveMagicEffect

Import NiOverride

GlobalVariable Property cfl_TrollformMarkTier Auto
GlobalVariable Property cfl_BodymorphActiveForm Auto
GlobalVariable Property cfl_TrollformUseSeconds Auto
GlobalVariable Property cfl_BodymorphMorphScale Auto
GlobalVariable Property cfl_BodymorphProgressionScale Auto
Spell Property cfl_SpellTrollform Auto
ColorForm Property cfl_TrollformHairColor Auto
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
Int _regenSuppressionUpdates = 0
Bool _regenSuppressed = false
Bool _pendingFire = false
Float _fireUntilElapsed = 0.0

Float _breasts
Float _butt
Float _hips
Float _thighs
Float _waist
Float _arms
Float _belly
Float _calves
Float _muscleArms
Float _muscleLegs
Float _muscleAbs
Float _previousScale = 1.0
ColorForm _previousHairColor

Float _healthMod
Float _healRateMod
Float _blockReadyAt = 0.0
Float _meleeDamageMod
Float _unarmedMod
Float _twoHandedMod
Float _staminaMod
Float _carryWeightMod
Float _damageResistMod
Float _speedMod
Float _weaponSpeedMod
Float _leftWeaponSpeedMod
Float _magickaMod
Float _magickaRateMod
Float _fireResistMod
Float _sneakMod
Float _lockpickMod
Float _pickpocketMod
Float _speechMod
Float _marksmanMod

Event OnEffectStart(Actor akTarget, Actor akCaster)
	If akTarget != PlayerRef
		Dispel()
		Return
	EndIf

	If !cfl_BodymorphRuntime.Enabled(5, "Enabled")
		Debug.Notification("Trollform is disabled in its settings.")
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
		If activeForm == 5 && !PracticeCast
			If !cfl_BodymorphRuntime.Enabled(5, "Summary") || cfl_BodymorphPowers.Practice(PlayerRef)
				Debug.Notification("Trollform fades.")
			EndIf
			PlayerRef.DispelSpell(cfl_SpellTrollform)
			PlayerRef.DispelSpell(cfl_BodymorphPowers.LocalSpell(0xA60 + 5))
			Return
		EndIf
		Debug.Notification("Another bodymorph alteration is already active.")
		Dispel()
		Return
	EndIf

	If !PracticeCast && cfl_BodymorphJourney.RestLeft() > 0.0
		Debug.Notification("Trollform needs " + Math.Ceiling(cfl_BodymorphJourney.RestLeft()) + " more game minutes to recover.")
		Dispel()
		Return
	EndIf
	_transitioning = true
	_running = true
	_ownsForm = true
	_startupRefreshes = 0
	_lastElapsed = GetTimeElapsed()
	_elapsedClockReady = true
	If !BeginActiveForm(5)
		_running = false
		_ownsForm = false
		_transitioning = false
		Dispel()
		Return
	EndIf
	If PracticeCast
		_tier = 4
		Debug.Notification("30-second Trollform rehearsal. Try " + cfl_BodymorphPowers.Title(5) + " in Powers.")
	Else
		_tier = PapyrusUtil.ClampInt(cfl_TrollformMarkTier.GetValueInt(), 0, 4)
		Debug.Notification(cfl_BodymorphDescriptions.CastMessage(5, _tier))
	EndIf

	If !PracticeCast && _usesJournal
		cfl_BodymorphRuntime.Ledger().BlockTrollSpells(PlayerRef, _activeToken, true)
	EndIf
	SaveMorphs(PlayerRef)
	SaveHairColor(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	SaveScale(PlayerRef)
	EnsureMCMQuestStarted()
	ApplyTrollScale(PlayerRef)
	cfl_BodymorphRuntime.Feedback(PlayerRef, 5)
	cfl_BodymorphRuntime.BlendPreset(PlayerRef, 5, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, false)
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
		cfl_BodymorphRuntime.Ready(PlayerRef, 5, _tier, _activeToken)
	EndIf
	CompleteTransition(UpdateSeconds)
EndEvent

Bool Function ContinueApplying()
	If _running && !_finishRequested && IsActiveInstance(5) && StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") == 0
		Return true
	EndIf
	FinishForm()
	Return false
EndFunction

Event OnUpdate()
	If !_running
		Return
	EndIf
	If !IsActiveInstance(5)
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

	If cfl_TrollformUseSeconds
		Float useDelta = ElapsedUseSeconds()
		cfl_BodymorphRuntime.Tick(PlayerRef, 5, _activeToken, _lastElapsed, useDelta)
		cfl_TrollformUseSeconds.SetValue(cfl_TrollformUseSeconds.GetValue() + useDelta)
		CheckProgression(PlayerRef)
		UpdateCombatRate(PlayerRef)
	EndIf

	CompleteTransition(UpdateSeconds)
EndEvent

Event OnHit(ObjectReference akAggressor, Form akSource, Projectile akProjectile, Bool abPowerAttack, Bool abSneakAttack, Bool abBashAttack, Bool abHitBlocked)
	If !_running
		Return
	EndIf
	If !IsActiveInstance(5)
		Return
	EndIf

	If IsFireSource(akSource)
		QueueFireSuppression()
	ElseIf abHitBlocked && !akProjectile && !abBashAttack && !PracticeCast && !_finishRequested
		Brace(akAggressor as Actor, akSource as Weapon)
	EndIf
EndEvent

Function Brace(Actor attacker, Weapon sourceWeapon)
	If !sourceWeapon || !attacker || attacker == PlayerRef || !attacker.IsHostileToActor(PlayerRef)
		Return
	EndIf
	Int kind = sourceWeapon.GetWeaponType()
	If kind < 0 || kind > 6 || !cfl_BodymorphRuntime.Enabled(5, "Technique")
		Return
	EndIf
	Float now = GetTimeElapsed()
	If now < _blockReadyAt || now < _fireUntilElapsed || !_running || _finishRequested
		Return
	EndIf
	_blockReadyAt = now + 10.0
	PlayerRef.RestoreActorValue("Stamina", (10.0 + _tier * 2.5) * cfl_BodymorphRuntime.CastFactor(PlayerRef))
EndFunction

Event OnMagicEffectApply(ObjectReference akCaster, MagicEffect akEffect)
	If _running && IsActiveInstance(5) && akEffect
		If akEffect.HasKeywordString("MagicDamageFire")
			QueueFireSuppression()
		EndIf
	EndIf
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
	; A hit received during startup/tier-up is applied before releasing the
	; transition; an idle hit takes this same path immediately.
	If !_finishRequested && _running
		UpdateRegenSuppression(PlayerRef)
		If _regenSuppressed && !_finishRequested
			; Wake at the remaining fire deadline rather than rounding a ten
			; second suppression up to the next five-second poll.
			afDelay = PapyrusUtil.ClampFloat(_fireUntilElapsed - GetTimeElapsed(), 0.1, afDelay)
		EndIf
	EndIf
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
	If IsActiveInstance(5)
		If !PracticeCast && _entered && StorageUtil.GetIntValue(PlayerRef, "Bodymorph.TrollRest", 1) == 1
			StorageUtil.SetFloatValue(PlayerRef, "Bodymorph.RestUntil", Utility.GetCurrentGameTime() + cfl_BodymorphOptions.Number("trollrecoveryminutes", 60.0, 5.0, 60.0) / 1440.0)
		EndIf
		cfl_BodymorphRuntime.Feedback(PlayerRef, 5, true)
		If _usesJournal
			If _entered
				cfl_BodymorphRuntime.BlendPreset(PlayerRef, 5, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, true)
			EndIf
			cfl_BodymorphRuntime.Ledger().CleanupVisuals(_activeToken)
		Else
		RestoreMorphs(PlayerRef)
		RestoreHairColor(PlayerRef)
		RestoreScale(PlayerRef)
		RemoveCosmetics(PlayerRef)
		EndIf
	EndIf
	cfl_BodymorphRuntime.CloseSession(PlayerRef, 5, _activeToken, _usesJournal, PracticeCast)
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

Function SaveScale(Actor akActor)
	_previousScale = akActor.GetScale()
	If _previousScale <= 0.0
		_previousScale = 1.0
	EndIf
EndFunction

Function ApplyHairColor(Actor akActor)
	If cfl_TrollformHairColor && cfl_BodymorphRuntime.Enabled(5, "Hair")
		If _usesJournal
			StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HairChanged", 1)
		EndIf
		PO3_SKSEFunctions.SetHairColor(akActor, cfl_BodymorphRuntime.FormHair(5, cfl_TrollformHairColor))
	EndIf
EndFunction

Function RestoreHairColor(Actor akActor)
	If _previousHairColor
		PO3_SKSEFunctions.SetHairColor(akActor, _previousHairColor)
	EndIf
EndFunction

Function ApplyTrollScale(Actor akActor)
	Float scaleBoost = 1.22 + (_tier * 0.045)
	If _usesJournal
		StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.ScaleChanged", 1)
	EndIf
	akActor.SetScale(PapyrusUtil.ClampFloat(_previousScale * scaleBoost, 0.75, 1.45))
EndFunction

Function RestoreScale(Actor akActor)
	akActor.SetScale(_previousScale)
EndFunction

Function ApplyTrollMorphs(Actor akActor)
	cfl_BodymorphRuntime.ApplyPreset(akActor, 5, _tier, MorphScale(), MorphKey, VisibleMorphKey)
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
	Int newTier = cfl_BodymorphRuntime.GateTier(5, TierForUseSeconds(cfl_TrollformUseSeconds.GetValue()))
	If !_running || _finishRequested || !IsActiveInstance(5) || newTier <= _tier
		Return
	EndIf

	_tier = newTier
	cfl_TrollformMarkTier.SetValue(newTier)
	If _usesJournal
		cfl_BodymorphPowers.EquipPower(akActor, 5, newTier, _activeToken)
		cfl_BodymorphRuntime.Ledger().PromoteLook(akActor, 5, _activeToken, newTier)
	EndIf
	If newTier >= 3
		cfl_BodymorphOptions.Research(akActor)
	EndIf
	If newTier == 3 && cfl_BodymorphJourney.Gates()
		Debug.Notification("Mastery challenge: " + cfl_BodymorphJourney.Trial(5))
	ElseIf newTier == 4
		Debug.Notification("Mastered: " + cfl_BodymorphJourney.Perk(5))
	EndIf
	ApplyActorValueChanges(akActor)
	ApplyTrollScale(akActor)
	ApplyTrollMorphs(akActor)
	ApplyProgressTattoo(akActor)
	ApplyCosmetics(akActor)
	EnforceRestrictions(akActor)
	Game.AdvanceSkill("Alteration", 35.0 + (newTier * 20.0))
	Debug.Notification("Trollform deepens to tier " + newTier + ".")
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
	If !cfl_BodymorphRuntime.Enabled(5, "Tattoos")
		Return
	EndIf
	If _tier < 1
		Return
	EndIf

	Float alpha = PapyrusUtil.ClampFloat(0.35 + (_tier * 0.15), 0.35, 0.95)
	SlaveTats.simple_remove_tattoo(akActor, "Trollform", "Trollform Grayhide Brand", false, true)
	SlaveTats.simple_add_tattoo(akActor, "Trollform", "Trollform Grayhide Brand", 0xFF8A8F88, false, true, cfl_BodymorphRuntime.Opacity(5, alpha, false))
EndFunction

Function ApplyCosmetics(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(5, "Tattoos")
		Return
	EndIf
	RemoveCosmetics(akActor, false)
	SlaveTats.simple_add_tattoo(akActor, "Trollform Cosmetics", "Troll Grayhide Patches", 0xFF7B817A, false, true, cfl_BodymorphRuntime.Opacity(5, 0.50, false))
	If _tier >= 2
		SlaveTats.simple_add_tattoo(akActor, "Trollform Cosmetics", "Troll Stone Scars", 0xFFB8B9B0, false, true, cfl_BodymorphRuntime.Opacity(5, 0.45, false))
	EndIf
	SlaveTats.synchronize_tattoos(akActor, true)
EndFunction

Function RemoveCosmetics(Actor akActor, Bool abSynchronize = true)
	SlaveTats.simple_remove_tattoo(akActor, "Trollform Cosmetics", "Troll Grayhide Patches", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Trollform Cosmetics", "Troll Stone Scars", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(akActor, true)
	EndIf
EndFunction

Function ApplyActorValueChanges(Actor akActor)

	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Health", (250.0 + (_tier * 35.0)), _healthMod, _usesJournal)
	_healthMod = 250.0 + (_tier * 35.0)
	UpdateCombatRate(akActor)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MeleeDamage", (40.0 + (_tier * 5.0)), _meleeDamageMod, _usesJournal)
	_meleeDamageMod = 40.0 + (_tier * 5.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "UnarmedDamage", (20.0 + (_tier * 5.0)), _unarmedMod, _usesJournal)
	_unarmedMod = 20.0 + (_tier * 5.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "TwoHanded", (15.0 + (_tier * 5.0)), _twoHandedMod, _usesJournal)
	_twoHandedMod = 15.0 + (_tier * 5.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Stamina", (60.0 + (_tier * 15.0)), _staminaMod, _usesJournal)
	_staminaMod = 60.0 + (_tier * 15.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "CarryWeight", (100.0 + (_tier * 15.0)), _carryWeightMod, _usesJournal)
	_carryWeightMod = 100.0 + (_tier * 15.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "DamageResist", (40.0 + (_tier * 10.0) + cfl_BodymorphJourney.Bonus(_tier, 50.0)), _damageResistMod, _usesJournal)
	_damageResistMod = 40.0 + (_tier * 10.0) + cfl_BodymorphJourney.Bonus(_tier, 50.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "SpeedMult", (-20.0 - (_tier * 1.0)), _speedMod, _usesJournal)
	_speedMod = -20.0 - (_tier * 1.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "WeaponSpeedMult", (-0.15), _weaponSpeedMod, _usesJournal)
	_weaponSpeedMod = -0.15
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "LeftWeaponSpeedMult", (-0.15), _leftWeaponSpeedMod, _usesJournal)
	_leftWeaponSpeedMod = -0.15
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Magicka", (-100.0 - (_tier * 10.0)), _magickaMod, _usesJournal)
	_magickaMod = -100.0 - (_tier * 10.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MagickaRateMult", (-80.0), _magickaRateMod, _usesJournal)
	_magickaRateMod = -80.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "FireResist", (-100.0), _fireResistMod, _usesJournal)
	_fireResistMod = -100.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Sneak", (-90.0), _sneakMod, _usesJournal)
	_sneakMod = -90.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Lockpicking", (-40.0), _lockpickMod, _usesJournal)
	_lockpickMod = -40.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Pickpocket", (-40.0), _pickpocketMod, _usesJournal)
	_pickpocketMod = -40.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Speechcraft", (-30.0), _speechMod, _usesJournal)
	_speechMod = -30.0
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Marksman", (-50.0), _marksmanMod, _usesJournal)
	_marksmanMod = -50.0
	cfl_BodymorphDescriptions.Refresh(5, _tier, _activeToken)
EndFunction

Function RestoreActorValueChanges(Actor akActor)
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Health", _healthMod, _usesJournal)
	_healthMod = 0.0
	If !_regenSuppressed
		cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "HealRate", _healRateMod, _usesJournal)
	EndIf
	_healRateMod = 0.0
	_regenSuppressed = false
	_regenSuppressionUpdates = 0
	_pendingFire = false
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MeleeDamage", _meleeDamageMod, _usesJournal)
	_meleeDamageMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "UnarmedDamage", _unarmedMod, _usesJournal)
	_unarmedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "TwoHanded", _twoHandedMod, _usesJournal)
	_twoHandedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Stamina", _staminaMod, _usesJournal)
	_staminaMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "CarryWeight", _carryWeightMod, _usesJournal)
	_carryWeightMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "DamageResist", _damageResistMod, _usesJournal)
	_damageResistMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "SpeedMult", _speedMod, _usesJournal)
	_speedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "WeaponSpeedMult", _weaponSpeedMod, _usesJournal)
	_weaponSpeedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "LeftWeaponSpeedMult", _leftWeaponSpeedMod, _usesJournal)
	_leftWeaponSpeedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Magicka", _magickaMod, _usesJournal)
	_magickaMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MagickaRateMult", _magickaRateMod, _usesJournal)
	_magickaRateMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "FireResist", _fireResistMod, _usesJournal)
	_fireResistMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Sneak", _sneakMod, _usesJournal)
	_sneakMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Lockpicking", _lockpickMod, _usesJournal)
	_lockpickMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Pickpocket", _pickpocketMod, _usesJournal)
	_pickpocketMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Speechcraft", _speechMod, _usesJournal)
	_speechMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Marksman", _marksmanMod, _usesJournal)
	_marksmanMod = 0.0
EndFunction

Function QueueFireSuppression()
	If !_running || _finishRequested
		Return
	EndIf
	_fireUntilElapsed = GetTimeElapsed() + 10.0
	_pendingFire = true
	If _transitioning
		Return
	EndIf
	_transitioning = true
	UpdateRegenSuppression(PlayerRef)
	_transitioning = false
	; Keep the existing polling timer. Repeated flame hits must not keep
	; postponing progression updates or create additional update registrations.
	If _finishRequested || !_running
		FinishForm()
	EndIf
EndFunction

Function UpdateCombatRate(Actor akActor)
	Float rate = 3.0 + (_tier * 0.5)
	If akActor.IsInCombat()
		rate = 1.0 + (_tier * 0.25)
	EndIf
	If rate != _healRateMod
		If !_regenSuppressed
			cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "HealRate", rate, _healRateMod, _usesJournal)
		EndIf
		_healRateMod = rate
		cfl_BodymorphDescriptions.Refresh(5, _tier, _activeToken)
	EndIf
EndFunction

Function SuppressRegeneration(Actor akActor)
	If _regenSuppressed
		Return
	EndIf

	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "HealRate", 0.0, _healRateMod, _usesJournal)
	_regenSuppressed = true
	cfl_BodymorphDescriptions.Refresh(5, _tier, _activeToken)
	Debug.Notification("Fire sears away your troll regeneration.")
EndFunction

Function UpdateRegenSuppression(Actor akActor)
	If _pendingFire
		_pendingFire = false
		; A very late startup callback should not apply an already-expired hit.
		If GetTimeElapsed() < _fireUntilElapsed
			SuppressRegeneration(akActor)
		EndIf
	EndIf
	If !_regenSuppressed
		Return
	EndIf

	; Migrate an already-suppressed effect from the old update-count timer.
	If _fireUntilElapsed <= 0.0
		_fireUntilElapsed = GetTimeElapsed() + 10.0
	EndIf
	If GetTimeElapsed() < _fireUntilElapsed
		Return
	EndIf

	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "HealRate", _healRateMod, 0.0, _usesJournal)
	_regenSuppressed = false
	cfl_BodymorphDescriptions.Refresh(5, _tier, _activeToken)
	_fireUntilElapsed = 0.0
EndFunction

Bool Function IsFireSource(Form akSource)
	If !akSource
		Return false
	EndIf

	If akSource.HasKeywordString("MagicDamageFire")
		Return true
	EndIf
	Spell sourceSpell = akSource as Spell
	If sourceSpell
		Int i = 0
		While i < sourceSpell.GetNumEffects()
			MagicEffect effect = sourceSpell.GetNthEffectMagicEffect(i)
			If effect && effect.HasKeywordString("MagicDamageFire")
				Return true
			EndIf
			i += 1
		EndWhile
	EndIf
	Return false
EndFunction

Function EnforceRestrictions(Actor akActor)
	If _usesJournal && !PracticeCast
		cfl_BodymorphRuntime.Ledger().BlockTrollSpells(akActor, _activeToken)
	EndIf
	If !cfl_BodymorphRuntime.Enabled(5, "Restrictions")
		Return
	EndIf
	If _tier >= 1
		SafeUnequipSlot(akActor, 33)
	EndIf

	If _tier >= 3
		SafeUnequipSlot(akActor, 37)
	EndIf
EndFunction

Function SafeUnequipSlot(Actor akActor, Int aiSlot)
	Armor wornArmor = akActor.GetWornForm(Armor.GetMaskForSlot(aiSlot)) as Armor
	If !wornArmor
		Return
	EndIf
	If IsLockedArmor(wornArmor)
		Return
	EndIf
	cfl_BodymorphJourney.Remember(akActor, wornArmor, _activeToken)
	akActor.UnequipItem(wornArmor, false, true)
EndFunction

Bool Function IsLockedArmor(Armor akArmor)
	Return akArmor.HasKeywordString("zad_Lockable") || akArmor.HasKeywordString("zad_DeviousDevice") || akArmor.HasKeywordString("zad_InventoryDevice")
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
