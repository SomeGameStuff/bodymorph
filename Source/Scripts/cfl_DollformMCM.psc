Scriptname cfl_DollformMCM extends SKI_ConfigBase

Import NiOverride

GlobalVariable Property cfl_DollformMarkTier Auto
GlobalVariable Property cfl_HorseformMarkTier Auto
GlobalVariable Property cfl_CowformMarkTier Auto
GlobalVariable Property cfl_RabbitformMarkTier Auto
GlobalVariable Property cfl_TrollformMarkTier Auto
GlobalVariable Property cfl_BodymorphActiveForm Auto
GlobalVariable Property cfl_DollformUseSeconds Auto
GlobalVariable Property cfl_HorseformUseSeconds Auto
GlobalVariable Property cfl_CowformUseSeconds Auto
GlobalVariable Property cfl_RabbitformUseSeconds Auto
GlobalVariable Property cfl_TrollformUseSeconds Auto
GlobalVariable Property cfl_BodymorphMorphScale Auto
GlobalVariable Property cfl_BodymorphProgressionScale Auto
Spell Property cfl_SpellDollform Auto
Spell Property cfl_SpellHorseform Auto
Spell Property cfl_SpellCowform Auto
Spell Property cfl_SpellRabbitform Auto
Spell Property cfl_SpellTrollform Auto
Actor Property PlayerRef Auto
String Property MorphKey = "Dollform.BodymorphAlterations" Auto
String Property VisibleMorphKey = "Dollform.BodymorphAlterations.Visible" Auto

Int _setDollTier0
Int _setDollTier1
Int _setDollTier4
Int _setHorseTier0
Int _setHorseTier1
Int _setHorseTier4
Int _setCowTier0
Int _setCowTier1
Int _setCowTier4
Int _setRabbitTier0
Int _setRabbitTier1
Int _setRabbitTier4
Int _setTrollTier0
Int _setTrollTier1
Int _setTrollTier4
Int _grantSpells
Int _runRecovery
Int _clearActive
Int _clearMorphs
Int _removeTempTats
Int _removeProgressionTats
Int _testCowHorns
Int _removeCowHorns
Int _resetUseCounters
Int _cycleDollTier
Int _cycleHorseTier
Int _cycleCowTier
Int _cycleRabbitTier
Int _cycleTrollTier
Int _applyDollMorphTest
Int _applyCowMorphTest
Int _reportCowMorphs
Int _cycleMorphScale
Int _cycleProgressionScale
Bool _recovering = false
Bool _claimBusy = false
Int _selectedForm = 1
Int _selectFormOption
Int _formEnabledOption
Int _previewOption
Int _resetSettingsOption
Int _saveSettingsOption
Int _loadSettingsOption
Int _activityBonusOption
Int _quietProgressOption
Int _mmeModeOption
Int _mmeEnrollOption
Int _softOverlapOption
Int _fmObserveOption
Int _activityGateOption
Int _testButton
Int _endTest
Int _queuedTest
Int _adaptButton
Int _instabilityButton
Int _fatigueButton
Int _budgetButton
Int _clearTraceButton
Int _clearAllTraces
Int _inheritButton
Int _previewTierButton
Int _previewTier = -1
Int _restoreOption
Int _restOption
Int _vieraOption = -1
Int _shadeOption = -1
Int _masterShadeOption = -1
Int _tierLookOption = -1
Int _eyesOption = -1
Int _toneOption = -1
Int _tailOption = -1
Int _animalEarsOption = -1
Int _cowTailOption = -1
Int _cowBellOption = -1
Int _cowRingOption = -1
Int _cowHoovesOption = -1
Int _cowUdderOption = -1
Int _cowLongOption = -1
Int _cowFurOption = -1
Int _soundsOption = -1
Int _strengthOption = -1
Int _faceStrengthOption = -1
Int _nailsOption = -1
Int _lipOption = -1
Int _spotsOption = -1
Int _summaryOption = -1
Int _readyOption = -1
Int _keepMarkOption = -1
Int _makeupOption = -1
Int _resetSelectedProgressOption
Int _resetAllProgressOption
Bool _resettingProgress = false
Int[] _regionOptions
Int[] _featureOptions
String[] _regionNames
String[] _featureNames
Float _previewUntil = 0.0

Int Function ClaimActiveForm(Int aiFormId)
	; All five forms enter through this controller. Acquire the local guard
	; before any external call can yield to a second startup stack.
	If _claimBusy || _recovering
		Return 0
	EndIf
	_claimBusy = true
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If journal && journal.Pending()
		_claimBusy = false
		Debug.Notification("A previous cast needs form recovery before another can start.")
		Return 0
	EndIf
	CancelPreview()
	If cfl_BodymorphActiveForm.GetValueInt() != 0 || _recovering
		_claimBusy = false
		Return 0
	EndIf
	; Reserve the legacy ID immediately, so Feral also sees an occupied lock
	; while the persistent token is being allocated.
	cfl_BodymorphActiveForm.SetValue(aiFormId)
	Int token = StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.LastFormToken") + 1
	If token > 90000 || token < 1
		token = 1
	EndIf
	StorageUtil.SetIntValue(PlayerRef, "BodymorphAlterations.LastFormToken", token)
	Int activeValue = (aiFormId * 100000) + token
	cfl_BodymorphActiveForm.SetValue(activeValue)
	_claimBusy = false
	Return activeValue
EndFunction

Int Function GetVersion()
	Return 2026121303
EndFunction

Function OnVersionUpdate(Int aiVersion)
	OnConfigInit()
EndFunction

Function OnConfigInit()
	ModName = "Bodymorph Alterations"
	Pages = New String[9]
	Pages[0] = "Status"
	Pages[1] = "Debug"
	Pages[2] = "Diagnostics"
	Pages[3] = "Tuning"
	Pages[4] = "Forms"
	Pages[5] = "Appearance"
	Pages[6] = "Progression"
	Pages[7] = "Integrations"
	Pages[8] = "Field Tests"
	Quest journal = Game.GetFormFromFile(0x000900, "Dollform.esp") as Quest
	If journal && !journal.IsRunning()
		journal.Start()
	EndIf
	cfl_BodymorphDescriptions.RefreshAll()
EndFunction

