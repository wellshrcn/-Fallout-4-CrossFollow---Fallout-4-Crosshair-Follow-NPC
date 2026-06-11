Scriptname User:MyMod:FollowQuest extends Quest

Actor _FollowTarget = None
ObjectReference _FollowMarker = None
Bool _IsFollowing = False
Bool _ShouldChase = False
Float _SavedPlayerSpeedMult = 100.0
Bool _Bootstrapped = False
Bool _IgnoreLRepeat = False

Int Property KEY_L = 76 AutoReadOnly Hidden
Int Property MARKER_FORM_ID = 59 AutoReadOnly Hidden
Int Property SPEED_MULT_FORM_ID = 730 AutoReadOnly Hidden
Int Property ALIAS_MARKER_ID = 11 AutoReadOnly Hidden
Int Property STAGE_FOLLOWING = 10 AutoReadOnly Hidden
Int Property TIMER_FOLLOW = 3 AutoReadOnly Hidden
Int Property TIMER_IGNORE_L = 2 AutoReadOnly Hidden

Float Property GameUnitsPerMeter = 128.0 Auto Const
Float Property FollowTightMeters = 3.0 Auto Const
Float Property FollowStopMeters = 0.6 Auto Const
Float Property FollowYOffset = -72.0 Auto Const
Float Property FollowMaxDistance = 4096.0 Auto Const
Float Property TimerInterval = 0.15 Auto Const
{ 高频 timer：每次 tick 更新 marker → 新的 PathToReference 中断旧的 → 实时换向 }
Float Property DefaultSpeedMult = 100.0 Auto Const
Float Property FarFollowSpeedMult = 200.0 Auto Const
Float Property NearFollowSpeedMult = 120.0 Auto Const
Float Property NpcMoveThreshold = 16.0 Auto Const
{ NPC 位移大于此值视为"在移动" }
Float Property MarkerMoveThreshold = 64.0 Auto Const
{ marker 位移小于此值时不重定向 PathToReference，避免高频打断导致抽搐 }
Float Property PathSpeed = 0.95 Auto Const
{ 0.95 而非 1.0：PathToReference 边界值在部分引擎版本可能被判无效 }

ActorValue _SpeedMultAv = None
Float _LastNpcX = 0.0
Float _LastNpcY = 0.0
Float _LastNpcZ = 0.0
Bool _HasNpcSample = False
Float _LastMarkerX = 0.0
Float _LastMarkerY = 0.0
Float _LastMarkerZ = 0.0
Bool _HasMarkerSample = False

Float Property FollowTightDistance Auto Hidden
Float Property FollowStopDistance Auto Hidden

Event OnInit()
	Bootstrap()
EndEvent

Event Actor.OnPlayerLoadGame(Actor akSender)
	Bootstrap()
EndEvent

Function Bootstrap()
	InitDistanceConstants()
	If !Self.IsRunning()
		Self.Start()
	EndIf
	If _Bootstrapped
		InitFollowControls()
		Return
	EndIf
	_Bootstrapped = True
	RegisterForRemoteEvent(Game.GetPlayer(), "OnPlayerLoadGame")
	InitFollowControls()
	Debug.Trace("MyMod Follow: Bootstrap completed, keys registered", 0)
EndFunction

Function InitDistanceConstants()
	FollowTightDistance = FollowTightMeters * GameUnitsPerMeter
	FollowStopDistance = FollowStopMeters * GameUnitsPerMeter
EndFunction

Function InitFollowControls()
	RegisterForKey(KEY_L)
	RegisterFollowCancelKeys()
	RegisterFollowCancelControls()
	Debug.Notification("跟随模组：已就绪")
	Debug.Trace("MyMod Follow: ready", 0)
EndFunction

Actor Function GetPlayerActor()
	Return Game.GetPlayer()
EndFunction

ReferenceAlias Function GetFollowMarkerAlias()
	Return Self.GetAlias(ALIAS_MARKER_ID) as ReferenceAlias
EndFunction

