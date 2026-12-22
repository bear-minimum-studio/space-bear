extends EndScreen
class_name GameOver

enum Reasons {
	MOTHERSHIP_DIED,
	PLAYER_DIED,
}

@onready var reason = $Panel/CenterContainer/VBoxContainer/Reason

func set_reason(defeat_reason: Reasons):
	if defeat_reason == Reasons.MOTHERSHIP_DIED:
		reason.text = "Your mothership got destroyed."
		return
	
	reason.text = "Your ship got destroyed."
