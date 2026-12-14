# Leviathan

A first-person adventure for two people on separate PCs. A human and a robot explore a living world where ancient engineering meets fantastical anatomy. Either character must be enjoyable on either input device.

## Playable build

[Quick start](QUICKSTART.md) covers Linux and Windows, hosting and controls. Try one chapter with `./play-preview.sh` on Linux or add `--preview` to the server command for two PCs. The preview keeps separate progress and roles. Calibration starts by default. The story server connects 20 chapters with 19 continuous walks and rides. Both players must reach the next chapter before it starts.

For one player, see [First Breath solo](SOLO.md). Use `--server --story --playtest` for a shared break after chapter one. See [LAN beta distribution](beta/README.md) for versioned archives, address configuration and the download site.

For a standalone walk with a local companion, see [The Sunward Eye](game/labs/vista/README.md). Start as either visitor or switch viewpoints during the walk.

The score changes as the pair separate and reunite. Room acoustics affect footsteps and nearby sounds. Music recedes for listening puzzles. The campaign supports optional [AI-generated story voice](STORY_VOICE.md) with subtitles and a separate volume control.

Automated tests cover two real ENet clients, a server restart, role recovery, a complete automated route with simulated packet loss, and failure recovery. Software Vulkan renders the scenes in development. Windows launch, home Wi-Fi, Bluetooth input, speaker balance, GPU performance and human playtime remain unverified.

## What an evening feels like

Give the pair a distant landmark worth walking towards. Let them discover how the landscape works by trying things together. Split their paths, keep them in sight of each other where possible, then give them a reason to be delighted when they meet again. Leave quiet stretches to enjoy the view.

Build on three pleasures from The Drowned Station — finding a way through moving spaces, improvising together during a developing emergency, and bringing everything learned into a satisfying finale. Each player should get to discover, propose and act. Avoid long waits while a partner operates something.

- Aim for 6–10 hours across several evenings in a continuous, authored world. Measure pacing from play before expanding.
- Use colour, light, scale, spatial sound and visible changes in the landscape to tell an emotional story. Mix environmental clues, conversations, records and short cinematic moments. Keep horror occasional and follow it with relief.
- Offer optional hints in stages, from a useful observation to an explicit next step. Allow time to discuss and experiment.
- Keep combat occasional. Reward positioning, cooperation and creative use of the environment. Avoid precision aiming or tight simultaneous inputs as progression requirements.
- Discover tools and upgrades. Skip hunger and shelter chores. Allow rescues, quick retries and persistent shared progress. Preserve equipment and solved puzzles after a wipe.

## Architecture

Godot 4.5.1 with matching export templates builds native Linux and Windows clients from typed GDScript. A headless authoritative server connects two clients using ENet over UDP. Host on the Linux gaming PC first. Keep saves in a configurable directory so a single Kubernetes pod with persistent storage is an option later.

The server owns puzzle state, progression and checkpoints. Clients respond immediately to local movement and smooth remote movement. On disconnect, pause dangerous events, reserve the missing role and restore the shared state on rejoin. Test this over simulated Wi-Fi disruption.

Design for a Bluetooth Stadia pad, Xbox pad and mouse and keyboard. Support controller-only menus, remapping, sensitivity, dead zones, inverted look and adjustable aim assistance. Provide a spoiler-free input check. Mix for stereo speakers and headphones with captions and visual cues for essential sounds. Assume players can talk independently of the game.

## Local build and checks

Use Godot 4.5.1 standard with matching export templates. Set `GODOT` to the executable path if needed. Run `tests/build.sh` from this repository to create the two standalone ZIPs under `dist/`. Use `LEVIATHAN_OUT=dist/development tests/build.sh` to keep existing builds intact.

