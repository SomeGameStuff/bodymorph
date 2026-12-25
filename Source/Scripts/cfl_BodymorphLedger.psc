Scriptname cfl_BodymorphLedger extends Quest

Bool _busy = false
; The active effect owns all appearance changes until it yields the transition.
; State 1 = applying/active, 2 = ending, 3 = recovered. A zero writer means idle.
Int _writer = 0
; Persist the head part pair with the cast. Never borrow a hair or equipment slot.
HeadPart _earsBefore
HeadPart _earsApplied
HeadPart _eyesBefore
HeadPart _eyesApplied
Int[] _skinBefore
ColorForm _skinApplied
Int[] _toneRGB
Spell _trollLeft
Spell _trollRight
Bool _trollCaptured
Armor[] _cowGear
Bool[] _cowWorn
Bool[] _cowAdded
Bool _watchMilk
Int _udderModel
Armor _animalEars
Bool _earsAdded
Bool _earsEquipped
; Keep the original tail fields for saves made in Rabbitform.
Armor _rabbitTail
Bool _tailAdded
Bool _tailEquipped

Bool Function Writing()
	Return _writer != 0
EndFunction

Bool Function BeginWrite(Int aiToken)
	If aiToken <= 0 || !Enter()
		Return false
	EndIf
	If _writer != 0 || Token() != aiToken || StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Journal.State") != 1
		_busy = false
		Return false
	EndIf
	_writer = aiToken
	_busy = false
	Return true
EndFunction

Function EndWrite(Int aiToken)
	If _writer == aiToken
		_writer = 0
	EndIf
EndFunction

Bool Function Ending(Int aiToken)
	If !Enter()
		Return false
	EndIf
	If Token() != aiToken || !Pending() || (_writer != 0 && _writer != aiToken)
		_busy = false
		Return false
	EndIf
	_writer = aiToken
	StorageUtil.SetIntValue(Game.GetPlayer(), "Bodymorph.Journal.State", 2)
	_busy = false
	Return true
EndFunction
Bool _lessonBusy = false

; Lesson fragments share this guard. Reserve before any external/native call.
Bool Function EnterLesson()
    If _lessonBusy
        Return false
    EndIf
    _lessonBusy = true
    Return true
EndFunction

Function LeaveLesson()
    _lessonBusy = false
EndFunction

Int Function Token()
	Return StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Journal.Token")
EndFunction

Bool Function Pending()
	Return Token() > 0 && StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Journal.State") != 3
EndFunction

Function LeavePower()
	_busy = false
EndFunction

Event OnUpdateGameTime()
	cfl_BodymorphOptions.RefreshTraces(Game.GetPlayer())
EndEvent

Bool Function Enter()
	Int tries = 0
	While _busy && tries < 100
		Utility.WaitMenuMode(0.1)
		tries += 1
	EndWhile
	If _busy
		Return false
	EndIf
	_busy = true
	Return true
EndFunction

Bool Function Begin(Actor akActor, Int aiForm, Int aiToken, Float afDuration)
	If !Enter()
		Return false
	EndIf
	If Pending() || Writing()
		_busy = false
		Return false
	EndIf
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.Token", aiToken)
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.Form", aiForm)
	StorageUtil.SetFloatValue(akActor, "Bodymorph.Journal.AlterationFactor", cfl_BodymorphRuntime.AlterationFactor(akActor))
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.State", 1)
	StorageUtil.SetFloatValue(akActor, "Bodymorph.Journal.Duration", afDuration)
	StorageUtil.SetFloatValue(akActor, "Bodymorph.Journal.Elapsed", 0.0)
	StorageUtil.SetFloatValue(akActor, "Bodymorph.Journal.Scale", akActor.GetScale())
	ColorForm original = akActor.GetActorBase().GetHairColor()
	If !original
		original = PO3_SKSEFunctions.GetHairColor(akActor)
	EndIf
	StorageUtil.SetFormValue(akActor, "Bodymorph.Journal.Hair", original)
	StorageUtil.FormListClear(akActor, "Bodymorph.Journal.Clothing")
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.Warned", 0)
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HairChanged", 0)
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.ScaleChanged", 0)
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HornAdded", 0)
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.HornEquipped", 0)
	StorageUtil.SetIntValue(akActor, "Bodymorph.Journal.VisualsClean", 0)
	StorageUtil.UnsetFormValue(akActor, "Bodymorph.Journal.Horn")
	StorageUtil.StringListClear(akActor, "Bodymorph.Journal.Stats")
	StorageUtil.UnsetFloatValue(akActor, "Bodymorph.SGO.LastMilk")
	_busy = false
	Return true
