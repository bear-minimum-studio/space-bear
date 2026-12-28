# Space Bear

![Screenshot](./docs/spacebear.png)

## Tests

Automated tests live in `test/unit/`: every `test_*.gd` file extends `TestCase`
and every `test_*` method in it is a test. Run them headless with Godot 4.8:

```sh
godot --headless --fixed-fps 60 --path . res://test/TestRunner.tscn
# only the files whose path contains one of these words
godot --headless --fixed-fps 60 --path . res://test/TestRunner.tscn -- health catalog
```

`--fixed-fps 60` runs the game as fast as possible instead of in real time.
On a fresh clone, run `godot --headless --path . --import` once first.
They also run on GitHub Actions on every push to `main` and every pull request.

## Balance runs

A bot plays the whole campaign, headless and about 60 times faster than real time: it flies the
pilot (brings the stranded ships back, shoots the enemies, then the rocks drifting toward the fleet,
then mines) and spends the ore with an upgrade strategy. `test/balance/balance.py` plays several
games per strategy in parallel, prints per-sector stats (ships lost, ore earned and left, upgrades,
lowest mothership health...) and checks them against balance targets:

```sh
python3 test/balance/balance.py                          # every strategy, 4 games each (~3 min)
python3 test/balance/balance.py --strategies balanced --seeds 8
# try other values without editing the game: price, ore, enemy_hp, enemy_dps, aim (pilot's skill)
python3 test/balance/balance.py --set ore=0.8 --sweep enemy_hp=1,1.2,1.5
```

Set `GODOT` to the Godot binary if it is not `godot`. The strategies and the bot are in
`test/balance/BalanceRun.gd`, the targets in `balance.py`. To watch the bot play one game:
`godot --path . res://test/TestBalance.tscn -- strategy=balanced`.

A single upgrade is measured by `test/balance/ShipBench.gd`, in a little fight without a pilot: how much damage its guns
do, how much of an attack its shield or its beams make up for, and what it is worth for its ore. The same command always
gives the same numbers. `test/unit/test_balance.gd` fails when an upgrade becomes useless or far too strong; to print the table:

```sh
godot --headless --fixed-fps 60 --path . res://test/balance/ShipBench.tscn
godot --headless --fixed-fps 60 --path . res://test/balance/ShipBench.tscn -- teddy polaris   # only some of them
# do the players who put all their ore in one kind of ship win too easily?
python3 test/balance/balance.py --strategies balanced,mono
```

## Links to a sector

On the web, `?sector=4` at the end of the address starts straight into sector 4, with the fleet and ore of its
preset (`test/sectors/`): <https://bear-minimum-studio.github.io/space-bear/?sector=4>.

## Sectors made at random

`world/generator/` makes sectors at random. A recipe (`recipes/*.tres`, edited in the inspector) is a kind of sector:
how much threat, ore, meteors or stranded ships it may hold, how often there are ships to save off the route, and which enemies. The difficulty gives an amount of
threat, spent on enemies that each have a price (`enemies/*.tres`). `SectorGenerator.plan(recipe, difficulty, seed)`
decides what is in the sector without loading it: the same seed always gives the same one.
Past difficulty 4, the enemies are also stronger, give less ore, and come for the civilians from behind and from the sides.

A generated sector is a scene that inherits `GeneratedWorld.tscn`, with its difficulty, put in `Game.worlds` like any other.
A sector decided during the run goes in `Game.planned_sectors`. The campaign doesn't use them yet: see
`TestSectorGenerator.tscn` and `TestRandomCampaign.tscn` below. To measure a recipe with the bot:
`godot --headless --fixed-fps 60 --path . res://test/TestBalance.tscn -- game=res://test/sectors/Sector4.tscn recipe=Ambush difficulty=3`

## Test scenes

Scenes to look at one part of the game on its own, run them from the editor or with
`godot --path . res://test/<scene>.tscn`:

- `TestLevelChange.tscn`: the between-sectors warp screen (keys 1, 2, 3 for each case).
- `TestLevelEnd.tscn`: the end screen and its endings (keys 1 to 8 for each case).
- `TestGameOver.tscn`: the game over, in the real game (keys 1 and 2: the pilot or the mothership dies, 3: start over).
- `TestSectorGenerator.tscn`: sectors made at random, in the real game (keys 1 to 5: kind of sector, N: another one,
  R: the same one again, + and -: difficulty).
- `TestRandomCampaign.tscn`: a longer game, 10 sectors: the 6 of the campaign, then 4 harder and harder ones made at random.
- `TestHomecoming.tscn`: the end of the game, the fleet arriving at its new home (R: start over).
- `TestUpgradeMenu.tscn`: the upgrade menu, in the real game (keys 1 to 5: a civilian ship, a turret ship, a transport,
  a cruiser, a giant shield ship, 6: without enough ore, 7: the mothership, R: start over).
- `TestMotherShipUpgrades.tscn`: the upgrades of the mothership, in the real game (keys 1 and 2: the next level of the
  shield or the guns, 3: every ship of the fleet goes up one level, 4: a wave from ahead, 5: damages the hull of the fleet, R: start over).
- `TestLateEnemies.tscn`: the enemies of the last sectors, in the real game (keys 1 to 4: a wave with a shield, with a healer,
  with missiles, with all of them, 5: the turret ships of the fleet get missiles, R: start over).
- `TestRegroup.tscn`: the first sector, with an autopilot bringing the scattered fleet back
  (A: autopilot on/off, G: gather everyone at once, R: start over).
- `TestInputPrompts.tscn`: the controls of the game with their button images (`ui/input-prompts/`), and the other images available.

## Button images

`ui/input-prompts/` has the images of the Xbox buttons, the mouse and the keys (16 px high), from
[Input Prompts Pixel 16×](https://kenney.nl/assets/input-prompts-pixel-16) by Kenney (CC0), recolored with the palette of the game.
An `InputPrompt` node (`InputPrompt.gd`) shows its child named `Mouse`, `Controller` or `Touch`, for what the player is using.
