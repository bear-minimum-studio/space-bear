extends Resource
class_name SectorRoute

## A way to a sector: what the jump costs, and what waits there.
## With several routes to the same sector, the player picks one on the way (see RouteChoice).

## Index in Game.worlds of the sector it leads to
@export var to_world = 0
## Fuel burnt by the jump. When the fleet is short of it, ships are left behind.
@export_range(0, 10) var fuel_cost = 0
## The sector to play instead of the one of Game.worlds, for a detour
@export var world: PackedScene

@export_group("Choice")
@export var title = ""
@export_multiline var description = ""
## What there is to win, and what to fear: one short line each
@export var reward = ""
@export var reward_icon: Texture2D
## Color of the icon in the palette, for the white ones. Empty: the colors of its image
@export var reward_icon_color: StringName
@export var threat = ""
## Drawn at the top of its card, around its origin (see ui/route-choice/illustrations/)
@export var illustration: PackedScene