EndFunction

Bool Function TrollHandsActive(Actor who, Int owner)
	Int formId = StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form")
	Return owner > 0 && Token() == owner && (formId == 2 || formId == 5) && StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") == 1 && !cfl_BodymorphPowers.Practice(who) && cfl_BodymorphRuntime.Menu().cfl_BodymorphActiveForm.GetValueInt() == formId * 100000 + owner
EndFunction

Function BlockTrollSpells(Actor who, Int owner, Bool capture = false)
	If !TrollHandsActive(who, owner)
		Return
	EndIf
	; Only hand slots 0 and 1. The voice slot holds dismissal and Primal Roar.
	Spell left = who.GetEquippedSpell(0)
	Spell right = who.GetEquippedSpell(1)
	If capture && !_trollCaptured
		_trollLeft = left
		_trollRight = right
		_trollCaptured = true
	EndIf
	If left && TrollHandsActive(who, owner)
		who.UnequipSpell(left, 0)
	EndIf
	If right && TrollHandsActive(who, owner)
		who.UnequipSpell(right, 1)
	EndIf
EndFunction

Function RestoreTrollSpells(Actor who)
	If !_trollCaptured
		Return
	EndIf
	_trollCaptured = false
	; Leave a replacement loadout alone, including a new two-handed weapon.
	If !who.IsDead() && who.GetEquippedItemType(0) == 0 && who.GetEquippedItemType(1) == 0 && !who.GetEquippedSpell(0) && !who.GetEquippedSpell(1)
		If _trollLeft && who.HasSpell(_trollLeft)
			who.EquipSpell(_trollLeft, 0)
		EndIf
		If _trollRight && who.HasSpell(_trollRight)
			who.EquipSpell(_trollRight, 1)
		EndIf
	EndIf
	_trollLeft = None
	_trollRight = None
EndFunction

Bool Function SetStat(Actor akActor, Int aiToken, String asValue, Float afDesired)
	If !Enter()
		Return false
	EndIf
	Int currentState = StorageUtil.GetIntValue(akActor, "Bodymorph.Journal.State")
	If Token() != aiToken || currentState == 3 || (currentState == 2 && afDesired != 0.0)
		_busy = false
		Return false
	EndIf
	; Incoming targets include the tier and mastery reward. The saved previous
	; contribution is already scaled. Never multiply it or a penalty again.
	If afDesired > 0.0
		afDesired *= cfl_BodymorphRuntime.CastFactor(akActor)
	EndIf
	String statKey = "Bodymorph.Journal.Stat." + asValue
	Float old = StorageUtil.GetFloatValue(akActor, statKey)
	; Rabbitform can start or deepen while wounded. Limit only the new
	; deduction, so a later fade restores exactly the amount actually taken.
	If asValue == "Health" && afDesired < 0.0 && afDesired < old
		Float room = akActor.GetActorValue("Health") - 10.0
		afDesired = old - PapyrusUtil.ClampFloat(room, 0.0, old - afDesired)
	EndIf
	StorageUtil.StringListAdd(akActor, "Bodymorph.Journal.Stats", asValue, false)
	StorageUtil.SetFloatValue(akActor, statKey, afDesired)
	cfl_BodymorphRuntime.ApplyStatChange(akActor, asValue, old, afDesired)
	_busy = false
	Return true
EndFunction

Function Sample(Int aiToken, Float afElapsed)
	If Token() == aiToken && StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.Journal.State") == 1
		StorageUtil.SetFloatValue(Game.GetPlayer(), "Bodymorph.Journal.Elapsed", afElapsed)
	EndIf
