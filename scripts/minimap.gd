extends Control
## Cumilla City minimap: road grid, Dharmasagar lake, player, mission and police.

var city_half := 135.0
var road_positions: Array = [-90.0, -45.0, 0.0, 45.0, 90.0]
var player_pos := Vector3.ZERO
var player_heading := 0.0
var mission_pos := Vector3.ZERO
var has_mission := true
var police_positions: Array = []
var traffic_positions: Array = []

func _ready() -> void:
    custom_minimum_size = Vector2(168, 168)
    mouse_filter = MOUSE_FILTER_IGNORE

func _to_map(p: Vector3) -> Vector2:
    var s := size.x / (city_half * 2.0)
    return Vector2(size.x * 0.5 + p.x * s, size.y * 0.5 + p.z * s)

func _draw() -> void:
    var s := size.x / (city_half * 2.0)
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.10, 0.08, 0.82))
    # City blocks.
    draw_rect(Rect2(Vector2(5, 5), size - Vector2(10, 10)), Color(0.10, 0.20, 0.13, 0.9))
    # Dharmasagar lake.
    var lake := _to_map(Vector3(-67.5, 0, 67.5))
    draw_circle(lake, 27.0 * s, Color(0.10, 0.45, 0.75, 0.95))
    draw_arc(lake, 27.0 * s, 0, TAU, 40, Color(0.65, 0.9, 1.0), 1.5)
    # Canal + Tomchom Bridge.
    var canal_x := _to_map(Vector3(118, 0, 0)).x
    draw_rect(Rect2(canal_x - 4, 0, 8, size.y), Color(0.08, 0.38, 0.68, 0.9))
    # Roads.
    for rp in road_positions:
        var v := _to_map(Vector3(float(rp), 0, 0)).x
        var h := _to_map(Vector3(0, 0, float(rp))).y
        draw_line(Vector2(v, 0), Vector2(v, size.y), Color(0.72, 0.75, 0.78), 5.0)
        draw_line(Vector2(0, h), Vector2(size.x, h), Color(0.72, 0.75, 0.78), 5.0)
    # Landmark dots.
    draw_circle(_to_map(Vector3(22.5, 0, -22.5)), 4.0, Color(1.0, 0.72, 0.20))
    draw_circle(_to_map(Vector3(112, 0, 0)), 4.0, Color(1.0, 0.45, 0.20))
    for tp in traffic_positions:
        draw_circle(_to_map(tp), 2.0, Color(0.85, 0.85, 0.85, 0.75))
    for pp in police_positions:
        draw_circle(_to_map(pp), 4.0, Color(0.25, 0.45, 1.0))
        draw_arc(_to_map(pp), 6.0, 0, TAU, 20, Color(1, 0.2, 0.2), 1.5)
    if has_mission:
        var mp := _to_map(mission_pos)
        draw_circle(mp, 6.0, Color(1.0, 0.78, 0.10))
        draw_arc(mp, 9.0, 0, TAU, 24, Color(1.0, 0.78, 0.10), 2.0)
    # Player arrow. Heading is Godot yaw; forward = (-sin, -cos) in x/z.
    var p := _to_map(player_pos)
    var fwd := Vector2(-sin(player_heading), -cos(player_heading))
    var right := Vector2(-fwd.y, fwd.x)
    var pts := PackedVector2Array([p + fwd * 9.0, p - fwd * 6.0 + right * 5.0, p - fwd * 6.0 - right * 5.0])
    draw_colored_polygon(pts, Color.WHITE)
    draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.65), false, 2.0)
