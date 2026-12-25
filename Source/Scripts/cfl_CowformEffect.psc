Scriptname cfl_CowformEffect extends ActiveMagicEffect

Import NiOverride

GlobalVariable Property cfl_CowformMarkTier Auto
GlobalVariable Property cfl_BodymorphActiveForm Auto
GlobalVariable Property cfl_CowformUseSeconds Auto
GlobalVariable Property cfl_BodymorphMorphScale Auto
GlobalVariable Property cfl_BodymorphProgressionScale Auto
Spell Property cfl_SpellCowform Auto
ColorForm Property cfl_CowformHairColor Auto
Actor Property PlayerRef Auto
Bool Property PracticeCast = false Auto

Float Property UpdateSeconds = 6.0 Auto
Int Property MilkPulseUpdates = 5 Auto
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
Int _milkPulseCounter = 0
Int _uniformPieces = 0
Int _startupRefreshes = 0

Float _breasts
Float _butt
Float _hips
Float _thighs
Float _waist
Float _arms
Float _belly
Float _nippleSize
Float _areolaSize
ColorForm _previousHairColor

Float _healthMod
Float _staminaMod
Float _carryWeightMod
Float _speedMod
Float _magickaRateMod
Float _startedAt

MilkQUEST _milkQuest
Armor _cowHorns
Bool _addedCowHorns = false
Bool _hornOwnershipRecorded = false
Bool _hornsWereEquipped = false
Bool _equippedCowHorns = false