Function RegisterFollowCancelKeys()
	int[] cancelKeys = new int[3]
	cancelKeys[0] = 1
	cancelKeys[1] = 57
	cancelKeys[2] = 42
	int i = 0
	While i < cancelKeys.Length
		RegisterForKey(cancelKeys[i])
		i += 1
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

	If keyCode == KEY_L
		If _IgnoreLRepeat
			Return
		EndIf
		_IgnoreLRepeat = True
		StartTimer(0.25, TIMER_IGNORE_L)
		If _IsFollowing
			StopFollowing()
		Else
			Actor target = GetCrosshairNPC()
			If target == None
				Debug.Notification("准星下没有 NPC")
			Else
				StartFollowing(target)
			EndIf
		EndIf
		Return
	EndIf

	If _IsFollowing
		StopFollowing()
	EndIf
EndEvent

Actor Function GetCrosshairNPC()
	ObjectReference crossRef = LL_FourPlay.LastCrossHairRef()
	If crossRef == None
		Return None
	EndIf
	Actor akTarget = crossRef as Actor
	If akTarget == None || akTarget == GetPlayerActor()
		Return None
	EndIf
	If akTarget.IsDead() || !akTarget.Is3DLoaded()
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
	ReferenceAlias markerAlias = GetFollowMarkerAlias()
	If markerAlias != None
		_FollowMarker = markerAlias.GetReference()
	EndIf
	If _FollowMarker != None
		Return
	EndIf
	Form markerForm = Game.GetFormFromFile(MARKER_FORM_ID, "Fallout4.esm")
	Actor akPlayer = GetPlayerActor()
	If markerForm == None || akPlayer == None
		Return
	EndIf
	_FollowMarker = akPlayer.PlaceAtMe(markerForm, 1, true, false, false)
	If markerAlias != None && _FollowMarker != None
		markerAlias.ForceRefTo(_FollowMarker)
	EndIf
EndFunction

Function UpdateFollowMarkerNearNpc()
	If _FollowMarker == None || _FollowTarget == None
		Return
	EndIf
	_FollowMarker.MoveTo(_FollowTarget, 0.0, FollowYOffset, 0.0, True)
	_FollowMarker.MoveToNearestNavmeshLocation()
EndFunction

Function ApplyFollowSpeed(Float gapToTarget)
	Actor akPlayer = GetPlayerActor()
	ActorValue speedMult = GetSpeedMultAv()
	If akPlayer == None || speedMult == None
		Return
	EndIf
	If gapToTarget > FollowTightDistance
		akPlayer.SetValue(speedMult, FarFollowSpeedMult)
	Else
		akPlayer.SetValue(speedMult, NearFollowSpeedMult)
	EndIf
EndFunction

Function RestorePlayerSpeed()
	Actor akPlayer = GetPlayerActor()
	ActorValue speedMult = GetSpeedMultAv()
	If akPlayer == None || speedMult == None
		Return
	EndIf
	akPlayer.SetValue(speedMult, _SavedPlayerSpeedMult)
EndFunction

Function BeginPlayerFollowAI()
	Actor akPlayer = GetPlayerActor()
	If akPlayer == None
		Return
	EndIf
	Game.SetPlayerAIDriven(True)
EndFunction

Function EndPlayerFollowAI()
	Actor akPlayer = GetPlayerActor()
	If akPlayer == None
		Return
	EndIf
	Game.SetPlayerAIDriven(False)
EndFunction

; ---- NPC 位移追踪 ----

Function ResetNpcMoveSample()
	_HasNpcSample = False
	_HasMarkerSample = False
EndFunction

Float Function SampleNpcMovement()
	If _FollowTarget == None
		Return 0.0
	EndIf
	Float nx = _FollowTarget.GetPositionX()
	Float ny = _FollowTarget.GetPositionY()
	Float nz = _FollowTarget.GetPositionZ()
	Float moved = 0.0
	If _HasNpcSample
		Float dx = nx - _LastNpcX
		Float dy = ny - _LastNpcY
		Float dz = nz - _LastNpcZ
		moved = Math.sqrt(dx * dx + dy * dy + dz * dz)
	EndIf
	_LastNpcX = nx
	_LastNpcY = ny
	_LastNpcZ = nz
	_HasNpcSample = True
	Return moved
EndFunction

Bool Function NpcIsMoving()
	Return SampleNpcMovement() >= NpcMoveThreshold
