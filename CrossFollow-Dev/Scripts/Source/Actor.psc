Scriptname Actor extends ObjectReference Native Hidden

Bool Function IsDead() Native
Bool Function IsRunning() Native
Bool Function IsSneaking() Native
Bool Function IsSprinting() Native
Function EvaluatePackage(bool abResetAI = false) Native
Bool Function PathToReference(ObjectReference aTarget, float afWalkRunPercent) Native

ObjectReference Function PlaceAtMe(Form akFormToPlace, int aiCount = 1, bool abForcePersist = false, bool abInitiallyDisabled = false, bool abDeleteWhenAble = false) Native
