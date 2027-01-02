# World and visual overhaul

## Stage 0: audit and startup (31 Dec 2026)

Reported: Android crashes after launch; on PC the editor opens the project but Play fails.

Tried at commit 0941284 (Linux, software graphics, no phone, no Windows):

| Run | Result |
|---|---|
| Godot 4.4.1, Forward+ (PC) | starts and plays, no errors |
| Godot 4.4.1, Vulkan mobile (old Android renderer) | starts and plays; Vulkan validation complains on any 2D UI, also in an empty project (engine, not game) |
| Godot 4.4.1, OpenGL | starts and plays; colours washed out (fixed) |
| Godot 4.4.1 exported pack, headless | starts, no errors |
| Godot 4.7.2 and 4.8, headless | import and start, no errors |
| Menus, all presets, LAN host, driving, weather, weapons (headless) | no script errors |

**Neither failure was reproduced, so neither is confirmed fixed.** What changed:
* Android now uses OpenGL (likeliest cause of a native crash is the Vulkan driver; unproven).
* `boot.tscn` shows a screen at once and records the stage; after a failed start it shows the report
  and starts with the lightest graphics.
* File logging is on for every platform.

Still needed to close this: the boot report screenshot or `adb logcat` from the phone; from the PC the
Output and Debugger errors, Godot version and graphics card.

## Inventory

| State | Systems |
|---|---|
| Works, keep | player movement and ragdoll, LAN host/join, menus and settings, weapons and economy, day and weather, procedural city and surface map, townsfolk dialogue |
| Works, needs improvement | buildings (few families), townsfolk models (built from simple shapes, no skeleton), player and townsfolk animation (moved by code, no rig), vehicles (one car model in several paints and a bus, simple driving) |
| Partial | interiors, graphics settings on mobile |
| Not verified | online relay across the internet, touch controls on a real screen, anything on a phone or Windows |

Dependencies to respect: `main.gd` creates every system by hand and the order matters; network code finds
nodes by name under `/root/Main`; `world/surface.gd` feeds both the ground shader and footsteps.

## Done since (31 Dec 2026 to 2 Jan 2027)

* City: street furniture, signs, markets, night market, parks, industry yards, old-town and waterfront
  details (`world/streets.gd`); wall details on several building families.
* Fifteen interiors, food, weapon shop, two game modes, mini-games, golden dolmas, character page.
* Townsfolk go into shops and restaurants and ride the bus.
* Footsteps and district ambience; English for the menus and prompts.
* Multiplayer session test for 4 to 16 players.
* About a third less memory after the city is built (measured headless; may or may not matter on the phone).
* An independent review on 2 Jan found money, identity, sitting, path and packet-size faults; they are
  fixed and covered by `tests/test_rules.gd` and `tools/net_test.py` where a test can reach them.

## Open

* Stage 0: both startup failures, until the phone and PC reports arrive.
* The relay takes a player's id on trust, so somebody who knows an id could receive that player's
  invites. It needs signed identities.
* Townsfolk and player models have no skeleton; one car model and a bus; lifts are decoration;
  interiors are ground floor only.
* Frame rate, touch layout and sound have not been judged on a real device.
