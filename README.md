# HAZO

A first-person multiplayer survival game on a procedurally generated island.

**Current stage: Delta** - early builds, main features still going in. Not on
Steam yet.

## Download

Go to **[Releases → latest](https://github.com/gremstard/hazo/releases/latest)**
and pick the one file for your computer:

| your computer | download |
|---|---|
| Windows PC (almost all) | `HAZO-<version>-windows-x64.zip` |
| Windows on ARM (Snapdragon / Copilot+ laptops) | `HAZO-<version>-windows-arm64.zip` |
| Mac with Apple chip (M1, M2, M3, M4 - any Mac from late 2020 on) | `HAZO-<version>-macos-apple-silicon.zip` |
| Mac with Intel chip (older Macs) | `HAZO-<version>-macos-intel.zip` |
| Linux PC / Steam Deck | `HAZO-<version>-linux-x64.tar.gz` |
| Linux on ARM (Raspberry Pi 5, ...) | `HAZO-<version>-linux-arm64.tar.gz` |

Not sure which Mac you have? Apple menu → About This Mac → "Chip" means
Apple, "Processor ... Intel" means Intel.

## First launch

The builds aren't code-signed yet, so your system will warn you once:

- **Windows:** unzip, open the `HAZO` folder, run `HAZO.exe`. If SmartScreen
  says "Windows protected your PC", click **More info → Run anyway**.
- **macOS:** unzip and drag `HAZO.app` into Applications. The first time,
  right-click it → **Open** → **Open**. (If macOS says the app is "damaged",
  run `xattr -dr com.apple.quarantine /Applications/HAZO.app` in Terminal.)
  Run it from Applications, not straight from Downloads, so it can update
  itself.
- **Linux:** `tar -xzf HAZO-*.tar.gz`, then run `HAZO/HAZO.x86_64` (or
  `HAZO.arm64`).

## Updates

HAZO checks this page when it starts. When a new version is out, Play is
locked and the game downloads the new version, installs it over itself and
restarts - you don't need to come back here. Without internet you can still
play; multiplayer only works between players on the same version.

## Versions

`stage.major.minor` - for example `delta.0.0`.

| stage | meaning |
|---|---|
| **Delta** | not on Steam; main features being added |
| **Beta** | on Steam, early access |
| **Alpha** | full Steam release |
| **Omega** | the complete designed game: every biome, every feature |

## Credits

- Visual effects (grass, water, sky, toon shading): **Binbun3D**
- Animations: **Universal Animation Library 1 & 2 by Quaternius**
- Textures: **Screaming Brain Studios** (Tiny Texture Packs)
- Nature models: Ultimate Nature Pack by Quaternius
- Props: Modular Terrain Collection by Loafbrr
- Skyboxes: Kenney
- Terrain: Voxel Tools by Marc Gilleron (Zylann) - MIT
- Engine: Godot Engine - MIT

The full list and licences are in the game: Main menu → Credits.
