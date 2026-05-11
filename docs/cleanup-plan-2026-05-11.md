# Cleanup plan 2026-05-11

Scope: low-risk cleanup only. Do not rewrite authored Stage scenes, Boss behavior, window math, or player ability semantics.

## Baseline

- Current branch: `codex/stage2-stage3-visual-polish`.
- `dotnet build Human.csproj --nologo`: passed before cleanup.
- Existing dirty working tree is treated as current feature work; cleanup will be added on top, not reverted.

## Safe cleanup set

1. Delete tracked temporary/backup artifacts:
   - `Human.csproj.old*`
   - `tmp_main_viewport_enabler_test.gd.uid`
   - `tests/tmp_debug_stage2_boss_arena.gd*`
2. Delete tool-generated local artifacts from this audit:
   - `.claude/`
   - `CLAUDE.md`
   - `Human.sln.DotSettings.user`
3. Remove unused Stage2 laser-memory constant; the LaserUnlockPickup scene owns that dialogue trigger.
4. Simplify `BaseStage.enter()` by extracting spawn placement/door close animation helpers and remove the `async void` camera snap wrapper.
5. Make `PlayerComponent` the single window-expand unlock authority for Stage4 boss start; add/update a contract test so Stage4 no longer reads `PlayerModule.custom` directly.

## Explicit non-goals

- Do not delete `scenes/EntityOrgan/Boss/States/**`: Stage2 `PolygonBoss` still preloads and tests those states.
- Do not centralize Stage dialogue helpers yet: existing source-contract tests require per-stage `get_stage_flag` / `set_stage_flag` usage; that refactor needs a dedicated contract update.
- Do not move Phase3 chase portal ownership yet: current tests intentionally assert the two-layer arena/coordinator contract.

## Verification target

- `dotnet build Human.csproj --nologo`
- Godot headless:
  - `tests/test_stage2_dialogue_triggers_contract.gd`
  - `tests/test_stage2_boss_arena_contract.gd`
  - `tests/test_stage3_window_expand_contract.gd`
  - `tests/test_stage4_final_boss_contract.gd`
  - `tests/test_full_story_route_contract.gd`

## Additional safe deletion batch from subagent cross-check

Deleted C#-migration legacy shims only when the corresponding `.tscn` already points at the C# script and path/UID searches found no live references:

- Stage interactable shims: old GDScript versions of Door, EyeObservedState, EyeTeleportPlatform, EyeTeleportPoint, ItemPickup, MechanismButton2D, StageCheckpointArea, WindowResizeButton2D.
- Stage obstacle shim: old `fragile_obstacle_2d.gd`.
- Movement/combat shims: old Gravity/Input/Jump/Move/WallClimb and Hitbox/Hurtbox GDScript files.
- Player shim: old `player_component.gd`.
- VFX dead assets: orphan `canying_component.tscn`; retired Boss fall trail script/scene after the Stage2 arena moved to post-defeat return portal.

Still intentionally kept:

- `scenes/EntityOrgan/Boss/States/**`: PolygonBoss still preloads it and tests read Phase3 state.
- `dash_component.gd`: still appears in scene metadata, so deletion needs a separate scene resave/metadata cleanup.
- `laser_beam_2d.gd`: docs still mention the old path; delete only with docs cleanup.
- Reusable VFX/UI素材库 files with no current main-route reference but possible authoring use.
