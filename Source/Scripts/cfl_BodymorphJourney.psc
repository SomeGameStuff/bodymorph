Scriptname cfl_BodymorphJourney Hidden

; Only remember removable clothing actually displaced by this cast.
Function Remember(Actor who, Armor item, Int token) Global
	If token > 0 && StorageUtil.GetIntValue(who, "Bodymorph.Reequip") == 1 && StorageUtil.GetIntValue(who, "Bodymorph.Journal.Token") == token
		StorageUtil.FormListAdd(who, "Bodymorph.Journal.Clothing", item, false)
	EndIf
EndFunction

Bool Function SlotsFree(Actor who, Armor item) Global
	Int mask = item.GetSlotMask()
	If mask == 0 || item.HasKeywordString("zad_Lockable") || item.HasKeywordString("zad_DeviousDevice") || item.HasKeywordString("zad_InventoryDevice")
		Return false
	EndIf
	Int slot = 30
	While slot <= 61
		Int bit = Armor.GetMaskForSlot(slot)
		If Math.LogicalAnd(mask, bit) != 0 && who.GetWornForm(bit)
			Return false
		EndIf
		slot += 1
	EndWhile
	Return true
EndFunction

Function RestoreOutfit(Actor who) Global
	Int i = StorageUtil.FormListCount(who, "Bodymorph.Journal.Clothing")
	While i > 0
		i -= 1
		Armor item = StorageUtil.FormListGet(who, "Bodymorph.Journal.Clothing", i) as Armor
		If item && who.GetItemCount(item) == 1 && SlotsFree(who, item)
			who.EquipItem(item, false, true)
		EndIf
	EndWhile
	StorageUtil.FormListClear(who, "Bodymorph.Journal.Clothing")
EndFunction

Bool Function Gates() Global
	Return StorageUtil.GetIntValue(Game.GetPlayer(), "Bodymorph.ActivityGates", 1) == 1
EndFunction

String Function Trial(Int id) Global
	If id == 1
		Return "Persuade or trade 3 times"
	ElseIf id == 2
		Return "Travel at 50% load, then sell"
	ElseIf id == 3
		Return "Earn 15 Cowform points"
	ElseIf id == 4
		Return "Escape or sneak 12,000 units"
	EndIf
	Return "Spend 90 seconds in combat"
EndFunction

Float Function Goal(Int id) Global
	If id == 1
		Return 3.0
	ElseIf id == 2
		Return 1.0
	ElseIf id == 3
		Return 15.0
	ElseIf id == 4
		Return 12000.0
	EndIf
	Return 90.0
EndFunction

Float Function Progress(Int id) Global
	Return StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.Trial." + id)
EndFunction

Function Advance(Int id, Float amount) Global
	If amount <= 0.0 || cfl_BodymorphRuntime.ActiveForm() != id || cfl_BodymorphRuntime.TierGlobal(id).GetValueInt() != 3 || Progress(id) >= Goal(id)
		Return
	EndIf
	If StorageUtil.AdjustFloatValue(Game.GetPlayer(), "Bodymorph.Trial." + id, amount) >= Goal(id)
		cfl_BodymorphRuntime.AddFieldNote(id, "Completed the mastery challenge.")
		cfl_BodymorphOptions.Research(Game.GetPlayer())
		Debug.Notification(cfl_BodymorphRuntime.FormName(id) + " mastery challenge complete.")
	EndIf
EndFunction

String Function Perk(Int id) Global
	Float factor = cfl_BodymorphRuntime.FormFactor(Game.GetPlayer(), id)
	If id == 1
		Return "Silver Tongue (+" + Math.Floor(15.0 * factor + 0.5) + " Speech)"
	ElseIf id == 2
		Return "Long Stride (+" + Math.Floor(50.0 * factor + 0.5) + " carry weight)"
	ElseIf id == 3
		Return "Deep Reserves (+" + Math.Floor(40.0 * factor + 0.5) + " Health)"
	ElseIf id == 4
		Return "Soft Step (+" + Math.Floor(20.0 * factor + 0.5) + " Sneak)"
	EndIf
	Return "Stone Skin (+" + Math.Floor(50.0 * factor + 0.5) + " armor)"