- `python3 tests/headless.py vista vista_robot` checks the Sunward Eye encounter from both viewpoints without rendering.
- `python3 tests/headless.py paper_fleet` checks optional discoveries from both player viewpoints.
- With a Vulkan display, run `godot --path game --resolution 480x270 --script ../tests/deck_frames.gd` to check that deck textures stay fixed across chapter handoffs.
- `python3 tests/headless.py cooperation grove prism aerie loom tide resonance` checks both roles, including shared actions interrupted by a rejoin. Use matching clients and server for the new puzzle rules. Existing campaign checkpoints still load.
- `python3 tests/headless.py canopy` checks the sculpted arches against the incoming and outgoing travel routes.
- `OUT="$PWD/dist/gallery" godot --path game --audio-driver Dummy --fixed-fps 30 --script ../tests/sunward.gd` captures both players’ starting views across all 20 chapters. Use a Vulkan display. The images contain spoilers.
- `python3 tests/network.py` checks calibration and session recovery on Linux. Set `BUILD=dist/Leviathan.x86_64` to use the export.
- `PREVIEW=1 python3 tests/network.py` drives two normal menu clients through the preview and a server restart. `BUILD` selects the server. Set `PREVIOUS_BUILD` to an Alpha Linux executable to also check protocol refusal and save upgrades on disposable copies.
- `STORY=1 python3 tests/network.py` runs both clients with one simulated unreliable connection. Logs contain spoilers. Select a region by name or zero-based index with `REGION`. Add `THROUGH` for an inclusive range. For example, `STORY=1 REGION=9 THROUGH=10 LOSSY_ROLE=0 python3 tests/network.py` puts the human on the unreliable connection.
- `STORY=1 STORY_JOBS=3 python3 tests/network.py` divides the campaign across three independent servers and alternates the unreliable connection. Routes overlap by one region to cover every transition. Omit `STORY_JOBS` for a continuous playthrough.
- `bash tests/menu.sh` checks menu reconnects, two local profiles, focus handling and clean shutdown against a loopback server.
- `python3 tests/headless.py` runs the standalone checks with a timeout and fails on script errors. Pass names to select checks, e.g. `python3 tests/headless.py transitions checkpoint`. The checkpoint, preview and travel tests need loopback sockets. Run `python3 tests/headless.py crossing travel travel_rejoin` for both roles across all connections, checkpoint restores, live reconnects and protocol rejection.

List the current chapter identifiers with `godot --headless --path game -- --list-regions`. To test a chapter locally, run `godot --headless --path game -- --server --bind=127.0.0.1 --story --test-region=10 --save=user://chapter-test.cfg` and join from the two standard clients. Use a new save filename each time. An existing save takes precedence over `--test-region`.

## Delivery and verification

1. **Prove the setup.** Launch two clients and a server. Join, choose roles, move, disconnect, rejoin and resume after a server restart. Export both platforms. Record which builds actually ran.
   Include a spoiler-free test scene with one animated character and representative scenery. Use Forward+ with a provisional target of 60 fps at 1440p on the RTX 3090. Provide a short hardware check for both PCs, the Bluetooth pad, audio and Wi-Fi. Software rendering can check composition only.
2. **Finish one short section.** Target 15–20 minutes with representative art, sound, exploration, a cooperative puzzle, an emergency, recovery and a quiet payoff. Review rendered footage, readability and pacing before producing more regions. Keep this section for the players to discover.
3. **Expand in playable increments.** Keep an end-to-end route working. Use automated players through normal inputs in both role assignments. Check that neither can complete cooperative challenges alone. Test hints, retries, packet loss, save reloads and recovery from unusual action orders.
4. **Reserve time for the ending and polish.** Run the full route on a clean save and across interrupted sessions. Separate automated results from real Windows, Linux, Bluetooth, audio and GPU checks.

Astra 6.3 builds. Opus independently reviews evidence and tries to find failures at milestone boundaries. Keep story details, solutions, screenshots and test walkthroughs out of player-facing progress reports. Track asset licences. Use original or appropriately licensed material with no paid services assumed.

Aim for one weekly allocation on each subscription, with a second week as the outer limit. Check available usage after setup and after the first section. Reserve a quarter of the budget for the ending, full runs and polish. Estimate how many sections fit using measured production cost. If the full length looks out of reach, propose a shorter complete arc before committing the remaining budget.
