class_name InputPrompt
extends Container

## Shows the child made for what the player is using: "Mouse" (with the keyboard), "Controller" or "Touch".
## Hidden, taking no room, when there is no child for it.

const CHILDREN = {
	InputMode.MOUSE: ^"Mouse",
	InputMode.CONTROLLER: ^"Controller",
	InputMode.TOUCH: ^"Touch",
}

func _ready():
	_update()

func _process(_delta):
	_update()

func _update():
	visible = has_node(CHILDREN[InputMode.source])
	for source in CHILDREN:
		var child = get_node_or_null(CHILDREN[source])
		if child:
			child.visible = source == InputMode.source
