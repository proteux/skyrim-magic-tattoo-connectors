Scriptname ObjectReference extends Form Hidden
{Compile-only stub. Never shipped; the game has the real script.}

bool Function Is3DLoaded() native

Form Function GetBaseObject() native

Location Function GetCurrentLocation() native

float Function GetDistance(ObjectReference akOther) native

string Function GetDisplayName() native

; 0.0 invisible, 1.0 fully opaque. abFade plays a short engine fade.
Function SetAlpha(float afTargetAlpha, bool abFade = false) native

float Function GetAlpha() native
