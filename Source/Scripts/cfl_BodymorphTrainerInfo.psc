Scriptname cfl_BodymorphTrainerInfo extends TopicInfo Hidden

Int Property FormId Auto
Bool Property CompleteLesson = false Auto

Function Fragment_0(ObjectReference akSpeakerRef)
	If FormId == 6
		cfl_BodymorphOptions.Research(Game.GetPlayer(), true)
	ElseIf CompleteLesson
		cfl_BodymorphRuntime.FinishTraining(FormId)
	Else
		cfl_BodymorphRuntime.StartTraining(FormId)
	EndIf
EndFunction
