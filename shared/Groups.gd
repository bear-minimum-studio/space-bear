class_name Groups

## Names of the node groups the scripts look for. The scenes put their nodes in some of them,
## in the Groups tab of the editor: keep both in sync.

## The game itself, whatever sector it starts from
const GAME = "game"
## The ships that travel with the mothership, itself included
const FLOCK = "flock"
## What the enemies chase and shoot: the fleet and the pilot
const ALLY = "ally"
const ENEMY = "enemy"
## Ships already through the wormhole, waiting for the next sector
const JUMPED = "jumped"
## Ships of the fleet waiting for the pilot to bring them back
const STRANDED = "stranded"
## Asteroids that still have ore
const RESOURCES_DEPOSIT = "resources-deposit"
## Fuel tanks to steal
const FUEL = "fuel"
## Asteroids that threaten the fleet
const DRIFTING_ASTEROIDS = "drifting-asteroids"
