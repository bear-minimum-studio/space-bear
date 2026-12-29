extends TestCase

func _assert_palette(actual: Color, color_name: StringName, what: String):
	assert_true(Color(actual, 1.0).is_equal_approx(Palette.color(color_name)),
		"%s should be %s of the palette" % [what, color_name])

## A resource cannot point to a color of the palette: these ones are copies, to change with it
func test_the_copies_of_the_palette_follow_it():
	var theme = ThemeDB.get_project_theme()
	_assert_palette(theme.get_color("font_color", "AccentLabel"), &"light_pink", "AccentLabel")
	_assert_palette(theme.get_color("font_outline_color", "Label"), &"night", "the outline of the labels")
	_assert_palette(theme.get_stylebox("panel", "Panel").bg_color, &"plum", "Panel")
	_assert_palette(theme.get_stylebox("background", "HealthBar").bg_color, &"magenta", "the background of HealthBar")
	_assert_palette(theme.get_stylebox("background", "HealthBar").border_color, &"night", "the border of HealthBar")
	_assert_palette(theme.get_stylebox("fill", "HealthBar").bg_color, &"rose", "HealthBar")
	_assert_palette(theme.get_stylebox("fill", "ShieldBar").bg_color, &"shield", "ShieldBar")
	_assert_palette(theme.get_stylebox("panel", "ProgressDot").bg_color, &"pink", "ProgressDot")
	_assert_palette(theme.get_stylebox("panel", "ProgressDot").border_color, &"berry", "the border of ProgressDot")
	_assert_palette(theme.get_stylebox("panel", "SpeechBubblePanel").bg_color, &"night", "SpeechBubblePanel")
	_assert_palette(theme.get_stylebox("panel", "SpeechBubblePanel").border_color, &"light_pink", "the border of SpeechBubblePanel")
	for state in ["normal", "hover"]:
		_assert_palette(theme.get_stylebox(state, "UpgradeOption").bg_color, &"plum", "UpgradeOption")
		_assert_palette(theme.get_stylebox(state, "UpgradeOption").border_color, &"violet", "the border of UpgradeOption")
	for state in ["pressed", "hover_pressed"]:
		_assert_palette(theme.get_stylebox(state, "UpgradeOption").bg_color, &"berry", "the selected UpgradeOption")
		_assert_palette(theme.get_stylebox(state, "UpgradeOption").border_color, &"light_pink", "the border of the selected one")
	for style_name in ["HudPanelStyle", "HudCornerPanelStyle"]:
		var style = load("res://ui/hud/theme/%s.tres" % style_name)
		_assert_palette(style.bg_color, &"night", style_name)
		_assert_palette(style.border_color, &"night", style_name)
	var details_style = load("res://ships/upgrades/ui/upgrade-details/UpgradeDetailsStyle.tres")
	_assert_palette(details_style.bg_color, &"plum", "UpgradeDetailsStyle")
	_assert_palette(details_style.border_color, &"violet", "the border of UpgradeDetailsStyle")
	var prompt = load("res://ui/hud/wormhole-prompt/WormholePrompt.tscn").instantiate()
	var pulse = prompt.get_node("AnimationPlayer").get_animation("pulse")
	_assert_palette(pulse.track_get_key_value(0, 1), &"light_pink", "the pulse of WormholePrompt")
	prompt.free()

func test_a_scene_takes_the_colors_of_the_palette_and_keeps_its_opacity():
	var parent = Node2D.new()
	parent.modulate = Color(0, 0, 0, 0.4)
	var palette_colors = PaletteColors.new()
	palette_colors.colors[".:modulate"] = &"pink"
	parent.add_child(palette_colors)
	add_child(parent)
	assert_eq(parent.modulate, Palette.color(&"pink", parent.modulate.a))
	assert_almost_eq(parent.modulate.a, 0.4)
	parent.free()

## An unknown node or color logs an error, which fails the test
func test_every_scene_finds_its_nodes_and_colors():
	for path in ["res://shared/health/ProgressBar.tscn",
			"res://ui/hud/fleet-progression/FleetProgression.tscn", "res://ships/SpeechBubble.tscn",
			"res://weapons/projectiles/laser/Laser.tscn", "res://ui/hud/sector-info/SectorTitle.tscn",
			"res://ui/level-change/LevelChange.tscn", "res://shared/shield/Shield.tscn",
			"res://ships/upgrades/ui/upgrade-menu/UpgradeMenu.tscn",
			"res://ui/game-over/GameOver.tscn", "res://ui/level-end/LevelEnd.tscn"]:
		var scene = load(path).instantiate()
		add_child(scene)
		var palette_colors = scene.get_node("PaletteColors")
		assert_false(palette_colors.colors.is_empty(), path)
		for key in palette_colors.colors:
			var found = scene.get_node_and_resource(key)
			var value = scene.get_node(NodePath(NodePath(key).get_concatenated_names())) \
				.get_indexed(NodePath(NodePath(key).get_concatenated_subnames()))
			assert_not_null(found[0], key)
			_assert_palette(value, palette_colors.colors[key], "%s %s" % [path, key])
		scene.free()

func test_the_healing_laser_and_the_health_of_the_enemies_keep_their_own_color():
	var laser = load("res://weapons/projectiles/laser/HealingLaser.tscn").instantiate()
	add_child(laser)
	assert_true(laser.get_node("Line2D").modulate.g > 0.9, "the healing laser is green")
	laser.free()
	var enemy = load("res://ships/enemies/AbstractEnemy.tscn").instantiate()
	var bar = enemy.get_node("UI/HealthBar")
	enemy.get_node("UI").remove_child(bar)
	bar.owner = null
	bar.set_script(null)
	add_child(bar)
	assert_true(bar.tint_progress.b < 0.3, "the health of the enemies is red")
	bar.free()
	enemy.free()

func test_the_low_health_warning_pulses_a_single_bar():
	var bars = []
	for i in 2:
		var bar = load("res://ui/hud/health/HealthHUD.tscn").instantiate()
		add_child(bar)
		bars.append(bar)
	bars[0].health_fill.bg_color = Color.RED
	assert_eq(bars[0].health_bar.get_theme_stylebox("fill").bg_color, Color.RED)
	_assert_palette(bars[1].health_bar.get_theme_stylebox("fill").bg_color, &"rose", "the other bar")
	_assert_palette(ThemeDB.get_project_theme().get_stylebox("fill", "HealthBar").bg_color, &"rose", "the theme")
	for bar in bars:
		bar.free()
