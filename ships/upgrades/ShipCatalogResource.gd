extends Resource
class_name ShipCatalogResource

## What a small civilian ship can become
@export var ships: Array[ShipCatalogResourceElement] = []
## What a transport can become: the big ships. They take as much room in the formation, and keep its passengers.
@export var transport_upgrades: Array[ShipCatalogResourceElement] = []
## The modules the mothership can get: their scenes are MotherShipModules, not ships.
## Each one is the first level of a branch, and they go up side by side (see MotherShip.next_upgrades).
@export var mother_ship_upgrades: Array[ShipCatalogResourceElement] = []
