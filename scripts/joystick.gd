extends Control
## Dynamic virtual left joystick: the base appears where the thumb lands
## (inside this control), with a deadzone, rescaled output and smoothing.
## `value` is in [-1,1] x/y; full tilt = sprint speed in main.gd.
var value := Vector2.ZERO
var _raw := Vector2.ZERO
var _touch_id := -1
var _center := Vector2.ZERO
var _knob := Vector2.ZERO
const DEADZONE := 0.14

func _ready() -> void:
	custom_minimum_size = Vector2(190, 190)
	mouse_filter = MOUSE_FILTER_STOP
	_center = size * 0.5
	_knob = _center

func _process(delta: float) -> void:
	# Smooth the reported value so movement eases in/out instead of snapping.
	var target := _raw if _touch_id != -1 else Vector2.ZERO
	value = value.lerp(target, minf(1.0, delta * 18.0))
	if value.length() < 0.015 and target == Vector2.ZERO:
		value = Vector2.ZERO
	if _touch_id != -1:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_id == -1:
			_touch_id = t.index
			_center = _clamp_center(t.position) # dynamic origin
			_update(t.position)
		elif not t.pressed and t.index == _touch_id:
			_release()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			_update(d.position)
	elif event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT:
			if m.pressed:
				_touch_id = 99
				_center = _clamp_center(m.position)
				_update(m.position)
			elif _touch_id == 99:
				_release()
	elif event is InputEventMouseMotion and _touch_id == 99:
		_update((event as InputEventMouseMotion).position)

func _clamp_center(pos: Vector2) -> Vector2:
	var r := size.x * 0.38
	return Vector2(clampf(pos.x, r, size.x - r), clampf(pos.y, r, size.y - r))

func _release() -> void:
	_touch_id = -1
	_raw = Vector2.ZERO
	_center = size * 0.5
	_knob = _center
	queue_redraw()

func _update(local_pos: Vector2) -> void:
	var max_r := size.x * 0.38
	var offset := local_pos - _center
	if offset.length() > max_r:
		# Dragging past the rim pulls the base along (floating joystick feel)
		_center = _clamp_center(local_pos - offset.normalized() * max_r)
		offset = local_pos - _center
		if offset.length() > max_r:
			offset = offset.normalized() * max_r
	_knob = _center + offset
	var v := offset / max_r
	var mag := v.length()
	if mag < DEADZONE:
		_raw = Vector2.ZERO
	else:
		_raw = v.normalized() * ((mag - DEADZONE) / (1.0 - DEADZONE))
	queue_redraw()

func _draw() -> void:
	var c := _center
	var active := _touch_id != -1
	draw_circle(c, size.x * 0.42, Color(1, 1, 1, 0.16 if active else 0.09))
	draw_arc(c, size.x * 0.42, 0, TAU, 48, Color(1, 1, 1, 0.65 if active else 0.4), 2.5)
	draw_arc(c, size.x * 0.42 * DEADZONE, 0, TAU, 32, Color(1, 1, 1, 0.25), 1.5)
	var k := _knob if active else c
	draw_circle(k, size.x * 0.185, Color(1, 1, 1, 0.55 if active else 0.35))
	draw_arc(k, size.x * 0.185, 0, TAU, 40, Color(1, 0.85, 0.3, 0.8 if active else 0.0), 3.0)