EndFunction

Float Function Bonus(Int tier, Float amount) Global
	If tier >= 4
		Return amount
	EndIf
	Return 0.0
EndFunction

Float Function RestLeft() Global
	Actor who = Game.GetPlayer()
	If StorageUtil.GetIntValue(who, "Bodymorph.TrollRest", 1) == 0
		Return 0.0
	EndIf
	Return PapyrusUtil.ClampFloat((StorageUtil.GetFloatValue(who, "Bodymorph.RestUntil") - Utility.GetCurrentGameTime()) * 1440.0, 0.0, 60.0)
EndFunction

Function Begin(Actor who, Int id) Global
	StorageUtil.SetFloatValue(who, "Bodymorph.MealAt", -30.0)
	If id == 4
		StorageUtil.SetFloatValue(who, "Bodymorph.QuietMile", 0.0)
	EndIf
	If id == 2
		StorageUtil.SetFloatValue(who, "Bodymorph.Gallop", 0.0)
	ElseIf id == 3
		StorageUtil.SetIntValue(who, "Bodymorph.MMEReady", 0)
	EndIf
	If id == 2 || id == 3
		StorageUtil.SetFloatValue(who, "Bodymorph.HerdCheck", -20.0)
		StorageUtil.SetIntValue(who, "Bodymorph.HerdNoticed", 0)
	EndIf
	StorageUtil.SetIntValue(who, "Bodymorph.WasFighting", 0)
	StorageUtil.SetFloatValue(who, "Bodymorph.Run", 0.0)
	StorageUtil.SetFloatValue(who, "Bodymorph.Dry", 0.0)
	StorageUtil.SetFloatValue(who, "Bodymorph.SocialAt", -30.0)
	StorageUtil.SetFloatValue(who, "Bodymorph.JumpAt", -5.0)
	StorageUtil.SetFloatValue(who, "Bodymorph.StrikeAt", -5.0)
	StorageUtil.SetFloatValue(who, "Bodymorph.AttentionAt", -30.0)
	StorageUtil.SetIntValue(who, "Bodymorph.Persuasion", Game.QueryStat("Persuasions"))
	StorageUtil.SetFloatValue(who, "Bodymorph.X", who.GetPositionX())
	StorageUtil.SetFloatValue(who, "Bodymorph.Y", who.GetPositionY())
	StorageUtil.SetFormValue(who, "Bodymorph.World", who.GetWorldSpace())
	StorageUtil.SetFormValue(who, "Bodymorph.Cell", who.GetParentCell())
EndFunction

; Optional private field note; it never substitutes for the mastery trial.
Function QuietMile(Actor who, Float distance, Bool safe) Global
	If cfl_BodymorphPowers.Practice(who) || cfl_BodymorphRuntime.ActiveForm() != 4 || cfl_BodymorphRuntime.Defeated(who)
		Return
	EndIf
	Int day = Math.Floor(Utility.GetCurrentGameTime())
	If StorageUtil.GetIntValue(who, "Bodymorph.QuietMileDay", -1) == day
		Return
	EndIf
	If distance > 0.0 && who.IsSneaking() && !who.IsSprinting() && !who.IsSwimming() && !who.IsOnMount() && !who.IsInCombat()
		Float total = StorageUtil.GetFloatValue(who, "Bodymorph.QuietMile")
		StorageUtil.SetFloatValue(who, "Bodymorph.QuietMile", PapyrusUtil.ClampFloat(total + distance, 0.0, 6000.0))
	EndIf
	If safe && !who.IsInCombat() && StorageUtil.GetFloatValue(who, "Bodymorph.QuietMile") >= 6000.0
		StorageUtil.SetIntValue(who, "Bodymorph.QuietMileDay", day)
		If cfl_BodymorphRuntime.FMRecoveryVisible(who)
			cfl_BodymorphRuntime.AddFieldNote(4, "Walked quietly during recovery and reached shelter.")
		Else
			cfl_BodymorphRuntime.AddFieldNote(4, "Walked quietly and reached shelter.")
		EndIf
	EndIf
