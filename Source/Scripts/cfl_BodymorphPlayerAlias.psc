Scriptname cfl_BodymorphPlayerAlias extends ReferenceAlias

Int _tradeForm
Int _tradeGold
Int _tradeOwner

Bool Function IsMilkDrink(Potion item)
	If item == Game.GetFormFromFile(0x3534, "HearthFires.esm")
		Return true
	EndIf
	String origin = PO3_SKSEFunctions.GetFormModName(item, false)
	If origin == "MilkModNEW.esp"
		Return StringUtil.Find(PO3_SKSEFunctions.GetFormEditorID(item), "MME_Milk_") == 0
	ElseIf origin == "hydra_slavegirls.esp"
		Return StringUtil.Find(PO3_SKSEFunctions.GetFormEditorID(item), "hyd_milk_") == 0
	EndIf
	Return false
EndFunction

Bool Function IsFreshProduce(Potion meal)
	; Base forms survive food-overhaul renames. Exclude pies, soups and potions.
	Return meal == Game.GetForm(0x64B3F) || meal == Game.GetForm(0x64B40) || meal == Game.GetForm(0x64B41) || meal == Game.GetForm(0x64B42)
EndFunction

Event OnObjectEquipped(Form akBaseObject, ObjectReference akReference)
	If akBaseObject as Spell
		CheckTrollHands()
	EndIf
	Potion meal = akBaseObject as Potion
	If !meal || meal.IsPoison() || cfl_BodymorphRuntime.ActiveForm() != 3
		Return
	EndIf
	Actor who = Game.GetPlayer()
	If cfl_BodymorphRuntime.Defeated(who) || StorageUtil.GetIntValue(who, "Bodymorph.Interrupted") == 1
		Return
	EndIf
	If cfl_BodymorphPowers.Practice(who) || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1 || !who.HasMagicEffect(cfl_BodymorphRuntime.FormSpell(3).GetNthEffectMagicEffect(0))
		Return
	EndIf
	Bool milkDrink = IsMilkDrink(meal)
	If !milkDrink && !meal.IsFood()
		Return
	EndIf
	Float elapsed = StorageUtil.GetFloatValue(who, "Bodymorph.Journal.Elapsed")
	If elapsed - StorageUtil.GetFloatValue(who, "Bodymorph.MealAt", -30.0) >= 30.0
		StorageUtil.SetFloatValue(who, "Bodymorph.MealAt", elapsed)
		cfl_BodymorphRuntime.RecordActivity(3, 2.0)
		String points = "2"
		Int pieces = cfl_BodymorphJourney.UniformPieces(who)
		If pieces == 1
			points = "2.5"
		ElseIf pieces == 2
			points = "3"
		EndIf
		If IsFreshProduce(meal)
			who.RestoreActorValue("Stamina", 15.0)
			Debug.Notification("Cowform. Grazing gives +" + points + " practice and 15 Stamina.")
		ElseIf milkDrink
			Float stock = StorageUtil.GetFloatValue(who, "Bodymorph.Reserves")
			StorageUtil.SetFloatValue(who, "Bodymorph.Reserves", PapyrusUtil.ClampFloat(stock + 0.6, 0.0, 3.0))
			Debug.Notification("Cowform. Milk gives +" + points + " practice and extra reserves.")
		Else
			Debug.Notification("Cowform. +" + points + " practice points from food or drink.")
		EndIf
	EndIf
EndEvent

Event OnInit()
	RegisterDefeatEvents()
	RegisterForModEvent("BodymorphFMSettings", "OnFMSettings")
	RefreshFMObservation()
	RegisterForModEvent("MME_MilkingDone", "OnMMEMilked")
	RegisterForSingleUpdate(3.0)
EndEvent

Event OnPlayerLoadGame()
	RegisterDefeatEvents()
	RegisterForModEvent("BodymorphFMSettings", "OnFMSettings")
	RefreshFMObservation()
	RegisterForModEvent("MME_MilkingDone", "OnMMEMilked")
	; Drop menu requests saved before the timer fired. Leave a live rehearsal alone.
	cfl_DollformMCM config = cfl_BodymorphRuntime.Menu()
	If config
		config.CancelPreview(true)
	EndIf
	RegisterForSingleUpdate(3.0)
EndEvent

Function RefreshFMObservation()
	Actor who = Game.GetPlayer()
	StorageUtil.UnsetIntValue(who, "Bodymorph.FM.Recovery")
	StorageUtil.UnsetFloatValue(who, "Bodymorph.FM.At")
	UnregisterForModEvent("FMPatchWidgetUpdate")
	If StorageUtil.GetIntValue(who, "Bodymorph.FM.Observe") == 1 && Game.IsPluginInstalled("Fertility Mode 3 Fixes and Updates.esp")
		RegisterForModEvent("FMPatchWidgetUpdate", "OnFMWidget")
	EndIf
EndFunction

Event OnFMSettings(String eventName, String arg, Float value, Form sender)
	RefreshFMObservation()
EndEvent

