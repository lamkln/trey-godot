# Trey

A free triple-tile puzzle for the phone. Tap uncovered tiles from a layered pile into a 7-slot tray. Three of a kind clear.

This is a Godot 4.3 (GDScript) port of the web game at [lamkln/trey](https://github.com/lamkln/trey). Same mechanic. The web / desktop demo still uses the local “ad harvest” loop and fake ads. The Android release is Play-policy-safe: continue offers, frequency-capped interstitials, and an open difficulty ramp — hidden board-rigging and the secret score bump are off.

**Play the web build:** <https://lamkln.github.io/trey-godot/>  
**Android release (AAB + APK):** see GitHub Releases  
**Privacy policy:** <https://lamkln.github.io/trey-godot/privacy.html>

Not affiliated with Block Blast or any commercial title. The look is original artwork inspired by bright plastic puzzle cubes. No official assets, names, or logos are used.

## What’s in the game

- Layered pile, only uncovered tiles are tappable
- 7-slot tray, identical types group, three of a kind clear
- Combos, particles, screen shake, generated sounds, optional vibration
- Local difficulty brain (`user://trey-brain-v1.json`)
- Android: real AdMob rewarded ads for “Watch to continue”, and capped interstitials between runs (test ad units until you fill in `config/ads.gd`)
- Web / desktop demo: fake ads and the original harvest loop, nothing leaves the device
- “What happened?” explains the last run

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
./tools/build-release.sh   # signed AAB + APK (keystore in keys/, gitignored)
```

## Production ads

Edit **one file**: [`config/ads.gd`](config/ads.gd). It currently uses Google’s official test AdMob app ID and unit IDs. When you have a real AdMob app for `com.lamkln.trey`, paste the app ID plus the rewarded and interstitial unit IDs there and set `USE_TEST_ADS` to `false`. The release build script copies the app ID into the plugin config.

The release keystore lives at `keys/trey-release.keystore` (not in git). Keep a private backup of the keystore and its password; losing them means you cannot update the Play listing with the same signing key.

Nunito is included under the SIL Open Font License (see `assets/fonts/OFL.txt`).
