# OVERDRIVE

**Enter the arena. Spin up. Battle.**

OVERDRIVE is a 3D spinning-top battle game built solo in Godot 4.8 for the Hack Club MFG Gambler's Jam, in about 7 hours. Pick a top, launch it into a dished metal arena, and knock your rival out before you run out of spin.

**Play in your browser:** https://sri250745.itch.io/overdrive

## Gameplay

- Choose from 4 tops, each with its own Attack, Defense, Stamina and Speed stats.
- Lock in your launch power, then battle a rival in the arena.
- A round ends by **Spin Out** (a top's spin hits zero, worth 1 point) or **Ring Out** (a top is knocked out through a gap in the arena wall, worth 2 points).
- First to **3 points** wins the match and moves on to the next of 3 rivals.
- Fill your Overdrive meter during the fight, then trigger **Overdrive** for a short burst of extra power.

## Controls

| Action | Keys |
|--------|------|
| Choose a top (menu) | A / D or Left / Right |
| Start battle | Enter or Space |
| Lock launch power | Space |
| Steer | W A S D or Arrow keys |
| Dash (in the direction you steer) | Space |
| Overdrive (when meter is full) | Shift or E |
| Skip to next round (results screen) | Enter |
| Back to menu | Esc |

## Open the Project in Godot 4.8

1. Install [Godot 4.8](https://godotengine.org/download/) (standard version, not .NET).
2. On this page click **Code → Download ZIP**, then unzip it. (Or run `git clone` with this repository's URL.)
3. Open Godot, click **Import**, and select `project.godot` in the unzipped folder.
4. Click **Import & Edit**, then press **F5** to run.

## Project Structure

- `project.godot` - project settings (1280x720, main scene `main.tscn`)
- `main.tscn` - main scene
- `main.gd` - all game logic: arena, tops, physics, AI rivals, UI and generated sound effects
- `export_presets.cfg` - Web export settings used for the itch.io build

## Credits

- Design, code and everything else: solo developer (Hack Club MFG Gambler's Jam entry)
- Built with [Godot Engine](https://godotengine.org/) (MIT License)
- This project contains no imported art, music or sound files. The 3D models are built from Godot primitives and the sound effects are generated in code.

## Links

- itch.io page: https://sri250745.itch.io/overdrive
