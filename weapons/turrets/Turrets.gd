extends Node2D
class_name Turrets

## The "Turrets" node of whoever shoots: the turrets are its children, drop some in it to arm the ship.
## Every ship has one (see AbstractShip.tscn), empty when it has no weapon.

func all() -> Array[AbstractTurret]:
	var turrets: Array[AbstractTurret] = []
	turrets.assign(get_children())
	return turrets

## Whoever carries them: not aimed at, and its velocity adds up to the bullets
func init(shooter: PhysicsBody2D):
	for turret in all():
		turret.init(shooter)
