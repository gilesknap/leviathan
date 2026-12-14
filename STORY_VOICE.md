# Story voice

Each client plays AI-generated English dialogue locally. The existing subtitles set the words and timing. Speaker labels stay on screen and an AI disclosure appears during playback. Hints, prompts and routine feedback stay unvoiced.

In **Controls and sound**, use the D-pad to reach **AI-generated story voice** below master volume. Left and right change this profile's level in 10% steps. The default is 80%. At zero, **Captions only** leaves all other sound in place. Start saves the setting. Changes to a muted line take effect on the next cue.

Hints and changing captions immediately interrupt speech. When one reading cuts into another there’s a 160 ms pause before the new voice starts. A brief return to the same trigger won’t restart the line. Play continues throughout.

The score dips by 4 dB under speech and returns gradually. Listening puzzles keep their quieter score and reduce speech to 70% of the chosen level. Footsteps, spatial effects and puzzle instruments keep their own levels.

## Permissions and production

- [Supertone Inc., Supertonic 3](https://huggingface.co/Supertone/supertonic-3/tree/3cadd1ee6394adea1bd021217a0e650ede09a323) © 2026. Verified the ONNX files, configuration, voice presets and licence against the publisher's file hashes for this revision.
- The [BigScience Open RAIL-M licence](https://huggingface.co/Supertone/supertonic-3/blob/3cadd1ee6394adea1bd021217a0e650ede09a323/LICENSE) permits content creation (§5). The licensor claims no rights in generated output subject to the licence (§6). This fictional game can distribute the rendered audio under those conditions. Keep the explicit AI disclosure with playback and any standalone samples, and observe Attachment A, including its restrictions on impersonation. Model redistribution terms (§4) apply separately.
- Local synthesis used the [Supertonic Python SDK](https://pypi.org/project/supertonic/1.3.1/) (MIT). No reference recordings, voice cloning, external samples, paid services or project uploads. Only finished 24 kHz mono Ogg Vorbis files and their Godot import settings ship. No model, SDK, hosted API or system voice is needed.
- In the original eight recordings, cue 01 blends M1/M4/M3 (61/25/14%) through a narrow radio filter. Cue 04 blends F4/M1/M4 (40/40/20%) with light modulation. The remaining cues blend F5/F1/F3 (48/31/21%) with a closer sound. Individual phrases have directed pauses, pacing, pitch and emphasis. Each file carries an AI disclosure in its Vorbis tags.
- The human uses M1/M4/M3 (61/25/14%) with a little warmth. The robot uses F4/M1/M4 (40/40/20%), subtle 42 Hz modulation and a short modulated double behind the dry voice. The 85 clips contain 101 turns, with both halves of each of the 16 exchanges in one recording.
- The 65 additional archive and character recordings cover 69 campaign captions and seven legacy aliases. Together with the original eight and the pair’s dialogue, there are 158 recordings for 169 subtitle matches.

## Integration checks

Each recording matches a region and the full subtitle, including speaker labels and spacing. The preview opening waits for both players. A completed preview has no further dialogue. Rejoining can replay the current line. No audio data travels over the network.

Run `python3 tests/headless.py story_voice voice_catalog campaign_audio transitions score` with Godot 4.5.1. Development checkouts can run with just the original eight clips. With both `game/voice/pair.gd` and `game/voice/records.gd` present, the catalog check also verifies dialogue coverage and timed exchanges. Use `godot --headless --path game --script ../tests/voice_catalog.gd -- --full` to require both collections. `tests/build.sh` decodes every imported recording inside both exported executables and checks levels and disclosure tags.

With both collections installed, run `python3 tests/headless.py crossing` to check both players’ dialogue through the first continuous crossing. This test uses a loopback socket.

Compare speech and captions only with two players on speakers and headphones. Check for clipped replies, audible puzzle clues and enough room to talk. Human listening and emotion checks remain open.