EndFunction

; Keep the unscaled target in the effect. The ledger owns scaling and reversal.
Float Function Pace(Actor who, Int id, Int tier, Int owner, Float previous) Global
	Float target
	If id == 2
		Float stride = StorageUtil.GetFloatValue(who, "Bodymorph.Gallop")
		target = (20.0 + tier * 10.0) * (0.70 + 0.03 * stride)
	ElseIf id == 3
		target = -8.0 - tier * 2.0
		If StorageUtil.GetIntValue(who, "Bodymorph.MMEReady") == 1 && cfl_BodymorphRuntime.Enabled(3, "MME")
			Float capacity = StorageUtil.GetFloatValue(who, "MME.MilkMaid.MilkMaximum")
			Float amount = StorageUtil.GetFloatValue(who, "MME.MilkMaid.MilkCount", -1.0)
			If capacity > 0.0 && amount >= 0.0
				If amount < capacity * 0.75
					target += 4.0
				ElseIf amount < capacity
					target += 2.0
				EndIf
			EndIf
		EndIf
	Else
		Return previous
	EndIf
	If target != previous && cfl_BodymorphRuntime.Ledger().SetStat(who, owner, "SpeedMult", target)
		Return target
	EndIf
	Return previous
EndFunction

Float Function Travel(Actor who, Float delta) Global
	Float x = who.GetPositionX()
	Float y = who.GetPositionY()
	Float dx = x - StorageUtil.GetFloatValue(who, "Bodymorph.X", x)
	Float dy = y - StorageUtil.GetFloatValue(who, "Bodymorph.Y", y)
	WorldSpace world = who.GetWorldSpace()
	Cell place = who.GetParentCell()
	Bool same = world == StorageUtil.GetFormValue(who, "Bodymorph.World") && (world || place == StorageUtil.GetFormValue(who, "Bodymorph.Cell"))
	StorageUtil.SetFloatValue(who, "Bodymorph.X", x)
	StorageUtil.SetFloatValue(who, "Bodymorph.Y", y)
	StorageUtil.SetFormValue(who, "Bodymorph.World", world)
	StorageUtil.SetFormValue(who, "Bodymorph.Cell", place)
	Float distance = Math.Sqrt(dx * dx + dy * dy)
	If !same || distance > delta * 1300.0 || distance < 20.0
		Return 0.0
	EndIf
	Return distance
EndFunction

Bool Function DeliveryReady(Actor who) Global
	Return StorageUtil.GetFloatValue(who, "Bodymorph.Freight") >= 12000.0
EndFunction

String Function DeliveryHint() Global
	Return "Horseform bonus (+5). Sell any item and close barter with more gold."
EndFunction

Function Trade(Actor who, Int id) Global
	If id == 2 && DeliveryReady(who)
		StorageUtil.SetFloatValue(who, "Bodymorph.Freight", 0.0)
		cfl_BodymorphRuntime.AddFieldNote(2, "Completed a loaded journey and made a sale.")
		cfl_BodymorphRuntime.RecordActivity(2, 5.0)
		Advance(2, 1.0)
		Debug.Notification("Horseform sale bonus earned. +5 activity points.")
	ElseIf id == 1
		Float now = StorageUtil.GetFloatValue(who, "Bodymorph.Journal.Elapsed")
		If now - StorageUtil.GetFloatValue(who, "Bodymorph.SocialAt", -30.0) >= 20.0
			StorageUtil.SetFloatValue(who, "Bodymorph.SocialAt", now)
			cfl_BodymorphRuntime.RecordActivity(1, 2.0)
			Advance(1, 1.0)
		ElseIf StorageUtil.GetIntValue(who, "Bodymorph.Training.1") == 1
			Debug.Notification("Dollform trade too soon. Allow 20 seconds of play between trades.")
		EndIf
	EndIf
