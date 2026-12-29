class_name ShipLook
extends Node2D

## A drawing of a ship, without the ship: its hull, its flames, its turrets and its shield, as plain sprites.
## Made from a ship, or from the scene of an upgrade that nothing needs to put in the game.

const SHIELD_SCENE = preload("res://shared/shield/Shield.tscn")

var hull: Sprite2D
var flames: Sprite2D
var turrets: Array[Sprite2D] = []
var shields: Array[Sprite2D] = []

## The whole new ship, or the part to mount on it
static func of_scene(scene: PackedScene) -> ShipLook:
	var source = scene.instantiate()
	var look = of(source)
	source.free()
	return look

## Everything there is to see on a ship, or on a part to mount on one
static func of(source: Node2D) -> ShipLook:
	var look = ShipLook.new()
	if source is AbstractShip:
		look.hull = look._copy(source.get_node("Ship"), Transform2D.IDENTITY)
		look.flames = look._copy(source.get_node("Flammes"), Transform2D.IDENTITY)
	elif source is MotherShipModule and source.shield_max_health > 0:
		# It has no shield of its own: it enlarges the one of the mothership
		var shield: Shield = SHIELD_SCENE.instantiate()
		shield.shield_size = source.shield_size
		look._add_shield(shield, Transform2D.IDENTITY)
		shield.free()
	look._add_equipment_of(source, Transform2D.IDENTITY)
	return look

## What an upgrade changes on the ship: the whole new ship when its hull is another one.
## Otherwise only what comes in addition to what the ship has: turrets, a larger shield...
static func of_upgrade(ship: AbstractShip, upgrade: ShipCatalogResourceElement) -> ShipLook:
	var look = of_scene(upgrade.scene)
	if look.hull != null and look.hull.texture != ship.ship.texture:
		return look
	var current = of(ship)
	look._remove_what_is_on(current)
	current.free()
	return look

func has_new_hull() -> bool:
	return hull != null

func is_empty() -> bool:
	return get_child_count() == 0

## The room it takes, around its origin: what is drawn, not the empty margins of the images. The shield only counts when there is nothing else to see.
func bounds() -> Rect2:
	var solid = get_children().filter(func(sprite): return not sprite in shields)
	var room = Rect2()
	for sprite in (shields if solid.is_empty() else solid):
		var sprite_room = sprite.transform * (sprite.get_rect() if sprite in shields else _drawn_rect(sprite))
		room = room.merge(sprite_room) if room.has_area() else sprite_room
	return room

func _drawn_rect(sprite: Sprite2D) -> Rect2:
	var drawn = Rect2(sprite.texture.get_image().get_used_rect())
	return Rect2(sprite.get_rect().position + drawn.position, drawn.size)

func _add_equipment_of(node: Node, from_ship: Transform2D):
	for child in node.get_children():
		if not child is Node2D:
			continue
		if child is AbstractTurret:
			# Wherever it aims at the moment, the turret is drawn at rest
			var rest = child.default_rotation if child.is_node_ready() else child.rotation
			var icon = child.get_node_or_null("Icon")
			if icon != null:
				turrets.append(_copy(icon, from_ship * Transform2D(rest, child.scale, 0.0, child.position)))
		elif child is Shield:
			_add_shield(child, from_ship * child.transform)
		else:
			_add_equipment_of(child, from_ship * child.transform)

func _add_shield(shield: Shield, from_ship: Transform2D):
	var bubble = _copy(shield.get_node("Sprite2D"), from_ship)
	bubble.scale = Vector2.ONE * shield.shield_size * Shield.SPRITE_SCALE_PER_SIZE
	bubble.use_parent_material = false
	bubble.material = shield.get_node("Sprite2D").material
	bubble.z_index = shield.z_index
	shields.append(bubble)

func _copy(sprite: Sprite2D, from_ship: Transform2D) -> Sprite2D:
	var copy = Sprite2D.new()
	copy.texture = sprite.texture
	copy.offset = sprite.offset
	copy.transform = from_ship * sprite.transform
	# To give the whole drawing an outline, except the shield
	copy.use_parent_material = true
	add_child(copy)
	return copy

func _remove_what_is_on(other: ShipLook):
	for sprite in [hull, flames]:
		if sprite != null:
			sprite.free()
	hull = null
	flames = null
	turrets = _remove_known(turrets, other.turrets)
	shields = _remove_known(shields, other.shields)

func _remove_known(sprites: Array[Sprite2D], known: Array[Sprite2D]) -> Array[Sprite2D]:
	var added: Array[Sprite2D] = []
	for sprite in sprites:
		if known.any(func(other): return _is_same(sprite, other)):
			sprite.free()
		else:
			added.append(sprite)
	return added

func _is_same(sprite: Sprite2D, other: Sprite2D) -> bool:
	return sprite.texture == other.texture and sprite.position.is_equal_approx(other.position) \
		and sprite.scale.is_equal_approx(other.scale)
