---
name: booom-level-composition-audit
description: Use when editing Booom/Boundary Window authored Godot stage scenes, TileMap layers, platforms, mechanisms, doors, hazards, lights, VFX anchors, collision shapes, or camera bounds; especially when placing Stage1/Stage2/Stage3 objects or fixing layout, spacing, visual composition, or "AI placed it wrong" complaints.
---

# Booom Level Composition Audit

## Core Principle

Treat the current authored scene as the source of truth. Never restore an older AI-generated scene state over the user's hand-tuned scene. Continue from the user's current transforms, node names, and TileMap edits.

Every placement must be measured, not guessed.

## Required Pre-Edit Audit

Before moving, adding, resizing, or deleting stage geometry:

1. Read `AGENT.md` and the relevant scene file.
2. Check `git status --short` and identify user changes in the scene.
3. Inspect the target node's current `position`, `scale`, `rotation`, `z_index`, parent transform, collision shape transform, and visible texture/region/frame.
4. For sprites, calculate displayed size from texture size, `region_rect`, `hframes/vframes`, frame, and node scale.
5. For collisions, calculate real bounds from the shape resource plus the `CollisionShape2D` transform.
6. For TileMap work, use Godot MCP TileMap tools first:
   - `list_tilemap_layers`
   - `get_tileset_info`
   - `get_used_cells`
   - `get_cell`
   - `set_cells_batch`
7. Compare against Stage1's working visual language before styling Stage2/Stage3.

## Placement Rules

- Do not eyeball platform spacing from screenshots alone; convert between world and tile coordinates when needed.
- Do not cover, delete, or "clean up" nodes the user has just adjusted unless the user asks for that exact change.
- Do not replace authored scene structures with runtime-generated convenience nodes.
- Prefer fixed `.tscn` scenes and exported references over script-created main gameplay objects.
- Keep logic nodes and art/collision nodes separate enough that the user can tune visuals in the editor.
- When the user has corrected a bad placement, treat that correction as a new constraint for future work.

## Stage-Specific Checks

Stage1:
- Preserve the monitor-lab opening composition, observation chamber rhythm, eye platform story beats, and spike tutorial readability.
- Keep the opening eye platform as a narrative teaching object before it returns to normal behavior.

Stage2:
- Avoid random floating-platform greybox feel.
- Build enclosed lab or pipe segments with floor, ceiling, side boundaries, background panels, lights, and hazard readability.
- Reuse Stage1 TileMap layers and tile identities where possible.
- Boss room visuals should be off before battle, on during battle, and off after, unless the scene currently says otherwise.

Stage3:
- Treat window expansion puzzles as spatial compression puzzles, not generic platform jumps.
- Make every F-key expansion use case visible before it becomes punishing.

## Completion Check

Before calling a layout change done:

- Explain the measured basis for every important placement.
- Verify scene diffs do not revert unrelated user-authored edits.
- Run the smallest relevant contract test or Godot scene inspection.
- For visual work, capture or inspect a screenshot and compare it against Stage1's industrial observation-lab language.
