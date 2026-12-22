@tool
class_name PaletteColors
extends Node

## Gives colors of the palette to the nodes of a scene, in the editor too.
## The opacity of each property is kept: set it in the scene as usual.

## From a property, as a path from the parent of this node ("Line2D:modulate", ".:tint_under",
## "Panel:theme_override_styles/panel:bg_color"), to the name of its color in the palette
@export var colors: Dictionary[String, StringName]

func _ready():
	apply()
	if Engine.is_editor_hint():
		ThemeDB.get_project_theme().changed.connect(apply)

func apply():
	for key in colors:
		var path = NodePath(key)
		var target = get_parent().get_node_or_null(NodePath(path.get_concatenated_names()))
		if target == null:
			push_error("PaletteColors: no node for %s" % key)
			continue
		var property = NodePath(path.get_concatenated_subnames())
		var current = target.get_indexed(property)
		var alpha = current.a if current is Color else 1.0
		target.set_indexed(property, Palette.color(colors[key], alpha))