EndFunction

Function Complete(Int aiToken)
	If Token() != aiToken
		Return
	EndIf
	Actor player = Game.GetPlayer()
	Int i = StorageUtil.StringListCount(player, "Bodymorph.Journal.Stats")
	While i > 0
		i -= 1
		String name = StorageUtil.StringListGet(player, "Bodymorph.Journal.Stats", i)
		If StorageUtil.GetFloatValue(player, "Bodymorph.Journal.Stat." + name) != 0.0
			Return
		EndIf
	EndWhile
	If StorageUtil.GetIntValue(player, "Bodymorph.Journal.VisualsClean") != 1
		Return
	EndIf
	StorageUtil.SetIntValue(Game.GetPlayer(), "Bodymorph.Journal.State", 3)
EndFunction

HeadPart Function VieraSlot(Actor who)
	ActorBase base = who.GetActorBase()
	Int index = base.GetIndexOfHeadPartByType(111)
	If index >= 0
		Return base.GetNthHeadPart(index)
	EndIf
	Return None
EndFunction

; Startup owns the writer. The load handler calls this under the same journal lock.
Function ApplyVieraEars(Actor who, Int aiToken)
	If aiToken <= 0 || Token() != aiToken || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") != 4 || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1
		Return
	EndIf
	Int style = cfl_BodymorphRuntime.VieraStyle()
	If style == 4
		style = 3
		If cfl_BodymorphPowers.Practice(who) || cfl_BodymorphRuntime.TierGlobal(4).GetValueInt() >= 2
			style = 2
		EndIf
	EndIf
	String plugin = "ChooeyVieraEarsEdit.esp"
	If style == 0 || !Game.IsPluginInstalled(plugin)
		Return
	EndIf
	HeadPart blank = Game.GetFormFromFile(0x800, plugin) as HeadPart
	HeadPart ears = Game.GetFormFromFile(0x800 + 4 * style, plugin) as HeadPart
	If !blank || !ears || !ears.GetValidRaces() || !ears.GetValidRaces().HasForm(who.GetRace())
		Return
	EndIf
	HeadPart current = VieraSlot(who)
	If current == ears
		Return
	EndIf
	If _earsApplied
		; A load may have reset the face to its saved baseline. Respect a new choice.
		If current && current != _earsApplied && current != _earsBefore
			Return
		EndIf
	Else
		If current && current != blank && current != Game.GetFormFromFile(0x804, plugin) && current != Game.GetFormFromFile(0x808, plugin) && current != Game.GetFormFromFile(0x80C, plugin)
			Return
		EndIf
		; The mod's empty slider choice is the inverse of adding a previously absent part.
		_earsBefore = current
		If !_earsBefore
			_earsBefore = blank
		EndIf
	EndIf
	_earsApplied = ears
	who.ChangeHeadPart(ears)
	who.RegenerateHead()
EndFunction

HeadPart Function CurrentEyesForm(Actor who, HeadPart target)
	ActorBase base = who.GetActorBase()
	Int index = base.GetIndexOfHeadPartByType(target.GetType())
	If index >= 0
		Return base.GetNthHeadPart(index)
	EndIf
	Return None
EndFunction

HeadPart Function FormEyes(Actor who, Int id)
	If !cfl_BodymorphRuntime.Enabled(id, "FormEyes") || who.GetActorBase().GetSex() != 1
		Return None
	EndIf
	HeadPart eyes
	If id == 1 && Game.IsPluginInstalled("TheEyesOfBeauty.esp")
		eyes = Game.GetFormFromFile(0x928, "TheEyesOfBeauty.esp") as HeadPart
	ElseIf id == 4 && Game.IsPluginInstalled("Even More Eyes.esp")
		eyes = Game.GetFormFromFile(0x8CA, "Even More Eyes.esp") as HeadPart
	ElseIf id == 5 && Game.IsPluginInstalled("FeralEyes.esp")
		eyes = Game.GetFormFromFile(0x84D, "FeralEyes.esp") as HeadPart
	EndIf
	If eyes && eyes.GetType() == 2 && eyes.GetValidRaces() && eyes.GetValidRaces().HasForm(who.GetRace())
		Return eyes
	EndIf
	Return None