Function OnPageReset(String a_page)
	If a_page == ""
		a_page = Pages[0]
	EndIf

	SetCursorFillMode(TOP_TO_BOTTOM)
	If DrawFeaturePage(a_page)
		Return
	EndIf

	If a_page == Pages[0]
		DrawPlayStatus()
		AddHeaderOption("Current state", OPTION_FLAG_NONE)
		AddTextOption("Active form", ActiveFormName(), OPTION_FLAG_DISABLED)
		AddTextOption("Active token", ActiveTokenStatus(), OPTION_FLAG_DISABLED)
		AddTextOption("Recovery status", RecoveryStatus(), OPTION_FLAG_DISABLED)
		AddTextOption("Dollform tier", cfl_DollformMarkTier.GetValueInt() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Horseform tier", cfl_HorseformMarkTier.GetValueInt() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Cowform tier", cfl_CowformMarkTier.GetValueInt() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Rabbitform tier", cfl_RabbitformMarkTier.GetValueInt() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Trollform tier", cfl_TrollformMarkTier.GetValueInt() as String, OPTION_FLAG_DISABLED)
		AddEmptyOption()
		AddHeaderOption("Use counters", OPTION_FLAG_NONE)
		AddTextOption("Dollform use", FormatSeconds(cfl_DollformUseSeconds), OPTION_FLAG_DISABLED)
		AddTextOption("Horseform use", FormatSeconds(cfl_HorseformUseSeconds), OPTION_FLAG_DISABLED)
		AddTextOption("Cowform use", FormatSeconds(cfl_CowformUseSeconds), OPTION_FLAG_DISABLED)
		AddTextOption("Rabbitform use", FormatSeconds(cfl_RabbitformUseSeconds), OPTION_FLAG_DISABLED)
		AddTextOption("Trollform use", FormatSeconds(cfl_TrollformUseSeconds), OPTION_FLAG_DISABLED)
		AddEmptyOption()
		AddHeaderOption("Powers", OPTION_FLAG_NONE)
		AddTextOption("Dollform known", PlayerRef.HasSpell(cfl_SpellDollform) as String, OPTION_FLAG_DISABLED)
		AddTextOption("Horseform known", PlayerRef.HasSpell(cfl_SpellHorseform) as String, OPTION_FLAG_DISABLED)
		AddTextOption("Cowform known", PlayerRef.HasSpell(cfl_SpellCowform) as String, OPTION_FLAG_DISABLED)
		AddTextOption("Rabbitform known", PlayerRef.HasSpell(cfl_SpellRabbitform) as String, OPTION_FLAG_DISABLED)
		AddTextOption("Trollform known", PlayerRef.HasSpell(cfl_SpellTrollform) as String, OPTION_FLAG_DISABLED)
	ElseIf a_page == Pages[1]
		AddHeaderOption("Tier controls", OPTION_FLAG_NONE)
		_cycleDollTier = AddTextOption("Dollform tier", cfl_DollformMarkTier.GetValueInt() as String, OPTION_FLAG_NONE)
		_cycleHorseTier = AddTextOption("Horseform tier", cfl_HorseformMarkTier.GetValueInt() as String, OPTION_FLAG_NONE)
		_cycleCowTier = AddTextOption("Cowform tier", cfl_CowformMarkTier.GetValueInt() as String, OPTION_FLAG_NONE)
		_cycleRabbitTier = AddTextOption("Rabbitform tier", cfl_RabbitformMarkTier.GetValueInt() as String, OPTION_FLAG_NONE)
		_cycleTrollTier = AddTextOption("Trollform tier", cfl_TrollformMarkTier.GetValueInt() as String, OPTION_FLAG_NONE)

		SetCursorPosition(1)
		AddHeaderOption("Actions", OPTION_FLAG_NONE)
		_grantSpells = AddTextOption("Grant base powers", "Run", OPTION_FLAG_NONE)
		_runRecovery = AddTextOption("Run form recovery", "Run", OPTION_FLAG_NONE)
		_clearActive = AddTextOption("Clear active-form lock", "Run", OPTION_FLAG_NONE)
		_clearMorphs = AddTextOption("Clear form morphs", "Run", OPTION_FLAG_NONE)
		_applyDollMorphTest = AddTextOption("Apply Dollform morph test", "Run", OPTION_FLAG_NONE)
		_applyCowMorphTest = AddTextOption("Apply Cowform morph test", "Run", OPTION_FLAG_NONE)
		_reportCowMorphs = AddTextOption("Log Cowform morph state", "Run", OPTION_FLAG_NONE)
		_removeTempTats = AddTextOption("Remove temporary tattoos", "Run", OPTION_FLAG_NONE)
		_removeProgressionTats = AddTextOption("Remove progression tattoos", "Run", OPTION_FLAG_NONE)
		_testCowHorns = AddTextOption("Test cow horns", "Equip", OPTION_FLAG_NONE)
		_removeCowHorns = AddTextOption("Remove cow horns", "Run", OPTION_FLAG_NONE)
		_resetUseCounters = AddTextOption("Reset use counters", "Run", OPTION_FLAG_NONE)
	ElseIf a_page == Pages[2]
		AddHeaderOption("Runtime", OPTION_FLAG_NONE)
		AddTextOption("Active form", ActiveFormName(), OPTION_FLAG_DISABLED)
		AddTextOption("Raw active global", cfl_BodymorphActiveForm.GetValueInt() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Form id/token", ActiveTokenStatus(), OPTION_FLAG_DISABLED)
		AddTextOption("Recovery status", RecoveryStatus(), OPTION_FLAG_DISABLED)
		AddTextOption("Morph residue", MorphResidueStatus(), OPTION_FLAG_DISABLED)
		AddTextOption("Cow horns found", CowHornsFound() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Cow horns equipped", IsCowHornsEquipped() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Milk Mod found", MilkModFound() as String, OPTION_FLAG_DISABLED)
		AddTextOption("Soulgem Oven API", (cfl_BodymorphSGO.API() != None) as String, OPTION_FLAG_DISABLED)
		AddEmptyOption()
		AddHeaderOption("Owned changes", OPTION_FLAG_NONE)
		cfl_BodymorphLedger activeJournal = cfl_BodymorphRuntime.Ledger()
		If activeJournal && activeJournal.Pending()
			AddTextOption("Journal form / token", cfl_BodymorphRuntime.FormName(StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.Form")) + " / " + activeJournal.Token(), OPTION_FLAG_DISABLED)
			String phase = "Active"
			If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.State") == 2
				phase = "Ending"
			ElseIf activeJournal.Writing()
				phase = "Applying changes"
			EndIf
			AddTextOption("Current phase", phase, OPTION_FLAG_DISABLED)
			AddTextOption("Hair changed", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.HairChanged") as String, OPTION_FLAG_DISABLED)
			AddTextOption("Scale changed", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.ScaleChanged") as String, OPTION_FLAG_DISABLED)
			AddTextOption("Horns added / equipped", (StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.HornAdded") as String) + " / " + StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.HornEquipped"), OPTION_FLAG_DISABLED)
			AddTextOption("Clothes held for return", StorageUtil.FormListCount(PlayerRef, "Bodymorph.Journal.Clothing") as String, OPTION_FLAG_DISABLED)
			Int j = StorageUtil.StringListCount(PlayerRef, "Bodymorph.Journal.Stats")
			While j > 0
				j -= 1
				String stat = StorageUtil.StringListGet(PlayerRef, "Bodymorph.Journal.Stats", j)
				Float owned = StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Journal.Stat." + stat)
				If owned != 0.0
					AddTextOption(cfl_BodymorphDescriptions.StatLabel(stat), cfl_BodymorphDescriptions.StatValue(stat, owned), OPTION_FLAG_DISABLED)
				EndIf
			EndWhile
		Else
			AddTextOption("No pending journal", "No stat corrections", OPTION_FLAG_DISABLED)
		EndIf
		SetCursorPosition(1)
		AddHeaderOption("BodyMorph values", OPTION_FLAG_NONE)
		AddTextOption("Main Breasts", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Breasts", MorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Visible Breasts", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Breasts", VisibleMorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Visible BreastsNewSH", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "BreastsNewSH", VisibleMorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Visible PregnancyBelly", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "PregnancyBelly", VisibleMorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Direct Breasts", FormatFloat(NiOverride.GetMorphValue(PlayerRef, "Breasts")), OPTION_FLAG_DISABLED)
		AddTextOption("Main Butt", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Butt", MorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Visible Butt", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Butt", VisibleMorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Direct Butt", FormatFloat(NiOverride.GetMorphValue(PlayerRef, "Butt")), OPTION_FLAG_DISABLED)
		AddTextOption("Main Hips", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Hips", MorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Visible Hips", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Hips", VisibleMorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Direct Hips", FormatFloat(NiOverride.GetMorphValue(PlayerRef, "Hips")), OPTION_FLAG_DISABLED)
		AddTextOption("Main Thighs", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Thighs", MorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Visible Thighs", FormatFloat(NiOverride.GetBodyMorph(PlayerRef, "Thighs", VisibleMorphKey)), OPTION_FLAG_DISABLED)
		AddTextOption("Direct Thighs", FormatFloat(NiOverride.GetMorphValue(PlayerRef, "Thighs")), OPTION_FLAG_DISABLED)
	ElseIf a_page == Pages[3]
		AddHeaderOption("Global tuning", OPTION_FLAG_NONE)
		_cycleMorphScale = AddTextOption("Morph strength", FormatFloat(cfl_BodymorphMorphScale.GetValue()) + "x", OPTION_FLAG_NONE)
		_cycleProgressionScale = AddTextOption("Progression time", FormatFloat(cfl_BodymorphProgressionScale.GetValue()) + "x", OPTION_FLAG_NONE)
		AddEmptyOption()
		AddTextOption("Morph strength applies to all forms", "", OPTION_FLAG_DISABLED)
		AddTextOption("Progression time applies to all forms", "", OPTION_FLAG_DISABLED)
	EndIf
EndFunction

Function OnOptionSelect(Int a_option)
	If FeatureOptionSelect(a_option)
		Return
	EndIf
	; SkyUI option IDs are reused between pages. Dispatch tuning first so an
	; old Debug-page ID cannot intercept a tuning control and change a tier.
	If CurrentPage == Pages[3]
		If a_option == _cycleMorphScale
			CycleMorphScale()
		ElseIf a_option == _cycleProgressionScale
			CycleProgressionScale()
		EndIf
		Return
	ElseIf CurrentPage != Pages[1]
		Return
	EndIf
	If a_option == _cycleDollTier
		CycleTier(cfl_DollformMarkTier, "Dollform")
	ElseIf a_option == _cycleHorseTier
		CycleTier(cfl_HorseformMarkTier, "Horseform")
	ElseIf a_option == _cycleCowTier
		CycleTier(cfl_CowformMarkTier, "Cowform")
	ElseIf a_option == _cycleRabbitTier
		CycleTier(cfl_RabbitformMarkTier, "Rabbitform")
	ElseIf a_option == _cycleTrollTier
		CycleTier(cfl_TrollformMarkTier, "Trollform")
	ElseIf a_option == _setDollTier0
		SetTier(cfl_DollformMarkTier, 0, "Dollform")
	ElseIf a_option == _setDollTier1
		SetTier(cfl_DollformMarkTier, 1, "Dollform")
	ElseIf a_option == _setDollTier4
		SetTier(cfl_DollformMarkTier, 4, "Dollform")
	ElseIf a_option == _setHorseTier0
		SetTier(cfl_HorseformMarkTier, 0, "Horseform")
	ElseIf a_option == _setHorseTier1
		SetTier(cfl_HorseformMarkTier, 1, "Horseform")
	ElseIf a_option == _setHorseTier4
		SetTier(cfl_HorseformMarkTier, 4, "Horseform")
	ElseIf a_option == _setCowTier0
		SetTier(cfl_CowformMarkTier, 0, "Cowform")
	ElseIf a_option == _setCowTier1
		SetTier(cfl_CowformMarkTier, 1, "Cowform")
	ElseIf a_option == _setCowTier4
		SetTier(cfl_CowformMarkTier, 4, "Cowform")
	ElseIf a_option == _setRabbitTier0
		SetTier(cfl_RabbitformMarkTier, 0, "Rabbitform")
	ElseIf a_option == _setRabbitTier1
		SetTier(cfl_RabbitformMarkTier, 1, "Rabbitform")
	ElseIf a_option == _setRabbitTier4
		SetTier(cfl_RabbitformMarkTier, 4, "Rabbitform")
	ElseIf a_option == _setTrollTier0
		SetTier(cfl_TrollformMarkTier, 0, "Trollform")
	ElseIf a_option == _setTrollTier1
		SetTier(cfl_TrollformMarkTier, 1, "Trollform")
	ElseIf a_option == _setTrollTier4
		SetTier(cfl_TrollformMarkTier, 4, "Trollform")
	ElseIf a_option == _grantSpells
		GrantBaseSpells()
	ElseIf a_option == _runRecovery
		RunFormRecovery()
	ElseIf a_option == _clearActive
		ClearActiveLock()
	ElseIf a_option == _clearMorphs
		ClearFormMorphs()
	ElseIf a_option == _applyDollMorphTest
		ApplyDollformMorphTest()
	ElseIf a_option == _applyCowMorphTest
		ApplyCowformMorphTest()
	ElseIf a_option == _reportCowMorphs
		ReportCowformMorphState()
	ElseIf a_option == _removeTempTats
		RemoveTemporaryTattoos()
	ElseIf a_option == _removeProgressionTats
		RemoveProgressionTattoos()
	ElseIf a_option == _testCowHorns
		TestCowHorns()
	ElseIf a_option == _removeCowHorns
		RemoveCowHorns()
	ElseIf a_option == _resetUseCounters
		ResetUseCounters()
	ElseIf a_option == _cycleMorphScale
		CycleMorphScale()
	ElseIf a_option == _cycleProgressionScale
		CycleProgressionScale()
	EndIf
EndFunction

Function OnOptionHighlight(Int a_option)
	If CurrentPage == Pages[8]
		If a_option == _testButton
			SetInfoText("Close MCM after selecting this option. The rehearsal applies real temporary stats and cosmetics. Use a test save outside combat. It skips training, clothing removal and milk integrations.")
		ElseIf a_option == _instabilityButton
			SetInfoText("A small visual fluctuation can last one update at tiers 0 to 2. Recasting to end a form always remains available.")
		ElseIf a_option == _adaptButton
			SetInfoText("Normal use builds a small separate morph. It fades within one game day. Disable this option to clear it.")
		ElseIf a_option == _budgetButton
			SetInfoText("Number of model updates per blend. Choose 2 for lower load. This affects all forms.")
		ElseIf a_option == _fatigueButton
			SetInfoText("Changing again within 30 game minutes or during Feral fatigue lengthens the new signature cooldown by 25%.")
		EndIf
		Return
	EndIf
	If CurrentPage == Pages[5]
		SetInfoText("Edit and preview selects form defaults or a tier. The first eight sliders override only the selected tier. The last five apply an extra multiplier to each named tier.")
		Return
	EndIf
    If CurrentPage == Pages[6]
        If a_option == _resetSelectedProgressOption
            SetInfoText("Starts the selected form from scratch on this save: unlearn power, tier 0, zero use/activity, fresh Tolfdir lesson and no progression marks. End all transformations and finish recovery first. Appearance settings and other mods' progression are kept.")
        ElseIf a_option == _resetAllProgressOption
            SetInfoText("Restarts acquisition and progression for all five forms on this save. A confirmation appears before anything changes. No gold refund or removal of earned Alteration XP. End all transformations first.")
        EndIf
        Return
    EndIf
	If CurrentPage == Pages[3]
		If a_option == _cycleMorphScale
			SetInfoText("Cycles all forms' morph strength: 0.5x, 1.0x, 1.5x, 2.0x. Applies on the next cast or tier-up.")
		ElseIf a_option == _cycleProgressionScale
			SetInfoText("Cycles all forms' tier timing: lower is faster, higher is slower.")
		EndIf
		Return
	ElseIf CurrentPage != Pages[1]
		Return
	EndIf
	If a_option == _cycleDollTier || a_option == _cycleHorseTier || a_option == _cycleCowTier || a_option == _cycleRabbitTier || a_option == _cycleTrollTier
		SetInfoText("Sets a test tier and resets that form's use timer to its minimum for that tier. End the active form first.")
	ElseIf a_option == _clearActive
		SetInfoText("Runs safe form recovery. The lock stays owned until temporary stats and visuals finish reversing.")
	ElseIf a_option == _runRecovery
		SetInfoText("Ends Bodymorph forms and waits for their cleanup. Preserves progression marks and Feral transformations.")
	ElseIf a_option == _clearMorphs
		SetInfoText("Clears only this mod's RaceMenu BodyMorph key and refreshes the player model.")
	ElseIf a_option == _applyDollMorphTest
		SetInfoText("Applies a visible Dollform BodyMorph layer without casting the power.")
	ElseIf a_option == _applyCowMorphTest
		SetInfoText("Applies a visible Cowform BodyMorph layer without casting the power.")
	ElseIf a_option == _reportCowMorphs
		SetInfoText("Writes the current Cowform-relevant morph totals and active form to Papyrus.0.log.")
	ElseIf a_option == _removeTempTats
		SetInfoText("Removes temporary form cosmetics without touching permanent initiation marks.")
	ElseIf a_option == _removeProgressionTats
		SetInfoText("Removes only Bodymorph Alterations progression/permanent marks.")
	ElseIf a_option == _testCowHorns
		SetInfoText("Adds and equips TDN cow horns for testing the horn asset and slot behavior.")
	ElseIf a_option == _resetUseCounters
		SetInfoText("Resets accumulated use time. Earned tiers remain; end the active form first.")
	ElseIf a_option == _cycleMorphScale
		SetInfoText("Cycles all forms' morph strength: 0.5x, 1.0x, 1.5x, 2.0x. Applies on the next cast or tier-up.")
	ElseIf a_option == _cycleProgressionScale
		SetInfoText("Cycles all forms' tier timing: lower is faster, higher is slower.")
	Else
		SetInfoText("")
	EndIf
EndFunction

Function SetTier(GlobalVariable akGlobal, Int aiTier, String asName)
	If !CanRunDebugEdit()
		Return
	EndIf
	aiTier = PapyrusUtil.ClampInt(aiTier, 0, 4)
	GlobalVariable useCounter = UseCounterForTier(akGlobal)
	If useCounter
		; Otherwise lowering a test tier immediately jumps back to the tier
		; implied by the previous playthrough's accumulated use time.
		useCounter.SetValue(UseSecondsForTier(aiTier))
	EndIf
	akGlobal.SetValue(aiTier)
	cfl_BodymorphOptions.Research(PlayerRef)
	cfl_BodymorphDescriptions.RefreshAll()
	Debug.Notification(asName + " tier set to " + aiTier)
	ForcePageReset()
EndFunction

GlobalVariable Function UseCounterForTier(GlobalVariable akTier)
	If akTier == cfl_DollformMarkTier
		Return cfl_DollformUseSeconds
	ElseIf akTier == cfl_HorseformMarkTier
		Return cfl_HorseformUseSeconds
	ElseIf akTier == cfl_CowformMarkTier
		Return cfl_CowformUseSeconds
	ElseIf akTier == cfl_RabbitformMarkTier
		Return cfl_RabbitformUseSeconds
	ElseIf akTier == cfl_TrollformMarkTier
		Return cfl_TrollformUseSeconds
	EndIf
	Return None
EndFunction

Float Function UseSecondsForTier(Int aiTier)
	Float seconds = 0.0
	If aiTier >= 4
		seconds = 1800.0
	ElseIf aiTier == 3
		seconds = 900.0
	ElseIf aiTier == 2
		seconds = 360.0
	ElseIf aiTier == 1
		seconds = 120.0
	EndIf
	Float scale = 1.0
	If cfl_BodymorphProgressionScale
		scale = PapyrusUtil.ClampFloat(cfl_BodymorphProgressionScale.GetValue(), 0.25, 4.0)
	EndIf
	Return seconds * scale
EndFunction

Function CycleTier(GlobalVariable akGlobal, String asName)
	Int current = akGlobal.GetValueInt()
	Int nextTier = current + 1
	If nextTier > 4
		nextTier = 0
	EndIf
	SetTier(akGlobal, nextTier, asName)
EndFunction

Function GrantBaseSpells()
	If cfl_SpellDollform
		PlayerRef.AddSpell(cfl_SpellDollform, false)
	EndIf
	If cfl_SpellHorseform
		PlayerRef.AddSpell(cfl_SpellHorseform, false)
	EndIf
	If cfl_SpellCowform
		PlayerRef.AddSpell(cfl_SpellCowform, false)
	EndIf
	If cfl_SpellRabbitform
		PlayerRef.AddSpell(cfl_SpellRabbitform, false)
	EndIf
	If cfl_SpellTrollform
		PlayerRef.AddSpell(cfl_SpellTrollform, false)
	EndIf
	Debug.Notification("Bodymorph Alteration base powers granted.")
	ForcePageReset()
EndFunction

Function RunFormRecovery()
	If _recovering || _claimBusy || _resettingProgress
		Return
	EndIf
	Int reservation = cfl_BodymorphActiveForm.GetValueInt()
	Int activeForm = ActiveFormId(reservation)
	If activeForm > 5
		Debug.Notification("End your Feral transformation in Feral before running Bodymorph recovery.")
		Return
	EndIf
	_recovering = true
	CancelPreview(true)
	StorageUtil.SetIntValue(PlayerRef, "BodymorphAlterations.Recovering", 1)
	DispelBodymorphSpells()
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If journal && journal.Pending() && !cfl_BodymorphRuntime.HasLiveForm()
		journal.Recover()
	EndIf
	; A fixed one-second wait used to invalidate slow finish handlers and strand stats.
	; WaitMenuMode also works while SkyUI is open. Never steal a live owner's lock.
	Int attempts = 0
	While (cfl_BodymorphActiveForm.GetValueInt() != 0 || (journal && journal.Pending())) && attempts < 120
		Utility.WaitMenuMode(0.25)
		attempts += 1
		If attempts == 20
			ReleaseAbandoned(reservation, journal)
		EndIf
		If attempts >= 12 && attempts % 8 == 0 && journal && !journal.Writing() && journal.Pending() && !cfl_BodymorphRuntime.HasLiveForm()
			journal.Recover()
		EndIf
	EndWhile
	If cfl_BodymorphActiveForm.GetValueInt() != 0 || (journal && (journal.Pending() || journal.Writing())) || cfl_BodymorphRuntime.HasLiveForm()
		StorageUtil.UnsetIntValue(PlayerRef, "BodymorphAlterations.Recovering")
		_recovering = false
		Debug.Notification("Cleanup has not finished. Close MCM, wait, and try recovery again; the lock was preserved.")
		Return
	EndIf
	ClearFormMorphs(false)
	RemoveTemporaryTattoos(false)
	SlaveTats.synchronize_tattoos(PlayerRef, true)
	StorageUtil.UnsetIntValue(PlayerRef, "BodymorphAlterations.Recovering")
	_recovering = false
	Debug.Notification("Bodymorph Alterations recovery complete.")
	Debug.Trace("[BodymorphAlterations][MCM] Recovery complete; active=" + cfl_BodymorphActiveForm.GetValueInt())
	ForcePageReset()
EndFunction

Function ReleaseAbandoned(Int aiReservation, cfl_BodymorphLedger akJournal)
	; Only the same orphaned reservation after the grace period. Never infer stat deltas.
	If !_recovering || _claimBusy || !akJournal || akJournal.Writing() || akJournal.Pending()
		Return
	EndIf
	Int kind = ActiveFormId(aiReservation)
	If kind >= 1 && kind <= 5 && !cfl_BodymorphRuntime.HasLiveForm() && cfl_BodymorphActiveForm.GetValueInt() == aiReservation
		cfl_BodymorphActiveForm.SetValue(0)
	EndIf
EndFunction

Function DispelBodymorphSpells()
	Int id = 1
	While id <= 5
		Spell practice = cfl_BodymorphPowers.LocalSpell(0xA60 + id)
		If practice
			PlayerRef.DispelSpell(practice)
		EndIf
		id += 1
	EndWhile
	If cfl_SpellDollform
		PlayerRef.DispelSpell(cfl_SpellDollform)
	EndIf
	If cfl_SpellHorseform
		PlayerRef.DispelSpell(cfl_SpellHorseform)
	EndIf
	If cfl_SpellCowform
		PlayerRef.DispelSpell(cfl_SpellCowform)
	EndIf
	If cfl_SpellRabbitform
		PlayerRef.DispelSpell(cfl_SpellRabbitform)
	EndIf
	If cfl_SpellTrollform
		PlayerRef.DispelSpell(cfl_SpellTrollform)
	EndIf
EndFunction

Function RestoreBaseHairColor()
	ColorForm baseHairColor = PlayerRef.GetActorBase().GetHairColor()
	If baseHairColor
		PO3_SKSEFunctions.SetHairColor(PlayerRef, baseHairColor)
	EndIf
EndFunction

Function ClearActiveLock()
	RunFormRecovery()
EndFunction

Bool Function CanRunDebugEdit()
	If _recovering || _claimBusy || _resettingProgress || cfl_BodymorphActiveForm.GetValueInt() != 0
		Debug.Notification("End the active transformation before editing its debug state.")
		Return false
	EndIf
	Return true
EndFunction

Function ClearFormMorphs(Bool abNotify = true)
	If abNotify && !CanRunDebugEdit()
		Return
	EndIf
	NiOverride.ClearBodyMorphKeys(PlayerRef, MorphKey)
	NiOverride.ClearBodyMorphKeys(PlayerRef, VisibleMorphKey)
	NiOverride.UpdateModelWeight(PlayerRef)
	If abNotify
		Debug.Notification("Bodymorph Alteration morphs cleared.")
	EndIf
EndFunction

Function ApplyDollformMorphTest()
	If !CanRunDebugEdit()
		Return
	EndIf
	Debug.Notification("Applying CURRENT Dollform morph test.")
	ClearFormMorphs(false)
	SetMorph("Breasts", 1.75)
	SetMorph("BreastsSH", 1.20)
	SetMorph("BreastsNewSH", 1.20)
	SetMorph("Butt", 1.30)
	SetMorph("Hips", 1.00)
	SetMorph("Thighs", 0.80)
	SetMorph("Waist", -0.80)
	SetMorph("Arms", -0.45)
	NiOverride.UpdateModelWeight(PlayerRef)
	PlayerRef.QueueNiNodeUpdate()
	Debug.Notification("CURRENT Dollform morph test applied.")
	ForcePageReset()
EndFunction

Function ApplyCowformMorphTest()
	If !CanRunDebugEdit()
		Return
	EndIf
	Debug.Notification("Applying CURRENT Cowform morph test.")
	ClearFormMorphs(false)
	SetMorph("Breasts", 2.50)
	SetMorph("BreastsSH", 1.75)
	SetMorph("BreastsNewSH", 1.75)
	SetMorph("DoubleMelon", 1.00)
	SetMorph("BreastsFantasy", 1.00)
	SetMorph("BreastGravity", 0.80)
	SetMorph("BreastGravity2", 0.80)
	SetMorph("BreastWidth", 0.90)
	SetMorph("Belly", 1.00)
	SetMorph("BigBelly", 0.80)
	SetMorph("PregnancyBelly", 0.75)
	SetMorph("BellyFrontUpFat_v2", 0.60)
	SetMorph("BellyFrontDownFat_v2", 0.60)
	SetMorph("BellySideUpFat_v2", 0.45)
	SetMorph("BellySideDownFat_v2", 0.45)
	SetMorph("BellyUnder_v2", 0.45)
	SetMorph("Hips", 0.80)
	SetMorph("Butt", 0.60)
	SetMorph("Thighs", 0.55)
	SetMorph("Waist", 0.35)
	SetMorph("Arms", 0.30)
	NiOverride.UpdateModelWeight(PlayerRef)
	PlayerRef.QueueNiNodeUpdate()
	Debug.Notification("CURRENT Cowform morph test applied.")
	ForcePageReset()
EndFunction

Function ReportCowformMorphState()
	Debug.Trace("[BodymorphAlterations][MCM] Cowform state active=" + cfl_BodymorphActiveForm.GetValueInt() + " tier=" + cfl_CowformMarkTier.GetValueInt() + " breasts=" + NiOverride.GetMorphValue(PlayerRef, "Breasts") + " breastsSH=" + NiOverride.GetMorphValue(PlayerRef, "BreastsSH") + " belly=" + NiOverride.GetMorphValue(PlayerRef, "Belly") + " pregnancyBelly=" + NiOverride.GetMorphValue(PlayerRef, "PregnancyBelly") + " hips=" + NiOverride.GetMorphValue(PlayerRef, "Hips") + " butt=" + NiOverride.GetMorphValue(PlayerRef, "Butt") + " nipples=" + NiOverride.GetMorphValue(PlayerRef, "NippleSize"))
	Debug.Notification("Cowform morph state written to Papyrus log.")
EndFunction

Function SetMorph(String asMorph, Float afValue)
	NiOverride.ClearBodyMorph(PlayerRef, asMorph, VisibleMorphKey)
	NiOverride.SetBodyMorph(PlayerRef, asMorph, VisibleMorphKey, PapyrusUtil.ClampFloat(afValue, -2.0, 3.0))
EndFunction

; Menus refresh immediately. Cleanup batches removals into one synchronization.
Function RefreshKeptMark(Int id, Bool syncNow = true)
	If id < 4 || id > 5
		Return
	EndIf
	String section = cfl_BodymorphRuntime.FormName(id)
	String mark = "Rabbitform Moon Mark"
	Int tint = 0xFFE8E2F6
	If id == 5
		mark = "Trollform Grayhide Brand"
		tint = 0xFF8A8F88
	EndIf
	SlaveTats.simple_remove_tattoo(PlayerRef, section, mark, false, true)
	If syncNow
		Int level = cfl_BodymorphRuntime.TierGlobal(id).GetValueInt()
		If level >= 1 && cfl_BodymorphRuntime.KeepMark(id)
			SlaveTats.simple_add_tattoo(PlayerRef, section, mark, tint, false, true, cfl_BodymorphRuntime.Opacity(id, PapyrusUtil.ClampFloat(0.35 + level * 0.15, 0.35, 0.95)))
		EndIf
		SlaveTats.synchronize_tattoos(PlayerRef, true)
	EndIf
EndFunction

Function RetireOldBrands(Bool fading = false)
	; Version 1 only handled Horseform and Cowform. Upgrade existing saves too.
	Int version = StorageUtil.GetIntValue(PlayerRef, "Bodymorph.BrandsRetired")
	If !fading && version >= 3
		Return
	EndIf
	Int owner = StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.Form")
	Int id = 4
	While id <= 5
		If (version < 3 || owner == id) && !cfl_BodymorphRuntime.KeepMark(id)
			RefreshKeptMark(id, false)
		EndIf
		id += 1
	EndWhile
	If version < 3
		StorageUtil.SetIntValue(PlayerRef, "Bodymorph.BrandsRetired", 3)
	EndIf
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Dollform Attunement", false, true)
	If fading || version < 1
		SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Horseform Seed Brand", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Cowform Milk Drops", false, true)
	EndIf
	If version < 1
		SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Strong Legs", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Burdened Hands", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Hoofbound Stride", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Perfect Courser", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "First Letdown", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Full Udder", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Barn Brand", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Perfect Dairy Cow", false, true)
	EndIf
	If version < 2
		SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Porcelain Lines", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Joint Seals", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Display Sigil", false, true)
		SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Perfect Doll Brand", false, true)
	EndIf
	If !fading
		SlaveTats.synchronize_tattoos(PlayerRef, true)
	EndIf
EndFunction

Function RemoveTemporaryTattoos(Bool abSynchronize = true)
	If abSynchronize && !CanRunDebugEdit()
		Return
	EndIf
	RetireOldBrands(true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform Cosmetics", "Doll Lip Tint", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform Cosmetics", "Doll Blush", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform Cosmetics", "Doll Hand Polish", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform Cosmetics", "Doll Foot Polish", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform Cosmetics", "Doll Mascara", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform Cosmetics", "Horse Hand Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform Cosmetics", "Horse Hoof Tint", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform Cosmetics", "Horse Body Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform Cosmetics", "Horse Stride Mark", false, true)
	cfl_BodymorphRuntime.ClearCowFur(PlayerRef)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform Cosmetics", "Cow Body Spots", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform Cosmetics", "Cow Udder Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform Cosmetics", "Cow Face Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform Cosmetics", "Cow Hand Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform Cosmetics", "Cow Hoof Tint", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform Cosmetics", "Cow Heavy Spots", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Rabbitform Cosmetics", "Rabbit Hip Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Rabbitform Cosmetics", "Rabbit Leap Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Trollform Cosmetics", "Troll Grayhide Patches", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Trollform Cosmetics", "Troll Stone Scars", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(PlayerRef, true)
		Debug.Notification("Temporary form tattoos removed.")
	EndIf
EndFunction

Function RemoveActiveFormTattoos(Bool abSynchronize = true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Dollform Attunement", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Horseform Seed Brand", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Cowform Milk Drops", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Rabbitform", "Rabbitform Moon Mark", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Trollform", "Trollform Grayhide Brand", false, true)
	If abSynchronize
		SlaveTats.synchronize_tattoos(PlayerRef, true)
	EndIf
EndFunction

Function RemoveProgressionTattoos()
	If !CanRunDebugEdit()
		Return
	EndIf
	RemoveActiveFormTattoos(false)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Porcelain Lines", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Joint Seals", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Display Sigil", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Perfect Doll Brand", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Strong Legs", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Burdened Hands", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Hoofbound Stride", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Perfect Courser", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "First Letdown", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Full Udder", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Barn Brand", false, true)
	SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Perfect Dairy Cow", false, true)
	SlaveTats.synchronize_tattoos(PlayerRef, true)
	Debug.Notification("Bodymorph progression tattoos removed.")
EndFunction

Function TestCowHorns()
	If !CanRunDebugEdit()
		Return
	EndIf
	Armor horns = GetCowHorns()
	If !horns
		Debug.Notification("TDN cow horns were not found.")
		Return
	EndIf
	If PlayerRef.GetItemCount(horns) <= 0
		PlayerRef.AddItem(horns, 1, true)
	EndIf
	PlayerRef.EquipItem(horns, false, true)
	PlayerRef.QueueNiNodeUpdate()
	Debug.Notification("TDN cow horns equipped for testing.")
EndFunction

Function RemoveCowHorns(Bool abNotify = true)
	If !CanRunDebugEdit()
		Return
	EndIf
	Armor horns = GetCowHorns()
	If !horns
		If abNotify
			Debug.Notification("TDN cow horns were not found.")
		EndIf
		Return
	EndIf
	If PlayerRef.IsEquipped(horns)
		PlayerRef.UnequipItem(horns, false, true)
	EndIf
	If abNotify
		Debug.Notification("TDN cow horns unequipped.")
	EndIf
EndFunction

Function ResetUseCounters()
	If !CanRunDebugEdit()
		Return
	EndIf
	cfl_DollformUseSeconds.SetValue(0.0)
	cfl_HorseformUseSeconds.SetValue(0.0)
	cfl_CowformUseSeconds.SetValue(0.0)
	cfl_RabbitformUseSeconds.SetValue(0.0)
	cfl_TrollformUseSeconds.SetValue(0.0)
	Debug.Notification("Bodymorph Alteration use counters reset.")
	ForcePageReset()
EndFunction

Function CycleMorphScale()
	Float current = cfl_BodymorphMorphScale.GetValue()
	If current < 0.75
		cfl_BodymorphMorphScale.SetValue(1.0)
	ElseIf current < 1.25
		cfl_BodymorphMorphScale.SetValue(1.5)
	ElseIf current < 1.75
		cfl_BodymorphMorphScale.SetValue(2.0)
	Else
		cfl_BodymorphMorphScale.SetValue(0.5)
	EndIf
	ForcePageReset()
EndFunction

Function CycleProgressionScale()
	Float current = cfl_BodymorphProgressionScale.GetValue()
	If current < 0.75
		cfl_BodymorphProgressionScale.SetValue(1.0)
	ElseIf current < 1.25
		cfl_BodymorphProgressionScale.SetValue(2.0)
	ElseIf current < 3.0
		cfl_BodymorphProgressionScale.SetValue(4.0)
	Else
		cfl_BodymorphProgressionScale.SetValue(0.5)
	EndIf
	ForcePageReset()
EndFunction

Armor Function GetCowHorns()
	Return Game.GetFormFromFile(0x0012E5, "TDNEquipableHorns.esp") as Armor
EndFunction

Bool Function CowHornsFound()
	If GetCowHorns()
		Return true
	EndIf
	Return false
EndFunction

Bool Function IsCowHornsEquipped()
	Armor horns = GetCowHorns()
	If horns && PlayerRef.IsEquipped(horns)
		Return true
	EndIf
	Return false
EndFunction

Bool Function MilkModFound()
	If Game.GetFormFromFile(0x00E209, "MilkModNEW.esp")
		Return true
	EndIf
	Return false
EndFunction

Bool Function FertilityModeFound()
	If Game.GetFormFromFile(0x000D62, "Fertility Mode 3 Fixes and Updates.esp")
		Return true
	EndIf
	Return false
EndFunction

String Function ActiveFormName()
	Int activeValue = cfl_BodymorphActiveForm.GetValueInt()
	Int activeForm = ActiveFormId(activeValue)
	String tokenText = ""
	If ActiveToken(activeValue) > 0
		tokenText = " #" + (ActiveToken(activeValue) as String)
	EndIf
	If activeForm == 1
		Return "Dollform" + tokenText
	ElseIf activeForm == 2
		Return "Horseform" + tokenText
	ElseIf activeForm == 3
		Return "Cowform" + tokenText
	ElseIf activeForm == 4
		Return "Rabbitform" + tokenText
	ElseIf activeForm == 5
		Return "Trollform" + tokenText
	ElseIf activeForm == 101
		Return "Feral Wolf"
	ElseIf activeForm == 102
		Return "Feral Sabre Cat"
	ElseIf activeForm == 103
		Return "Feral Bear"
	ElseIf activeForm == 104
		Return "Feral Skeever"
	ElseIf activeForm == 105
		Return "Feral Spider"
	ElseIf activeForm == 106
		Return "Feral Mudcrab"
	ElseIf activeForm == 107
		Return "Feral Stag"
	ElseIf activeForm == 108
		Return "Feral Troll"
	EndIf
	Return "None"
EndFunction

String Function ActiveTokenStatus()
	Int activeValue = cfl_BodymorphActiveForm.GetValueInt()
	Return (ActiveFormId(activeValue) as String) + "/" + (ActiveToken(activeValue) as String)
EndFunction

String Function RecoveryStatus()
	If cfl_BodymorphActiveForm.GetValueInt() != 0
		Return "active"
	EndIf
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If journal && journal.Pending()
		Return "Journal needs recovery"
	EndIf
	If HasMorphResidue()
		Return "morph residue"
	EndIf
	Return "clean"
EndFunction

String Function MorphResidueStatus()
	If HasMorphResidue()
		Return "present"
	EndIf
	Return "clear"
EndFunction

Bool Function HasMorphResidue()
	If NiOverride.GetBodyMorph(PlayerRef, "Breasts", MorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Breasts", VisibleMorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Butt", MorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Butt", VisibleMorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Hips", MorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Hips", VisibleMorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Thighs", MorphKey) != 0.0
		Return true
	EndIf
	If NiOverride.GetBodyMorph(PlayerRef, "Thighs", VisibleMorphKey) != 0.0
		Return true
	EndIf
	Return false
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

String Function FormatSeconds(GlobalVariable akGlobal)
	If !akGlobal
		Return "missing"
	EndIf

	Int seconds = akGlobal.GetValueInt()
	Int minutes = seconds / 60
	Int remainder = seconds - (minutes * 60)
	Return (minutes as String) + "m " + (remainder as String) + "s"
EndFunction

String Function FormatFloat(Float afValue)
	Int scaled = (afValue * 100.0) as Int
	Int whole = scaled / 100
	Int frac = scaled - (whole * 100)
	If frac < 0
		frac = -frac
	EndIf
	String signText = ""
	If scaled < 0 && whole == 0
		signText = "-"
	EndIf
	If frac < 10
		Return signText + (whole as String) + ".0" + (frac as String)
	EndIf
	Return signText + (whole as String) + "." + (frac as String)
EndFunction

; aiForm 0 means all five. Hold the cast guard and lesson guard for the complete
; transaction, including latent tattoo synchronization. Never reset a live owner.
Bool Function ResetFormProgression(Int aiForm = 0)
    If aiForm < 0 || aiForm > 5 || _claimBusy || _recovering || _resettingProgress
        Return false
    EndIf
    _claimBusy = true
    _resettingProgress = true
    cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
    If !journal || !journal.IsRunning() || cfl_BodymorphActiveForm.GetValueInt() != 0 || StorageUtil.GetIntValue(PlayerRef, "BodymorphAlterations.Recovering") != 0 || cfl_BodymorphRuntime.HasLiveForm() || journal.Pending()
        _resettingProgress = false
        _claimBusy = false
        Debug.Notification("End all transformations and complete form recovery before resetting progression.")
        Return false
    EndIf
    If !journal.EnterLesson()
        _resettingProgress = false
        _claimBusy = false
        Debug.Notification("A Bodymorph lesson is being updated. Try the reset again shortly.")
        Return false
    EndIf
    Int first = aiForm
    Int last = aiForm
    If aiForm == 0
        first = 1
        last = 5
    EndIf
    ; Validate the complete range before changing any form.
    Int formId = first
    While formId <= last
        If !cfl_BodymorphRuntime.FormSpell(formId) || !cfl_BodymorphRuntime.TierGlobal(formId) || !cfl_BodymorphRuntime.UseGlobal(formId) || !Game.GetFormFromFile(0x000910 + formId, "Dollform.esp") || !Game.GetFormFromFile(0x000920 + formId, "Dollform.esp")
            journal.LeaveLesson()
            _resettingProgress = false
            _claimBusy = false
            Debug.Notification("Required Bodymorph records are missing. Progression was not reset.")
            Return false
        EndIf
        formId += 1
    EndWhile
    CancelPreview(true)
    formId = first
    While formId <= last
        Spell power = cfl_BodymorphRuntime.FormSpell(formId)
        PlayerRef.RemoveSpell(power)
        cfl_BodymorphRuntime.TierGlobal(formId).SetValue(0.0)
        cfl_BodymorphRuntime.UseGlobal(formId).SetValue(0.0)
        StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.Activity." + formId)
        StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.Trial." + formId)
        StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.Ready." + formId)
        cfl_BodymorphOptions.Forget(PlayerRef, formId)
        If formId == 2
            StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.Freight")
        ElseIf formId == 3
            StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.Produced")
            StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.Reserves")
        ElseIf formId == 5
            StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.RestUntil")
        EndIf
        StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.TrainingStart." + formId)
        StorageUtil.UnsetIntValue(PlayerRef, "Bodymorph.Training." + formId)
        GlobalVariable ready = Game.GetFormFromFile(0x000910 + formId, "Dollform.esp") as GlobalVariable
        ready.SetValue(0.0)
        cfl_BodymorphRuntime.UpdateLessonCounter(formId, true)
        journal.SetObjectiveCompleted(formId * 10, false)
        journal.SetObjectiveFailed(formId * 10, false)
        journal.SetObjectiveDisplayed(formId * 10, false)
        journal.SetObjectiveCompleted((formId * 10) + 1, false)
        journal.SetObjectiveFailed((formId * 10) + 1, false)
        journal.SetObjectiveDisplayed((formId * 10) + 1, false)
        RemoveResetFormMarks(formId)
        cfl_BodymorphDescriptions.Refresh(formId, 0)
        formId += 1
    EndWhile
    cfl_BodymorphRuntime.SyncMentor(journal, PlayerRef)
    SlaveTats.synchronize_tattoos(PlayerRef, true)
    StorageUtil.UnsetIntValue(PlayerRef, "Bodymorph.Graduate")
    NiOverride.UpdateModelWeight(PlayerRef)
    journal.LeaveLesson()
    cfl_BodymorphOptions.Research(PlayerRef)
    _resettingProgress = false
    _claimBusy = false
    If aiForm == 0
        Debug.Notification("All five Bodymorph forms reset. Speak to Tolfdir to begin again.")
    Else
        Debug.Notification(cfl_BodymorphRuntime.FormName(aiForm) + " reset. Speak to Tolfdir to begin again.")
    EndIf
    Return true
EndFunction

Function RemoveResetFormMarks(Int aiForm)
    If !_resettingProgress
        Return
    EndIf
    If aiForm == 1
        SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Dollform Attunement", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Porcelain Lines", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Joint Seals", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Display Sigil", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Dollform", "Perfect Doll Brand", false, true)
    ElseIf aiForm == 2
        SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Horseform Seed Brand", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Strong Legs", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Burdened Hands", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Hoofbound Stride", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Horseform", "Perfect Courser", false, true)
    ElseIf aiForm == 3
        SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Cowform Milk Drops", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "First Letdown", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Full Udder", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Barn Brand", false, true)
        SlaveTats.simple_remove_tattoo(PlayerRef, "Cowform", "Perfect Dairy Cow", false, true)
    ElseIf aiForm == 4
        SlaveTats.simple_remove_tattoo(PlayerRef, "Rabbitform", "Rabbitform Moon Mark", false, true)
    ElseIf aiForm == 5
        SlaveTats.simple_remove_tattoo(PlayerRef, "Trollform", "Trollform Grayhide Brand", false, true)
    EndIf
EndFunction

Bool Function DrawFeaturePage(String asPage)
	If asPage != Pages[4] && asPage != Pages[5] && asPage != Pages[6] && asPage != Pages[7] && asPage != Pages[8]
		Return false
	EndIf
	_selectedForm = PapyrusUtil.ClampInt(_selectedForm, 1, 5)
	_selectFormOption = AddTextOption("Selected form", cfl_BodymorphRuntime.FormName(_selectedForm))
	If asPage == Pages[8]
		DrawFieldTests()
		Return true
	ElseIf asPage == Pages[4]
		_formEnabledOption = AddToggleOption("Allow this form", cfl_BodymorphRuntime.Enabled(_selectedForm, "Enabled"))
		_featureNames = StringUtil.Split("Hair|Tattoos|Horns|Restrictions|Aura|FX|SGO|MME|Blend|Warning|Supplements|Signature|Technique", "|")
		_featureOptions = New Int[13]
		Int i = 0
		While i < _featureNames.Length
			Int flags = OPTION_FLAG_NONE
			If (_featureNames[i] == "Supplements" && _selectedForm != 3) || (_featureNames[i] == "Restrictions" && _selectedForm == 4) || (_featureNames[i] == "Horns" && _selectedForm != 3) || (_featureNames[i] == "Aura" && _selectedForm > 3) || (_featureNames[i] == "SGO" && _selectedForm != 3 && _selectedForm != 4) || (_featureNames[i] == "MME" && _selectedForm != 3)
				flags = OPTION_FLAG_DISABLED
			EndIf
			String label = _featureNames[i]
			If label == "FX"
				label = "Transformation particles"
			ElseIf label == "Blend"
				label = "Gradual transformation"
			ElseIf label == "Aura" && _selectedForm == 2
				label = "Attraction to horses"
			ElseIf label == "Aura" && _selectedForm == 3
				label = "Attraction to cows"
			ElseIf label == "Technique"
				String[] techniques = StringUtil.Split("Aim Captivate|Second Wind charge|Heal targeted follower|Higher jumps|Stamina on melee block", "|")
				label = techniques[_selectedForm - 1]
			ElseIf label == "Supplements"
				label = "MME lactacid from tier 2"
			ElseIf label == "Warning"
				label = "Warn before expiry"
			EndIf
			If _selectedForm == 3 && label == "Horns"
				label = "TDN horns without cow ears"
			EndIf
			If _selectedForm == 4 && label == "Horns"
				; Use the otherwise inactive horn row for Rabbitform's head part.
				Int style = cfl_BodymorphRuntime.VieraStyle()
				String choice = "Off"
				flags = OPTION_FLAG_NONE
				If !Game.IsPluginInstalled("ChooeyVieraEarsEdit.esp")
					choice = "Mod unavailable"
					flags = OPTION_FLAG_DISABLED
				ElseIf style == 1
					choice = "Standard"
				ElseIf style == 2
					choice = "SMP"
				ElseIf style == 3
					choice = "Short SMP"
				ElseIf style == 4
					choice = "Grow at tier 2"
				EndIf
				_vieraOption = AddTextOption("Viera ears", choice, flags)
				_featureOptions[i] = _vieraOption
			Else
				_featureOptions[i] = AddToggleOption(label, cfl_BodymorphRuntime.Enabled(_selectedForm, _featureNames[i]), flags)
			EndIf
			i += 1
		EndWhile
		String[] shades = StringUtil.Split("Form default|Pink|Chestnut|Cream|Silver|Slate", "|")
		_shadeOption = AddTextOption("Hair color", shades[cfl_BodymorphRuntime.HairShade(_selectedForm)])
		_masterShadeOption = -1
		If cfl_BodymorphRuntime.TierGlobal(_selectedForm).GetValueInt() >= 4
			shades[0] = "Use hair color"
			_masterShadeOption = AddTextOption("Tier 4 hair", shades[cfl_BodymorphRuntime.MasterShade(_selectedForm)])
		EndIf
		If _selectedForm >= 4
			_keepMarkOption = AddToggleOption("Keep mark after fading", cfl_BodymorphRuntime.KeepMark(_selectedForm))
		ElseIf _selectedForm == 1
			_makeupOption = AddToggleOption("Blush and lip tint", cfl_BodymorphRuntime.Enabled(1, "Makeup"))
		EndIf
		SetCursorPosition(1)
		AddHeaderOption("Appearance and feedback")
		String[] strengths = StringUtil.Split("Soft|Normal|Bold", "|")
		_strengthOption = AddTextOption("Tattoo intensity", strengths[Intensity("TattooStrength")])
		If _selectedForm == 1
			String[] makeups = StringUtil.Split("Rose|Peach|Crimson|Plum", "|")
			String[] polish = StringUtil.Split("Pink|Red|Berry|Black", "|")
			_faceStrengthOption = AddTextOption("Makeup intensity", strengths[Intensity("MakeupStrength")])
			_lipOption = AddTextOption("Blush and lip color", makeups[cfl_BodymorphRuntime.Palette(1, "Lips")])
			_nailsOption = AddTextOption("Nail polish", polish[cfl_BodymorphRuntime.Palette(1, "Nails")])
		ElseIf _selectedForm == 2
			_animalEarsOption = AddToggleOption("Horse ears", cfl_BodymorphRuntime.Enabled(2, "HorseEars"))
			_tailOption = AddToggleOption("Horse tail", cfl_BodymorphRuntime.Enabled(2, "HorseTail"))
		ElseIf _selectedForm == 3
			_animalEarsOption = AddToggleOption("Cow ears with horns", cfl_BodymorphRuntime.Enabled(3, "CowEars"))
			String mmeMode = "Observe"
			If cfl_BodymorphRuntime.MMEAssisted()
				mmeMode = "Assisted"
			EndIf
			_mmeModeOption = AddTextOption("MME mode (when enabled)", mmeMode)
			_mmeEnrollOption = AddToggleOption("Allow MME registration", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.MMEEnroll", 1) == 1)
			AddTextOption("Registration persists after fade", "MME manages removal", OPTION_FLAG_DISABLED)
			If cfl_BodymorphRuntime.CowPack()
				If cfl_BodymorphRuntime.CowFurAvailable()
					_cowFurOption = AddToggleOption("Progressive fur", cfl_BodymorphRuntime.Enabled(3, "CowFur"))
				EndIf
				_cowTailOption = AddToggleOption("Tail (tier 1)", cfl_BodymorphRuntime.Enabled(3, "CowTail"))
				_cowBellOption = AddToggleOption("Cowbell (tier 2)", cfl_BodymorphRuntime.Enabled(3, "CowBell"))
				_cowUdderOption = AddToggleOption("Udder (tier 2, no top)", cfl_BodymorphRuntime.Setting(3, "CowUdder", 0.0) > 0.5)
				_cowRingOption = AddToggleOption("Nose ring (tier 3)", cfl_BodymorphRuntime.Enabled(3, "CowRing"))
				_cowLongOption = AddToggleOption("Long horns (tier 3)", cfl_BodymorphRuntime.Enabled(3, "CowLongHorns"))
				_cowHoovesOption = AddToggleOption("Hooves (tier 4, barefoot)", cfl_BodymorphRuntime.Enabled(3, "CowHooves"))
			EndIf
			String[] spots = StringUtil.Split("Classic|Chestnut|Charcoal|Cream", "|")
			_spotsOption = AddTextOption("Coat color", spots[cfl_BodymorphRuntime.Palette(3, "Spots")])
		ElseIf _selectedForm == 4
			_fmObserveOption = AddToggleOption("Private FM recovery notes", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.FM.Observe") == 1)
		EndIf
		If _selectedForm == 1 || _selectedForm == 4 || _selectedForm == 5
			String eyeName = "Crystal eyes"
			If _selectedForm == 4
				eyeName = "Soft pink eyes"
				_tailOption = AddToggleOption("Fluffy rabbit tail", cfl_BodymorphRuntime.Enabled(4, "RabbitTail"))
			ElseIf _selectedForm == 5
				eyeName = "Glowing amber eyes"
			EndIf
			_eyesOption = AddToggleOption(eyeName, cfl_BodymorphRuntime.Enabled(_selectedForm, "FormEyes"))
			If _selectedForm != 4
				String skinName = "Porcelain skin tint"
				If _selectedForm == 5
					skinName = "Grey-green skin tint"
				EndIf
				_toneOption = AddToggleOption(skinName, cfl_BodymorphRuntime.Enabled(_selectedForm, "FormTone"))
			EndIf
		EndIf
		_tierLookOption = -1
		If _selectedForm == 2
			_tierLookOption = AddToggleOption("Tail grows with tier", cfl_BodymorphRuntime.Enabled(2, "TierLook"))
		ElseIf _selectedForm == 1 || _selectedForm == 5
			_tierLookOption = AddToggleOption("Tint deepens with tier", cfl_BodymorphRuntime.Enabled(_selectedForm, "TierLook"))
		EndIf
		_soundsOption = AddToggleOption("Form and power sounds", cfl_BodymorphRuntime.SoundEnabled(_selectedForm))
		_summaryOption = AddToggleOption("Practice summary", cfl_BodymorphRuntime.Enabled(_selectedForm, "Summary"))
		_readyOption = AddToggleOption("Power ready alert", cfl_BodymorphRuntime.Enabled(_selectedForm, "ReadyNotice"))
		AddHeaderOption("Shared settings")
		_restoreOption = AddToggleOption("Restore displaced clothing", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Reequip") == 1)
		_restOption = AddToggleOption("Troll recovery (1 game hour)", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.TrollRest", 1) == 1)
		AddTextOption("Troll recovery left", Math.Ceiling(cfl_BodymorphJourney.RestLeft()) + " game minutes", OPTION_FLAG_DISABLED)
		AddTextOption("Change settings between casts", "", OPTION_FLAG_DISABLED)
	ElseIf asPage == Pages[5]
		_regionNames = StringUtil.Split("Strength|Bust|Belly|Muscle|Legs|Hips|Waist|Arms|Tier0|Tier1|Tier2|Tier3|Tier4", "|")
		_softOverlapOption = AddToggleOption("Soften bust and belly overlap", cfl_BodymorphRuntime.Setting(_selectedForm, "SoftOverlap", 0.0) > 0.5)
		_regionOptions = New Int[13]
		Int i = 0
		While i < _regionNames.Length
			String sliderLabel = _regionNames[i]
			If i >= 8
				sliderLabel = "Tier " + (i - 8) + " strength"
			EndIf
			_regionOptions[i] = AddSliderOption(sliderLabel, SliderValue(i), "{1}x")
			i += 1
		EndWhile
		SetCursorPosition(1)
		String previewLevel = "Form defaults"
		If _previewTier >= 0
			previewLevel = "Tier " + _previewTier
		EndIf
		_previewTierButton = AddTextOption("Edit and preview", previewLevel)
		_inheritButton = AddTextOption("Clear tier overrides", "Inherit")
		_previewOption = AddTextOption("Preview appearance only", "8 seconds")
		_resetSettingsOption = AddTextOption("Reset selected form", "Defaults")
		_saveSettingsOption = AddTextOption("Save selected form preset", "Save")
		_loadSettingsOption = AddTextOption("Load selected form preset", "Load")
	ElseIf asPage == Pages[6]
		GlobalVariable tier = cfl_BodymorphRuntime.TierGlobal(_selectedForm)
		AddTextOption("Current tier", tier.GetValueInt() as String, OPTION_FLAG_DISABLED)
		Float nextFactor = cfl_BodymorphRuntime.AlterationFactor(PlayerRef)
		AddTextOption("Next cast at Alteration " + (PlayerRef.GetBaseActorValue("Alteration") as Int), (Math.Floor(nextFactor * 100.0 + 0.5) as String) + "% bonuses", OPTION_FLAG_DISABLED)
		If _selectedForm == 1
			AddTextOption("Trade in Dollform", "5% better prices", OPTION_FLAG_DISABLED)
		ElseIf _selectedForm == 2
			AddTextOption("Walk on foot", "+2 Stamina per second", OPTION_FLAG_DISABLED)
		ElseIf _selectedForm == 3
			AddTextOption("Drink milk", "Extra 0.6 reserve", OPTION_FLAG_DISABLED)
		ElseIf _selectedForm == 4
			AddTextOption("Sneak", "+1.5 Stamina per second", OPTION_FLAG_DISABLED)
		ElseIf _selectedForm == 5
			AddTextOption("Incoming stagger", "25% less", OPTION_FLAG_DISABLED)
		EndIf
		AddTextOption("How to level up", "Stay transformed to advance", OPTION_FLAG_DISABLED)
		AddTextOption("Active use", FormatSeconds(cfl_BodymorphRuntime.UseGlobal(_selectedForm)), OPTION_FLAG_DISABLED)
		AddTextOption("Next tier", NextTierStatus(_selectedForm), OPTION_FLAG_DISABLED)
		AddTextOption("Activity", cfl_BodymorphRuntime.ActivityName(_selectedForm), OPTION_FLAG_DISABLED)
		AddTextOption("Activity points", FormatFloat(cfl_BodymorphRuntime.Activity(_selectedForm)), OPTION_FLAG_DISABLED)
		AddTextOption("Mentor lesson", cfl_BodymorphRuntime.TrainingStatus(_selectedForm), OPTION_FLAG_DISABLED)
		_activityBonusOption = AddToggleOption("Activities accelerate attunement", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.ActivityBonuses", 1) == 1)
		_quietProgressOption = AddToggleOption("Quiet practice progress", cfl_BodymorphRuntime.QuietProgress())
		_activityGateOption = AddToggleOption("Activity gates and mastery trial", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.ActivityGates", 1) == 1)
		AddTextOption("Tier 2 / 3 / 4 activity gates", "30 / 60 / 90 points", OPTION_FLAG_DISABLED)
        SetCursorPosition(1)
        AddHeaderOption("Field notebook (latest five)")
		Int noteIndex = 0
		While noteIndex < 5
			String note = cfl_BodymorphRuntime.FieldNote(noteIndex)
			If note != ""
				AddTextOption(note, "", OPTION_FLAG_DISABLED)
			EndIf
			noteIndex += 1
		EndWhile
        AddHeaderOption("Tier 4 reward")
		AddTextOption("Form perk", cfl_BodymorphJourney.Perk(_selectedForm), OPTION_FLAG_DISABLED)
		If cfl_BodymorphJourney.Gates() && tier.GetValueInt() < 4
			AddTextOption("Challenge from tier 3", cfl_BodymorphJourney.Trial(_selectedForm), OPTION_FLAG_DISABLED)
			Float goal = cfl_BodymorphJourney.Goal(_selectedForm)
			AddTextOption("Challenge progress", FormatFloat(PapyrusUtil.ClampFloat(cfl_BodymorphJourney.Progress(_selectedForm), 0.0, goal)) + " / " + (goal as Int), OPTION_FLAG_DISABLED)
		EndIf
		If _selectedForm == 2
			If cfl_BodymorphJourney.DeliveryReady(PlayerRef)
				AddTextOption("Sale bonus ready (+5)", "Sell any item in Horseform", OPTION_FLAG_DISABLED)
				AddTextOption("Close barter with", "More gold than at start", OPTION_FLAG_DISABLED)
			Else
				AddTextOption("Distance at 50%+ load", (PapyrusUtil.ClampFloat(StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Freight"), 0.0, 12000.0) as Int) + " / 12000", OPTION_FLAG_DISABLED)
				AddTextOption("Then sell any item", "Net gold gain earns +5", OPTION_FLAG_DISABLED)
			EndIf
		ElseIf _selectedForm == 3
			Int uniformCount = cfl_BodymorphJourney.UniformPieces(PlayerRef)
			AddTextOption("MilkMaid body / apron", "+" + (25 * uniformCount) + "% points and reserves", OPTION_FLAG_DISABLED)
			AddTextOption("Eat or drink", "2 base points every 30s", OPTION_FLAG_DISABLED)
			String cowRate = "1 point per 12s"
			If uniformCount == 1
				cowRate = "1.25 points per 12s"
			ElseIf uniformCount == 2
				cowRate = "1.5 points per 12s"
			EndIf
			AddTextOption("Dairy reserves", FormatFloat(StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Reserves")) + " / 3", OPTION_FLAG_DISABLED)
			AddTextOption("Milk produced", FormatFloat(StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Produced")), OPTION_FLAG_DISABLED)
			If cfl_BodymorphRuntime.ActiveForm() == 3
				If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.MMEReady") == 1
					AddTextOption("MME milk stored", FormatFloat(MME_Storage.getMilkCurrent(PlayerRef)), OPTION_FLAG_DISABLED)
				EndIf
				Float delay = cfl_BodymorphRuntime.CowDelay(PlayerRef, StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Dry"))
				If cfl_BodymorphPowers.Practice(PlayerRef)
					AddTextOption("Time out of combat", "Rehearsal only", OPTION_FLAG_DISABLED)
				ElseIf PlayerRef.IsInCombat()
					AddTextOption("Time out of combat", "Paused in combat", OPTION_FLAG_DISABLED)
				ElseIf delay > 0.0
					AddTextOption("Time out of combat", "Starts in " + Math.Ceiling(delay) + "s without milk", OPTION_FLAG_DISABLED)
				Else
					AddTextOption("Time out of combat", cowRate, OPTION_FLAG_DISABLED)
				EndIf
			Else
				AddTextOption("Time out of combat", cowRate, OPTION_FLAG_DISABLED)
				AddTextOption("Delay after milk production", "36s out of combat", OPTION_FLAG_DISABLED)
			EndIf
		EndIf
		AddHeaderOption("Restart acquisition / progression")
        Int resetFlags = OPTION_FLAG_NONE
        cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
        If _recovering || _claimBusy || _resettingProgress || cfl_BodymorphActiveForm.GetValueInt() != 0 || (journal && journal.Pending())
            resetFlags = OPTION_FLAG_DISABLED
        EndIf
        _resetSelectedProgressOption = AddTextOption("Reset selected form progression", "Reset...", resetFlags)
        _resetAllProgressOption = AddTextOption("Reset all five forms", "Reset...", resetFlags)
        AddTextOption("Unlearns powers and restarts lessons", "Confirmation required", OPTION_FLAG_DISABLED)
	Else
		AddTextOption("Soulgem Oven", (cfl_BodymorphSGO.API() != None) as String, OPTION_FLAG_DISABLED)
		AddTextOption("Rabbit SGO gem growth", "+25% + 10% per tier", OPTION_FLAG_DISABLED)
		AddTextOption("Cow SGO milk production", "+25% + 10% per tier", OPTION_FLAG_DISABLED)
		AddTextOption("Conception follows SGO settings", "", OPTION_FLAG_DISABLED)
		AddTextOption("SGO milking and gem birth", "Activity events", OPTION_FLAG_DISABLED)
		String mmeStatus = "Not installed"
		If MilkModFound()
			If !cfl_BodymorphRuntime.Enabled(3, "MME")
				mmeStatus = "Disabled"
			ElseIf cfl_BodymorphRuntime.ActiveForm() == 3
				If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.MMEReady") == 1
					mmeStatus = "Registered"
				Else
					mmeStatus = "Not registered or quest unavailable"
				EndIf
			Else
				mmeStatus = "Available; check during Cowform"
			EndIf
		EndIf
		AddTextOption("Milk Mod Economy", mmeStatus, OPTION_FLAG_DISABLED)
		String fmStatus = "Not installed"
		If Game.IsPluginInstalled("Fertility Mode 3 Fixes and Updates.esp")
			fmStatus = "Off"
			If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.FM.Observe") == 1
				fmStatus = "Observing visible widget"
			EndIf
		EndIf
		AddTextOption("FM recovery notes", fmStatus, OPTION_FLAG_DISABLED)
		AddTextOption("Provider toggles are on Forms", "", OPTION_FLAG_DISABLED)
	EndIf
	Return true
EndFunction

Bool Function FeatureOptionSelect(Int aiOption)
	If CurrentPage != Pages[4] && CurrentPage != Pages[5] && CurrentPage != Pages[6] && CurrentPage != Pages[7] && CurrentPage != Pages[8]
		Return false
	EndIf
	If aiOption == _selectFormOption
		_previewTier = -1
		_selectedForm += 1
		If _selectedForm > 5
			_selectedForm = 1
		EndIf
		ForcePageReset()
		Return true
	EndIf
	If CurrentPage == Pages[8] && aiOption == _endTest
		EndRehearsal()
		ForcePageReset()
		Return true
	EndIf
	If !CanRunDebugEdit()
		Return true
	EndIf
	If CurrentPage == Pages[8]
		FieldSelect(aiOption)
	ElseIf CurrentPage == Pages[4]
		If aiOption == _restoreOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.Reequip", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Reequip"))
		ElseIf aiOption == _restOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.TrollRest", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.TrollRest", 1))
		ElseIf aiOption == _formEnabledOption
			ToggleSetting("Enabled")
		ElseIf (_selectedForm == 1 || _selectedForm == 4 || _selectedForm == 5) && aiOption == _eyesOption
			ToggleSetting("FormEyes")
		ElseIf (_selectedForm == 1 || _selectedForm == 5) && aiOption == _toneOption
			ToggleSetting("FormTone")
		ElseIf _selectedForm == 2 && aiOption == _animalEarsOption
			ToggleSetting("HorseEars")
		ElseIf _selectedForm == 3 && aiOption == _animalEarsOption
			ToggleSetting("CowEars")
		ElseIf _selectedForm == 3 && aiOption == _mmeModeOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.MMEObserve", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.MMEObserve"))
		ElseIf _selectedForm == 3 && aiOption == _mmeEnrollOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.MMEEnroll", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.MMEEnroll", 1))
		ElseIf _selectedForm == 4 && aiOption == _fmObserveOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.FM.Observe", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.FM.Observe"))
			SendModEvent("BodymorphFMSettings")
		ElseIf _selectedForm == 3 && aiOption == _cowFurOption && cfl_BodymorphRuntime.CowFurAvailable()
			ToggleSetting("CowFur")
		ElseIf _selectedForm == 3 && aiOption == _cowTailOption && cfl_BodymorphRuntime.CowPack()
			ToggleSetting("CowTail")
		ElseIf _selectedForm == 3 && aiOption == _cowBellOption && cfl_BodymorphRuntime.CowPack()
			ToggleSetting("CowBell")
		ElseIf _selectedForm == 3 && aiOption == _cowRingOption && cfl_BodymorphRuntime.CowPack()
			ToggleSetting("CowRing")
		ElseIf _selectedForm == 3 && aiOption == _cowLongOption && cfl_BodymorphRuntime.CowPack()
			ToggleSetting("CowLongHorns")
		ElseIf _selectedForm == 3 && aiOption == _cowHoovesOption && cfl_BodymorphRuntime.CowPack()
			ToggleSetting("CowHooves")
		ElseIf _selectedForm == 3 && aiOption == _cowUdderOption && cfl_BodymorphRuntime.CowPack()
			cfl_BodymorphRuntime.SetSetting(3, "CowUdder", 1.0 - ((cfl_BodymorphRuntime.Setting(3, "CowUdder", 0.0) > 0.5) as Int))
		ElseIf _selectedForm == 2 && aiOption == _tailOption
			ToggleSetting("HorseTail")
		ElseIf _selectedForm == 4 && aiOption == _tailOption
			ToggleSetting("RabbitTail")
		ElseIf _tierLookOption >= 0 && aiOption == _tierLookOption
			ToggleSetting("TierLook")
		ElseIf aiOption == _soundsOption
			cfl_BodymorphRuntime.SetSetting(_selectedForm, "Sounds", 1.0 - ((cfl_BodymorphRuntime.SoundEnabled(_selectedForm) as Int) as Float))
		ElseIf aiOption == _summaryOption
			ToggleSetting("Summary")
		ElseIf aiOption == _readyOption
			ToggleSetting("ReadyNotice")
		ElseIf aiOption == _strengthOption
			cfl_BodymorphRuntime.SetSetting(_selectedForm, "TattooStrength", ((Intensity("TattooStrength") + 1) % 3) as Float)
			If cfl_BodymorphRuntime.KeepMark(_selectedForm)
				RefreshKeptMark(_selectedForm)
			EndIf
		ElseIf _selectedForm == 1 && aiOption == _faceStrengthOption
			cfl_BodymorphRuntime.SetSetting(1, "MakeupStrength", ((Intensity("MakeupStrength") + 1) % 3) as Float)
		ElseIf _selectedForm == 1 && aiOption == _lipOption
			NextPalette("Lips")
		ElseIf _selectedForm == 1 && aiOption == _nailsOption
			NextPalette("Nails")
		ElseIf _selectedForm == 3 && aiOption == _spotsOption
			NextPalette("Spots")
		ElseIf _masterShadeOption >= 0 && aiOption == _masterShadeOption
			cfl_BodymorphRuntime.SetSetting(_selectedForm, "MasterShade", ((cfl_BodymorphRuntime.MasterShade(_selectedForm) + 1) % 6) as Float)
		ElseIf aiOption == _shadeOption
			cfl_BodymorphRuntime.SetSetting(_selectedForm, "HairShade", ((cfl_BodymorphRuntime.HairShade(_selectedForm) + 1) % 6) as Float)
		ElseIf _selectedForm == 1 && aiOption == _makeupOption
			ToggleSetting("Makeup")
		ElseIf _selectedForm >= 4 && aiOption == _keepMarkOption
			If cfl_BodymorphRuntime.Enabled(_selectedForm, "Tattoos")
				cfl_BodymorphRuntime.SetSetting(_selectedForm, "KeepMark", 1.0 - cfl_BodymorphRuntime.Setting(_selectedForm, "KeepMark", 0.0))
				RefreshKeptMark(_selectedForm)
			Else
				Debug.Notification("Enable Tattoos first.")
			EndIf
		ElseIf _selectedForm == 4 && aiOption == _vieraOption
			cfl_BodymorphRuntime.SetSetting(4, "VieraEars", ((cfl_BodymorphRuntime.VieraStyle() + 1) % 5) as Float)
		Else
			Int i = _featureOptions.Find(aiOption)
			If i >= 0
				If _featureNames[i] == "FX"
					; Split the old combined setting without changing its audio preference.
					cfl_BodymorphRuntime.SetSetting(_selectedForm, "Sounds", (cfl_BodymorphRuntime.SoundEnabled(_selectedForm) as Int) as Float)
				EndIf
				ToggleSetting(_featureNames[i])
				If _featureNames[i] == "Tattoos"
					RefreshKeptMark(_selectedForm)
				EndIf
			EndIf
		EndIf
	ElseIf CurrentPage == Pages[5]
		If aiOption == _softOverlapOption
			cfl_BodymorphRuntime.SetSetting(_selectedForm, "SoftOverlap", 1.0 - ((cfl_BodymorphRuntime.Setting(_selectedForm, "SoftOverlap", 0.0) > 0.5) as Int))
			ForcePageReset()
			Return true
		EndIf
		If aiOption == _previewTierButton
			_previewTier += 1
			If _previewTier > 4
				_previewTier = -1
			EndIf
		ElseIf aiOption == _inheritButton
			If _previewTier >= 0
				CancelPreview()
				cfl_BodymorphRuntime.TierPreset(_selectedForm, 0, _previewTier)
			Else
				Debug.Notification("Choose a tier in Edit and preview first.")
			EndIf
		ElseIf aiOption == _previewOption
			CancelPreview(true)
			Int tier = cfl_BodymorphRuntime.TierGlobal(_selectedForm).GetValueInt()
			If _previewTier >= 0
				tier = _previewTier
			EndIf
			cfl_BodymorphRuntime.ApplyPreset(PlayerRef, _selectedForm, tier, cfl_BodymorphMorphScale.GetValue(), "Bodymorph.Preview.Main", "Bodymorph.Preview.Visible")
			_previewUntil = Utility.GetCurrentRealTime() + 8.0
			RegisterForSingleUpdate(8.0)
		ElseIf aiOption == _resetSettingsOption
			CancelPreview()
			cfl_BodymorphRuntime.ResetSettings(_selectedForm)
			RefreshKeptMark(_selectedForm)
		ElseIf aiOption == _saveSettingsOption
			cfl_BodymorphRuntime.SavePreset(_selectedForm)
			Debug.Notification("Selected form preset saved.")
		ElseIf aiOption == _loadSettingsOption
			CancelPreview()
			If !cfl_BodymorphRuntime.LoadPreset(_selectedForm)
				Debug.Notification("No saved preset exists for this form.")
			Else
				RefreshKeptMark(_selectedForm)
			EndIf
		EndIf
	ElseIf CurrentPage == Pages[6]
		If aiOption == _activityBonusOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.ActivityBonuses", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.ActivityBonuses", 1))
		ElseIf aiOption == _quietProgressOption
			StorageUtil.SetIntValue(PlayerRef, "Bodymorph.QuietProgress", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.QuietProgress"))
		ElseIf aiOption == _activityGateOption
            StorageUtil.SetIntValue(PlayerRef, "Bodymorph.ActivityGates", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.ActivityGates", 1))
        ElseIf aiOption == _resetSelectedProgressOption
            String name = cfl_BodymorphRuntime.FormName(_selectedForm)
            If ShowMessage("Unlearn " + name + " and reset its tier, use time, activity points, Tolfdir lesson and progression marks? Appearance settings are kept. Earned Alteration XP and spent gold are unchanged.", true, "Reset form", "Cancel")
                ResetFormProgression(_selectedForm)
            EndIf
        ElseIf aiOption == _resetAllProgressOption
            If ShowMessage("Unlearn all five Bodymorph powers and reset their tiers, use time, activity points, Tolfdir lessons and progression marks? Appearance settings are kept. Earned Alteration XP and spent gold are unchanged.", true, "Reset all", "Cancel")
                ResetFormProgression()
            EndIf
		EndIf
	EndIf
	ForcePageReset()
	Return true
EndFunction

Int Function Intensity(String field)
	Return PapyrusUtil.ClampInt(cfl_BodymorphRuntime.Setting(_selectedForm, field) as Int, 0, 2)
EndFunction

Function NextPalette(String field)
	cfl_BodymorphRuntime.SetSetting(_selectedForm, field, ((cfl_BodymorphRuntime.Palette(_selectedForm, field) + 1) % 4) as Float)
EndFunction

Function ToggleSetting(String asSetting)
	Float value = 1.0
	If cfl_BodymorphRuntime.Enabled(_selectedForm, asSetting)
		value = 0.0
	EndIf
	cfl_BodymorphRuntime.SetSetting(_selectedForm, asSetting, value)
EndFunction

Float Function SliderValue(Int i)
	If i < 8
		Return cfl_BodymorphRuntime.RegionValue(_selectedForm, _previewTier, _regionNames[i])
	EndIf
	Return cfl_BodymorphRuntime.Setting(_selectedForm, _regionNames[i])
EndFunction

Function OnOptionSliderOpen(Int aiOption)
	If CurrentPage != Pages[5] || !_regionOptions
		Return
	EndIf
	Int i = _regionOptions.Find(aiOption)
	If i < 0
		Return
	EndIf
	SetSliderDialogStartValue(SliderValue(i))
	SetSliderDialogDefaultValue(1.0)
	SetSliderDialogRange(0.0, 2.0)
	SetSliderDialogInterval(0.05)
EndFunction

Function OnOptionSliderAccept(Int aiOption, Float afValue)
	If CurrentPage != Pages[5] || !_regionOptions || !CanRunDebugEdit()
		Return
	EndIf
	Int i = _regionOptions.Find(aiOption)
	If i >= 0
		CancelPreview()
		String field = _regionNames[i]
		If _previewTier >= 0 && i < 8
			field = "At" + _previewTier + "." + field
		EndIf
		cfl_BodymorphRuntime.SetSetting(_selectedForm, field, PapyrusUtil.ClampFloat(afValue, 0.0, 2.0))
		ForcePageReset()
	EndIf
EndFunction

Event OnUpdate()
	If _queuedTest > 0
		Int id = _queuedTest
		_queuedTest = 0
		String reason = RehearsalBlock(id)
		If reason == ""
			Spell sample = cfl_BodymorphPowers.LocalSpell(0xA60 + id)
			If sample
				sample.Cast(PlayerRef, PlayerRef)
			EndIf
		Else
			Debug.Notification("Rehearsal cancelled. " + reason)
		EndIf
		Return
	EndIf
	If _previewUntil <= 0.0
		Return
	EndIf
	Float remaining = _previewUntil - Utility.GetCurrentRealTime()
	If remaining > 0.0
		RegisterForSingleUpdate(remaining)
	Else
		CancelPreview()
	EndIf
EndEvent

Function CancelPreview(Bool abForce = false)
	If abForce
		_queuedTest = 0
	EndIf
	If abForce || _previewUntil > 0.0
		cfl_BodymorphRuntime.ClearPreview()
	EndIf
	_previewUntil = 0.0
EndFunction

String Function NextTierStatus(Int aiForm)
	Int current = cfl_BodymorphRuntime.TierGlobal(aiForm).GetValueInt()
	If current >= 4
		Return "Mastered"
	EndIf
	Float required = UseSecondsForTier(current + 1)
	Float used = cfl_BodymorphRuntime.UseGlobal(aiForm).GetValue()
	Int remaining = Math.Ceiling(PapyrusUtil.ClampFloat(required - used, 0.0, 100000.0))
	String result = "Tier " + (current + 1) + ": " + remaining + "s use"
    If current >= 1 && StorageUtil.GetIntValue(PlayerRef, "Bodymorph.ActivityGates", 1) == 1
        Int points = Math.Ceiling(PapyrusUtil.ClampFloat((current * 30.0) - cfl_BodymorphRuntime.Activity(aiForm), 0.0, 100000.0))
        If current == 3 && cfl_BodymorphJourney.Progress(aiForm) < cfl_BodymorphJourney.Goal(aiForm)
            result += ", challenge"
        EndIf
        If points > 0
            result += ", " + points + " activity points"
        EndIf
    EndIf
    Return result
EndFunction

Function DrawPlayStatus()
    If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Graduate") == 1
		AddHeaderOption("Master of Living Alteration")
	Else
		AddHeaderOption("Attunement")
	EndIf
    AddTextOption("Advance each form", "Use it while transformed", OPTION_FLAG_DISABLED)
    AddTextOption("Faster progression", "Themed activities; see Progression", OPTION_FLAG_DISABLED)
    AddTextOption("Learn forms", "Tolfdir (100 gold per lesson)", OPTION_FLAG_DISABLED)
    AddTextOption("Lesson goal", "Earn 10 practice points; return", OPTION_FLAG_DISABLED)
	Int formId = cfl_BodymorphRuntime.ActiveForm()
	If formId < 1 || formId > 5
		AddTextOption("Start practice", "Magic > Powers, then Shout", OPTION_FLAG_DISABLED)
		Return
	EndIf
	Int activeToken = ActiveToken(cfl_BodymorphActiveForm.GetValueInt())
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If !journal || journal.Token() != activeToken || !journal.Pending()
		AddTextOption("Legacy active cast", "Recast for detailed tracking", OPTION_FLAG_DISABLED)
		Return
	EndIf
	Float duration = StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Journal.Duration", 420.0)
	Float elapsed = StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Journal.Elapsed")
	AddTextOption("Time left (last update)", ((PapyrusUtil.ClampFloat(duration - elapsed, 0.0, duration) as Int) as String) + "s", OPTION_FLAG_DISABLED)
	If cfl_BodymorphPowers.Practice(PlayerRef)
		AddTextOption("Rehearsal", "No progression", OPTION_FLAG_DISABLED)
	Else
		AddTextOption("Next attunement tier", NextTierStatus(formId), OPTION_FLAG_DISABLED)
	EndIf
	If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.Power") == formId
		AddTextOption("Signature power", cfl_BodymorphPowers.Title(formId), OPTION_FLAG_DISABLED)
	EndIf
	AddTextOption("Lesson", cfl_BodymorphRuntime.TrainingStatus(formId), OPTION_FLAG_DISABLED)
	AddTextOption("Alteration at cast", (Math.Floor(cfl_BodymorphRuntime.CastFactor(PlayerRef) * 100.0 + 0.5) as String) + "% bonuses", OPTION_FLAG_DISABLED)
	AddHeaderOption("Active stat contributions")
	Int i = 0
	While i < StorageUtil.StringListCount(PlayerRef, "Bodymorph.Journal.Stats")
		String name = StorageUtil.StringListGet(PlayerRef, "Bodymorph.Journal.Stats", i)
		Float value = StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.Journal.Stat." + name)
		If value != 0.0
			AddTextOption(cfl_BodymorphDescriptions.StatLabel(name), cfl_BodymorphDescriptions.StatValue(name, value), OPTION_FLAG_DISABLED)
		EndIf
		i += 1
	EndWhile
EndFunction


Function EndRehearsal()
	If _queuedTest > 0
		_queuedTest = 0
		Debug.Notification("Queued rehearsal cancelled.")
		Return
	EndIf
	; Dispel only the practice spell. Its normal finish handler owns cleanup.
	Int owner = cfl_BodymorphActiveForm.GetValueInt()
	Int id = ActiveFormId(owner)
	If id < 1 || id > 5 || !cfl_BodymorphPowers.Practice(PlayerRef)
		Return
	EndIf
	If StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.Form") != id || StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Journal.Token") != ActiveToken(owner)
		Return
	EndIf
	Spell sample = cfl_BodymorphPowers.LocalSpell(0xA60 + id)
	If sample && cfl_BodymorphActiveForm.GetValueInt() == owner
		PlayerRef.DispelSpell(sample)
		Debug.Notification("Close the menu and let the rehearsal fade.")
	EndIf
EndFunction

String Function RehearsalBlock(Int id)
	If id < 1 || id > 5
		Return "Select a form"
	EndIf
	If _queuedTest > 0
		Return "Queued " + cfl_BodymorphRuntime.FormName(_queuedTest)
	EndIf
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If !journal || !journal.IsRunning()
		Return "Wait for quest startup"
	ElseIf _claimBusy || _recovering || _resettingProgress || journal.Writing()
		Return "Wait for cleanup"
	ElseIf cfl_BodymorphActiveForm.GetValueInt() != 0 || cfl_BodymorphRuntime.HasLiveForm()
		Return "End current form"
	ElseIf journal.Pending()
		Return "Use form recovery"
	ElseIf cfl_BodymorphRuntime.Defeated(PlayerRef)
		Return "Unavailable during defeat"
	ElseIf PlayerRef.IsInCombat() || PlayerRef.IsDead()
		Return "Leave combat first"
	ElseIf id == 4 && PlayerRef.GetActorValue("Health") <= 90.0
		Return "Need over 90 health"
	ElseIf !cfl_BodymorphRuntime.Enabled(id, "Enabled")
		Return "Enable in Forms"
	ElseIf !cfl_BodymorphPowers.LocalSpell(0xA60 + id) || !cfl_BodymorphPowers.LocalSpell(0xA00 + id) || (id != 3 && !cfl_BodymorphPowers.LocalSpell(0xA30 + id))
		Return "Check Dollform.esp"
	EndIf
	Return ""
EndFunction

Function DrawFieldTests()
	Int flags = OPTION_FLAG_NONE
	String reason = RehearsalBlock(_selectedForm)
	If reason != ""
		flags = OPTION_FLAG_DISABLED
	Else
		reason = "Ready"
	EndIf
	AddTextOption("Rehearsal status", reason, OPTION_FLAG_DISABLED)
	_testButton = AddTextOption("Rehearse tier 4", "30 seconds", flags)
	_endTest = AddTextOption("Cancel or end rehearsal", "End")
	AddTextOption("Signature in Powers", cfl_BodymorphPowers.Title(_selectedForm), OPTION_FLAG_DISABLED)
	AddTextOption("Normal cooldown left", cfl_BodymorphPowers.MinutesLeft(PlayerRef, _selectedForm) + " game min", OPTION_FLAG_DISABLED)
	AddHeaderOption("Optional effects")
	_adaptButton = AddToggleOption("Gradual adaptation", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Adapt." + _selectedForm) == 1)
	_instabilityButton = AddToggleOption("Early-tier visual surges", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Surges." + _selectedForm) == 1)
	_clearTraceButton = AddTextOption("Remove adaptation", FormatFloat(cfl_BodymorphOptions.Remaining(PlayerRef, _selectedForm)))
	_clearAllTraces = AddTextOption("Clear adaptations for slot save", "All forms")
	_fatigueButton = AddToggleOption("Rapid recast fatigue (all)", StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Fatigue") == 1)
	_budgetButton = AddTextOption("Blend steps (all)", cfl_BodymorphOptions.Budget(PlayerRef) as String)
	SetCursorPosition(1)
	AddHeaderOption("Rehearsal guide")
	AddTextOption("1. Choose a form", "Outside combat", OPTION_FLAG_DISABLED)
	AddTextOption("2. Rehearse, then close MCM", "Tier 4", OPTION_FLAG_DISABLED)
	AddTextOption("3. Try the signature once", "Powers", OPTION_FLAG_DISABLED)
	AddTextOption("4. Check the fade", "Diagnostics", OPTION_FLAG_DISABLED)
	AddHeaderOption("Recent activity")
	AddTextOption("Last application", FormatFloat(StorageUtil.GetFloatValue(PlayerRef, "Bodymorph.ApplySeconds")) + " seconds", OPTION_FLAG_DISABLED)
	Int i = 0
	Int head = StorageUtil.GetIntValue(PlayerRef, "Bodymorph.LogHead")
	While i < 5
		String line = StorageUtil.GetStringValue(PlayerRef, "Bodymorph.Log." + ((head + 5 - i) % 5))
		If line != ""
			AddTextOption(line, "", OPTION_FLAG_DISABLED)
		EndIf
		i += 1
	EndWhile
EndFunction

Function FieldSelect(Int optionId)
	If optionId == _testButton
		String reason = RehearsalBlock(_selectedForm)
		If reason != ""
			Debug.Notification(reason)
		Else
			CancelPreview(true)
			_queuedTest = _selectedForm
			RegisterForSingleUpdate(0.5)
			Debug.Notification("Close the menu. Your 30-second rehearsal will begin.")
		EndIf
		Return
	EndIf
	If optionId == _adaptButton
		String adaptKey = "Bodymorph.Adapt." + _selectedForm
		StorageUtil.SetIntValue(PlayerRef, adaptKey, 1 - StorageUtil.GetIntValue(PlayerRef, adaptKey))
		If StorageUtil.GetIntValue(PlayerRef, adaptKey) == 0
			cfl_BodymorphOptions.Forget(PlayerRef, _selectedForm)
			NiOverride.UpdateModelWeight(PlayerRef)
		EndIf
	ElseIf optionId == _instabilityButton
		String surgeKey = "Bodymorph.Surges." + _selectedForm
		StorageUtil.SetIntValue(PlayerRef, surgeKey, 1 - StorageUtil.GetIntValue(PlayerRef, surgeKey))
	ElseIf optionId == _clearTraceButton
		cfl_BodymorphOptions.Forget(PlayerRef, _selectedForm)
		NiOverride.UpdateModelWeight(PlayerRef)
	ElseIf optionId == _clearAllTraces
		If ShowMessage("Clear the five accumulated appearance changes before saving a RaceMenu slot? Your tier settings and progression stay intact.", true, "Clear", "Cancel")
			CancelPreview(true)
			Int id = 1
			While id <= 5
				cfl_BodymorphOptions.Forget(PlayerRef, id)
				id += 1
			EndWhile
			NiOverride.UpdateModelWeight(PlayerRef)
		EndIf
	ElseIf optionId == _fatigueButton
		StorageUtil.SetIntValue(PlayerRef, "Bodymorph.Fatigue", 1 - StorageUtil.GetIntValue(PlayerRef, "Bodymorph.Fatigue"))
		StorageUtil.UnsetFloatValue(PlayerRef, "Bodymorph.RestBetween")
	ElseIf optionId == _budgetButton
		Int frames = cfl_BodymorphOptions.Budget(PlayerRef) + 1
		If frames > 6
			frames = 2
		EndIf
		StorageUtil.SetIntValue(PlayerRef, "Bodymorph.Frames", frames)
	EndIf
EndFunction
