Scriptname User:MyMod:FollowNPCPlayerAlias extends ReferenceAlias

Actor _FollowTarget = None
ObjectReference _FollowMarker = None
Bool _IsFollowing = False
Float _SavedPlayerSpeedMult = 100.0

Int Property KEY_L = 76 AutoReadOnly Hidden
Int Property MARKER_FORM_ID = 33 AutoReadOnly Hidden
{ Fallout4.esm XMarkerHeading }

Int Property SPEED_MULT_FORM_ID = 730 AutoReadOnly Hidden
{ Fallout4.esm SpeedMult = 0x2DA }

Float Property FollowMinDistance = 96.0 Auto Const
Float Property FollowMaxDistance = 4096.0 Auto Const
Float Property FollowYOffset = -140.0 Auto Const
Float Property DefaultSpeedMult = 100.0 Auto Const
Float Property WalkFollowPercent = 50.0 Auto Const
{ PathToReference: 0=走, 100=跑 }
Float Property SneakWalkRunPercent = 15.0 Auto Const
Float Property CatchUpWalkRunPercent = 100.0 Auto Const
Float Property MinWalkRunPercent = 50.0 Auto Const

ActorValue _SpeedMultAv = None

Event OnAliasInit()
	InitFollowControls()
EndEvent

Event OnPlayerLoadGame()
	InitFollowControls()
EndEvent

Function InitFollowControls()
	RegisterForKey(KEY_L)
	RegisterFollowCancelKeys()
	RegisterFollowCancelControls()
	Debug.Notification("跟随模组：已就绪")
	Debug.Trace("MyMod Follow: ready", 0)
EndFunction

Actor Function GetPlayerActor()
	Actor akPlayer = Self.GetActorReference()
	If akPlayer != None
		Return akPlayer
	EndIf
	Return Game.GetPlayer()
EndFunction

Function RegisterFollowCancelKeys()
	int keyCode = 0
	While keyCode <= 255
		RegisterForKey(keyCode)
		keyCode += 1
	EndWhile
EndFunction

Function RegisterFollowCancelControls()
	RegisterForControl("Forward")
	RegisterForControl("Back")
	RegisterForControl("Strafe Left")
	RegisterForControl("Strafe Right")
	RegisterForControl("Jump")
	RegisterForControl("Sprint")
	RegisterForControl("Sneak")
	RegisterForControl("Activate")
	RegisterForControl("Ready Weapon")
	RegisterForControl("Run")
	RegisterForControl("Toggle Always Run")
	RegisterForControl("Auto-Move")
EndFunction

Event OnControlDown(string control)
	If _IsFollowing && !IsMenuBlockingInput()
		StopFollowing()
	EndIf
EndEvent

Bool Function IsMenuBlockingInput()
	If Utility.IsInMenuMode()
		Return True
	EndIf
	If UI.IsMenuOpen("DialogueMenu") || UI.IsMenuOpen("PipboyMenu") || UI.IsMenuOpen("ContainerMenu") || UI.IsMenuOpen("LockpickMenu")
		Return True
	EndIf
	Return False
EndFunction

Event OnKeyDown(int keyCode)
	If IsMenuBlockingInput()
		Return
	EndIf

	If _IsFollowing
		StopFollowing()
		Return
	EndIf

	If keyCode != KEY_L
		Return
	EndIf

	Actor target = GetCrosshairNPC()
	If target == None
		Debug.Notification("准星下没有 NPC")
		Return
	EndIf

	StartFollowing(target)
EndEvent

Actor Function GetCrosshairNPC()
	ObjectReference crossRef = LL_FourPlay.LastCrossHairRef()
	If crossRef == None
		Return None
	EndIf

	Actor akTarget = crossRef as Actor
	If akTarget == None
		Return None
	EndIf
	If akTarget == GetPlayerActor()
		Return None
	EndIf
	If akTarget.IsDead()
		Return None
	EndIf
	If !akTarget.Is3DLoaded()
		Return None
	EndIf

	Return akTarget
EndFunction

ActorValue Function GetSpeedMultAv()
	If _SpeedMultAv == None
		_SpeedMultAv = Game.GetFormFromFile(SPEED_MULT_FORM_ID, "Fallout4.esm") as ActorValue
	EndIf
	Return _SpeedMultAv
EndFunction

