# Badımcan: Civil Disorder

Eggplant open-world physics comedy game, Godot 4.4+.

## Run
Import `project.godot` in Godot 4.4 or newer and press Play.

Tests (after opening the project once):

* `godot --headless -s tests/test_weapons.gd`
* `godot --headless --fixed-fps 60 -s tests/test_rules.gd` — money, identity, chair, knock-down and path rules
* `godot --headless -s tests/test_english.gd` — lists any screen text left untranslated in English
* `python3 tools/net_test.py 8 lan` (or `relay`, which needs `pip install websockets`) — that many copies of
  the game on one machine join, move, shop, sit and play a round

## Download a build
GitHub **Actions** builds every push to `main`. Open the latest green **Build** run and download
`badimcan-android` (APK) or `badimcan-windows` from **Artifacts**. Both are zip files; you must be signed in to GitHub.

## If it does not start
* **Android:** the normal APK draws with OpenGL. If a start fails, the next one shows a screen saying
  where it stopped: send a screenshot of it. `badimcan-android-vulkan` is the same game on Vulkan, for
  comparison.
* **PC, pressing Play does nothing or the window closes:** in the editor, change the renderer (top
  right) from *Forward+* to *Compatibility* and try again, then send the red lines from **Output** and
  **Debugger**, your Godot version and your graphics card.

## Contents
Core movement and ragdoll, LAN multiplayer, city zones with NPCs and vehicles, weapon module in `weapons/`.
Detailed models: characters with animated limbs and faces, seven NPC outfits, buildings, vehicles,
ten weapons, street and playground props, trees and grass, PBR materials, day/night with street lamps.
See `ROADMAP.md` for what is left and `CREDITS.md` for licences.

## Places you can use
Fifteen buildings are open (`world/interiors.gd`): weapon shop, supermarket, clothes shop, fish restaurant,
teahouse, arcade, bowling hall, mall, police station, garage, office, hotel, house, flat and a ruin.
Sit on chairs, order food (you move faster for a while), buy weapons and skins, play the two machines,
and look for the golden dolmas. Townsfolk walk in, sit down and ride the bus between two stops.
**Personaj** in the menu changes who you are; **Oyun rejimləri** starts the dolma hunt or the knock-down
battle.

## Sounds
Footsteps, the background of each district, engines and thunder are synthesised by `tools/make_audio.py`
(our own, CC0). They have been checked for level only, not judged by ear.

## Townsfolk and the BADIMCAN language
About a hundred vegetable townsfolk (`characters/veg.gd`, `npc/population.gd`) chat in groups and walk the
pavements. They speak an invented language with recorded voices and optional subtitles; subtitle and
dialogue settings are in the menu. Words and conversations live in `tools/voice/dialogue.py`; the host
chooses what is said and every player hears the same conversation.

## Tested
In Godot 4.4.1 on Linux without a GPU (2 January 2027): import, the weapon, rule and English tests, and
`tools/net_test.py` with 4, 8, 12 and 16 copies of the game on **one machine**, direct and through the
relay. That checks the rules, not a real network: no internet latency or packet loss, and no phones.
CI runs the three test files and the 4-player session.
Sounds and voices have only been checked for level and clipping, **not judged by ear**.
**Not tested on a real phone, on Windows or on a GPU**, so frame rate is unknown. The reported Android
crash and PC start failure have not been reproduced; see `docs/OVERHAUL.md`.

## Regenerating assets
Needs Python with `bpy`, `numpy` and `pillow`.

    python3 tools/make_textures.py
    python3 tools/blender/character.py
    python3 tools/blender/nature.py
    python3 tools/blender/buildings.py
    python3 tools/blender/props.py
    python3 tools/blender/weapons.py
    python3 tools/blender/car.py path/to/CarConcept.glb

Voices (needs `kokoro-onnx`, `soundfile`, `numpy` and the Kokoro model files):

    python3 tools/voice/build.py path/to/kokoro.onnx path/to/voices.bin

Only missing clips are rendered; delete a clip from `audio/voice/` to render it again.

Materials are assigned in `assets.gd` from the material names inside each GLB.
