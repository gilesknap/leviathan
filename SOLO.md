# First Breath solo demo

Extract the game first. Run `./play-solo.sh` on Linux or double-click
`play-solo.cmd` on Windows. If Linux lost the execute bits, run
`chmod +x Leviathan.x86_64 play-solo.sh` once.

You play Human in one window. Robot is a local, rule-based partner.
No account, Internet connection, second PC or external AI service is needed.

- Follow Robot's words at the bottom of the screen. Find the named reed on
  your left and use the displayed interaction button. Robot plays its own side.
- Stand on the near amber disc while Robot goes under the arch. Take the left
  discs beyond it. In the feeding vault, watch for your turn to mark or
  dislodge. Stand on the centre rib to shield you both while Robot acts.
- Choose Moon or Star yourself. Use either wheel. Robot follows your choice
  and releases the other line. Board together, then walk to the far edge
  of the landing until **End of solo demo** appears.

Close the window or choose Quit in settings. Each run starts chapter one
fresh. The host and both players use loopback within one process. Closing
it stops all three. The game removes its random `solo-<id>.cfg` checkpoint
and role claims on normal exit. An interrupted run may leave an unused file.
Only `solo-player.cfg` keeps your demo controls and settings between runs.
The campaign, calibration and two-window preview keep their own files.

## Building and checking

From source, put Godot 4.5.1 on PATH as `godot` or set `GODOT` to the
Linux executable. Use the same launcher from the repository root.
Run `tests/solo.sh` on Linux to exercise the launcher with a headless
source build, real ENet peers, scripted Human inputs, Star and the right
wheel, campaign file sentinels and shutdown checks. To run the same checks on an extracted Linux beta,
use `BUILD=/path/to/Leviathan.x86_64 tests/solo.sh`. The test wraps the
launcher’s binary to add headless mode and the scripted player.

The [versioned beta packages](beta/README.md) include `play-solo.sh` (mode 755) beside `Leviathan.x86_64` in the Linux
ZIP and `play-solo.cmd` beside `Leviathan.exe` in the Windows ZIP.
Both include this guide. Both launchers pass `-- --solo` to the normal
export. No extra server binary or other runtime is required.
