extends Resource
class_name DialoguePool

## Ready-made dialogues for the same situation (see Dialogue for how to write them).
## Never the same one twice in a row.

@export_multiline var dialogues: Array[String] = []

var _last = ""

func pick() -> String:
	var others = dialogues.filter(func(dialogue): return dialogue != _last)
	if not others.is_empty():
		_last = others.pick_random()
	return _last
