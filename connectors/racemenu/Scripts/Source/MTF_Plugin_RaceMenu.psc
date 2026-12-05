; Copyright (C) 2026 Jack Whitehouse (proteux). Licensed under the GNU General Public License v3.0 or later; see LICENSE.
Scriptname MTF_Plugin_RaceMenu extends MTF_Plugin
{Magic Tattoos Framework effects backed by RaceMenu: actor scale, BodySlide body shapes, hair color, eye
 texture, eye tint and eye glow.
 Soft dependency: RaceMenu's skee plugin is checked at runtime, and the plugin stays unregistered without it.
 Catalog: SKSE/Plugins/StorageUtilData/MagicTattoosFramework/plugins/proteux-mtf.racemenu.json

 Scale and shapes go through NiOverride under this plugin's own key, so they add to RaceMenu's sliders, OBody
 presets, and other mods instead of overwriting them, and clearing the key undoes only this plugin's part.
 Hair color is a tint override on the hair's own nodes. Those aren't keyed, so the plugin remembers each
 node's color beforehand and puts it back. RaceMenu saves node transforms, body morphs and node overrides in
 its co-save, so nothing needs replaying after a load.

 Hair color (any wig) instead tints everything drawn as hair through powerofthree's SetHairColor,
 a second soft dependency checked when an instance starts. That tint isn't saved, so onTick keeps putting it back.

 Eye texture swaps a curated TextureSet through Actor.SetEyeTexture (needs Papyrus Extender); that swap is
 not saved, so onTick and load put it back. Eye glow sets emissive color/multiple (keys 0/1) only — no
 glow-map override. Eye tint stays disabled: NiOverride key 7 on FaceGen eyes crashes Community Shaders.

 Changes ease in and out over each instance's Transition seconds. MTF's onTick is too coarse for that, so
 MTF_Plugin_RaceMenu_Loop, on the player alias, calls _step every STEP_SECONDS while any actor is moving.}

string Property MOD_VERSION = "0.3.8" AutoReadOnly Hidden
; How long after load to keep re-scrubbing nearby actors' eye overrides (RaceMenu co-save + late 3D).
float Property EYE_SCRUB_SECONDS = 60.0 AutoReadOnly Hidden
string Property KEY_PREFIX = "proteux-mtf.racemenu." AutoReadOnly Hidden
string Property NI_KEY = "proteux-mtf.racemenu" AutoReadOnly Hidden
string Property RAMP_LIST = "proteux-mtf.racemenu.moving" AutoReadOnly Hidden
string Property ACTOR_LIST = "proteux-mtf.racemenu.actors" AutoReadOnly Hidden
string Property INSTALL_KEY = "proteux-mtf.racemenu.install" AutoReadOnly Hidden
string Property HEAL_LIST = "proteux-mtf.racemenu.heal" AutoReadOnly Hidden
float Property STEP_SECONDS = 0.25 AutoReadOnly Hidden
; How often onTick looks for hair changes while a hair effect shows. MTF ticks far more often than hair changes.
float Property HAIR_CHECK_SECONDS = 2.5 AutoReadOnly Hidden
; Hair color (any wig) puts its tint back at least this often, for changes it can't see, such as a wig taken off and
; put back on in one visit to the inventory, or SMP physics rebuilding a wig.
float Property HAIR_TINT_REFRESH_SECONDS = 6.0 AutoReadOnly Hidden
; How long the hair holds its color after the last hair instance stops, before going back to its own. MTF stops one
; tier's effects before it starts the next tier's, so this lets the next tier's color carry on from the old one.
float Property HAIR_RELEASE_DELAY = 1.5 AutoReadOnly Hidden
; Same hold for eye texture, tint and glow when handing over between gradient tiers.
float Property EYE_RELEASE_DELAY = 1.5 AutoReadOnly Hidden
float Property EYE_CHECK_SECONDS = 2.5 AutoReadOnly Hidden
float Property EYE_TEX_REFRESH_SECONDS = 6.0 AutoReadOnly Hidden
; Searches of a worn item that finds no wig parts before it's left alone, in case its 3D wasn't attached yet.
int Property WIG_SEARCH_TRIES = 3 AutoReadOnly Hidden
int Property MAX_TRANSITION = 30 AutoReadOnly Hidden
string Property ESP_NAME = "MTF_Plugin_RaceMenu.esp" AutoReadOnly Hidden
; Must match COLOR_FORMS in build.sh: the ESP's color records, FormIDs 0x801 up.
int Property HAIR_TINT_FORMS = 32 AutoReadOnly Hidden

Actor Property PlayerRef Auto Hidden
; Set to 1 from the console (setpqv MTF_Plugin_RaceMenu ResetOnLoad 1); the next save load undoes every
; change this plugin made and sets it back to 0. Skyrim's console can't call a script function directly.
int Property ResetOnLoad = 0 Auto Hidden
; Picked on first use and stamped on every actor this plugin touches. A save loaded without the plugin loses
; it, so a new one is picked when the plugin comes back, and actors stamped with the old one are found stale.
int Property InstallId = 0 Auto Hidden

string Function GetPluginId()
    return "proteux-mtf.racemenu"
EndFunction

bool Function _resolveDeps()
    if PlayerRef != None
        return true
    endif
    if SKSE.GetPluginVersion("skee") <= 0
        return false
    endif
    ; Set last: it is the "resolved" marker checked above.
    PlayerRef = Game.GetPlayer()
    return true
EndFunction

Function _onRegistered()
    Debug.Trace("[MTF_Plugin_RaceMenu] " + MOD_VERSION + " registered as " + GetPluginId())
    _replaceStale(_host())
    _sweep()
    _scrubEyeOverridesAll()
    StorageUtil.SetFloatValue(self, KEY_PREFIX + "eyescrub.until", Utility.GetCurrentRealTime() + EYE_SCRUB_SECONDS)
EndFunction

; _tryRegister does nothing once _registered is set, so a plugin missing from MTF's list would never be called
; again. Registers anew when MTF no longer lists this plugin.
Function _checkRegistered()
    MTF_MainQuest host = _host()
    if host == None || _replaceStale(host)
        return
    endif
    if !_registered || host.FindPlugin(GetPluginId()) == self
        return
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] MTF had lost this plugin, so it registers again")
    _registered = false
    _tryRegister()
EndFunction

; A save can keep a copy of this script whose quest is gone, from an earlier install. MTF lists it under this
; plugin's id, so it calls that copy, which does nothing, and won't register this one. Puts this one in its place.
bool Function _replaceStale(MTF_MainQuest host)
    if host == None
        return false
    endif
    int idx = host.FindPluginIndex(GetPluginId())
    if idx < 0 || host.FindPlugin(GetPluginId()) == self
        return false
    endif
    Form[] plugins = host.registeredPlugins
    plugins[idx] = self
    _registered = true
    Debug.Trace("[MTF_Plugin_RaceMenu] MTF listed a copy of this plugin left from an earlier install, so it lists this one instead")
    return true
EndFunction

; Real time restarts on load, which would stall or jump a transition saved mid-way, so they all finish
; on the next step instead.
Function _onGameLoaded()
    if PlayerRef == None
        return
    endif
    _checkRegistered()
    if ResetOnLoad != 0
        ResetOnLoad = 0
        _resetAll()
        return
    endif
    _sweep()
    StorageUtil.SetFloatValue(self, KEY_PREFIX + "eyescrub.until", Utility.GetCurrentRealTime() + EYE_SCRUB_SECONDS)
    _clearEyeScrubTexDone()
    _scrubEyeOverridesAll()
    _reapplyHairTintAll()
    _reapplyEyeTexAll()
    int i = StorageUtil.FormListCount(self, RAMP_LIST)
    if i <= 0
        GetAlias(0).RegisterForSingleUpdate(STEP_SECONDS)
        return
    endif
    while i > 0
        i -= 1
        Form moving = StorageUtil.FormListGet(self, RAMP_LIST, i)
        if moving != None
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "shape.ramp.duration", 0.0)
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "scale.ramp.duration", 0.0)
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "hair.ramp.duration", 0.0)
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "hairtint.ramp.duration", 0.0)
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "eyetint.ramp.duration", 0.0)
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "eyestex.ramp.duration", 0.0)
            StorageUtil.SetFloatValue(moving, KEY_PREFIX + "eyeglow.ramp.duration", 0.0)
            _restartRampClock(moving, "shape")
            _restartRampClock(moving, "scale")
            _restartRampClock(moving, "hair")
            _restartRampClock(moving, "hairtint")
            _restartRampClock(moving, "eyetint")
            _restartRampClock(moving, "eyestex")
            _restartRampClock(moving, "eyeglow")
        endif
    endwhile
    GetAlias(0).RegisterForSingleUpdate(STEP_SECONDS)
EndFunction

; The game doesn't save Hair color (any wig)'s tint, so it goes back on at once for every loaded actor that has it,
; rather than waiting for their next onTick.
Function _reapplyHairTintAll()
    _reapplyHairTintIfLoaded(PlayerRef)
    MTF_MainQuest host = _host()
    if host == None
        return
    endif
    int t = host.GetTrackedCount()
    while t > 0
        t -= 1
        Actor tracked = host.GetTrackedAt(t)
        if tracked != None && tracked != PlayerRef
            _reapplyHairTintIfLoaded(tracked)
        endif
    endwhile
EndFunction

Function _reapplyHairTintIfLoaded(Actor target)
    if target.Is3DLoaded() && StorageUtil.HasIntValue(target, KEY_PREFIX + "hairtint.cur")
        _reapplyHairTint(target)
    endif
EndFunction

; ── Effects ─────────────────────────────────────────────────────────────────

Function onActivate(Actor target, int param, int param2, string eid, int slot, int effectIdx, bool useScratch, int baseSlot, int area, string presetName)
    if target == None || PlayerRef == None
        return
    endif
    _checkInstall(target)
    StorageUtil.FormListAdd(self, ACTOR_LIST, target, false)
    string instKey = _instanceKey(eid, slot, effectIdx)
    StorageUtil.StringListRemove(target, HEAL_LIST, instKey, true)
    if eid == "scale"
        if param <= 0 || StorageUtil.HasFloatValue(target, instKey)
            return
        endif
        float fade = _clampInt(param2, 0, MAX_TRANSITION) as float
        StorageUtil.SetFloatValue(target, instKey, param as float / 100.0)
        StorageUtil.SetFloatValue(target, instKey + ".fade", fade)
        StorageUtil.StringListAdd(target, KEY_PREFIX + "scale.instances", instKey, false)
        _startScale(target, fade)
    elseif eid == "shape"
        int shape = _shapeIndex(_paramNStrEx(slot, effectIdx, useScratch, presetName, 1))
        if shape < 0 || param2 <= 0 || StorageUtil.HasIntValue(target, instKey)
            return
        endif
        float fade = _clampInt(_paramNEx(slot, effectIdx, useScratch, presetName, 3), 0, MAX_TRANSITION) as float
        StorageUtil.SetIntValue(target, instKey, shape * 1000 + _clampInt(param2, 0, 100))
        StorageUtil.SetFloatValue(target, instKey + ".fade", fade)
        StorageUtil.StringListAdd(target, KEY_PREFIX + "shape.instances", instKey, false)
        _startShapes(target, fade)
    elseif eid == "hair"
        if StorageUtil.HasIntValue(target, instKey)
            return
        endif
        float fade = _clampInt(param2, 0, MAX_TRANSITION) as float
        StorageUtil.SetIntValue(target, instKey, _rgb(param))
        StorageUtil.SetFloatValue(target, instKey + ".fade", fade)
        StorageUtil.StringListAdd(target, KEY_PREFIX + "hair.instances", instKey, false)
        _startHair(target, fade)
    elseif eid == "hairtint"
        if StorageUtil.HasIntValue(target, instKey)
            return
        endif
        if !_hasPapyrusExtender()
            Debug.Trace("[MTF_Plugin_RaceMenu] Hair color (any wig) needs powerofthree's Papyrus Extender, which isn't installed")
            return
        endif
        float fade = _clampInt(param2, 0, MAX_TRANSITION) as float
        StorageUtil.SetIntValue(target, instKey, _rgb(param))
        StorageUtil.SetFloatValue(target, instKey + ".fade", fade)
        StorageUtil.StringListAdd(target, KEY_PREFIX + "hairtint.instances", instKey, false)
        _startHairTint(target, fade)
    elseif eid == "eyes"
        if StorageUtil.HasIntValue(target, instKey)
            return
        endif
        if !_hasPapyrusExtender()
            Debug.Trace("[MTF_Plugin_RaceMenu] Eye texture needs powerofthree's Papyrus Extender, which isn't installed")
            return
        endif
        string look = _paramNStrEx(slot, effectIdx, useScratch, presetName, 1)
        if _eyeLookTexture(look) == None
            Debug.Trace("[MTF_Plugin_RaceMenu] Eye texture Look '" + look + "' has no TextureSet loaded")
            return
        endif
        float fade = _clampInt(_paramNEx(slot, effectIdx, useScratch, presetName, 2), 0, MAX_TRANSITION) as float
        StorageUtil.SetStringValue(target, instKey + ".look", look)
        StorageUtil.SetIntValue(target, instKey, 1)
        StorageUtil.SetFloatValue(target, instKey + ".fade", fade)
        StorageUtil.StringListAdd(target, KEY_PREFIX + "eyes.instances", instKey, false)
        _startEyesTex(target, fade)
    elseif eid == "eyetint"
        _scrubEyeOverridesActor(target)
        if StorageUtil.GetIntValue(self, KEY_PREFIX + "eyetint.disabled.warn") == 0
            StorageUtil.SetIntValue(self, KEY_PREFIX + "eyetint.disabled.warn", 1)
            Debug.Trace("[MTF_Plugin_RaceMenu] Eye tint is disabled: NiOverride on FaceGen eyes crashes Community Shaders.")
        endif
        return
    elseif eid == "eyeglow"
        if StorageUtil.HasIntValue(target, instKey)
            return
        endif
        float mult = _clampInt(param2, 1, 20) as float
        float fade = _clampInt(_paramNEx(slot, effectIdx, useScratch, presetName, 3), 0, MAX_TRANSITION) as float
        StorageUtil.SetIntValue(target, instKey, _rgb(param))
        StorageUtil.SetFloatValue(target, instKey + ".mult", mult)
        StorageUtil.SetFloatValue(target, instKey + ".fade", fade)
        StorageUtil.StringListAdd(target, KEY_PREFIX + "eyeglow.instances", instKey, false)
        _startEyeGlow(target, fade)
    endif
