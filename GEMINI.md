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
    - Hitbox2D components carry `damage` and `is_lethal` (for instant-kill traps) flags.
    - Player has a brief invulnerability period and blink effect after being hit.
    - **Laser System:** Controlled via shader parameters (`thickness`, `progress`, `color`) for smooth digital visuals and physics-aligned collisions.
    - Stage2 laser starts locked; `LaserUnlockPickup` sets `PlayerModule.custom["laser_unlocked"]` and `PlayerComponent.can_laser`.
- **Stage2 Systems (2026-05-04):**
    - `stage2.tscn` is an authored floating-platform greybox with a visible bottom `LaserDeathZone`, laser unlock pickup, two checkpoints, eye-platform sections, polygon crystals, and a Boss arena entrance.
    - Stage2 laser memory dialogue is owned by `LaserUnlockPickup.dialogue_title = "stage2_t02_laser_memory"`; `Stage2.cs` must not request that dialogue a second time.
    - `PolygonCrystal` only accepts melee or sustained player laser damage while `MainViewportVisibility2D` is `PARTIAL`.
    - Boss Phase3 is a horizontal chase: `Stage2Phase3ChaseCoordinator` flashes, teleports player/Boss to authored start markers, makes the camera follow the Boss, and runs `Phase3ChasePlatformSpawner`/`BossChaseEyePlatform` from left to right without `EyeTeleportPoint`.
    - Boss defeat is handled by `Stage2BossArena`: the Boss collapses, falls, leaves `BossFallTrail`, returns camera control to the player, and reveals `Phase3ReturnPortal` back to Stage2 `stage2_end` before the normal Stage3 exit.
- **Stage3 Systems (2026-05-05):**
    - `stage3.tscn` / `Stage3.cs` are a four-puzzle greybox: Stage3 opens with a locked F-key window expansion pickup (`AbilityUnlockZone`), then routes through squeeze plate, laser-sequenced eye platform, window alignment, and window calculator beats.
    - Window expansion unlock persists to `LevelModule` stage 3 state and `PlayerModule.custom["window_expand_unlocked"]`; held-F expansion uses `WindowBoundsManager.begin_temporary_edges/end_temporary_edges` and must not persist temporary window size.
    - Laser hits on eye platforms always request a sequential teleport/recycle; do not reintroduce laser stasis/fixed-platform behavior.
    - The Stage3 return door targets Stage2 `stage2_end`; the Stage3 end door is `Stage4Door` (`stage3_end -> stage4_enter`).
- **Save System:** Uses `addons/enhance_save_system` with custom modules:
    - `LevelModule`: Level-specific state storage (`levels[id].state`).
    - `PlayerModule`: Player position and stats.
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
- `scripts/csharp/Game/Stage/Stage3.cs`: Stage3 window-expansion unlock and one-shot dialogue wiring.
- `tests/test_stage3_window_expand_contract.gd`: Contract for the Stage3 four-puzzle window greybox.
- `tests/test_eye_laser_teleport_runtime.gd` and `tests/test_window_puzzle_components_runtime.gd`: Runtime coverage for laser-forced eye teleports and Stage3 window puzzle components.