EndFunction

Function ApplyFormEyes(Actor who, Int id, Bool loading)
	HeadPart target = FormEyes(who, id)
	If !target || (loading && _eyesApplied != target)
		Return
	EndIf
	HeadPart current = CurrentEyesForm(who, target)
	If !current || current == target || (loading && current != _eyesBefore)
		Return
	EndIf
	If !loading
		_eyesBefore = current
		_eyesApplied = target
	EndIf
	who.ChangeHeadPart(target)
	who.RegenerateHead()
EndFunction

Bool Function SameTone(Int[] rgb, Int red, Int green, Int blue)
	; 3D root colors can be rounded when converted between floats and bytes.
	Return rgb.Length == 3 && Math.Abs(rgb[0] - red) <= 2 && Math.Abs(rgb[1] - green) <= 2 && Math.Abs(rgb[2] - blue) <= 2
EndFunction

Bool Function WearingTone(Int[] rgb)
	If _toneRGB && _toneRGB.Length == 3
		Return SameTone(rgb, _toneRGB[0], _toneRGB[1], _toneRGB[2])
	EndIf
	; Casts started before gradual tints used the full target.
	Return _skinApplied && SameTone(rgb, _skinApplied.GetRed(), _skinApplied.GetGreen(), _skinApplied.GetBlue())
EndFunction

Function PaintTone(Actor who, ColorForm brush)
	If _toneRGB && _toneRGB.Length == 3
		; This color belongs only to Dollform.esp. Rebuild it after loading a save.
		brush.SetColor(_toneRGB[0] * 65536 + _toneRGB[1] * 256 + _toneRGB[2])
		PO3_SKSEFunctions.SetSkinColor(who, brush)
	Else
		PO3_SKSEFunctions.SetSkinColor(who, _skinApplied)
	EndIf
EndFunction

Function ApplyFormTone(Actor who, Int id, Bool loading, Int tier = -1, Bool promotion = false)
	If (id != 1 && id != 5) || !cfl_BodymorphRuntime.Enabled(id, "FormTone") || !who.Is3DLoaded()
		Return
	EndIf
	ColorForm backup = Game.GetFormFromFile(0xA83, "Dollform.esp") as ColorForm
	If !backup
		Return
	EndIf
	Int[] rgb = PO3_SKSEFunctions.GetSkinRGB(who)
	If rgb.Length != 3
		Return
	EndIf
	If loading
		If !_skinApplied || _skinBefore.Length != 3 || !SameTone(rgb, _skinBefore[0], _skinBefore[1], _skinBefore[2])
			Return
		EndIf
		PaintTone(who, backup)
		Return
	ElseIf promotion
		If !_skinApplied || _skinBefore.Length != 3 || !WearingTone(rgb)
			Return
		EndIf
	Else
		ColorForm tone = Game.GetForm(0x0EB60D) as ColorForm
		If id == 5
			tone = Game.GetForm(0x0F9669) as ColorForm
		EndIf
		If !tone || SameTone(rgb, tone.GetRed(), tone.GetGreen(), tone.GetBlue())
			Return
		EndIf
		_skinBefore = rgb
		_skinApplied = tone
	EndIf
	Float weight = 1.0
	If tier >= 0 && cfl_BodymorphRuntime.Enabled(id, "TierLook")
		weight = (PapyrusUtil.ClampInt(tier, 0, 4) + 1) * 0.2
	EndIf
	_toneRGB = new Int[3]
	_toneRGB[0] = Math.Floor(_skinBefore[0] + (_skinApplied.GetRed() - _skinBefore[0]) * weight + 0.5)
	_toneRGB[1] = Math.Floor(_skinBefore[1] + (_skinApplied.GetGreen() - _skinBefore[1]) * weight + 0.5)
	_toneRGB[2] = Math.Floor(_skinBefore[2] + (_skinApplied.GetBlue() - _skinBefore[2]) * weight + 0.5)
	PaintTone(who, backup)
