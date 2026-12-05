# Changelog

## 0.3.11

- Eye texture Look menu is a flat list of vanilla/Dawnguard TextureSets across races (human, orc, elves, Khajiit, Argonian). Pick a look that matches the eye mesh.

## 0.3.10

- Removed the post-load eye override scrub (nearby actors, key 7 / glow-map / soft texture reset). Eye texture and Eye glow only manage their own state.

## 0.3.9

- Removed **Eye tint** entirely (NiOverride key 7 on FaceGen eyes crashes Community Shaders). Leftover tint overrides are still scrubbed on load. Eye texture and Eye glow remain.

## 0.3.8

- Re-enabled **Eye glow** (emissive color + intensity only; no glow-map). Eye tint stays disabled. Test with Community Shaders — tint already crashes on FaceGen NiOverride.

## 0.3.7

- Disabled **Eye tint** again: NiOverride key 7 on FaceGen eyes still crashes Community Shaders instantly. Eye texture stays live; Eye glow stays disabled.

## 0.3.6

- Re-enabled **Eye tint** (NiOverride key 7). Can stack with Eye texture; tint is reapplied after a texture swap. Eye glow stays disabled.

## 0.3.5

- Split Eye color into **Eye texture** (live) and **Eye tint** (disabled). Eye glow stays disabled. Texture params are now Look + Transition only.

## 0.3.4

- Re-enabled Eye color Texture mode only (`Actor.SetEyeTexture` + Papyrus Extender). Tint and Eye glow stay disabled (NiOverride / Community Shaders crash).

## 0.3.3

- Eye color and Eye glow are both disabled. Scrub now walks nearby actors (not only our list), clears tint/emissive/glow-map overrides on eye nodes, soft-resets eye textures once via Papyrus Extender, and repeats for ~12s after load so late-loaded NPCs like followers are caught before Community Shaders draws them.

## 0.3.2

- Eye glow is disabled for now: any NiOverride on FaceGen eyes (glow-map or emissive) can crash Community Shaders TruePBR, and a leftover 0.3.0 override in the RaceMenu co-save kept crashing on load. Overrides are scrubbed on register/load without waiting for 3D, and the effect no longer writes new ones.

## 0.3.1

- Fixed a crash with Community Shaders: Eye glow no longer sets a glow-map texture override on FaceGen eye materials (that left TruePBR reading a bad pointer). Emissive color and intensity still apply; leftover 0.3.0 glow-map overrides are stripped on load.

## 0.3.0

- New Eye color effect: Tint multiplies the iris any color (RaceMenu only), or Texture swaps a curated vanilla / Dawnguard look (needs powerofthree's Papyrus Extender). Both use Transition; Texture waits then swaps at once. Newest tier wins, with the same short hold between gradient tiers as hair.
- New Eye glow effect: emissive color and intensity on the eye nodes. Same stacking, transitions and release delay as the other color effects.

## 0.2.0

- New Hair color effect: tints the actor's hair any color while a tier shows, with a gradual transition. Their own color comes back when the tier stops, and the console reset undoes it too. Works on KS Hairdos SMP wigs, and puts the color back if a wig is re-equipped or hair physics reset it.
- Both hair effects carry straight from one tier's color to the next, as in gradient tiers, without flashing the hair's own color in between. When the last hair tier stops, the hair holds its color for about 1.5 seconds before going back.
- New Hair color (any wig) effect: the same tint through powerofthree's Papyrus Extender, which reaches every part drawn as hair, so it works on any wig. Needs powerofthree's Papyrus Extender.
- Log lines name the player instead of leaving the name blank.
- Fixed effects never applying again after the plugin was disabled for a session and then re-enabled. Changes left from then are undone on the next load, and tiers still showing apply again. The console reset now also reaches every NPC MTF tracks.
- Fixed no effects applying at all in a save that went through an uninstall and reinstall: MTF kept calling a leftover copy of the plugin that did nothing. The plugin takes that copy's place on the next load.

## 0.1.0

- First release: the Actor scale effect, and the Body shape effect with 23 CBBE 3BA and TNG shapes, both with gradual transitions, and a console reset that undoes every change on the next load.
