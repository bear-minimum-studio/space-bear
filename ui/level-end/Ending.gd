extends Resource
class_name Ending

## How the story ends, depending on how many civilians made it

## Share of the civilians to save, from 0 to 1, to get this ending
@export_range(0.0, 1.0, 0.01) var min_share = 0.0
@export var title = ""
@export_multiline var text = ""
## How bright the new home is: the sadder, the darker
@export_range(0.0, 1.0, 0.05) var light = 1.0