EndFunction

Function onDeactivate(Actor target, int param, int param2, string eid, int slot, int effectIdx, bool useScratch, int baseSlot, int area, string presetName)
    if target == None || PlayerRef == None
        return
    endif
    _checkInstall(target)
    string instKey = _instanceKey(eid, slot, effectIdx)
    StorageUtil.StringListRemove(target, HEAL_LIST, instKey, true)
    float fade = StorageUtil.GetFloatValue(target, instKey + ".fade")
    if eid == "scale"
        if !StorageUtil.HasFloatValue(target, instKey)
            return
        endif
        StorageUtil.UnsetFloatValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "scale.instances", instKey, true)
        _startScale(target, fade)
    elseif eid == "shape"
        if !StorageUtil.HasIntValue(target, instKey)
            return
        endif
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "shape.instances", instKey, true)
        _startShapes(target, fade)
    elseif eid == "hair"
        if !StorageUtil.HasIntValue(target, instKey)
            return
        endif
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "hair.instances", instKey, true)
        _startHair(target, fade, HAIR_RELEASE_DELAY)
    elseif eid == "hairtint"
        if !StorageUtil.HasIntValue(target, instKey)
            return
        endif
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "hairtint.instances", instKey, true)
        _startHairTint(target, fade, HAIR_RELEASE_DELAY)
    elseif eid == "eyes"
        if !StorageUtil.HasIntValue(target, instKey)
            return
        endif
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.UnsetStringValue(target, instKey + ".look")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "eyes.instances", instKey, true)
        _startEyesTex(target, fade, EYE_RELEASE_DELAY)
    elseif eid == "eyetint"
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "eyetint.instances", instKey, true)
        _clearEyesTintRamp(target)
        _clearEyesTintVisual(target)
        _scrubEyeOverridesActor(target)
    elseif eid == "eyeglow"
        if !StorageUtil.HasIntValue(target, instKey)
            return
        endif
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".mult")
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.StringListRemove(target, KEY_PREFIX + "eyeglow.instances", instKey, true)
        _startEyeGlow(target, fade, EYE_RELEASE_DELAY)
    endif
EndFunction

; A new hairstyle or wig has nodes the tint isn't on yet, and a wig put back on, or hair physics rebuilding the
; mesh, loses the tint. Between transitions, picks up new nodes or puts the color back, every HAIR_CHECK_SECONDS.
; Eye tint and glow do the same for eye nodes; Eye texture puts SetEyeTexture back after a 3D reload.
; A tier undone as stale while MTF still shows it gets no new onActivate, so it applies again here.
Function onTick(Actor target, int param, int param2, string eid, int slot, int effectIdx, bool useScratch, int baseSlot, int area, string presetName)
    if target == None || PlayerRef == None
        return
    endif
    _checkInstall(target)
    if !target.Is3DLoaded()
        return
    endif
    if StorageUtil.StringListFind(target, HEAL_LIST, _instanceKey(eid, slot, effectIdx)) >= 0
        Debug.Trace("[MTF_Plugin_RaceMenu] " + eid + " on " + _actorName(target) + " applies again")
        onActivate(target, param, param2, eid, slot, effectIdx, useScratch, baseSlot, area, presetName)
        return
    endif
    if eid == "hairtint"
        if !StorageUtil.HasFloatValue(target, KEY_PREFIX + "hairtint.ramp.start") && _checkDue(target, KEY_PREFIX + "hairtint.check", HAIR_CHECK_SECONDS)
            _refreshHairTint(target)
        endif
        return
    elseif eid == "eyetint"
        if _checkDue(target, KEY_PREFIX + "eyetint.check", EYE_CHECK_SECONDS)
            _scrubEyeOverridesActor(target)
        endif
        return
    elseif eid == "eyeglow"
        if StorageUtil.HasFloatValue(target, KEY_PREFIX + "eyeglow.ramp.start") || !_checkDue(target, KEY_PREFIX + "eyeglow.check", EYE_CHECK_SECONDS)
            return
        endif
        if _findEyeNodes(target, "eyeglow")
            _startEyeGlow(target, 0.0)
        else
            _repairEyeGlow(target)
        endif
        return
    elseif eid == "eyes"
        if StorageUtil.HasFloatValue(target, KEY_PREFIX + "eyestex.ramp.start")
            return
        endif
        _refreshEyeTex(target)
        return
    elseif eid != "hair"
        return
    endif
    if StorageUtil.HasFloatValue(target, KEY_PREFIX + "hair.ramp.start") || !_checkDue(target, KEY_PREFIX + "hair.check", HAIR_CHECK_SECONDS)
        return
    endif
    if _findHairNodes(target, false)
        _startHair(target, 0.0)
    else
        _repairHair(target)
    endif
EndFunction

; Whether interval seconds have passed since this returned true for stampKey, and if so starts the next wait. Real
; time restarts each session, so a stamp from before a load can be far ahead; that counts as due.
bool Function _checkDue(Actor target, string stampKey, float interval)
    float now = Utility.GetCurrentRealTime()
    float next = StorageUtil.GetFloatValue(target, stampKey)
    if now < next && next - now <= interval
        return false
    endif
    StorageUtil.SetFloatValue(target, stampKey, now + interval)
    return true
EndFunction

; ── Reset ───────────────────────────────────────────────────────────────────

; Undoes every change on every actor this plugin has touched, and forgets the tiers it applied. MTF still
; counts those tiers as showing, so their onDeactivate finds nothing to undo, and they apply again the next
; time they start. The player is always included, in case they were touched before the actor list existed, and
; so is every actor MTF tracks that still has this plugin's records, in case the list was lost.
Function _resetAll()
    StorageUtil.FormListAdd(self, ACTOR_LIST, PlayerRef, false)
    MTF_MainQuest host = _host()
    if host != None
        int t = host.GetTrackedCount()
        while t > 0
            t -= 1
            Actor tracked = host.GetTrackedAt(t)
            if tracked != None && _hasInstances(tracked)
                StorageUtil.FormListAdd(self, ACTOR_LIST, tracked, false)
            endif
        endwhile
    endif
    int i = StorageUtil.FormListCount(self, ACTOR_LIST)
    int count = 0
    while i > 0
        i -= 1
        Actor target = StorageUtil.FormListGet(self, ACTOR_LIST, i) as Actor
        if target != None
            _resetActor(target)
            StorageUtil.StringListClear(target, HEAL_LIST)
            count += 1
        endif
    endwhile
    StorageUtil.FormListClear(self, ACTOR_LIST)
    StorageUtil.FormListClear(self, RAMP_LIST)
    Debug.Trace("[MTF_Plugin_RaceMenu] reset " + count + " actor(s)")
EndFunction

Function _resetActor(Actor target)
    _clearShapeRamp(target)
    _endRamp(target, "scale")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "scale.from")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "scale.to")
    _forgetInstances(target, "shape")
    _forgetInstances(target, "scale")
    NiOverride.ClearBodyMorphKeys(target, NI_KEY)
    NiOverride.UpdateModelWeight(target)
    _setScale(target, 1.0)
    _forgetInstances(target, "hair")
    _startHair(target, 0.0)
    _forgetInstances(target, "hairtint")
    _startHairTint(target, 0.0)
    _forgetInstances(target, "eyes")
    _startEyesTex(target, 0.0)
    _forgetInstances(target, "eyetint")
    _clearEyesTintVisual(target)
    _forgetInstances(target, "eyeglow")
    _startEyeGlow(target, 0.0)
    _scrubEyeOverridesActor(target)
EndFunction

int Function _installId()
    if InstallId == 0
        InstallId = Utility.RandomInt(1, 2147483647)
    endif
    return InstallId
EndFunction

; MTF can't deactivate tiers while this plugin is missing, so their instances outlive them and would block those
; tiers from applying again. An actor stamped by another install is undone first, as by the reset, and the
; instances it had are kept so onTick can apply any tier MTF still shows. An actor never stamped, from a save
; made before stamps existed, is only stamped: its changes are still live.
Function _checkInstall(Actor target)
    int id = _installId()
    int stamp = StorageUtil.GetIntValue(target, INSTALL_KEY)
    if stamp == id
        return
    endif
    StorageUtil.SetIntValue(target, INSTALL_KEY, id)
    StorageUtil.FormListAdd(self, ACTOR_LIST, target, false)
    if stamp == 0 || !_hasInstances(target)
        return
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] " + _actorName(target) + " had changes left from a load without this plugin, so they're undone first")
    _keepForHeal(target, "scale")
    _keepForHeal(target, "shape")
    _keepForHeal(target, "hair")
    _keepForHeal(target, "hairtint")
    _keepForHeal(target, "eyes")
    _keepForHeal(target, "eyetint")
    _keepForHeal(target, "eyeglow")
    _resetActor(target)
EndFunction

Function _keepForHeal(Actor target, string kind)
    string listKey = KEY_PREFIX + kind + ".instances"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        StorageUtil.StringListAdd(target, HEAL_LIST, StorageUtil.StringListGet(target, listKey, i), false)
    endwhile
EndFunction

; Finds stale actors without waiting for one of their tiers, so changes from a tier that stopped while the plugin
; was missing are undone too.
Function _sweep()
    _checkInstall(PlayerRef)
    MTF_MainQuest host = _host()
    if host == None
        return
    endif
    int t = host.GetTrackedCount()
    while t > 0
        t -= 1
        Actor tracked = host.GetTrackedAt(t)
        if tracked != None
            _checkInstall(tracked)
        endif
    endwhile
EndFunction

; Includes hair/eye nodes and a hair tint or eye texture with no instance left, which would otherwise stay changed.
bool Function _hasInstances(Actor target)
    return StorageUtil.StringListCount(target, KEY_PREFIX + "scale.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "shape.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "hair.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "hairtint.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "eyes.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "eyetint.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "eyeglow.instances") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "hair.nodes") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "eyetint.nodes") > 0 || StorageUtil.StringListCount(target, KEY_PREFIX + "eyeglow.nodes") > 0 || StorageUtil.HasIntValue(target, KEY_PREFIX + "hairtint.cur") || StorageUtil.HasFormValue(target, KEY_PREFIX + "eyestex.cur")
EndFunction

Function _forgetInstances(Actor target, string kind)
    string listKey = KEY_PREFIX + kind + ".instances"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        string instKey = StorageUtil.StringListGet(target, listKey, i)
        StorageUtil.UnsetIntValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey)
        StorageUtil.UnsetFloatValue(target, instKey + ".fade")
        StorageUtil.UnsetFloatValue(target, instKey + ".mult")
        StorageUtil.UnsetStringValue(target, instKey + ".mode")
        StorageUtil.UnsetStringValue(target, instKey + ".look")
    endwhile
    StorageUtil.StringListClear(target, listKey)
EndFunction

; ── Transitions ─────────────────────────────────────────────────────────────

