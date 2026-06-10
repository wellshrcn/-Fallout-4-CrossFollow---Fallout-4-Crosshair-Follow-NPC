Scriptname User:MyMod:FollowQ extends Quest

Actor Property PlayerRef Auto Hidden

Actor _FollowTarget = None
ObjectReference _FollowMarker = None
Bool _IsFollowing = False
Float _SavedPlayerSpeedMult = 100.0

Int Property SPEED_MULT_FORM_ID = 1088 AutoReadOnly Hidden
{ Fallout4.esm SpeedMult = 0x440 }

Float Property FollowMinDistance = 96.0 Auto Const
Float Property FollowMaxDistance = 4096.0 Auto Const
Float Property FollowYOffset = -140.0 Auto Const
Float Property DefaultSpeedMult = 100.0 Auto Const
Float Property SneakWalkRunPercent = 0.15 Auto Const
Float Property CatchUpWalkRunBoost = 0.25 Auto Const

ActorValue Function GetSpeedMultAv()
    Return Game.GetFormFromFile(SPEED_MULT_FORM_ID, "Fallout4.esm") as ActorValue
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

Function UpdateFollowMarkerPosition()
    If _FollowMarker == None || _FollowTarget == None
        Return
    EndIf
    _FollowMarker.MoveTo(_FollowTarget, 0.0, FollowYOffset, 0.0, True)
EndFunction

Bool Function ValidateTarget()
    If _FollowTarget == None || PlayerRef == None || _FollowMarker == None
        Return False
    EndIf
    If _FollowTarget.IsDead() || !_FollowTarget.Is3DLoaded()
        Return False
    EndIf
    Return True
EndFunction

Function InterruptPlayerPath()
    If PlayerRef == None
        Return
    EndIf
    PlayerRef.EvaluatePackage(False)
EndFunction

Function StartFollow(Actor akTarget, ObjectReference followMarker)
    If akTarget == None || followMarker == None
        Return
    EndIf

    If PlayerRef == None
        PlayerRef = Game.GetPlayer()
    EndIf

    _FollowTarget = akTarget
    _FollowMarker = followMarker
    _IsFollowing = True
    _SavedPlayerSpeedMult = PlayerRef.GetValue(GetSpeedMultAv())
    SyncPlayerSpeedToTarget()
    UpdateFollowMarkerPosition()
    StartTimer(0.0, 1)
EndFunction

Function StopFollow()
    If !_IsFollowing && _FollowTarget == None
        Return
    EndIf

    _IsFollowing = False
    InterruptPlayerPath()
    RestorePlayerSpeed()
    _FollowTarget = None
    _FollowMarker = None
EndFunction

Function FollowMovementLoop()
    While _IsFollowing
        If !ValidateTarget()
            StopFollow()
            Return
        EndIf

        UpdateFollowMarkerPosition()
        SyncPlayerSpeedToTarget()

        Float gapDistance = (PlayerRef as ObjectReference).GetDistance(_FollowMarker)
        If gapDistance > FollowMaxDistance
            StopFollow()
            Return
        EndIf

        If gapDistance <= FollowMinDistance && GetTargetWalkRunPercent() <= 0.0 && !_FollowTarget.IsSprinting()
            Utility.Wait(0.15)
        Else
            Float walkRun = GetFollowWalkRunPercent(gapDistance)
            PlayerRef.PathToReference(_FollowMarker, walkRun)
        EndIf
    EndWhile
EndFunction

Bool Function IsFollowing()
    Return _IsFollowing
EndFunction

Event OnTimer(int aiTimerID)
    If aiTimerID != 1
        Return
    EndIf

    If !_IsFollowing
        Return
    EndIf

    FollowMovementLoop()
EndEvent
