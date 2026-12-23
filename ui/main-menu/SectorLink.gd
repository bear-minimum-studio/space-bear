class_name SectorLink

## On the web, a link can start straight into a sector: "?sector=4" at the end of the address
## opens the same ready-made fleet as the preset of the sector in test/sectors/

const FIRST_SECTOR_SCENE = "res://game/Game.tscn"
const PRESET_SCENE = "res://test/sectors/Sector%d.tscn"

## The scene the address of the page asks for, "" if it does not ask for any
static func requested_scene() -> String:
	if not OS.has_feature("web"):
		return ""
	return scene_for(str(JavaScriptBridge.eval("window.location.search", true)))

## query: what follows the address, like "?sector=4&other=1". "" if there is no such sector.
static func scene_for(query: String) -> String:
	for parameter in query.trim_prefix("?").split("&"):
		var parts = parameter.split("=")
		if parts.size() != 2 or parts[0] != "sector" or not parts[1].is_valid_int():
			continue
		var sector = int(parts[1])
		# The first one has no preset: it is where the game starts, here without the prologue
		var scene = FIRST_SECTOR_SCENE if sector == 1 else PRESET_SCENE % sector
		return scene if ResourceLoader.exists(scene) else ""
	return ""