; Called by MTF_Plugin_RaceMenu_Loop. Moves every listed actor one step and returns whether any still moves.
; Also keeps scrubbing nearby eye overrides for EYE_SCRUB_SECONDS after load so late-loaded NPCs are caught.
bool Function _step()
    float now = Utility.GetCurrentRealTime()
    float scrubUntil = StorageUtil.GetFloatValue(self, KEY_PREFIX + "eyescrub.until")
    bool scrubbing = scrubUntil > 0.0 && now < scrubUntil
    if scrubbing && _checkDue(PlayerRef, KEY_PREFIX + "eyescrub.tick", 1.0)
        _scrubEyeOverridesAll()
    elseif scrubUntil > 0.0 && now >= scrubUntil
        StorageUtil.UnsetFloatValue(self, KEY_PREFIX + "eyescrub.until")
        Debug.Trace("[MTF_Plugin_RaceMenu] eye override scrub window ended")
    endif
    int i = StorageUtil.FormListCount(self, RAMP_LIST)
    while i > 0
        i -= 1
        Actor moving = StorageUtil.FormListGet(self, RAMP_LIST, i) as Actor
        bool stillMoving = false
        if moving != None
            bool shapeMoving = _stepShapes(moving, now)
            bool scaleMoving = _stepScale(moving, now)
            bool hairMoving = _stepHair(moving, now)
            bool tintMoving = _stepHairTint(moving, now)
            bool eyesMoving = _stepEyesTint(moving, now)
            bool eyeTexMoving = _stepEyesTex(moving, now)
            bool eyeGlowMoving = _stepEyeGlow(moving, now)
            stillMoving = shapeMoving || scaleMoving || hairMoving || tintMoving || eyesMoving || eyeTexMoving || eyeGlowMoving
        endif
        if !stillMoving
            StorageUtil.FormListRemoveAt(self, RAMP_LIST, i)
        endif
    endwhile
    return StorageUtil.FormListCount(self, RAMP_LIST) > 0 || scrubbing
EndFunction

; With a delay, the transition holds at its start until the delay has passed.
Function _beginRamp(Actor target, string kind, float fade, float delay = 0.0)
    StorageUtil.SetFloatValue(target, KEY_PREFIX + kind + ".ramp.duration", fade)
    StorageUtil.SetFloatValue(target, KEY_PREFIX + kind + ".ramp.start", Utility.GetCurrentRealTime() + delay)
    StorageUtil.FormListAdd(self, RAMP_LIST, target, false)
    GetAlias(0).RegisterForSingleUpdate(0.01)
EndFunction

Function _endRamp(Actor target, string kind)
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + kind + ".ramp.start")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + kind + ".ramp.duration")
EndFunction

; Real time restarts on load, so a start saved in the last session is moved to the beginning of this one.
Function _restartRampClock(Form target, string kind)
    string startKey = KEY_PREFIX + kind + ".ramp.start"
    if StorageUtil.HasFloatValue(target, startKey)
        StorageUtil.SetFloatValue(target, startKey, 0.0)
    endif
EndFunction

; Eased progress from 0 to 1, or -1 when no transition of this kind is running. Smoothstep, so the change
; starts and stops gently. Stays at 0 while a delayed transition waits to start.
float Function _rampProgress(Actor target, string kind, float now)
    string startKey = KEY_PREFIX + kind + ".ramp.start"
    if !StorageUtil.HasFloatValue(target, startKey)
        return -1.0
    endif
    float start = StorageUtil.GetFloatValue(target, startKey)
    if now < start
        return 0.0
    endif
    float duration = StorageUtil.GetFloatValue(target, KEY_PREFIX + kind + ".ramp.duration")
    float t = 1.0
    if duration > 0.0
        t = (now - start) / duration
    endif
    if t >= 1.0
        return 1.0
    endif
    return t * t * (3.0 - 2.0 * t)
EndFunction

; ── Scale ───────────────────────────────────────────────────────────────────

; A keyed scale on the root "NPC" node, which multiplies with RaceMenu's own height. Stacked instances multiply.
float Function _scaleTarget(Actor target)
    string listKey = KEY_PREFIX + "scale.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    float factor = 1.0
    int i = 0
    while i < n
        factor *= StorageUtil.GetFloatValue(target, StorageUtil.StringListGet(target, listKey, i), 1.0)
        i += 1
    endwhile
    return factor
EndFunction

; Starts from the scale shown right now, so a change mid-transition carries on smoothly.
Function _startScale(Actor target, float fade)
    float goal = _scaleTarget(target)
    if fade <= 0.0
        _endRamp(target, "scale")
        _setScale(target, goal)
        return
    endif
    StorageUtil.SetFloatValue(target, KEY_PREFIX + "scale.from", StorageUtil.GetFloatValue(target, KEY_PREFIX + "scale.current", 1.0))
    StorageUtil.SetFloatValue(target, KEY_PREFIX + "scale.to", goal)
    _beginRamp(target, "scale", fade)
EndFunction

bool Function _stepScale(Actor target, float now)
    float eased = _rampProgress(target, "scale", now)
    if eased < 0.0
        return false
    endif
    float from = StorageUtil.GetFloatValue(target, KEY_PREFIX + "scale.from", 1.0)
    float goal = StorageUtil.GetFloatValue(target, KEY_PREFIX + "scale.to", 1.0)
    _setScale(target, from + (goal - from) * eased)
    if eased < 1.0
        return true
    endif
    _endRamp(target, "scale")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "scale.from")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "scale.to")
    return false
EndFunction

; Usual size removes the transform altogether rather than leaving a 1.0 entry behind.
Function _setScale(Actor target, float factor)
    bool apply = factor > 1.001 || factor < 0.999
    if apply
        StorageUtil.SetFloatValue(target, KEY_PREFIX + "scale.current", factor)
    else
        StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "scale.current")
    endif
    bool isFemale = _isFemale(target)
    _setNodeScale(target, false, isFemale, apply, factor)
    if target == PlayerRef
        _setNodeScale(target, true, isFemale, apply, factor)
    endif
EndFunction

Function _setNodeScale(Actor target, bool firstPerson, bool isFemale, bool apply, float factor)
    if apply
        NiOverride.AddNodeTransformScale(target, firstPerson, isFemale, "NPC", NI_KEY, factor)
    else
        NiOverride.RemoveNodeTransformScale(target, firstPerson, isFemale, "NPC", NI_KEY)
    endif
    NiOverride.UpdateNodeTransform(target, firstPerson, isFemale, "NPC")
EndFunction

bool Function _isFemale(Actor target)
    ActorBase base = target.GetLeveledActorBase()
    return base != None && base.GetSex() == 1
EndFunction

; ── Hair color ──────────────────────────────────────────────────────────────

; The hair shader multiplies its texture by one tint color, NiOverride key 7. The newest instance wins. Every
; node starts from the color it showed before the plugin touched it, and gets that color back when no
; instance shows any more.

; Starts each node from the color it shows right now, so a change mid-transition carries on smoothly. With no
; instance left, the hair holds its color for releaseDelay seconds before going back to its own.
Function _startHair(Actor target, float fade, float releaseDelay = 0.0)
    bool shown = _hairShown(target)
    if shown
        _findHairNodes(target, true)
    endif
    _clearHairRamp(target)
    string listKey = KEY_PREFIX + "hair.nodes"
    string movingKey = KEY_PREFIX + "hair.moving"
    int n = StorageUtil.StringListCount(target, listKey)
    if n <= 0
        return
    endif
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, listKey, i)
        string nodeKey = _hairNodeKey(node)
        StorageUtil.SetIntValue(target, nodeKey + ".from", StorageUtil.GetIntValue(target, nodeKey + ".cur"))
        StorageUtil.SetIntValue(target, nodeKey + ".to", _hairGoal(target, nodeKey))
        StorageUtil.StringListAdd(target, movingKey, node, false)
        i += 1
    endwhile
    if !shown && releaseDelay > 0.0
        _beginRamp(target, "hair", fade, releaseDelay)
        return
    endif
    if fade <= 0.0
        _finishHair(target)
        return
    endif
    _beginRamp(target, "hair", fade)
EndFunction

; Steps aren't saved: RaceMenu keeps the last finished color until the transition ends.
bool Function _stepHair(Actor target, float now)
    float eased = _rampProgress(target, "hair", now)
    if eased < 0.0
        return false
    endif
    if eased >= 1.0
        _finishHair(target)
        return false
    endif
    if eased <= 0.0 || !target.Is3DLoaded()
        return true
    endif
    bool isFemale = _isFemale(target)
    string movingKey = KEY_PREFIX + "hair.moving"
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, movingKey, i)
        string nodeKey = _hairNodeKey(node)
        int from = StorageUtil.GetIntValue(target, nodeKey + ".from")
        int goal = StorageUtil.GetIntValue(target, nodeKey + ".to")
        if from != goal
            int color = _blendColor(from, goal, eased)
            StorageUtil.SetIntValue(target, nodeKey + ".cur", color)
            NiOverride.AddNodeOverrideInt(target, isFemale, node, 7, -1, color, false)
        endif
        i += 1
    endwhile
    return true
EndFunction

; Saves each node's final color. Once no instance shows, each node has its own color back and is forgotten; the
; override comes off after ApplyNodeOverrides, which leaves that color showing until the head next loads.
Function _finishHair(Actor target)
    bool isFemale = _isFemale(target)
    string movingKey = KEY_PREFIX + "hair.moving"
    string applied = ""
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, movingKey, i)
        string nodeKey = _hairNodeKey(node)
        int goal = StorageUtil.GetIntValue(target, nodeKey + ".to")
        StorageUtil.SetIntValue(target, nodeKey + ".cur", goal)
        NiOverride.AddNodeOverrideInt(target, isFemale, node, 7, -1, goal, true)
        if _hairShown(target)
            applied += " " + node + "=#" + _hex(goal)
        endif
        i += 1
    endwhile
    NiOverride.ApplyNodeOverrides(target)
    if !_hairShown(target)
        i = n
        while i > 0
            i -= 1
            _forgetHairNode(target, StorageUtil.StringListGet(target, movingKey, i), isFemale)
        endwhile
        StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "hair.check")
    endif
    _clearHairRamp(target)
    if applied == ""
        applied = " none"
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] hair color on " + _actorName(target) + ":" + applied)
EndFunction

Function _clearHairRamp(Actor target)
    string movingKey = KEY_PREFIX + "hair.moving"
    int i = StorageUtil.StringListCount(target, movingKey)
    while i > 0
        i -= 1
        string nodeKey = _hairNodeKey(StorageUtil.StringListGet(target, movingKey, i))
        StorageUtil.UnsetIntValue(target, nodeKey + ".from")
        StorageUtil.UnsetIntValue(target, nodeKey + ".to")
    endwhile
    StorageUtil.StringListClear(target, movingKey)
    _endRamp(target, "hair")
EndFunction

; The hair head part (type 3) and its extra parts, such as a hairline, and any wig worn in the hair slots.
; Returns whether any node is new.
bool Function _findHairNodes(Actor target, bool rescanWorn)
    Form worn31 = target.GetWornForm(0x2)
    Form worn41 = target.GetWornForm(0x800)
    bool added = _findWornHair(target, worn31 as Armor, "31", rescanWorn)
    if worn41 != worn31 && _findWornHair(target, worn41 as Armor, "41", rescanWorn)
        added = true
    endif
    if _findHeadPartHair(target)
        added = true
    endif
    return added
EndFunction

; A wig is armor, not a head part, so its node names are guessed from its mesh and kept if they exist. KS
; Hairdos SMP wigs name their shapes after the mesh: Angels_1.nif holds KSSMP_Angels, KSSMP_Angels_HL and
; Hairline. Each item is only searched again once it's taken off, or when an instance starts. An item with no
; wig parts, such as a helmet or a wig from another mod, is left alone after WIG_SEARCH_TRIES searches.
bool Function _findWornHair(Actor target, Armor worn, string slot, bool rescan)
    string memKey = KEY_PREFIX + "hair.worn." + slot
    string missKey = memKey + ".miss"
    if worn == None
        StorageUtil.UnsetIntValue(target, memKey)
        StorageUtil.UnsetIntValue(target, missKey)
        StorageUtil.UnsetIntValue(target, missKey + ".tries")
        return false
    endif
    if !rescan && StorageUtil.GetIntValue(target, memKey) == worn.GetFormID()
        return false
    endif
    if !target.Is3DLoaded()
        return false
    endif
    bool isFemale = _isFemale(target)
    bool added = false
    bool found = false
    int n = worn.GetNumArmorAddons()
    int i = 0
    while i < n
        ArmorAddon addon = worn.GetNthArmorAddon(i)
        if addon != None && _inHairSlot(addon.GetSlotMask())
            string name = _modelBaseName(addon.GetModelPath(false, isFemale))
            int k = 0
            while k < 4
                string node = _wigNodeName(name, k)
                if node != "" && NetImmerse.HasNode(target, node, false)
                    ; The actor's own hair often has a Hairline too, so only names from the wig's mesh show it was found.
                    if k < 3
                        found = true
                    endif
                    if _addHairNode(target, node)
                        added = true
                    endif
                endif
                k += 1
            endwhile
        endif
        i += 1
    endwhile
    if found
        StorageUtil.SetIntValue(target, memKey, worn.GetFormID())
        StorageUtil.UnsetIntValue(target, missKey)
        StorageUtil.UnsetIntValue(target, missKey + ".tries")
        return added
    endif
    if StorageUtil.GetIntValue(target, missKey) != worn.GetFormID()
        StorageUtil.SetIntValue(target, missKey, worn.GetFormID())
        StorageUtil.SetIntValue(target, missKey + ".tries", 0)
    endif
    if StorageUtil.AdjustIntValue(target, missKey + ".tries", 1) >= WIG_SEARCH_TRIES
        StorageUtil.SetIntValue(target, memKey, worn.GetFormID())
    endif
    return added
