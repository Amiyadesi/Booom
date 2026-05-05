---
name: booom-visual-direction
description: Use when improving Booom/Boundary Window visuals, UI, HUD, menus, monitor overlays, Stage lighting, VFX, particles, shaders, background panels, color palettes, or when the user says the result looks ugly, greybox, generic, random, or AI-made.
---

# Booom Visual Direction

## Core Principle

Boundary Window should read as a monitored observation laboratory: industrial panels, surveillance UI, restricted windows, controlled light, danger markings, dust, electric flashes, laser color, and emotional contrast around Chengxi.

The goal is not decorative abundance. The goal is readable, authored tension.

## Visual Language

- Base environment: dark lab wall panels, seams, bolts, vents, service blocks, enclosed pipe/tunnel silhouettes.
- Accent language: hazard yellow/black, observation cyan, boss red/purple, laser color, warm Chengxi/observation gold.
- UI language: fixed screen-space monitor graphics, scanline/noise/flicker, compact labels, no floating marketing-card style.
- Light language: purposeful cones, small emissive pickups, platform glow only when observed or laser-fixed, boss glow when combat state says so.
- VFX language: sparse and adjustable fixed scenes, not script-spawned clutter. Effects should help timing and state readability.

## Anti-Patterns

- Do not leave raw grey voids behind gameplay objects.
- Do not scatter floating platforms without structural context.
- Do not use one-color palettes or generic purple-blue gradients as the whole look.
- Do not add big decorative blobs, orb backgrounds, or unrelated stock-like flourishes.
- Do not hide the playable read with excessive particles, lights, bloom, or UI text.
- Do not make controls or hints look like explanation panels when a compact diegetic prompt is enough.

## Stage Look Checks

Stage1:
- First impression is surveillance and observation, not a normal platformer room.
- The observation sphere, camera path, lamp flicker, eye platform, weapon door, and spike tutorial should each have clear visual hierarchy.

Stage2:
- It should feel like a deeper operational lab zone, not an empty greybox.
- Pipe/tunnel sections need ceiling/floor closure and danger readability.
- Laser unlock, crystals, boss, boss room BgLayer, and eye platforms need color-consistent light states.

Menus/HUD:
- Menu lives as monitor/screen-space UI over real Stage1 preview.
- Buttons should be minimal and readable; warning modal can use a transparent drop plus panel, but avoid full-screen SceneManager-style transition art.

## Visual Review Routine

1. Name the intended mood in one sentence.
2. Identify the three strongest visual signals currently on screen.
3. Remove or demote anything that competes with the main read.
4. Add only scene-editable assets or parameters the user can tune later.
5. Use `visual-verdict` or screenshot comparison before claiming the visual pass is good.

## Good Booom Test

If a screenshot with all logic gizmos hidden still communicates "surveillance lab, observation danger, and a designed route," the pass is probably moving in the right direction.
