# GTA-inspired Third-Person Player Controller (Godot 4.3)

Independent import module. It does not edit the city map or the existing scripts/main.gd player. Muse can import it when ready and decide how to integrate it.

## Scene hierarchy
Player (CharacterBody3D) [attach controller]
- CollisionShape3D (CapsuleShape3D)
- CharacterModel (Node3D; import a rigged humanoid model here)
- CameraPivot (Node3D; position y about 1.55)
  - SpringArm3D (length about 4.5; collision enabled)
    - Camera3D (current = true)

Set capsule radius about 0.34 and height about 1.8. Model forward should face local -Z. Enable SpringArm collision against world geometry.

## Input Map
Project Settings > Input Map:
- move_left = A / Left
- move_right = D / Right
- move_forward = W / Up
- move_back = S / Down
- run = Shift
- sprint = Ctrl (optional)
- jump = Space

## Existing mobile HUD integration
Callable methods:
- set_mobile_move_input(Vector2) — joystick vector, range -1..1
- set_mobile_run(bool)
- set_mobile_sprint(bool)
- request_mobile_jump()

Connect existing joystick and button signals to these methods. Do not add a second joystick if the project already has one.

## Realistic model and animation
The controller works without AnimationTree, but GTA-style visuals need a rigged humanoid model and animation clips. Configure an AnimationTree with idle/walk/run blend and jump, set animation_tree_path and use_animation_tree in Inspector. Use properly licensed/royalty-free assets or a custom model; no GTA V copyrighted model is included.

## Safe import
Copy the script into scripts/player/, attach to a new Player CharacterBody3D scene, test in a separate scene first, then connect to the current world. This avoids editing the map Muse is currently building.
