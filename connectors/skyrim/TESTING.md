# Testing the Skyrim connector in game

How to put the player or an NPC into each state the connector's conditions read, and how to check what its effects change. MTF re-evaluates tiers every couple of seconds, so a change shows up shortly after closing the console.

The Papyrus log, with the connector's registration line and any script errors, is at `Documents/My Games/Skyrim Special Edition/Logs/Script/Papyrus.0.log`.

## Statistic

The values are on the **General Stats** page of the journal. Set a tier one above a current value, then raise it in game: pick a lock for **Locks picked**, take a red-named item for **Items stolen**, or eat something for **Food eaten**. The tier should show once the journal shows the new value.

## Moon phase, Season, Holiday

All three come from the date, which the console can set:

```
set gamemonth to 11
set gameday to 25
set gamedayspassed to 24.6
```

That date is Saturalia (Evening Star 25), in winter. Days passed of 24.6 puts the moons at day 0 of their cycle, which is full. Each 3 days moves one phase: 27.6 is waning gibbous, 36.6 is new, 45.6 is waxing gibbous. After changing `gamedayspassed`, wait an hour so the sky catches up.

## In darkness and Hidden

**In darkness:** stand in a dark dungeon corner. A tier at 40 should show while the sneak eye is mostly closed, and stop when you light a torch or cast Candlelight.

**Hidden:** sneak behind an NPC who hasn't seen you; the tier shows while the eye is closed. Step in front of them and it should stop once the eye opens. A follower watching you doesn't count. Without Papyrus Extender, the tier never shows.

## Faction reaction nearby

Put a tattoo with **Faction reaction nearby** (Allies, 25 m) on a bandit standing with other bandits; the tier should show. Town guards next to a lone dummy must not match Allies. Two Enemy training dummies (Training Dummy 0.6.1+) next to each other should match Allies; knock the other one down and the tier should drop while they bleed out. Enemies on a Rival+ dummy should match packmates and not Lover dummies. Everyone should match either pack. Without Papyrus Extender, the tier never shows.

## Bounty in this hold and Wanted anywhere

In Whiterun, steal something in front of a guard, or set a bounty with Whiterun's crime faction:

```
player.setcrimegold 100 000267ea
```

Inside Whiterun city or Dragonsreach, a 40-gold Bounty tier should show. Travel to Riverwood (still Whiterun Hold) and it should still show. In Falkreath it should stop, while a Wanted anywhere tier keeps showing. Pay the fine and both stop.

## Sitting, Sleeping, and At a crafting station

- **Sitting:** sit on a chair or bench.
- **Sleeping:** check an NPC asleep in their bed at night, or the player in a bed with a sleep mod that keeps them lying down.
- **At a crafting station:** use a forge, a workbench, a grindstone, a smelter, a tanning rack, a cooking pot, an alchemy lab, or an arcane enchanter, and check the matching menu option plus "Any crafting station". Leaving the station ends it.

## Diseased and Cure disease

Get a disease from a mudcrab or a wolf, or add one directly:

```
player.addspell 000b8782
```

That's Rockjoint. **Diseased** should show. A tier with **Cure disease** removes it (and any others); check the Active Effects page.

## Just made a kill and Just leveled up

- **Just made a kill:** kill a chicken or a wolf. A 10-second tier shows right away and stops 10 real seconds later.
- **Several kills:** set At least to 3 and Seconds to 30. Kill two chickens: nothing shows. Kill a third within 30 seconds of the first and the tier shows, then stops 30 seconds after the first of those three kills, unless more kills keep three inside the last 30 seconds.
- **Just leveled up:** `player.advlevel` raises the level. On an NPC, `advlevel` on a selected NPC works too. The first check after a load only learns the current level and never fires.

## Spell in hand and Just cast a spell

Set the spell names to `Flames, Healing`. `player.addspell 00012fcd` adds Flames and `player.addspell 00012fcc` adds Healing if the character lacks them.

