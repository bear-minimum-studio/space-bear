extends Node

signal player_hp_changed(health: int, max_health: int, difference: int)
signal player_shield_hp_changed(health: int, max_health: int, difference: int)
signal mothership_hp_changed(health: int, max_health: int, difference: int)
signal mothership_shield_hp_changed(health: int, max_health: int, difference: int)
## Sent right before the ship is freed
signal dead_ship(ship: Node2D)
signal ship_hurt(ship: Node2D)

signal game_ready
signal convoy_reached_wormhole
signal player_reached_wormhole
## The whole fleet is through the wormhole: the pilot must fly into it to leave the sector
signal pilot_must_jump
## The pilot is going through the wormhole
signal pilot_jumping
signal game_over(reason: GameOver.Reasons)
signal restart
## Progress toward the wormhole, from 0 to 1
signal mothership_advance(progress: float)
## Every tracked objective of the sector is done
signal sector_objectives_completed
## A message from the fleet's commander, shown by the HUD
signal radio_message(text: String)
## Every queued commander message has been shown and faded out
signal radio_messages_done
## An objective step of the sector shows up, counted from 0
signal objective_step_shown(step: int)

signal asteroid_mined
## The pilot took a fuel tank
signal fuel_collected
## A stranded ship of the fleet was found by the pilot and joins the line
signal ship_rescued(ship: AbstractCivilianShip)

## null when no ship is selected anymore
signal selected_ship_changed(ship: Node2D)
## The ship that replaces the upgraded one
signal ship_upgraded(new_ship: AbstractCivilianShip)

signal opening_ship_upgrades(ship: AbstractCivilianShip)
signal closing_ship_upgrades

## A commander message is on screen, or waiting for its turn. Ships keep quiet meanwhile:
## one voice at a time.
var radio_playing = false
