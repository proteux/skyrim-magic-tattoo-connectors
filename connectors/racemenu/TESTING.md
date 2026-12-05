# Testing the RaceMenu connector in game

How to check what each effect changes. MTF re-evaluates tiers every couple of seconds, so a change shows up shortly after the tier starts or stops showing.

The Papyrus log, with the connector's registration line and any script errors, is at `Documents/My Games/Skyrim Special Edition/Logs/Script/Papyrus.0.log`.

## Actor scale

Put Actor scale at 150% on a tier and make it show. The actor should be clearly taller, in third person and first person for the player. Stop the tier and they go back to their usual size.

- With two tiers at 150% and 50%, the actor is 75% of their usual size. Stop the 50% tier and they grow to 150%.
- Change RaceMenu's height slider while the tier shows. Both apply together.
- Save and reload while the tier shows. The size stays.

## Transitions

Set Transition to 10 seconds on a Bigger bust tier at 100%. When the tier starts, the bust should grow smoothly over about 10 seconds, slow at the start and end, and the log line appears when it's done. Stop the tier and it shrinks back the same way. Then:

- Stop the tier halfway through growing. It should turn around from where it is, not jump.
- Set Transition to 0. The change is instant, as before.
- Save mid-transition and reload. The body should land on the final shape within a moment of loading.
- Do the same with Actor scale.

If nothing ever moves gradually but instant changes work, check the log for errors from `MTF_Plugin_RaceMenu_Loop`.

## Body shape

Use a female actor with a CBBE 3BA body built with morphs. Every change logs `[MTF_Plugin_RaceMenu] body morphs on <name>: <slider>=<value> ...` (or `none` when cleared) in the Papyrus log, so check there first if nothing seems to happen. No line means the effect never ran; a line with no visible change means the body has no morphs.

Start with **Bigger bust** at 100%, which moves the single `Breasts` slider by 100 and is easy to see. Stop the tier and the bust goes back to its preset size. **Smaller bust** at 100% should shrink it the same way, through `BreastsSmall`. With both on two tiers at once, they offset each other. Then try Muscular:

1. Put Body shape, Muscular, at 100% on a tier and make it show. Arms, abs, back, legs, and pecs should firm up within a second or two.
2. Lower the strength to 25% on a second tier, then stop the first. The body should ease down to the lighter build rather than snap back to normal.
3. Stop the last tier. The body goes back to its preset.
4. With an OBody preset assigned, the muscles add to the preset. Also reassign the preset in OBody's menu while the tier shows and note whether the muscles survive; if OBody clears them, they come back the next time the tier starts.
5. Save and reload while the tier shows. The shape stays.

Then go through the rest of the menu at 100%, one tier at a time, and check that each changes the part it names. The README lists the sliders each shape moves, and the log line shows them as they're set. Pregnant and Chubby are the most visible; Perkier and Saggier bust are subtler, so compare against the same pose. If a shape looks wrong for your body, note its log line: the weights are a first guess and easy to adjust.

On a male actor or a BHUNP body, nothing should change, and the Papyrus log should stay free of errors.

## Hair color

Use an actor with pale or neutral hair, such as most KS Hairdos styles, so the tint is easy to see. Every change logs `[MTF_Plugin_RaceMenu] hair color on <name>: <node>=#RRGGBB ...` (or `none` when the hair goes back to its own color) once it finishes.

1. Put Hair color on a tier with a strong color such as pure green, Transition 0. When it shows, the hair turns green, and the log lists the hair node (and usually a hairline node) by its head part's editor ID. **This is the first thing to check:** if the log lists nodes but nothing changes, the tint isn't reaching the hair shader, and the effect needs a different approach.
2. Stop the tier. After about 1.5 seconds the hair goes back to exactly its own color.
3. Set Transition to 10 seconds. The color should fade smoothly from the hair's own color to green and back, not jump at the end.
4. Show two Hair color tiers, red then blue. The hair is blue (the newer one); stop blue and it eases to red; stop red and it eases back to its own color.
5. While a tier shows, change the hairstyle at a barber or in RaceMenu (`showracemenu`). Within a few seconds the new hair takes the color too. Stop the tier: the new hair goes back to its own color.
6. Save and reload while the tier shows. The color stays. Reload mid-transition: it lands on the final color within a moment.
7. Equip a KS Wigs SMP wig and start the tier. The wig takes the color, and the `hair color on` line lists its `KSSMP_<name>`, `KSSMP_<name>_HL` and `Hairline` nodes along with the hair under it. Take the wig off and put it back on: within a few seconds the log shows `put back` lines and the wig is colored again. Stop the tier: the wig goes back to the actor's own hair color.
8. Try an NPC follower too. NPC hair comes from their FaceGen head, so the log's node names should still match and the hair should change the same way.
9. In Magic Tattoos UI, make Gradient tiers on health with a Hair color ramp from red to blue, Transition 0 at both ends, and take damage to step through the tiers. Each tier change goes straight from one color to the next, never showing the hair's own color in between. Repeat with Transition 5: the color eases from tier to tier.

## Hair color (any wig)

Needs powerofthree's Papyrus Extender. Every change logs `[MTF_Plugin_RaceMenu] hair tint on <name>: #RRGGBB` (or `none`) once it finishes. Don't run Hair color on the same actor at the same time.

