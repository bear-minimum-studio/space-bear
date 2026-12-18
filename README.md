# Space Bear

![Screenshot](./spacebear.png)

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

## Test scenes

Scenes to look at one part of the game on its own, run them from the editor or with
`godot --path . res://test/<scene>.tscn`:

- `TestLevelChange.tscn`: the between-sectors warp screen (keys 1, 2, 3 for each case).
- `TestRegroup.tscn`: the first sector, with an autopilot bringing the scattered fleet back
  (A: autopilot on/off, G: gather everyone at once, R: start over).