EndFunction

bool Function _inHairSlot(int slotMask) global
    return Math.LogicalAnd(slotMask, 0x802) != 0
EndFunction

string Function _wigNodeName(string name, int k) global
    if k == 3
        return "Hairline"
    elseif name == ""
        return ""
    elseif k == 0
        return "KSSMP_" + name
    elseif k == 1
        return "KSSMP_" + name + "_HL"
    endif
    return name
EndFunction

; Puts the color back on any node showing something else, such as a wig taken off and put on again, or
; hair physics rebuilding the mesh. The shader rounds colors, so a channel may be off by a little.
Function _repairHair(Actor target)
    bool isFemale = _isFemale(target)
    string listKey = KEY_PREFIX + "hair.nodes"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        string node = StorageUtil.StringListGet(target, listKey, i)
        string nodeKey = _hairNodeKey(node)
        if _hairShown(target) && NetImmerse.HasNode(target, node, false)
            int want = StorageUtil.GetIntValue(target, nodeKey + ".cur")
            int live = _rgb(NiOverride.GetNodePropertyInt(target, false, node, 7, -1))
            if !_closeColor(want, live)
                NiOverride.AddNodeOverrideInt(target, isFemale, node, 7, -1, want, true)
                Debug.Trace("[MTF_Plugin_RaceMenu] hair color on " + _actorName(target) + ": put back " + node + "=#" + _hex(want) + " (was #" + _hex(live) + ")")
            endif
        endif
    endwhile
EndFunction

bool Function _closeColor(int a, int b) global
    return _channelGap(a / 0x10000, b / 0x10000) <= 2 && _channelGap((a / 0x100) % 0x100, (b / 0x100) % 0x100) <= 2 && _channelGap(a % 0x100, b % 0x100) <= 2
EndFunction

int Function _channelGap(int a, int b) global
    if a > b
        return a - b
    endif
    return b - a
EndFunction

bool Function _findHeadPartHair(Actor target)
    ActorBase base = target.GetLeveledActorBase()
    if base == None
        return false
    endif
    bool added = false
    int i = base.GetNumHeadParts()
    while i > 0
        i -= 1
        HeadPart part = base.GetNthHeadPart(i)
        if part != None && part.GetType() == 3
            if _addHairNode(target, part.GetPartName())
                added = true
            endif
            int e = part.GetNumExtraParts()
            while e > 0
                e -= 1
                HeadPart extra = part.GetNthExtraPart(e)
                if extra != None && _addHairNode(target, extra.GetPartName())
                    added = true
                endif
            endwhile
        endif
    endwhile
    return added
EndFunction

; A head part's node in the actor's 3D is named after its editor ID. The color it shows now is remembered:
; another mod's override if there is one (kept afterwards), else the live shader's, else the NPC's hair color.
bool Function _addHairNode(Actor target, string node)
    string listKey = KEY_PREFIX + "hair.nodes"
    if node == "" || StorageUtil.StringListFind(target, listKey, node) >= 0
        return false
    endif
    string nodeKey = _hairNodeKey(node)
    bool isFemale = _isFemale(target)
    int orig = 0
    if NiOverride.HasNodeOverride(target, isFemale, node, 7, -1)
        orig = _rgb(NiOverride.GetNodeOverrideInt(target, isFemale, node, 7, -1))
        StorageUtil.SetIntValue(target, nodeKey + ".kept", 1)
    elseif target.Is3DLoaded()
        orig = _rgb(NiOverride.GetNodePropertyInt(target, false, node, 7, -1))
    endif
    if orig == 0
        orig = _baseHairColor(target)
    endif
    StorageUtil.SetIntValue(target, nodeKey, orig)
    StorageUtil.SetIntValue(target, nodeKey + ".cur", orig)
    StorageUtil.StringListAdd(target, listKey, node, false)
    return true
EndFunction

; Expects the node's own color to be showing already. Another mod's override stays; this plugin's comes off.
Function _forgetHairNode(Actor target, string node, bool isFemale)
    string nodeKey = _hairNodeKey(node)
    if StorageUtil.GetIntValue(target, nodeKey + ".kept") == 0
        NiOverride.RemoveNodeOverride(target, isFemale, node, 7, -1)
    endif
    StorageUtil.UnsetIntValue(target, nodeKey)
    StorageUtil.UnsetIntValue(target, nodeKey + ".cur")
    StorageUtil.UnsetIntValue(target, nodeKey + ".kept")
    StorageUtil.UnsetIntValue(target, nodeKey + ".from")
    StorageUtil.UnsetIntValue(target, nodeKey + ".to")
    StorageUtil.StringListRemove(target, KEY_PREFIX + "hair.nodes", node, true)
EndFunction

bool Function _hairShown(Actor target)
    return StorageUtil.StringListCount(target, KEY_PREFIX + "hair.instances") > 0
EndFunction

int Function _hairGoal(Actor target, string nodeKey)
    if !_hairShown(target)
        return StorageUtil.GetIntValue(target, nodeKey)
    endif
    string listKey = KEY_PREFIX + "hair.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    return StorageUtil.GetIntValue(target, StorageUtil.StringListGet(target, listKey, n - 1))
EndFunction

; The shader shows the hair color record at twice its value: #6B3F47 shows as #D67E8E. White leaves the hair
; texture as it is.
int Function _baseHairColor(Actor target)
    ActorBase base = target.GetLeveledActorBase()
    if base != None
        ColorForm color = base.GetHairColor()
        if color != None
            int c = _rgb(color.GetColor())
            return _doubleChannel(c / 0x10000) * 0x10000 + _doubleChannel((c / 0x100) % 0x100) * 0x100 + _doubleChannel(c % 0x100)
        endif
    endif
    return 0xFFFFFF
EndFunction

int Function _doubleChannel(int c) global
    if c > 127
        return 255
    endif
    return c * 2
EndFunction

; "Armor\KSWigsHDT\f\Anchor_0.nif" gives "Anchor": the file name without its extension or weight suffix.
string Function _modelBaseName(string path) global
    string name = _afterLast(_afterLast(path, "\\"), "/")
    int dot = StringUtil.Find(name, ".")
    if dot > 0
        name = StringUtil.Substring(name, 0, dot)
    endif
    int len = StringUtil.GetLength(name)
    if len > 2
        string suffix = StringUtil.Substring(name, len - 2)
        if suffix == "_0" || suffix == "_1"
            name = StringUtil.Substring(name, 0, len - 2)
        endif
    endif
    return name
EndFunction

string Function _afterLast(string s, string sep) global
    int start = 0
    int found = StringUtil.Find(s, sep)
    while found >= 0
        start = found + 1
        found = StringUtil.Find(s, sep, start)
    endwhile
    if start == 0
        return s
    endif
    return StringUtil.Substring(s, start)
EndFunction

; The player reference has no name of its own, so fall back to the base actor's.
string Function _actorName(Actor target)
    string name = target.GetName()
    if name == ""
        ActorBase base = target.GetLeveledActorBase()
        if base != None
            name = base.GetName()
        endif
    endif
    return name
EndFunction

string Function _hairNodeKey(string node)
    return KEY_PREFIX + "hair.node." + node
EndFunction

; Drops any alpha byte, leaving 0xRRGGBB.
int Function _rgb(int color) global
    color = color % 0x1000000
    if color < 0
        color += 0x1000000
    endif
    return color
EndFunction

int Function _blendColor(int from, int goal, float t) global
    int r = _blendChannel(from / 0x10000, goal / 0x10000, t)
    int g = _blendChannel((from / 0x100) % 0x100, (goal / 0x100) % 0x100, t)
    int b = _blendChannel(from % 0x100, goal % 0x100, t)
    return r * 0x10000 + g * 0x100 + b
EndFunction

int Function _blendChannel(int from, int goal, float t) global
    return (from as float + (goal - from) as float * t + 0.5) as int
EndFunction

string Function _hex(int color) global
    string digits = "0123456789ABCDEF"
    string s = ""
    int i = 0
    while i < 6
        s = StringUtil.GetNthChar(digits, color % 16) + s
        color /= 16
        i += 1
    endwhile
    return s
EndFunction

; ── Hair color (any wig) ────────────────────────────────────────────────────

; powerofthree's SetHairColor tints every mesh in the actor's 3D drawn as hair, from whatever mod, wigs
; included. It reads the color record when its queued task runs, so each actor borrows its own record from
; the ESP's pool and two actors changing at once can't swap colors. The newest instance wins. The tint
; lives only on the loaded 3D: a load, a rebuilt mesh or a wig put on shows the hair's own color until
; onTick puts the tint back.

bool Function _hasPapyrusExtender()
    return SKSE.GetPluginVersion("powerofthree's Papyrus Extender") > 0 || SKSE.GetPluginVersion("po3_PapyrusExtender") > 0
EndFunction

; Starts from the color shown right now, so a change mid-transition carries on smoothly. An actor that
; isn't loaded jumps straight to the goal, which onTick applies once it is. With no instance left, a loaded actor
; holds the color for releaseDelay seconds before going back to their own.
Function _startHairTint(Actor target, float fade, float releaseDelay = 0.0)
    _clearHairTintRamp(target)
    string curKey = KEY_PREFIX + "hairtint.cur"
    bool shown = StorageUtil.StringListCount(target, KEY_PREFIX + "hairtint.instances") > 0
    if !shown && !StorageUtil.HasIntValue(target, curKey)
        _forgetHairTint(target)
        return
    endif
    bool hold = !shown && releaseDelay > 0.0 && target.Is3DLoaded()
    if !hold && (fade <= 0.0 || !target.Is3DLoaded())
        _finishHairTint(target)
        return
    endif
    int from = StorageUtil.GetIntValue(target, curKey)
    if !StorageUtil.HasIntValue(target, curKey)
        from = _hairTintOwn(target)
    endif
    StorageUtil.SetIntValue(target, KEY_PREFIX + "hairtint.from", from)
    StorageUtil.SetIntValue(target, KEY_PREFIX + "hairtint.to", _hairTintGoal(target))
    if hold
        _beginRamp(target, "hairtint", fade, releaseDelay)
    else
        _beginRamp(target, "hairtint", fade)
    endif
EndFunction

bool Function _stepHairTint(Actor target, float now)
    float eased = _rampProgress(target, "hairtint", now)
    if eased < 0.0
        return false
    endif
    if eased >= 1.0
        _finishHairTint(target)
        return false
    endif
    if eased > 0.0 && target.Is3DLoaded()
        int from = StorageUtil.GetIntValue(target, KEY_PREFIX + "hairtint.from")
        int goal = StorageUtil.GetIntValue(target, KEY_PREFIX + "hairtint.to")
        int color = _blendColor(from, goal, eased)
        StorageUtil.SetIntValue(target, KEY_PREFIX + "hairtint.cur", color)
        _applyHairTint(target, color)
    endif
    return true
EndFunction

; With no instance left, the hair's own color goes back on and the actor's color record is freed. An actor
; that isn't loaded shows its own color anyway once its 3D is built again.
Function _finishHairTint(Actor target)
    _clearHairTintRamp(target)
    string ownKey = KEY_PREFIX + "hairtint.own"
    if StorageUtil.StringListCount(target, KEY_PREFIX + "hairtint.instances") > 0
        int goal = _hairTintGoal(target)
        StorageUtil.SetIntValue(target, KEY_PREFIX + "hairtint.cur", goal)
        if target.Is3DLoaded()
            _applyHairTint(target, goal)
        endif
        Debug.Trace("[MTF_Plugin_RaceMenu] hair tint on " + _actorName(target) + ": #" + _hex(goal))
        return
    endif
    if target.Is3DLoaded() && StorageUtil.HasIntValue(target, ownKey)
        _applyHairTint(target, StorageUtil.GetIntValue(target, ownKey))
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] hair tint on " + _actorName(target) + ": none")
    _forgetHairTint(target)
EndFunction

Function _clearHairTintRamp(Actor target)
    StorageUtil.UnsetIntValue(target, KEY_PREFIX + "hairtint.from")
    StorageUtil.UnsetIntValue(target, KEY_PREFIX + "hairtint.to")
    _endRamp(target, "hairtint")
EndFunction

Function _forgetHairTint(Actor target)
    StorageUtil.UnsetIntValue(target, KEY_PREFIX + "hairtint.own")
    StorageUtil.UnsetIntValue(target, KEY_PREFIX + "hairtint.cur")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "hairtint.check")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "hairtint.refresh")
    StorageUtil.UnsetStringValue(target, KEY_PREFIX + "hairtint.part")
    StorageUtil.UnsetIntValue(target, KEY_PREFIX + "hairtint.worn31")
    StorageUtil.UnsetIntValue(target, KEY_PREFIX + "hairtint.worn41")
    _releaseHairTintForm(target)