Function EnsureFollowMarker()
	If _FollowMarker != None
		Return
	EndIf

	Form markerForm = Game.GetFormFromFile(MARKER_FORM_ID, "Fallout4.esm")
	If markerForm == None
		Return
	EndIf

	Actor akPlayer = GetPlayerActor()
	If akPlayer == None
		Return
	EndIf
	_FollowMarker = akPlayer.PlaceAtMe(markerForm, 1, false, true, false)
EndFunction

Float Function GetTargetWalkRunPercent()
	If _FollowTarget == None
		Return 0.0
	EndIf

	If _FollowTarget.IsSprinting()
		Return 100.0
	EndIf

	If _FollowTarget.IsRunning()
		Return 100.0
	EndIf

	If _FollowTarget.IsSneaking()
		Return SneakWalkRunPercent
	EndIf

	Return WalkFollowPercent
EndFunction

Float Function GetFollowWalkRunPercent(Float gapDistance)
	Float walkRun = GetTargetWalkRunPercent()
	If gapDistance > FollowMinDistance * 2.0
		walkRun = CatchUpWalkRunPercent
	ElseIf gapDistance > FollowMinDistance
		walkRun = Math.Max(walkRun, WalkFollowPercent)
	EndIf
	If walkRun < MinWalkRunPercent
		walkRun = MinWalkRunPercent
	EndIf
	Return walkRun
EndFunction

Function SyncPlayerSpeedToTarget()
	{ 不复制 NPC 的 SpeedMult，避免被 debuff 拖慢；PathToReference 的 walkRun 控制步态 }
EndFunction

Function RestorePlayerSpeed()
	Actor akPlayer = GetPlayerActor()
	ActorValue speedMult = GetSpeedMultAv()
	If akPlayer == None || speedMult == None
		Return
	EndIf
	akPlayer.SetValue(speedMult, _SavedPlayerSpeedMult)
EndFunction

Function UpdateFollowMarkerPosition()
	If _FollowMarker == None || _FollowTarget == None
		Return
	EndIf
	_FollowMarker.MoveTo(_FollowTarget, 0.0, FollowYOffset, 0.0, True)
EndFunction

Function StartFollowing(Actor akTarget)
	EnsureFollowMarker()
	If _FollowMarker == None
		Debug.Notification("跟随标记创建失败")
		Return
	EndIf

	Actor akPlayer = GetPlayerActor()
	If akPlayer == None
		Debug.Notification("无法获取玩家引用")
		Return
	EndIf

	_FollowTarget = akTarget
	_IsFollowing = True
	ActorValue speedMult = GetSpeedMultAv()
	If speedMult != None
		_SavedPlayerSpeedMult = akPlayer.GetValue(speedMult)
	EndIf
	SyncPlayerSpeedToTarget()
	UpdateFollowMarkerPosition()
	Game.SetPlayerAIDriven(True)
	Debug.Notification("开始跟随 NPC")
	StartTimer(0.0, 1)
EndFunction

Function StopFollowing()
	If !_IsFollowing
		Return
	EndIf

	_IsFollowing = False
	_FollowTarget = None
	CancelTimer(1)
	Game.SetPlayerAIDriven(False)
	Actor akPlayer = GetPlayerActor()
	If akPlayer != None
		akPlayer.EvaluatePackage(False)
	EndIf
	RestorePlayerSpeed()
	Debug.Notification("已停止跟随")
EndFunction

Function FollowStep()
	Actor akPlayer = GetPlayerActor()
	If !_IsFollowing || akPlayer == None || _FollowTarget == None || _FollowMarker == None
		Return
	EndIf

	If _FollowTarget.IsDead() || !_FollowTarget.Is3DLoaded()
		StopFollowing()
		Return
	EndIf

	UpdateFollowMarkerPosition()
	SyncPlayerSpeedToTarget()

	Float gapDistance = (akPlayer as ObjectReference).GetDistance(_FollowMarker)
	If gapDistance > FollowMaxDistance
		StopFollowing()
		Return
	EndIf

	If gapDistance <= FollowMinDistance && !_FollowTarget.IsSprinting() && !_FollowTarget.IsRunning()
		Return
	EndIf

	Float walkRun = GetFollowWalkRunPercent(gapDistance)
	akPlayer.PathToReference(_FollowMarker, walkRun)
	akPlayer.EvaluatePackage(False)
EndFunction

Event OnTimer(int aiTimerID)
	If aiTimerID != 1
		Return
	EndIf

	If !_IsFollowing
		Return
	EndIf

	FollowStep()

	If _IsFollowing
		StartTimer(0.15, 1)
	EndIf
EndEvent
