extends CharacterBody3D
class_name XenoGTAThirdPersonController
## Standalone GTA-inspired third-person controller for Cumilla City (Godot 4.3).

@export_group("Movement")
@export var walk_speed: float = 4.2
@export var run_speed: float = 6.8
@export var sprint_speed: float = 9.2
@export var acceleration: float = 16.0
@export var deceleration: float = 20.0
@export var jump_velocity: float = 5.4
@export var gravity_scale: float = 1.0
@export var turn_speed: float = 10.0

@export_group("Camera")
@export var camera_pivot_path: NodePath = ^"CameraPivot"
@export var camera_sensitivity: float = 0.0035
@export var camera_min_pitch: float = deg_to_rad(-35.0)
@export var camera_max_pitch: float = deg_to_rad(58.0)
@export var camera_drag_area_ratio: float = 0.42

@export_group("Animation")
@export var animation_tree_path: NodePath
@export var locomotion_blend_parameter: String = "parameters/Locomotion/blend_position"
@export var use_animation_tree: bool = false

@export_group("Input Actions")
@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var move_forward_action: StringName = &"move_forward"
@export var move_back_action: StringName = &"move_back"
@export var run_action: StringName = &"run"
@export var sprint_action: StringName = &"sprint"
@export var jump_action: StringName = &"jump"

var mobile_move_input: Vector2 = Vector2.ZERO
var mobile_run: bool = false
var mobile_sprint: bool = false
var mobile_jump_queued: bool = false
var camera_pivot: Node3D
var animation_tree: AnimationTree
var camera_yaw: float = 0.0
var camera_pitch: float = -0.12
var camera_dragging: bool = false
var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))

func _ready() -> void:
	camera_pivot = get_node_or_null(camera_pivot_path) as Node3D
	if camera_pivot:
		camera_pivot.rotation.x = camera_pitch
	animation_tree = get_node_or_null(animation_tree_path) as AnimationTree
	if animation_tree:
		animation_tree.active = use_animation_tree

func set_mobile_move_input(value: Vector2) -> void:
	mobile_move_input = value.limit_length(1.0)

func set_mobile_run(value: bool) -> void:
	mobile_run = value

func set_mobile_sprint(value: bool) -> void:
	mobile_sprint = value

func request_mobile_jump() -> void:
	mobile_jump_queued = true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.position.x >= get_viewport().get_visible_rect().size.x * camera_drag_area_ratio:
			camera_dragging = touch.pressed
	elif event is InputEventScreenDrag and camera_dragging:
		var drag := event as InputEventScreenDrag
		camera_yaw -= drag.relative.x * camera_sensitivity
		camera_pitch -= drag.relative.y * camera_sensitivity
		camera_pitch = clampf(camera_pitch, camera_min_pitch, camera_max_pitch)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw -= event.relative.x * camera_sensitivity
		camera_pitch -= event.relative.y * camera_sensitivity
		camera_pitch = clampf(camera_pitch, camera_min_pitch, camera_max_pitch)

func _physics_process(delta: float) -> void:
	var keyboard_input := Input.get_vector(move_left_action, move_right_action, move_forward_action, move_back_action)
	var move_input := mobile_move_input if mobile_move_input.length() > 0.05 else keyboard_input
	var cam_basis := Basis(Vector3.UP, camera_yaw)
	var direction := (cam_basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()
	var is_sprinting := mobile_sprint or Input.is_action_pressed(sprint_action)
	var is_running := mobile_run or Input.is_action_pressed(run_action)
	var target_speed := sprint_speed if is_sprinting else (run_speed if is_running else walk_speed)
	if direction.length() < 0.05:
		target_speed = 0.0
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var target_velocity := direction * target_speed
	var rate := acceleration if target_velocity.length() > horizontal.length() else deceleration
	horizontal = horizontal.move_toward(target_velocity, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= gravity * gravity_scale * delta
	elif Input.is_action_just_pressed(jump_action) or mobile_jump_queued:
		velocity.y = jump_velocity
		mobile_jump_queued = false
	else:
		velocity.y = 0.0
	if direction.length() > 0.1:
		var target_rotation := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_rotation, turn_speed * delta)
	move_and_slide()
	_update_camera()
	_update_animation(move_input, target_speed)

func _update_camera() -> void:
	if camera_pivot:
		camera_pivot.rotation.y = camera_yaw
		camera_pivot.rotation.x = camera_pitch

func _update_animation(move_input: Vector2, target_speed: float) -> void:
	if not animation_tree or not use_animation_tree:
		return
	if animation_tree.has_parameter(locomotion_blend_parameter):
		var normalized_speed := clampf(target_speed / sprint_speed, 0.0, 1.0)
		animation_tree.set(locomotion_blend_parameter, Vector2(move_input.x, -normalized_speed * move_input.length()))
