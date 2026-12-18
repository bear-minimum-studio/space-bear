extends Node

signal player_hp_changed
signal player_shield_hp_changed
signal mothership_hp_changed
signal mothership_shield_hp_changed
signal dead_ship
signal ship_hurt

signal game_ready
signal convoy_reached_wormhole
signal player_reached_wormhole
## The whole fleet is through the wormhole: the pilot must fly into it to leave the sector
signal pilot_must_jump
## The pilot is going through the wormhole
signal pilot_jumping
signal game_over
signal restart
signal mothership_advance
## Every tracked objective of the sector is done
signal sector_objectives_completed
## A message from the fleet's commander, shown by the HUD: (text: String)
signal radio_message
## Every queued commander message has been shown and faded out
signal radio_messages_done
## An objective step of the sector shows up: (step: int), counted from 0
signal objective_step_shown

signal asteroid_mined
## A stranded ship of the fleet was found by the pilot and joins the line: (ship)
signal ship_rescued

signal selected_ship_changed
signal ship_upgraded

signal opening_ship_upgrades
signal closing_ship_upgrades

## A commander message is on screen, or waiting for its turn. Ships keep quiet meanwhile:
## one voice at a time.
var radio_playing = false
