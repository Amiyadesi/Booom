# Audio Source Manifest

This pass uses small procedural placeholder sounds generated directly for this project so the gameplay wiring, loop control, and tests can be verified without introducing attribution or license risk.

All generated files in this manifest are dedicated to the project as CC0-style/public-domain placeholder assets and may be replaced later with higher-quality CC0 downloads that keep the same filenames.

## Generated Placeholder Assets

- `assets/sfx/player/player_dash.wav` - synthetic sci-fi dash whoosh.
- `assets/sfx/player/player_attack.wav` - synthetic short slash/impact.
- `assets/sfx/player/player_hurt.wav` - synthetic electric hurt hit.
- `assets/sfx/player/player_death.wav` - synthetic signal-loss fade.
- `assets/sfx/player/player_jump.wav` - synthetic short upward jump lift.
- `assets/sfx/player/player_land.wav` - synthetic low landing thump.
- `assets/sfx/player/footsteps/metal_step_01.wav` through `metal_step_04.wav` - synthetic metallic plate footsteps.
- `assets/sfx/stage/eye_platform_teleport.wav` - synthetic short teleport.
- `assets/sfx/stage/window_resize.wav` - synthetic mechanical window stretch.
- `assets/sfx/stage/window_align_success.wav` - synthetic success chime.
- `assets/sfx/stage/checkpoint.wav` - synthetic soft checkpoint chime.
- `assets/sfx/stage/phase3_flash.wav` - synthetic electronic flash.
- `assets/sfx/ui/dialogue_typewriter.wav` - synthetic short dialogue typewriter blip.
- `assets/sfx/ambient/lab_ambient_loop.wav` - synthetic laboratory hum loop.
- `assets/sfx/ambient/squeeze_pressure.wav` - synthetic low-pressure drone.

## User-Provided Music Assets

- `assets/music/bg-ambient.mp3` - ambient/menu/stage BGM currently used by `AudioCues.MusicCue.Menu` and `MusicCue.Stage`; source/license: user-provided project asset, external source not recorded.
- `assets/music/poly boss.mp3` - polygon boss BGM currently used by `AudioCues.MusicCue.Boss`; source/license: user-provided project asset, external source not recorded.
- `assets/music/final boss.mp3` - final boss and chase BGM currently used by `AudioCues.MusicCue.FinalBoss` and `MusicCue.Chase`; source/license: user-provided project asset, external source not recorded.

## Replacement Rules

- Replacement assets must be CC0 or otherwise public-domain compatible.
- Keep the existing filenames unless `AudioCues.cs` is updated in the same change.
- Do not use import-time audio loop flags for sustained cues; `AudioCues.StartLoop` owns looping.
- Record the source URL, author, license, and confidence here when replacing any placeholder.