EndFunction

Function _reapplyHairTint(Actor target)
    string curKey = KEY_PREFIX + "hairtint.cur"
    if StorageUtil.HasIntValue(target, curKey)
        _applyHairTint(target, StorageUtil.GetIntValue(target, curKey))
    endif
EndFunction

; Puts the tint back only when it's likely gone: a different item in the hair slots, the hair showing another
; color (the actor's 3D was rebuilt, or the hairstyle changed), or HAIR_TINT_REFRESH_SECONDS passing since it was
; last put on. Each SetHairColor walks the actor's whole 3D, and calling it needlessly risks a flicker.
Function _refreshHairTint(Actor target)
    string curKey = KEY_PREFIX + "hairtint.cur"
    if !StorageUtil.HasIntValue(target, curKey)
        return
    endif
    int cur = StorageUtil.GetIntValue(target, curKey)
    string refreshKey = KEY_PREFIX + "hairtint.refresh"
    bool due = _wornHairChanged(target)
    if !due
        string part = _hairPartName(target)
        due = part != "" && !_closeColor(cur, _rgb(NiOverride.GetNodePropertyInt(target, false, part, 7, -1)))
    endif
    if !due && !_checkDue(target, refreshKey, HAIR_TINT_REFRESH_SECONDS)
        return
    endif
    StorageUtil.SetFloatValue(target, refreshKey, Utility.GetCurrentRealTime() + HAIR_TINT_REFRESH_SECONDS)
    _applyHairTint(target, cur)
EndFunction

; Whether the items in the hair slots differ from the last check, as when a wig is put on, taken off or swapped.
bool Function _wornHairChanged(Actor target)
    int id31 = _formId(target.GetWornForm(0x2))
    int id41 = _formId(target.GetWornForm(0x800))
    string key31 = KEY_PREFIX + "hairtint.worn31"
    string key41 = KEY_PREFIX + "hairtint.worn41"
    bool changed = StorageUtil.GetIntValue(target, key31) != id31 || StorageUtil.GetIntValue(target, key41) != id41
    StorageUtil.SetIntValue(target, key31, id31)
    StorageUtil.SetIntValue(target, key41, id41)
    return changed
EndFunction

int Function _formId(Form f) global
    if f == None
        return 0
    endif
    return f.GetFormID()
EndFunction

; The node of the actor's hair head part, if it's in their 3D right now; empty when it isn't, such as under a wig
; that hides it. Remembered, and looked up again once that node is gone, as after a new hairstyle.
string Function _hairPartName(Actor target)
    string partKey = KEY_PREFIX + "hairtint.part"
    string part = StorageUtil.GetStringValue(target, partKey)
    if part != "" && NetImmerse.HasNode(target, part, false)
        return part
    endif
    part = ""
    ActorBase base = target.GetLeveledActorBase()
    if base != None
        int i = base.GetNumHeadParts()
        while i > 0 && part == ""
            i -= 1
            HeadPart hp = base.GetNthHeadPart(i)
            if hp != None && hp.GetType() == 3 && NetImmerse.HasNode(target, hp.GetPartName(), false)
                part = hp.GetPartName()
            endif
        endwhile
    endif
    StorageUtil.SetStringValue(target, partKey, part)
    return part
EndFunction

; Only call with the actor's 3D loaded, so the hair's own color is read before the first tint covers it.
Function _applyHairTint(Actor target, int color)
    _hairTintOwn(target)
    ColorForm record = _hairTintForm(target)
    if record != None
        record.SetColor(color)
        PO3_SKSEFunctions.SetHairColor(target, record)
    endif
EndFunction

int Function _hairTintGoal(Actor target)
    string listKey = KEY_PREFIX + "hairtint.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    if n > 0
        return StorageUtil.GetIntValue(target, StorageUtil.StringListGet(target, listKey, n - 1))
    endif
    return _hairTintOwn(target)
EndFunction

; The color the hair showed before the first tint, remembered once it can be read from the loaded hair:
; the hair head part's live tint, which includes a RaceMenu hair color, else the hair color record.
int Function _hairTintOwn(Actor target)
    string ownKey = KEY_PREFIX + "hairtint.own"
    if StorageUtil.HasIntValue(target, ownKey)
        return StorageUtil.GetIntValue(target, ownKey)
    endif
    int own = 0
    if target.Is3DLoaded()
        string part = _hairPartName(target)
        if part != ""
            own = _rgb(NiOverride.GetNodePropertyInt(target, false, part, 7, -1))
        endif
    endif
    if own == 0
        own = _baseHairColor(target)
    endif
    if target.Is3DLoaded()
        StorageUtil.SetIntValue(target, ownKey, own)
    endif
    return own
EndFunction

ColorForm Function _hairTintForm(Actor target)
    string slotKey = KEY_PREFIX + "hairtint.form"
    int slot = StorageUtil.GetIntValue(target, slotKey) - 1
    if slot < 0
        slot = _claimHairTintForm(target)
        if slot < 0
            return None
        endif
        StorageUtil.SetIntValue(target, slotKey, slot + 1)
    endif
    ColorForm record = Game.GetFormFromFile(0x801 + slot, ESP_NAME) as ColorForm
    if record == None
        Debug.Trace("[MTF_Plugin_RaceMenu] hair tint: color record " + (0x801 + slot) + " is missing from " + ESP_NAME)
    endif
    return record
EndFunction

; A record is free when no actor holds it, or its holder has let go of it, such as after a reset. A record let
; go of may still be read by its last SetHairColor, so the search starts after the last record claimed and a
; freed one isn't handed out again until the others have been tried.
int Function _claimHairTintForm(Actor target)
    string nextKey = KEY_PREFIX + "hairtint.next"
    int start = StorageUtil.GetIntValue(self, nextKey)
    int tried = 0
    while tried < HAIR_TINT_FORMS
        int i = (start + tried) % HAIR_TINT_FORMS
        string ownerKey = KEY_PREFIX + "hairtint.owner." + i
        Form owner = StorageUtil.GetFormValue(self, ownerKey)
        if owner == None || StorageUtil.GetIntValue(owner, KEY_PREFIX + "hairtint.form") != i + 1
            StorageUtil.SetFormValue(self, ownerKey, target)
            StorageUtil.SetIntValue(self, nextKey, (i + 1) % HAIR_TINT_FORMS)
            return i
        endif
        tried += 1
    endwhile
    Debug.Trace("[MTF_Plugin_RaceMenu] hair tint: all " + HAIR_TINT_FORMS + " colors are in use, so " + _actorName(target) + " keeps their hair color")
    return -1
EndFunction

Function _releaseHairTintForm(Actor target)
    string slotKey = KEY_PREFIX + "hairtint.form"
    int slot = StorageUtil.GetIntValue(target, slotKey) - 1
    if slot >= 0
        string ownerKey = KEY_PREFIX + "hairtint.owner." + slot
        if StorageUtil.GetFormValue(self, ownerKey) == target
            StorageUtil.UnsetFormValue(self, ownerKey)
        endif
    endif
    StorageUtil.UnsetIntValue(target, slotKey)
EndFunction

; ── Eye tint ────────────────────────────────────────────────────────────────

; Multiplies the iris like hair (NiOverride key 7 on eye head-part nodes). Disabled: that override crashes
; Community Shaders on FaceGen eyes. Implementation kept for a later native/CS-safe path.

bool Function _eyesTintShown(Actor target)
    return StorageUtil.StringListCount(target, KEY_PREFIX + "eyetint.instances") > 0
EndFunction

Function _startEyesTint(Actor target, float fade, float releaseDelay = 0.0)
    bool shown = _eyesTintShown(target)
    if shown
        _findEyeNodes(target, "eyetint")
    endif
    _clearEyesTintRamp(target)
    string listKey = KEY_PREFIX + "eyetint.nodes"
    string movingKey = KEY_PREFIX + "eyetint.moving"
    int n = StorageUtil.StringListCount(target, listKey)
    if n <= 0 && !shown
        return
    endif
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, listKey, i)
        string nodeKey = _eyeNodeKey("eyetint", node)
        StorageUtil.SetIntValue(target, nodeKey + ".from", StorageUtil.GetIntValue(target, nodeKey + ".cur"))
        StorageUtil.SetIntValue(target, nodeKey + ".to", _eyesTintGoal(target, nodeKey))
        StorageUtil.StringListAdd(target, movingKey, node, false)
        i += 1
    endwhile
    if n <= 0
        return
    endif
    if !shown && releaseDelay > 0.0
        _beginRamp(target, "eyetint", fade, releaseDelay)
        return
    endif
    if fade <= 0.0
        _finishEyesTint(target)
        return
    endif
    _beginRamp(target, "eyetint", fade)
EndFunction

bool Function _stepEyesTint(Actor target, float now)
    float eased = _rampProgress(target, "eyetint", now)
    if eased < 0.0
        return false
    endif
    if eased >= 1.0
        _finishEyesTint(target)
        return false
    endif
    if eased <= 0.0 || !target.Is3DLoaded()
        return true
    endif
    bool isFemale = _isFemale(target)
    string movingKey = KEY_PREFIX + "eyetint.moving"
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, movingKey, i)
        string nodeKey = _eyeNodeKey("eyetint", node)
        int from = StorageUtil.GetIntValue(target, nodeKey + ".from")
        int goal = StorageUtil.GetIntValue(target, nodeKey + ".to")
        if from != goal
            int color = _blendColor(from, goal, eased)
            StorageUtil.SetIntValue(target, nodeKey + ".cur", color)
            NiOverride.AddNodeOverrideInt(target, isFemale, node, 7, -1, color, false)
        endif
        i += 1
    endwhile
    return true
EndFunction

Function _finishEyesTint(Actor target)
    bool isFemale = _isFemale(target)
    string movingKey = KEY_PREFIX + "eyetint.moving"
    string applied = ""
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, movingKey, i)
        string nodeKey = _eyeNodeKey("eyetint", node)
        int goal = StorageUtil.GetIntValue(target, nodeKey + ".to")
        StorageUtil.SetIntValue(target, nodeKey + ".cur", goal)
        NiOverride.AddNodeOverrideInt(target, isFemale, node, 7, -1, goal, true)
        if _eyesTintShown(target)
            applied += " " + node + "=#" + _hex(goal)
        endif
        i += 1
    endwhile
    NiOverride.ApplyNodeOverrides(target)
    if !_eyesTintShown(target)
        i = n
        while i > 0
            i -= 1
            _forgetEyeTintNode(target, StorageUtil.StringListGet(target, movingKey, i), isFemale)
        endwhile
        StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "eyetint.check")
    endif
    _clearEyesTintRamp(target)
    if applied == ""
        applied = " none"
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] eye tint on " + _actorName(target) + ":" + applied)
EndFunction

Function _clearEyesTintRamp(Actor target)
    string movingKey = KEY_PREFIX + "eyetint.moving"
    int i = StorageUtil.StringListCount(target, movingKey)
    while i > 0
        i -= 1
        string nodeKey = _eyeNodeKey("eyetint", StorageUtil.StringListGet(target, movingKey, i))
        StorageUtil.UnsetIntValue(target, nodeKey + ".from")
        StorageUtil.UnsetIntValue(target, nodeKey + ".to")
    endwhile
    StorageUtil.StringListClear(target, movingKey)
    _endRamp(target, "eyetint")
EndFunction

Function _clearEyesTintVisual(Actor target)
    _clearEyesTintRamp(target)
    bool isFemale = _isFemale(target)
    string listKey = KEY_PREFIX + "eyetint.nodes"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        _forgetEyeTintNode(target, StorageUtil.StringListGet(target, listKey, i), isFemale)
    endwhile
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "eyetint.check")
EndFunction

Function _repairEyesTint(Actor target)
    bool isFemale = _isFemale(target)
    string listKey = KEY_PREFIX + "eyetint.nodes"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        string node = StorageUtil.StringListGet(target, listKey, i)
        string nodeKey = _eyeNodeKey("eyetint", node)
        if _eyesTintShown(target) && NetImmerse.HasNode(target, node, false)
            int want = StorageUtil.GetIntValue(target, nodeKey + ".cur")
            int live = _rgb(NiOverride.GetNodePropertyInt(target, false, node, 7, -1))
            if !_closeColor(want, live)
                NiOverride.AddNodeOverrideInt(target, isFemale, node, 7, -1, want, true)
                Debug.Trace("[MTF_Plugin_RaceMenu] eye tint on " + _actorName(target) + ": put back " + node + "=#" + _hex(want) + " (was #" + _hex(live) + ")")
            endif
        endif
    endwhile
EndFunction

int Function _eyesTintGoal(Actor target, string nodeKey)
    if !_eyesTintShown(target)
        return StorageUtil.GetIntValue(target, nodeKey)
    endif
    string listKey = KEY_PREFIX + "eyetint.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    if n <= 0
        return StorageUtil.GetIntValue(target, nodeKey)
    endif
    return StorageUtil.GetIntValue(target, StorageUtil.StringListGet(target, listKey, n - 1))
