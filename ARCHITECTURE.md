# Architecture

## Scene tree

```text
res://scenes/main.tscn  (Game : Node3D)
├── WorldEnvironment
├── World (Node3D)                 # FirstRoom + disposable procedural level/safe-house roots
├── Player (res://scenes/player/player.tscn : CharacterBody3D)
│   ├── CollisionShape3D            # CapsuleShape3D radius 0.3 height 1.75
│   └── Camera3D
│       └── Flashlight (SpotLight3D, scripts/flashlight.gd)
└── UI (CanvasLayer, scripts/game_ui.gd)
```

Runtime-added children:
- `PostFX` CanvasLayer layer 1 with full-screen PSX shader `ColorRect`.
- `Audio` (`AudioManager` : Node3D) with 2D/3D players and buses `Music`, `Ambient`, `SFX`, `UI`.
- `RemotePlayers` Node3D holding capsule representations of networked players.
- `World/FirstRoom`, `World/Level_<seed>`, `World/Safehouse_generated_<number>_<seed>`.
- `Network` (`NetworkManager` : Node) when hosting/joining.

## Ownership and lifecycle

- `Game` owns session state, current safe house, current level, pending next safe house, interaction registry, audio, UI wiring and network callbacks.
- `FirstRoom` is built once at runtime and never disposed. Its lighting is deactivated while another world is active. `main.tscn` also contains `World/SafehousePreview`, a baked editor-visible copy from `scenes/levels/first_room_preview.tscn`; `Game._ready()` frees that preview before building the live room. Regenerate it with `godot --headless --path . --script res://tools/bake_safehouse_preview.gd`.
- `ProceduralLevel` owns one `WorldBuilder` root + `RoomLightRig`; `dispose()` queue-frees the root.
- `ProceduralSafehouse` owns its house root + `RoomLightRig` + door/button interactions; `dispose()` queue-frees the root.
- Entering the next safe house frees the previous level and previous generated safe house before exposing the new current safe house.
- `NetworkManager` is recreated on HOST/JOIN and disposed on teardown; remote visuals are removed alongside it.

## Gameplay flow

1. `Game._ready()` frees the baked editor preview, builds the live `FirstRoom`, registers the radio, exit keypad, battery and medkits, spawns the player at the original spawn, and shows the start overlay.
2. `ENTER SAFE HOUSE` unlocks audio, captures the mouse and reveals the HUD.
3. `safehouse_door_button` interaction opens the current safe-house exit door, generates a seeded `ProceduralLevel` attached beyond the exit, and generates the pending `ProceduralSafehouse`.
4. The player finds the key in the house, uses the locked exit door (`entry_door_interact`), and crosses the threshold. The pending entry door opens, the host/player enters the generated safe house, the level and old generated safe house are disposed, and the safe-house number increments.
5. Repeating the keypad at the generated safe-house exit generates the next house and safe house.
6. Dying in solo shows the death screen; restart resets the current safe house. Host death resets to the current safe house. Client death while in a safe house respawns at spawn; clients in a host level are spectators.

## Player subsystems

- **Movement** (`player_controller.gd`): `CharacterBody3D`; configurable walk/sprint speeds, ground/air acceleration, gravity, jump height, coyote time and jump buffer; movement relative to the camera basis.
- **Camera**: pitch clamped ±1.42, strafe roll, landing spring, iterative head bob with footstep signal on bob phase crossing, sprint FOV kick.
- **Vitals** (`player_vitals.gd`): HP, stamina, exhaustion/recovery delay, medkit healing.
- **Inventory** (`inventory.gd`): four slots, key stacking; batteries and medkits remain outside the hotbar.
- **Flashlight** (`flashlight.gd`): SpotLight3D under the camera, battery drain only while active, low-battery flicker, depleted signal, spare-battery swap handled by `Game`.
- **Interaction** (`interaction_system.gd`): a camera-centre physics raycast against layer 2 (`INTERACTION_LAYER`) bodies. Interactables register prompt/enabled/action callables by body metadata id.

