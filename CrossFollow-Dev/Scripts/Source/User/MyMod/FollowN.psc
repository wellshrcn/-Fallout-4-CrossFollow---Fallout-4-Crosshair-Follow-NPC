Scriptname User:MyMod:FollowN extends ReferenceAlias

Actor Property PlayerRef Auto Hidden

Actor _FollowTarget = None
ObjectReference _FollowMarker = None
Bool _IsFollowing = False
Float _SavedPlayerSpeedMult = 100.0

Int Property KEY_L = 76 AutoReadOnly Hidden
Int Property MARKER_FORM_ID = 33 AutoReadOnly Hidden
{ Fallout4.esm XMarkerHeading }

Int Property SPEED_MULT_FORM_ID = 1088 AutoReadOnly Hidden
{ Fallout4.esm SpeedMult = 0x440 }

Float Property FollowMinDistance = 96.0 Auto Const
Float Property FollowMaxDistance = 4096.0 Auto Const
Float Property FollowYOffset = -140.0 Auto Const
Float Property DefaultSpeedMult = 100.0 Auto Const
Float Property SneakWalkRunPercent = 0.15 Auto Const
Float Property CatchUpWalkRunBoost = 0.25 Auto Const

Event OnAliasInit()
    PlayerRef = Game.GetPlayer()
    RegisterForKey(KEY_L)
    RegisterFollowCancelKeys()
    RegisterFollowCancelControls()
    Debug.Notification("MyMod Follow: ready")
    Debug.Trace("MyMod FollowN: OnAliasInit")
EndEvent

Event OnPlayerLoadGame()
    If PlayerRef == None
        PlayerRef = Game.GetPlayer()
    EndIf
    RegisterForKey(KEY_L)
    RegisterFollowCancelKeys()
    RegisterFollowCancelControls()
    Debug.Notification("MyMod Follow: ready")
    Debug.Trace("MyMod FollowN: OnPlayerLoadGame")
EndEvent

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
        Debug.Notification("No NPC under crosshair")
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
    If akTarget == PlayerRef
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
    Return Game.GetFormFromFile(SPEED_MULT_FORM_ID, "Fallout4.esm") as ActorValue
EndFunction

Function EnsureFollowMarker()
    If _FollowMarker != None
        Return
    EndIf

    Form markerForm = Game.GetFormFromFile(MARKER_FORM_ID, "Fallout4.esm")
    If markerForm == None
        Return
    EndIf

    _FollowMarker = PlayerRef.PlaceAtMe(markerForm, 1, false, true, false)
EndFunction

Float Function GetTargetWalkRunPercent()
    If _FollowTarget == None
        Return 0.0
    EndIf

    If _FollowTarget.IsSprinting()
        Return 1.0
    EndIf

    If _FollowTarget.IsRunning()
        Return 1.0
    EndIf

    If _FollowTarget.IsSneaking()
        Return SneakWalkRunPercent
    EndIf

    Return 0.0
EndFunction

Float Function GetFollowWalkRunPercent(Float gapDistance)
    Float walkRun = GetTargetWalkRunPercent()
    If gapDistance > FollowMinDistance * 2.0
        walkRun = Math.Min(1.0, walkRun + CatchUpWalkRunBoost)
    EndIf
    Return walkRun
EndFunction

Function SyncPlayerSpeedToTarget()
    If PlayerRef == None || _FollowTarget == None
        Return
    EndIf

    ActorValue speedMult = GetSpeedMultAv()
    Float targetSpeed = _FollowTarget.GetValue(speedMult)
    If targetSpeed <= 0.0
        targetSpeed = DefaultSpeedMult
    EndIf
    PlayerRef.SetValue(speedMult, targetSpeed)
EndFunction

Function RestorePlayerSpeed()
    If PlayerRef == None
        Return
    EndIf
    PlayerRef.SetValue(GetSpeedMultAv(), _SavedPlayerSpeedMult)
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
        Debug.Notification("Follow marker missing")
        Return
    EndIf

    _FollowTarget = akTarget
    _IsFollowing = True
    _SavedPlayerSpeedMult = PlayerRef.GetValue(GetSpeedMultAv())
    SyncPlayerSpeedToTarget()
    UpdateFollowMarkerPosition()
    Debug.Notification("Following NPC")
    StartTimer(0.0, 1)
EndFunction

Function StopFollowing()
    If !_IsFollowing
        Return
    EndIf

    _IsFollowing = False
    _FollowTarget = None
    CancelTimer(1)
    PlayerRef.EvaluatePackage(False)
    RestorePlayerSpeed()
    Debug.Notification("Stopped following")
EndFunction

Function FollowStep()
    If !_IsFollowing || PlayerRef == None || _FollowTarget == None || _FollowMarker == None
        Return
    EndIf

    If _FollowTarget.IsDead() || !_FollowTarget.Is3DLoaded()
        StopFollowing()
        Return
    EndIf

    UpdateFollowMarkerPosition()
    SyncPlayerSpeedToTarget()

    Float gapDistance = (PlayerRef as ObjectReference).GetDistance(_FollowMarker)
    If gapDistance > FollowMaxDistance
        StopFollowing()
        Return
    EndIf

    If gapDistance <= FollowMinDistance && GetTargetWalkRunPercent() <= 0.0 && !_FollowTarget.IsSprinting()
        Return
    EndIf

    Float walkRun = GetFollowWalkRunPercent(gapDistance)
    PlayerRef.PathToReference(_FollowMarker, walkRun)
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
