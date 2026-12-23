# Space Bear

![Screenshot](./docs/spacebear.png)

## Tests

Automated tests live in `test/unit/`: every `test_*.gd` file extends `TestCase`
and every `test_*` method in it is a test. Run them headless with Godot 4.8:

```sh
godot --headless --path . res://test/TestRunner.tscn
# only the files whose path contains one of these words
godot --headless --path . res://test/TestRunner.tscn -- health catalog
```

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

## Links to a sector

On the web, `?sector=4` at the end of the address starts straight into sector 4, with the fleet and ore of its
preset (`test/sectors/`): <https://bear-minimum-studio.github.io/space-bear/?sector=4>.

## Test scenes

Scenes to look at one part of the game on its own, run them from the editor or with
`godot --path . res://test/<scene>.tscn`:

- `TestLevelChange.tscn`: the between-sectors warp screen (keys 1, 2, 3 for each case).
- `TestLevelEnd.tscn`: the end screen and its endings (keys 1 to 8 for each case).
- `TestGameOver.tscn`: the game over, in the real game (keys 1 and 2: the pilot or the mothership dies, 3: start over).
- `TestRegroup.tscn`: the first sector, with an autopilot bringing the scattered fleet back
  (A: autopilot on/off, G: gather everyone at once, R: start over).
- `TestRouteChoice.tscn`: the choice of the route to sector 4, in the real game (keys 0 to 9: start over with that much fuel).

## Fuel and routes (proof of concept)

The jumps to sectors 4, 5 and 6 burn fuel. Each unit missing leaves the last ship of the convoy behind.
Before sector 4, the player picks a route: the meteor belt (ore, expensive jump) or the enemy refinery (cheap jump, fuel to steal).

- The routes are resources in `world/routes/`, listed in `routes` on `game/Game.tscn`. Several routes to a sector make a choice.
- `test/sectors/Sector4Raid.tscn` starts straight into the refinery.
- The bot of the balance runs takes the route given by `--set route=0` (belt) or `route=1` (refinery).
