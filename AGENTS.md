# Agents

## Sector presets must keep working

`test/sectors/SectorN.tscn` start the game straight into sector N with a ready-made fleet and ore
(run them from the **Quick start** menu next to Play). They are scenes inherited from `game/Game.tscn`
that use its "Testing" exports: `first_world`, `starting_ore` and `start_fleet`.

Whenever you touch the sectors (`world/`, `Game.worlds`, the fleet formation, the sector start or
the jump between sectors), make sure these presets still work:
- each one starts in the right sector, with its fleet lined up behind the mothership and its ore;
- if a sector is added, removed or reordered in `Game.worlds`, update the presets' `first_world`
  (and add or remove a preset), so that preset N still opens the sector shown as "Sector N".

## Prefer the Godot editor to scripts

An implementation that works in the Godot editor is better than one done in code: it is more
"Godot-like", and it can be seen and tweaked without reading code. Prefer scene nodes, exported
properties, resources, AnimationPlayer tracks, signals connected in the scene, inherited scenes…
to building or wiring things up from scripts.

Within reason: when the pure-nodes version would be too complex or brittle, stay with code.

## Colors come from the palette

The colors of the sprites' master palette are in `ui/theme/DefaultTheme.tres`, type `Palette`
(`pink` is the main one; `shield`, `heal` and `turret` are the roles of the ships). Do not write their values anywhere else:
- for the look of a UI element, use a type variation of the theme (`AccentLabel`, `HealthBar`, `SpeechBubblePanel`…);
- in a scene, where the theme cannot reach (`Node2D`, `modulate`, shaders), add a `PaletteColors` node,
  which gives the colors to the properties of the other nodes;
- in a script, use `Palette.color(&"pink")`.

A few resources can only hold a copy (the styles and the label colors of the theme, the styles of the HUD panels):
`test/unit/test_palette.gd` lists them, and fails when they no longer follow the palette.

### The sprites and the palette are in another repo: ask first

The images of the game are exported from the Aseprite files of `space-bear-assets`, a separate git repo
next to this one (`../space-bear-assets`). Its `palette/master.aseprite` is the source of every color.

**Always ask the user before changing anything there (a color of the palette, a sprite), and wait for their OK:
it is the art of the game.** Say which colors or sprites would change, and why. Reading it, and running
its commands without `--write`, is fine.

- The colors of a sprite are in its image. Do not recolor it in the game with a shader or a `modulate`
  to give it its normal look: propose to change it at the source. Effects that depend on what happens
  (hurt flash, contour of the selection, impact of a bullet) stay in the game.
- Do not edit a PNG that comes from there: the next export would overwrite it. `tools/game-sprites.txt`,
  in the assets repo, lists which file and layers make each image.

Once the user agrees, from `space-bear-assets`:
1. Change the colors in the palette of `palette/test_vaisseaux.aseprite`, the test board. A pixel only knows
   the number of its color: change a color or add one at the end, never sort, insert or remove.
2. `just palette --write` gives the palette of the board to the master and to every sprite.
3. `just game --write` updates the images here. Without `--write`, both commands only show what would change.
4. If the color is also in the `Palette` type of the theme, update it there, then run the tests.

The user may have these files open in Aseprite: tell them to reopen them, or saving would undo the change.

## Where files go

A scene, its script, its images and its sounds stay side by side, in the folder of the part of the game they belong to:

- `game/`: the game scene, and the autoloads in `game/autoload/`
- `world/`: the sectors and what is in space (asteroids, backgrounds, wormhole, hyperspace, fleet formation)
- `ships/`: every ship (pilot, civilians, enemies, mothership), their behaviors and upgrades
- `weapons/`: turrets and projectiles
- `ui/`: the menus, the HUD in `ui/hud/`, the theme and the portraits
- `cinematics/`: the prologue and the title card
- `shared/`: only what several of these parts use (health, shield, explosions, popups, materials)
- `test/`: the tests, the test scenes and the sector presets
- `docs/`: images for the README, ignored by Godot

Avoid new folders at the root.
