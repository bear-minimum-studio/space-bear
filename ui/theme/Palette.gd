class_name Palette
extends RefCounted

## The colors of the master palette of the sprites. Their values are in the theme of the project:
## ui/theme/DefaultTheme.tres, type "Palette". In a scene, use a PaletteColors node instead.

const THEME_TYPE = &"Palette"

static func color(color_name: StringName, alpha := 1.0) -> Color:
	var theme = ThemeDB.get_project_theme()
	if not theme.has_color(color_name, THEME_TYPE):
		push_error("No color %s in the palette" % color_name)
		return Color.MAGENTA
	return Color(theme.get_color(color_name, THEME_TYPE), alpha)
