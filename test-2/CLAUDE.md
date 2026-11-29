# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Godot 4.7 project ("test-2") using the Forward Plus renderer (D3D12 on Windows) and Jolt Physics for 3D. It is a small 2D prototype:
- Rooms live in `rooms/`. `rooms/meadow.tscn` (the main scene, root node `Meadow`): a 2304x1296 room (2x2 screens) with a `ColorRect` floor, decorative `ColorRect` patches under `Decor`, four `StaticBody2D` walls just outside the edges, and a `Player` instance. The `Ground` node is in the `camera_bounds` group. If you resize the room, update the wall shapes/positions to match (camera limits follow automatically).
- `player/player_camera.gd`: the Player's `Camera2D` (defined in `player.tscn`, with shared smoothing settings). On `_ready` it sets its limits from the first node in the `camera_bounds` group (a `Control`'s rect or a `TileMapLayer`'s used tiles). Every level must put one node in that group, or the camera has no limits and a warning is printed.
- Physics interpolation is on, so `Camera2D` must use `process_callback = 0` (physics) or Godot warns and overrides it.
- `player/player.tscn` + `player/player.gd`: a `CharacterBody2D` with four-directional movement (no diagonals). If several direction keys are held, the most recently pressed one wins. Held keys are tracked in `_held` and updated by polling in `_physics_process`.
- Input actions `move_up`/`move_down`/`move_left`/`move_right` (WASD + arrow keys) are defined in `project.godot`.
- `rooms/stone_hall.tscn`: a second, 1152x1944 room (one screen wide, three tall) with inner walls and pillars/crates under the `Obstacles` `StaticBody2D` (each `CollisionShape2D` has a `Visual` `ColorRect` child sized to match). Its `Floor` is the `camera_bounds` node.
- Rooms are linked by doors. `door/door.tscn` + `door/door.gd` (`class_name Door`) is a 64x64 `Area2D` tile in the `doors` group. Set `target_scene` (the room to load), `target_door` (the name of the Door node in that room where the player arrives) and `spawn_offset` (where a player arriving through *this* door is placed, relative to it; point it into the room so the player doesn't land on the door). `target_scene` is a plain path string, so after moving or renaming a room, check (and fix by hand if needed) every door that points to it. `meadow.tscn`'s `DoorToHall` and `stone_hall.tscn`'s `DoorToMeadow` point at each other. Put door nodes before `Player` in the tree so the player draws on top.
- `scene_changer/scene_changer.gd` is the `SceneChanger` autoload (a `CanvasLayer` with a black overlay). `change_room()` pauses the tree, fades to black, changes scene, moves the `player`-group node to the target door's spawn point (resetting physics interpolation and camera smoothing), then fades back in. The Player root node is in the `player` group.
- Don't reference autoloads by their global name (e.g. `SceneChanger.foo()`) in scripts like `door.gd`. If the autoload isn't registered (an editor that was open when `project.godot` was edited, or `--script` runs that load scenes in `_init`), the script fails to compile and the inspector silently hides all its exports. Use `get_node_or_null(^"/root/SceneChanger")` instead. In `--script` test scripts, do the work from `_initialize` (deferred), not `_init`.
- If `project.godot` is edited on disk while the editor is open, use Project > Reload Current Project before changing any project settings, or the editor will overwrite the file with its stale copy.
- `node_2d.tscn` is the unused original starter scene.

Current state worth knowing:
- This project lives in a subfolder of a git repository (the repo root is the parent `test-1` folder, which has its own broader Godot `.gitignore`). `res://` refers to this `test-2` folder, not the repo root. The `git` command is not on PATH on this machine.

## Commands

No Godot executable is on PATH. Use the full path to the editor/console binary (referred to as `godot` below). On this machine: `C:\Users\juumy\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe` (note: the `.exe`-named path segment is a folder). On Windows, the `_console.exe` build prints output to the terminal.

```
godot --path . -e                 # open the project in the editor
godot --path . node_2d.tscn       # run a specific scene
godot --path . --headless --quit  # import resources and check scripts for parse errors
godot --path . --headless --script res://some_script.gd   # run a standalone script (must extend SceneTree or MainLoop)
```

There is no test framework, linter or export preset set up yet.

## Conventions

- Files are UTF-8 (`.editorconfig`). GDScript uses tabs for indentation, as in the editor's default template. Use static typing (`-> void`, `delta: float`).
- Reference resources with `res://` paths. Godot 4 writes `*.uid` sidecar files for scripts and `uid://` references in `.tscn` files. When you move or rename a script or resource, keep its `.uid` file with it and don't hand-edit UIDs.
- Prefer changing `project.godot`, `.tscn` and `*.import` files through the editor. If you edit them by hand, keep the existing format exactly.
- `.godot/` is a generated cache and is git-ignored. Never edit it.