EndFunction

Bool Function IsMilkMaid(Form item) Global
	; Compare the defining plugin, including light plugins and overridden records.
	Return item && PO3_SKSEFunctions.GetFormModName(item, false) == "[Odd] MilkMaid.esp"
EndFunction

Int Function UniformPieces(Actor who) Global
	Int count = 0
	If IsMilkMaid(who.GetWornForm(Armor.GetMaskForSlot(32)))
		count += 1
	EndIf
	If IsMilkMaid(who.GetWornForm(Armor.GetMaskForSlot(52)))
		count += 1
	EndIf
	Return count
EndFunction

Bool Function HerdRace(Race species, Int id) Global
	If !species
		Return false
	ElseIf id == 3
		Return species == Game.GetFormFromFile(0x04E785, "Skyrim.esm")
	ElseIf id == 2
		Return species == Game.GetFormFromFile(0x0131FD, "Skyrim.esm") || species == Game.GetFormFromFile(0x0DE505, "Skyrim.esm")
	EndIf
	Return false
EndFunction

Function NoticeHerd(Actor who, Int id, Float elapsed) Global
	If elapsed - StorageUtil.GetFloatValue(who, "Bodymorph.HerdCheck", -20.0) < 20.0 || !cfl_BodymorphRuntime.Enabled(id, "Aura")
		Return
	EndIf
	StorageUtil.SetFloatValue(who, "Bodymorph.HerdCheck", elapsed)
	If !Game.IsPluginInstalled("SexLabAroused.esm")
		Return
	EndIf
	Actor[] nearby = MiscUtil.ScanCellNPCs(who, 768.0, None, true)
	Int i = nearby.Length
	While i > 0
		i -= 1
		Actor other = nearby[i]
		If other && other != who && HerdRace(other.GetRace(), id) && !other.IsDead() && !other.IsDisabled() && !other.IsInCombat() && !other.IsHostileToActor(who) && who.HasLOS(other)
			OArousedScript aroused = OArousedScript.GetOAroused()
			If aroused && cfl_BodymorphRuntime.ActiveForm() == id && !who.IsInCombat() && !cfl_BodymorphPowers.Practice(who)
				aroused.ModifyArousal(who, 6.0)
				If id == 2
					who.RestoreActorValue("Stamina", 10.0)
				EndIf
				If StorageUtil.GetIntValue(who, "Bodymorph.HerdNoticed") == 0
					StorageUtil.SetIntValue(who, "Bodymorph.HerdNoticed", 1)
					If id == 2
						Debug.Notification("Horseform. A nearby horse draws you in. +10 Stamina.")
					Else
						Debug.Notification("Cowform. You feel drawn to the nearby cow.")
					EndIf
				EndIf
			EndIf
			; A herd gives the same single pulse as one animal.
			Return
		EndIf
	EndWhile
EndFunction

