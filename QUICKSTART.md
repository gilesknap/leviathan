# Leviathan

Extract the ZIP for each PC. Use the same build on both. No engine installation is needed.

## Try one chapter

If your ZIP includes `SOLO.md`, you can play First Breath alone as Human with a local Robot. Run `./play-solo.sh` on Linux or open `play-solo.cmd` on Windows. Each run starts fresh and leaves shared saves alone.

### Two-player preview

The preview has its own checkpoint and roles. Both players see **Preview complete** at the end. Close the windows when you’re done.

- **One Linux PC** — Run `./play-preview.sh` in the extracted folder. It opens both roles automatically. Left-click once in each window to use the mouse, or use a controller. Switch with Alt+Tab. Closing both windows stops the local server. This launcher keeps a separate local preview.
- **Two PCs** — On a Linux host run `./Leviathan.x86_64 --headless -- --server --preview`. On a Windows host use just the first PowerShell line below. Open the normal game on each PC, enter `127.0.0.1` on the host and the host’s LAN address on the other PC, then choose different roles. Allow UDP 29418 on your trusted home network.
- **One Windows PC** — In PowerShell run the following commands in the extracted folder. Join different roles at `127.0.0.1` and switch with Alt+Tab.

```powershell
$server = Start-Process -FilePath .\Leviathan.exe -ArgumentList '--headless -- --server --preview' -PassThru
.\Leviathan.exe
.\Leviathan.exe -- --second
```

To stop a manual host, press Ctrl+C on Linux or run `Stop-Process -InputObject $server` in the same PowerShell session. Restart with the same roles to resume. Preview ignores `--save` and `--test-region`.

To replay, stop the server and rename only `preview.cfg` in the host’s save folder.

| Host | Default save folder |
| --- | --- |
| Linux launcher | `~/.local/share/leviathan-preview/host/godot/app_userdata/Leviathan/` |
| Linux manual | `~/.local/share/godot/app_userdata/Leviathan/` |
| Windows | `%APPDATA%\Godot\app_userdata\Leviathan\` |

## Calibration or campaign on two PCs

Both clients must be able to reach UDP 29418 on the Linux host. Use a trusted home network.

1. In the extracted Linux directory, start one server in a terminal and leave it running.
   - Spoiler-free calibration runs with `./Leviathan.x86_64 --headless -- --server`.
   - The adventure runs with `./Leviathan.x86_64 --headless -- --server --story`.
2. In another terminal start `./Leviathan.x86_64`. On Windows open `Leviathan.exe`.
3. Leave the local address as `127.0.0.1`. On Windows enter the Linux PC’s LAN address. Choose different roles.
4. In calibration, approach the beacon straight ahead. Sound both beacons and check that you see your companion move and hear two distinct notes.

## Calibration or campaign on one PC

Open three terminals in the extracted folder. Run each command in its own terminal. The server uses a separate solo adventure save.

| Window | Linux | Windows PowerShell |
| --- | --- | --- |
| Server | `./Leviathan.x86_64 --headless -- --server --story --save=user://solo.cfg` | `$server = Start-Process -FilePath .\Leviathan.exe -ArgumentList '--headless -- --server --story --save=user://solo.cfg' -PassThru` |
| First client | `./Leviathan.x86_64` | `.\Leviathan.exe` |
| Second client | `./Leviathan.x86_64 -- --second` | `.\Leviathan.exe -- --second` |

For beacon calibration, replace `--story --save=user://solo.cfg` with `--save=user://solo-calibration.cfg`.

Enter `127.0.0.1` in both clients and choose different roles. Use Alt+Tab to switch which window receives controls. Keep both windows visible if your desktop pauses minimised games. The second client keeps its own identity and settings in `user://player-second.cfg`. Use the same commands and roles to resume.

## Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move and look | WASD and mouse | Left and right sticks |
| Interact, assist or confirm | E | A |
| Ask for the next hint | H | Y |
| Locate companion for four seconds | Middle click | D-pad up (if unassigned) |
| Settings or resume | Esc | Start |
| Disconnect | Esc, then Disconnect | Start, then Disconnect |

Adjust mouse and controller sensitivity independently while connected. Choose Resume to save your settings. The online world keeps running while the menu is open.

Story dialogue can include AI-generated English voices. Subtitles stay on. In **Controls and sound**, turn **AI-generated story voice** down to **Captions only** to keep music and effects. **Master volume** controls all sound. Each profile saves its own levels.

Connect the pad before launch. The join menu remembers the server address and has settings for bindings, volume, fullscreen, sensitivity, stick dead zone and vertical inversion. Entering a new address requires a keyboard.

Both clients and the server must use the same build. **Back up your story save before starting Beta.** Beta upgrades Alpha saves in place on startup. Alpha cannot open the upgraded save. To return to Alpha, use your backup. You resume in your saved region, skipping any new regions before it. Saves already in the original finale keep that ending. To play all 20 chapters while keeping your old save, start a new adventure with `./Leviathan.x86_64 --headless -- --server --story --save=user://expansion.cfg` using a filename you haven’t used before.

In a new adventure, walk or ride between all 20 chapters. Board together and follow the prompts to your own landing. You can arrive separately. The next chapter starts when both of you are in place. Use **Hint** for directions. Some older saves still ask both players to confirm.

Progress saves on the host at checkpoints. Rejoin with your previous role to pick up where you left off. Restarting the host during a crossing can return you to its start. Calibration and story have separate saves. To replay either mode without losing progress, add `--save=/absolute/path/new.cfg` after `--`. To clear role ownership while keeping progress, start the server once with `--reset-roles`.

If Linux reports permission denied after extraction, run `chmod +x Leviathan.x86_64 play-preview.sh`.

## LAN beta playtest

Use matching beta builds on the server and both PCs. If the host is already running, just launch the game on each PC. Check the editable address, then choose Human on one PC and Robot on the other. A one-line file named `server.txt` beside the executable can supply a hostname or IP on either platform. It overrides the remembered address on launch. Remove it to use the remembered address, or launch with `-- --host=HOSTNAME` to override it. Local preview always joins loopback.

To host with a break after chapter one, run `./Leviathan.x86_64 --headless -- --server --story --playtest`. This uses the normal story save. To keep a separate adventure, append `--save=user://playtest.cfg` every time. At the break, chapter two is already saved. Use the D-pad and A, arrow keys and Enter, or mouse to choose.

Settings are unavailable at the break. Closing your window keeps the save and disconnects only you.

- **Continue together** needs both votes. A disconnect resets votes. Rejoin with the same roles.
- **Save and finish for both** returns both players to the menu. Rejoin the same host to resume at chapter two. Restarting the host with the same save also resumes there.

Without `--playtest` the campaign continues seamlessly. Preview and calibration ignore the switch.