Event OnEffectStart(Actor akTarget, Actor akCaster)
	Debug.Trace("[BodymorphAlterations][Cowform] Start target=" + akTarget + " caster=" + akCaster + " active=" + cfl_BodymorphActiveForm.GetValueInt())
	If akTarget != PlayerRef
		Debug.Trace("[BodymorphAlterations][Cowform] Rejected non-player target.")
		Dispel()
		Return
	EndIf

	If !cfl_BodymorphRuntime.Enabled(3, "Enabled")
		Debug.Notification("Cowform is disabled in its settings.")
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
		If activeForm == 3 && !PracticeCast
			Debug.Trace("[BodymorphAlterations][Cowform] Recast requests normal cleanup.")
			If !cfl_BodymorphRuntime.Enabled(3, "Summary") || cfl_BodymorphPowers.Practice(PlayerRef)
				Debug.Notification("Cowform fades.")
			EndIf
			PlayerRef.DispelSpell(cfl_SpellCowform)
			PlayerRef.DispelSpell(cfl_BodymorphPowers.LocalSpell(0xA60 + 3))
			Return
		EndIf
		Debug.Trace("[BodymorphAlterations][Cowform] Rejected because form " + activeForm + " owns the lock.")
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
	If !BeginActiveForm(3)
		_running = false
		_ownsForm = false
		_transitioning = false
		Dispel()
		Return
	EndIf
	If PracticeCast
		_tier = 4
		Debug.Notification("30-second Cowform rehearsal. Try " + cfl_BodymorphPowers.Title(3) + " in Powers.")
	Else
		_tier = PapyrusUtil.ClampInt(cfl_CowformMarkTier.GetValueInt(), 0, 4)
		Debug.Notification(cfl_BodymorphDescriptions.CastMessage(3, _tier))
	EndIf

	EnsureMCMQuestStarted()
	SaveMorphs(PlayerRef)
	SaveHairColor(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	cfl_BodymorphRuntime.Feedback(PlayerRef, 3)
	cfl_BodymorphRuntime.BlendPreset(PlayerRef, 3, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, false)
	If !ContinueApplying()
		Return
	EndIf
	_entered = true
	ApplyHairColor(PlayerRef)
	If !PracticeCast
		ApplyHorns(PlayerRef)
	EndIf
	If !PracticeCast
		cfl_BodymorphSGO.Apply(PlayerRef, 3, _tier, _activeToken)
	EndIf
	ApplyActorValueChanges(PlayerRef)
	If !ContinueApplying()
		Return
	EndIf
	If !PracticeCast
		ApplyProgressTattoo(PlayerRef)
	EndIf
	ApplyCosmetics(PlayerRef)
	If !PracticeCast
		SetupMilkMod(PlayerRef)
		If _usesJournal
			_speedMod = cfl_BodymorphJourney.Pace(PlayerRef, 3, _tier, _activeToken, _speedMod)
		EndIf
	EndIf
	If !PracticeCast
		EnforceRestrictions(PlayerRef)
	EndIf
	TraceMorphState("Applied")

	If !_finishRequested && _running
		cfl_BodymorphRuntime.Ready(PlayerRef, 3, _tier, _activeToken)
	EndIf
	CompleteTransition(UpdateSeconds)
EndEvent

Bool Function ContinueApplying()
	If _running && !_finishRequested && IsActiveInstance(3) && StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") == 0
		Return true
	EndIf
	FinishForm()
	Return false
EndFunction

Event OnUpdate()
	If !_running
		Return
	EndIf
	If !IsActiveInstance(3)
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

	If cfl_CowformUseSeconds
		Float useDelta = ElapsedUseSeconds()
		cfl_BodymorphRuntime.Tick(PlayerRef, 3, _activeToken, _lastElapsed, useDelta)
		cfl_CowformUseSeconds.SetValue(cfl_CowformUseSeconds.GetValue() + useDelta)
		CheckProgression(PlayerRef)
	EndIf

	_milkPulseCounter += 1
	If _milkPulseCounter >= MilkPulseUpdates
		_milkPulseCounter = 0
		Debug.Trace("[BodymorphAlterations][Cowform] Running MME pulse at tier=" + _tier)
		PulseMilkMod(PlayerRef)
	EndIf

	If _usesJournal
		cfl_BodymorphRuntime.Ledger().UpdateCowStock(PlayerRef, _activeToken)
		_speedMod = cfl_BodymorphJourney.Pace(PlayerRef, 3, _tier, _activeToken, _speedMod)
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
	If IsActiveInstance(3)
		cfl_BodymorphRuntime.Feedback(PlayerRef, 3, true)
		If _usesJournal
			If _entered
				cfl_BodymorphRuntime.BlendPreset(PlayerRef, 3, _tier, MorphScale(), MorphKey, VisibleMorphKey, _activeToken, true)
			EndIf
			cfl_BodymorphRuntime.Ledger().CleanupVisuals(_activeToken)
		Else
		RestoreMorphs(PlayerRef)
		RestoreHairColor(PlayerRef)
		RemoveHorns(PlayerRef)
		RemoveCosmetics(PlayerRef)
		EndIf
	EndIf
	cfl_BodymorphRuntime.CloseSession(PlayerRef, 3, _activeToken, _usesJournal, PracticeCast)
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
	If cfl_CowformHairColor && cfl_BodymorphRuntime.Enabled(3, "Hair")
		If _usesJournal
			StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HairChanged", 1)
		EndIf
		PO3_SKSEFunctions.SetHairColor(akActor, cfl_BodymorphRuntime.FormHair(3, cfl_CowformHairColor))
	EndIf
EndFunction

Function RestoreHairColor(Actor akActor)
	If _previousHairColor
		PO3_SKSEFunctions.SetHairColor(akActor, _previousHairColor)
	EndIf
EndFunction

Function ApplyCowMorphs(Actor akActor)
	cfl_BodymorphRuntime.ApplyPreset(akActor, 3, _tier, MorphScale(), MorphKey, VisibleMorphKey)
EndFunction

Function TraceMorphState(String asPhase)
	Debug.Trace("[BodymorphAlterations][Cowform] " + asPhase + " tier=" + _tier + " active=" + cfl_BodymorphActiveForm.GetValueInt() + " breasts=" + NiOverride.GetMorphValue(PlayerRef, "Breasts") + " belly=" + NiOverride.GetMorphValue(PlayerRef, "Belly") + " hips=" + NiOverride.GetMorphValue(PlayerRef, "Hips") + " butt=" + NiOverride.GetMorphValue(PlayerRef, "Butt") + " nipples=" + NiOverride.GetMorphValue(PlayerRef, "NippleSize"))
EndFunction

Function RestoreMorphs(Actor akActor)
	NiOverride.ClearBodyMorphKeys(akActor, MorphKey)
	NiOverride.ClearBodyMorphKeys(akActor, VisibleMorphKey)
	RefreshAppearance(akActor)
EndFunction

Function ApplyDirectCowMorphs(Actor akActor, Float afScale)
	SetDirectMorph(akActor, "Breasts", _breasts, 0.45 * afScale)
	SetDirectMorph(akActor, "BreastsSH", 0.0, 0.30 * afScale)
	SetDirectMorph(akActor, "BreastsNewSH", 0.0, 0.30 * afScale)
	SetDirectMorph(akActor, "DoubleMelon", 0.0, 0.25 * afScale)
	SetDirectMorph(akActor, "BreastsFantasy", 0.0, 0.18 * afScale)
	SetDirectMorph(akActor, "BreastGravity", 0.0, 0.20 * afScale)
	SetDirectMorph(akActor, "BreastGravity2", 0.0, 0.20 * afScale)
	SetDirectMorph(akActor, "NippleSize", _nippleSize, 0.22 * afScale)
	SetDirectMorph(akActor, "NippleAreola", 0.0, 0.20 * afScale)
	SetDirectMorph(akActor, "AreolaSize", _areolaSize, 0.20 * afScale)
	SetDirectMorph(akActor, "Belly", _belly, 0.30 * afScale)
	SetDirectMorph(akActor, "BigBelly", 0.0, 0.22 * afScale)
	SetDirectMorph(akActor, "PregnancyBelly", 0.0, 0.20 * afScale)
	SetDirectMorph(akActor, "BellyFrontUpFat_v2", 0.0, 0.35 * afScale)
	SetDirectMorph(akActor, "BellyFrontDownFat_v2", 0.0, 0.35 * afScale)
	SetDirectMorph(akActor, "BellySideUpFat_v2", 0.0, 0.28 * afScale)
	SetDirectMorph(akActor, "BellySideDownFat_v2", 0.0, 0.28 * afScale)
	SetDirectMorph(akActor, "BellyUnder_v2", 0.0, 0.28 * afScale)
	SetDirectMorph(akActor, "Hips", _hips, 0.45 * afScale)
	SetDirectMorph(akActor, "Butt", _butt, 0.35 * afScale)
	SetDirectMorph(akActor, "Thighs", _thighs, 0.30 * afScale)
	SetDirectMorph(akActor, "Waist", _waist, 0.20 * afScale)
	SetDirectMorph(akActor, "Arms", _arms, 0.18 * afScale)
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
	Int newTier = cfl_BodymorphRuntime.GateTier(3, TierForUseSeconds(cfl_CowformUseSeconds.GetValue()))
	If !_running || _finishRequested || !IsActiveInstance(3) || newTier <= _tier
		Return
	EndIf

	_tier = newTier
	cfl_CowformMarkTier.SetValue(newTier)
	If _usesJournal
		cfl_BodymorphPowers.EquipPower(akActor, 3, newTier, _activeToken)
		cfl_BodymorphRuntime.Ledger().ApplyCowGear(akActor, _activeToken, newTier)
	EndIf
	If newTier >= 3
		cfl_BodymorphOptions.Research(akActor)
	EndIf
	If newTier == 3 && cfl_BodymorphJourney.Gates()
		Debug.Notification("Mastery challenge: " + cfl_BodymorphJourney.Trial(3))
	ElseIf newTier == 4
		Debug.Notification("Mastered: " + cfl_BodymorphJourney.Perk(3))
	EndIf
	cfl_BodymorphSGO.Apply(akActor, 3, _tier, _activeToken)
	ApplyActorValueChanges(akActor)
	ApplyCowMorphs(akActor)
	ApplyHorns(akActor)
	ApplyProgressTattoo(akActor)
	ApplyCosmetics(akActor)
	EnforceRestrictions(akActor)
	Game.AdvanceSkill("Alteration", 35.0 + (newTier * 20.0))
	Debug.Notification("Cowform deepens to tier " + newTier + ".")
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
	If cfl_BodymorphRuntime.Enabled(3, "CowFur") && cfl_BodymorphRuntime.CowFurAvailable()
		Return
	EndIf
	If !cfl_BodymorphRuntime.Enabled(3, "Tattoos")
		Return
	EndIf
	If _tier < 1
		Return
	EndIf

	Float alpha = PapyrusUtil.ClampFloat(0.35 + (_tier * 0.15), 0.35, 0.95)
	SlaveTats.simple_remove_tattoo(akActor, "Cowform", "Cowform Milk Drops", false, true)
	SlaveTats.simple_add_tattoo(akActor, "Cowform", "Cowform Milk Drops", 0xFFFFF2E2, false, true, cfl_BodymorphRuntime.Opacity(3, alpha, false))
EndFunction

Bool Function WearFurPart(Actor who, String area, String file, Float alpha)
	; Add a private, named entry without rebuilding the player's global SlaveTats cache.
	String texture = "BodymorphAlterations\\CowFur\\" + file + ".dds"
	If !JContainers.fileExistsAtPath("Data\\Textures\\Actors\\Character\\slavetats\\" + texture)
		Return false
	EndIf
	Int part = JValue.retain(JMap.object())
	If !part
		Return false
	EndIf
	JMap.setStr(part, "section", "Cowform Fur")
	JMap.setStr(part, "name", "Temporary coat " + area)
	JMap.setStr(part, "area", area)
	JMap.setStr(part, "texture", texture)
	JMap.setInt(part, "color", 0xFFFFFFFF)
	JMap.setFlt(part, "invertedAlpha", 1.0 - alpha)
	Bool failed = SlaveTats.add_tattoo(who, part, -1, false, true)
	JValue.release(part)
	Return !failed
EndFunction

Function ApplyFur(Actor who)
	String[] coats = StringUtil.Split("spots|brown|black|white", "|")
	Int shadeIndex = cfl_BodymorphRuntime.Palette(3, "Spots")
	String coat = coats[shadeIndex]
	Int phase = 1 + 2 * PapyrusUtil.ClampInt(_tier, 0, 4)
	String bodyTexture = coat + "_phase_0" + phase
	Float strength = cfl_BodymorphRuntime.Opacity(3, 0.95, false)
	SlaveTats.simple_remove_tattoo(who, "Cowform", "Cowform Milk Drops", false, true)
	If !WearFurPart(who, "Body", bodyTexture, strength)
		Debug.Notification("Cowform fur unavailable. Check the coat files and free body overlays.")
		Return
	EndIf
	String handTexture = coat
	If shadeIndex == 0
		handTexture = "brown"
	EndIf
	WearFurPart(who, "Hands", handTexture + "_hands", strength)
	If phase <= 3
		WearFurPart(who, "Feet", bodyTexture, strength)
	ElseIf phase == 9
		WearFurPart(who, "Face", coat + "_head2", strength)
	EndIf
EndFunction

Function ApplyCosmetics(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(3, "Tattoos")
		Return
	EndIf
	RemoveCosmetics(akActor, false)
	If cfl_BodymorphRuntime.Enabled(3, "CowFur") && cfl_BodymorphRuntime.CowFurAvailable()
		ApplyFur(akActor)
		SlaveTats.synchronize_tattoos(akActor, true)
		Return
	EndIf
	SlaveTats.simple_add_tattoo(akActor, "Cowform Cosmetics", "Cow Body Spots", cfl_BodymorphRuntime.Tint(3, "Spots", 0xFFFFFFFF, 0xFF70412B, 0xFF292729, 0xFFFFE6BE), false, true, cfl_BodymorphRuntime.Opacity(3, 0.35 + 0.10 * _tier, false))
	If _tier >= 2
		SlaveTats.simple_add_tattoo(akActor, "Cowform Cosmetics", "Cow Hoof Tint", 0xFF1D120D, false, true, cfl_BodymorphRuntime.Opacity(3, 0.50, false))
	EndIf
	If _tier >= 3
		SlaveTats.simple_add_tattoo(akActor, "Cowform Cosmetics", "Cow Heavy Spots", cfl_BodymorphRuntime.Tint(3, "Spots", 0xFF1B120D, 0xFF452315, 0xFF171619, 0xFFC49054), false, true, cfl_BodymorphRuntime.Opacity(3, 0.40, false))
	EndIf
	SlaveTats.synchronize_tattoos(akActor, true)
EndFunction

Function RemoveCosmetics(Actor akActor, Bool abSynchronize = true)
	cfl_BodymorphRuntime.ClearCowFur(akActor)
	If abSynchronize
		SlaveTats.simple_remove_tattoo(akActor, "Cowform", "Cowform Milk Drops", false, true)
	EndIf
	SlaveTats.simple_remove_tattoo(akActor, "Cowform Cosmetics", "Cow Body Spots", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Cowform Cosmetics", "Cow Udder Mark", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Cowform Cosmetics", "Cow Face Mark", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Cowform Cosmetics", "Cow Hand Mark", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Cowform Cosmetics", "Cow Hoof Tint", false, true)
	SlaveTats.simple_remove_tattoo(akActor, "Cowform Cosmetics", "Cow Heavy Spots", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(akActor, true)
	EndIf
EndFunction

Function ApplyHorns(Actor akActor)
	; The Calyps ears already include horns. Do not stack two sets.
	If cfl_BodymorphRuntime.Enabled(3, "CowEars") && (cfl_BodymorphRuntime.CowPack() || Game.IsPluginInstalled("calyps-animal-ears.esp")) && akActor.GetActorBase().GetSex() == 1
		Return
	EndIf
	If !cfl_BodymorphRuntime.Enabled(3, "Horns")
		Return
	EndIf
	If _tier < 1
		Return
	EndIf

	_cowHorns = Game.GetFormFromFile(0x0012E5, "TDNEquipableHorns.esp") as Armor
	If !_cowHorns
		Return
	EndIf
	If !_hornOwnershipRecorded
		_hornsWereEquipped = akActor.IsEquipped(_cowHorns)
		_hornOwnershipRecorded = true
	EndIf
	; Never replace locked equipment sharing any horn slot.
	Int slot = 30
	While slot <= 61
		Int slotMask = Armor.GetMaskForSlot(slot)
		If Math.LogicalAnd(_cowHorns.GetSlotMask(), slotMask) != 0
			Armor conflict = akActor.GetWornForm(slotMask) as Armor
			If conflict && conflict != _cowHorns && IsLockedArmor(conflict)
				Return
			EndIf
		EndIf
		slot += 1
	EndWhile

	If akActor.GetItemCount(_cowHorns) <= 0
		akActor.AddItem(_cowHorns, 1, true)
		_addedCowHorns = true
	EndIf
	If !akActor.IsEquipped(_cowHorns)
		akActor.EquipItem(_cowHorns, false, true)
		_equippedCowHorns = true
	EndIf
	If _usesJournal
		StorageUtil.SetFormValue(akActor, "Bodymorph.Journal.Horn", _cowHorns)
		StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HornAdded", _addedCowHorns as Int)
		StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HornEquipped", (_equippedCowHorns && !_hornsWereEquipped) as Int)
	EndIf
EndFunction

Function RemoveHorns(Actor akActor)
	If !_cowHorns
		Return
	EndIf

	; A blocked equip can leave our horn reference populated even though the
	; player later equipped their own horns manually. Only undo our equip.
	; Older saves predate ownership bookkeeping, so retain their cleanup path.
	Bool managedHorns = _equippedCowHorns || _addedCowHorns || !_hornOwnershipRecorded
	If managedHorns && akActor.IsEquipped(_cowHorns) && !_hornsWereEquipped
		akActor.UnequipItem(_cowHorns, false, true)
	EndIf
	If _addedCowHorns
		akActor.RemoveItem(_cowHorns, 1, true)
	EndIf
	_addedCowHorns = false
	_equippedCowHorns = false
	_hornOwnershipRecorded = true
EndFunction

Function ApplyActorValueChanges(Actor akActor)

	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Health", (25.0 + (_tier * 15.0) + cfl_BodymorphJourney.Bonus(_tier, 40.0)), _healthMod, _usesJournal)
	_healthMod = 25.0 + (_tier * 15.0) + cfl_BodymorphJourney.Bonus(_tier, 40.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "Stamina", (25.0 + (_tier * 10.0)), _staminaMod, _usesJournal)
	_staminaMod = 25.0 + (_tier * 10.0)
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "CarryWeight", (30.0 + (_tier * 20.0)), _carryWeightMod, _usesJournal)
	_carryWeightMod = 30.0 + (_tier * 20.0)
	If _usesJournal && !PracticeCast
		_speedMod = cfl_BodymorphJourney.Pace(akActor, 3, _tier, _activeToken, _speedMod)
	Else
		cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "SpeedMult", (-8.0 - (_tier * 2.0)), _speedMod, _usesJournal)
		_speedMod = -8.0 - (_tier * 2.0)
	EndIf
	cfl_BodymorphRuntime.SetStat(akActor, _activeToken, "MagickaRateMult", (-10.0 - (_tier * 4.0)), _magickaRateMod, _usesJournal)
	_magickaRateMod = -10.0 - (_tier * 4.0)
	cfl_BodymorphDescriptions.Refresh(3, _tier, _activeToken)
EndFunction

Function RestoreActorValueChanges(Actor akActor)
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Health", _healthMod, _usesJournal)
	_healthMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "Stamina", _staminaMod, _usesJournal)
	_staminaMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "CarryWeight", _carryWeightMod, _usesJournal)
	_carryWeightMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "SpeedMult", _speedMod, _usesJournal)
	_speedMod = 0.0
	cfl_BodymorphRuntime.ClearStat(akActor, _activeToken, "MagickaRateMult", _magickaRateMod, _usesJournal)
	_magickaRateMod = 0.0
