Scriptname cfl_BodymorphSignatureEffect extends ActiveMagicEffect

Int Property FormId Auto

Event OnEffectStart(Actor target, Actor caster)
	If target != Game.GetPlayer() || caster != target || FormId < 1 || FormId > 5
		Return
	EndIf
	cfl_BodymorphLedger journal = cfl_BodymorphRuntime.Ledger()
	If !journal || journal.Writing() || !journal.Enter()
		Debug.Notification("Wait for the transformation to settle.")
		Return
	EndIf
	; Serialize activation against fade, recovery and a second queued use.
	cfl_BodymorphPowers.Activate(target, FormId, journal)
	journal.LeavePower()
EndEvent