EndFunction

Function _forgetEyeTintNode(Actor target, string node, bool isFemale)
    string nodeKey = _eyeNodeKey("eyetint", node)
    if StorageUtil.GetIntValue(target, nodeKey + ".kept") == 0
        NiOverride.RemoveNodeOverride(target, isFemale, node, 7, -1)
    endif
    StorageUtil.UnsetIntValue(target, nodeKey)
    StorageUtil.UnsetIntValue(target, nodeKey + ".cur")
    StorageUtil.UnsetIntValue(target, nodeKey + ".kept")
    StorageUtil.UnsetIntValue(target, nodeKey + ".from")
    StorageUtil.UnsetIntValue(target, nodeKey + ".to")
    StorageUtil.StringListRemove(target, KEY_PREFIX + "eyetint.nodes", node, true)
EndFunction

; ── Eye texture ─────────────────────────────────────────────────────────────

; Transition delays the swap, then applies at once — TextureSets don't lerp. SetEyeTexture is not saved.

bool Function _eyesTexShown(Actor target)
    return StorageUtil.StringListCount(target, KEY_PREFIX + "eyes.instances") > 0
EndFunction

Function _startEyesTex(Actor target, float fade, float releaseDelay = 0.0)
    _clearEyesTexRamp(target)
    string curKey = KEY_PREFIX + "eyestex.cur"
    bool shown = _eyesTexShown(target)
    if !shown && !StorageUtil.HasFormValue(target, curKey)
        _forgetEyesTex(target)
        return
    endif
    if shown
        _eyeTexOwn(target)
    endif
    bool hold = !shown && releaseDelay > 0.0 && target.Is3DLoaded()
    if !hold && (fade <= 0.0 || !target.Is3DLoaded())
        _finishEyesTex(target)
        return
    endif
    if hold
        _beginRamp(target, "eyestex", fade, releaseDelay)
    else
        _beginRamp(target, "eyestex", fade)
    endif
EndFunction

bool Function _stepEyesTex(Actor target, float now)
    float eased = _rampProgress(target, "eyestex", now)
    if eased < 0.0
        return false
    endif
    if eased >= 1.0
        _finishEyesTex(target)
        return false
    endif
    return true
EndFunction

Function _finishEyesTex(Actor target)
    _clearEyesTexRamp(target)
    if _eyesTexShown(target)
        TextureSet goal = _eyesTexGoal(target)
        if goal != None
            StorageUtil.SetFormValue(target, KEY_PREFIX + "eyestex.cur", goal)
            if target.Is3DLoaded()
                _applyEyeTex(target, goal)
            endif
            Debug.Trace("[MTF_Plugin_RaceMenu] eye texture on " + _actorName(target) + ": " + _eyeLookLabel(goal))
            return
        endif
    endif
    if target.Is3DLoaded() && StorageUtil.HasFormValue(target, KEY_PREFIX + "eyestex.own")
        _applyEyeTex(target, StorageUtil.GetFormValue(target, KEY_PREFIX + "eyestex.own") as TextureSet)
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] eye texture on " + _actorName(target) + ": none")
    _forgetEyesTex(target)
EndFunction

Function _clearEyesTexRamp(Actor target)
    _endRamp(target, "eyestex")
EndFunction

Function _clearEyesTexVisual(Actor target)
    _clearEyesTexRamp(target)
    if target.Is3DLoaded() && StorageUtil.HasFormValue(target, KEY_PREFIX + "eyestex.own")
        _applyEyeTex(target, StorageUtil.GetFormValue(target, KEY_PREFIX + "eyestex.own") as TextureSet)
    endif
    _forgetEyesTex(target)
EndFunction

Function _forgetEyesTex(Actor target)
    StorageUtil.UnsetFormValue(target, KEY_PREFIX + "eyestex.own")
    StorageUtil.UnsetFormValue(target, KEY_PREFIX + "eyestex.cur")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "eyestex.check")
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "eyestex.refresh")
EndFunction

Function _reapplyEyeTexAll()
    _reapplyEyeTexIfLoaded(PlayerRef)
    MTF_MainQuest host = _host()
    if host == None
        return
    endif
    int t = host.GetTrackedCount()
    while t > 0
        t -= 1
        Actor tracked = host.GetTrackedAt(t)
        if tracked != None && tracked != PlayerRef
            _reapplyEyeTexIfLoaded(tracked)
        endif
    endwhile
EndFunction

Function _reapplyEyeTexIfLoaded(Actor target)
    if target.Is3DLoaded() && StorageUtil.HasFormValue(target, KEY_PREFIX + "eyestex.cur")
        _applyEyeTex(target, StorageUtil.GetFormValue(target, KEY_PREFIX + "eyestex.cur") as TextureSet)
    endif
EndFunction

Function _refreshEyeTex(Actor target)
    string curKey = KEY_PREFIX + "eyestex.cur"
    if !StorageUtil.HasFormValue(target, curKey)
        return
    endif
    if !_checkDue(target, KEY_PREFIX + "eyestex.refresh", EYE_TEX_REFRESH_SECONDS)
        return
    endif
    _applyEyeTex(target, StorageUtil.GetFormValue(target, curKey) as TextureSet)
EndFunction

Function _applyEyeTex(Actor target, TextureSet tex)
    if tex == None
        return
    endif
    _eyeTexOwn(target)
    target.SetEyeTexture(tex)
    if _eyeGlowShown(target) && !StorageUtil.HasFloatValue(target, KEY_PREFIX + "eyeglow.ramp.start")
        _findEyeNodes(target, "eyeglow")
        _repairEyeGlow(target)
    endif
EndFunction

TextureSet Function _eyesTexGoal(Actor target)
    string listKey = KEY_PREFIX + "eyes.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    if n <= 0
        return StorageUtil.GetFormValue(target, KEY_PREFIX + "eyestex.own") as TextureSet
    endif
    return _eyeLookTexture(StorageUtil.GetStringValue(target, StorageUtil.StringListGet(target, listKey, n - 1) + ".look"))
EndFunction

TextureSet Function _eyeTexOwn(Actor target)
    string ownKey = KEY_PREFIX + "eyestex.own"
    if StorageUtil.HasFormValue(target, ownKey)
        return StorageUtil.GetFormValue(target, ownKey) as TextureSet
    endif
    TextureSet own = None
    if target.Is3DLoaded() && _hasPapyrusExtender()
        own = PO3_SKSEFunctions.GetHeadPartTextureSet(target, 2)
    endif
    if own != None
        StorageUtil.SetFormValue(target, ownKey, own)
    endif
    return own
EndFunction

TextureSet Function _eyeLookTexture(string look) global
    if look == "green"
        return Game.GetFormFromFile(0xE7AF0, "Skyrim.esm") as TextureSet
    elseif look == "brown"
        return Game.GetFormFromFile(0xE7AF2, "Skyrim.esm") as TextureSet
    elseif look == "hazel"
        return Game.GetFormFromFile(0x2429D, "Skyrim.esm") as TextureSet
    elseif look == "ice"
        return Game.GetFormFromFile(0x24291, "Skyrim.esm") as TextureSet
    elseif look == "amber"
        return Game.GetFormFromFile(0xE7AF1, "Skyrim.esm") as TextureSet
    elseif look == "vampire"
        TextureSet vamp = Game.GetFormFromFile(0x6F89, "Dawnguard.esm") as TextureSet
        if vamp != None
            return vamp
        endif
        return Game.GetFormFromFile(0xE7AEF, "Skyrim.esm") as TextureSet
    endif
    ; blue (default)
    return Game.GetFormFromFile(0x24270, "Skyrim.esm") as TextureSet
EndFunction

string Function _eyeLookLabel(TextureSet tex) global
    if tex == None
        return "none"
    endif
    return "form=" + tex.GetFormID()
EndFunction

; ── Eye glow ────────────────────────────────────────────────────────────────

; Emissive color (key 0) and multiple (key 1) only. Do not set a glow-map texture override: on FaceGen
; eye materials that crashes Community Shaders (TruePBR SetupMaterial). Newest instance wins.

Function _startEyeGlow(Actor target, float fade, float releaseDelay = 0.0)
    bool shown = _eyeGlowShown(target)
    if shown
        _findEyeNodes(target, "eyeglow")
    endif
    _clearEyeGlowRamp(target)
    string listKey = KEY_PREFIX + "eyeglow.nodes"
    string movingKey = KEY_PREFIX + "eyeglow.moving"
    int n = StorageUtil.StringListCount(target, listKey)
    if n <= 0 && !shown
        return
    endif
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, listKey, i)
        string nodeKey = _eyeNodeKey("eyeglow", node)
        StorageUtil.SetIntValue(target, nodeKey + ".from", StorageUtil.GetIntValue(target, nodeKey + ".cur"))
        StorageUtil.SetIntValue(target, nodeKey + ".to", _eyeGlowColorGoal(target, nodeKey))
        StorageUtil.SetFloatValue(target, nodeKey + ".fromm", StorageUtil.GetFloatValue(target, nodeKey + ".curm", 1.0))
        StorageUtil.SetFloatValue(target, nodeKey + ".tom", _eyeGlowMultGoal(target, nodeKey))
        StorageUtil.StringListAdd(target, movingKey, node, false)
        i += 1
    endwhile
    if n <= 0
        return
    endif
    if !shown && releaseDelay > 0.0
        _beginRamp(target, "eyeglow", fade, releaseDelay)
        return
    endif
    if fade <= 0.0
        _finishEyeGlow(target)
        return
    endif
    _beginRamp(target, "eyeglow", fade)
EndFunction

bool Function _stepEyeGlow(Actor target, float now)
    float eased = _rampProgress(target, "eyeglow", now)
    if eased < 0.0
        return false
    endif
    if eased >= 1.0
        _finishEyeGlow(target)
        return false
    endif
    if eased <= 0.0 || !target.Is3DLoaded()
        return true
    endif
    bool isFemale = _isFemale(target)
    string movingKey = KEY_PREFIX + "eyeglow.moving"
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, movingKey, i)
        string nodeKey = _eyeNodeKey("eyeglow", node)
        int color = _blendColor(StorageUtil.GetIntValue(target, nodeKey + ".from"), StorageUtil.GetIntValue(target, nodeKey + ".to"), eased)
        float fromm = StorageUtil.GetFloatValue(target, nodeKey + ".fromm", 1.0)
        float tom = StorageUtil.GetFloatValue(target, nodeKey + ".tom", 1.0)
        float mult = fromm + (tom - fromm) * eased
        StorageUtil.SetIntValue(target, nodeKey + ".cur", color)
        StorageUtil.SetFloatValue(target, nodeKey + ".curm", mult)
        _applyEyeGlowNode(target, isFemale, node, color, mult, false)
        i += 1
    endwhile
    return true
EndFunction

Function _finishEyeGlow(Actor target)
    bool isFemale = _isFemale(target)
    string movingKey = KEY_PREFIX + "eyeglow.moving"
    string applied = ""
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string node = StorageUtil.StringListGet(target, movingKey, i)
        string nodeKey = _eyeNodeKey("eyeglow", node)
        int goal = StorageUtil.GetIntValue(target, nodeKey + ".to")
        float mult = StorageUtil.GetFloatValue(target, nodeKey + ".tom", 1.0)
        StorageUtil.SetIntValue(target, nodeKey + ".cur", goal)
        StorageUtil.SetFloatValue(target, nodeKey + ".curm", mult)
        _applyEyeGlowNode(target, isFemale, node, goal, mult, true)
        if _eyeGlowShown(target)
            applied += " " + node + "=#" + _hex(goal) + "@" + mult
        endif
        i += 1
    endwhile
    NiOverride.ApplyNodeOverrides(target)
    if !_eyeGlowShown(target)
        i = n
        while i > 0
            i -= 1
            _forgetEyeGlowNode(target, StorageUtil.StringListGet(target, movingKey, i), isFemale)
        endwhile
        StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "eyeglow.check")
    endif
    _clearEyeGlowRamp(target)
    if applied == ""
        applied = " none"
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] eye glow on " + _actorName(target) + ":" + applied)
EndFunction

Function _clearEyeGlowRamp(Actor target)
    string movingKey = KEY_PREFIX + "eyeglow.moving"
    int i = StorageUtil.StringListCount(target, movingKey)
    while i > 0
        i -= 1
        string nodeKey = _eyeNodeKey("eyeglow", StorageUtil.StringListGet(target, movingKey, i))
        StorageUtil.UnsetIntValue(target, nodeKey + ".from")
        StorageUtil.UnsetIntValue(target, nodeKey + ".to")
        StorageUtil.UnsetFloatValue(target, nodeKey + ".fromm")
        StorageUtil.UnsetFloatValue(target, nodeKey + ".tom")
    endwhile
    StorageUtil.StringListClear(target, movingKey)
    _endRamp(target, "eyeglow")
EndFunction