EndFunction

Function SetupMilkMod(Actor akActor)
	StorageUtil.SetIntValue(akActor, "Bodymorph.MMEReady", 0)
	If !cfl_BodymorphRuntime.Enabled(3, "MME")
		Return
	EndIf
	_milkQuest = Game.GetFormFromFile(0x00E209, "MilkModNEW.esp") as MilkQUEST
	If !_milkQuest || !_milkQuest.IsRunning() || !_milkQuest.MilkMaid || !_milkQuest.MilkSlave
		Return
	EndIf

	If _milkQuest.MilkMaid.Find(akActor) == -1 && _milkQuest.MilkSlave.Find(akActor) == -1 && cfl_BodymorphRuntime.MMEAssisted() && StorageUtil.GetIntValue(akActor, "Bodymorph.MMEEnroll", 1) == 1
		_milkQuest.AssignSlot(akActor)
	EndIf

	If _milkQuest.MilkMaid.Find(akActor) >= 0 || _milkQuest.MilkSlave.Find(akActor) >= 0
		StorageUtil.SetIntValue(akActor, "Bodymorph.MMEReady", 1)
	EndIf
	; First production pulse comes after the normal interval. Repeatedly toggling
	; the power must not grant an instant milk/lactacid pulse on every cast.
EndFunction

