Scriptname cfl_BodymorphSGO Hidden

SGO4_QuestController_Main Function API() Global
	If Game.GetModByName("SGO4IF.esp") == 255
		Return None
	EndIf
	Return Game.GetFormFromFile(0x000821, "SGO4IF.esp") as SGO4_QuestController_Main
EndFunction

Bool Function Ready() Global
	SGO4_QuestController_Main main = API()
	Return cfl_BodymorphRuntime.Enabled(3, "SGO") && main && main.Data
EndFunction

Function Apply(Actor akActor, Int aiForm, Int aiTier, Int aiToken) Global
	SGO4_QuestController_Main main = API()
	If !main || !main.Data || !cfl_BodymorphRuntime.Enabled(aiForm, "SGO")
		Return
	EndIf
	String modKey = ".BodymorphAlterations." + aiToken
	If aiForm == 4
		main.Data.ActorModSetValue(akActor, "SGO4.ActorMod.GemsRate", modKey, 0.25 + (aiTier * 0.10))
	ElseIf aiForm == 3
		main.Data.ActorModSetValue(akActor, "SGO4.ActorMod.MilkRate", modKey, 0.25 + (aiTier * 0.10))
	EndIf
EndFunction

Function Remove(Actor akActor, Int aiToken) Global
	SGO4_QuestController_Main main = API()
	If main && main.Data
		String modKey = ".BodymorphAlterations." + aiToken
		main.Data.ActorModUnsetValue(akActor, "SGO4.ActorMod.GemsRate", modKey)
		main.Data.ActorModUnsetValue(akActor, "SGO4.ActorMod.MilkRate", modKey)
	EndIf
EndFunction

Function Sample(Actor akActor, Int aiForm, Float afDelta) Global
	If aiForm != 3 && aiForm != 4
		Return
	EndIf
	If !cfl_BodymorphRuntime.Enabled(aiForm, "SGO")
		Return
	EndIf
	SGO4_QuestController_Main main = API()
	If !main || !main.Data
		Return
	EndIf
	If aiForm == 4 && main.Data.ActorIsPregnant(akActor)
		cfl_BodymorphRuntime.RecordActivity(4, afDelta / 20.0)
	ElseIf aiForm == 3
		Float currentMilk = main.Data.ActorMilkAmount(akActor, true)
		Float previous = StorageUtil.GetFloatValue(akActor, "Bodymorph.SGO.LastMilk", currentMilk)
		StorageUtil.SetFloatValue(akActor, "Bodymorph.SGO.LastMilk", currentMilk)
		If currentMilk > previous
			cfl_BodymorphRuntime.Produced(akActor, currentMilk - previous)
		EndIf
	EndIf
EndFunction
