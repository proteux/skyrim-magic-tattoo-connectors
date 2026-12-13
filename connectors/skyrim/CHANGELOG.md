# Changelog

## 0.3.28

- Fix: Cast a spell and Cast an aura always read a spell's duration as 0, so Spellbook spells were recast every second (nearby people flashed), and lasting spells such as Fear were recast on their cast time.

## 0.3.27

- Change: Cast a spell recasts a Magic Tattoos Spellbook spell after the duration set in the Spells tab, for every cast type.
- Change: Cast an aura with a Spellbook spell reaches anyone who comes into range within about a second, but each of them only gets it once per duration. Magicka is only spent when it lands on someone.
- Fix: Cast a spell and Cast an aura could stop pulsing for a long time after restarting the game.

## 0.3.26

- Change: Cast a spell and Cast an aura can cast Magic Tattoos Spellbook spells, so one tattoo can put on another. Pick them in Magic Tattoos UI 1.9.5 or later with Show awkward spells on. Two tattoos that cast each other can stay on forever.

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
