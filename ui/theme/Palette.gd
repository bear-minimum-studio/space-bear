class_name Palette
extends RefCounted

## The colors of the master palette of the sprites. Their values are in the theme of the project:
## ui/theme/DefaultTheme.tres, type "Palette". In a scene, use a PaletteColors node instead.

const THEME_TYPE = &"Palette"
## The colors that tell the player how it goes, in the same theme. They are not in the palette of the sprites:
## "gain" (ore, a completed objective), "good" (civilians saved) and "bad" (a loss, ore spent)
const FEEDBACK_THEME_TYPE = &"Feedback"

static func color(color_name: StringName, alpha := 1.0) -> Color:
	return _theme_color(color_name, THEME_TYPE, alpha)

static func feedback(color_name: StringName) -> Color:
	return _theme_color(color_name, FEEDBACK_THEME_TYPE)

static func _theme_color(color_name: StringName, type: StringName, alpha := 1.0) -> Color:
	var theme = ThemeDB.get_project_theme()
	if not theme.has_color(color_name, type):
		push_error("No color %s in the type %s of the theme" % [color_name, type])
		return Color.MAGENTA
	return Color(theme.get_color(color_name, type), alpha)
