# Babylon.js → Godot 4 Migration

## Result

The original Babylon.js + TypeScript prototype (`ROOM 04`) is playable as a native Godot 4.8 project at `/Users/martinslanina/Godot/horror`. The Godot project owns its own scene tree, physics, rendering, input, audio, UI, procedural generation and multiplayer transport. The Babylon.js project was inspected and left untouched as the migration source.

## Original architecture

- `src/core/Game.ts`: browser orchestrator for lifecycle, progression, HUD, interaction registration and networking.
- `src/core/SceneManager.ts`, `AssetManager.ts`: Babylon engine/scene setup, GLB container loading, PBR→PSX StandardMaterial conversion.
- `src/world/FirstRoom.ts`: handcrafted 8×12 m safe house built from the PSX bunker kit.
- `src/world/Lighting.ts`: focal fluorescent, desk lamp, CRT glow and entrance light with flicker/CRT static.
- `src/world/residential/*`: deterministic house layout, room archetypes, furniture placement, environment/navigation validators, pooled room lighting profiles and generated safe houses.
- `src/player/*`, `src/systems/InteractionSystem.ts`: custom collider AABB controller, camera feel, vitals, inventory, flashlight, camera-centre raycast interaction.
- `src/audio/*`: layered WebAudio ambience, spatial one-shots, radio transmission and footsteps.
- `src/ui/*`: DOM start/pause/death screens, HUD, debug readout and DevTools.
- `src/multiplayer/*`: PeerJS star topology with host-authoritative world state, client requests, safe-house-only spawning and spectating.

## Target architecture (Godot 4.8)

| Original system | Godot implementation | Decision |
|---|---|---|
| Babylon engine/scene lifecycle | `scenes/main.tscn`, `scripts/game.gd`, `WorldEnvironment`, `Environment` | Replaced with Godot scene tree and process lifecycle |
| GLB loading/instancing | `scripts/asset_library.gd` using Godot's imported GLB `PackedScene`s | Reused all source GLB assets |
| PBR→PSX material conversion | `AssetLibrary._apply_psx_materials()` nearest filtering, roughness, controlled emission | Rebuilt for Godot `StandardMaterial3D`; removed bogus imported emission from non-fixture materials |
| Custom AABB player physics | `PlayerController extends CharacterBody3D` + physics colliders | Native Godot physics (Jolt) while preserving speed, acceleration, jump, coyote time, jump buffer |
| Camera feel | `Camera3D` child with head bob, landing spring, strafe roll, sprint FOV | Preserved parameters from `gameConfig` |
| Screen-space PSX grade | `shaders/psx_post.gdshader` on a `CanvasLayer` `ColorRect` | Same muted palette, 5-bit Bayer dither, grain and vignette |
| Handcrafted safe house | `scripts/first_room.gd` using original bunker kit models | Preserved layout/props/interactions; added real collision bodies |
| Procedural residential houses | `scripts/house_layout.gd`, `house_builder.gd`, `room_archetypes.gd`, `furniture_context.gd` | Deterministic layout and room archetypes ported; placement uses transformed world bounds |
| Procedural safe houses | `scripts/procedural_safehouse.gd` | Same small-house config, warmth, entry/exit doors, keypad, medkits and battery |
| Pooled horror lighting | `scripts/lighting_profiles.gd`, `room_light_rig.gd` | Per-archetype profiles, 6-light pooling, static key shadows, deterministic flicker |
| Audio | `scripts/audio_manager.gd`, `ambient_audio.gd` | Godot 2D/3D players, audio buses, spatial ambience, transmission and footsteps |
| UI | `scripts/game_ui.gd` native `Control` nodes | Start/pause/death overlay, HUD, inventory, prompts, subtitles, debug and dev panel |
| Interaction raycast | `scripts/interaction_system.gd` using `PhysicsRayQueryParameters3D` | Layer-2 interaction bodies with camera-centre raycast |
| DevTools | F6 panel in `GameUI` + `Game.dev_*` functions | Seed generation, room teleport, navigation/environment validation and QA actions |
| PeerJS multiplayer | `scripts/network_manager.gd` using ENet + Godot RPC | Host-authoritative star topology and spectating preserved; cloud broker replaced by LAN/localhost ENet |
| Post-process CRT static | `shaders/crt_static.gdshader` on initial safe-house TV screen surface | Preserved animated static for the handcrafted room |

## Completion status

- Initial safe house: playable, handcrafted, warm/dark lighting, radio interaction, door keypad, medkits, battery, locked exit flow.
- Procedural house: deterministic seeded layout, real door/window openings and frames, open door leaves parked clear of openings, furnished archetypes (living, bedroom, study, dining, storage, hallway), pickups, practical lighting, pooled lights, fog and shadowed key fixtures.
- Generated safe house: attached after each house, entry/exit doors, exit keypad, hallway medkit console, battery pickup, warm steady lighting, numbered progression.
- Player: movement, sprint, jump, mouse look, head bob/landing/FOV, HP/stamina, battery/flashlight, inventory, footsteps.
- Interaction: radio, door control, pickups, medkits, level exit door/key requirement.
- UI: start/pause/death, vitals, inventory, flashlight, prompt, subtitle, safehouse label, debug F3, dev panel F6, network controls.
- Networking: ENet host/join with 4-character room code mapped to a UDP port, host-authoritative world state, remote player relay, safehouse-only client spawn and host spectating while in the level.
- Validation: `NavigationValidator` grid reachability and environment checks pass for tested seeds; `test_generation.gd` suite passes.

## Known differences / limitations

- **Multiplayer broker:** PeerJS cloud signalling was intentionally replaced with native ENet. A 4-character room code deterministically maps to a UDP port (40000–49999) on the address configured by `network/join_host` (default `127.0.0.1`). Hosting and joining works on localhost/LAN when the host address is configured; internet NAT traversal is not provided.
- **Generated safe-house client spawn:** clients are allowed to spawn only while the host world phase is `safehouse`; while the host explores a procedural house, clients spectate the host.
- **Lighting:** Godot Light3D energy is tuned independently from Babylon's StandardMaterial intensities and verified visually in the running game; the values are not mechanically copied.
- **DevTools availability:** the F6 dev panel is available in the Godot build rather than only under a browser dev flag, which makes seed/environment QA convenient.
- **Rendering:** the project renders at 1280×720 with 3D scale 0.5 and nearest texture filtering; the PSX grade shader applies dithering at a virtual 640×360 grid.

## Running

Open `project.godot` in Godot 4.8+ or run:

```bash
godot --path /Users/martinslanina/Godot/horror
```

The main scene is `res://scenes/main.tscn`. Click **ENTER SAFE HOUSE** to capture the mouse.

Dev/test controls: F3 debug, F4 hurt 15, F5 heal 25, F6 environment QA panel (seed generation, room teleport, validation, key/unlock/exit QA), Esc pause.
