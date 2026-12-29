# Badımcan: Civil Disorder

Eggplant open-world physics comedy game, Godot 4.4+.

## Run
Import `project.godot` in Godot 4.4 or newer and press Play.

Weapon tests (after opening the project once): `godot --headless -s tests/test_weapons.gd`

## Download a build
GitHub **Actions** builds every push to `main`. Open the latest green **Build** run and download
`badimcan-android` (APK) or `badimcan-windows` from **Artifacts**. Both are zip files; you must be signed in to GitHub.

## Contents
Core movement and ragdoll, LAN multiplayer, city zones with NPCs and vehicles, weapon module in `weapons/`.
Detailed models: characters with animated limbs and faces, seven NPC outfits, buildings, vehicles,
ten weapons, street and playground props, trees and grass, PBR materials, day/night with street lamps.
See `ROADMAP.md` for what is left and `CREDITS.md` for the car model licence.

## Tested
In Godot 4.4.1 on Linux without a GPU: import, weapon tests, a scripted gameplay run
(drive, ragdoll, all weapons, night) and host/join between two local instances.
**Not tested on a real phone or GPU**, so frame rate on mobile is unknown.

## Regenerating assets
Needs Python with `bpy`, `numpy` and `pillow`.

    python3 tools/make_textures.py
    python3 tools/blender/character.py
    python3 tools/blender/nature.py
    python3 tools/blender/buildings.py
    python3 tools/blender/props.py
    python3 tools/blender/weapons.py
    python3 tools/blender/car.py path/to/CarConcept.glb

Materials are assigned in `assets.gd` from the material names inside each GLB.
