# MTF fixes to make upstream

Bugs and missing features in Magic Tattoos Framework (MTF), found while building the connectors, Magic Tattoos UI and
Magic Tattoos Spellbook. Some have workarounds on our side, but fixing them in MTF helps every plugin, and the
workarounds can then go.

Checked against MTF v0.7.0 (`1df07d2`). Functions are in `source/scripts/MTF_MainQuest.psc` unless another file is named.

**Seen** means it happened in game. **From code** means it follows from reading the source and should be reproduced
before it's reported or fixed.

| # | Fix | Evidence | Worked around today |
|---|---|---|---|
| 1 | [NPC overlay slots count as full when only the top one is used](#1-npc-overlay-slots-count-as-full-when-only-the-top-one-is-used) | Seen | No |
| 2 | [Dead plugin copies block re-registration](#2-dead-plugin-copies-stay-in-the-registry-and-block-re-registration) | Seen | RaceMenu, Skyrim |
| 3 | [A lost plugin never registers again](#3-_registered-never-resets-so-a-lost-plugin-never-registers-again) | From code | RaceMenu, Skyrim |
| 4 | [Overlay counts are cached in the save forever](#4-overlay-counts-are-cached-in-the-save-forever) | Seen | UI |
| 5 | [Real-time timers are saved, but real time restarts](#5-real-time-timers-are-saved-but-real-time-restarts) | Seen (one of two) | UI (one of two) |
| 6 | [Effects are never undone if their plugin was missing](#6-effects-are-never-undone-if-their-plugin-was-missing) | Seen | RaceMenu, Skyrim |
| 7 | [Condition parameters are shared between evaluations](#7-condition-parameters-are-shared-between-evaluations) | From code | Partly, Skyrim |
| 8 | [Two presets on one actor share effect state](#8-two-presets-on-one-actor-share-effect-state) | From code | No |
| 9 | [NPC tattoos lose their pulse after a load or unload](#9-npc-tattoos-lose-their-pulse-after-a-load-or-unload) | From code | No |
| 10 | [Repacking can drop a tattoo for good](#10-repacking-can-drop-a-tattoo-for-good) | From code | No |

[Features](#features-that-would-remove-connector-code) and [smaller things](#smaller-things-noticed) follow.

---

## 1. NPC overlay slots count as full when only the top one is used

**Seen:** a follower with no tattoos had a dirt overlay in the last slot of every area (body, face, hands, feet).
Applying any tattoo failed with `-6` (no free overlay slots), although every other slot was empty.

**Cause:** `_findFirstFreeOverlaySlotNPC` scans from the top slot down and returns the index above the highest slot
that has a texture override. With the last slot in use, that index equals the slot count, so `AddAppliedPreset` sees no
room. The free slots below are never considered.

- `_compactAppliedPresets` uses the same scan. If dirt lands in the last slot after tattoos were applied, removing one
  preset leaves the others with nowhere to go, and they lose their visuals (see also [10](#10-repacking-can-drop-a-tattoo-for-good)).
- The scan only asks whether an override exists. A slot that was cleared by writing `overlays\default.dds` therefore
  counts as used.
- Lowering MTF's overlay start doesn't help, because it only applies to the player. Raising `iNumOverlays` may only
  help until the other mod moves its overlay to the new last slot.

**Fix in MTF:** keep stacking above the highest overlay when the preset fits there, so nothing changes for actors who
work today. When it doesn't fit, use the lowest run of free slots long enough for the preset:

```papyrus
; First slot of a free range of `want` slots, or -1 when there is none.
int Function _findFreeOverlayRangeNPC(Actor target, string area, int want)
    int total = _numOverlays(area)
    int top = _findFirstFreeOverlaySlotNPC(target, area)
    if top + want <= total
        return top
    endif
    int run = 0
    int i = 0
    while i < total
        if _isOverlaySlotUsed(target, area, i)
            run = 0
        else
            run += 1
            if run >= want
                return i - want + 1
            endif
        endif
        i += 1
    endwhile
    return -1
EndFunction
```

Points to get right:

- `_isOverlaySlotUsed` must be true for a slot whose texture is set and isn't `default.dds`, **and** for any slot inside
  another applied preset's stored base and layer range. A tier with fewer layers than its preset reserved leaves
  `default.dds` in the spare slots, so texture alone would hand out slots that belong to a preset.
- Reading the texture needs `NiOverride.GetNodeOverrideString`, which MTF's stub in `_deps/NiOverride.psc` doesn't declare.
- `AddAppliedPreset` works out the base before it knows `want`. Swap the order, and return `-7` instead of `-6` when
  some slots are free but no run is long enough.
- `_compactAppliedPresets` should search per preset instead of moving one floor upwards. Reset every stored base to `-1`
  first, so old ranges don't block the search, and store each new base before searching for the next preset.
- Slots above a tattoo draw over it, so in this case the dirt shows on top of the tattoo.

**Test:** on an NPC with only the last slot of an area used, apply a one-layer and a multi-layer preset, then remove the
first. The second should stay visible and the dirt should be untouched. Repeat with a used slot in the middle, and with
too few slots in a row.

**Workaround today:** clean the follower, apply the tattoos, and let the dirt come back.

## 2. Dead plugin copies stay in the registry and block re-registration

**Seen:** after the RaceMenu connector was uninstalled for a session and reinstalled, none of its effects applied,
on any actor, including live previews from the SKSE UI. MTF never called `onActivate` or `onTick` on it.

**Cause:** `MTF_MainQuest.registeredPlugins` held a copy of `MTF_Plugin_RaceMenu` whose quest no longer exists
(it logs as `[MTF_Plugin_RaceMenu <None>]`). The script object survives in the save and still answers
`GetPluginId()` with `proteux-mtf.racemenu`, so:

- `FindPluginIndex` / `FindPlugin` return the dead copy, and every dispatch goes to it. It has none of its
  properties (no `PlayerRef`), so it does nothing.
- `RegisterPlugin` sees the id as already registered and returns silently, so the live quest can never take its
  place. Nothing is logged.

**Fix in MTF:** in `FindPluginIndex`, skip entries whose owning form is gone, e.g. check
`(slot as Quest) != None` and that `slot.GetFormID() != 0`, or compare against a fresh `Game.GetFormFromFile` of
the plugin's quest. Better still, have `RegisterPlugin` replace an existing entry with the same id when the caller
is a different object, and log it. Also consider compacting `None` entries out of the registry on load (the
removed `MTF_Plugin_BaseExtended` left one at index 11 in the same save).

**Connector workaround to remove afterwards:** `_replaceStale` and `_checkRegistered` in `MTF_Plugin_RaceMenu.psc`
and `MTF_Plugin_Skyrim.psc`, which overwrite the stale registry slot with `self` on load and registration.

## 3. `_registered` never resets, so a lost plugin never registers again

**Cause:** `MTF_Plugin._tryRegister` returns at once when `_registered` is true. `_registered` lives in the save,
so if MTF's registry loses the plugin (or holds a dead copy, above), the `MTF_PluginKick` re-arm can't help.

**Fix in MTF:** in `_tryRegister`, check `host.FindPlugin(GetPluginId()) == self` instead of trusting the flag
alone, and register again when it isn't.

**Connector workaround to remove afterwards:** `_checkRegistered` in the same two scripts. The Sacrosanct and Wet
Function connectors don't have it, so they're still exposed to this and to 2.

## 4. Overlay counts are cached in the save forever

**Seen:** after raising `iNumOverlays` in `skee64.ini`, MTF kept returning `-6` on an existing save.

**Cause:** `_numOverlays` stores RaceMenu's counts in `_numOvBodyCache`, `_numOvFaceCache`, `_numOvHandCache` and
`_numOvFeetCache` the first time it runs. They're script variables, so they go into the save and are never read again.

**Fix in MTF:** set all four to `-1` on every game load, for example in `MTF_HitListener`'s `OnPlayerLoadGame`.

**UI workaround to remove afterwards:** `MtfBridge::ReadSlotUsage` in Magic Tattoos UI compares and corrects them.

## 5. Real-time timers are saved, but real time restarts

`Utility.GetCurrentRealTime` starts again at 0 each time the game launches. A saved time from a long session is then far
in the future.

- **Seen:** `_transitionEndRT`. After a load, `_applyPulse` faded the MCM preset in over the old session's remaining
  time, more than an hour, so it stayed invisible.
- **From code:** `_crossBlendStartRT`. If the game is saved during a cross-blend, `_crossBlendActive` is saved as true.
  After a restart, `now` stays below the saved start for as long as the old session lasted, and `OnUpdate` holds the
  player's tier until then.

**Fix in MTF:** on every load, set `_transitionEndRT` to `0.0` and `_crossBlendActive` and `_crossBlendInPhaseA` to
false. The next evaluation picks the right tier again.

**UI workaround to remove afterwards:** `MtfBridge::Refresh` resets `_transitionEndRT`. Nothing handles the cross-blend.

## 6. Effects are never undone if their plugin was missing

**Seen:** after a connector was disabled for a session and enabled again, its effects never applied again, and changes
from tiers that had since stopped stayed on.

**Cause:** when `ResolvePluginByKey` returns `None`, `_deactivateSlotEffectsForActor` skips the effect and forgets it.
The plugin never gets its `onDeactivate`. When it comes back it still has the effect recorded as active, so it ignores
the next `onActivate` as a duplicate.

**Fix in MTF:** when a deactivation can't be delivered, store it (actor, key, slot, effect index, preset, parameters)
and deliver it when a plugin with that id registers. A plugin whose data was lost with its script also needs a way to
apply its running effects again. The [`onRestore`](#onrestore-after-a-load) hook below covers that.

**Connector workaround to remove afterwards:** the install stamp and `HEAL_LIST` code in the RaceMenu and Skyrim
connectors (`_installId`, `_checkInstall`, `_keepForHeal`, `_sweep`, and the check at the top of `onTick`).

## 7. Condition parameters are shared between evaluations

**Cause:** `_checkOneCond` writes parameters 2 and 3 and every menu or text value to fixed `StorageUtil` keys on the main
quest, then calls the plugin's `checkCondition`, which reads them back with `GetEvalParam*`. That call can yield, so
another evaluation can overwrite the values before they're read. A tier could then be tested against another tier's
menu choice. v0.2.10 fixed the same race for effects by passing the values as arguments, but conditions still have it.

**Fix in MTF:** add a hook that receives everything, and have the default call the old one so existing plugins still work:

```papyrus
; MTF_Plugin.psc
bool Function checkConditionEx(Actor target, string cid, int p1, int p2, int p3, string s1, string s2, string s3)
    return checkCondition(target, p1, cid)
EndFunction
```

`_checkOneCond` keeps setting the shared values for older plugins and calls `checkConditionEx`.

**Connector workaround to remove afterwards:** *Just cast a spell* in `MTF_Plugin_Skyrim.psc` reads every value before
its first call that waits. That narrows the gap but can't close it.

## 8. Two presets on one actor share effect state

**Cause:** `MTF_Plugin_Base.psc` stores what a skill or resistance effect applied without the preset's name:

- The last chosen type is stored under `mtf.skill.last.<actor>.<slot>.<effect>` (and `mtf.resist.last...`). Two presets
  with such an effect in the same tier and position use the same key.
- The applied amount is stored per skill or resistance (`modify.skill.<skill>`). Two presets that change the same skill
  by different amounts replace each other's value instead of adding up, and removing one removes the change for both.

**Fix in MTF:** include the preset name in the per-effect key, store one amount per effect instance, and apply the total.
A helper in `MTF_Plugin` would give every plugin the same safe key:

```papyrus
string Function _fxInstanceKey(string eid, int slot, int effectIdx, string presetName)
    return GetPluginId() + "." + eid + "." + presetName + "." + slot + "." + effectIdx
EndFunction
```

**Our side:** fixed. All four connectors had the same flaw and now include `presetName` in their `_instanceKey`.

## 9. NPC tattoos lose their pulse after a load or unload

**Cause:** pulse, alpha, tint and glow are written every frame by the MTFPulse DLL from a list that isn't saved.

- After a load, `postLoadRedrawNow` rebuilds that list for the player only.
- When an NPC unloads, `_processTrackedActorOnce` removes them from it. `_onTrackedActorAttached` only clears the
  suspended flag.

`_applyPresetTierChange` adds an NPC back only when their tier changes, so until then the tattoo shouldn't pulse. Its
tint, glow and transparency may be wrong too, since MTF no longer writes those to RaceMenu's store.

**Fix in MTF:** after a load, and when a suspended NPC is attached again, redraw each of their presets at the stored tier
and call `_rosterAddOrUpdate` with `snapNow = true`, as `postLoadRedrawNow` does for the player.

**Test:** put a pulsing preset whose tier won't change on a follower. Save and reload, then separately leave and
re-enter their cell.

## 10. Repacking can drop a tattoo for good

**Cause:** when a preset doesn't fit, `_compactAppliedPresets` overwrites its stored layer count with the smaller
number, or with 0. That count is also the only record of how many layers the preset needs, so the tattoo stays cut off
or invisible after slots free up. The preset is still listed as applied, and nothing is logged.

**Fix in MTF:** work out the wanted count from the preset with `_computePresetReservedLayers` on each repack, and log
when one doesn't fit.

Two related gaps on the player:

- `OnUpdate` only checks the body for a moved start slot. If only the face, hands or feet base changes, stacked presets
  there aren't repacked.
- `AddAppliedPreset` never checks the player's slots for other mods' overlays, so a tattoo can overwrite one.

---

## Features that would remove connector code

### `onRestore` after a load

MTF doesn't tell plugins which effects are still running after a load. Anything the game doesn't save (shaders, actor
transparency, eye textures, `SetHairColor` tints) has to be put back by each plugin, so the RaceMenu and Skyrim
connectors each carry a load script and repair code in `onTick`.

**Add:** an `onRestore` hook with the same arguments as `onActivate`, called once per running effect after the post-load
freeze, for the player and each tracked NPC. For NPCs who aren't loaded yet, call it when they attach. The default does
nothing.

### Tell plugins when one tier hands over to another

MTF stops the old tier's effects before it starts the new tier's. A hair color or eye glow present in both tiers would
flash back to normal between them, so the RaceMenu connector holds the old value for 1.5 seconds
(`HAIR_RELEASE_DELAY`, `EYE_RELEASE_DELAY`) in case a new one follows.

**Add:** a way for `onDeactivate` to know the next tier, such as `_host().GetNextTier(target, presetName)`, or a hook
called once the change is finished. Plugins could then release at once when nothing follows.

### Record who applied a preset

The Skyrim connector's *Cast a spell* and *Cast an aura* need to know who put the tattoo on, for damage, aggro and
magicka. The Spellbook and the connector agree on their own key for it, `mtf.applier.<preset>` on the wearer. MTF doesn't
know about it, so it can outlive the preset when something else removes it.

**Add:** `AddAppliedPresetBy(target, name, applier)`, a `GetPresetApplier(target, name)` getter, and an optional applier
on the `MTF_ApplyPreset` event. Clear it in `_clearActorPresetState`. Keeping the existing key name would keep released
versions of our mods working.

---

## Smaller things noticed

- `RegisterPlugin` returns silently when the id is already registered. A `Trace` there would have made the
  above a five-minute diagnosis.
- `MTF_PluginKick` is sent on every evaluation. The interval, `updateInterval`, defaults to 0.1 s, while the comments
  still say 2 s. A plugin whose required mod isn't installed therefore runs `_resolveDeps` up to 10 times a second for
  the whole session. Send the kick every few seconds instead.
- `MTF_VERSION()` still returns `0.1.20` in v0.7.0, and `MTF_FrameworkReady` sends it, so other mods can't check for a
  version. Set it from the release.
- `_readyEmitted` is saved and never reset, so `MTF_FrameworkReady` is sent once per save rather than once per load.
- Effect hooks always receive `area` as 0, and `baseSlot` only looks at the body. An effect on a face, hands or feet
  tattoo gets the wrong slot.
- `SavePreset` starts with `JsonUtil.ClearAll`, which deletes keys other tools added to the preset, such as the UI's
  `mtfui_group` and `mtfui_gradient`. It should only replace its own keys.
- `docs/INTEGRATION_PLUGINS.md` shows the old four-argument effect hooks, which MTF never calls. See
  [Where MTF's guide is out of date](mtf-integration.md#where-mtfs-guide-is-out-of-date).
- `MTF_Plugin.psc` line 99, `host.registeredPlugins == None`, logs `Cannot cast from None to Form[]` when called
  from a load event. It's the known array-compare-with-None quirk; compare `pluginCount` or `_arraysReady` instead.
- Saves still reference `MTF_Plugin_BaseExtended` and `MTF_Plugin_BaseExtended_Load`, and the main quest's player
  alias still references `MTF_TestRunner`, which isn't shipped. Each load logs errors for them.