EndFunction

; These are private, script-free equipment records. Never load or drive bac.esp.
Function ClearCowPiece(Actor who, Int index)
	Armor item = _cowGear[index]
	If item
		If _cowWorn[index] && who.IsEquipped(item)
			who.UnequipItem(item, false, true)
		EndIf
		If _cowAdded[index] && who.GetItemCount(item) > 0
			who.RemoveItem(item, 1, true)
		EndIf
	EndIf
	_cowGear[index] = None
	_cowWorn[index] = false
	_cowAdded[index] = false
EndFunction

Function WearCowPiece(Actor who, Int index, Int localId, Int slot)
	Armor item = Game.GetFormFromFile(localId, "BodymorphCowAccessories.esp") as Armor
	Int mask = Armor.GetMaskForSlot(slot)
	If !item || item.GetSlotMask() != mask || item == _cowGear[index]
		Return
	EndIf
	If _cowGear[index]
		; Only replace our own equipped model on promotion or a fullness change.
		If !_cowWorn[index] || who.GetWornForm(mask) != _cowGear[index]
			Return
		EndIf
		ClearCowPiece(who, index)
	EndIf
	If who.GetWornForm(mask) || who.IsEquipped(item)
		Return
	EndIf
	_cowGear[index] = item
	If who.GetItemCount(item) == 0
		_cowAdded[index] = true
		who.AddItem(item, 1, true)
	EndIf
	If !who.GetWornForm(mask)
		_cowWorn[index] = true
		who.EquipItem(item, false, true)
	EndIf
EndFunction

Bool Function CowOwner(Actor who, Int owner)
	Return owner > 0 && Token() == owner && StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") == 3 && StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") == 1
EndFunction

Function UpdateCowStock(Actor who, Int owner)
	If !_cowGear || !_cowGear[5] || !CowOwner(who, owner) || !cfl_BodymorphRuntime.CowPack()
		Return
	EndIf
	If who.GetWornForm(Armor.GetMaskForSlot(32))
		ClearCowPiece(who, 5)
		_watchMilk = false
		Return
	EndIf
	If !_watchMilk
		Return
	EndIf
	Float capacity = StorageUtil.GetFloatValue(who, "MME.MilkMaid.MilkMaximum")
	Bool full = capacity > 0.0 && StorageUtil.GetFloatValue(who, "MME.MilkMaid.MilkCount") >= capacity * 0.75
	Int modelId = 0x833
	If full
		modelId = 0x834
	EndIf
	If _udderModel != modelId
		WearCowPiece(who, 5, modelId, 53)
		_udderModel = modelId
	EndIf
EndFunction

Function ApplyCowGear(Actor who, Int owner, Int tier)
	If !CowOwner(who, owner) || !cfl_BodymorphRuntime.CowPack() || who.GetActorBase().GetSex() != 1
		Return
	EndIf
	If !_cowGear
		_cowGear = new Armor[6]
		_cowWorn = new Bool[6]
		_cowAdded = new Bool[6]
	EndIf
	Int coat = cfl_BodymorphRuntime.Palette(3, "Spots")
	If cfl_BodymorphRuntime.Enabled(3, "CowEars") && !who.GetWornForm(Armor.GetMaskForSlot(43)) && !(Game.IsPluginInstalled("TDNEquipableHorns.esp") && cfl_BodymorphRuntime.Menu().IsCowHornsEquipped())
		Int horns = 0x810 + coat
		If tier >= 3 && cfl_BodymorphRuntime.Enabled(3, "CowLongHorns")
			horns += 16
		EndIf
		WearCowPiece(who, 0, horns, 42)
	EndIf
	If tier >= 1 && cfl_BodymorphRuntime.Enabled(3, "CowTail")
		WearCowPiece(who, 1, 0x800 + coat, 40)
	EndIf
	If tier >= 2 && cfl_BodymorphRuntime.Enabled(3, "CowBell")
		WearCowPiece(who, 2, 0x830, 45)
	EndIf
	If tier >= 3 && cfl_BodymorphRuntime.Enabled(3, "CowRing")
		WearCowPiece(who, 3, 0x831, 44)
	EndIf
	If tier >= 4 && cfl_BodymorphRuntime.Enabled(3, "CowHooves")
		WearCowPiece(who, 4, 0x832, 37)
	EndIf
	If tier >= 2 && !_cowGear[5] && cfl_BodymorphRuntime.Setting(3, "CowUdder", 0.0) > 0.5 && !who.GetWornForm(Armor.GetMaskForSlot(32))
		WearCowPiece(who, 5, 0x833, 53)
		_udderModel = 0x833
		_watchMilk = _cowGear[5] != None && cfl_BodymorphRuntime.Enabled(3, "MME") && StorageUtil.GetIntValue(who, "Bodymorph.MMEReady") == 1
		UpdateCowStock(who, owner)
	EndIf
