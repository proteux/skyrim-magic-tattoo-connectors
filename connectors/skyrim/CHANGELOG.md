# Changelog

## 0.3.29

- Fix: two presets on the same actor with the same effect in the same tier and position no longer clash. The second one's effect was skipped, and removing either preset could stop the effect for both. Tattoos showing when you update keep working; if one was skipped because of this, it starts the next time its tier shows or its preset is applied again.

## 0.3.28

- New: Cast a spell and Cast an aura can cast Magic Tattoos Spellbook spells, so one tattoo can put on another. Pick them in Magic Tattoos UI 1.9.5 or later with Show awkward spells on. Two tattoos that cast each other can stay on forever.
- New: with a Spellbook spell, Cast a spell recasts after the duration set in the Spells tab. Cast an aura reaches anyone who comes into range within about a second, gives each of them the spell once per duration, and only spends magicka when it lands on someone.
- Fix: lasting spells such as Fear wait for their full duration before they're recast. They were being recast on their cast time, often twice a second, so presets that relied on that will hit less often, and someone who walks into an aura may wait for its next cast.
- Fix: Cast a spell and Cast an aura could stop casting for a long time after restarting the game.

## 0.3.25

- New: Held in hands — a weapon, shield, spell, or nothing equipped. With Weapon Drawn, tells a drawn weapon from raised fists.

## 0.3.24

- Fix: Paid by applier with no recorded applier (SKSE UI self-apply) charges the wearer, same as Paid by wearer. A dead recorded applier still pauses.

## 0.3.23

- New: Transparency — while shown, the actor is 0 to 100% see-through (still solid to the world). Several tiers: most transparent wins. Restores after a load.

## 0.3.22

- New: Cast a spell — any load-order spell while the tier shows, hits as hard as the applier's own cast.
- New: Cast an aura — same spells on targets in 1–50 m. Targets: Everyone / Allies / Enemies (default Allies); never the wearer. FnF at half strength
- New: Faction reaction nearby — a living target in range matching Everyone / Allies / Enemies
- New: Magicka Free / Paid by applier / Paid by wearer
- New: Damage, aggro, and kill credit go to the recorded applier (follower casting coming "soon").

## 0.2.1

- Fix: effects apply again after the plugin was disabled for a session and re-enabled; leftover changes undo on the next load.
- Fix: uninstall/reinstall saves where MTF kept calling a leftover empty plugin copy.
- New: console reset for Shout recovery, Rested bonus, Facial mood, Night vision, No fall damage, and Magic aura: `setpqv MTF_Plugin_Skyrim ResetOnLoad 1`, then save and load.

## 0.2.0

- New: Magic aura — one of 80 Skyrim/Dawnguard/Dragonborn visuals MTF's Shader effect doesn't offer; restores after a load.

## 0.1.0

- New: First release — 18 conditions and 9 effects (stats, moon, darkness, season, holiday, bounty, hidden, crafting, diseased, kill/level/cast triggers, night vision, shout recovery, cure, rested, mood, calm, no fall damage, weather, experience).
