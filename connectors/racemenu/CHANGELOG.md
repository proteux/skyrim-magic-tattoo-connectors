# Changelog

## 0.3.0

- New Eye color effect: Tint multiplies the iris any color (RaceMenu only), or Texture swaps a curated vanilla / Dawnguard look (needs powerofthree's Papyrus Extender). Both use Transition; Texture waits then swaps at once. Newest tier wins, with the same short hold between gradient tiers as hair.
- New Eye glow effect: emissive color and intensity on the eye nodes, with a shipped glow-map so the eye shader can light up. Same stacking, transitions and release delay as the other color effects.

## 0.2.0

- New Hair color effect: tints the actor's hair any color while a tier shows, with a gradual transition. Their own color comes back when the tier stops, and the console reset undoes it too. Works on KS Hairdos SMP wigs, and puts the color back if a wig is re-equipped or hair physics reset it.
- Both hair effects carry straight from one tier's color to the next, as in gradient tiers, without flashing the hair's own color in between. When the last hair tier stops, the hair holds its color for about 1.5 seconds before going back.
- New Hair color (any wig) effect: the same tint through powerofthree's Papyrus Extender, which reaches every part drawn as hair, so it works on any wig. Needs powerofthree's Papyrus Extender.
- Log lines name the player instead of leaving the name blank.
- Fixed effects never applying again after the plugin was disabled for a session and then re-enabled. Changes left from then are undone on the next load, and tiers still showing apply again. The console reset now also reaches every NPC MTF tracks.
- Fixed no effects applying at all in a save that went through an uninstall and reinstall: MTF kept calling a leftover copy of the plugin that did nothing. The plugin takes that copy's place on the next load.

## 0.1.0

- First release: the Actor scale effect, and the Body shape effect with 23 CBBE 3BA and TNG shapes, both with gradual transitions, and a console reset that undoes every change on the next load.