Function _applyEyeGlowNode(Actor target, bool isFemale, string node, int color, float mult, bool persist)
    ; Never set glow-map (key 9 index 3) — that crashed Community Shaders on FaceGen eyes.
    NiOverride.AddNodeOverrideInt(target, isFemale, node, 0, -1, color, persist)
    NiOverride.AddNodeOverrideFloat(target, isFemale, node, 1, -1, mult, persist)
EndFunction

; Strip every NiOverride key we may have put on eye nodes (tint 7, emissive 0/1, glow-map 9/3, diffuse 9/0).
; Also soft-resets the eye TextureSet when Papyrus Extender is present. Walks nearby actors after load —
; Sera was crashing with overrides that never sat on our ACTOR_LIST.
Function _clearEyeScrubTexDone()
    StorageUtil.UnsetIntValue(PlayerRef, KEY_PREFIX + "eyescrub.texdone")
    int i = StorageUtil.FormListCount(self, ACTOR_LIST)
    while i > 0
        i -= 1
        Actor target = StorageUtil.FormListGet(self, ACTOR_LIST, i) as Actor
        if target != None
            StorageUtil.UnsetIntValue(target, KEY_PREFIX + "eyescrub.texdone")
        endif
    endwhile
EndFunction

Function _scrubEyeOverridesAll()
    int cleared = 0
    int checked = 0
    if _scrubEyeOverridesActor(PlayerRef)
        cleared += 1
    endif
    checked += 1
    int i = StorageUtil.FormListCount(self, ACTOR_LIST)
    while i > 0
        i -= 1
        Actor target = StorageUtil.FormListGet(self, ACTOR_LIST, i) as Actor
        if target != None && target != PlayerRef
            checked += 1
            if _scrubEyeOverridesActor(target)
                cleared += 1
            endif
        endif
    endwhile
    MTF_MainQuest host = _host()
    if host != None
        int t = host.GetTrackedCount()
        while t > 0
            t -= 1
            Actor tracked = host.GetTrackedAt(t)
            if tracked != None
                checked += 1
                if _scrubEyeOverridesActor(tracked)
                    cleared += 1
                endif
            endif
        endwhile
    endif
    if _hasPapyrusExtender() && PlayerRef != None
        ObjectReference[] nearby = PO3_SKSEFunctions.FindAllReferencesOfFormType(PlayerRef, 62, 10000.0)
        if nearby != None
            int n = nearby.Length
            int k = 0
            while k < n
                Actor a = nearby[k] as Actor
                if a != None
                    checked += 1
                    if _scrubEyeOverridesActor(a)
                        cleared += 1
                    endif
                endif
                k += 1
            endwhile
        endif
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] eye scrub: checked " + checked + ", cleared " + cleared)
EndFunction

bool Function _scrubEyeOverridesActor(Actor target)
    if target == None
        return false
    endif
    bool isFemale = _isFemale(target)
    bool scrubbed = false
    ActorBase base = target.GetLeveledActorBase()
    if base != None
        int i = base.GetNumHeadParts()
        while i > 0
            i -= 1
            HeadPart part = base.GetNthHeadPart(i)
            if part != None && part.GetType() == 2
                if _scrubEyeNodeOverrides(target, isFemale, part.GetPartName())
                    scrubbed = true
                endif
            endif
        endwhile
    endif
    if _scrubEyeNodeOverrides(target, isFemale, "Eyes")
        scrubbed = true
    endif
    string glowList = KEY_PREFIX + "eyeglow.nodes"
    int n = StorageUtil.StringListCount(target, glowList)
    int k = 0
    while k < n
        if _scrubEyeNodeOverrides(target, isFemale, StorageUtil.StringListGet(target, glowList, k))
            scrubbed = true
        endif
        k += 1
    endwhile
    string tintList = KEY_PREFIX + "eyetint.nodes"
    n = StorageUtil.StringListCount(target, tintList)
    k = 0
    while k < n
        if _scrubEyeNodeOverrides(target, isFemale, StorageUtil.StringListGet(target, tintList, k))
            scrubbed = true
        endif
        k += 1
    endwhile
    if scrubbed && target.Is3DLoaded()
        NiOverride.ApplyNodeOverrides(target)
    endif
    ; One soft reset per actor per scrub window when no Texture effect is active (corrupted live material).
    string texDone = KEY_PREFIX + "eyescrub.texdone"
    if target.Is3DLoaded() && _hasPapyrusExtender() && !StorageUtil.HasIntValue(target, texDone) && !StorageUtil.HasFormValue(target, KEY_PREFIX + "eyestex.cur")
        TextureSet own = PO3_SKSEFunctions.GetHeadPartTextureSet(target, 2)
        if own != None
            target.SetEyeTexture(own)
            StorageUtil.SetIntValue(target, texDone, 1)
            scrubbed = true
        endif
    endif
    if scrubbed
        Debug.Trace("[MTF_Plugin_RaceMenu] eye scrub: cleared overrides on " + _actorName(target))
    endif
    return scrubbed
EndFunction

bool Function _scrubEyeNodeOverrides(Actor target, bool isFemale, string node)
    if node == ""
        return false
    endif
    bool scrubbed = false
    if NiOverride.HasNodeOverride(target, isFemale, node, 9, 3)
        NiOverride.RemoveNodeOverride(target, isFemale, node, 9, 3)
        scrubbed = true
    endif
    if NiOverride.HasNodeOverride(target, isFemale, node, 9, 0)
        NiOverride.RemoveNodeOverride(target, isFemale, node, 9, 0)
        scrubbed = true
    endif
    ; Leave emissive alone while Eye glow owns it.
    if !_eyeGlowShown(target)
        if NiOverride.HasNodeOverride(target, isFemale, node, 0, -1)
            NiOverride.RemoveNodeOverride(target, isFemale, node, 0, -1)
            scrubbed = true
        endif
        if NiOverride.HasNodeOverride(target, isFemale, node, 1, -1)
            NiOverride.RemoveNodeOverride(target, isFemale, node, 1, -1)
            scrubbed = true
        endif
    endif
    ; Leave key 7 alone while Eye tint owns it.
    if !_eyesTintShown(target) && NiOverride.HasNodeOverride(target, isFemale, node, 7, -1)
        NiOverride.RemoveNodeOverride(target, isFemale, node, 7, -1)
        scrubbed = true
    endif
    return scrubbed
EndFunction

Function _forgetEyeGlowVisual(Actor target)
    _clearEyeGlowRamp(target)
    bool isFemale = _isFemale(target)
    string listKey = KEY_PREFIX + "eyeglow.nodes"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        _forgetEyeGlowNode(target, StorageUtil.StringListGet(target, listKey, i), isFemale)
    endwhile
    StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "eyeglow.check")
EndFunction

Function _repairEyeGlow(Actor target)
    bool isFemale = _isFemale(target)
    string listKey = KEY_PREFIX + "eyeglow.nodes"
    int i = StorageUtil.StringListCount(target, listKey)
    while i > 0
        i -= 1
        string node = StorageUtil.StringListGet(target, listKey, i)
        string nodeKey = _eyeNodeKey("eyeglow", node)
        if _eyeGlowShown(target) && NetImmerse.HasNode(target, node, false)
            int want = StorageUtil.GetIntValue(target, nodeKey + ".cur")
            float wantm = StorageUtil.GetFloatValue(target, nodeKey + ".curm", 1.0)
            int live = _rgb(NiOverride.GetNodePropertyInt(target, false, node, 0, -1))
            float livem = NiOverride.GetNodePropertyFloat(target, false, node, 1, -1)
            float diff = wantm - livem
            if diff < 0.0
                diff = -diff
            endif
            if !_closeColor(want, live) || diff > 0.05
                _applyEyeGlowNode(target, isFemale, node, want, wantm, true)
                Debug.Trace("[MTF_Plugin_RaceMenu] eye glow on " + _actorName(target) + ": put back " + node + "=#" + _hex(want) + "@" + wantm)
            endif
        endif
    endwhile
EndFunction

bool Function _eyeGlowShown(Actor target)
    return StorageUtil.StringListCount(target, KEY_PREFIX + "eyeglow.instances") > 0
EndFunction

int Function _eyeGlowColorGoal(Actor target, string nodeKey)
    if !_eyeGlowShown(target)
        return StorageUtil.GetIntValue(target, nodeKey)
    endif
    string listKey = KEY_PREFIX + "eyeglow.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    return StorageUtil.GetIntValue(target, StorageUtil.StringListGet(target, listKey, n - 1))
EndFunction

float Function _eyeGlowMultGoal(Actor target, string nodeKey)
    if !_eyeGlowShown(target)
        return StorageUtil.GetFloatValue(target, nodeKey + ".origm", 1.0)
    endif
    string listKey = KEY_PREFIX + "eyeglow.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    return StorageUtil.GetFloatValue(target, StorageUtil.StringListGet(target, listKey, n - 1) + ".mult", 10.0)
EndFunction

Function _forgetEyeGlowNode(Actor target, string node, bool isFemale)
    string nodeKey = _eyeNodeKey("eyeglow", node)
    if StorageUtil.GetIntValue(target, nodeKey + ".kept0") == 0
        NiOverride.RemoveNodeOverride(target, isFemale, node, 0, -1)
    endif
    if StorageUtil.GetIntValue(target, nodeKey + ".kept1") == 0
        NiOverride.RemoveNodeOverride(target, isFemale, node, 1, -1)
    endif
    ; Always clear slot-3 glow-map overrides from 0.3.0; never keep them.
    NiOverride.RemoveNodeOverride(target, isFemale, node, 9, 3)
    StorageUtil.UnsetIntValue(target, nodeKey)
    StorageUtil.UnsetIntValue(target, nodeKey + ".cur")
    StorageUtil.UnsetFloatValue(target, nodeKey + ".curm")
    StorageUtil.UnsetFloatValue(target, nodeKey + ".origm")
    StorageUtil.UnsetIntValue(target, nodeKey + ".kept0")
    StorageUtil.UnsetIntValue(target, nodeKey + ".kept1")
    StorageUtil.UnsetIntValue(target, nodeKey + ".kept9")
    StorageUtil.UnsetIntValue(target, nodeKey + ".from")
    StorageUtil.UnsetIntValue(target, nodeKey + ".to")
    StorageUtil.UnsetFloatValue(target, nodeKey + ".fromm")
    StorageUtil.UnsetFloatValue(target, nodeKey + ".tom")
    StorageUtil.StringListRemove(target, KEY_PREFIX + "eyeglow.nodes", node, true)
EndFunction

; Eye head parts are type 2. Node name is the part's editor ID; "Eyes" is a common mesh fallback.
bool Function _findEyeNodes(Actor target, string kind)
    bool added = _findHeadPartEyes(target, kind)
    if target.Is3DLoaded() && _addEyeNode(target, kind, "Eyes")
        added = true
    endif
    return added
EndFunction

bool Function _findHeadPartEyes(Actor target, string kind)
    ActorBase base = target.GetLeveledActorBase()
    if base == None
        return false
    endif
    bool added = false
    int i = base.GetNumHeadParts()
    while i > 0
        i -= 1
        HeadPart part = base.GetNthHeadPart(i)
        if part != None && part.GetType() == 2
            if _addEyeNode(target, kind, part.GetPartName())
                added = true
            endif
        endif
    endwhile
    return added
EndFunction

bool Function _addEyeNode(Actor target, string kind, string node)
    string listKey = KEY_PREFIX + kind + ".nodes"
    if node == "" || StorageUtil.StringListFind(target, listKey, node) >= 0
        return false
    endif
    if target.Is3DLoaded() && !NetImmerse.HasNode(target, node, false)
        return false
    endif
    string nodeKey = _eyeNodeKey(kind, node)
    bool isFemale = _isFemale(target)
    if kind == "eyeglow"
        int orig = 0
        float origm = 1.0
        if NiOverride.HasNodeOverride(target, isFemale, node, 0, -1)
            orig = _rgb(NiOverride.GetNodeOverrideInt(target, isFemale, node, 0, -1))
            StorageUtil.SetIntValue(target, nodeKey + ".kept0", 1)
        elseif target.Is3DLoaded()
            orig = _rgb(NiOverride.GetNodePropertyInt(target, false, node, 0, -1))
        endif
        if NiOverride.HasNodeOverride(target, isFemale, node, 1, -1)
            origm = NiOverride.GetNodeOverrideFloat(target, isFemale, node, 1, -1)
            StorageUtil.SetIntValue(target, nodeKey + ".kept1", 1)
        elseif target.Is3DLoaded()
            origm = NiOverride.GetNodePropertyFloat(target, false, node, 1, -1)
            if origm <= 0.0
                origm = 1.0
            endif
        endif
        ; Clear a leftover 0.3.0 glow-map override before remembering emissive state.
        if NiOverride.HasNodeOverride(target, isFemale, node, 9, 3)
            NiOverride.RemoveNodeOverride(target, isFemale, node, 9, 3)
        endif
        StorageUtil.SetIntValue(target, nodeKey, orig)
        StorageUtil.SetIntValue(target, nodeKey + ".cur", orig)
        StorageUtil.SetFloatValue(target, nodeKey + ".origm", origm)
        StorageUtil.SetFloatValue(target, nodeKey + ".curm", origm)
    else
        int orig = 0xFFFFFF
        if NiOverride.HasNodeOverride(target, isFemale, node, 7, -1)
            orig = _rgb(NiOverride.GetNodeOverrideInt(target, isFemale, node, 7, -1))
            StorageUtil.SetIntValue(target, nodeKey + ".kept", 1)
        elseif target.Is3DLoaded()
            int live = _rgb(NiOverride.GetNodePropertyInt(target, false, node, 7, -1))
            if live != 0
                orig = live
            endif
        endif
        StorageUtil.SetIntValue(target, nodeKey, orig)
        StorageUtil.SetIntValue(target, nodeKey + ".cur", orig)
    endif
    StorageUtil.StringListAdd(target, listKey, node, false)
    return true