## Procedural generation

- `SeededRandom`: deterministic Mulberry32-compatible PRNG + stable stream seeds.
- `GenerationConfig`: exported resource fields for width, depth, room count, hall width, style, condition, lighting mood, furniture/clutter density and forced archetypes; `resolve(seed, overrides)` is deterministic.
- `HouseLayout`: central hallway with front/back room strips, archetype assignment, exterior windows/doors, occasional room-to-room connection and per-space texture/tint selection.
- `RoomArchetypes`: material definitions + living/bedroom/study/dining/storage/hallway composition variants and anchored light specs.
- `FurnitureContext`: collision-aware placement using transformed model bounds; door/window clearances; wall-aligned furniture; tabletop support checks; wall-decor opening checks.
- `HouseBuilder`: shell, real openings (door/window frames, sills, glass, lintels), open door leaves parked outside jamb planes, hallway wallpaper/opposite-room wallpaper panels, floor bridges, pickups.
- `RoomLightRig`: per-archetype profiles from `LightingProfiles`, 6 active lights nearest the player, static shadow maps on key spots, subtle/unstable deterministic flicker.
- `NavigationValidator`: 0.4 m grid BFS with 0.28 m player clearance; verifies reachability of exit and every room.
- `ProceduralLevel.validate_environment()`: basic structural/light sanity check.

## Safe house

`FirstRoom` assembles the 8×12 m bunker shell from `floor_1`, `wall_1_plain`, `ceiling_peace_1` (eight bays covering the full 12 m depth), `doorway_2_plain`, `door_mp_1_loose`, `keypad_1`, pillars, pipes and floor decals. It layers architectural trim (feature wallpaper far wall, wood wainscot, chair rails, baseboards), then furnishes an observation lounge: focal table with CRT/radio/masks, angled armchair and fringed rug; sofa/coffee-table lounge with table lamp, pillows, books and plates; computer desk with chair and wall board; display cabinet and bedside lamp; generator, storage shelf, crates, pallet barrels, posters/signs, medkit crate and battery pickup. Wall decor is mounted using transformed model bounds (`_place_wall`), including face-up masks. `FirstRoomLighting` drives eight practical/warm lights: flickering focal ceiling tube, pendant/ceiling fixtures, desk/lounge/right table lamps, CRT glow, radio glow and entrance fitting; `crt_static.gdshader` animates the CRT screen surface.

Generated safe houses use the residential generator with a 14.4×14.0 m, 5-room, warm/preserved configuration, plus entry/exit doors, exit keypad, medkit console search in the hallway and battery pickup.

## UI and rendering

- `GameUI` builds native Control nodes at startup: start/pause/death overlay, HUD vitals, four inventory slots, flashlight panel, prompt, subtitle, crosshair, safehouse label, debug panel and F6 dev panel.
- `Game` renders 3D at 0.5 scale with nearest texture filtering and applies `psx_post.gdshader` on a layer below the HUD. The shader performs muted palette grading, 5-bit ordered dithering on a virtual 640×360 grid, temporal grain and vignette.
- Fog, ambient color/energy and light energy are switched by world kind: handcrafted safe house, hostile procedural house, or generated safe house.

## Multiplayer

`NetworkManager` uses `ENetMultiplayerPeer`:
- Host creates a server on a deterministic port derived from a random 4-character room code (`40000 + hash(code) % 10000`).
- Client connects to `network/join_host` (default `127.0.0.1`) on that port.
- RPCs: host→client `_rpc_welcome`, `_rpc_world`, `_rpc_player` (unreliable ordered), `_rpc_left`, `_rpc_spawn`; client→host `_rpc_client_player` (unreliable ordered), `_rpc_request`.
- Host owns world state: safe house number/config, phase, level seed/origin, pending safe house config, door flags and epoch.
- Clients rebuild the same seeded level/safe house from world state; while the host is in a procedural house, clients spectate the host's transform and the host's world-phase transitions drive the server-authoritative flow.
