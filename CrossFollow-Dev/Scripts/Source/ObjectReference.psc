Scriptname ObjectReference extends Form Native Hidden

Float Function GetDistance(ObjectReference akOther) Native
Float Function GetPositionX() Native
Float Function GetPositionY() Native
Float Function GetPositionZ() Native
Float Function GetAngleX() Native
Float Function GetAngleY() Native
Float Function GetAngleZ() Native
Float Function GetValue(ActorValue akAV) Native
Function MoveTo(ObjectReference akTarget, float afXOffset = 0.0, float afYOffset = 0.0, float afZOffset = 0.0, bool abMatchRotation = false) Native
Function MoveToNearestNavmeshLocation() Native
Function SetPosition(float afX, float afY, float afZ) Native
Function SetValue(ActorValue akAV, float afValue) Native
Function TranslateTo(float afX, float afY, float afZ, float afXAngle, float afYAngle, float afZAngle, float afSpeed, float afMaxRotationSpeed = 0.0) Native
Function TranslateToRef(ObjectReference arTarget, float afSpeed, float afMaxRotationSpeed = 0.0) Native
Function StopTranslation() Native
Function Disable(bool abFadeOut = false) Native
Function Delete() Native
Bool Function Is3DLoaded() Native

ObjectReference Function PlaceAtMe(Form akFormToPlace, int aiCount = 1, bool abForcePersist = false, bool abInitiallyDisabled = false, bool abDeleteWhenAble = false) Native
