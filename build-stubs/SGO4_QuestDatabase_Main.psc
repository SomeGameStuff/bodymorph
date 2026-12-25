Scriptname SGO4_QuestDatabase_Main extends Quest
Function ActorModSetValue(Actor Who, String What, String ModKey, Float Val = 0.0)
EndFunction
Function ActorModUnsetValue(Actor Who, String What, String ModKey)
EndFunction
Bool Function ActorIsPregnant(Actor Who)
	Return false
EndFunction
Float Function ActorMilkAmount(Actor Who, Bool Limit = true)
	Return 0.0
EndFunction