EndFunction

Function ApplyAnimalEars(Actor who, Int id)
	String plugin = "ILoveUmamusume.esp"
	Int localId = 0xD62
	String setting = "HorseEars"
	If id == 3
		plugin = "calyps-animal-ears.esp"
		localId = 0x1D92
		setting = "CowEars"
		If Game.IsPluginInstalled("TDNEquipableHorns.esp")
			Armor horns = Game.GetFormFromFile(0x12E5, "TDNEquipableHorns.esp") as Armor
			If horns && who.IsEquipped(horns)
				Return
			EndIf
		EndIf
	EndIf
	If _animalEars || !cfl_BodymorphRuntime.Enabled(id, setting) || !Game.IsPluginInstalled(plugin) || who.GetActorBase().GetSex() != 1
		Return
	EndIf
	Armor ears = Game.GetFormFromFile(localId, plugin) as Armor
	Int mask = Armor.GetMaskForSlot(43)
	If !ears || ears.GetSlotMask() != mask || who.GetWornForm(mask) || who.IsEquipped(ears)
		Return
	EndIf
	_animalEars = ears
	If who.GetItemCount(ears) == 0
		_earsAdded = true
		who.AddItem(ears, 1, true)
	EndIf
	If !who.GetWornForm(mask)
		_earsEquipped = true
		who.EquipItem(ears, false, true)
	EndIf
EndFunction

Function ApplyTail(Actor who, Int id, Int tier = -1, Bool promotion = false)
	String plugin = "[Caenarvon] Cosplay Pack.esp"
	String setting = "RabbitTail"
	Int localId = 0xDF6
	If id == 2
		plugin = "HorseTailUmamusume.esp"
		setting = "HorseTail"
		localId = 0x3
		If tier >= 0 && cfl_BodymorphRuntime.Enabled(2, "TierLook")
			If tier < 2
				localId = 0xD63
			ElseIf tier >= 4
				localId = 0x5
			EndIf
		EndIf
	EndIf
	If !cfl_BodymorphRuntime.Enabled(id, setting) || !Game.IsPluginInstalled(plugin) || who.GetActorBase().GetSex() != 1
		Return
	EndIf
	Armor tail = Game.GetFormFromFile(localId, plugin) as Armor
	Int mask = Armor.GetMaskForSlot(40)
	If !tail || tail.GetSlotMask() != mask || tail == _rabbitTail
		Return
	EndIf
	If promotion
		If !_rabbitTail || !_tailEquipped || who.GetWornForm(mask) != _rabbitTail
			Return
		EndIf
		ClearTail(who)
	EndIf
	If _rabbitTail || who.GetWornForm(mask) || who.IsEquipped(tail)
		Return
	EndIf
	_rabbitTail = tail
	If who.GetItemCount(tail) == 0
		_tailAdded = true
		who.AddItem(tail, 1, true)
	EndIf
	If !who.GetWornForm(mask)
		_tailEquipped = true
		who.EquipItem(tail, false, true)
	EndIf
EndFunction

