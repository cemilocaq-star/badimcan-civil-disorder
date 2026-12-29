# Upgrade plan and audit

## Audit (before changes)
Godot 4.4.1, GDScript, ~1900 lines, one scene (`main.tscn`), everything built in code.

| Area | What existed | Problems found |
|---|---|---|
| Networking | ENet listen server, host simulates, clients send input | no client prediction or interpolation (jitter, input lag = RTT); parked car rotation not synced; all NPCs and all physics bodies sent 30x/s; raw IP field on the HUD; lost connection reloads the scene |
| Player | `player.gd`: run, slide, climb, ragdoll, carry, throw, car | kept as is, extended |
| Characters | 1 eggplant GLB (105k triangles) + 7 hats | 14 NPCs = 1.5M triangles; no LOD |
| City | 6 buildings, ring road, playground, park, houses, beach, factory | 130 x 130 m, grass everywhere else |
| UI | 11 large buttons over the screen | HUD buttons ignore the mouse on PC |
| Dialogue | `Label3D` above every NPC (`city.gd: life()`) | overlapping text, host only |
| Audio | 10 weapon sounds | no footsteps, ambience, voices or music |
| Weather | day/night only | no weather, no rain, no lightning |
| Saves | `user://inventory.json` (weapon skins) | no profile or identity |
| Render cost | 7.8M primitives, 7000 draw calls at spawn (1280x720) | far too heavy for phones |

Nothing called "Nightjam" existed before this work.

## Phases
1. Multiplayer: rooms, LAN discovery, relay server for online play, prediction, interpolation, reconnect.
2. UI: theme, menus, HUD, touch layout editor, key and gamepad rebinding.
3. Graphics settings: seven presets plus custom, saved.
4. City: deterministic procedural districts, streamed, with interiors.
5. Weather, lightning, wet surfaces.
6. Characters, camera collision.
7. Audio: footsteps by surface, ambience, fictional-language voices.
8. Weapon shop and economy.
9. NPC life and ambient conversations.
10. The Nightjam (last). Its dialogue spec replaces the first prompt's NPC conversation section.
11. Performance pass, regression tests, independent review.