- **Spell in hand:** equip Flames in either hand and the tier shows, with the hands lowered too. Swap both hands to Sparks or a weapon and it stops. Typing `flames` in lower case still matches. With Match on is, `Flame` doesn't match; switch it to contains and it does, and `FLAME` should too.
- **Just cast a spell (player):** with Seconds at 10, cast Flames once; the tier shows and stops 10 real seconds after the last cast. Hold Flames for a while to see whether a long cast keeps it lit. Casting Sparks does nothing. A Flames scroll doesn't count. Try a power (Highborn, Battle Cry) with its name in the list: it counts.
- **Just cast a spell (follower):** give a follower Flames in one hand and Healing in the other (`addspell` on the selected follower, then let them equip it, or use an outfit mod). Put the preset on the follower and start a fight. The tier shows once they cast either. With only `Healing` in the list, a Flames cast should not show it, which checks that the hand read matches the hand cast. Save and reload during the tier: it stops, and comes back on the follower's next cast.

## Spell school in hand and Just cast from a spell school

- **Spell school in hand:** with Destruction picked, equip Flames and the tier shows; swap to Healing and it stops, until Restoration is picked. "Any spell school" shows for either, but not with only a power or a weapon.
- **Just cast from a spell school:** with Destruction and 10 seconds, cast Flames, Sparks, or Frostbite and the tier shows for 10 seconds; casting Healing does nothing. A spell from another mod counts under its own spell school. A power (Highborn) never counts, even with "Any spell school".
- **On a follower:** the same steps as Just cast a spell, with Destruction picked. Casting Healing from the other hand should not show it.

## Held in hands

Put Weapon Drawn and Held in hands on one tier, combined with AND.

- **Weapon or shield:** draw a sword and the tier shows; sheathe it and it stops. Unequip everything and raise your fists: it stays off. A shield alone, a bow, a crossbow, and a staff each show it. Flames in both hands, or only a torch, don't.
- **Weapon, shield or spell:** the same, and Flames in either hand shows it too.
- **Any weapon** and **Shield:** with only a shield equipped, Shield shows and Any weapon doesn't. With only a sword it is the other way round.
- **Any spell:** Flames in either hand shows it, also with a sword in the other. A sword and shield, or a staff, don't.
- **Empty hands:** raise your fists and the tier shows. A weapon, shield, spell, or torch in either hand stops it.
- **Brawl:** with a Weapon or shield tier showing, start a tavern brawl. The tier stops within a few seconds of the weapon being put away, and returns once it is equipped and drawn again.
- **Without Weapon Drawn:** Weapon or shield shows with the sword sheathed as well.

## Effects

Put the effect on a tier, make the tier show, then check:

- **Night vision:** the screen gets the Night Eye tint. It fades out when the tier stops, and comes back after a save and reload while the tier is still showing.
- **Shout recovery:** `player.getav shoutrecoverymult` reads 1.0 normally and 0.5 with a 50% tier. It goes back when the tier stops, including with two tiers and only one of them stopping.
- **Rested bonus:** the bonus appears on the Active Effects page. Sleep to replace it and it comes back within a few seconds. A bonus that was there before the tier stays when the tier goes.
- **Facial mood:** look at the actor's face, or the player's in third person. Talk to them and the expression comes back after the conversation.
- **Calm enemies:** hit a guard to start a fight, then show the tier. Nearby fighters stop. Bandits may attack again.
- **No fall damage:** jump off a cliff that would normally kill you. `player.hasperk xx01e801` (Dragonborn's load order index in place of `xx`) reads 1 while the tier shows.
- **Change the weather:** the sky changes to the chosen weather over a few seconds outdoors. It does nothing on an NPC tier.
- **Grant experience:** the bar under the level on the Skills menu grows by the chosen share each time the tier appears. `player.advlevel` empties the bar first so it's easy to read. At 100% the bar fills, and the level-up shows on the Skills menu. It does nothing on an NPC tier.
- **Magic aura:** see below.
- **Transparency:** with 50%, the actor looks half see-through in third person (`F` for the player). At 100% they vanish visually but still bump into things and can be hit. It fades in when the tier shows and out when it stops. Two tiers at 30% and 70%: the actor looks 70% transparent; stop the 70% and they go to 30%. Save and reload while it shows: it comes back within a few seconds. On a follower, leave the cell and come back: it should return on the next tick after their 3D loads.

## Magic aura

1. Put Enchanted glow, blue on a tier and show it. The actor glows; in first person, check in third person (F). It goes when the tier stops.
2. **Stacking:** show two tiers, both with Enchanted glow, blue. The glow should look the same as with one tier, not brighter. Stop one tier: the glow stays. Stop the other: it goes.
3. **Different auras:** one tier with Enchanted glow, blue and another with Steam. Both show, and stopping one leaves the other.
4. **After a load:** save and reload while the aura shows. It should come back within a few seconds, and only once (not brighter than before). Reload a second time and check again.
5. **On a follower:** put the preset on a follower and repeat steps 1 and 4.
6. **Leaving and coming back:** with the aura on a follower, wait in another cell until they're unloaded, then come back. Note whether the aura is still there; the game may drop it when the actor unloads, and the effect only replays it after a load.
7. **DLC auras:** try one Dawnguard aura (Mistform) and one Dragonborn aura (Dragon Aspect 1).

To preview an aura without a tier, select an actor in the console and use `pms` (play magic shader) with its FormID, from the list in `_auraSkyrimId`, `_auraDawnguardId`, or `_auraDragonbornId`, then `sms` with the same FormID to stop it. Dawnguard and Dragonborn FormIDs need their load order index in front, usually `02` and `04`:

```
pms 0005d608
sms 0005d608
```

## Cast a spell and Cast an aura

Pick the spells from the list in Magic Tattoos UI 1.8.0 or later. In MTF's own menu, type `Skyrim.esm|0x012FCC` for Healing, `Skyrim.esm|0x012FCD` for Flames, and `Skyrim.esm|0x02F3B8` for Fast Healing, or the spell's name if the player knows it.

1. **Self heal:** on the player, a tier with **Cast a spell: Fast Healing** and a Health below 50% condition. Take damage (`player.damageav health 200`); the tier shows and health keeps climbing about every half second while it stays up. With Paid by wearer (or Paid by applier when you applied it yourself), magicka drops each cast; empty it first (`player.damageav magicka 500`) and further heals are skipped until magicka recovers.
2. **Self buff once:** **Cast a spell: Oakflesh**. The flesh buff applies once when the tier shows, not every half second.
2b. **Lasting fire-and-forget:** **Cast a spell: Fear**. The Fear visual lands once and stays for the spell's duration without flashing; the next cast waits until that duration ends (about 30 s for vanilla Fear). Instant spells such as Firebolt still pulse on cast time. The same spacing applies to **Cast an aura: Fear** on nearby Allies (half strength).
3. **Cast an aura, helpful:** on the player, **Cast an aura: Healing**, 8 m, Targets Allies. Damage the player and a follower standing close: the follower heals each second (about ten seconds of Healing per pulse with UI 1.8.6+), the player does not. A nearby town guard does not. Magicka drains from the wearer on Free (concentration) when no separate applier is recorded. A follower 20 m away doesn't. Stop the tier and the healing stops within a second.
4. **Cast an aura, harmful Allies:** on the player, **Cast an aura: Flames**, 8 m, Targets Allies. Stand near a follower or an Ally training dummy: they burn each second, and bandits fighting you don't. Empty magicka (`player.damageav magicka 500`): pulses pause; let it regen and they resume.
4b. **Cast an aura, Enemies:** same Flames aura with Targets Enemies. Bandits in range burn; the follower and Ally dummy do not.
4c. **Cast an aura, Everyone:** Targets Everyone. Allies and Neutrals in range are hit (guards included); keep this off in towns.
5. **A hex with Magic Tattoos Spellbook:** make a Hex whose preset has a tier with **Cast a spell: Flames** (Paid by applier) or a harmful **Cast an aura** (Targets Allies, Paid by applier) and cast it on a bandit. Magicka drains from you (the applier), not the bandit; empty the bandit's magicka first and the pulses still run while yours lasts. Empty yours (`player.damageav magicka 500`): pulses pause and the bandit's magicka stays put. With Paid by wearer instead, the bandit's magicka drains and yours does not. With Cast a spell the bandit burns and turns on you. With a harmful Allies aura their friends near them burn, you and your follower don't, and town guards don't. Kill one with it and the kill counts as yours (People Killed rises on the General Stats page).
5b. **Helpful hex aura:** same setup with **Cast an aura: Healing** (Allies, Paid by applier) on the hex. Nearby bandits heal; the marked bandit, you, and your follower don't.
5c. **Bleedout pause:** hex an essential training dummy with Cast a spell: Flames (or a harmful Cast an aura). When it goes down, pulses stop; neighbours who are bleeding out are not hit either. When it stands back up, pulses resume.
6. **A blessing:** a Blessing whose preset has **Cast an aura: Healing** (Allies, Paid by applier), cast on your follower. You heal while near them; the follower wearing it does not, and the bandits fighting you don't. Magicka drains from you.
6b. **A tattoo that casts a blessing:** learn a self (instant) Blessing with a short decay, then give another preset a tier with **Cast a spell** set to it (Show awkward spells on). When the tier shows, the blessing's tattoo goes on, and it is recast each time the decay runs out, not every half second. Hide the tier: the blessing's tattoo comes off when its current decay ends. Save mid-cycle, quit to desktop, and load: it recasts within a couple of seconds.
6c. **An aura that casts a blessing:** the same Blessing (10 s decay) in **Cast an aura**, Everyone, Paid by wearer. Each person gets the tattoo within about a second of coming into range, and magicka drops only then. While they stay, it renews about every 10 seconds without blinking. Someone who leaves keeps it until it runs out, and coming back before then doesn't recast it.

7. **After a load:** save and reload while an aura or repeating Cast a spell shows. It keeps pulsing within a couple of seconds.
8. **Without Papyrus Extender:** the aura only tries the player when the Targets filter allows them (and not the wearer); nobody else.

### Strength against a real cast

A Cast a spell hit should match the applier casting it; a Cast an aura fire-and-forget hit should be about half. Use the ready-made presets **Firebolt Hex Test** and **Firebolt Aura Hex Test** (`presets/` next to this file, and in your Data presets folder if you installed from source). Each has an always-on tier and a fire Magic aura so you can see the hit.

1. In Magic Tattoos UI, Spells tab: make a Hex, set its preset to Firebolt Hex Test (under Tests), learn it, and leave its decay long enough to see a few ticks, about 10 seconds.
2. Spawn a target with `player.placeatme 00023ab4` (a Bandit Marauder; any bandit works), click it in the console, and note `getav health`.
3. Hit it once with Firebolt (`player.addspell 0001c789`) and read `getav health` again. Spawn a fresh one, cast the Hex on it, and read the health after the first fire-aura flash (before a second tick). The drop should match the real Firebolt. Leave the hex on: further ticks land about every half second at full strength.
4. Repeat with Augmented Flames (`help "augmented flames" 4` lists both ranks, add them with `player.addperk`), then again while a Fortify Destruction potion is active (`help "fortify destruction" 4`, `player.additem`).
5. For the aura: use Firebolt Aura Hex Test (8 m Cast an aura: Firebolt). Spawn two bandits close together, hex one, and compare health. The hexed wearer should not take Firebolt damage from the aura; the neighbour should lose about half a Firebolt each pulse (on Firebolt's cast time, at least half a second). You and a follower next to them should not.

With Magic Tattoos UI 1.8.6 or later, Magic Tattoos Spellbook 0.1.2 or later, and this connector 0.3.9 or later, Cast a spell matches a real Firebolt and the aura neighbour takes about half. Hits land in place: no Firebolt flies from the player. Without the UI, spells fall back to the old way and may skip perk, potion, and half-strength. Without Spellbook 0.1.2, the first hit may credit the target. Without UI 1.8.4, a bolt may still fly from the player. Two Enemy training dummies also work for a harmful hex aura neighbour check (0.3.19+ Targets Allies; 0.3.4 finds them with a radius scan so pinned dummies outside high process still count). For a Flames aura on the player with Allies, use Ally/Friend dummies; with Enemies, use Rival+ dummies. Concentration Flames/Healing pulses at about ten seconds of strength per second; Free still pays for concentration (applier if recorded, otherwise the wearer), Paid by applier falls back to the wearer when none is recorded (UI self-apply), and Paid by wearer always charges the marked actor.

## Two presets with the same effect

1. Make two presets, each with only a Default tier: **Magic aura** as the first effect of both, with a different aura in each. Apply both to a follower. Both auras show.
2. Remove one preset. Its aura stops and the other stays. Remove the other: it stops too.
3. Repeat with **Transparency** at 30% and 60%. The follower is 60% see-through while both are on, 30% after the 60% one is removed, and solid at the end.
4. **Upgrading:** with an older version of this plugin, save with one of the presets showing. Update, load, and remove the preset. The effect stops.

## Reset

1. Show Shout recovery at 50%, Night vision, a Magic aura and a Cast an aura on the player, and Facial mood on an NPC. Note `getav ShoutRecoveryMult` on the player.
2. Enter `setpqv MTF_Plugin_Skyrim ResetOnLoad 1`, save, and load that save. `getav ShoutRecoveryMult` is back to its value before the tier, Night vision, the Magic aura and the Cast an aura are gone, the NPC's face relaxes, and the log shows `[MTF_Plugin_Skyrim] reset 2 actor(s)`.
3. `sqv MTF_Plugin_Skyrim` shows `::ResetOnLoad_var = 0`. Load again: nothing resets.
4. Stop the tiers and start them again. The changes come back, and stopping them clears them as usual.

## Reinstalling

1. Show Shout recovery at 50% and No fall damage on the player, and Facial mood on an NPC. Note `getav ShoutRecoveryMult`.
2. Disable `MTF_Plugin_Skyrim.esp`, load the save, stop the NPC's tier but leave the player's showing, and save again.
3. Enable the plugin and load that save. The log shows `had changes left from a load without this plugin, so they're undone first` for both actors. The NPC's face relaxes and stays. Within a few seconds the player's tiers apply again: `getav ShoutRecoveryMult` matches the noted value, not double it.
4. Stop the player's tiers. Shout recovery goes back to where it was before step 1, and falling hurts again.

## Upgrading

1. With 0.2.1 installed, show Shout recovery at 50% and a Magic aura on the player, and save. Note `getav ShoutRecoveryMult`.
2. Install this version and load that save. The aura plays as usual, `getav ShoutRecoveryMult` is unchanged, and the log has no `had changes left` line.
3. Stop the tiers. Both changes go back as usual.

## Registration

The first session after the plugin is added, the Papyrus log shows `[MTF_Main] Registered 'proteux-mtf.skyrim'` and `[MTF_Plugin_Skyrim] 0.3.10 registered` a few seconds after loading. The save remembers the registration, so later sessions log nothing; check the connector's state directly instead:

```
sqv MTF_Plugin_Skyrim
```

It should show the quest running, `::_registered_var = True`, and `ResolvedVersion` set to `0.3.9`. If MTF lists the plugin as "Catalog Only", the catalog loaded but the script didn't register; check that `MTF_Plugin_Skyrim.esp` is enabled in the load order.