Function PromoteLook(Actor who, Int id, Int owner, Int tier)
	If owner <= 0 || Token() != owner || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1 || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") != id || !cfl_BodymorphRuntime.Enabled(id, "TierLook")
		Return
	EndIf
	If id == 2
		ApplyTail(who, id, tier, true)
	ElseIf id == 1 || id == 5
		ApplyFormTone(who, id, false, tier, true)
	EndIf
EndFunction

Function ApplyAccessories(Actor who, Int id, Int tokenId, Bool loading = false, Int tier = -1)
	If tokenId <= 0 || Token() != tokenId || StorageUtil.GetIntValue(who, "Bodymorph.Journal.Form") != id || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1
		Return
	EndIf
	If id == 1 || id == 4 || id == 5
		ApplyFormEyes(who, id, loading)
		ApplyFormTone(who, id, loading, tier)
	EndIf
	If !loading && (id == 2 || (id == 3 && !cfl_BodymorphRuntime.CowPack()))
		ApplyAnimalEars(who, id)
	EndIf
	If !loading && (id == 2 || id == 4)
		ApplyTail(who, id, tier)
	EndIf
EndFunction

Function RestoreAccessories(Actor who)
	_watchMilk = false
	_udderModel = 0
	If _cowGear
		Int piece = _cowGear.Length
		While piece > 0
			piece -= 1
			ClearCowPiece(who, piece)
		EndWhile
		_cowGear = None
		_cowWorn = None
		_cowAdded = None
	EndIf
	If _eyesApplied && _eyesBefore && CurrentEyesForm(who, _eyesApplied) == _eyesApplied
		who.ChangeHeadPart(_eyesBefore)
		who.RegenerateHead()
	EndIf
	_eyesBefore = None
	_eyesApplied = None
	If _skinApplied && _skinBefore.Length == 3 && who.Is3DLoaded()
		Int[] rgb = PO3_SKSEFunctions.GetSkinRGB(who)
		If WearingTone(rgb)
			ColorForm backup = Game.GetFormFromFile(0xA83, "Dollform.esp") as ColorForm
			If backup
				; Only write to our private restore record, never a shared game color.
				backup.SetColor(_skinBefore[0] * 65536 + _skinBefore[1] * 256 + _skinBefore[2])
				PO3_SKSEFunctions.SetSkinColor(who, backup)
			EndIf
		EndIf
	EndIf
	_skinBefore = None
	_skinApplied = None
	_toneRGB = None
	If _animalEars
		If _earsEquipped && who.IsEquipped(_animalEars)
			who.UnequipItem(_animalEars, false, true)
		EndIf
		If _earsAdded && who.GetItemCount(_animalEars) > 0
			who.RemoveItem(_animalEars, 1, true)
		EndIf
	EndIf
	_animalEars = None
	_earsAdded = false
	_earsEquipped = false
	ClearTail(who)
EndFunction

Function ClearTail(Actor who)
	If _rabbitTail
		If _tailEquipped && who.IsEquipped(_rabbitTail)
			who.UnequipItem(_rabbitTail, false, true)
		EndIf
		If _tailAdded && who.GetItemCount(_rabbitTail) > 0
			who.RemoveItem(_rabbitTail, 1, true)
		EndIf
	EndIf
	_rabbitTail = None
	_tailAdded = false
	_tailEquipped = false
EndFunction

Function RestoreVieraEars(Actor who)
	If _earsApplied && _earsBefore && VieraSlot(who) == _earsApplied
		who.ChangeHeadPart(_earsBefore)
		who.RegenerateHead()
	EndIf
	_earsBefore = None
	_earsApplied = None
EndFunction