EndFunction

; ---- 核心跟随 tick ----

Float Function GetMarkerMoved()
	If _FollowMarker == None
		Return 0.0
	EndIf
	Float mx = _FollowMarker.GetPositionX()
	Float my = _FollowMarker.GetPositionY()
	Float mz = _FollowMarker.GetPositionZ()
	Float moved = 999.0
	If _HasMarkerSample
		Float dx = mx - _LastMarkerX
		Float dy = my - _LastMarkerY
		Float dz = mz - _LastMarkerZ
		moved = Math.sqrt(dx * dx + dy * dy + dz * dz)
	EndIf
	_LastMarkerX = mx
	_LastMarkerY = my
	_LastMarkerZ = mz
	_HasMarkerSample = True
	Return moved
EndFunction

Function FollowTick()
	If !_IsFollowing || _FollowTarget == None
		Return
	EndIf

	Actor akPlayer = GetPlayerActor()
	If akPlayer == None
		Return
	EndIf

	If _FollowTarget.IsDead() || !_FollowTarget.Is3DLoaded()
		StopFollowing()
		Return
	EndIf

	UpdateFollowMarkerNearNpc()

	Float gapToTarget = akPlayer.GetDistance(_FollowTarget as ObjectReference)
	If gapToTarget > FollowMaxDistance
		StopFollowing()
		Return
	EndIf

	If gapToTarget > FollowTightDistance
		_ShouldChase = True
	ElseIf gapToTarget <= FollowStopDistance && !NpcIsMoving()
		_ShouldChase = False
	EndIf

	If !_ShouldChase
		Return
	EndIf

	ApplyFollowSpeed(gapToTarget)

	Float markerMoved = GetMarkerMoved()
	If markerMoved < MarkerMoveThreshold
		; marker 几乎没动，说明上一次 PathToReference 的目标还新鲜，不要打断
		Return
	EndIf

	Bool reached = akPlayer.PathToReference(_FollowMarker, PathSpeed)
	If !reached
		Debug.Trace("MyMod Follow: path failed, marker moved=" + markerMoved, 1)
	EndIf
EndFunction

; ---- 启动 / 停止 ----

Function StartFollowing(Actor akTarget)
	If !Self.IsRunning()
		Self.Start()
	EndIf
	InitDistanceConstants()

	Actor akPlayer = GetPlayerActor()
	If akPlayer == None
		Debug.Notification("无法获取玩家引用")
		Return
	EndIf

	EnsureFollowMarker()
	If _FollowMarker == None
		Debug.Notification("跟随标记创建失败")
		Return
	EndIf

	_FollowTarget = akTarget
	_IsFollowing = True
	_ShouldChase = True
	ResetNpcMoveSample()

	ActorValue speedMult = GetSpeedMultAv()
	If speedMult != None
		_SavedPlayerSpeedMult = akPlayer.GetValue(speedMult)
	EndIf

	BeginPlayerFollowAI()
	UpdateFollowMarkerNearNpc()
	Debug.Notification("开始跟随 NPC")
	StartTimer(TimerInterval, TIMER_FOLLOW)
EndFunction

Function StopFollowing()
	If !_IsFollowing
		Return
	EndIf

	_IsFollowing = False
	_ShouldChase = False
	_FollowTarget = None
	CancelTimer(TIMER_FOLLOW)
	CancelTimer(TIMER_IGNORE_L)
	EndPlayerFollowAI()

	ReferenceAlias markerAlias = GetFollowMarkerAlias()
	If _FollowMarker != None
		_FollowMarker.Disable()
		_FollowMarker.Delete()
		_FollowMarker = None
	EndIf
	If markerAlias != None
		markerAlias.Clear()
	EndIf
	RestorePlayerSpeed()
	Debug.Notification("已停止跟随")
EndFunction

Event OnTimer(int aiTimerID)
	If aiTimerID == TIMER_IGNORE_L
		_IgnoreLRepeat = False
		Return
	EndIf

	If aiTimerID != TIMER_FOLLOW
		Return
	EndIf

	If !_IsFollowing
		Return
	EndIf

	StartTimer(TimerInterval, TIMER_FOLLOW)
	FollowTick()
EndEvent
