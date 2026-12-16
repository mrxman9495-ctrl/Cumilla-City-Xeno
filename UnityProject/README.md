# CUMILLA CITY — XENO Unity Rebuild

This folder is a **new Unity 6 project scaffold**. The existing Godot project remains untouched on the main branch. Work is isolated on branch `unity-rebuild`.

## Current status

- Unity project structure and editor version pinned to Unity 6.0.32f1.
- Runtime blockout: road cross, placeholder buildings, player capsule, follow camera and HUD.
- Keyboard movement (WASD/arrows), Shift to run, Space to jump.
- Basic touch movement/camera drag support.
- This is a functional starting blockout, **not photorealistic yet**. It intentionally contains placeholder geometry until real licensed human, vehicle, building and street assets are imported.

## Open

Open the `UnityProject` folder in Unity Hub with Unity 6.0.32f1. Open a new empty 3D scene, save it as `Assets/Scenes/Main.unity`, then press Play. The bootstrap creates the test world at runtime.

## Android target

Set Build Profiles to Android, Landscape orientation, ARM64, IL2CPP, and a suitable minimum API level for the target phone. Test at 30 FPS first, then profile on the Infinix Note 50S before increasing quality.

## Photorealistic roadmap

1. Replace capsule with a rigged realistic human character and animation controller.
2. Import licensed PBR building, road, vehicle and vegetation assets.
3. Build a measured Cumilla street layout from permitted map/photogrammetry sources.
4. Add baked lighting, reflection probes, occlusion culling, LODs and texture streaming.
5. Add vehicles, traffic AI, pedestrians, missions and touch UI.
6. Profile memory, thermal load and frame time on the actual Android device.

Do not use copyrighted GTA V models, maps, sounds or extracted game assets.
\n## GitHub Actions APK build\n\nThe workflow is \`.github/workflows/unity-android.yml\`. Before it can build, add a valid Unity Personal license file as the repository Actions secret \`UNITY_LICENSE\` (Settings → Secrets and variables → Actions). The first APK has **not** been built or tested yet; the workflow will produce an artifact after license setup and a successful run.\n