Event OnFMWidget(Float alpha, String widgetText, Int stateId, Float percent, Float left, Float top)
	Actor who = Game.GetPlayer()
	If StorageUtil.GetIntValue(who, "Bodymorph.FM.Observe") != 1
		Return
	EndIf
	; Never save the provider's text or hidden widget state.
	If alpha <= 0.0 || widgetText == "" || widgetText == " " || stateId != 8
		StorageUtil.UnsetIntValue(who, "Bodymorph.FM.Recovery")
		StorageUtil.UnsetFloatValue(who, "Bodymorph.FM.At")
		Return
	EndIf
	StorageUtil.SetIntValue(who, "Bodymorph.FM.Recovery", 1)
	StorageUtil.SetFloatValue(who, "Bodymorph.FM.At", Utility.GetCurrentGameTime())
EndEvent

Function RegisterDefeatEvents()
	If Game.IsPluginInstalled("Acheron.esm")
		Acheron.RegisterForActorDefeated_Alias(Self)
		Acheron.RegisterForActorRescued_Alias(Self)
	EndIf
	If cfl_BodymorphRuntime.Defeated(Game.GetPlayer())
		MarkInterrupted()
	EndIf
EndFunction

Function MarkInterrupted()
	Actor who = Game.GetPlayer()
	StorageUtil.SetIntValue(who, "Bodymorph.Interrupted", 1)
	StorageUtil.SetIntValue(who, "Bodymorph.WasFighting", 0)
EndFunction

Event OnActorDefeated(Actor akVictim)
	If akVictim == Game.GetPlayer()
		MarkInterrupted()
	EndIf
EndEvent

Event OnActorRescued(Actor akVictim)
	If akVictim == Game.GetPlayer()
		MarkInterrupted()
	EndIf
EndEvent

Event OnUpdate()
	Actor player = Game.GetPlayer()
	cfl_BodymorphRuntime.InitializeTraining()
	_tradeForm = 0
	RegisterForMenu("BarterMenu")
	RegisterForMenu("MagicMenu")
	RegisterForMenu("FavoritesMenu")
	RegisterForAnimationEvent(player, "JumpUp")
	RegisterForAnimationEvent(player, "weaponSwing")
	RegisterForAnimationEvent(player, "weaponLeftSwing")
	RegisterForModEvent("SGO4.ActorSpawnMilk", "OnMilk")
	RegisterForModEvent("SGO4.ActorSpawnGem", "OnGem")
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	Int active = cfl_BodymorphRuntime.ActiveForm()
	If journal && (journal.Pending() || (active >= 1 && active <= 5)) && !journal.Writing() && !cfl_BodymorphRuntime.HasLiveForm()
		cfl_BodymorphRuntime.Menu().RunFormRecovery()
	EndIf
	; Serialize restoration with startup and fade. The earlier recovery may have
	; released the previous token, so re-read the live owner under the guard.
	If journal && !journal.Writing() && journal.Enter()
		active = cfl_BodymorphRuntime.ActiveForm()
		If !journal.Writing() && active >= 1 && active <= 5 && journal.Pending() && cfl_BodymorphRuntime.HasLiveForm()
			If active == 2 || active == 5
				journal.BlockTrollSpells(player, journal.Token())
			ElseIf active == 4
				journal.ApplyVieraEars(player, journal.Token())
			EndIf
			journal.ApplyAccessories(player, active, journal.Token(), true)
			cfl_BodymorphPowers.EquipPower(player, active, StorageUtil.GetIntValue(player, "Bodymorph.Journal.Tier", cfl_BodymorphRuntime.TierGlobal(active).GetValueInt()), journal.Token())
		ElseIf !journal.Writing() && active == 0 && !journal.Pending()
			cfl_BodymorphPowers.Retire(player)
			cfl_BodymorphRuntime.Menu().RetireOldBrands()
		EndIf
		journal.LeavePower()
		If active == 0
			cfl_BodymorphOptions.RefreshTraces(player)
		EndIf
	EndIf
	cfl_BodymorphOptions.Research(player)
	cfl_BodymorphDescriptions.RefreshAll()
EndEvent

Event OnMenuOpen(String menuName)
	If menuName == "MagicMenu"
		; Recalculate inactive cards after training or making Alteration legendary.
		cfl_BodymorphDescriptions.RefreshAll()
	ElseIf menuName == "BarterMenu" && !cfl_BodymorphPowers.Practice(Game.GetPlayer())
		_tradeForm = cfl_BodymorphRuntime.ActiveForm()
		_tradeOwner = cfl_BodymorphRuntime.Ledger().Token()
		_tradeGold = Game.GetPlayer().GetItemCount(Game.GetForm(0xF))
	EndIf
EndEvent

Function CheckTrollHands()
	Int formId = cfl_BodymorphRuntime.ActiveForm()
	If formId == 2 || formId == 5
		cfl_BodymorphLedger hands = cfl_BodymorphRuntime.Ledger()
		If hands && !hands.Writing()
			hands.BlockTrollSpells(Game.GetPlayer(), hands.Token())
		EndIf
	EndIf