EndFunction

string Function _eyeNodeKey(string kind, string node)
    return KEY_PREFIX + kind + ".node." + node
EndFunction

; ── Body shapes ─────────────────────────────────────────────────────────────

; Starts each slider from its value right now, so a change mid-transition carries on smoothly. Only sliders
; that change are stepped.
Function _startShapes(Actor target, float fade)
    string[] sliders = _sliderNames()
    float[] goals = _shapeTargets(target, sliders)
    string movingKey = KEY_PREFIX + "shape.moving"
    _clearShapeRamp(target)
    if fade <= 0.0
        int s = 0
        while s < sliders.Length
            _setMorph(target, sliders[s], goals[s])
            s += 1
        endwhile
        NiOverride.UpdateModelWeight(target)
        _logMorphs(target, sliders)
        return
    endif
    int i = 0
    while i < sliders.Length
        float from = NiOverride.GetBodyMorph(target, sliders[i], NI_KEY)
        if from != goals[i]
            StorageUtil.SetFloatValue(target, KEY_PREFIX + "shape.from." + sliders[i], from)
            StorageUtil.SetFloatValue(target, KEY_PREFIX + "shape.to." + sliders[i], goals[i])
            StorageUtil.StringListAdd(target, movingKey, sliders[i], false)
        endif
        i += 1
    endwhile
    if StorageUtil.StringListCount(target, movingKey) > 0
        _beginRamp(target, "shape", fade)
    endif
EndFunction

bool Function _stepShapes(Actor target, float now)
    float eased = _rampProgress(target, "shape", now)
    if eased < 0.0
        return false
    endif
    string movingKey = KEY_PREFIX + "shape.moving"
    int n = StorageUtil.StringListCount(target, movingKey)
    int i = 0
    while i < n
        string slider = StorageUtil.StringListGet(target, movingKey, i)
        float from = StorageUtil.GetFloatValue(target, KEY_PREFIX + "shape.from." + slider)
        float goal = StorageUtil.GetFloatValue(target, KEY_PREFIX + "shape.to." + slider)
        _setMorph(target, slider, from + (goal - from) * eased)
        i += 1
    endwhile
    NiOverride.UpdateModelWeight(target)
    if eased < 1.0
        return true
    endif
    _clearShapeRamp(target)
    _logMorphs(target, _sliderNames())
    return false
EndFunction

Function _clearShapeRamp(Actor target)
    string movingKey = KEY_PREFIX + "shape.moving"
    int i = StorageUtil.StringListCount(target, movingKey)
    while i > 0
        i -= 1
        string slider = StorageUtil.StringListGet(target, movingKey, i)
        StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "shape.from." + slider)
        StorageUtil.UnsetFloatValue(target, KEY_PREFIX + "shape.to." + slider)
    endwhile
    StorageUtil.StringListClear(target, movingKey)
    _endRamp(target, "shape")
EndFunction

Function _setMorph(Actor target, string slider, float value)
    if value > 0.0001 || value < -0.0001
        NiOverride.SetBodyMorph(target, slider, NI_KEY, value)
    else
        NiOverride.ClearBodyMorph(target, slider, NI_KEY)
    endif
EndFunction

Function _logMorphs(Actor target, string[] sliders)
    string applied = ""
    int i = 0
    while i < sliders.Length
        float value = NiOverride.GetBodyMorph(target, sliders[i], NI_KEY)
        if value != 0.0
            applied += " " + sliders[i] + "=" + value
        endif
        i += 1
    endwhile
    if applied == ""
        applied = " none"
    endif
    Debug.Trace("[MTF_Plugin_RaceMenu] body morphs on " + _actorName(target) + ":" + applied)
EndFunction

; Each slider gets the strongest value any shown instance asks for, so stacked tiers don't add up past
; what one tier at full strength would do. Morph values are slider fractions: 1.0 is 100 in BodySlide.
float[] Function _shapeTargets(Actor target, string[] sliders)
    string listKey = KEY_PREFIX + "shape.instances"
    int n = StorageUtil.StringListCount(target, listKey)
    float[] values = Utility.CreateFloatArray(sliders.Length)
    int i = 0
    while i < n
        int packed = StorageUtil.GetIntValue(target, StorageUtil.StringListGet(target, listKey, i))
        int shape = packed / 1000
        float strength = (packed % 1000) as float / 100.0
        int s = 0
        while s < sliders.Length
            float value = _shapeWeight(shape, sliders[s]) * strength
            if value > values[s]
                values[s] = value
            endif
            s += 1
        endwhile
        i += 1
    endwhile
    return values
EndFunction

; Every CBBE 3BA slider any shape in _shapeWeight uses. A slider missing here is never set.
string[] Function _sliderNames() global
    string[] names = new string[46]
    names[0] = "MuscleAbs"
    names[1] = "MuscleArms"
    names[2] = "MuscleBack_v2"
    names[3] = "MuscleButt"
    names[4] = "MuscleLegs"
    names[5] = "MusclePecs"
    names[6] = "MuscleMoreAbs_v2"
    names[7] = "MuscleMoreArms_v2"
    names[8] = "MuscleMoreLegs_v2"
    names[9] = "Breasts"
    names[10] = "BreastsSmall"
    names[11] = "BreastPerkiness"
    names[12] = "PushUp"
    names[13] = "BreastGravity2"
    names[14] = "Butt"
    names[15] = "BigButt"
    names[16] = "ButtSmall"
    names[17] = "RoundAss"
    names[18] = "AppleCheeks"
    names[19] = "Hips"
    names[20] = "HipUpperWidth"
    names[21] = "Thighs"
    names[22] = "ThighFBThicc_v2"
    names[23] = "ThighOutsideThicc_v2"
    names[24] = "SlimThighs"
    names[25] = "LegsThin"
    names[26] = "ButtNarrow_v2"
    names[27] = "ChubbyArms"
    names[28] = "ChubbyButt"
    names[29] = "ChubbyLegs"
    names[30] = "ChubbyWaist"
    names[31] = "BigBelly"
    names[32] = "PregnancyBelly"
    names[33] = "NipplePerkiness"
    names[34] = "ButtSaggy_v2"
    names[35] = "ButtUnderFold"
    names[36] = "NippleLength"
    names[37] = "HipNarrow_v2"
    ; TNG male genitals
    names[38] = "Length"
    names[39] = "Thickness"
    names[40] = "Head"
    ; TNG ERF Futanari addon (the old SOS slider names)
    names[41] = "SOS - SchlongLength"
    names[42] = "SOS - SchlongGirth"
    names[43] = "SOS - GlansSize"
    names[44] = "SOS - BallsSize"
    names[45] = "SOS - BallsSmall"
    return names
EndFunction

; Indexes match _shapeWeight.
int Function _shapeIndex(string shapeId) global
    if shapeId == "muscular"
        return 0
    elseif shapeId == "bust"
        return 1
    elseif shapeId == "bust_small"
        return 2
    elseif shapeId == "bust_perky"
        return 3
    elseif shapeId == "bust_saggy"
        return 4
    elseif shapeId == "butt_big"
        return 5
    elseif shapeId == "butt_small"
        return 6
    elseif shapeId == "butt_round"
        return 7
    elseif shapeId == "hips_wide"
        return 8
    elseif shapeId == "thighs_thick"
        return 9
    elseif shapeId == "slender"
        return 10
    elseif shapeId == "chubby"
        return 11
    elseif shapeId == "pregnant"
        return 12
    elseif shapeId == "nipples_perky"
        return 13
    elseif shapeId == "older"
        return 14
    elseif shapeId == "younger"
        return 15
    elseif shapeId == "schlong_long"
        return 16
    elseif shapeId == "schlong_thick"
        return 17
    elseif shapeId == "glans_big"
        return 18
    elseif shapeId == "balls_big"
        return 19
    elseif shapeId == "hips_narrow"
        return 20
    elseif shapeId == "thighs_thin"
        return 21
    elseif shapeId == "balls_small"
        return 22
    endif
    return -1
EndFunction

; How far a shape at full strength moves a slider: 1.0 is 100 in BodySlide. Papyrus string
; comparison ignores case.
float Function _shapeWeight(int shape, string slider) global
    if shape == 0 ; muscular
        if slider == "MuscleAbs" || slider == "MuscleArms" || slider == "MuscleBack_v2" || slider == "MuscleButt" || slider == "MuscleLegs" || slider == "MusclePecs"
            return 1.0
        elseif slider == "MuscleMoreAbs_v2" || slider == "MuscleMoreArms_v2" || slider == "MuscleMoreLegs_v2"
            return 0.5
        endif
    elseif shape == 1 ; bust
        if slider == "Breasts"
            return 1.0
        endif
    elseif shape == 2 ; bust_small
        if slider == "BreastsSmall"
            return 1.0
        endif
    elseif shape == 3 ; bust_perky
        if slider == "BreastPerkiness"
            return 1.0
        elseif slider == "PushUp"
            return 0.5
        endif
    elseif shape == 4 ; bust_saggy
        if slider == "BreastGravity2"
            return 1.0
        endif
    elseif shape == 5 ; butt_big
        if slider == "Butt"
            return 1.0
        elseif slider == "BigButt"
            return 0.5
        endif
    elseif shape == 6 ; butt_small
        if slider == "ButtSmall"
            return 1.0
        endif
    elseif shape == 7 ; butt_round
        if slider == "RoundAss"
            return 1.0
        elseif slider == "AppleCheeks"
            return 0.5
        endif
    elseif shape == 8 ; hips_wide
        if slider == "Hips"
            return 1.0
        elseif slider == "HipUpperWidth"
            return 0.5
        endif
    elseif shape == 9 ; thighs_thick
        if slider == "Thighs"
            return 1.0
        elseif slider == "ThighFBThicc_v2" || slider == "ThighOutsideThicc_v2"
            return 0.5
        endif
    elseif shape == 10 ; slender
        if slider == "SlimThighs"
            return 1.0
        elseif slider == "LegsThin" || slider == "ButtNarrow_v2"
            return 0.5
        endif
    elseif shape == 11 ; chubby
        if slider == "ChubbyArms" || slider == "ChubbyButt" || slider == "ChubbyLegs" || slider == "ChubbyWaist"
            return 1.0
        elseif slider == "BigBelly"
            return 0.5
        endif
    elseif shape == 12 ; pregnant
        if slider == "PregnancyBelly"
            return 1.0
        endif
    elseif shape == 13 ; nipples_perky
        if slider == "NipplePerkiness"
            return 1.0
        elseif slider == "NippleLength"
            return 0.5
        endif
    elseif shape == 14 ; older
        if slider == "BreastGravity2" || slider == "ButtSaggy_v2"
            return 1.0
        elseif slider == "ButtUnderFold"
            return 0.5
        endif
    elseif shape == 15 ; younger
        if slider == "BreastPerkiness"
            return 1.0
        elseif slider == "NipplePerkiness"
            return 0.5
        endif
    elseif shape == 16 ; schlong_long
        if slider == "Length" || slider == "SOS - SchlongLength"
            return 1.0
        endif
    elseif shape == 17 ; schlong_thick
        if slider == "Thickness" || slider == "SOS - SchlongGirth"
            return 1.0
        endif
    elseif shape == 18 ; glans_big
        if slider == "Head" || slider == "SOS - GlansSize"
            return 1.0
        endif
    elseif shape == 19 ; balls_big
        if slider == "SOS - BallsSize"
            return 1.0
        endif
    elseif shape == 20 ; hips_narrow
        if slider == "HipNarrow_v2"
            return 1.0
        endif
    elseif shape == 21 ; thighs_thin
        if slider == "SlimThighs"
            return 1.0
        elseif slider == "LegsThin"
            return 0.5
        endif
    elseif shape == 22 ; balls_small
        if slider == "SOS - BallsSmall"
            return 1.0
        endif
    endif
    return 0.0
EndFunction

int Function _clampInt(int value, int low, int high) global
    if value < low
        return low
    elseif value > high
        return high
    endif
    return value
EndFunction

string Function _instanceKey(string eid, int slot, int effectIdx)
    return KEY_PREFIX + eid + "." + slot + "." + effectIdx
EndFunction
