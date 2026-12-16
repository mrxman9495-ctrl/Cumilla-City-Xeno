# CUMILLA CITY — Phase 1

Original open-world Android game prototype inspired by Cumilla, Bangladesh.
Built with **Godot 4.3**, optimized for **Infinix NOTE 50S 5G**, with Samsung Galaxy A07 as fallback.

> This is a real editable Godot project, not a mockup or video. Phase 1 is
> playable now. It is a stylized-realistic prototype: GTA V-level assets and
> animation would require a large licensed art pipeline and much stronger
> hardware, so Phase 1 focuses on a smooth, complete playable foundation.

## Playable in Phase 1

- Cumilla-inspired city grid with **Kandirpar Market**, **Dharmasagar Lake**
  and **Tomchom Bridge** over a canal
- Detailed procedural buildings with window facades, shops, signs, awnings,
  roofs, water tanks and antennas
- Roads with sidewalks, lane markings, zebra crossings, traffic lights,
  street lamps, trees, market stalls, benches and a bus stop
- Third-person player: walk, run, jump, smooth camera, animated limbs
- Enter/exit and drive **cars, motorcycles, CNG auto-rickshaws and rickshaws**
- AI traffic: cars, bikes, CNGs, buses and trucks using left-hand traffic
- Animated pedestrian NPCs who step aside from the player/vehicle
- Original story: Arif, Rafiq and a package across Cumilla
- 3 missions, dialogue, money rewards, wanted stars and police chase/busted
- Day/night cycle, street/headlight glow at night, Clear/Cloudy/Rain weather
- Minimap with roads, lake, canal, mission, traffic and police
- Graphics settings: **Low / Medium / High / Ultra / Experimental Extreme**
  (High/Ultra for Infinix NOTE 50S 5G, Medium for Galaxy A07)
- Save data for money, mission progress and graphics quality
- Android export preset + GitHub Actions APK workflow

## Controls

### Android / touch
- Left joystick: walk/run or steer
- Drag right side of screen: camera
- JUMP / RUN buttons on foot
- ENTER / EXIT near a parked car, bike or CNG
- GAS / BRAKE / HORN while driving
- Graphics and Weather buttons at the top

### Keyboard / mouse
- WASD or arrows: move / drive
- Shift: run
- Space: jump
- E or F: enter/exit vehicle
- Right-drag or left-drag on right side: camera
- Mouse wheel: camera distance
- R: reset player/vehicle, P/Esc: pause

## Run in Godot

1. Install Godot **4.3-stable** (standard, not .NET).
2. Import this folder (`project.godot`).
3. Press Play. Main scene: `scenes/main.tscn`.

Headless smoke test:

```bash
godot --headless --path . -s tests/sim_test.gd
```

Expected output starts with `CUMILLA_SIM_OK`.

## Build Android APK

Push to GitHub `main` or run the **Build Android APK** workflow manually.
GitHub Actions downloads Godot 4.3 + export templates, runs the smoke test,
exports a debug-signed APK and uploads it as the `cumilla-city-apk` artifact.

Package ID: `com.xeno.cumillacity`
A Play Store release still needs your own release keystore.

## Project structure

```text
project.godot
scenes/main.tscn
scripts/main.gd       City, player, vehicles, traffic, NPCs, missions, HUD
scripts/joystick.gd   Smooth dynamic touch joystick
scripts/minimap.gd    City minimap
tests/sim_test.gd     Headless gameplay smoke test
assets/               Reserved for future models/textures/audio
export_presets.cfg    Android export preset
.github/workflows/    APK build workflow
```

## Working together without conflicts

- Do not edit the same file at the same time.
- Xeno / Muse: city map, environment, character and vehicle visuals, scenes.
- ChatGPT: GDScript systems, player controller, missions, bug fixing, APK.
- Pull the latest `main` before starting, commit small changes, and run the
  smoke test before pushing.

## Photorealistic upgrade branch

See `docs/XENO_PHOTOREALISTIC_UPGRADE.md` for the XENO asset/environment
upgrade report, missing asset list, merge notes and next tasks.

## Phase 2 ideas

- Real 3D character/vehicle models and skeletal animations
- Larger map: Rajganj, Chawkbazar, Cumilla University road, Lalmai hills
- More missions, shops, garage, vehicle damage and repair
- Weapon/combat system only if the design needs it
- Better traffic lights, intersections and pedestrian crossings
- Engine/horn/city ambience audio
- Performance profiling on a real Galaxy A07