Function PulseMilkMod(Actor akActor)
	If !cfl_BodymorphRuntime.Enabled(3, "MME") || !cfl_BodymorphRuntime.MMEAssisted()
		Return
	EndIf
	If !_milkQuest || !_milkQuest.IsRunning() || !_milkQuest.MilkMaid || !_milkQuest.MilkSlave
		Return
	EndIf

	If _milkQuest.MilkMaid.Find(akActor) == -1 && _milkQuest.MilkSlave.Find(akActor) == -1
		Return
	EndIf

	Float milkBoost = 0.20 + (_tier * 0.12)
	Float milkBefore = MME_Storage.getMilkCurrent(akActor)
	MME_Storage.changeMilkCurrent(akActor, milkBoost, true)
	Float produced = MME_Storage.getMilkCurrent(akActor) - milkBefore
	If produced > 0.0
		cfl_BodymorphRuntime.Produced(akActor, produced)
	EndIf
	If _tier >= 2 && cfl_BodymorphRuntime.Enabled(3, "Supplements")
		MME_Storage.changeLactacidCurrent(akActor, 0.10 + (_tier * 0.05))
	EndIf
	_milkQuest.CurrentSize(akActor)
EndFunction

Function EnforceRestrictions(Actor akActor)
	Int pieces = cfl_BodymorphJourney.UniformPieces(akActor)
	If pieces != _uniformPieces
		_uniformPieces = pieces
		If pieces > 0
			Debug.Notification("MilkMaid outfit. +" + (25 * pieces) + "% Cowform points and reserves.")
		Else
			Debug.Notification("MilkMaid outfit bonus ended.")
		EndIf
	EndIf
	If !cfl_BodymorphRuntime.Enabled(3, "Restrictions")
		Return
	EndIf
	If _tier >= 1
		SafeUnequipSlot(akActor, 32)
	EndIf

	If _tier >= 3
		SafeUnequipSlot(akActor, 30)
		SafeUnequipSlot(akActor, 31)
	EndIf
EndFunction

Function SafeUnequipSlot(Actor akActor, Int aiSlot)
	Armor wornArmor = akActor.GetWornForm(Armor.GetMaskForSlot(aiSlot)) as Armor
	If !wornArmor
		Return
	EndIf
	If IsLockedArmor(wornArmor) || cfl_BodymorphJourney.IsMilkMaid(wornArmor)
		Return
	EndIf
	cfl_BodymorphJourney.Remember(akActor, wornArmor, _activeToken)
	akActor.UnequipItem(wornArmor, false, true)
EndFunction

Bool Function IsLockedArmor(Armor akArmor)
	Return akArmor.HasKeywordString("zad_Lockable") || akArmor.HasKeywordString("zad_DeviousDevice") || akArmor.HasKeywordString("zad_InventoryDevice")
EndFunction
