extends Resource
class_name ShipCatalogResource

## What a small civilian ship can become
@export var ships: Array[ShipCatalogResourceElement] = []
## What a transport can become: the big ships. They take as much room in the formation, and keep its passengers.
@export var transport_upgrades: Array[ShipCatalogResourceElement] = []
