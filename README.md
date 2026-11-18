# The Library

A free-to-use catalog of generic, reusable 2D game systems built in Godot
4.7 — menus, screen flow, placeholder movement/room mechanics, and dev
tooling, meant to be dropped into other projects rather than played as a game
in its own right.

Everything here is intentionally generic: no story, no characters, no
identifiable IP — just mechanics and placeholder visuals. See
[SYSTEMS.md](SYSTEMS.md) for the full, current list of what's implemented and where to find it,
[FILE_GUIDE.md](FILE_GUIDE.md) for a file-by-file breakdown of what each
script actually does, and [CHANGELOG.md](CHANGELOG.md) for how it got there.

## Free edition

This is the **free edition** of The Library: a complete, working set of
systems you can use in your own projects. The latest version, with more
systems and content, is sold separately: check the up-to-date version on
itch.io at https://meteori-k.itch.io/library

The free edition is also on itch.io: https://meteori-k.itch.io/library-free

## Requirements

- [Godot 4.7](https://godotengine.org) (stable)

## Running it

Open the project in Godot 4.7 and press F5, or run a specific scene directly:

```
godot --path . res://scenes/launch_screen/launch_screen.tscn
```

## Tests

`tests/` has one suite per system (items, rooms, drops, inventory, save, npc,
combat, devtools, movement, language, dialogic, chat, favor, gift, crafting,
arcade, coliseo, shooter, match3, tower_defense, runner, card_battler,
clash). They run headless and exit non-zero on failure, and double as usage
examples:

```
godot --headless --path . res://tests/items_test.tscn
```

The two smoke tests are a windowed screenshot harness (they need a real window
to render — `--headless` won't capture a viewport texture):

```
godot --path . res://tests/screens_smoke_test.tscn
godot --path . res://tests/worlds_smoke_test.tscn
```

## Editions and building

Two exports, one codebase (`export_presets.cfg`): **Dev** (everything: devtools
overlay, tests, tools) and **Release** (`tests/*` and `tools/*` excluded,
devtools disabled). Running from the editor is always Dev; preview Release with
`-- --edition=release`.

`export.bat` (project root) exports and verifies: `export.bat` = release;
also `dev`, `web` (browser build, no threads, checked for leaks the same way),
`zip` (source zip of the tracked files) and `all`. Builds go to `build/` (git-ignored). Needs Godot's export
templates for 4.7.2 installed, and Python on PATH for the leak check. Set the
`GODOT` env variable if the engine isn't at the default path in the script.

## License

Free to use, modify, and build into your own projects, including commercial
ones. If you sell a game or complete system made with it, mention that it was
made with The Library. You may not resell The Library itself, and addons or
extensions to it are not sellable either (share them for free); only games and
complete systems built with it are. See [LICENSE](LICENSE) for the exact terms
and [THIRD_PARTY.md](THIRD_PARTY.md) for the separate licenses of bundled
components (Pixelify Sans, Dialogic, and the character templates by Eris Esra).
