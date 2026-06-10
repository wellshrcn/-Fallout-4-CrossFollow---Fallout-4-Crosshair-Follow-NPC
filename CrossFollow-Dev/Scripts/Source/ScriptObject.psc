Scriptname ScriptObject Native Hidden

Function RegisterForKey(int key) Native
Function RegisterForControl(string control) Native
Function RegisterForExternalEvent(string eventName, string callback) Native
Function RegisterForRemoteEvent(ScriptObject akEventSource, string asEventName) Native
Function CancelTimer(int aiTimerID = 0) Native
Function StartTimer(float afInterval, int aiTimerID = 0) Native

Event OnKeyDown(int keyCode)
EndEvent

Event OnControlDown(string control)
EndEvent

Event OnTimer(int aiTimerID)
EndEvent

Event OnTranslationComplete()
EndEvent
