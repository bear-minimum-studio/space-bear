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
