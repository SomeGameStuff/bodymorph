Scriptname cfl_DollformEffect extends ActiveMagicEffect

Import NiOverride

GlobalVariable Property cfl_DollformMarkTier Auto
GlobalVariable Property cfl_BodymorphActiveForm Auto
GlobalVariable Property cfl_DollformUseSeconds Auto
GlobalVariable Property cfl_BodymorphMorphScale Auto
GlobalVariable Property cfl_BodymorphProgressionScale Auto
Spell Property cfl_SpellDollform Auto
Spell Property cfl_DollformEnemyDistractSpell Auto
ColorForm Property cfl_DollformHairColor Auto
Actor Property PlayerRef Auto
Bool Property PracticeCast = false Auto

Float Property UpdateSeconds = 6.0 Auto
Float Property AuraRadius = 1400.0 Auto
Float Property CooldownSeconds = 45.0 Auto
Int Property MaxActorsPerPulse = 3 Auto
Int Property SampleAttempts = 8 Auto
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
Bool _linesRetired = false
; Finish can arrive while a latent appearance operation is in progress.
Bool _transitioning = false
Bool _finishRequested = false
Bool _finished = false
Bool _elapsedClockReady = false
Float _lastElapsed = 0.0
Int _activeToken = 0
Int _tier = 0
Int _startupRefreshes = 0
Actor[] _cooldownActors
Float[] _cooldownTimes

Float _breasts
Float _butt
Float _hips
Float _thighs
Float _waist
Float _arms
Float _abs
Float _muscleArms
Float _muscleLegs
Float _nippleSize
Float _areolaSize
ColorForm _previousHairColor

Float _armorMod
Float _speechMod
Float _speedMod
Float _magickaRateMod
Float _attackDamageMod
Float _startedAt

