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
signal game_over
signal restart
signal mothership_advance
## Every tracked objective of the sector is done
signal sector_objectives_completed
## A message from the fleet's commander, shown by the HUD: (text: String)
signal radio_message
## Every queued commander message has been shown and faded out
signal radio_messages_done
## A message has been shown and faded out, all of its lines: (text: String), as it was sent
signal radio_message_done

signal asteroid_mined

signal selected_ship_changed
signal ship_upgraded

signal opening_ship_upgrades
signal closing_ship_upgrades
