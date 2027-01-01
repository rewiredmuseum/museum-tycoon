# museum-tycoon
Museum Tycoon Game

Open `godot/project.godot` in Godot 4.7.2 and press F5.

Live radio by [LTBR.FM](https://www.ltbr.fm). While the radio is on, the game
connects to `stream.ltbr.fm`.

Press Ctrl+Shift+C in the museum for the cheat bar, or F1 for the list.

The game uses Godot's Forward+ renderer and falls back to OpenGL on older
computers. Menu > Graphics lowers the detail.

Tests: `cd godot`, then `godot --headless --script tests/features.gd` (and the
other files in `tests/`).
