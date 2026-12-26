extends Resource
class_name ShipCatalogResourceElement

@export var price = 20
@export var display_name = "default name"
## What it does, in a few words, under its name in the upgrade menu
@export var description = ""
@export var scene: PackedScene
## Shown in the list of the upgrade menu. Without it, the menu draws the scene.
@export var icon: Texture2D
@export var ship_model: ShipCatalog.ShipModels
@export var upgrades: Array[ShipCatalogResourceElement] = []
