# The Sunward Eye

A standalone, spoiler-free study for Godot 4.5.1 Forward+. Run from the repository root with the Godot binary on your path.

```sh
godot --path game res://labs/vista/vista.tscn
godot --path game res://labs/vista/vista.tscn -- --robot
```

Walk with your companion to the last bend. Wait together and look slightly up and left. The eye stays open until both visitors return past the middle of the garden. Approach together again to repeat the encounter.

Add `--open-eye` after `--` for the original awake entrance and blink. Both versions use the calibration deck’s 76° vertical field of view.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move and look | WASD and mouse | Left and right sticks |
| Ask the companion to wait or follow | E | A |
| Change places and leave the other visitor waiting | Tab | Y |
| Exit | Esc | Start |

Both visitors are local. The study uses the campaign's default bindings, eye heights and companion models. It has no server, profile, audio or save.

## Capture

Use a Vulkan display and a debug build of Godot. These scripts run outside the game folder. They write 1280×720 PNGs and per-frame counters to an existing directory.

```sh
export OUT="$PWD/.tools/vista"
mkdir -p "$OUT"
godot --path game --rendering-driver vulkan --script ../tests/vista_alpha.gd
godot --path game --rendering-driver vulkan --script ../tests/vista_clearance.gd
godot --path game --rendering-driver vulkan --fixed-fps 10 --script ../tests/vista.gd -- --sequence
godot --path game --rendering-driver vulkan --fixed-fps 10 --script ../tests/vista.gd -- --sequence --robot
```

Role 0 is the diver and role 1 is the robot. Play each role’s `walk` frames followed by its `motion` frames at 10 fps. Omit `--sequence` for selected frames or replace it with `--open-eye` for the awake entrance. Only the capture script turns the camera automatically.

The clearance check samples all 164 fish against both eye positions at 60 Hz on four routes, including separated and moving visitors. It reads instance transforms from the Vulkan renderer.

The tests check separate and paired approaches, repeat visits, both eye heights and, when focused, synthetic input events. The Alpha comparison stages a local calibration session at its normal spawns. JSONL records draw calls, primitives and wall time between post-draw samples in milliseconds. Capture speed depends on the renderer and machine load. The requested simulation rate is independent of that timing.