EndFunction

Event OnMenuClose(String menuName)
	If menuName == "MagicMenu" || menuName == "FavoritesMenu"
		CheckTrollHands()
		Return
	EndIf
	If menuName != "BarterMenu" || _tradeForm < 1 || _tradeForm > 2
		Return
	EndIf
	Int id = _tradeForm
	_tradeForm = 0
	Actor who = Game.GetPlayer()
	Int gold = who.GetItemCount(Game.GetForm(0xF))
	If cfl_BodymorphPowers.Practice(who) || id != cfl_BodymorphRuntime.ActiveForm() || _tradeOwner != cfl_BodymorphRuntime.Ledger().Token()
		Return
	EndIf
	If (id == 1 && gold != _tradeGold) || (id == 2 && gold > _tradeGold)
		cfl_BodymorphJourney.Trade(who, id)
	ElseIf id == 2 && cfl_BodymorphJourney.DeliveryReady(who)
		Debug.Notification("Horseform bonus still available. Sell more than you spend.")
	ElseIf id == 1 && StorageUtil.GetIntValue(who, "Bodymorph.Training.1") == 1
		Debug.Notification("Dollform practice needs a change in gold. Buy or sell, then close barter.")
	EndIf
EndEvent

Event OnAnimationEvent(ObjectReference akSource, String asEventName)
	If akSource != Game.GetPlayer()
		Return
	EndIf
	Int active = cfl_BodymorphRuntime.ActiveForm()
	If active == 4 && asEventName == "JumpUp"
		Float now = StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.Journal.Elapsed")
		If now - StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.JumpAt", -5.0) >= 5.0
			StorageUtil.SetFloatValue(Game.GetPlayer(), "Bodymorph.JumpAt", now)
			cfl_BodymorphRuntime.RecordActivity(4, 0.5)
		EndIf
	ElseIf active == 5 && asEventName != "JumpUp" && Game.GetPlayer().IsInCombat()
		Weapon weaponForm = Game.GetPlayer().GetEquippedWeapon()
		If !weaponForm || (weaponForm.GetWeaponType() != 7 && weaponForm.GetWeaponType() != 9)
			Float tick = StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.Journal.Elapsed")
			If tick - StorageUtil.GetFloatValue(Game.GetPlayer(), "Bodymorph.StrikeAt", -5.0) >= 5.0
				StorageUtil.SetFloatValue(Game.GetPlayer(), "Bodymorph.StrikeAt", tick)
				cfl_BodymorphRuntime.RecordActivity(5, 0.5)
			EndIf
		EndIf
	EndIf
EndEvent

; MME sends the same completion event for the Survival wheel and its own action.
Event OnMMEMilked(Form akWho, Int bottles, Int aiUnused, Int aiOther)
	Actor who = Game.GetPlayer()
	If akWho != who || cfl_BodymorphRuntime.ActiveForm() != 3 || !cfl_BodymorphRuntime.Enabled(3, "MME")
		Return
	EndIf
	If cfl_BodymorphPowers.Practice(who) || StorageUtil.GetIntValue(who, "Bodymorph.Journal.State") != 1
		Return
	EndIf
	If cfl_BodymorphRuntime.Defeated(who) || StorageUtil.GetIntValue(who, "Bodymorph.Interrupted") == 1
		Return
	EndIf
	Spell cow = cfl_BodymorphRuntime.FormSpell(3)
	If !cow || !who.HasMagicEffect(cow.GetNthEffectMagicEffect(0))
		Return
	EndIf
	If bottles <= 0
		Debug.Notification("Cowform. No milk collected. No practice earned.")
		Return
	EndIf
	Int day = Math.Floor(Utility.GetCurrentGameTime())
	If StorageUtil.GetIntValue(who, "Bodymorph.Notebook.MilkDay", -1) != day
		StorageUtil.SetIntValue(who, "Bodymorph.Notebook.MilkDay", day)
		cfl_BodymorphRuntime.AddFieldNote(3, "Completed a milking session.")
	EndIf
	Float before = cfl_BodymorphRuntime.Activity(3)
	cfl_BodymorphRuntime.RecordActivity(3, 3.0)
	Float points = cfl_BodymorphRuntime.Activity(3) - before
	If points > 0.0
		Game.AdvanceSkill("Alteration", 10.0)
		Debug.Notification("Cowform milking. +" + cfl_BodymorphRuntime.Menu().FormatFloat(points) + " practice, +10 Alteration XP.")
	EndIf
EndEvent

Event OnMilk(Form akWho)
	If akWho == Game.GetPlayer() && cfl_BodymorphRuntime.Enabled(3, "SGO")
		cfl_BodymorphRuntime.RecordActivity(3, 3.0)
	EndIf
EndEvent

Event OnGem(Form akWho)
	If akWho == Game.GetPlayer() && cfl_BodymorphRuntime.Enabled(4, "SGO")
		cfl_BodymorphRuntime.RecordActivity(4, 5.0)
	EndIf
EndEvent
