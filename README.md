# Trey

A free triple-tile puzzle for the phone. Tap uncovered tiles from a layered pile into a 7-slot tray. Three of a kind clear.

This is a Godot 4.3 (GDScript) port of the web game at [lamkln/trey](https://github.com/lamkln/trey). Same mechanic, same local “ad harvest” loop, fake ads only.

**Play the web build:** <https://lamkln.github.io/trey-godot/>  
**Android debug APK:** <https://github.com/lamkln/trey-godot/releases/latest>

Not affiliated with Block Blast or any commercial title. The look is original artwork inspired by bright plastic puzzle cubes. No official assets, names, or logos are used.

## What’s in the game

- Layered pile, only uncovered tiles are tappable
- 7-slot tray, identical types group, three of a kind clear
- Combos, particles, screen shake, generated sounds, optional vibration
- Local difficulty brain (`user://trey-brain-v1.json`): boost, harvest past your high score + 1,000, then a stuffed tray and a “Watch to continue” offer
- Simulated ads (nothing is for sale, nothing leaves the device)
- “What happened?” explains how the last run was rigged

## Look notes

Compared with the earlier web build, this port tightens the Block Blast-style presentation without copying assets:

- Flatter periwinkle background (`#4357ad` → `#5571bf`)
- Color-only plastic cubes (no glyphs), hard top-left light, thick dark bottom lip, tighter corners
- Larger gold crown and best score, huge centered white score, no wave label
- Thin outlined gear
- Navy board with a faint grid and small gold sparkles
- 7 tray wells sitting on the open blue field, no heavy dock bar

## Run it

Godot 4.3, mobile renderer.

```
godot --path . --display-driver x11
```

Headless export (templates for 4.3.stable already required):

```
godot --headless --path . --export-release "Web" docs/index.html
godot --headless --path . --export-debug "Android" build/android/trey-debug.apk
```

Nunito is included under the SIL Open Font License (see `assets/fonts/OFL.txt`).
