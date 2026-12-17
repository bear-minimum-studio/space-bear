# Space Bear

![Screenshot](./spacebear.png)

## Tests

Automated tests live in `test/unit/`: every `test_*.gd` file extends `TestCase`
and every `test_*` method in it is a test. Run them headless with Godot 4.7:

```sh
godot --headless --path . res://test/TestRunner.tscn
# only the files whose path contains one of these words
godot --headless --path . res://test/TestRunner.tscn -- health catalog
```

On a fresh clone, run `godot --headless --path . --import` once first.
They also run on GitHub Actions on every push to `main` and every pull request.
