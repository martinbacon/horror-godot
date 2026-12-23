# Testing

## Automated

Run inside the connected Godot editor via Godot MCP:

```bash
mcp-godot_ai script_create res://tests/test_generation.gd --content @tests/test_generation.gd
mcp-godot_ai test_run --verbose
```

`tests/test_generation.gd` (`suite_name = "generation"`) verifies:
1. Seeded RNG determinism and stream isolation.
2. `GenerationConfig.resolve` determinism/bounds.
3. Layout determinism and seed variation.
4. Every door/window lies within its wall span across seeds 1, 42, 2468, 12345.
5. Lighting profile coverage and safe-house steady-flicker resolution.
6. Core GLB assets load through Godot's imported scene resources.
7. `ProceduralLevel` creation, navigation and environment validation across seeds 12345, 42 and 2468.

Latest run: **7 passed, 0 failed** (73 ms, Godot 4.8 editor test runner).

## Manual / interactive verification performed

Run through Godot MCP `project_run`, runtime `game_manage`, and screenshots:

- Main scene launches with no GDScript errors; start overlay renders and START captures the mouse.
- Movement (`move_forward`) advances the CharacterBody3D from the spawn point along the camera direction; walking into the generated house exit transition works.
- Mouse look rotates the camera and aims at the safe-house keypad; pressing Interact at the keypad generates a seeded procedural house + pending generated safe house and opens the exit door.
- Dev panel (F6) opens, releases the cursor, accepts Generate/Validate/QA actions, and returns to captured gameplay on close.
- Dev Validate on seed 12345: Navigation OK (5/5 rooms reachable after wall-opening center fix), Environment OK, 22 pooled lights.
- Generated safe-house entry transition: level and previous pending objects are disposed; only `FirstRoom` and the new `Safehouse_generated_2_*` remain in `/Game/World`; the HUD safehouse number updates and the warm generated safehouse renders with hallway, rug, console, doors and lighting.
- Flashlight input toggles ON, battery drains from 100% to 99%, and the HUD state updates.
- Pause overlay path and mouse release/recapture are implemented via the explicit `pause` action (Esc), avoiding false pauses when the OS releases focus.
- Hosting via the UI HOST button created a live ENet server and updated status to `ROOM <CODE> // HOSTING`.
- F3 debug readout shows FPS, position/velocity, grounded/sprint, vitals, flashlight/battery, phase/seed, network, look angles and collider counts.
- First safehouse, generated house hallway and generated safehouse views were inspected via running-game screenshots; initial non-fixture white-emission defect was found in screenshots and fixed by disabling bogus GLB emission.

## Known verification gaps

- Multiplayer host/join was compiled; host startup was verified live, but joining as a second client process was not validated in this environment; ENet local/LAN join requires configuring `network/join_host` to the host address.
- Audio playback was wired and audio resources load, but speaker output could not be audibly verified in the headless/muted capture environment.
- Extreme multi-room furniture edge cases beyond tested seeds rely on the shared placement guards and navigation validator; run additional seeds via the F6 dev panel if touching generation code.