Function Sample(Actor who, Int id, Float elapsed, Float delta) Global
	Bool fighting = who.IsInCombat()
	If !fighting && (id == 2 || id == 3)
		NoticeHerd(who, id, elapsed)
	EndIf
	If id == 1
		Int count = Game.QueryStat("Persuasions")
		If count > StorageUtil.GetIntValue(who, "Bodymorph.Persuasion", count)
			StorageUtil.SetIntValue(who, "Bodymorph.Persuasion", count)
			cfl_BodymorphRuntime.RecordActivity(1, 4.0)
			Advance(1, 1.0)
		EndIf
		If !fighting
			Location place = who.GetCurrentLocation()
			If place && (place.HasKeywordString("LocTypeCity") || place.HasKeywordString("LocTypeTown") || place.HasKeywordString("LocTypeInn"))
				Float points = delta / 15.0
				If !who.GetWornForm(Armor.GetMaskForSlot(32))
					points *= 1.5
				EndIf
				cfl_BodymorphRuntime.RecordActivity(1, points)
			EndIf
			If cfl_BodymorphRuntime.Enabled(1, "Aura") && !who.IsSneaking() && elapsed - StorageUtil.GetFloatValue(who, "Bodymorph.AttentionAt") >= 30.0
				Actor observer = Game.FindRandomActorFromRef(who, 500.0)
				If observer && observer != who && !observer.IsChild() && !observer.IsDead() && !observer.IsInCombat() && !observer.IsHostileToActor(who) && !observer.IsInDialogueWithPlayer() && !observer.GetCurrentScene() && observer.HasLOS(who)
					StorageUtil.SetFloatValue(who, "Bodymorph.AttentionAt", elapsed)
					observer.SetLookAt(who)
					Utility.WaitMenuMode(1.0)
					observer.ClearLookAt()
					cfl_BodymorphRuntime.RecordActivity(1, 0.5)
				EndIf
			EndIf
		EndIf
	ElseIf id == 2
		Float distance = Travel(who, delta)
		If distance > 0.0
			If !who.IsRunning() && !who.IsSprinting() && !who.IsOnMount() && !who.IsSwimming() && !cfl_BodymorphPowers.Practice(who)
				who.RestoreActorValue("Stamina", delta * 2.0)
			EndIf
			cfl_BodymorphRuntime.RecordActivity(2, distance / 6000.0)
			If who.GetActorValue("InventoryWeight") >= who.GetActorValue("CarryWeight") * 0.50 && !DeliveryReady(who)
				If StorageUtil.AdjustFloatValue(who, "Bodymorph.Freight", distance) >= 12000.0
					Debug.Notification(DeliveryHint())
				EndIf
			EndIf
		EndIf
		If distance > 0.0 && (who.IsRunning() || who.IsSprinting()) && !who.IsOnMount() && !who.IsSwimming()
			Float stride = StorageUtil.GetFloatValue(who, "Bodymorph.Gallop")
			If stride < 10.0
				StorageUtil.SetFloatValue(who, "Bodymorph.Gallop", PapyrusUtil.ClampFloat(stride + delta, 0.0, 10.0))
			EndIf
			If StorageUtil.AdjustFloatValue(who, "Bodymorph.Run", delta) >= 20.0
				cfl_BodymorphRuntime.RecordActivity(2, 0.5)
				StorageUtil.SetFloatValue(who, "Bodymorph.Run", 0.0)
			EndIf
		Else
			StorageUtil.SetFloatValue(who, "Bodymorph.Gallop", 0.0)
			StorageUtil.SetFloatValue(who, "Bodymorph.Run", 0.0)
		EndIf
	ElseIf id == 4
		Float distance = Travel(who, delta)
		Location shelter = who.GetCurrentLocation()
		Bool safe = shelter && (shelter.HasKeywordString("LocTypeInn") || shelter.HasKeywordString("LocTypePlayerHouse"))
		QuietMile(who, distance, safe)
		If who.IsSneaking() && !who.IsSprinting() && !who.IsOnMount() && !who.IsSwimming() && !cfl_BodymorphPowers.Practice(who)
			who.RestoreActorValue("Stamina", delta * 1.5)
		EndIf
		If who.IsSneaking() && distance > 0.0
			Advance(4, distance)
			cfl_BodymorphRuntime.RecordActivity(4, delta / 10.0)
		EndIf
		If !fighting && StorageUtil.GetIntValue(who, "Bodymorph.WasFighting") == 1 && (who.IsSneaking() || who.IsSprinting())
			Advance(4, 12000.0)
			cfl_BodymorphRuntime.RecordActivity(4, 4.0)
			who.RestoreActorValue("Stamina", 25.0)
			Debug.Notification("Rabbitform escape. You recover 25 stamina.")
		EndIf
		StorageUtil.SetIntValue(who, "Bodymorph.WasFighting", fighting as Int)
	ElseIf id == 5 && fighting
		Advance(5, delta)
	EndIf
EndFunction