Bool Function CleanupVisuals(Int aiToken)
	If !Enter()
		Return false
	EndIf
	Actor player = Game.GetPlayer()
	If Token() != aiToken
		_busy = false
		Return false
	EndIf
	If StorageUtil.GetIntValue(player, "Bodymorph.Journal.VisualsClean") == 1
		_busy = false
		Return true
	EndIf
	cfl_DollformMCM config = cfl_BodymorphRuntime.Menu()
	cfl_BodymorphPowers.Retire(player)
	NiOverride.ClearBodyMorphKeys(player, "Bodymorph.Instability")
	config.ClearFormMorphs(false)
	config.RemoveTemporaryTattoos(false)
	If StorageUtil.GetIntValue(player, "Bodymorph.Journal.HairChanged") == 1
		ColorForm color = StorageUtil.GetFormValue(player, "Bodymorph.Journal.Hair") as ColorForm
		StorageUtil.SetIntValue(player, "Bodymorph.Journal.HairChanged", 0)
		If color
			PO3_SKSEFunctions.SetHairColor(player, color)
		EndIf
	EndIf
	If StorageUtil.GetIntValue(player, "Bodymorph.Journal.ScaleChanged") == 1
		Float originalScale = StorageUtil.GetFloatValue(player, "Bodymorph.Journal.Scale", 1.0)
		StorageUtil.SetIntValue(player, "Bodymorph.Journal.ScaleChanged", 0)
		If originalScale > 0.0
			player.SetScale(originalScale)
		EndIf
	EndIf
	RestoreVieraEars(player)
	RestoreAccessories(player)
	Armor horn = StorageUtil.GetFormValue(player, "Bodymorph.Journal.Horn") as Armor
	If horn
		If StorageUtil.GetIntValue(player, "Bodymorph.Journal.HornEquipped") == 1
			StorageUtil.SetIntValue(player, "Bodymorph.Journal.HornEquipped", 0)
			player.UnequipItem(horn, false, true)
		EndIf
		If StorageUtil.GetIntValue(player, "Bodymorph.Journal.HornAdded") == 1
			StorageUtil.SetIntValue(player, "Bodymorph.Journal.HornAdded", 0)
			player.RemoveItem(horn, 1, true)
		EndIf
	EndIf
	cfl_BodymorphJourney.RestoreOutfit(player)
	RestoreTrollSpells(player)
	SlaveTats.synchronize_tattoos(player, true)
	StorageUtil.SetIntValue(player, "Bodymorph.Journal.VisualsClean", 1)
	_busy = false
	Return true
EndFunction

Bool Function Recover()
	Actor player = Game.GetPlayer()
	If Writing() || !Pending() || cfl_BodymorphRuntime.HasLiveForm()
		Return false
	EndIf
	cfl_DollformMCM config = cfl_BodymorphRuntime.Menu()
	Int active = config.cfl_BodymorphActiveForm.GetValueInt()
	Int formId = StorageUtil.GetIntValue(player, "Bodymorph.Journal.Form")
	Int owner = Token()
	If active != 0 && (config.ActiveFormId(active) != formId || config.ActiveToken(active) != owner)
		Return false
	EndIf
	If !Enter()
		Return false
	EndIf
	If Writing() || Token() != owner || !Pending() || config.cfl_BodymorphActiveForm.GetValueInt() != active || cfl_BodymorphRuntime.HasLiveForm()
		_busy = false
		Return false
	EndIf
	; Hold the shared lock during appearance repair, including against Feral.
	config.cfl_BodymorphActiveForm.SetValue((formId * 100000) + owner)
	StorageUtil.SetIntValue(player, "Bodymorph.Journal.State", 2)
	_busy = false
	Int i = StorageUtil.StringListCount(player, "Bodymorph.Journal.Stats")
	While i > 0
		i -= 1
		If !SetStat(player, owner, StorageUtil.StringListGet(player, "Bodymorph.Journal.Stats", i), 0.0)
			Return false
		EndIf
	EndWhile
	cfl_BodymorphSGO.Remove(player, owner)
	If !CleanupVisuals(owner)
		Return false
	EndIf
	Complete(owner)
	If Pending()
		Return false
	EndIf
	If config.cfl_BodymorphActiveForm.GetValueInt() == (formId * 100000) + owner
		config.cfl_BodymorphActiveForm.SetValue(0)
	EndIf
	cfl_BodymorphOptions.LogEvent(player, "Recovered journal")
	cfl_BodymorphOptions.RefreshTraces(player)
	Return true
EndFunction