1. Put Hair color (any wig) on a tier with pure green, Transition 0. When it shows, the hair turns green. **This is the first thing to check:** if the log line appears but nothing changes, `SetHairColor` isn't taking the pool's color record.
2. Stop the tier. The hair goes back to its own color. On the player, compare with RaceMenu's hair color: it should match.
3. Set Transition to 10 seconds. The color fades smoothly to green and back.
4. Show two tiers, red then blue. The hair is blue; stop blue and it eases to red; stop red and it eases back.
5. Equip a wig that Hair color misses (any wig that isn't KS, or a KS elf wig) and start the tier. The wig takes the color. Take it off and put it back on: within about 6 seconds it's green again. Swap to a different wig instead: it's green within a few seconds.
6. Save and reload while the tier shows. The hair is green as soon as the game shows the player, or within a couple of seconds at most.
7. Show the tier on the player and two NPCs at once with different colors, Transition 5. Each actor keeps its own color, with no flicker of another's.
8. Repeat Hair color's gradient tiers test (step 9 above) with Hair color (any wig). The hair never shows its own color between tiers.
9. Uninstall test: disable powerofthree's Papyrus Extender and start the tier. The log shows `needs powerofthree's Papyrus Extender, which isn't installed` and nothing else happens.

## Eye color (Tint)

Use an actor with light or mid-tone eyes so a strong tint is easy to see. Every change logs `[MTF_Plugin_RaceMenu] eye tint on <name>: <node>=#RRGGBB ...` (or `none` when cleared).

1. Put Eye color, Mode Tint, pure green, Transition 0 on a tier and make it show. The irises tint green; the log lists the eye head-part node (and often `Eyes`).
2. Stop the tier. After about 1.5 seconds the eyes go back to their own color.
3. Set Transition to 10 seconds. The tint should fade smoothly to green and back.
4. Show two Tint tiers, red then blue. The eyes are blue; stop blue and they ease to red; stop red and they ease back.
5. Save and reload while the tier shows. The tint stays.
6. In Magic Tattoos UI, make Gradient tiers with Eye color Tint from red to blue, Transition 0, and step through them. Each change goes straight from one tint to the next.

## Eye color (Texture)

Needs powerofthree's Papyrus Extender. Every change logs `[MTF_Plugin_RaceMenu] eye texture on <name>: form=...` (or `none`). Don't run Tint and Texture on the same actor.

1. Put Eye color, Mode Texture, Look Ice, Transition 0. When it shows, the eyes become the ice TextureSet.
2. Stop the tier. After about 1.5 seconds the actor's own eyes come back.
3. Set Transition to 10 seconds. The eyes keep their current look until the transition ends, then swap at once (TextureSets don't blend).
4. Try Look Vampire (needs Dawnguard). Then Blue, Green, Brown, Hazel, Amber.
5. Save and reload while the tier shows. The swapped look returns within a couple of seconds.
6. Disable Papyrus Extender and start a Texture tier. The log shows `needs powerofthree's Papyrus Extender, which isn't installed` and nothing else happens.

## Eye glow

Every change logs `[MTF_Plugin_RaceMenu] eye glow on <name>: <node>=#RRGGBB@<intensity> ...` (or `none`).

1. Put Eye glow, a vivid color such as pure red, Intensity 12, Transition 0. When it shows, the eyes should emit that color. **First check:** if the log lists nodes but nothing glows, RaceMenu may not be setting OwnEmit/GlowMap from script; note that for a follow-up.
2. Stop the tier. After about 1.5 seconds the glow is gone.
3. Set Transition to 10 seconds. Color and intensity should ease in and out.
4. Show two glow tiers with different colors. The newer one wins; stopping it eases to the older; stopping that clears the glow.
5. Save and reload while the tier shows. The glow stays (NiOverride co-save).
6. Confirm `textures/actors/character/overlays/proteux-mtf.racemenu/eye_glow.dds` is installed; without it the eye shader may ignore emissive alone.

## Reset

1. Show a Bigger bust tier and an Actor scale tier at 150% on the player, and a Body shape tier, a Hair color tier and an Eye glow tier on an NPC.
2. Enter `setpqv MTF_Plugin_RaceMenu ResetOnLoad 1`, save, and load that save. Both actors go back to their own shape, size, hair and eyes, and the log shows `[MTF_Plugin_RaceMenu] reset 2 actor(s)`.
3. `sqv MTF_Plugin_RaceMenu` shows `::ResetOnLoad_var = 0`. Load again: nothing resets.
4. Stop the tiers and start them again. The changes come back, and stopping them clears them as usual.

## Reinstalling

1. Show a Body shape tier on the player and a Hair color tier on an NPC.
2. Disable `MTF_Plugin_RaceMenu.esp`, load the save, stop the NPC's tier but leave the player's showing, and save again.
3. Enable the plugin and load that save. The log shows `had changes left from a load without this plugin, so they're undone first` for both actors. The NPC's hair goes back to their own color and stays. The player's shape goes back, then fades in again within a few seconds.
4. Stop the player's tier. The shape goes back as usual, and doesn't come back.
5. `sqv MTF_Plugin_RaceMenu` shows a nonzero `::InstallId_var`. Load again: nothing is undone.

## Upgrading

1. With 0.1.0 installed, show a Body shape tier on the player and save.
2. Install this version and load that save. The shape stays as it was, with no snap back or fade, and the log has no `had changes left` line.
3. Stop the tier. The shape goes back as usual.

## Registration

The first session after the plugin is added, the Papyrus log shows `[MTF_Main] Registered 'proteux-mtf.racemenu'` and `[MTF_Plugin_RaceMenu] 0.3.0 registered` a few seconds after loading. The save remembers the registration, so later sessions log nothing; check the connector's state directly instead:

```
sqv MTF_Plugin_RaceMenu
```

It should show the quest running, `::_registered_var = True`, and `PlayerRef` filled in. If MTF lists the plugin as "Catalog Only", the catalog loaded but the script didn't register; check that RaceMenu is installed and `MTF_Plugin_RaceMenu.esp` is enabled.