Event OnEffectStart(Actor akTarget, Actor akCaster)
	If akTarget != PlayerRef
		Dispel()
		Return
	EndIf

	If !cfl_BodymorphRuntime.Enabled(1, "Enabled")
		Debug.Notification("Dollform is disabled in its settings.")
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
		If activeForm == 1 && !PracticeCast
			If !cfl_BodymorphRuntime.Enabled(1, "Summary") || cfl_BodymorphPowers.Practice(PlayerRef)
				Debug.Notification("Dollform fades.")
			EndIf
			PlayerRef.DispelSpell(cfl_SpellDollform)
			PlayerRef.DispelSpell(cfl_BodymorphPowers.LocalSpell(0xA60 + 1))
			Return
		EndIf
		Debug.Notification("Another bodymorph alteration is already active.")
		Dispel()
		Return
	EndIf

	_transitioning = true
	_running = true
	_ownsForm = true
	_startedAt = Utility.GetCurrentRealTime()
	_startupRefreshes = 0
	_lastElapsed = GetTimeElapsed()
	_elapsedClockReady = true
	If !BeginActiveForm(1)
		_running = false
		_ownsForm = false
		_transitioning = false
		Dispel()
		Return
	EndIf
	If PracticeCast
		_tier = 4
		Debug.Notification("30-second Dollform rehearsal. Try " + cfl_BodymorphPowers.Title(1) + " in Powers.")
	Else
		_tier = PapyrusUtil.ClampInt(cfl_DollformMarkTier.GetValueInt(), 0, 4)
		Debug.Notification(cfl_BodymorphDescriptions.CastMessage(1, _tier))
	EndIf
	_cooldownActors = New Actor[32]
	_cooldownTimes = New Float[32]

	EnsureMCMQuestStarted()
	SaveMorphs(PlayerRef)
	SaveHairColor(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	cfl_BodymorphRuntime.Feedback(PlayerRef, 1)
	cfl_BodymorphRuntime.BlendPreset(PlayerRef, 1, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, false)
	If !ContinueApplying()
		Return
	EndIf
	_entered = true
	ApplyHairColor(PlayerRef)
	ApplyActorValueChanges(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	ApplyCosmetics(PlayerRef)
	If !PracticeCast
		EnforceClothingRules(PlayerRef)
	EndIf

	If !_finishRequested && _running
		cfl_BodymorphRuntime.Ready(PlayerRef, 1, _tier, _activeToken)
	EndIf
	CompleteTransition(UpdateSeconds)
EndEvent

Bool Function ContinueApplying()
	If _running && !_finishRequested && IsActiveInstance(1) && StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") == 0
		Return true
	EndIf
	FinishForm()
	Return false
EndFunction

Event OnUpdate()
	If !_running
		Return
	EndIf
	If !IsActiveInstance(1)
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
	; Existing saves can resume inside a cast without running OnEffectStart.
	If !_linesRetired
		RetireLines(PlayerRef, true)
	EndIf
	If PracticeCast
		cfl_BodymorphRuntime.Ledger().Sample(_activeToken, GetTimeElapsed())
		CompleteTransition(UpdateSeconds)
		Return
	EndIf

	If !PracticeCast
		EnforceClothingRules(PlayerRef)
	EndIf

	If cfl_DollformUseSeconds
		Float useDelta = ElapsedUseSeconds()
		cfl_BodymorphRuntime.Tick(PlayerRef, 1, _activeToken, _lastElapsed, useDelta)
		cfl_DollformUseSeconds.SetValue(cfl_DollformUseSeconds.GetValue() + useDelta)
		CheckProgression(PlayerRef)
	EndIf

	PulseAura()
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
	If IsActiveInstance(1)
		cfl_BodymorphRuntime.Feedback(PlayerRef, 1, true)
		If _usesJournal
			If _entered
				cfl_BodymorphRuntime.BlendPreset(PlayerRef, 1, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, true)
			EndIf
			cfl_BodymorphRuntime.Ledger().CleanupVisuals(_activeToken)
		Else
		RestoreMorphs(PlayerRef)
		RestoreHairColor(PlayerRef)
		RemoveCosmetics(PlayerRef)
		EndIf
	EndIf
	cfl_BodymorphRuntime.CloseSession(PlayerRef, 1, _activeToken, _usesJournal, PracticeCast)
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
	If cfl_DollformHairColor && cfl_BodymorphRuntime.Enabled(1, "Hair")
		If _usesJournal
			StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HairChanged", 1)
		EndIf
		PO3_SKSEFunctions.SetHairColor(akActor, cfl_BodymorphRuntime.FormHair(1, cfl_DollformHairColor))
	EndIf
EndFunction

Function RestoreHairColor(Actor akActor)
	If _previousHairColor
		PO3_SKSEFunctions.SetHairColor(akActor, _previousHairColor)
	EndIf
EndFunction

Function ApplyDollMorphs(Actor akActor)
	cfl_BodymorphRuntime.ApplyPreset(akActor, 1, _tier, MorphScale(), MorphKey, VisibleMorphKey)
EndFunction

Function RestoreMorphs(Actor akActor)
	NiOverride.ClearBodyMorphKeys(akActor, MorphKey)
	NiOverride.ClearBodyMorphKeys(akActor, VisibleMorphKey)
	RefreshAppearance(akActor)
EndFunction

Function ApplyDirectDollMorphs(Actor akActor, Float afScale)
	SetDirectMorph(akActor, "Breasts", _breasts, 1.00 * afScale)
	SetDirectMorph(akActor, "Butt", _butt, 0.75 * afScale)
	SetDirectMorph(akActor, "Hips", _hips, 0.55 * afScale)
	SetDirectMorph(akActor, "Thighs", _thighs, 0.45 * afScale)
	SetDirectMorph(akActor, "Waist", _waist, -0.45 * afScale)
	SetDirectMorph(akActor, "Arms", _arms, -0.25 * afScale)
	SetDirectMorph(akActor, "MuscleAbs", _abs, -0.45 * afScale)
	SetDirectMorph(akActor, "MuscleArms", _muscleArms, -0.35 * afScale)
	SetDirectMorph(akActor, "MuscleLegs", _muscleLegs, -0.25 * afScale)
	If _tier >= 1
		SetDirectMorph(akActor, "NippleSize", _nippleSize, 0.25 * afScale)
		SetDirectMorph(akActor, "AreolaSize", _areolaSize, 0.20 * afScale)
	EndIf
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
	Int newTier = cfl_BodymorphRuntime.GateTier(1, TierForUseSeconds(cfl_DollformUseSeconds.GetValue()))
	If !_running || _finishRequested || !IsActiveInstance(1) || newTier <= _tier
		Return
	EndIf

	_tier = newTier
	cfl_DollformMarkTier.SetValue(newTier)
	If _usesJournal
		cfl_BodymorphPowers.EquipPower(akActor, 1, newTier, _activeToken)
		cfl_BodymorphRuntime.Ledger().PromoteLook(akActor, 1, _activeToken, newTier)
	EndIf
	If newTier >= 3
		cfl_BodymorphOptions.Research(akActor)
	EndIf
	If newTier == 3 && cfl_BodymorphJourney.Gates()
		Debug.Notification("Mastery challenge: " + cfl_BodymorphJourney.Trial(1))
	ElseIf newTier == 4
		Debug.Notification("Mastered: " + cfl_BodymorphJourney.Perk(1))
	EndIf
	ApplyActorValueChanges(akActor)
	ApplyDollMorphs(akActor)
	ApplyCosmetics(akActor)
	EnforceClothingRules(akActor)
	Game.AdvanceSkill("Alteration", 35.0 + (newTier * 20.0))
	Debug.Notification("Dollform deepens to tier " + newTier + ".")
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

Function RetireLines(Actor akActor, Bool synchronize)
	If _linesRetired
		Return
	EndIf
	; The body-only texture crossed the neck seam. Keep its alias for old saves.
	SlaveTats.simple_remove_tattoo(akActor, "Dollform", "Dollform Attunement", false, true)
	If synchronize
		SlaveTats.synchronize_tattoos(akActor, true)
	EndIf
	_linesRetired = true
EndFunction

Function ApplyCosmetics(Actor akActor)
	Bool tattoos = cfl_BodymorphRuntime.Enabled(1, "Tattoos")
	RetireLines(akActor, !tattoos)
	If !tattoos
		Return
	EndIf
	; These are Dollform-owned SlaveTats aliases so removal does not target the user's normal makeup entries.
	RemoveCosmetics(akActor, false)
	SlaveTats.simple_add_tattoo(akActor, "Dollform Cosmetics", "Doll Hand Polish", cfl_BodymorphRuntime.Tint(1, "Nails", 0xFFFF66AA, 0xFFAF1836, 0xFF632455, 0xFF221B2A), false, true, cfl_BodymorphRuntime.Opacity(1, 0.60 + 0.08 * _tier, false))
	If cfl_BodymorphRuntime.Enabled(1, "Makeup")
		SlaveTats.simple_add_tattoo(akActor, "Dollform Cosmetics", "Doll Blush", cfl_BodymorphRuntime.Tint(1, "Lips", 0xFFED7489, 0xFFF18C72, 0xFFBD4767, 0xFFAD6894), false, true, cfl_BodymorphRuntime.Opacity(1, 0.20 + 0.05 * _tier, true))
		If _tier >= 2
			SlaveTats.simple_add_tattoo(akActor, "Dollform Cosmetics", "Doll Lip Tint", cfl_BodymorphRuntime.Tint(1, "Lips", 0xFFCB426C, 0xFFE17754, 0xFFA22037, 0xFF732858), false, true, cfl_BodymorphRuntime.Opacity(1, 0.25 + 0.08 * _tier, true))
		EndIf
	EndIf
	SlaveTats.simple_add_tattoo(akActor, "Dollform Cosmetics", "Doll Foot Polish", cfl_BodymorphRuntime.Tint(1, "Nails", 0xFFFF66AA, 0xFFAF1836, 0xFF632455, 0xFF221B2A), false, true, cfl_BodymorphRuntime.Opacity(1, 0.85, false))

	SlaveTats.synchronize_tattoos(akActor, true)
EndFunction

Function RemoveCosmetics(Actor akActor, Bool abSynchronize = true)
	; Cover legacy casts that finished before their first update.
	If abSynchronize
		SlaveTats.simple_remove_tattoo(akActor, "Dollform", "Dollform Attunement", false, true)
	EndIf
	SlaveTats.simple_remove_tattoo(akActor, "Dollform Cosmetics", "Doll Lip Tint", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Dollform Cosmetics", "Doll Blush", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Dollform Cosmetics", "Doll Hand Polish", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Dollform Cosmetics", "Doll Foot Polish", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Dollform Cosmetics", "Doll Mascara", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(akActor, true)
	EndIf
EndFunction

Function ApplyActorValueChanges(Actor akActor)

	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "DamageResist", (60.0 + (_tier * 12.0)), _armorMod, _usesJournal)
	_armorMod = 60.0 + (_tier * 12.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Speechcraft", (10.0 + (_tier * 3.0) + cfl_BodymorphJourney.Bonus(_tier, 15.0)), _speechMod, _usesJournal)
	_speechMod = 10.0 + (_tier * 3.0) + cfl_BodymorphJourney.Bonus(_tier, 15.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "SpeedMult", (-12.0 - (_tier * 3.0)), _speedMod, _usesJournal)
	_speedMod = -12.0 - (_tier * 3.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MagickaRateMult", (-15.0 - (_tier * 4.0)), _magickaRateMod, _usesJournal)
	_magickaRateMod = -15.0 - (_tier * 4.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MeleeDamage", (-10.0 - (_tier * 3.0)), _attackDamageMod, _usesJournal)
	_attackDamageMod = -10.0 - (_tier * 3.0)
	cfl_BodymorphDescriptions.Refresh(1, _tier, _activeToken)
EndFunction

Function RestoreActorValueChanges(Actor akActor)
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "DamageResist", _armorMod, _usesJournal)
	_armorMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Speechcraft", _speechMod, _usesJournal)
	_speechMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "SpeedMult", _speedMod, _usesJournal)
	_speedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MagickaRateMult", _magickaRateMod, _usesJournal)
	_magickaRateMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MeleeDamage", _attackDamageMod, _usesJournal)
	_attackDamageMod = 0.0
EndFunction

Function EnforceClothingRules(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(1, "Restrictions")
		Return
	EndIf
	If _tier >= 1
		SafeUnequipSlot(akActor, 32)
	EndIf

	If _tier >= 3
		SafeUnequipSlot(akActor, 30)
		SafeUnequipSlot(akActor, 31)
		SafeUnequipSlot(akActor, 33)
		SafeUnequipSlot(akActor, 37)
	EndIf
EndFunction

Function PulseAura()
	If !cfl_BodymorphRuntime.Enabled(1, "Aura")
		Return
	EndIf
	Int applied = 0
	Int attempts = 0

	While attempts < SampleAttempts && applied < MaxActorsPerPulse
		Actor candidate = Game.FindRandomActorFromRef(PlayerRef, AuraRadius)
		If IsValidAuraTarget(candidate)
			If !IsOnCooldown(candidate)
				ApplyAuraEffect(candidate)
				MarkCooldown(candidate)
				applied += 1
			EndIf
		EndIf
		attempts += 1
	EndWhile
EndFunction

Bool Function IsValidAuraTarget(Actor akActor)
	If !akActor
		Return false
	EndIf

	If akActor == PlayerRef || akActor.IsDead() || akActor.IsChild()
		Return false
	EndIf

	If !akActor.IsHostileToActor(PlayerRef) && akActor.GetCombatTarget() != PlayerRef
		Return false
	EndIf

	If !akActor.HasLOS(PlayerRef)
		Return false
	EndIf

	Return true
EndFunction

Function ApplyAuraEffect(Actor akActor)
	Int roll = Utility.RandomInt(1, 100)
	Int staggerChance = 20 + (_tier * 4)
	Int distractChance = 35 + (_tier * 5)

	If roll <= staggerChance
		PlayerRef.PushActorAway(akActor, 0.35)
		cfl_BodymorphRuntime.RecordActivity(1, 1.0)
	ElseIf roll <= staggerChance + distractChance
		If cfl_DollformEnemyDistractSpell
			cfl_DollformEnemyDistractSpell.Cast(PlayerRef, akActor)
			cfl_BodymorphRuntime.RecordActivity(1, 1.0)
		EndIf
	EndIf

	OArousedScript aroused = OArousedScript.GetOAroused()
	If aroused
		aroused.ModifyArousal(akActor, 2.0 + (_tier * 1.5))
	EndIf
EndFunction

Bool Function IsOnCooldown(Actor akActor)
	Float now = GetTimeElapsed()
	Int i = 0
	While i < _cooldownActors.Length
		If _cooldownActors[i] == akActor
			; Old saves stored application uptime, which resets on restarting Skyrim.
			If now < _cooldownTimes[i]
				Return false
			EndIf
			If now - _cooldownTimes[i] < CooldownSeconds
				Return true
			EndIf
			Return false
		EndIf
		i += 1
	EndWhile
	Return false
EndFunction

Function MarkCooldown(Actor akActor)
	Float now = GetTimeElapsed()
	Int emptyIndex = -1
	Int oldestIndex = 0
	Float oldestTime = now
	Int i = 0

	While i < _cooldownActors.Length
		If _cooldownActors[i] == akActor
			_cooldownTimes[i] = now
			Return
		EndIf

		If !_cooldownActors[i] && emptyIndex < 0
			emptyIndex = i
		EndIf

		If _cooldownTimes[i] < oldestTime
			oldestTime = _cooldownTimes[i]
			oldestIndex = i
		EndIf

		i += 1
	EndWhile

	If emptyIndex >= 0
		_cooldownActors[emptyIndex] = akActor
		_cooldownTimes[emptyIndex] = now
	Else
		_cooldownActors[oldestIndex] = akActor
		_cooldownTimes[oldestIndex] = now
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
