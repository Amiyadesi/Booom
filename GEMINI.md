# Boundary Window (Booom) - Project Context

This is a meta-narrative platformer developed in Godot 4.6 (Forward Plus). The core gameplay revolves around the interaction between the player and the game's OS window boundaries, using an "observation" mechanic.

## 宣誓 (The Oath)
**All assets, scripts, plugins, plots, and performances in this project are either human-made or have undergone manual review. No generative AI will be used to ensure human control over the creative process.**

## Project Overview
- **Engine:** Godot 4.6.2-stable (Mono/C# support enabled).
- **Core Architecture:** Multi-window system. The main window acts as a transparent, click-through overlay (using `user32.dll`), while the game runs in native sub-windows managed by C#.
- **Core Mechanic:** "Observation" determines object behavior based on whether they are inside or outside the viewport. Support for multiple observation windows sharing the same `World2D`.
- **Window Management:** The `WindowManager` handles spawning and lifecycle of sub-windows; `WindowBoundsManager` (C#) handles OS window resizing and moving via Tweens.
- **Main Entry:** `res://scenes/Game/boot_strap.tscn` (Instantiates the `WindowManager`).

## Architecture & Systems
- **Bootstrap (`BootStrap.cs`):** Decides whether to go to the Menu or resume Game based on `StatsModule.is_in_game_flag`.
- **Game Manager (`Game.cs`):** Orchestrates stages, player state, and global UI.
- **Base Stage (`BaseStage.cs`):** Common logic for all levels (Stage 1, Stage 2, etc.).
- **Window Management (`WindowManager.cs`):** Manages the collection of native OS windows.
- **Organ Pattern:** Components are organized into functional "Organs":
    - `scenes/CoreOrgan/`: Core game logic (Window Bounds, Visibility Base, Viewport Enabler).
    - `scenes/ComponentOrgan/`: Reusable logic nodes (Movement, Combat, State).
    - `scenes/EntityOrgan/`: Fully assembled actors (Player, Boss).
    - `scenes/StageOrgan/`: Level-specific interactive entities and obstacles.
    - `scenes/UiOrgan/` & `scenes/VfxOrgan/`: UI and Visual Effects.
- **Visibility System (`MainViewportVisibilityBase2D`):** A unified system to track if objects are within the main window viewport.
    - `MainViewportVisibility2D`: For simple shapes (Rect, Circle).
    - `MainViewportPolygonVisibility2D`: For custom polygons (Boss body).
    - `MainViewportEnabler2D`: Automatically toggles node processing based on visibility.
- **Combat System:**
    - Standard damage subtracts **Observation Value** instead of instant death.
    - The player has no separate HP/HealthComponent and no fall-damage component; player death is owned by observation depletion.
    - Hitbox2D components carry `damage` and `is_lethal` (for instant-kill traps) flags.
    - Lethal player hits deplete observation to zero before entering the authored death/revive sequence.
    - Player has a brief invulnerability period and blink effect after being hit.
    - **Laser System:** Controlled via shader parameters (`thickness`, `progress`, `color`) for smooth digital visuals and physics-aligned collisions. `LaserBeam2D.cs` is a narrow C# `[Tool]` preview script: editor preview only syncs existing Line2D/glow/collision nodes, while runtime duplicates the Line2D shader material per instance.
    - Stage2 laser starts locked; `LaserUnlockPickup` sets `PlayerModule.custom["laser_unlocked"]` and `PlayerComponent.can_laser`.
- **Audio System (2026-05-06):**
    - `AudioCues.cs` is the only gameplay audio registry. New one-shot cues cover dash, melee, hurt, death, eye teleport, window resize/align, checkpoint, and Phase3 flash.
    - Sustained sounds use code-owned keyed loops only: `StartLoop/StopLoop` listens for `Finished` and restarts while the key remains active. Do not enable import-time loop flags for these assets.
    - Metal footsteps use four variants under `assets/sfx/player/footsteps/` with pitch jitter via `AudioCues.PlayFootstepMetal()`.
    - BGM uses `MusicCue`, `PlayBgm`, and `CrossfadeBgm`; ambient lab hum and pressure drone use keyed loops rather than imported loop mode.
- **Stage2 Systems (2026-05-04):**
    - `stage2.tscn` is an authored floating-platform greybox with a visible bottom `LaserDeathZone`, laser unlock pickup, two checkpoints, eye-platform sections, polygon crystals, and a Boss arena entrance.
    - Stage2 laser memory dialogue is owned by `LaserUnlockPickup.dialogue_title = "stage2_t02_laser_memory"`; `Stage2.cs` must not request that dialogue a second time.
    - `PolygonCrystal` only accepts melee or sustained player laser damage while `MainViewportVisibility2D` is `PARTIAL`.
    - Boss Phase3 is a horizontal chase: `Stage2Phase3ChaseCoordinator` flashes, teleports the player left and Boss right to authored start markers, makes the camera follow the Boss, and runs `Phase3ChasePlatformSpawner`/`BossChaseEyePlatform` from left to right without `EyeTeleportPoint`.
    - Boss defeat is handled by `Stage2BossArena`: the Boss collapses, explodes in place, reveals `Phase3ReturnPortal` above the explosion point, returns the player to the authored Stage2 boss-room `ReturnPoint`, then enables the normal Stage3 exit.
- **Stage3 Systems (2026-05-06):**
    - `stage3.tscn` / `Stage3.cs` are a short mechanic-progression level that now routes normally through window alignment, window calculator, and a final compression section before `Stage4Door`.
    - Stage3 follows the Stage1-style authored scene shell: root `TileLayer` owns collision terrain plus non-collision `BgLayer` / `BgLayer2`, while `Mechanism` owns doors, checkpoints, dialogue triggers, puzzle containers, `FinalCompression`, and hidden short prompts. Do not reintroduce terrain StaticBody/Polygon greybox nodes.
    - Stage3 no longer owns the F-key window expansion unlock and must not write `PlayerModule.custom["window_expand_unlocked"]` or a stage-local unlock flag. The final compression section uses `WindowBoundsManager.begin_temporary_edges/end_temporary_edges` for temporary pressure only.
    - Stage3 final compression embeds the laser-sequenced eye platform inside the pressure route and must restore temporary edges plus the `AudioCues` keyed loop on release switch, player death, and stage exit. Stage3 has no KeyPrompts; one-shot feedback cues and window vignette pulses stay short and non-expository.
    - Laser hits on eye platforms always request a sequential teleport/recycle; do not reintroduce laser stasis/fixed-platform behavior.
    - The Stage3 return door targets Stage2 `stage2_end`; the Stage3 end door is `Stage4Door` (`stage3_end -> stage4_enter`).
- **Stage4 / Final Boss Systems (2026-05-06):**
    - `stage4.tscn` / `Stage4.cs` are the current FinalBoss arena with root `TileLayer` terrain/background, `Mechanism/ReturnDoor`, and `Mechanism/FinalBossArena`.
    - `FinalBossArena` is mechanism-only: Boss, boss start trigger, death zone, Phase3 hint label, four authored SpawnPoints, and victory beacon. It should not contain TileMapLayer terrain, `ArenaFloorVisual`, frame guide polygons, or visible Phase debug labels.
    - The Stage4 opening boss trigger owns the F-key unlock: it calls `PlayerComponent.unlock_window_expand()`, plays `stage4_t02_window_expand_unlock` once when newly unlocked, then calls the unified `StartFinalBoss()`. If the ability/dialogue already persists, it starts Boss directly.
    - `FinalBoss.cs` is the authoritative C# three-phase implementation; the unused GDScript `States/*.gd` placeholders were removed.
    - Phase1 keeps the Boss on one of four fixed points, fires spread projectiles and laser sweeps, and teleports to a different point after 0.5s of observed damage. Phase2 continues pressure, calls `WindowBoundsManager.apply_timed_edges()` for timed crushes, serializes timed crush vs gravity with `_windowCrushHoldRemaining` / `CanStartGravityPressure`, and lets Stage4's F counter clear only active Phase2 pressure. Phase3 asks Stage4 to detach camera follow, enable OS-window dragging, show the hint, and crossfade to chase BGM.
    - Phase3 must not disable, overwrite, or restore the player's existing F-key window expansion ability; that ability remains owned by `PlayerComponent`.
- **Visual Polish (2026-05-06):**
    - Observation sphere shader shifts from cyan to red below low fill values; low-value warning feedback stays on the HUD sphere, with no full-screen red warning frame.
    - Low observation makes the player sprite fade and shows a dissolve overlay using `assets/shader/player_dissolve.gdshader`; `ErrorVfx` follows the active player sprite frame and flip state.
    - `Game.tscn` has a `WindowVignette` overlay controlled by `Game.set_window_vignette_strength` / `PulseWindowVignette`.
    - Eye teleport platforms include a cyan `PlatformLight` that spikes on teleport and turns white during laser-hit visual state.
- **Save System:** Uses `addons/enhance_save_system` with custom modules:
    - `LevelModule`: Level-specific state storage (`levels[id].state`).
    - `PlayerModule`: Player position, death count, inventory/equipment, custom unlock flags, and non-life progression stats.
    - `StatsModule`: Session integrity and flags.

## Development Conventions (Mandatory)
- **Prefer Fixed Resources:** Use fixed scripts, resources, and scenes. Avoid runtime dynamic generation for core structures to ensure easier debugging.
- **Save State:** Always use `LevelModule.levels[str(level_id)].state` for level-specific persistence.
- **Window Tweens:** All OS window size/position changes MUST use Tweens to avoid abrupt jumps.
- **Visibility Logic:** Stay within Viewport coordinates; do not use OS screen coordinates for gameplay logic.
- **Testing:** New features or fixes MUST be verified with reproduction scripts in the `tests/` directory.

## Key Commands & Tooling

### Running Tests (Headless)
Tests are run using the Godot console executable in headless mode.
```powershell
# Examples:
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_player_combat_animation_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_visibility_tool_and_checkpoint.gd
```
*Note: Some tests may return non-zero exit codes due to resource leak warnings even if assertions pass. Always check for the "OK" marker in the output.*

## Key Files
- `AGENT.md`: AI collaboration rules (Priority: READ FIRST).
- `docs/current-state.md`: Detailed technical handoff and current objectives.
- `project.godot`: Global project settings and autoloads.
- `scripts/csharp/Game/Game.cs`: Main game logic controller.
- `scripts/csharp/EntityOrgan/Player/PlayerComponent.cs`: Main player controller.
- `scripts/csharp/Game/Stage/Stage2.cs`: Stage2 setup, laser pickup wiring, and Phase3 respawn provider registration.
- `scripts/csharp/Game/Stage/Stage3.cs`: Stage3 final-compression pressure and one-shot dialogue wiring.
- `scripts/csharp/Game/Stage/Stage4.cs`: Stage4 F-window unlock, FinalBoss start gate, and Phase3 camera-detach orchestration.
- `scripts/csharp/EntityOrgan/FinalBoss/FinalBoss.cs`: FinalBoss three-phase visibility, regen, window tug, and defeat logic.
- `scripts/csharp/CoreOrgan/Audio/AudioCues.cs`: Audio registry, keyed loop authority, footstep variants, and BGM crossfade API.
- `tests/test_stage3_window_expand_contract.gd`: Contract for the Stage3 final-compression plus Stage4 F-unlock handoff.
- `tests/test_audio_cues_contract.gd`, `tests/test_visual_polish_contract.gd`, `tests/test_stage4_final_boss_contract.gd`: Contracts for this audio/visual/FinalBoss pass.
- `tests/test_eye_laser_teleport_runtime.gd` and `tests/test_window_puzzle_components_runtime.gd`: Runtime coverage for laser-forced eye teleports and Stage3 window puzzle components.
