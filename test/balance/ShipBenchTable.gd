extends Node

## Prints what each upgrade is worth: see ShipBench. The same numbers at every run.
##   godot --headless --fixed-fps 60 --path . res://test/balance/ShipBench.tscn
## Only the upgrades whose name contains one of the words given after "--", if any.

func _ready():
	var bench = ShipBench.new()
	add_child(bench)
	var filters = OS.get_cmdline_user_args()
	print("%-15s %5s %10s %9s   %s" % ["", "ore", "damage/s", "per ore", "damage/s avoided against each wave: %s" % ", ".join(ShipBench.WAVES.keys())])
	for entry in ShipBench.all_upgrades():
		var element: ShipCatalogResourceElement = entry[0]
		if not filters.is_empty() and not Array(filters).any(func(word): return word.to_lower() in element.display_name.to_lower()):
			continue
		var line = "%-15s %5d" % [element.display_name, entry[1]]
		if ShipBench.is_armed(element):
			var firepower = await bench.firepower(element)
			line += " %10.1f %9.2f" % [firepower, firepower / entry[1]]
		else:
			line += " ".repeat(23)
			for wave in ShipBench.WAVES:
				var protection = await bench.protection(element, ShipBench.WAVES[wave])
				line += "%5.1f (%3d%%)" % [protection[0], roundi(100.0 * protection[1])]
		print(line)
	get_tree().quit()
