extends Node3D
## CUMILLA CITY - Phase 1 playable open-world prototype by XENO.
## Original Cumilla-inspired city: Kandirpar, Dharmasagar and Tomchom Bridge.
## Everything is procedural/original so the project runs without external assets.

const CITY_HALF := 135.0
const ROAD_POS := [-90.0, -45.0, 0.0, 45.0, 90.0]
const ROAD_W := 13.0
const BLOCK_CENTERS := [-67.5, -22.5, 22.5, 67.5]
const LAKE_CENTER := Vector3(-67.5, 0.0, 67.5)
const PLAZA_CENTER := Vector3(22.5, 0.0, -22.5)
const BRIDGE_POS := Vector3(112.0, 0.0, 0.0)
const SAVE_PATH := "user://cumilla_city_save.cfg"

var rng := RandomNumberGenerator.new()
var started := false
var paused_game := false
var elapsed := 0.0

# World / environment
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var environment: Environment
var sky_material: ProceduralSkyMaterial
var rain: CPUParticles3D
var clouds: Array = []
var water_material: StandardMaterial3D
var lamp_material: StandardMaterial3D
var headlight_material: StandardMaterial3D
var taillight_material: StandardMaterial3D
var building_count := 0
var tree_count := 0
var lamp_count := 0

# Player / camera
var player: CharacterBody3D
var player_visual: Node3D
var player_parts := {}
var player_heading := 0.0
var player_speed_now := 0.0
var walk_phase := 0.0
var cam_yaw := 0.65
var cam_pitch := 0.34
var cam_dist := 8.5
var cam_target := Vector3.ZERO
var camera: Camera3D
var run_toggle := false
var crouch_toggle := false
var fire_held := false
var fire_cooldown := 0.0
var reload_timer := 0.0
var ammo := 30
var tracers: Array = []
var jump_queued := false
var interact_queued := false
var gas_held := false
var brake_held := false
var test_throttle := 0.0
var test_steer := 0.0
var test_input_active := false

# Vehicles / NPCs
var vehicles: Array = []
var npcs: Array = []
var current_vehicle: Dictionary = {}
var police_vehicle: Dictionary = {}

# Game state / story
var money := 1500
var health := 100.0
var wanted := 0
var mission_index := 0
var mission_timer := 0.0
var bust_timer := 0.0
var evade_timer := 0.0
var crash_cooldown := 0.0
var dialogue_queue: Array = []
var dialogue_timer := 0.0
var mission_marker: Node3D
var mission_beam_material: StandardMaterial3D
var missions := [
    {
        "title": "MISSION 1: KANDIRPAR",
        "objective": "Meet Rafiq at Kandirpar market",
        "pos": Vector3(22.5, 0.0, -13.0),
        "reward": 500,
        "dialogue": [
            "Rafiq: Arif! Tumi ascho? Kandirpar-e ajke onek bhir.",
            "Rafiq: Ekta chhoto package Dharmasagar-e pouchate hobe. Keu jeno na dekhe.",
            "Arif: Thik ache. Taka ready rekho, ami pouchaye dicchi."
        ]
    },
    {
        "title": "MISSION 2: DHARMASAGAR",
        "objective": "Deliver the package at Dharmasagar lake",
        "pos": Vector3(-48.0, 0.0, 55.0),
        "reward": 900,
        "dialogue": [
            "Sakib: Package paisi. Kintu police Tomchom Bridge-er dike checkpost boshaise.",
            "Sakib: Bridge par hoite parle aro 2,000 taka paba. Sabdhane jao!",
            "Arif: Cumilla amar shohor. Rasta ami chini."
        ]
    },
    {
        "title": "MISSION 3: TOMCHOM BRIDGE",
        "objective": "Reach Tomchom Bridge. Police are watching!",
        "pos": Vector3(112.0, 0.0, 0.0),
        "reward": 2000,
        "dialogue": [
            "Rafiq: Shabbash Arif! Bridge par hoiso mane kaj shesh.",
            "Rafiq: 2,000 taka tomar account-e pathaye dilam.",
            "Arif: Eta shuru matro. Cumilla City ekdin amar naam chinbe."
        ]
    }
]

# Time / weather / quality
var time_of_day := 10.5 # 24h clock, advances in game
var weather := "Clear" # Clear, Cloudy, Rain
var weather_timer := 75.0
var quality_index := 1 # 0 Low, 1 Medium, 2 High, 3 Ultra
var quality_names := ["Low", "Medium", "High", "Ultra", "Extreme"]

# HUD
var hud_layer: CanvasLayer
var joystick: Control
var minimap: Control
var money_label: Label
var status_label: Label
var mission_label: Label
var prompt_label: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var menu_panel: PanelContainer
var context_buttons := {}
var quality_button: Button
var weather_button: Button
var control_panel: PanelContainer
var cam_sensitivity := 1.0
var steer_sensitivity := 1.0
var joystick_sensitivity := 1.0
var smooth_throttle := 0.0
var smooth_steer_input := 0.0
var outfit_index := 0
var outfit_button: Button
var ammo_label: Label
var crosshair_label: Label
var health_bar: ColorRect

var _mat_cache := {}
var _facade_materials: Array = []
var _asphalt_tex: Texture2D
var _concrete_tex: Texture2D
var _grass_tex: Texture2D
var _brick_tex: Texture2D
var _asphalt_normal: Texture2D
var _asphalt_rough: Texture2D
var _concrete_normal: Texture2D
var _facade_normal: Texture2D
var _asphalt_materials: Array = []
var _puddle_material: StandardMaterial3D
var _wet_streak_material: StandardMaterial3D
var _mm_transforms := {}
var _mm_materials := {}
var _stream_nodes: Array = []
var _stream_timer := 0.0

func _ready() -> void:
    rng.seed = 20261216
    _load_save()
    _make_textures()
    _build_environment()
    _build_city()
    _build_player()
    _spawn_parked_vehicles()
    _spawn_traffic()
    _spawn_pedestrians()
    _build_mission_marker()
    _build_hud()
    _apply_quality(quality_index)
    _update_mission_hud()
    _update_environment(0.0)
    cam_target = player.global_position + Vector3(0, 1.7, 0)
    _update_camera(1.0)

# ---------------------------------------------------------------- materials
func _noise_value(x: int, y: int, seed_value: int) -> float:
    var n := int(x * 374761393 + y * 668265263 + seed_value * 1442695040888963407)
    n = (n ^ (n >> 13)) * 1274126177
    return float((n ^ (n >> 16)) & 1023) / 1023.0

func _make_textures() -> void:
    _asphalt_tex = _make_noise_texture(Color(0.16, 0.17, 0.18), 0.10, 11)
    _concrete_tex = _make_noise_texture(Color(0.62, 0.63, 0.60), 0.10, 23)
    _grass_tex = _make_noise_texture(Color(0.16, 0.42, 0.18), 0.16, 37)
    _brick_tex = _make_brick_texture()
    _asphalt_normal = _make_normal_texture(11, 2.4)
    _asphalt_rough = _make_roughness_texture(11, 0.72, 0.98)
    _concrete_normal = _make_normal_texture(23, 1.5)
    _facade_normal = _make_facade_normal_texture()
    var facade_colors := [
        Color(0.86, 0.80, 0.68), Color(0.72, 0.78, 0.82), Color(0.88, 0.66, 0.52),
        Color(0.62, 0.76, 0.68), Color(0.92, 0.88, 0.82), Color(0.55, 0.62, 0.78),
        Color(0.82, 0.58, 0.58), Color(0.70, 0.70, 0.66)
    ]
    for i in facade_colors.size():
        var tex := _make_facade_texture(facade_colors[i], 100 + i * 17)
        var m := StandardMaterial3D.new()
        m.albedo_texture = tex
        m.roughness = 0.78
        m.metallic = 0.03
        m.normal_enabled = true
        m.normal_texture = _facade_normal
        m.normal_scale = 0.65
        m.set("texture_repeat", 1) # TextureRepeat enabled
        _facade_materials.append(m)

func _make_noise_texture(base: Color, variation: float, seed_value: int) -> Texture2D:
    var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
    for y in 256:
        for x in 256:
            var n := (_noise_value(x, y, seed_value) - 0.5) * 0.65 + (_noise_value(x / 8, y / 8, seed_value + 5) - 0.5) * 0.35
            var stripe := sin(float(x + y) * 0.35) * 0.015
            var c := base.lightened(n * variation * 2.0 + stripe)
            img.set_pixel(x, y, c)
    return ImageTexture.create_from_image(img)

func _make_brick_texture() -> Texture2D:
    var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
    for y in 256:
        for x in 256:
            var row := y / 32
            var offset := 64 if row % 2 == 0 else 0
            var mortar := y % 32 < 3 or (x + offset) % 128 < 4
            var n := _noise_value(x, y, 71) * 0.12
            var c := Color(0.72, 0.68, 0.60) if mortar else Color(0.58 + n, 0.28 + n * 0.5, 0.20)
            img.set_pixel(x, y, c)
    return ImageTexture.create_from_image(img)

func _make_facade_texture(base: Color, seed_value: int) -> Texture2D:
    var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
    for y in 256:
        for x in 256:
            var n := (_noise_value(x / 4, y / 4, seed_value) - 0.5) * 0.07
            var streak := -0.10 if _noise_value(x / 18, 3, seed_value) > 0.86 and y > 70 else 0.0
            var grime := -0.08 * clampf(float(y - 205) / 51.0, 0.0, 1.0)
            img.set_pixel(x, y, base.lightened(n + streak + grime))
    # Window grid: dark glass, some warm lit windows, white frames.
    for row in 6:
        for col in 5:
            var x0 := 18 + col * 48
            var y0 := 18 + row * 40
            var lit := _noise_value(col * 9 + seed_value, row * 13, seed_value) > 0.72
            for y in range(y0, y0 + 26):
                for x in range(x0, x0 + 30):
                    var frame := x < x0 + 3 or x > x0 + 26 or y < y0 + 3 or y > y0 + 22 or x == x0 + 15
                    var curtain := x < x0 + 9 or x > x0 + 20
                    var reflection := clampf(1.0 - absf(float(x - x0) - float(y - y0) * 0.7) / 18.0, 0.0, 1.0) * 0.28
                    var glass := Color(1.0, 0.72, 0.34) if lit else Color(0.10 + reflection, 0.20 + reflection, 0.30 + reflection)
                    if curtain and not lit:
                        glass = Color(0.72, 0.68, 0.60)
                    img.set_pixel(x, y, Color(0.92, 0.94, 0.95) if frame else glass)
    return ImageTexture.create_from_image(img)

func _height_value(x: int, y: int, seed_value: int) -> float:
    return _noise_value(x, y, seed_value) * 0.62 + _noise_value(x / 6, y / 6, seed_value + 9) * 0.38

func _make_normal_texture(seed_value: int, strength: float) -> Texture2D:
    var size := 128
    var img := Image.create(size, size, false, Image.FORMAT_RGB8)
    for y in size:
        for x in size:
            var dx := (_height_value((x + 1) % size, y, seed_value) - _height_value((x - 1 + size) % size, y, seed_value)) * strength
            var dy := (_height_value(x, (y + 1) % size, seed_value) - _height_value(x, (y - 1 + size) % size, seed_value)) * strength
            var normal := Vector3(-dx, -dy, 1.0).normalized()
            img.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
    return ImageTexture.create_from_image(img)

func _make_roughness_texture(seed_value: int, low: float, high: float) -> Texture2D:
    var size := 128
    var img := Image.create(size, size, false, Image.FORMAT_RGB8)
    for y in size:
        for x in size:
            var v := lerpf(low, high, _height_value(x, y, seed_value))
            img.set_pixel(x, y, Color(v, v, v))
    return ImageTexture.create_from_image(img)

func _make_facade_normal_texture() -> Texture2D:
    var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
    for y in 256:
        for x in 256:
            img.set_pixel(x, y, Color(0.5, 0.5, 1.0))
    for row in 6:
        for col in 5:
            var x0 := 18 + col * 48
            var y0 := 18 + row * 40
            for y in range(y0, y0 + 26):
                for x in range(x0, x0 + 30):
                    var edge := x < x0 + 4 or x > x0 + 25 or y < y0 + 4 or y > y0 + 21
                    img.set_pixel(x, y, Color(0.62, 0.62, 0.92) if edge else Color(0.5, 0.5, 0.82))
    return ImageTexture.create_from_image(img)

func mat(color: Color, roughness: float = 0.85, metallic: float = 0.0, emission: float = 0.0, tex: Texture2D = null, uv_scale: Vector3 = Vector3.ONE, normal_tex: Texture2D = null, rough_tex: Texture2D = null) -> StandardMaterial3D:
    var key := "%s|%.2f|%.2f|%.2f|%s|%s|%s|%s" % [str(color), roughness, metallic, emission, str(tex), str(uv_scale), str(normal_tex), str(rough_tex)]
    if _mat_cache.has(key):
        return _mat_cache[key]
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    m.metallic = metallic
    if tex != null:
        m.albedo_texture = tex
        m.set("texture_repeat", 1) # TextureRepeat enabled
        m.uv1_scale = uv_scale
    if normal_tex != null:
        m.normal_enabled = true
        m.normal_texture = normal_tex
        m.normal_scale = 0.85
    if rough_tex != null:
        m.roughness_texture = rough_tex
    if color.a < 0.999:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    if emission > 0.0:
        m.emission_enabled = true
        m.emission = Color(color.r, color.g, color.b)
        m.emission_energy_multiplier = emission
    _mat_cache[key] = m
    return m

# ---------------------------------------------------------------- primitives
func add_box(parent: Node, pos: Vector3, size: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, collision: bool = false, node_name: String = "Box") -> Node3D:
    var root: Node3D
    if collision:
        var body := StaticBody3D.new()
        body.name = node_name
        body.position = pos
        body.rotation = rot
        parent.add_child(body)
        root = body
        var cs := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        cs.shape = shape
        body.add_child(cs)
    else:
        root = Node3D.new()
        root.name = node_name
        root.position = pos
        root.rotation = rot
        parent.add_child(root)
    var mesh := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    bm.material = material
    mesh.mesh = bm
    root.add_child(mesh)
    return root

func add_cylinder(parent: Node, pos: Vector3, radius: float, height: float, material: Material, rot: Vector3 = Vector3.ZERO, segments: int = 14, top_radius: float = -1.0) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = radius if top_radius < 0.0 else top_radius
    cm.bottom_radius = radius
    cm.height = height
    cm.radial_segments = segments
    cm.material = material
    mesh.mesh = cm
    mesh.position = pos
    mesh.rotation = rot
    parent.add_child(mesh)
    return mesh

func add_sphere(parent: Node, pos: Vector3, radius: float, material: Material, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = radius
    sm.height = radius * 2.0
    sm.radial_segments = 20
    sm.rings = 12
    sm.material = material
    mesh.mesh = sm
    mesh.position = pos
    mesh.scale = scale_value
    parent.add_child(mesh)
    return mesh


func add_capsule(parent: Node, pos: Vector3, radius: float, height: float, material: Material, rot: Vector3 = Vector3.ZERO, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    mesh.radial_segments = 18
    mesh.rings = 10
    mi.mesh = mesh
    mi.material_override = material
    mi.position = pos
    mi.rotation = rot
    mi.scale = scale_value
    parent.add_child(mi)
    return mi

func add_label(parent: Node, text: String, pos: Vector3, font_size: int, color: Color, rot_y: float = 0.0, pixel_size: float = 0.012) -> Label3D:
    var label := Label3D.new()
    label.text = text
    label.font_size = font_size
    label.pixel_size = pixel_size
    label.modulate = color
    label.outline_size = 10
    label.outline_modulate = Color(0, 0, 0, 0.75)
    label.position = pos
    label.rotation.y = rot_y
    label.no_depth_test = false
    label.visibility_range_end = 185.0
    label.visibility_range_end_margin = 25.0
    parent.add_child(label)
    return label

func add_sign(parent: Node, text: String, pos: Vector3, width: float, bg: Color, fg: Color = Color.WHITE, rot_y: float = 0.0, height: float = 1.5) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.rotation.y = rot_y
    parent.add_child(pivot)
    add_box(pivot, Vector3.ZERO, Vector3(width, height, 0.22), mat(bg, 0.55, 0.05), Vector3.ZERO, false, "SignBoard")
    add_label(pivot, text, Vector3(0, 0, 0.16), 72, fg, 0.0, 0.011)
    return pivot


# Instanced architectural detail: thousands of windows, frames, balconies and
# cornices in a handful of draw calls, which is essential on Galaxy A07.
func add_mm_box(pos: Vector3, size: Vector3, material: Material, key: String, rot_y: float = 0.0) -> void:
    if not _mm_transforms.has(key):
        _mm_transforms[key] = []
        _mm_materials[key] = material
    var basis := Basis(Vector3.UP, rot_y).scaled(size)
    (_mm_transforms[key] as Array).append(Transform3D(basis, pos))

func _register_stream(node: Node3D, distance: float) -> void:
    _stream_nodes.append({"node": node, "pos": node.global_position, "distance": distance})

func _update_streaming(delta: float) -> void:
    _stream_timer -= delta
    if _stream_timer > 0.0:
        return
    _stream_timer = 0.45
    var actor := _actor_position()
    var bonus := 35.0 if quality_index >= 3 else (15.0 if quality_index == 2 else 0.0)
    for entry in _stream_nodes:
        var node := entry["node"] as Node3D
        if is_instance_valid(node):
            node.visible = actor.distance_to(entry["pos"]) < float(entry["distance"]) + bonus

func _finalize_multimeshes() -> void:
    for key in _mm_transforms.keys():
        var transforms: Array = _mm_transforms[key]
        if transforms.is_empty():
            continue
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = _mm_materials[key]
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.mesh = mesh
        mm.instance_count = transforms.size()
        for i in transforms.size():
            mm.set_instance_transform(i, transforms[i])
        var instance := MultiMeshInstance3D.new()
        instance.name = "Instanced_" + str(key)
        instance.multimesh = mm
        instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if str(key).contains("glass") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        add_child(instance)
    _mm_transforms.clear()
    _mm_materials.clear()

func add_wedge(parent: Node, pos: Vector3, size: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, node_name: String = "Wedge") -> MeshInstance3D:
    # Triangular prism: high edge at +Z, sloping down to -Z. Used for bonnets,
    # roofs and canopies so vehicles/buildings are not plain cubes.
    var x := size.x * 0.5
    var y := size.y * 0.5
    var z := size.z * 0.5
    var a := Vector3(-x, -y, -z)
    var b := Vector3(x, -y, -z)
    var c := Vector3(x, -y, z)
    var d := Vector3(-x, -y, z)
    var e := Vector3(-x, y, z)
    var f := Vector3(x, y, z)
    var tris := [a, b, c, a, c, d, d, c, f, d, f, e, a, d, e, a, e, b, b, e, f, b, f, c, a, e, d]
    # The last triangle is intentionally omitted by the loop below if invalid;
    # build explicit faces instead for correct normals.
    tris = [a, c, b, a, d, c, d, f, c, d, e, f, a, b, f, a, f, e, a, e, d, b, c, f]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for v in tris:
        st.set_uv(Vector2((v.x + x) / maxf(size.x, 0.001), (v.z + z) / maxf(size.z, 0.001)))
        st.add_vertex(v)
    st.generate_normals()
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = node_name
    mesh_instance.mesh = st.commit()
    mesh_instance.material_override = material
    mesh_instance.position = pos
    mesh_instance.rotation = rot
    parent.add_child(mesh_instance)
    return mesh_instance

func add_torus(parent: Node, pos: Vector3, inner_radius: float, outer_radius: float, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var mesh_instance := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = inner_radius
    torus.outer_radius = outer_radius
    torus.rings = 20
    torus.ring_segments = 8
    torus.material = material
    mesh_instance.mesh = torus
    mesh_instance.position = pos
    mesh_instance.rotation = rot
    parent.add_child(mesh_instance)
    return mesh_instance

# ---------------------------------------------------------------- environment
func _build_environment() -> void:
    world_env = WorldEnvironment.new()
    environment = Environment.new()
    sky_material = ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.18, 0.45, 0.85)
    sky_material.sky_horizon_color = Color(0.72, 0.84, 0.95)
    sky_material.ground_bottom_color = Color(0.16, 0.22, 0.16)
    sky_material.ground_horizon_color = Color(0.62, 0.72, 0.72)
    sky_material.sun_angle_max = 24.0
    sky_material.sun_curve = 0.08
    var sky := Sky.new()
    sky.sky_material = sky_material
    environment.background_mode = Environment.BG_SKY
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.62, 0.72, 0.86)
    environment.ambient_light_energy = 0.75
    environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    environment.tonemap_mode = Environment.TONE_MAPPER_ACES
    environment.glow_enabled = true
    environment.glow_intensity = 0.35
    environment.glow_strength = 0.75
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.72, 0.82, 0.92)
    environment.fog_density = 0.0022
    environment.adjustment_enabled = true
    environment.adjustment_brightness = 1.03
    environment.adjustment_contrast = 1.10
    environment.adjustment_saturation = 1.13
    world_env.environment = environment
    add_child(world_env)

    sun = DirectionalLight3D.new()
    sun.name = "Sun"
    sun.light_energy = 1.25
    sun.light_color = Color(1.0, 0.94, 0.84)
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_max_distance = 190.0
    sun.rotation_degrees = Vector3(-52, -35, 0)
    add_child(sun)

    camera = Camera3D.new()
    camera.name = "Camera3D"
    camera.fov = 62.0
    camera.near = 0.08
    camera.far = 520.0
    add_child(camera)

    # Rain follows the player/camera target.
    rain = CPUParticles3D.new()
    rain.name = "Rain"
    rain.amount = 900
    rain.lifetime = 0.75
    rain.local_coords = false
    rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    rain.emission_box_extents = Vector3(28, 1, 28)
    rain.direction = Vector3(0.12, -1, 0.05)
    rain.spread = 4.0
    rain.gravity = Vector3(0, -22, 0)
    rain.initial_velocity_min = 16.0
    rain.initial_velocity_max = 21.0
    var rain_mesh := BoxMesh.new()
    rain_mesh.size = Vector3(0.018, 0.55, 0.018)
    rain_mesh.material = mat(Color(0.65, 0.82, 1.0, 0.55), 0.2, 0.0, 0.25)
    rain.mesh = rain_mesh
    rain.emitting = false
    add_child(rain)

    # Soft low-poly clouds.
    var cloud_mat := mat(Color(1, 1, 1, 0.78), 1.0)
    for i in 16:
        var cloud := Node3D.new()
        cloud.position = Vector3(rng.randf_range(-190, 190), rng.randf_range(58, 86), rng.randf_range(-190, 190))
        add_child(cloud)
        for j in 4:
            add_sphere(cloud, Vector3(j * 5.0 - 7.5, rng.randf_range(-0.6, 0.8), rng.randf_range(-2.5, 2.5)), rng.randf_range(4.0, 7.0), cloud_mat, Vector3(1.5, 0.42, 1.0))
        clouds.append(cloud)

# ---------------------------------------------------------------- city
func _build_city() -> void:
    lamp_material = mat(Color(1.0, 0.82, 0.45), 0.35, 0.0, 0.35)
    headlight_material = mat(Color(1.0, 0.94, 0.72), 0.25, 0.1, 0.7)
    taillight_material = mat(Color(0.85, 0.08, 0.08), 0.3, 0.1, 0.8)
    water_material = mat(Color(0.08, 0.42, 0.68, 0.88), 0.14, 0.35, 0.08)
    _puddle_material = mat(Color(0.35, 0.55, 0.72, 0.20), 0.05, 0.65, 0.12)
    _wet_streak_material = mat(Color(1.0, 0.78, 0.42, 0.05), 0.08, 0.35, 0.55)

    # Ground and distant Lalmai-style green hills.
    add_box(self, Vector3(0, -0.35, 0), Vector3(300, 0.7, 300), mat(Color(0.42, 0.62, 0.38), 1.0, 0.0, 0.0, _grass_tex, Vector3(48, 48, 1)), Vector3.ZERO, true, "Ground")
    var hill_mat := mat(Color(0.18, 0.42, 0.24), 1.0)
    for i in 9:
        var x := -190.0 + i * 42.0
        add_sphere(self, Vector3(x, -8, -205 - (i % 3) * 18), 42.0, hill_mat, Vector3(1.25, 0.38, 0.65))
        add_sphere(self, Vector3(-205 - (i % 2) * 20, -9, -150 + i * 38), 38.0, hill_mat, Vector3(0.65, 0.34, 1.15))

    _build_roads()
    _build_blocks()
    _build_kandirpar()
    _build_dharmasagar()
    _build_tomchom_bridge()
    _build_street_furniture()
    _build_reference_landmarks()
    _build_distant_skyline()
    _finalize_multimeshes()

func _build_roads() -> void:
    var asphalt := mat(Color(0.72, 0.72, 0.74), 0.94, 0.0, 0.0, _asphalt_tex, Vector3(3, 42, 1), _asphalt_normal, _asphalt_rough)
    var asphalt_h := mat(Color(0.72, 0.72, 0.74), 0.94, 0.0, 0.0, _asphalt_tex, Vector3(42, 3, 1), _asphalt_normal, _asphalt_rough)
    var sidewalk := mat(Color(0.95, 0.95, 0.92), 0.95, 0.0, 0.0, _concrete_tex, Vector3(2, 42, 1), _concrete_normal)
    var sidewalk_h := mat(Color(0.95, 0.95, 0.92), 0.95, 0.0, 0.0, _concrete_tex, Vector3(42, 2, 1), _concrete_normal)
    var line_white := mat(Color(0.94, 0.95, 0.96), 0.65)
    var line_yellow := mat(Color(0.98, 0.76, 0.16), 0.65)
    _asphalt_materials = [asphalt, asphalt_h]

    for rp in ROAD_POS:
        var p := float(rp)
        # Vertical and horizontal roads.
        add_box(self, Vector3(p, 0.03, 0), Vector3(ROAD_W, 0.08, CITY_HALF * 2.0), asphalt, Vector3.ZERO, false, "RoadV")
        add_box(self, Vector3(0, 0.045, p), Vector3(CITY_HALF * 2.0, 0.08, ROAD_W), asphalt_h, Vector3.ZERO, false, "RoadH")
        # Sidewalks.
        add_box(self, Vector3(p - ROAD_W * 0.5 - 1.25, 0.10, 0), Vector3(2.5, 0.20, CITY_HALF * 2.0), sidewalk, Vector3.ZERO, false, "Sidewalk")
        add_box(self, Vector3(p + ROAD_W * 0.5 + 1.25, 0.10, 0), Vector3(2.5, 0.20, CITY_HALF * 2.0), sidewalk, Vector3.ZERO, false, "Sidewalk")
        add_box(self, Vector3(0, 0.115, p - ROAD_W * 0.5 - 1.25), Vector3(CITY_HALF * 2.0, 0.20, 2.5), sidewalk_h, Vector3.ZERO, false, "Sidewalk")
        add_box(self, Vector3(0, 0.115, p + ROAD_W * 0.5 + 1.25), Vector3(CITY_HALF * 2.0, 0.20, 2.5), sidewalk_h, Vector3.ZERO, false, "Sidewalk")
        # Centre dashes and edge lines.
        var d := -132.0
        while d < 132.0:
            add_box(self, Vector3(p, 0.105, d), Vector3(0.28, 0.025, 3.2), line_yellow)
            add_box(self, Vector3(d, 0.12, p), Vector3(3.2, 0.025, 0.28), line_yellow)
            d += 7.0
        add_box(self, Vector3(p - 5.7, 0.10, 0), Vector3(0.22, 0.025, CITY_HALF * 2.0), line_white)
        add_box(self, Vector3(p + 5.7, 0.10, 0), Vector3(0.22, 0.025, CITY_HALF * 2.0), line_white)
        add_box(self, Vector3(0, 0.115, p - 5.7), Vector3(CITY_HALF * 2.0, 0.025, 0.22), line_white)
        add_box(self, Vector3(0, 0.115, p + 5.7), Vector3(CITY_HALF * 2.0, 0.025, 0.22), line_white)

    # Reflective puddles: subtle in dry weather, mirror-like in rain.
    for i in 90:
        var vertical := i % 2 == 0
        var road := float(ROAD_POS[rng.randi_range(0, ROAD_POS.size() - 1)])
        var along := rng.randf_range(-128.0, 128.0)
        var lane := rng.randf_range(-4.4, 4.4)
        var puddle_pos := Vector3(road + lane, 0.145, along) if vertical else Vector3(along, 0.155, road + lane)
        var puddle := add_cylinder(self, puddle_pos, rng.randf_range(0.8, 1.9), 0.018, _puddle_material, Vector3.ZERO, 18)
        puddle.scale.z = rng.randf_range(0.45, 0.8)
        puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Drainage grates and manhole covers along the kerbs.
    for rp in ROAD_POS:
        var p := float(rp)
        var dd := -120.0
        while dd <= 120.0:
            add_box(self, Vector3(p - 5.95, 0.14, dd), Vector3(0.75, 0.035, 1.15), mat(Color(0.16, 0.17, 0.18), 0.55, 0.65))
            add_cylinder(self, Vector3(dd + 9.0, 0.145, p + 3.4), 0.48, 0.035, mat(Color(0.22, 0.23, 0.25), 0.5, 0.7), Vector3.ZERO, 18)
            dd += 30.0
    # Zebra crossings at every junction.
    for x in ROAD_POS:
        for z in ROAD_POS:
            for i in range(-2, 3):
                add_box(self, Vector3(float(x) + i * 2.2, 0.13, float(z) - 8.3), Vector3(1.25, 0.03, 3.4), line_white)
                add_box(self, Vector3(float(x) + i * 2.2, 0.13, float(z) + 8.3), Vector3(1.25, 0.03, 3.4), line_white)
                add_box(self, Vector3(float(x) - 8.3, 0.13, float(z) + i * 2.2), Vector3(3.4, 0.03, 1.25), line_white)
                add_box(self, Vector3(float(x) + 8.3, 0.13, float(z) + i * 2.2), Vector3(3.4, 0.03, 1.25), line_white)

func _build_blocks() -> void:
    var shop_names := ["CUMILLA STORE", "HOTEL NOOR", "MOBILE BAZAR", "FASHION HOUSE", "TEA STALL", "PHARMACY", "SWEETS", "ELECTRONICS", "BOOK HOUSE", "RESTAURANT"]
    var shop_colors := [Color(0.75, 0.16, 0.16), Color(0.08, 0.42, 0.62), Color(0.08, 0.55, 0.34), Color(0.92, 0.48, 0.10), Color(0.42, 0.22, 0.62)]
    for cx in BLOCK_CENTERS:
        for cz in BLOCK_CENTERS:
            var center := Vector3(float(cx), 0, float(cz))
            if center.distance_to(LAKE_CENTER) < 2.0 or center.distance_to(PLAZA_CENTER) < 2.0:
                continue
            if center.distance_to(Vector3(-22.5, 0, 67.5)) < 2.0 or center.distance_to(Vector3(-67.5, 0, -67.5)) < 2.0:
                continue # stadium / mosque-pond reference landmarks
            # Paved block base.
            add_box(self, center + Vector3(0, 0.06, 0), Vector3(31, 0.12, 31), mat(Color(0.88, 0.87, 0.82), 0.96, 0.0, 0.0, _concrete_tex, Vector3(8, 8, 1)), Vector3.ZERO, false, "BlockBase")
            var offsets := [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8)]
            var skip := rng.randi_range(0, 3)
            for i in offsets.size():
                if i == skip and rng.randf() < 0.55:
                    # Small courtyard / parking / trees instead of a fourth tower.
                    _add_tree(center + Vector3(offsets[i].x, 0, offsets[i].y), rng.randf_range(0.9, 1.25))
                    add_box(self, center + Vector3(offsets[i].x + 3.5, 0.35, offsets[i].y + 2.0), Vector3(3.2, 0.7, 1.4), mat(Color(0.45, 0.30, 0.18), 0.9))
                    continue
                var dist_center := center.length()
                var h := rng.randf_range(11.0, 24.0) + maxf(0.0, 15.0 - dist_center * 0.13)
                var w := rng.randf_range(11.0, 14.5)
                var d := rng.randf_range(11.0, 14.5)
                var pos := center + Vector3(offsets[i].x, 0, offsets[i].y)
                var sign_text: String = shop_names[rng.randi_range(0, shop_names.size() - 1)] if rng.randf() < 0.62 else ""
                _add_building(pos, w, d, h, sign_text, shop_colors[rng.randi_range(0, shop_colors.size() - 1)])

func face_balcony_allowed(col_i: int, floor_i: int) -> bool:
    return (col_i + floor_i) % 2 == 0

func _add_building(pos: Vector3, w: float, d: float, h: float, sign_text: String, sign_color: Color) -> void:
    building_count += 1
    var facade: StandardMaterial3D = _facade_materials[rng.randi_range(0, _facade_materials.size() - 1)].duplicate()
    facade.uv1_scale = Vector3(maxf(1.0, w / 15.0), maxf(1.0, h / 18.0), 1.0)
    add_box(self, pos + Vector3(0, h * 0.5, 0), Vector3(w, h, d), facade, Vector3.ZERO, true, "Building")
    var occluder := OccluderInstance3D.new()
    var box_occluder := BoxOccluder3D.new()
    box_occluder.size = Vector3(w, h, d)
    occluder.occluder = box_occluder
    occluder.position = pos + Vector3(0, h * 0.5, 0)
    add_child(occluder)
    # --- Photorealistic upgrade: physical architectural detail, instanced ---
    var frame_mat := mat(Color(0.90, 0.91, 0.90), 0.58, 0.08)
    var glass_mat := mat(Color(0.10, 0.24, 0.36), 0.08, 0.72, 0.10)
    var lit_glass_mat := mat(Color(1.0, 0.72, 0.36), 0.22, 0.15, 0.85)
    var concrete_mat := mat(Color(0.78, 0.78, 0.74), 0.88, 0.02, 0.0, _concrete_tex, Vector3(3, 1, 1), _concrete_normal)
    var dark_metal := mat(Color(0.16, 0.18, 0.20), 0.42, 0.72)
    var floors := clampi(int(h / 3.05), 3, 11)
    var cols := clampi(int(w / 2.65), 3, 8)
    var side_cols := clampi(int(d / 2.65), 3, 6)
    # Contact-shadow / ambient-occlusion skirt at the base.
    var ao := add_box(self, pos + Vector3(0, 0.17, 0), Vector3(w + 1.5, 0.035, d + 1.5), mat(Color(0, 0, 0, 0.26), 1.0), Vector3.ZERO, false, "BuildingAO")
    ao.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Podium and entrance steps.
    add_box(self, pos + Vector3(0, 0.42, 0), Vector3(w + 0.45, 0.84, d + 0.45), mat(Color(0.52, 0.50, 0.46), 0.9, 0.02, 0.0, _brick_tex, Vector3(5, 1, 1), _concrete_normal), Vector3.ZERO, false, "Podium")
    for step_i in 3:
        add_box(self, pos + Vector3(0, 0.14 + step_i * 0.16, d * 0.5 + 1.05 - step_i * 0.32), Vector3(3.6 - step_i * 0.5, 0.16, 0.62), concrete_mat)
    # Recessed entrance with canopy and columns.
    add_box(self, pos + Vector3(0, 1.65, d * 0.5 + 0.06), Vector3(2.5, 3.3, 0.16), mat(Color(0.06, 0.10, 0.14), 0.16, 0.45), Vector3.ZERO, false, "EntranceGlass")
    add_wedge(self, pos + Vector3(0, 3.55, d * 0.5 + 0.72), Vector3(4.4, 0.42, 1.65), concrete_mat, Vector3.ZERO, "EntranceCanopy")
    for sx in [-1.95, 1.95]:
        add_cylinder(self, pos + Vector3(sx, 1.75, d * 0.5 + 1.28), 0.14, 3.5, concrete_mat, Vector3.ZERO, 12)
    # Floor cornices wrapping the tower.
    for floor_i in range(1, floors + 1):
        var y := float(floor_i) * h / float(floors)
        add_mm_box(pos + Vector3(0, y, d * 0.5 + 0.10), Vector3(w + 0.28, 0.20, 0.24), concrete_mat, "cornice")
        add_mm_box(pos + Vector3(0, y, -d * 0.5 - 0.10), Vector3(w + 0.28, 0.20, 0.24), concrete_mat, "cornice")
        add_mm_box(pos + Vector3(w * 0.5 + 0.10, y, 0), Vector3(0.24, 0.20, d + 0.28), concrete_mat, "cornice")
        add_mm_box(pos + Vector3(-w * 0.5 - 0.10, y, 0), Vector3(0.24, 0.20, d + 0.28), concrete_mat, "cornice")
    # Physical windows, frames, balconies, railings and AC units.
    for floor_i in range(1, floors):
        var y := (float(floor_i) + 0.52) * h / float(floors)
        for col_i in cols:
            var x := -w * 0.5 + (float(col_i) + 0.5) * w / float(cols)
            for face in [1.0, -1.0]:
                var z: float = float(face) * (d * 0.5 + 0.055)
                add_mm_box(pos + Vector3(x, y, z), Vector3(1.34, 1.66, 0.10), frame_mat, "window_frame")
                var use_lit := rng.randf() < 0.16
                add_mm_box(pos + Vector3(x, y, z + float(face) * 0.035), Vector3(1.14, 1.46, 0.10), lit_glass_mat if use_lit else glass_mat, "window_glass_lit" if use_lit else "window_glass")
                add_mm_box(pos + Vector3(x, y, z + float(face) * 0.095), Vector3(0.07, 1.46, 0.045), frame_mat, "window_frame")
                add_mm_box(pos + Vector3(x, y - 0.92, z + float(face) * 0.10), Vector3(1.52, 0.13, 0.30), concrete_mat, "cornice")
            if face_balcony_allowed(col_i, floor_i):
                var bz := d * 0.5 + 0.52
                add_mm_box(pos + Vector3(x, y - 1.02, bz), Vector3(2.05, 0.16, 1.05), concrete_mat, "balcony")
                add_mm_box(pos + Vector3(x, y - 0.48, bz + 0.50), Vector3(2.05, 0.09, 0.07), dark_metal, "railing")
                add_mm_box(pos + Vector3(x, y - 0.78, bz + 0.50), Vector3(2.05, 0.06, 0.05), dark_metal, "railing")
                for rail_x in [-0.95, -0.48, 0.0, 0.48, 0.95]:
                    add_mm_box(pos + Vector3(x + rail_x, y - 0.72, bz + 0.50), Vector3(0.045, 0.62, 0.045), dark_metal, "railing")
                add_mm_box(pos + Vector3(x - 1.0, y - 0.72, bz), Vector3(0.05, 0.62, 1.0), dark_metal, "railing")
                add_mm_box(pos + Vector3(x + 1.0, y - 0.72, bz), Vector3(0.05, 0.62, 1.0), dark_metal, "railing")
            if rng.randf() < 0.20:
                add_mm_box(pos + Vector3(x + 0.92, y - 0.55, d * 0.5 + 0.28), Vector3(0.82, 0.62, 0.42), mat(Color(0.80, 0.82, 0.84), 0.5, 0.35), "ac_unit")
        for col_i in side_cols:
            var z := -d * 0.5 + (float(col_i) + 0.5) * d / float(side_cols)
            for face in [1.0, -1.0]:
                var x: float = float(face) * (w * 0.5 + 0.055)
                add_mm_box(pos + Vector3(x, y, z), Vector3(0.10, 1.66, 1.34), frame_mat, "window_frame")
                add_mm_box(pos + Vector3(x + float(face) * 0.035, y, z), Vector3(0.10, 1.46, 1.14), glass_mat, "window_glass")
    # Roof slab, parapet, water tank and AC boxes.
    add_box(self, pos + Vector3(0, h + 0.18, 0), Vector3(w + 0.5, 0.36, d + 0.5), mat(Color(0.32, 0.33, 0.34), 0.95), Vector3.ZERO, false, "Roof")
    add_cylinder(self, pos + Vector3(-w * 0.28, h + 1.05, -d * 0.25), 1.05, 1.5, mat(Color(0.08, 0.08, 0.09), 0.75), Vector3.ZERO, 14)
    for parapet in [Vector3(0, h + 0.72, d * 0.5), Vector3(0, h + 0.72, -d * 0.5)]:
        add_box(self, pos + parapet, Vector3(w + 0.4, 0.75, 0.28), concrete_mat)
    for parapet in [Vector3(w * 0.5, h + 0.72, 0), Vector3(-w * 0.5, h + 0.72, 0)]:
        add_box(self, pos + parapet, Vector3(0.28, 0.75, d + 0.4), concrete_mat)
    add_cylinder(self, pos + Vector3(w * 0.42, h * 0.5, d * 0.5 + 0.22), 0.09, h, mat(Color(0.55, 0.57, 0.60), 0.45, 0.65), Vector3.ZERO, 8)
    if rng.randf() < 0.5:
        for px in [-1.6, 1.6]:
            add_box(self, pos + Vector3(px, h + 1.25, -d * 0.18), Vector3(0.18, 1.8, 0.18), mat(Color(0.42, 0.30, 0.18), 0.9))
        add_box(self, pos + Vector3(0, h + 2.22, -d * 0.18), Vector3(4.2, 0.16, 2.6), mat(Color(0.50, 0.36, 0.20), 0.9), Vector3(deg_to_rad(-6), 0, 0))
    add_box(self, pos + Vector3(w * 0.27, h + 0.75, d * 0.22), Vector3(1.7, 0.8, 0.9), mat(Color(0.78, 0.80, 0.82), 0.55, 0.35))
    if rng.randf() < 0.45:
        add_cylinder(self, pos + Vector3(w * 0.34, h + 2.2, -d * 0.34), 0.05, 4.0, mat(Color(0.25, 0.27, 0.30), 0.45, 0.7), Vector3.ZERO, 6)
        add_sphere(self, pos + Vector3(w * 0.34, h + 4.25, -d * 0.34), 0.16, mat(Color(1, 0.12, 0.12), 0.3, 0.0, 1.6))
    # Ground-floor shopfront on the south face.
    if sign_text != "":
        add_box(self, pos + Vector3(0, 1.55, d * 0.5 + 0.10), Vector3(w * 0.78, 3.1, 0.18), mat(Color(0.35, 0.55, 0.68, 0.42), 0.08, 0.55), Vector3.ZERO, false, "ShopGlass")
        add_box(self, pos + Vector3(0, 3.35, d * 0.5 + 0.85), Vector3(w * 0.86, 0.16, 1.8), mat(sign_color, 0.8), Vector3(deg_to_rad(-10), 0, 0), false, "Awning")
        for mullion_i in range(-3, 4):
            add_mm_box(pos + Vector3(float(mullion_i) * w * 0.11, 1.55, d * 0.5 + 0.22), Vector3(0.09, 3.1, 0.08), dark_metal, "railing")
        add_box(self, pos + Vector3(0, 2.82, d * 0.5 + 0.24), Vector3(w * 0.74, 0.16, 0.06), mat(Color(1.0, 0.82, 0.48), 0.3, 0.0, 1.5), Vector3.ZERO, false, "ShopLight")
        # Simple lit interior: shelves, counter and colourful stock.
        add_box(self, pos + Vector3(0, 1.55, d * 0.5 - 1.35), Vector3(w * 0.72, 3.1, 0.18), mat(Color(0.92, 0.86, 0.72), 0.9), Vector3.ZERO, false, "ShopInteriorWall")
        add_box(self, pos + Vector3(0, 0.72, d * 0.5 - 0.55), Vector3(w * 0.62, 1.05, 0.65), mat(Color(0.42, 0.28, 0.16), 0.82), Vector3.ZERO, false, "ShopCounter")
        for shelf_i in 3:
            add_mm_box(pos + Vector3(0, 1.05 + shelf_i * 0.72, d * 0.5 - 1.12), Vector3(w * 0.66, 0.09, 0.42), mat(Color(0.55, 0.38, 0.22), 0.85), "shop_shelf")
            for goods_i in range(-4, 5):
                var goods_colors := [Color(0.88, 0.22, 0.20), Color(0.16, 0.62, 0.34), Color(0.96, 0.72, 0.16), Color(0.18, 0.44, 0.82), Color(0.62, 0.28, 0.72)]
                add_mm_box(pos + Vector3(float(goods_i) * w * 0.072, 1.32 + shelf_i * 0.72, d * 0.5 - 1.12), Vector3(0.34, 0.46, 0.30), mat(goods_colors[(goods_i + shelf_i + 9) % goods_colors.size()], 0.72), "shop_goods_%d" % ((goods_i + shelf_i + 9) % goods_colors.size()))
        add_sign(self, sign_text, pos + Vector3(0, 4.35, d * 0.5 + 0.28), minf(w * 0.9, 11.0), sign_color, Color.WHITE, 0.0, 1.15)

func _build_kandirpar() -> void:
    var c := PLAZA_CENTER
    add_box(self, c + Vector3(0, 0.08, 0), Vector3(31, 0.16, 31), mat(Color(0.90, 0.84, 0.74), 0.92, 0.0, 0.0, _concrete_tex, Vector3(9, 9, 1)), Vector3.ZERO, false, "KandirparPlaza")
    # Market hall at the back of the plaza.
    _add_building(c + Vector3(0, 0, -10.5), 24.0, 9.0, 13.0, "KANDIRPAR MARKET", Color(0.72, 0.14, 0.14))
    # Welcome arch facing the main road.
    var arch_mat := mat(Color(0.08, 0.42, 0.34), 0.55, 0.15)
    add_box(self, c + Vector3(-7, 3.2, 14.2), Vector3(0.8, 6.4, 0.8), arch_mat, Vector3.ZERO, true, "ArchPillar")
    add_box(self, c + Vector3(7, 3.2, 14.2), Vector3(0.8, 6.4, 0.8), arch_mat, Vector3.ZERO, true, "ArchPillar")
    add_box(self, c + Vector3(0, 6.7, 14.2), Vector3(15.5, 1.1, 0.9), arch_mat, Vector3.ZERO, false, "ArchTop")
    add_sign(self, "KANDIRPAR  •  CUMILLA CITY", c + Vector3(0, 6.7, 14.85), 14.5, Color(0.05, 0.30, 0.24), Color(1, 0.86, 0.35), 0.0, 1.05)
    # Monument / fountain centrepiece.
    add_cylinder(self, c + Vector3(0, 0.45, 2.0), 4.2, 0.9, mat(Color(0.78, 0.80, 0.82), 0.8), Vector3.ZERO, 24)
    add_cylinder(self, c + Vector3(0, 0.98, 2.0), 3.75, 0.18, water_material, Vector3.ZERO, 24)
    add_cylinder(self, c + Vector3(0, 2.4, 2.0), 0.45, 3.2, mat(Color(0.88, 0.90, 0.92), 0.45, 0.25), Vector3.ZERO, 12, 0.18)
    add_sphere(self, c + Vector3(0, 4.35, 2.0), 0.72, mat(Color(0.95, 0.72, 0.18), 0.28, 0.75, 0.35))
    # Market stalls with colourful canopies.
    var stall_colors := [Color(0.86, 0.22, 0.20), Color(0.10, 0.55, 0.42), Color(0.96, 0.62, 0.12), Color(0.18, 0.42, 0.78), Color(0.62, 0.24, 0.62)]
    var stall_names := ["FRUITS", "FUSKA", "TEA", "CLOTHES", "FLOWERS", "BOOKS", "SPICES", "MOBILE"]
    var idx := 0
    for row in [-3.5, 7.5]:
        for col in [-11.0, -6.5, 6.5, 11.0]:
            _add_stall(c + Vector3(col, 0, row), stall_colors[idx % stall_colors.size()], stall_names[idx % stall_names.size()])
            idx += 1
    # Bus stop and billboard.
    add_box(self, Vector3(8.8, 1.35, -16.0), Vector3(0.18, 2.7, 5.5), mat(Color(0.25, 0.28, 0.32), 0.5, 0.5), Vector3.ZERO, true, "BusStop")
    add_box(self, Vector3(10.0, 2.85, -16.0), Vector3(2.6, 0.18, 6.2), mat(Color(0.08, 0.45, 0.62), 0.65), Vector3.ZERO, false, "BusStopRoof")
    add_sign(self, "BUS STOP", Vector3(10.0, 2.25, -12.85), 3.4, Color(0.08, 0.32, 0.55), Color.WHITE, 0.0, 0.85)
    add_cylinder(self, Vector3(36.5, 4.0, -38.5), 0.28, 8.0, mat(Color(0.28, 0.30, 0.34), 0.45, 0.65), Vector3.ZERO, 10)
    add_sign(self, "CUMILLA CITY\nby XENO", Vector3(36.5, 9.2, -38.5), 11.0, Color(0.04, 0.10, 0.18), Color(1, 0.78, 0.25), deg_to_rad(-35), 3.2)

func _add_stall(pos: Vector3, color: Color, label_text: String) -> void:
    var wood := mat(Color(0.48, 0.32, 0.18), 0.9)
    add_box(self, pos + Vector3(0, 0.75, 0), Vector3(3.4, 1.5, 1.7), wood, Vector3.ZERO, true, "Stall")
    for sx in [-1.55, 1.55]:
        for sz in [-0.75, 0.75]:
            add_cylinder(self, pos + Vector3(sx, 1.65, sz), 0.055, 3.3, mat(Color(0.35, 0.24, 0.14), 0.85), Vector3.ZERO, 6)
    add_box(self, pos + Vector3(0, 3.35, 0), Vector3(4.0, 0.16, 2.5), mat(color, 0.88), Vector3(deg_to_rad(-7), 0, 0), false, "StallCanopy")
    add_sign(self, label_text, pos + Vector3(0, 2.55, 1.02), 3.2, color.darkened(0.18), Color.WHITE, 0.0, 0.72)
    # Crates / goods.
    for i in 5:
        var goods_color: Color = [Color(0.95, 0.55, 0.10), Color(0.85, 0.16, 0.16), Color(0.25, 0.72, 0.25), Color(0.98, 0.82, 0.20), Color(0.55, 0.25, 0.75)][i]
        add_sphere(self, pos + Vector3(-1.25 + i * 0.62, 1.72, 0.25), 0.27, mat(goods_color, 0.75))

func _build_dharmasagar() -> void:
    var c := LAKE_CENTER
    add_box(self, c + Vector3(0, 0.05, 0), Vector3(31, 0.10, 31), mat(Color(0.30, 0.58, 0.30), 1.0, 0.0, 0.0, _grass_tex, Vector3(9, 9, 1)), Vector3.ZERO, false, "LakePark")
    # Elliptical lake: flattened cylinders for rim + animated water.
    var rim := add_cylinder(self, c + Vector3(0, 0.18, 0), 1.0, 0.36, mat(Color(0.82, 0.78, 0.68), 0.92), Vector3.ZERO, 36)
    rim.scale = Vector3(15.5, 1.0, 12.5)
    var water := add_cylinder(self, c + Vector3(0, 0.34, 0), 1.0, 0.16, water_material, Vector3.ZERO, 36)
    water.scale = Vector3(14.6, 1.0, 11.6)
    water.name = "DharmasagarWater"
    # Lily pads and a small boat.
    for i in 14:
        var a := rng.randf() * TAU
        var r := rng.randf_range(0.25, 0.82)
        add_cylinder(self, c + Vector3(cos(a) * 13.5 * r, 0.47, sin(a) * 10.5 * r), rng.randf_range(0.35, 0.7), 0.05, mat(Color(0.16, 0.55, 0.24), 0.85), Vector3.ZERO, 10)
    var boat := Node3D.new()
    boat.position = c + Vector3(-4, 0.55, 2)
    boat.rotation.y = deg_to_rad(28)
    add_child(boat)
    add_box(boat, Vector3.ZERO, Vector3(1.5, 0.55, 4.6), mat(Color(0.10, 0.42, 0.62), 0.65), Vector3.ZERO, false, "Boat")
    add_box(boat, Vector3(0, 0.42, 0), Vector3(1.15, 0.28, 3.6), mat(Color(0.92, 0.88, 0.78), 0.8))
    add_cylinder(boat, Vector3(0.75, 0.75, 0.8), 0.045, 2.4, mat(Color(0.45, 0.30, 0.16), 0.9), Vector3(deg_to_rad(55), 0, deg_to_rad(20)), 6)
    # Promenade benches, trees, lamps and entrance sign.
    for i in 12:
        var a := float(i) / 12.0 * TAU
        var p := c + Vector3(cos(a) * 16.8, 0, sin(a) * 13.8)
        if i % 2 == 0:
            _add_tree(p, rng.randf_range(0.95, 1.3))
        else:
            _add_bench(p, -a)
        if i % 3 == 0:
            _add_lamp(c + Vector3(cos(a) * 15.9, 0, sin(a) * 12.9))
    add_sign(self, "DHARMASAGAR", c + Vector3(17.5, 3.4, -13.5), 10.5, Color(0.05, 0.34, 0.52), Color.WHITE, deg_to_rad(35), 1.5)
    add_cylinder(self, c + Vector3(14.8, 1.6, -11.2), 0.16, 3.2, mat(Color(0.30, 0.32, 0.36), 0.5, 0.6), Vector3.ZERO, 8)
    add_cylinder(self, c + Vector3(20.2, 1.6, -15.8), 0.16, 3.2, mat(Color(0.30, 0.32, 0.36), 0.5, 0.6), Vector3.ZERO, 8)
    _add_stall(c + Vector3(13.5, 0, 12.5), Color(0.08, 0.55, 0.42), "LAKE TEA")
    _add_stall(c + Vector3(-13.5, 0, -12.5), Color(0.92, 0.48, 0.10), "FUSKA")

func _add_bench(pos: Vector3, rot_y: float) -> void:
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.rotation.y = rot_y
    add_child(pivot)
    var wood := mat(Color(0.50, 0.33, 0.18), 0.9)
    add_box(pivot, Vector3(0, 0.55, 0), Vector3(2.2, 0.14, 0.62), wood, Vector3.ZERO, true, "Bench")
    add_box(pivot, Vector3(0, 1.02, -0.34), Vector3(2.2, 0.65, 0.12), wood, Vector3(deg_to_rad(-10), 0, 0))
    for sx in [-0.9, 0.9]:
        add_box(pivot, Vector3(sx, 0.27, 0), Vector3(0.14, 0.54, 0.55), mat(Color(0.22, 0.24, 0.28), 0.5, 0.6))

func _build_tomchom_bridge() -> void:
    # Canal running north-south at x=118, with small crossings on side roads.
    add_box(self, Vector3(118, 0.02, 0), Vector3(15, 0.10, 276), mat(Color(0.55, 0.50, 0.38), 0.95), Vector3.ZERO, false, "CanalBanks")
    add_box(self, Vector3(118, 0.12, 0), Vector3(11, 0.12, 276), water_material, Vector3.ZERO, false, "CanalWater")
    var deck_mat := mat(Color(0.70, 0.70, 0.72), 0.9, 0.0, 0.0, _asphalt_tex, Vector3(8, 3, 1))
    for rz in ROAD_POS:
        if absf(float(rz)) < 1.0:
            continue
        add_box(self, Vector3(118, 0.55, float(rz)), Vector3(22, 0.55, ROAD_W), deck_mat, Vector3.ZERO, true, "SmallBridge")
        add_box(self, Vector3(118, 1.15, float(rz) - 6.2), Vector3(22, 0.75, 0.28), mat(Color(0.82, 0.84, 0.86), 0.55, 0.35), Vector3.ZERO, true, "BridgeRail")
        add_box(self, Vector3(118, 1.15, float(rz) + 6.2), Vector3(22, 0.75, 0.28), mat(Color(0.82, 0.84, 0.86), 0.55, 0.35), Vector3.ZERO, true, "BridgeRail")
    # Main Tomchom Bridge: gentle ramps + raised deck + truss.
    var ramp_angle := atan2(1.25, 17.0)
    add_box(self, Vector3(100.5, 0.62, 0), Vector3(18.5, 0.55, ROAD_W), deck_mat, Vector3(0, 0, ramp_angle), true, "BridgeRampWest")
    add_box(self, Vector3(118, 1.32, 0), Vector3(19, 0.55, ROAD_W), deck_mat, Vector3.ZERO, true, "TomchomDeck")
    add_box(self, Vector3(135.5, 0.62, 0), Vector3(18.5, 0.55, ROAD_W), deck_mat, Vector3(0, 0, -ramp_angle), true, "BridgeRampEast")
    var steel := mat(Color(0.16, 0.48, 0.62), 0.38, 0.72)
    var steel_dark := mat(Color(0.10, 0.30, 0.42), 0.42, 0.72)
    for side in [-6.35, 6.35]:
        add_box(self, Vector3(118, 2.25, side), Vector3(20, 0.32, 0.32), steel, Vector3.ZERO, true, "BridgeRail")
        add_box(self, Vector3(118, 4.65, side), Vector3(20, 0.38, 0.38), steel, Vector3.ZERO, false, "BridgeTrussTop")
        for i in range(-4, 5):
            var x := 118.0 + i * 2.35
            add_box(self, Vector3(x, 3.45, side), Vector3(0.30, 2.7, 0.30), steel_dark)
            if i < 4:
                add_box(self, Vector3(x + 1.17, 3.45, side), Vector3(3.35, 0.24, 0.24), steel, Vector3(0, 0, deg_to_rad(52 if i % 2 == 0 else -52)))
    for x in [109.0, 127.0]:
        add_box(self, Vector3(x, 5.15, 0), Vector3(0.45, 0.45, 13.4), steel)
    add_sign(self, "TOMCHOM BRIDGE", Vector3(109, 6.35, 0), 12.5, Color(0.05, 0.28, 0.42), Color(1, 0.86, 0.35), deg_to_rad(-90), 1.45)
    _add_lamp(Vector3(109, 1.55, -7.2))
    _add_lamp(Vector3(127, 1.55, 7.2))

func _build_street_furniture() -> void:
    # Street lamps and roadside trees, kept sparse enough for Galaxy A07.
    for rp in ROAD_POS:
        var p := float(rp)
        var d := -112.5
        var flip := 1.0
        while d <= 112.5:
            if not _near_intersection(d):
                _add_lamp(Vector3(p + flip * 7.6, 0, d))
                _add_lamp(Vector3(d, 0, p - flip * 7.6))
            if int(absf(d)) % 45 == 22 and not _near_intersection(d):
                _add_tree(Vector3(p - flip * 8.6, 0, d + 6.0), rng.randf_range(0.85, 1.2))
            flip = -flip
            d += 22.5
    # Traffic-light poles at the central Kandirpar junction (visual Phase 1).
    for corner in [Vector3(-8, 0, -8), Vector3(8, 0, -8), Vector3(-8, 0, 8), Vector3(8, 0, 8)]:
        add_cylinder(self, corner + Vector3(0, 2.4, 0), 0.11, 4.8, mat(Color(0.20, 0.22, 0.25), 0.45, 0.65), Vector3.ZERO, 8)
        add_box(self, corner + Vector3(0, 5.05, 0), Vector3(0.55, 1.35, 0.45), mat(Color(0.08, 0.09, 0.10), 0.55), Vector3.ZERO, false, "TrafficLight")
        add_sphere(self, corner + Vector3(0, 5.45, 0.28), 0.16, mat(Color(1, 0.12, 0.10), 0.3, 0.0, 1.4))
        add_sphere(self, corner + Vector3(0, 5.05, 0.28), 0.16, mat(Color(1, 0.72, 0.12), 0.3, 0.0, 0.35))
        add_sphere(self, corner + Vector3(0, 4.65, 0.28), 0.16, mat(Color(0.12, 0.95, 0.30), 0.3, 0.0, 1.4))

func _near_intersection(v: float) -> bool:
    for rp in ROAD_POS:
        if absf(v - float(rp)) < 10.0:
            return true
    return false

func _add_lamp(pos: Vector3) -> void:
    lamp_count += 1
    var pivot := Node3D.new()
    pivot.position = pos
    add_child(pivot)
    var pole := mat(Color(0.24, 0.27, 0.31), 0.42, 0.68)
    add_cylinder(pivot, Vector3(0, 2.7, 0), 0.09, 5.4, pole, Vector3.ZERO, 8)
    add_box(pivot, Vector3(0.75, 5.35, 0), Vector3(1.6, 0.12, 0.12), pole)
    add_box(pivot, Vector3(1.45, 5.28, 0), Vector3(0.72, 0.16, 0.34), lamp_material, Vector3.ZERO, false, "LampHead")
    var streak := add_box(pivot, Vector3(1.45, 0.16, 0), Vector3(0.85, 0.018, 5.8), _wet_streak_material, Vector3.ZERO, false, "WetLightStreak")
    streak.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var cone := add_cylinder(pivot, Vector3(1.45, 2.65, 0), 1.65, 5.1, mat(Color(1.0, 0.82, 0.48, 0.045), 1.0, 0.0, 0.35), Vector3.ZERO, 16, 0.28)
    cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    cone.visibility_range_end = 145.0
    _register_stream(pivot, 175.0)

func _add_tree(pos: Vector3, scale_value: float = 1.0) -> void:
    tree_count += 1
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.scale = Vector3.ONE * scale_value
    pivot.rotation.y = rng.randf() * TAU
    add_child(pivot)
    add_cylinder(pivot, Vector3(0, 1.45, 0), 0.24, 2.9, mat(Color(0.36, 0.24, 0.14), 0.95), Vector3.ZERO, 8, 0.16)
    var greens := [Color(0.14, 0.46, 0.20), Color(0.18, 0.55, 0.22), Color(0.10, 0.40, 0.18)]
    var leaf := mat(greens[rng.randi_range(0, greens.size() - 1)], 0.95)
    add_sphere(pivot, Vector3(0, 4.15, 0), 1.85, leaf, Vector3(1.0, 1.12, 1.0))
    add_sphere(pivot, Vector3(-1.05, 3.45, 0.35), 1.25, leaf)
    add_sphere(pivot, Vector3(1.05, 3.55, -0.30), 1.30, leaf)
    add_sphere(pivot, Vector3(0.15, 5.15, 0.1), 1.15, leaf)
    for branch_i in range(-2, 3):
        add_cylinder(pivot, Vector3(float(branch_i) * 0.42, 3.05, float(branch_i % 2) * 0.28), 0.075, 1.65, mat(Color(0.32, 0.21, 0.12), 0.95), Vector3(deg_to_rad(float(branch_i) * 7.0), 0, deg_to_rad(float(branch_i) * 24.0)), 6, 0.035)
        add_sphere(pivot, Vector3(float(branch_i) * 0.72, 4.35 + absf(float(branch_i)) * 0.12, float(branch_i % 2) * 0.55 - 0.25), 0.72, leaf)
    for child in pivot.get_children():
        if child is GeometryInstance3D:
            (child as GeometryInstance3D).visibility_range_end = 165.0
            (child as GeometryInstance3D).visibility_range_end_margin = 30.0
    _register_stream(pivot, 180.0)

func _build_distant_skyline() -> void:
    # Cheap silhouette towers outside the playable city for depth.
    for i in 42:
        var a := float(i) / 42.0 * TAU
        var r := rng.randf_range(168.0, 205.0)
        var h := rng.randf_range(18.0, 52.0)
        var pos := Vector3(cos(a) * r, h * 0.5, sin(a) * r)
        var facade: StandardMaterial3D = _facade_materials[i % _facade_materials.size()]
        var tower := add_box(self, pos, Vector3(rng.randf_range(14, 24), h, rng.randf_range(14, 24)), facade, Vector3(0, -a, 0), false, "Skyline")
        tower.get_child(0).visibility_range_begin = 95.0
        tower.get_child(0).visibility_range_end = 460.0


# ------------------------------------------------------- photo references
func add_wire(a: Vector3, b: Vector3, sag: float = 0.55) -> void:
    var segments := 7
    var prev := a
    for i in range(1, segments + 1):
        var t := float(i) / float(segments)
        var point := a.lerp(b, t)
        point.y -= sin(t * PI) * sag
        var dir := point - prev
        var length := dir.length()
        if length > 0.01:
            var wire := add_cylinder(self, (prev + point) * 0.5, 0.022, length, mat(Color(0.05, 0.05, 0.06), 0.65, 0.25), Vector3.ZERO, 5)
            wire.quaternion = Quaternion(Vector3.UP, dir.normalized())
            wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            wire.visibility_range_end = 150.0
        prev = point

func _add_utility_pole(pos: Vector3, rot_y: float = 0.0) -> Vector3:
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.rotation.y = rot_y
    add_child(pivot)
    add_cylinder(pivot, Vector3(0, 4.6, 0), 0.14, 9.2, mat(Color(0.32, 0.30, 0.28), 0.9), Vector3.ZERO, 8)
    add_box(pivot, Vector3(0, 8.55, 0), Vector3(2.6, 0.16, 0.16), mat(Color(0.25, 0.23, 0.21), 0.85))
    add_box(pivot, Vector3(0, 7.85, 0), Vector3(2.0, 0.14, 0.14), mat(Color(0.25, 0.23, 0.21), 0.85))
    add_box(pivot, Vector3(0.55, 6.9, 0), Vector3(0.85, 1.05, 0.65), mat(Color(0.36, 0.40, 0.42), 0.55, 0.55)) # transformer
    _register_stream(pivot, 170.0)
    return pos + Vector3(0, 8.55, 0)

func _add_palm_tree(pos: Vector3, scale_value: float = 1.0) -> void:
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.scale = Vector3.ONE * scale_value
    pivot.rotation.y = rng.randf() * TAU
    add_child(pivot)
    var trunk_mat := mat(Color(0.42, 0.34, 0.24), 0.95)
    var prev := Vector3.ZERO
    for i in range(1, 6):
        var point := Vector3(float(i) * 0.16, float(i) * 1.05, 0)
        var seg := add_cylinder(pivot, (prev + point) * 0.5, 0.17 - float(i) * 0.012, (point - prev).length() + 0.08, trunk_mat, Vector3.ZERO, 8)
        seg.quaternion = Quaternion(Vector3.UP, (point - prev).normalized())
        prev = point
    var leaf_mat := mat(Color(0.13, 0.48, 0.20), 0.95)
    for i in 11:
        var a := float(i) / 11.0 * TAU
        var frond := add_box(pivot, prev + Vector3(cos(a) * 1.45, 0.55 - absf(sin(a)) * 0.22, sin(a) * 1.45), Vector3(3.1, 0.07, 0.42), leaf_mat, Vector3(deg_to_rad(-16), -a, deg_to_rad(7)))
        frond.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for i in 5:
        add_sphere(pivot, prev + Vector3(rng.randf_range(-0.3, 0.3), -0.18, rng.randf_range(-0.3, 0.3)), 0.17, mat(Color(0.35, 0.48, 0.18), 0.85))
    _register_stream(pivot, 175.0)

func _add_tin_house(pos: Vector3, rot_y: float, wall_color: Color, roof_color: Color) -> void:
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.rotation.y = rot_y
    add_child(pivot)
    add_box(pivot, Vector3(0, 1.55, 0), Vector3(6.4, 3.1, 5.2), mat(wall_color, 0.92, 0.0, 0.0, _brick_tex, Vector3(3, 1.4, 1), _concrete_normal), Vector3.ZERO, true, "TinHouse")
    add_wedge(pivot, Vector3(-1.65, 3.75, 0), Vector3(3.6, 1.35, 5.8), mat(roof_color, 0.48, 0.55), Vector3(0, 0, deg_to_rad(90)), "TinRoof")
    add_wedge(pivot, Vector3(1.65, 3.75, 0), Vector3(3.6, 1.35, 5.8), mat(roof_color.darkened(0.10), 0.48, 0.55), Vector3(0, 0, deg_to_rad(-90)), "TinRoof")
    add_box(pivot, Vector3(-1.55, 1.45, 2.64), Vector3(1.05, 2.25, 0.10), mat(Color(0.16, 0.28, 0.36), 0.35, 0.35))
    add_box(pivot, Vector3(1.45, 1.75, 2.64), Vector3(1.25, 1.25, 0.10), mat(Color(0.10, 0.22, 0.32), 0.12, 0.55))
    add_box(pivot, Vector3(0, 0.28, 3.05), Vector3(4.8, 0.22, 0.95), mat(Color(0.72, 0.70, 0.64), 0.95, 0.0, 0.0, _concrete_tex, Vector3(3, 1, 1), _concrete_normal))

func _build_reference_landmarks() -> void:
    # Kandirpar reference: red Raymond-style storefront, green glass tower,
    # weathered pink building, posters and tangled overhead wires.
    var c := PLAZA_CENTER
    add_box(self, c + Vector3(7.2, 4.65, -5.15), Vector3(13.5, 2.15, 0.42), mat(Color(0.82, 0.05, 0.08), 0.42, 0.18, 0.22), Vector3.ZERO, false, "RaymondSignBoard")
    add_label(self, "Raymond", c + Vector3(7.2, 4.68, -4.88), 96, Color.WHITE, 0.0, 0.020)
    add_box(self, c + Vector3(7.2, 1.85, -5.05), Vector3(12.6, 3.35, 0.30), mat(Color(0.28, 0.48, 0.58, 0.48), 0.08, 0.65), Vector3.ZERO, false, "RaymondGlass")
    var green_tower := add_box(self, Vector3(52.5, 13.5, -30.0), Vector3(13.0, 27.0, 16.0), mat(Color(0.10, 0.48, 0.42), 0.10, 0.72, 0.08), Vector3.ZERO, true, "GreenGlassTower")
    green_tower.get_child(1).visibility_range_end = 320.0
    for floor_i in range(1, 9):
        add_mm_box(Vector3(52.5, float(floor_i) * 3.0, -21.92), Vector3(13.25, 0.16, 0.14), mat(Color(0.72, 0.86, 0.84), 0.35, 0.55), "cornice")
    _add_building(Vector3(9.0, 0, -34.0), 12.0, 11.0, 17.0, "", Color(0.82, 0.58, 0.58))
    var poster_colors := [Color(0.92, 0.88, 0.78), Color(0.88, 0.28, 0.24), Color(0.18, 0.48, 0.82), Color(0.96, 0.76, 0.22), Color(0.24, 0.68, 0.38)]
    for i in 34:
        var px := c.x + rng.randf_range(-13.5, 13.5)
        var py := rng.randf_range(1.1, 4.4)
        add_mm_box(Vector3(px, py, c.z - 4.72), Vector3(rng.randf_range(0.55, 1.05), rng.randf_range(0.75, 1.35), 0.035), mat(poster_colors[i % poster_colors.size()], 0.92), "poster_%d" % (i % poster_colors.size()))
    # Utility poles and dense wires like the street references.
    var pole_tops: Array = []
    for x in range(-90, 91, 30):
        pole_tops.append(_add_utility_pole(Vector3(float(x), 0, -8.4)))
    for i in range(pole_tops.size() - 1):
        for offset in [-1.15, -0.55, 0.0, 0.55, 1.15]:
            add_wire(pole_tops[i] + Vector3(offset, -0.15 - absf(offset) * 0.25, 0), pole_tops[i + 1] + Vector3(offset, -0.15 - absf(offset) * 0.25, 0), 0.75)
    var pole_tops_z: Array = []
    for z in range(-90, 91, 30):
        pole_tops_z.append(_add_utility_pole(Vector3(8.4, 0, float(z)), deg_to_rad(90)))
    for i in range(pole_tops_z.size() - 1):
        for offset in [-1.0, 0.0, 1.0]:
            add_wire(pole_tops_z[i] + Vector3(0, -0.2, offset), pole_tops_z[i + 1] + Vector3(0, -0.2, offset), 0.7)
    # Old low-rise shop row with shutters and clothes racks.
    for i in 5:
        var shop_pos := Vector3(-34.0 + i * 8.2, 0, -38.8)
        add_box(self, shop_pos + Vector3(0, 2.6, 0), Vector3(7.6, 5.2, 6.5), mat([Color(0.82, 0.72, 0.58), Color(0.86, 0.58, 0.62), Color(0.76, 0.78, 0.72), Color(0.88, 0.80, 0.66), Color(0.70, 0.76, 0.80)][i], 0.92, 0.0, 0.0, _brick_tex, Vector3(4, 2, 1), _concrete_normal), Vector3.ZERO, true, "OldShop")
        add_box(self, shop_pos + Vector3(0, 1.55, 3.32), Vector3(5.8, 3.1, 0.14), mat(Color(0.42, 0.46, 0.50), 0.45, 0.65), Vector3.ZERO, false, "Shutter")
        for slat in 7:
            add_mm_box(shop_pos + Vector3(0, 0.45 + slat * 0.42, 3.42), Vector3(5.8, 0.07, 0.045), mat(Color(0.24, 0.27, 0.30), 0.5, 0.6), "railing")
        add_sign(self, ["OLD MARKET", "CLOTH HOUSE", "TEA & SNACKS", "BOOKS", "PHARMACY"][i], shop_pos + Vector3(0, 4.35, 3.42), 6.4, poster_colors[i], Color.WHITE, 0.0, 0.95)
        for cloth_i in range(-2, 3):
            add_mm_box(shop_pos + Vector3(float(cloth_i) * 1.05, 1.55, 4.05), Vector3(0.72, 1.55, 0.08), mat(poster_colors[(cloth_i + i + 5) % poster_colors.size()], 0.9), "poster_%d" % ((cloth_i + i + 5) % poster_colors.size()))
    _build_stadium()
    _build_mosque_pond()
    _build_tomsom_reference()

func _build_stadium() -> void:
    var c := Vector3(-22.5, 0, 67.5)
    add_box(self, c + Vector3(0, 0.07, 0), Vector3(32, 0.14, 32), mat(Color(0.24, 0.52, 0.24), 1.0, 0.0, 0.0, _grass_tex, Vector3(10, 10, 1)), Vector3.ZERO, false, "StadiumGround")
    var field := add_cylinder(self, c + Vector3(0, 0.22, 0), 1.0, 0.22, mat(Color(0.30, 0.62, 0.24), 0.96, 0.0, 0.0, _grass_tex, Vector3(12, 12, 1)), Vector3.ZERO, 40)
    field.scale = Vector3(14.5, 1.0, 10.5)
    var pitch := add_box(self, c + Vector3(0, 0.38, 0), Vector3(4.2, 0.10, 7.5), mat(Color(0.78, 0.68, 0.48), 0.95), Vector3.ZERO, false, "CricketPitch")
    pitch.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Oval stands made from instanced segments.
    for i in 44:
        var a := float(i) / 44.0 * TAU
        var pos := c + Vector3(cos(a) * 16.2, 1.55, sin(a) * 12.4)
        add_mm_box(pos, Vector3(2.55, 3.1, 1.15), mat(Color(0.82, 0.83, 0.82) if i % 2 == 0 else Color(0.28, 0.34, 0.42), 0.82), "stadium_stand_light" if i % 2 == 0 else "stadium_stand_dark", -a)
        add_mm_box(c + Vector3(cos(a) * 15.35, 0.72, sin(a) * 11.65), Vector3(2.35, 1.15, 0.85), mat(Color(0.72, 0.22, 0.20) if i % 3 == 0 else Color(0.90, 0.90, 0.88), 0.85), "stadium_wall_red" if i % 3 == 0 else "stadium_wall_white", -a)
    for corner in [Vector3(-15, 0, -11), Vector3(15, 0, -11), Vector3(-15, 0, 11), Vector3(15, 0, 11)]:
        add_cylinder(self, c + corner + Vector3(0, 6.5, 0), 0.16, 13.0, mat(Color(0.30, 0.33, 0.36), 0.45, 0.65), Vector3.ZERO, 8)
        add_box(self, c + corner + Vector3(0, 13.35, 0), Vector3(2.6, 1.15, 0.35), mat(Color(0.12, 0.14, 0.16), 0.5, 0.4))
        for lamp_i in range(-2, 3):
            add_sphere(self, c + corner + Vector3(float(lamp_i) * 0.48, 13.35, 0.24), 0.16, lamp_material)
    add_sign(self, "CUMILLA STADIUM", c + Vector3(0, 5.2, -14.2), 12.0, Color(0.06, 0.34, 0.28), Color.WHITE, 0.0, 1.35)
    for i in 10:
        var a := float(i) / 10.0 * TAU
        _add_tree(c + Vector3(cos(a) * 19.0, 0, sin(a) * 15.0), rng.randf_range(0.95, 1.3))

func _build_mosque_pond() -> void:
    var c := Vector3(-67.5, 0, -67.5)
    add_box(self, c + Vector3(0, 0.06, 0), Vector3(32, 0.12, 32), mat(Color(0.34, 0.56, 0.30), 1.0, 0.0, 0.0, _grass_tex, Vector3(9, 9, 1)), Vector3.ZERO, false, "PondGround")
    add_box(self, c + Vector3(0, 0.18, -1.5), Vector3(19.5, 0.36, 14.5), mat(Color(0.78, 0.74, 0.64), 0.92, 0.0, 0.0, _concrete_tex, Vector3(7, 5, 1), _concrete_normal), Vector3.ZERO, false, "PondRim")
    add_box(self, c + Vector3(0, 0.40, -1.5), Vector3(18.0, 0.16, 13.0), water_material, Vector3.ZERO, false, "RectangularPond")
    # White mosque with dome and minaret, based on the aerial reference.
    var mosque_pos := c + Vector3(-2.5, 0, 10.8)
    add_box(self, mosque_pos + Vector3(0, 2.4, 0), Vector3(13.5, 4.8, 7.5), mat(Color(0.92, 0.92, 0.88), 0.82, 0.02, 0.0, _concrete_tex, Vector3(5, 2, 1), _concrete_normal), Vector3.ZERO, true, "Mosque")
    add_sphere(self, mosque_pos + Vector3(0, 5.55, 0), 2.65, mat(Color(0.18, 0.55, 0.42), 0.38, 0.35), Vector3(1.0, 0.72, 1.0))
    add_cylinder(self, mosque_pos + Vector3(0, 7.65, 0), 0.07, 1.25, mat(Color(0.92, 0.72, 0.22), 0.28, 0.8, 0.35), Vector3.ZERO, 8)
    for wx in range(-4, 5, 2):
        add_box(self, mosque_pos + Vector3(float(wx), 2.55, -3.82), Vector3(1.05, 2.35, 0.12), mat(Color(0.10, 0.34, 0.38), 0.14, 0.45))
    var minaret_pos := mosque_pos + Vector3(-8.2, 0, -1.5)
    add_cylinder(self, minaret_pos + Vector3(0, 6.5, 0), 0.85, 13.0, mat(Color(0.94, 0.93, 0.89), 0.8), Vector3.ZERO, 16, 0.62)
    add_cylinder(self, minaret_pos + Vector3(0, 10.6, 0), 1.25, 0.55, mat(Color(0.18, 0.55, 0.42), 0.5, 0.2), Vector3.ZERO, 16)
    add_sphere(self, minaret_pos + Vector3(0, 13.65, 0), 0.92, mat(Color(0.18, 0.55, 0.42), 0.38, 0.35), Vector3(1, 0.85, 1))
    # Dense tin-roof homes and palms around the pond.
    var wall_colors := [Color(0.88, 0.82, 0.72), Color(0.72, 0.82, 0.84), Color(0.90, 0.72, 0.62), Color(0.80, 0.86, 0.76)]
    var roof_colors := [Color(0.62, 0.68, 0.72), Color(0.72, 0.28, 0.22), Color(0.18, 0.55, 0.48), Color(0.42, 0.52, 0.62)]
    var house_positions := [Vector3(-12.5, 0, -12.5), Vector3(-4.5, 0, -13.2), Vector3(4.5, 0, -13.2), Vector3(12.5, 0, -12.5), Vector3(-13.2, 0, -3.5), Vector3(13.2, 0, -3.5), Vector3(12.8, 0, 6.5), Vector3(5.5, 0, 13.2)]
    for i in house_positions.size():
        _add_tin_house(c + house_positions[i], rng.randf_range(-0.18, 0.18), wall_colors[i % wall_colors.size()], roof_colors[i % roof_colors.size()])
    for i in 14:
        var a := float(i) / 14.0 * TAU
        _add_palm_tree(c + Vector3(cos(a) * 13.8, 0, -1.5 + sin(a) * 10.8), rng.randf_range(0.85, 1.2))

func _build_tomsom_reference() -> void:
    # Reference: bilingual bridge sign, canal railing, dense colourful CNG
    # queue, billboards and a tall red/white tower behind the bridge.
    add_cylinder(self, Vector3(101.5, 2.6, -8.6), 0.14, 5.2, mat(Color(0.28, 0.30, 0.33), 0.45, 0.65), Vector3.ZERO, 8)
    add_sign(self, "টমছমব্রীজ\nTOMSOM BRIDGE", Vector3(101.5, 6.15, -8.6), 6.8, Color(0.94, 0.94, 0.92), Color(0.05, 0.08, 0.12), deg_to_rad(-90), 2.25)
    _add_building(Vector3(126.0, 0, -34.0), 13.0, 13.0, 38.0, "", Color(0.78, 0.30, 0.26))
    add_box(self, Vector3(126.0, 19.0, -27.35), Vector3(4.2, 38.0, 0.28), mat(Color(0.78, 0.24, 0.20), 0.72), Vector3.ZERO, false, "RedTowerStripe")
    for i in 7:
        var bx := 96.0 + i * 4.6
        add_box(self, Vector3(bx, 3.4, 8.9), Vector3(3.6, 2.3, 0.22), mat([Color(0.88, 0.30, 0.42), Color(0.16, 0.55, 0.78), Color(0.96, 0.72, 0.18), Color(0.24, 0.68, 0.38)][i % 4], 0.72), Vector3.ZERO, false, "Billboard")
        add_cylinder(self, Vector3(bx, 1.35, 8.9), 0.09, 2.7, mat(Color(0.28, 0.30, 0.33), 0.45, 0.65), Vector3.ZERO, 6)

# ---------------------------------------------------------------- characters
func _make_character(shirt: Color, pants: Color, skin: Color, hair_color: Color, female: bool = false, style: String = "casual") -> Dictionary:
    var root := Node3D.new()
    var parts := {"root": root}
    var shirt_mat := mat(shirt, 0.82)
    var pants_mat := mat(pants, 0.88)
    var skin_mat := mat(skin, 0.68)
    var hair_mat := mat(hair_color, 0.92)
    var shoe_mat := mat(Color(0.10, 0.10, 0.12), 0.62)

    # Sculpted torso: chest, tapered waist and pelvis (not a box).
    add_capsule(root, Vector3(0, 1.24, 0), 0.30, 0.86, shirt_mat, Vector3.ZERO, Vector3(1.02, 1.0, 0.62))
    add_sphere(root, Vector3(-0.16, 1.38, -0.10), 0.19, shirt_mat, Vector3(1.0, 0.82, 0.72))
    add_sphere(root, Vector3(0.16, 1.38, -0.10), 0.19, shirt_mat, Vector3(1.0, 0.82, 0.72))
    add_cylinder(root, Vector3(0, 0.94, 0), 0.255, 0.34, shirt_mat, Vector3.ZERO, 18, 0.285).scale.z = 0.68
    add_sphere(root, Vector3(0, 0.80, 0), 0.28, pants_mat, Vector3(1.05, 0.72, 0.72))
    add_sphere(root, Vector3(-0.30, 1.47, 0), 0.16, shirt_mat, Vector3(0.9, 0.85, 0.9))
    add_sphere(root, Vector3(0.30, 1.47, 0), 0.16, shirt_mat, Vector3(0.9, 0.85, 0.9))
    add_box(root, Vector3(0, 1.22, -0.185), Vector3(0.40, 0.62, 0.035), mat(shirt.lightened(0.18), 0.82))
    add_box(root, Vector3(0, 0.82, 0), Vector3(0.60, 0.13, 0.36), mat(Color(0.12, 0.10, 0.09), 0.75))
    if style == "casual":
        add_capsule(root, Vector3(0, 1.20, 0.29), 0.24, 0.66, mat(Color(0.14, 0.20, 0.28), 0.88), Vector3.ZERO, Vector3(0.95, 1.0, 0.52))
        add_capsule(root, Vector3(0, 1.18, 0.40), 0.17, 0.46, mat(Color(0.96, 0.62, 0.12), 0.8), Vector3.ZERO, Vector3(0.95, 1.0, 0.28))
    add_box(root, Vector3(0, 1.20, -0.205), Vector3(0.045, 0.68, 0.025), mat(Color(0.08, 0.08, 0.10), 0.55, 0.35)) # zipper
    add_box(root, Vector3(-0.17, 1.02, -0.205), Vector3(0.18, 0.16, 0.025), mat(shirt.darkened(0.16), 0.85))
    add_box(root, Vector3(0.17, 1.02, -0.205), Vector3(0.18, 0.16, 0.025), mat(shirt.darkened(0.16), 0.85))
    add_box(root, Vector3(0, 0.82, -0.195), Vector3(0.16, 0.10, 0.035), mat(Color(0.82, 0.84, 0.86), 0.28, 0.85)) # belt buckle

    if style == "bunny":
        # Black tailcoat suit, white shirt, tie, rose pin and silver chain.
        add_box(root, Vector3(0, 1.22, -0.20), Vector3(0.34, 0.68, 0.045), mat(Color(0.94, 0.94, 0.92), 0.78))
        add_box(root, Vector3(0, 1.20, -0.235), Vector3(0.11, 0.62, 0.035), mat(Color(0.05, 0.05, 0.07), 0.62))
        add_box(root, Vector3(-0.10, 1.54, -0.24), Vector3(0.16, 0.07, 0.04), mat(Color(0.94, 0.94, 0.92), 0.7), Vector3(0, 0, deg_to_rad(24)))
        add_box(root, Vector3(0.10, 1.54, -0.24), Vector3(0.16, 0.07, 0.04), mat(Color(0.94, 0.94, 0.92), 0.7), Vector3(0, 0, deg_to_rad(-24)))
        add_box(root, Vector3(-0.22, 1.34, -0.20), Vector3(0.16, 0.52, 0.04), mat(Color(0.16, 0.16, 0.19), 0.58), Vector3(0, 0, deg_to_rad(-13)))
        add_box(root, Vector3(0.22, 1.34, -0.20), Vector3(0.16, 0.52, 0.04), mat(Color(0.16, 0.16, 0.19), 0.58), Vector3(0, 0, deg_to_rad(13)))
        add_sphere(root, Vector3(0.22, 1.43, -0.25), 0.065, mat(Color(0.10, 0.10, 0.13), 0.5, 0.3))
        add_box(root, Vector3(0, 0.72, 0.24), Vector3(0.52, 0.78, 0.10), mat(Color(0.07, 0.07, 0.09), 0.72), Vector3(deg_to_rad(7), 0, 0), false, "Tailcoat")
        add_box(root, Vector3(0, 0.84, -0.20), Vector3(0.42, 0.11, 0.045), mat(Color(0.78, 0.82, 0.86), 0.24, 0.9))
        for chain_i in 8:
            var ct := float(chain_i) / 7.0
            add_sphere(root, Vector3(lerpf(0.18, 0.34, ct), lerpf(0.82, 0.55, ct) - sin(ct * PI) * 0.06, -0.22), 0.022, mat(Color(0.86, 0.90, 0.94), 0.22, 0.9))
    elif style == "tattoo":
        # Shirtless tattoo torso, gold RICH chain.
        add_box(root, Vector3(0, 1.18, -0.185), Vector3(0.50, 0.70, 0.035), skin_mat)
        for tattoo_i in 12:
            var tx := -0.20 + float(tattoo_i % 4) * 0.13
            var ty := 1.42 - float(tattoo_i / 4) * 0.22
            add_box(root, Vector3(tx, ty, -0.21), Vector3(0.10, 0.16, 0.018), mat(Color(0.12, 0.20, 0.20), 0.82), Vector3(0, 0, float(tattoo_i) * 0.35))
            add_box(root, Vector3(tx, ty, 0.185), Vector3(0.11, 0.17, 0.018), mat(Color(0.10, 0.18, 0.18), 0.82), Vector3(0, 0, -float(tattoo_i) * 0.3))
        for chain_i in 13:
            var ca := lerpf(-0.85, 0.85, float(chain_i) / 12.0)
            add_sphere(root, Vector3(sin(ca) * 0.25, 1.50 - cos(ca) * 0.20 + 0.20, -0.23), 0.028, mat(Color(0.98, 0.74, 0.16), 0.24, 0.85, 0.35))
        add_box(root, Vector3(0, 1.18, -0.25), Vector3(0.24, 0.13, 0.04), mat(Color(0.98, 0.74, 0.16), 0.24, 0.85, 0.35))
        add_label(root, "RICH", Vector3(0, 1.18, -0.28), 42, Color(0.08, 0.06, 0.02), 0.0, 0.0035)

    elif style == "plaid":
        # White cloud sweater, red bow, plush crossbody bag.
        add_box(root, Vector3(0, 0.86, 0), Vector3(0.62, 0.18, 0.38), mat(Color(0.88, 0.86, 0.82), 0.92))
        for rib_i in range(-4, 5):
            add_box(root, Vector3(float(rib_i) * 0.065, 0.86, -0.20), Vector3(0.025, 0.17, 0.025), mat(Color(0.72, 0.70, 0.66), 0.92))
        add_box(root, Vector3(-0.10, 1.48, -0.23), Vector3(0.18, 0.09, 0.045), mat(Color(0.82, 0.08, 0.12), 0.72), Vector3(0, 0, deg_to_rad(28)))
        add_box(root, Vector3(0.10, 1.48, -0.23), Vector3(0.18, 0.09, 0.045), mat(Color(0.82, 0.08, 0.12), 0.72), Vector3(0, 0, deg_to_rad(-28)))
        add_sphere(root, Vector3(0, 1.48, -0.25), 0.055, mat(Color(0.96, 0.74, 0.20), 0.3, 0.7, 0.3))
        add_box(root, Vector3(0, 1.34, 0.21), Vector3(0.30, 0.16, 0.045), mat(Color(0.82, 0.08, 0.12), 0.72))
        for cloud_i in range(-2, 3):
            add_sphere(root, Vector3(float(cloud_i) * 0.13, 1.30 + (0.08 if cloud_i % 2 == 0 else 0.0), 0.20), 0.105, mat(Color(0.96, 0.95, 0.92), 0.92), Vector3(1.15, 0.8, 0.45))
        var strap := add_box(root, Vector3(0.02, 1.22, -0.24), Vector3(0.045, 0.78, 0.03), mat(Color(0.42, 0.26, 0.16), 0.8), Vector3(0, 0, deg_to_rad(-38)))
        strap.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_sphere(root, Vector3(0.24, 0.98, -0.25), 0.17, mat(Color(0.94, 0.90, 0.84), 0.9), Vector3(1, 0.92, 0.62))
        add_sphere(root, Vector3(0.14, 1.13, -0.25), 0.065, mat(Color(0.94, 0.90, 0.84), 0.9))
        add_sphere(root, Vector3(0.34, 1.13, -0.25), 0.065, mat(Color(0.94, 0.90, 0.84), 0.9))
        add_sphere(root, Vector3(0.19, 1.00, -0.36), 0.028, mat(Color(0.08, 0.06, 0.06), 0.6))
        add_sphere(root, Vector3(0.29, 1.00, -0.36), 0.028, mat(Color(0.08, 0.06, 0.06), 0.6))
        add_sphere(root, Vector3(0.24, 0.92, -0.36), 0.035, mat(Color(0.48, 0.26, 0.18), 0.7))
    add_cylinder(root, Vector3(0, 1.58, 0), 0.11, 0.22, skin_mat, Vector3.ZERO, 10) # neck
    add_box(root, Vector3(0, 1.53, -0.13), Vector3(0.42, 0.12, 0.18), mat(shirt.darkened(0.20), 0.85), Vector3(deg_to_rad(12), 0, 0)) # collar

    # Head, hair, eyes, nose and optional long hair / earrings.
    add_sphere(root, Vector3(0, 1.82, 0), 0.255, skin_mat, Vector3(0.92, 1.08, 0.96))
    add_sphere(root, Vector3(0, 1.65, -0.055), 0.17, skin_mat, Vector3(0.92, 0.78, 0.92))
    add_sphere(root, Vector3(-0.13, 1.72, -0.17), 0.10, skin_mat, Vector3(0.9, 0.8, 0.7))
    add_sphere(root, Vector3(0.13, 1.72, -0.17), 0.10, skin_mat, Vector3(0.9, 0.8, 0.7))
    add_sphere(root, Vector3(0, 1.97, 0.035), 0.265, hair_mat, Vector3(0.96, 0.72, 0.98))
    add_box(root, Vector3(0, 2.08, -0.10), Vector3(0.42, 0.13, 0.30), hair_mat, Vector3(deg_to_rad(-8), 0, 0))
    if female:
        add_box(root, Vector3(0, 1.52, 0.20), Vector3(0.44, 0.86, 0.16), hair_mat)
        add_sphere(root, Vector3(-0.25, 1.72, 0), 0.045, mat(Color(0.96, 0.76, 0.22), 0.25, 0.8, 0.4))
        add_sphere(root, Vector3(0.25, 1.72, 0), 0.045, mat(Color(0.96, 0.76, 0.22), 0.25, 0.8, 0.4))
    add_sphere(root, Vector3(-0.085, 1.84, -0.235), 0.028, mat(Color(0.04, 0.03, 0.03), 0.35))
    add_sphere(root, Vector3(0.085, 1.84, -0.235), 0.028, mat(Color(0.04, 0.03, 0.03), 0.35))
    add_box(root, Vector3(0, 1.74, -0.255), Vector3(0.055, 0.11, 0.045), skin_mat)
    add_box(root, Vector3(0, 1.62, -0.235), Vector3(0.16, 0.025, 0.025), mat(Color(0.48, 0.20, 0.18), 0.7))
    add_sphere(root, Vector3(-0.245, 1.82, 0), 0.065, skin_mat, Vector3(0.45, 0.8, 0.65)) # ears
    add_sphere(root, Vector3(0.245, 1.82, 0), 0.065, skin_mat, Vector3(0.45, 0.8, 0.65))
    add_box(root, Vector3(-0.09, 1.92, -0.235), Vector3(0.11, 0.025, 0.025), hair_mat, Vector3(0, 0, deg_to_rad(-7)))
    add_box(root, Vector3(0.09, 1.92, -0.235), Vector3(0.11, 0.025, 0.025), hair_mat, Vector3(0, 0, deg_to_rad(7)))
    for hair_i in range(-2, 3):
        add_box(root, Vector3(float(hair_i) * 0.085, 2.13, -0.08 + absf(float(hair_i)) * 0.025), Vector3(0.07, 0.16, 0.22), hair_mat, Vector3(deg_to_rad(-18), 0, float(hair_i) * 0.08))

    if style == "bunny":
        # Dark bunny mask: magenta upright ear, cyan bent ear, glowing eyes.
        add_sphere(root, Vector3(0, 1.84, -0.015), 0.285, mat(Color(0.16, 0.10, 0.28), 0.58, 0.18), Vector3(0.94, 1.08, 0.98))
        var ear_l := add_cylinder(root, Vector3(-0.13, 2.48, 0.02), 0.105, 0.92, mat(Color(0.16, 0.08, 0.30), 0.58, 0.15, 0.25), Vector3(0, 0, deg_to_rad(7)), 12, 0.035)
        ear_l.scale.z = 0.52
        add_box(root, Vector3(-0.16, 2.52, -0.045), Vector3(0.09, 0.78, 0.035), mat(Color(0.94, 0.08, 0.86), 0.42, 0.1, 1.5), Vector3(0, 0, deg_to_rad(7)))
        var ear_r := add_cylinder(root, Vector3(0.17, 2.28, 0.02), 0.10, 0.58, mat(Color(0.05, 0.72, 0.78), 0.5, 0.12, 0.55), Vector3(0, 0, deg_to_rad(-18)), 12, 0.075)
        ear_r.scale.z = 0.52
        add_box(root, Vector3(0.31, 2.55, 0.02), Vector3(0.34, 0.13, 0.07), mat(Color(0.05, 0.78, 0.84), 0.5, 0.12, 0.55), Vector3(0, 0, deg_to_rad(-24)))
        add_sphere(root, Vector3(-0.10, 1.86, -0.265), 0.055, mat(Color(0.96, 0.08, 0.92), 0.3, 0.1, 2.2), Vector3(1.25, 0.75, 0.45))
        add_sphere(root, Vector3(0.11, 1.86, -0.265), 0.055, mat(Color(0.96, 0.08, 0.92), 0.3, 0.1, 2.2), Vector3(1.25, 0.75, 0.45))
        add_box(root, Vector3(0.02, 1.68, -0.285), Vector3(0.13, 0.025, 0.025), mat(Color(0.92, 0.92, 0.92), 0.6), Vector3(0, 0, deg_to_rad(42)))
        add_box(root, Vector3(0.02, 1.68, -0.285), Vector3(0.13, 0.025, 0.025), mat(Color(0.92, 0.92, 0.92), 0.6), Vector3(0, 0, deg_to_rad(-42)))
        for stitch_i in range(-2, 3):
            add_box(root, Vector3(float(stitch_i) * 0.055, 1.58, -0.255), Vector3(0.018, 0.07, 0.02), mat(Color(0.55, 0.55, 0.60), 0.7))
    elif style == "tattoo":
        # Black grin mask, purple eye glow, topknot with magenta streak.
        add_sphere(root, Vector3(0, 1.76, -0.10), 0.24, mat(Color(0.04, 0.04, 0.06), 0.62), Vector3(0.92, 0.82, 0.82))
        add_sphere(root, Vector3(-0.09, 1.86, -0.27), 0.052, mat(Color(0.96, 0.96, 0.96), 0.35, 0.05, 0.7), Vector3(1, 1.25, 0.4))
        add_sphere(root, Vector3(0.09, 1.86, -0.27), 0.052, mat(Color(0.96, 0.96, 0.96), 0.35, 0.05, 0.7), Vector3(1, 1.25, 0.4))
        for tooth_i in range(-3, 4):
            add_box(root, Vector3(float(tooth_i) * 0.045, 1.68 - absf(float(tooth_i)) * 0.008, -0.285), Vector3(0.035, 0.10 - absf(float(tooth_i)) * 0.012, 0.025), mat(Color(0.96, 0.96, 0.96), 0.55), Vector3(0, 0, deg_to_rad(180)))
        add_sphere(root, Vector3(0, 2.16, 0.10), 0.13, hair_mat, Vector3(0.9, 0.8, 0.9))
        add_box(root, Vector3(-0.08, 2.08, -0.13), Vector3(0.07, 0.22, 0.06), mat(Color(0.90, 0.10, 0.78), 0.7, 0.05, 0.5), Vector3(deg_to_rad(-14), 0, deg_to_rad(10)))

    elif style == "plaid":
        # Twin buns, gold/red ornaments, long black-gold ribbons, red mask.
        for side in [-1.0, 1.0]:
            add_sphere(root, Vector3(side * 0.24, 2.02, 0.02), 0.14, hair_mat, Vector3(1, 0.9, 1))
            add_cylinder(root, Vector3(side * 0.24, 2.02, -0.10), 0.085, 0.05, mat(Color(0.10, 0.08, 0.06), 0.45, 0.5), Vector3(deg_to_rad(90), 0, 0), 14)
            add_sphere(root, Vector3(side * 0.24, 2.14, -0.08), 0.045, mat(Color(0.88, 0.08, 0.10), 0.5, 0.2, 0.35))
            var ribbon := add_box(root, Vector3(side * 0.38, 1.48, 0.16), Vector3(0.24, 1.05, 0.045), mat(Color(0.05, 0.045, 0.05), 0.72), Vector3(deg_to_rad(8), 0, side * deg_to_rad(13)), false, "GoldRibbon")
            ribbon.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            for swirl_i in 5:
                add_sphere(root, Vector3(side * (0.32 + float(swirl_i) * 0.025), 1.86 - float(swirl_i) * 0.19, 0.20), 0.045, mat(Color(0.92, 0.68, 0.18), 0.32, 0.75, 0.35), Vector3(1, 1, 0.35))
            add_box(root, Vector3(side * 0.47, 0.98, 0.18), Vector3(0.28, 0.07, 0.05), mat(Color(0.92, 0.68, 0.18), 0.32, 0.75, 0.35), Vector3(0, 0, side * deg_to_rad(13)))
        add_box(root, Vector3(0, 1.66, -0.24), Vector3(0.30, 0.18, 0.06), mat(Color(0.08, 0.06, 0.07), 0.68))
        add_box(root, Vector3(0, 1.66, -0.28), Vector3(0.16, 0.07, 0.025), mat(Color(0.86, 0.08, 0.12), 0.65))
        add_sphere(root, Vector3(-0.34, 1.28, -0.12), 0.075, mat(Color(1.0, 0.92, 0.72), 0.35, 0.05, 1.6))
        add_sphere(root, Vector3(0.36, 1.10, 0.10), 0.065, mat(Color(1.0, 0.92, 0.72), 0.35, 0.05, 1.6))

    # Animated limb pivots. Meshes hang below each pivot.
    for side in [-1.0, 1.0]:
        var key := "l" if side < 0 else "r"
        var arm := Node3D.new()
        arm.position = Vector3(side * 0.37, 1.48, 0)
        root.add_child(arm)
        add_box(arm, Vector3(0, -0.24, 0), Vector3(0.20, 0.48, 0.23), shirt_mat)
        add_sphere(arm, Vector3(0, -0.50, 0), 0.105, shirt_mat) # elbow
        add_box(arm, Vector3(0, -0.66, -0.015), Vector3(0.16, 0.34, 0.18), skin_mat) # forearm
        if style == "tattoo":
            for tat_i in 7:
                add_box(arm, Vector3(rng.randf_range(-0.07, 0.07), -0.18 - float(tat_i) * 0.10, -0.125), Vector3(0.13, 0.11, 0.025), mat([Color(0.10, 0.22, 0.22), Color(0.42, 0.16, 0.14), Color(0.14, 0.30, 0.24)][tat_i % 3], 0.82), Vector3(0, 0, rng.randf_range(-0.5, 0.5)))
        elif style == "plaid":
            for cloud_i in 4:
                add_sphere(arm, Vector3(0, -0.20 - float(cloud_i) * 0.15, -0.13), 0.105, mat(Color(0.97, 0.96, 0.93), 0.92), Vector3(1.05, 0.8, 0.5))
            add_box(arm, Vector3(0, -0.78, -0.015), Vector3(0.19, 0.13, 0.21), mat(Color(0.88, 0.86, 0.82), 0.92))
        elif style == "bunny":
            add_box(arm, Vector3(0, -0.82, -0.015), Vector3(0.18, 0.09, 0.20), mat(Color(0.94, 0.94, 0.92), 0.75))
            for btn_i in 3:
                add_sphere(arm, Vector3(side * 0.105, -0.58 - float(btn_i) * 0.09, 0), 0.022, mat(Color(0.82, 0.86, 0.90), 0.25, 0.85))
        add_sphere(arm, Vector3(0, -0.88, -0.02), 0.105, skin_mat) # hand
        if side < 0:
            add_cylinder(arm, Vector3(0, -0.76, -0.02), 0.105, 0.07, mat(Color(0.08, 0.08, 0.10), 0.4, 0.5), Vector3.ZERO, 12) # watch
        parts["arm_" + key] = arm
        var leg := Node3D.new()
        leg.position = Vector3(side * 0.17, 0.82, 0)
        root.add_child(leg)
        add_capsule(leg, Vector3(0, -0.27, 0), 0.145, 0.58, pants_mat, Vector3.ZERO, Vector3(0.92, 1.0, 1.02)) # thigh
        add_sphere(leg, Vector3(0, -0.55, -0.025), 0.115, pants_mat, Vector3(0.95, 0.9, 0.95)) # knee
        add_capsule(leg, Vector3(0, -0.69, 0.01), 0.105, 0.36, skin_mat if style == "tattoo" else pants_mat, Vector3.ZERO, Vector3(0.9, 1.0, 0.98)) # calf
        if style == "plaid":
            for stripe_i in range(-1, 2):
                add_box(leg, Vector3(float(stripe_i) * 0.085, -0.42, -0.145), Vector3(0.028, 0.82, 0.018), mat(Color(0.92, 0.94, 0.96), 0.82))
            for stripe_i in 5:
                add_box(leg, Vector3(0, -0.12 - float(stripe_i) * 0.17, -0.145), Vector3(0.25, 0.028, 0.018), mat(Color(0.92, 0.94, 0.96), 0.82))
            add_box(leg, Vector3(0, -0.845, -0.07), Vector3(0.23, 0.045, 0.42), mat(Color(0.08, 0.08, 0.10), 0.75), Vector3.ZERO, false, "FlipFlop")
            add_box(leg, Vector3(-0.055, -0.805, -0.16), Vector3(0.045, 0.035, 0.24), mat(Color(0.88, 0.16, 0.12), 0.7), Vector3(0, deg_to_rad(24), 0))
            add_box(leg, Vector3(0.055, -0.805, -0.16), Vector3(0.045, 0.035, 0.24), mat(Color(0.88, 0.16, 0.12), 0.7), Vector3(0, deg_to_rad(-24), 0))
        elif style == "tattoo":
            add_box(leg, Vector3(0, -0.50, 0), Vector3(0.27, 0.16, 0.30), mat(Color(0.62, 0.82, 0.92), 0.88)) # rolled shorts cuff
            add_box(leg, Vector3(0, -0.845, -0.07), Vector3(0.23, 0.045, 0.42), mat(Color(0.10, 0.16, 0.28), 0.75), Vector3.ZERO, false, "FlipFlop")
            add_box(leg, Vector3(-0.055, -0.805, -0.16), Vector3(0.045, 0.035, 0.24), mat(Color(0.88, 0.16, 0.12), 0.7), Vector3(0, deg_to_rad(24), 0))
            add_box(leg, Vector3(0.055, -0.805, -0.16), Vector3(0.045, 0.035, 0.24), mat(Color(0.88, 0.16, 0.12), 0.7), Vector3(0, deg_to_rad(-24), 0))
        elif style == "bunny":
            add_box(leg, Vector3(0, -0.74, -0.03), Vector3(0.26, 0.28, 0.34), mat(Color(0.18, 0.20, 0.26), 0.38, 0.65), Vector3.ZERO, false, "FutureBoot")
            add_box(leg, Vector3(0, -0.845, -0.10), Vector3(0.27, 0.11, 0.48), mat(Color(0.30, 0.34, 0.42), 0.32, 0.72))
            add_box(leg, Vector3(0, -0.875, -0.28), Vector3(0.24, 0.07, 0.16), mat(Color(0.08, 0.42, 0.96), 0.3, 0.4, 0.8))
            add_box(leg, Vector3(side * 0.17, -0.62, 0.10), Vector3(0.06, 0.34, 0.30), mat(Color(0.72, 0.08, 0.82), 0.45, 0.25, 0.7), Vector3(deg_to_rad(-18), 0, side * deg_to_rad(16)))
            var ring := add_cylinder(leg, Vector3(side * 0.16, -0.78, -0.02), 0.16, 0.045, mat(Color(1.0, 0.48, 0.08), 0.3, 0.2, 2.0), Vector3(0, 0, deg_to_rad(90)), 20)
            ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        else:
            add_box(leg, Vector3(0, -0.80, 0), Vector3(0.19, 0.08, 0.20), mat(Color(0.92, 0.92, 0.92), 0.85)) # sock
            add_box(leg, Vector3(0, -0.82, -0.05), Vector3(0.24, 0.13, 0.38), shoe_mat)
            add_sphere(leg, Vector3(0, -0.83, -0.25), 0.115, shoe_mat, Vector3(1.0, 0.58, 1.0))
            add_box(leg, Vector3(0, -0.705, -0.07), Vector3(0.25, 0.035, 0.43), mat(Color(0.94, 0.94, 0.94), 0.65))
        parts["leg_" + key] = leg
    return parts

func _animate_character(parts: Dictionary, speed: float, phase: float, airborne: bool = false) -> void:
    var swing := clampf(speed / 7.0, 0.0, 1.15)
    var s := sin(phase) * 0.78 * swing
    var arm_l: Node3D = parts["arm_l"]
    var arm_r: Node3D = parts["arm_r"]
    var leg_l: Node3D = parts["leg_l"]
    var leg_r: Node3D = parts["leg_r"]
    if airborne:
        arm_l.rotation.x = -0.85
        arm_r.rotation.x = -0.65
        leg_l.rotation.x = 0.55
        leg_r.rotation.x = -0.35
    else:
        arm_l.rotation.x = s
        arm_r.rotation.x = -s
        leg_l.rotation.x = -s
        leg_r.rotation.x = s
    var root: Node3D = parts["root"]
    root.position.y = absf(sin(phase * 2.0)) * 0.045 * swing


func _outfit_style() -> String:
    return ["bunny", "tattoo", "plaid", "casual"][clampi(outfit_index, 0, 3)]

func _make_outfit_character() -> Dictionary:
    match _outfit_style():
        "bunny":
            return _make_character(Color(0.08, 0.08, 0.10), Color(0.09, 0.09, 0.11), Color(0.62, 0.42, 0.28), Color(0.05, 0.04, 0.04), false, "bunny")
        "tattoo":
            return _make_character(Color(0.62, 0.42, 0.28), Color(0.48, 0.74, 0.88), Color(0.62, 0.42, 0.28), Color(0.05, 0.04, 0.04), false, "tattoo")
        "plaid":
            return _make_character(Color(0.94, 0.93, 0.90), Color(0.08, 0.09, 0.11), Color(0.72, 0.52, 0.38), Color(0.04, 0.035, 0.035), true, "plaid")
        _:
            return _make_character(Color(0.08, 0.42, 0.72), Color(0.12, 0.14, 0.20), Color(0.62, 0.42, 0.28), Color(0.05, 0.04, 0.04), false, "casual")

func _apply_outfit(announce: bool = true) -> void:
    if player == null:
        return
    if player_visual != null:
        player.remove_child(player_visual)
        player_visual.queue_free()
    player_parts = _make_outfit_character()
    player_visual = player_parts["root"]
    player.add_child(player_visual)
    if outfit_button != null:
        outfit_button.text = "👕 " + ["BUNNY SUIT", "TATTOO", "WHITE PLAID", "ARIF"][clampi(outfit_index, 0, 3)]
    _save_game()
    if announce:
        _show_dialogue(["Outfit change: " + ["🐰 Bunny Suit", "🔥 Tattoo Street", "🤍 White Plaid", "🎒 Arif Casual"][clampi(outfit_index, 0, 3)]], 2.0)

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(13.5, 0.25, -7.5)
    player.floor_snap_length = 0.45
    player.safe_margin = 0.04
    add_child(player)
    var cs := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.38
    capsule.height = 1.78
    cs.shape = capsule
    cs.position.y = 0.92
    player.add_child(cs)
    player_parts = _make_outfit_character()
    player_visual = player_parts["root"]
    player.add_child(player_visual)
    var p_shadow := add_cylinder(player, Vector3(0, 0.035, 0), 0.52, 0.018, mat(Color(0, 0, 0, 0.30), 1.0), Vector3.ZERO, 18)
    p_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    player_heading = deg_to_rad(145)
    player.rotation.y = player_heading

# ---------------------------------------------------------------- vehicles
func _vehicle_size(kind: String) -> Vector3:
    match kind:
        "bike":
            return Vector3(0.75, 1.25, 2.25)
        "cng":
            return Vector3(1.55, 1.85, 2.85)
        "rickshaw":
            return Vector3(1.45, 1.95, 2.95)
        "bus":
            return Vector3(2.55, 3.05, 9.2)
        "truck":
            return Vector3(2.45, 2.85, 7.4)
        _:
            return Vector3(1.92, 1.55, 4.55)

func _add_wheel(parent: Node, pos: Vector3, radius: float, width: float, steerable: bool, wheels: Array, steer_wheels: Array) -> void:
    var pivot := Node3D.new()
    pivot.position = pos
    parent.add_child(pivot)
    var tire := add_cylinder(pivot, Vector3.ZERO, radius, width, mat(Color(0.045, 0.045, 0.05), 0.92), Vector3(0, 0, deg_to_rad(90)), 18)
    tire.name = "Tire"
    var hub := add_cylinder(pivot, Vector3(signf(pos.x) * (width * 0.52), 0, 0), radius * 0.48, 0.045, mat(Color(0.78, 0.80, 0.84), 0.28, 0.85), Vector3(0, 0, deg_to_rad(90)), 14)
    hub.name = "Hub"
    for spoke_i in 3:
        var spoke := add_box(pivot, Vector3(signf(pos.x) * (width * 0.55), 0, 0), Vector3(0.035, radius * 1.55, 0.055), mat(Color(0.72, 0.74, 0.78), 0.3, 0.85), Vector3(float(spoke_i) * PI / 3.0, 0, 0))
        spoke.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    wheels.append(pivot)
    if steerable:
        steer_wheels.append(pivot)

func _build_vehicle_visual(root: Node3D, kind: String, color: Color, police: bool) -> Dictionary:
    var wheels: Array = []
    var steer_wheels: Array = []
    var paint := mat(color, 0.32, 0.55)
    var glass := mat(Color(0.08, 0.20, 0.32, 0.82), 0.12, 0.35)
    var black := mat(Color(0.06, 0.06, 0.07), 0.72)
    var chrome := mat(Color(0.78, 0.82, 0.86), 0.22, 0.9)

    if kind == "bike":
        add_box(root, Vector3(0, 0.72, 0.08), Vector3(0.42, 0.42, 1.55), paint, Vector3(deg_to_rad(-5), 0, 0), false, "BikeBody")
        add_box(root, Vector3(0, 0.98, 0.42), Vector3(0.48, 0.18, 0.82), black, Vector3(deg_to_rad(4), 0, 0), false, "BikeSeat")
        add_box(root, Vector3(0, 0.48, 0.05), Vector3(0.52, 0.48, 0.72), mat(Color(0.22, 0.24, 0.27), 0.45, 0.65), Vector3.ZERO, false, "Engine")
        add_cylinder(root, Vector3(0, 1.22, -0.72), 0.045, 0.78, chrome, Vector3(0, 0, deg_to_rad(90)), 8)
        add_cylinder(root, Vector3(0, 0.88, -0.82), 0.055, 0.92, chrome, Vector3(deg_to_rad(24), 0, 0), 8)
        add_sphere(root, Vector3(0, 1.02, -0.98), 0.17, headlight_material, Vector3(1.0, 0.82, 0.55))
        add_box(root, Vector3(0, 0.82, 0.92), Vector3(0.34, 0.14, 0.08), taillight_material)
        add_cylinder(root, Vector3(0.34, 0.42, 0.48), 0.09, 0.95, chrome, Vector3(deg_to_rad(90), 0, 0), 10)
        for sx in [-0.42, 0.42]:
            add_cylinder(root, Vector3(sx, 1.38, -0.72), 0.025, 0.34, chrome, Vector3(0, 0, deg_to_rad(28 * signf(sx))), 6)
            add_box(root, Vector3(sx * 1.18, 1.52, -0.72), Vector3(0.20, 0.13, 0.045), black)
            add_sphere(root, Vector3(sx * 0.72, 0.92, -0.98), 0.065, mat(Color(1.0, 0.58, 0.10), 0.3, 0.1, 0.9))
        add_torus(root, Vector3(0, 0.42, -0.88), 0.34, 0.43, paint, Vector3(0, deg_to_rad(90), 0))
        add_torus(root, Vector3(0, 0.42, 0.88), 0.34, 0.43, black, Vector3(0, deg_to_rad(90), 0))
        _add_wheel(root, Vector3(0, 0.36, -0.88), 0.36, 0.16, true, wheels, steer_wheels)
        _add_wheel(root, Vector3(0, 0.36, 0.88), 0.36, 0.18, false, wheels, steer_wheels)
        # Rider appears only while the player is driving the bike.
        var rider_parts := _make_outfit_character()
        var rider: Node3D = rider_parts["root"]
        rider.position = Vector3(0, 0.55, 0.38)
        rider.rotation.x = deg_to_rad(-10)
        rider.visible = false
        root.add_child(rider)
        (rider_parts["arm_l"] as Node3D).rotation.x = -0.95
        (rider_parts["arm_r"] as Node3D).rotation.x = -0.95
        (rider_parts["leg_l"] as Node3D).rotation.x = 0.72
        (rider_parts["leg_r"] as Node3D).rotation.x = 0.72
        return {"wheels": wheels, "steer_wheels": steer_wheels, "rider": rider}


    if kind == "rickshaw":
        var frame_mat := mat(Color(0.08, 0.48, 0.34), 0.38, 0.55)
        var art_mat := mat(Color(0.92, 0.48, 0.08), 0.62, 0.08)
        # Bicycle front: fork, handlebar, saddle, pedals and chain cover.
        add_cylinder(root, Vector3(0, 0.82, -1.02), 0.045, 0.95, chrome, Vector3(deg_to_rad(22), 0, 0), 8)
        add_cylinder(root, Vector3(0, 1.28, -0.88), 0.04, 0.72, chrome, Vector3(0, 0, deg_to_rad(90)), 8)
        add_box(root, Vector3(0, 1.08, -0.42), Vector3(0.42, 0.12, 0.48), black)
        add_cylinder(root, Vector3(0, 0.48, -0.30), 0.16, 0.08, chrome, Vector3(0, 0, deg_to_rad(90)), 16)
        add_box(root, Vector3(-0.28, 0.34, -0.30), Vector3(0.28, 0.06, 0.18), black)
        add_box(root, Vector3(0.28, 0.62, -0.30), Vector3(0.28, 0.06, 0.18), black)
        add_box(root, Vector3(0, 0.62, 0.18), Vector3(0.16, 0.16, 1.15), frame_mat, Vector3(deg_to_rad(-8), 0, 0))
        # Passenger bench, footrest, colourful back art and folding canopy.
        add_box(root, Vector3(0, 0.78, 0.78), Vector3(1.34, 0.22, 0.72), mat(Color(0.62, 0.14, 0.18), 0.78), Vector3.ZERO, false, "RickshawBench")
        add_box(root, Vector3(0, 1.18, 1.12), Vector3(1.34, 0.72, 0.16), art_mat, Vector3(deg_to_rad(8), 0, 0), false, "RickshawBack")
        add_sign(root, "CUMILLA", Vector3(0, 1.20, 1.24), 1.18, Color(0.08, 0.42, 0.30), Color(1, 0.86, 0.35), 0.0, 0.42)
        add_box(root, Vector3(0, 0.38, 0.42), Vector3(1.25, 0.10, 0.55), mat(Color(0.28, 0.20, 0.12), 0.9))
        for sx in [-0.64, 0.64]:
            add_cylinder(root, Vector3(sx, 1.42, 0.82), 0.035, 1.15, chrome, Vector3(deg_to_rad(-12), 0, 0), 6)
        add_wedge(root, Vector3(0, 1.92, 0.82), Vector3(1.48, 0.55, 1.25), mat(Color(0.10, 0.36, 0.58), 0.86), Vector3(deg_to_rad(180), 0, 0), "RickshawCanopy")
        add_sphere(root, Vector3(0, 0.96, -1.28), 0.14, headlight_material, Vector3(1.0, 0.85, 0.55))
        _add_wheel(root, Vector3(0, 0.38, -1.08), 0.38, 0.09, true, wheels, steer_wheels)
        _add_wheel(root, Vector3(-0.66, 0.40, 0.92), 0.40, 0.10, false, wheels, steer_wheels)
        _add_wheel(root, Vector3(0.66, 0.40, 0.92), 0.40, 0.10, false, wheels, steer_wheels)
        var rider_parts := _make_outfit_character()
        var rider: Node3D = rider_parts["root"]
        rider.position = Vector3(0, 0.62, -0.38)
        rider.rotation.x = deg_to_rad(-8)
        rider.visible = false
        root.add_child(rider)
        (rider_parts["arm_l"] as Node3D).rotation.x = -0.9
        (rider_parts["arm_r"] as Node3D).rotation.x = -0.9
        (rider_parts["leg_l"] as Node3D).rotation.x = 0.75
        (rider_parts["leg_r"] as Node3D).rotation.x = 0.45
        return {"wheels": wheels, "steer_wheels": steer_wheels, "rider": rider}

    if kind == "cng":
        var green := mat(Color(0.05, 0.55, 0.28), 0.42, 0.25)
        add_box(root, Vector3(0, 0.72, 0.10), Vector3(1.48, 0.95, 2.55), green, Vector3.ZERO, false, "CNGBody")
        add_box(root, Vector3(0, 1.48, 0.28), Vector3(1.42, 0.72, 1.85), mat(Color(0.10, 0.12, 0.13), 0.88), Vector3.ZERO, false, "CNGCanvas")
        add_box(root, Vector3(0, 1.28, -0.82), Vector3(1.22, 0.72, 0.08), glass, Vector3(deg_to_rad(-12), 0, 0), false, "Windshield")
        add_box(root, Vector3(0, 0.62, -1.28), Vector3(1.05, 0.58, 0.28), green, Vector3(deg_to_rad(8), 0, 0))
        add_sphere(root, Vector3(0, 0.78, -1.46), 0.19, headlight_material, Vector3(1.0, 0.85, 0.5))
        add_box(root, Vector3(-0.52, 0.72, 1.42), Vector3(0.28, 0.16, 0.07), taillight_material)
        add_box(root, Vector3(0.52, 0.72, 1.42), Vector3(0.28, 0.16, 0.07), taillight_material)
        add_sign(root, "CNG", Vector3(0, 1.92, 0.28), 1.15, Color(0.98, 0.78, 0.12), Color(0.05, 0.25, 0.12), 0.0, 0.42)
        add_box(root, Vector3(0, 1.18, 1.43), Vector3(1.28, 0.95, 0.06), mat(color, 0.62, 0.08), Vector3.ZERO, false, "CNGRearArt")
        add_label(root, "CUMILLA", Vector3(0, 1.18, 1.48), 44, Color.WHITE, 0.0, 0.007)
        for flower_i in range(-2, 3):
            add_sphere(root, Vector3(float(flower_i) * 0.24, 0.82, 1.48), 0.075, mat([Color(0.96, 0.30, 0.42), Color(0.98, 0.78, 0.18), Color(0.24, 0.78, 0.42)][(flower_i + 5) % 3], 0.65))
        for sx in [-0.78, 0.78]:
            add_box(root, Vector3(sx, 1.22, -0.72), Vector3(0.16, 0.22, 0.05), black) # mirrors
            add_box(root, Vector3(sx * 0.92, 1.05, 0.42), Vector3(0.05, 0.78, 1.25), mat(Color(0.08, 0.10, 0.11, 0.72), 0.35, 0.1)) # side curtains
        add_box(root, Vector3(0, 0.92, 0.72), Vector3(1.18, 0.42, 0.55), mat(Color(0.42, 0.24, 0.14), 0.85)) # passenger bench
        add_torus(root, Vector3(-0.72, 0.42, 0.95), 0.34, 0.44, green, Vector3(0, deg_to_rad(90), 0))
        add_torus(root, Vector3(0.72, 0.42, 0.95), 0.34, 0.44, green, Vector3(0, deg_to_rad(90), 0))
        _add_wheel(root, Vector3(0, 0.34, -1.02), 0.34, 0.20, true, wheels, steer_wheels)
        _add_wheel(root, Vector3(-0.72, 0.36, 0.95), 0.36, 0.22, false, wheels, steer_wheels)
        _add_wheel(root, Vector3(0.72, 0.36, 0.95), 0.36, 0.22, false, wheels, steer_wheels)
        return {"wheels": wheels, "steer_wheels": steer_wheels, "rider": null}

    if kind == "bus" or kind == "truck":
        var length := 9.2 if kind == "bus" else 7.4
        var height := 3.0 if kind == "bus" else 2.15
        add_box(root, Vector3(0, 0.55 + height * 0.5, 0), Vector3(2.5, height, length), paint, Vector3.ZERO, false, "LargeVehicleBody")
        add_box(root, Vector3(0, 2.25, -length * 0.5 - 0.035), Vector3(2.18, 0.95, 0.07), glass, Vector3.ZERO, false, "Windshield")
        if kind == "bus":
            for side in [-1.0, 1.0]:
                add_box(root, Vector3(side * 1.26, 2.28, 0), Vector3(0.045, 0.82, length * 0.82), glass)
                add_box(root, Vector3(side * 1.27, 1.18, 0), Vector3(0.04, 0.34, length * 0.9), mat(Color(0.96, 0.72, 0.14), 0.5))
            add_sign(root, "CUMILLA PARIBAHAN", Vector3(0, 3.18, -length * 0.5 - 0.12), 4.6, Color(0.06, 0.32, 0.52), Color.WHITE, deg_to_rad(180), 0.62)
        else:
            add_box(root, Vector3(0, 1.05, -length * 0.5 + 0.75), Vector3(2.42, 1.55, 1.5), mat(color.darkened(0.12), 0.42, 0.35))
            add_box(root, Vector3(0, 2.05, 0.85), Vector3(2.42, 2.0, length - 2.1), mat(Color(0.72, 0.74, 0.76), 0.72, 0.15))
        add_box(root, Vector3(-0.82, 0.82, -length * 0.5 - 0.06), Vector3(0.48, 0.30, 0.08), headlight_material)
        add_box(root, Vector3(0.82, 0.82, -length * 0.5 - 0.06), Vector3(0.48, 0.30, 0.08), headlight_material)
        add_box(root, Vector3(-0.82, 0.82, length * 0.5 + 0.06), Vector3(0.48, 0.30, 0.08), taillight_material)
        add_box(root, Vector3(0.82, 0.82, length * 0.5 + 0.06), Vector3(0.48, 0.30, 0.08), taillight_material)
        _add_wheel(root, Vector3(-1.12, 0.52, -length * 0.34), 0.52, 0.34, true, wheels, steer_wheels)
        _add_wheel(root, Vector3(1.12, 0.52, -length * 0.34), 0.52, 0.34, true, wheels, steer_wheels)
        _add_wheel(root, Vector3(-1.12, 0.52, length * 0.34), 0.52, 0.38, false, wheels, steer_wheels)
        _add_wheel(root, Vector3(1.12, 0.52, length * 0.34), 0.52, 0.38, false, wheels, steer_wheels)
        return {"wheels": wheels, "steer_wheels": steer_wheels, "rider": null}

    # Car / police car. Front is -Z.
    add_box(root, Vector3(0, 0.62, 0), Vector3(1.88, 0.72, 4.55), paint, Vector3.ZERO, false, "CarBody")
    add_box(root, Vector3(0, 0.48, -2.18), Vector3(1.78, 0.42, 0.42), paint, Vector3(deg_to_rad(7), 0, 0), false, "Hood")
    add_box(root, Vector3(0, 1.22, 0.18), Vector3(1.62, 0.68, 2.25), glass, Vector3.ZERO, false, "CarGlass")
    add_box(root, Vector3(0, 1.60, 0.22), Vector3(1.68, 0.14, 2.05), paint, Vector3.ZERO, false, "CarRoof")
    add_box(root, Vector3(0, 0.38, -2.34), Vector3(1.86, 0.34, 0.20), black, Vector3.ZERO, false, "FrontBumper")
    add_box(root, Vector3(0, 0.42, 2.34), Vector3(1.86, 0.38, 0.20), black, Vector3.ZERO, false, "RearBumper")
    add_box(root, Vector3(0, 0.72, -2.39), Vector3(0.92, 0.30, 0.06), black, Vector3.ZERO, false, "Grille")
    add_box(root, Vector3(-0.68, 0.78, -2.40), Vector3(0.48, 0.24, 0.07), headlight_material)
    add_box(root, Vector3(0.68, 0.78, -2.40), Vector3(0.48, 0.24, 0.07), headlight_material)
    add_box(root, Vector3(-0.68, 0.82, 2.40), Vector3(0.48, 0.22, 0.07), taillight_material)
    add_box(root, Vector3(0.68, 0.82, 2.40), Vector3(0.48, 0.22, 0.07), taillight_material)
    for side in [-1.0, 1.0]:
        add_box(root, Vector3(side * 0.96, 0.78, 0.15), Vector3(0.045, 0.16, 3.55), chrome)
        add_box(root, Vector3(side * 1.02, 1.22, -0.78), Vector3(0.22, 0.18, 0.34), paint)
        add_box(root, Vector3(side * 0.95, 1.02, -0.25), Vector3(0.035, 0.07, 0.42), black)
        add_box(root, Vector3(side * 0.95, 1.02, 0.72), Vector3(0.035, 0.07, 0.42), black)
    add_box(root, Vector3(0, 0.62, 2.46), Vector3(0.78, 0.28, 0.035), mat(Color(0.94, 0.94, 0.90), 0.55))
    if police:
        add_box(root, Vector3(0, 0.88, 0), Vector3(1.92, 0.38, 4.58), mat(Color(0.08, 0.24, 0.68), 0.42, 0.25), Vector3.ZERO, false, "PoliceStripe")
        add_sign(root, "POLICE", Vector3(-0.99, 0.92, 0), 2.5, Color(0.08, 0.24, 0.68), Color.WHITE, deg_to_rad(-90), 0.62)
        add_sign(root, "POLICE", Vector3(0.99, 0.92, 0), 2.5, Color(0.08, 0.24, 0.68), Color.WHITE, deg_to_rad(90), 0.62)
        add_box(root, Vector3(-0.42, 1.82, 0.22), Vector3(0.72, 0.24, 0.48), mat(Color(1, 0.10, 0.10), 0.25, 0.1, 2.2), Vector3.ZERO, false, "PoliceRed")
        add_box(root, Vector3(0.42, 1.82, 0.22), Vector3(0.72, 0.24, 0.48), mat(Color(0.10, 0.32, 1), 0.25, 0.1, 2.2), Vector3.ZERO, false, "PoliceBlue")
    # Sculpted bonnet/boot, interior, arches, grille slats and exhaust.
    add_wedge(root, Vector3(0, 0.88, -1.72), Vector3(1.72, 0.34, 1.25), paint, Vector3(deg_to_rad(180), 0, 0), "Bonnet")
    add_wedge(root, Vector3(0, 0.92, 1.78), Vector3(1.72, 0.30, 1.05), paint, Vector3.ZERO, "Boot")
    add_box(root, Vector3(0, 1.02, -0.72), Vector3(1.42, 0.28, 0.42), black) # dashboard
    add_torus(root, Vector3(-0.38, 1.12, -0.48), 0.20, 0.25, black, Vector3(deg_to_rad(68), 0, 0)) # steering wheel
    for seat_x in [-0.40, 0.40]:
        add_box(root, Vector3(seat_x, 0.88, 0.12), Vector3(0.58, 0.22, 0.58), mat(Color(0.16, 0.15, 0.18), 0.92))
        add_box(root, Vector3(seat_x, 1.18, 0.42), Vector3(0.58, 0.72, 0.16), mat(Color(0.16, 0.15, 0.18), 0.92), Vector3(deg_to_rad(10), 0, 0))
    add_box(root, Vector3(0, 0.92, 0.92), Vector3(1.38, 0.55, 0.18), mat(Color(0.16, 0.15, 0.18), 0.92)) # rear bench
    for arch_x in [-0.95, 0.95]:
        for arch_z in [-1.48, 1.48]:
            add_torus(root, Vector3(arch_x, 0.43, arch_z), 0.40, 0.50, black, Vector3(0, deg_to_rad(90), 0))
    for slat_i in range(-2, 3):
        add_box(root, Vector3(float(slat_i) * 0.17, 0.72, -2.43), Vector3(0.055, 0.26, 0.035), chrome)
    for light_x in [-0.68, 0.68]:
        add_sphere(root, Vector3(light_x - 0.11, 0.78, -2.45), 0.085, headlight_material, Vector3(1, 1, 0.45))
        add_sphere(root, Vector3(light_x + 0.11, 0.78, -2.45), 0.085, headlight_material, Vector3(1, 1, 0.45))
    add_cylinder(root, Vector3(0.62, 0.28, 2.48), 0.075, 0.34, chrome, Vector3(deg_to_rad(90), 0, 0), 12) # exhaust
    add_label(root, "CUMILLA", Vector3(0, 0.62, 2.49), 42, Color(0.08, 0.12, 0.18), 0.0, 0.006)
    _add_wheel(root, Vector3(-0.88, 0.39, -1.48), 0.39, 0.28, true, wheels, steer_wheels)
    _add_wheel(root, Vector3(0.88, 0.39, -1.48), 0.39, 0.28, true, wheels, steer_wheels)
    _add_wheel(root, Vector3(-0.88, 0.39, 1.48), 0.39, 0.30, false, wheels, steer_wheels)
    _add_wheel(root, Vector3(0.88, 0.39, 1.48), 0.39, 0.30, false, wheels, steer_wheels)
    return {"wheels": wheels, "steer_wheels": steer_wheels, "rider": null}

func _create_vehicle(kind: String, pos: Vector3, heading: float, color: Color, traffic: bool = false, route: Array = [], police: bool = false) -> Dictionary:
    var body := CharacterBody3D.new()
    body.name = ("PoliceCar" if police else kind.capitalize() + "Vehicle")
    body.position = pos
    body.rotation.y = heading
    body.floor_snap_length = 0.55
    body.safe_margin = 0.05
    add_child(body)
    var size := _vehicle_size(kind)
    var cs := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(size.x, size.y, size.z)
    cs.shape = shape
    cs.position.y = size.y * 0.5 + 0.08
    body.add_child(cs)
    var visual := Node3D.new()
    body.add_child(visual)
    var built := _build_vehicle_visual(visual, kind, color, police)
    var v_shadow := add_cylinder(visual, Vector3(0, 0.035, 0), 1.0, 0.018, mat(Color(0, 0, 0, 0.28), 1.0), Vector3.ZERO, 20)
    v_shadow.scale = Vector3(size.x * 0.62, 1.0, size.z * 0.58)
    v_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # One real spotlight per vehicle is too costly; only police/current use is
    # simulated by emissive lamps plus a shared light added when driving.
    var data := {
        "node": body, "visual": visual, "kind": kind, "color": color,
        "heading": heading, "speed": 0.0, "steer": 0.0,
        "traffic": traffic, "police": police, "route": route, "wp": 0,
        "cruise": rng.randf_range(3.8, 5.2) if kind == "rickshaw" else (rng.randf_range(6.0, 8.0) if kind == "bus" else rng.randf_range(7.5, 11.5)),
        "wheels": built["wheels"], "steer_wheels": built["steer_wheels"],
        "rider": built["rider"], "stuck_timer": 0.0
    }
    vehicles.append(data)
    return data

func _spawn_parked_vehicles() -> void:
    _create_vehicle("car", Vector3(10.5, 0.15, -11.5), deg_to_rad(90), Color(0.78, 0.10, 0.12))
    _create_vehicle("bike", Vector3(15.5, 0.15, -10.2), deg_to_rad(90), Color(0.08, 0.30, 0.78))
    _create_vehicle("cng", Vector3(18.5, 0.15, -10.2), deg_to_rad(90), Color(0.05, 0.55, 0.28))
    _create_vehicle("car", Vector3(-38, 0.15, 38.5), deg_to_rad(-90), Color(0.92, 0.92, 0.94))
    _create_vehicle("bike", Vector3(-52, 0.15, 43.5), deg_to_rad(180), Color(0.95, 0.55, 0.08))
    _create_vehicle("car", Vector3(83.5, 0.15, 12), deg_to_rad(0), Color(0.10, 0.48, 0.62))
    _create_vehicle("cng", Vector3(-8, 0.15, 52), deg_to_rad(90), Color(0.05, 0.55, 0.28))
    _create_vehicle("rickshaw", Vector3(20.5, 0.15, -6.5), deg_to_rad(90), Color(0.92, 0.48, 0.08))
    _create_vehicle("rickshaw", Vector3(-44, 0.15, 52), deg_to_rad(-90), Color(0.08, 0.48, 0.34))
    var queue_colors := [Color(0.08, 0.62, 0.34), Color(0.94, 0.48, 0.10), Color(0.16, 0.44, 0.86), Color(0.88, 0.24, 0.42), Color(0.96, 0.78, 0.16), Color(0.42, 0.28, 0.78)]
    for i in 6:
        _create_vehicle("cng", Vector3(94.0 + i * 4.1, 0.55, -4.15), deg_to_rad(-90), queue_colors[i % queue_colors.size()])
    for i in 4:
        _create_vehicle("rickshaw", Vector3(98.0 + i * 4.4, 0.55, 4.35), deg_to_rad(90), queue_colors[(i + 2) % queue_colors.size()])

func _traffic_route(block_center: Vector2) -> Array:
    # Left-hand traffic loop around one city block.
    var x1 := block_center.x - 22.5
    var x2 := block_center.x + 22.5
    var z1 := block_center.y - 22.5
    var z2 := block_center.y + 22.5
    return [
        Vector3(x1 + 3.2, 0, z2 - 3.2),
        Vector3(x2 - 3.2, 0, z2 - 3.2),
        Vector3(x2 - 3.2, 0, z1 + 3.2),
        Vector3(x1 + 3.2, 0, z1 + 3.2)
    ]

func _spawn_traffic() -> void:
    var kinds := ["car", "rickshaw", "cng", "bike", "car", "bus", "cng", "truck", "rickshaw", "car"]
    var colors := [Color(0.86, 0.86, 0.88), Color(0.12, 0.32, 0.72), Color(0.78, 0.14, 0.14), Color(0.10, 0.10, 0.12), Color(0.92, 0.62, 0.10), Color(0.16, 0.58, 0.42), Color(0.55, 0.58, 0.62)]
    var blocks := [Vector2(-22.5, -22.5), Vector2(22.5, 22.5), Vector2(-67.5, -22.5), Vector2(67.5, -22.5), Vector2(-22.5, 67.5), Vector2(67.5, 67.5), Vector2(22.5, -67.5), Vector2(-67.5, 22.5)]
    for i in 18:
        var route := _traffic_route(blocks[i % blocks.size()])
        var wp := i % 4
        var a: Vector3 = route[wp]
        var b: Vector3 = route[(wp + 1) % 4]
        var t := rng.randf_range(0.12, 0.88)
        var pos := a.lerp(b, t) + Vector3(0, 0.15, 0)
        var dir := (b - a).normalized()
        var heading := atan2(-dir.x, -dir.z)
        var kind: String = kinds[i % kinds.size()]
        var v := _create_vehicle(kind, pos, heading, colors[i % colors.size()], true, route, false)
        v["wp"] = (wp + 1) % 4
        v["speed"] = float(v["cruise"]) * 0.75

func _spawn_pedestrians() -> void:
    var shirts := [Color(0.82, 0.22, 0.22), Color(0.14, 0.48, 0.78), Color(0.16, 0.62, 0.36), Color(0.94, 0.68, 0.16), Color(0.58, 0.28, 0.72), Color(0.92, 0.88, 0.82), Color(0.10, 0.58, 0.62)]
    var skins := [Color(0.58, 0.38, 0.24), Color(0.66, 0.45, 0.30), Color(0.50, 0.32, 0.20)]
    for i in 26:
        var cx := float(BLOCK_CENTERS[i % BLOCK_CENTERS.size()])
        var cz := float(BLOCK_CENTERS[(i / 2) % BLOCK_CENTERS.size()])
        if Vector3(cx, 0, cz).distance_to(LAKE_CENTER) < 2.0:
            cz = 22.5
        var r := 17.6
        var route := [Vector3(cx - r, 0, cz + r), Vector3(cx + r, 0, cz + r), Vector3(cx + r, 0, cz - r), Vector3(cx - r, 0, cz - r)]
        var wp := i % 4
        var a: Vector3 = route[wp]
        var b: Vector3 = route[(wp + 1) % 4]
        var pos := a.lerp(b, rng.randf())
        var female := i % 3 == 0
        var ped_style := "bunny" if i % 9 == 0 else ("tattoo" if i % 9 == 4 else ("plaid" if i % 9 == 7 else "casual"))
        var parts: Dictionary
        if ped_style == "bunny":
            parts = _make_character(Color(0.08, 0.08, 0.10), Color(0.09, 0.09, 0.11), skins[i % skins.size()], Color(0.05, 0.04, 0.04), false, "bunny")
        elif ped_style == "tattoo":
            parts = _make_character(skins[i % skins.size()], Color(0.48, 0.74, 0.88), skins[i % skins.size()], Color(0.05, 0.04, 0.04), false, "tattoo")
        elif ped_style == "plaid":
            parts = _make_character(Color(0.94, 0.93, 0.90), Color(0.08, 0.09, 0.11), skins[i % skins.size()], Color(0.04, 0.035, 0.035), true, "plaid")
        else:
            parts = _make_character(shirts[i % shirts.size()], Color(0.14 + (i % 4) * 0.08, 0.16, 0.24), skins[i % skins.size()], Color(0.05, 0.04, 0.04), female)
        var root: Node3D = parts["root"]
        root.position = pos + Vector3(0, 0.12, 0)
        root.scale = Vector3.ONE * rng.randf_range(0.94, 1.04)
        add_child(root)
        var npc_shadow := add_cylinder(root, Vector3(0, 0.035, 0), 0.50, 0.018, mat(Color(0, 0, 0, 0.26), 1.0), Vector3.ZERO, 16)
        npc_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        npcs.append({"node": root, "parts": parts, "route": route, "wp": (wp + 1) % 4, "speed": rng.randf_range(1.25, 2.05), "phase": rng.randf() * TAU, "heading": 0.0})

# ---------------------------------------------------------------- HUD / menu
func _style(bg: Color, radius: int = 14, border: Color = Color(1, 1, 1, 0.22)) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.corner_radius_top_left = radius
    s.corner_radius_top_right = radius
    s.corner_radius_bottom_left = radius
    s.corner_radius_bottom_right = radius
    s.border_color = border
    s.border_width_left = 1
    s.border_width_right = 1
    s.border_width_top = 1
    s.border_width_bottom = 1
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 10
    s.content_margin_bottom = 10
    return s

func _make_label(text: String, size: int, color: Color = Color.WHITE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var label := Label.new()
    label.text = text
    label.horizontal_alignment = align
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
    label.add_theme_constant_override("shadow_offset_x", 2)
    label.add_theme_constant_override("shadow_offset_y", 2)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return label

func _make_button(text: String, min_size: Vector2 = Vector2(92, 58)) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = min_size
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 19)
    b.add_theme_color_override("font_color", Color.WHITE)
    b.add_theme_stylebox_override("normal", _style(Color(0.03, 0.08, 0.13, 0.72), 16))
    b.add_theme_stylebox_override("hover", _style(Color(0.08, 0.22, 0.34, 0.88), 16, Color(1, 0.78, 0.25, 0.8)))
    b.add_theme_stylebox_override("pressed", _style(Color(0.85, 0.48, 0.08, 0.92), 16, Color(1, 1, 1, 0.85)))
    return b

func _place(control: Control, anchor_left: float, anchor_top: float, anchor_right: float, anchor_bottom: float, offsets: Vector4) -> void:
    control.anchor_left = anchor_left
    control.anchor_top = anchor_top
    control.anchor_right = anchor_right
    control.anchor_bottom = anchor_bottom
    control.offset_left = offsets.x
    control.offset_top = offsets.y
    control.offset_right = offsets.z
    control.offset_bottom = offsets.w

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)

    money_label = _make_label("৳ 1,500", 30, Color(0.45, 1.0, 0.55))
    _place(money_label, 0, 0, 0, 0, Vector4(22, 14, 320, 54))
    hud_layer.add_child(money_label)
    status_label = _make_label("❤ 100   ☆☆☆   10:30   Clear", 21)
    _place(status_label, 0, 0, 0, 0, Vector4(22, 52, 430, 86))
    hud_layer.add_child(status_label)

    var mission_panel := PanelContainer.new()
    mission_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.06, 0.10, 0.62), 14))
    _place(mission_panel, 0.5, 0, 0.5, 0, Vector4(-285, 14, 285, 88))
    hud_layer.add_child(mission_panel)
    mission_label = _make_label("MISSION", 20, Color(1, 0.86, 0.42), HORIZONTAL_ALIGNMENT_CENTER)
    mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    mission_panel.add_child(mission_label)

    minimap = Control.new()
    minimap.set_script(load("res://scripts/minimap.gd"))
    _place(minimap, 1, 0, 1, 0, Vector4(-190, 16, -18, 188))
    hud_layer.add_child(minimap)

    prompt_label = _make_label("", 22, Color(1, 0.90, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
    _place(prompt_label, 0.5, 1, 0.5, 1, Vector4(-320, -112, 320, -72))
    hud_layer.add_child(prompt_label)

    dialogue_panel = PanelContainer.new()
    dialogue_panel.add_theme_stylebox_override("panel", _style(Color(0.01, 0.04, 0.07, 0.86), 16, Color(1, 0.78, 0.25, 0.55)))
    _place(dialogue_panel, 0.5, 1, 0.5, 1, Vector4(-430, -205, 430, -118))
    dialogue_panel.visible = false
    hud_layer.add_child(dialogue_panel)
    dialogue_label = _make_label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue_panel.add_child(dialogue_label)

    joystick = Control.new()
    joystick.set_script(load("res://scripts/joystick.gd"))
    _place(joystick, 0, 1, 0, 1, Vector4(18, -238, 238, -18))
    hud_layer.add_child(joystick)

    # Free Fire-style centre crosshair, ammo counter and health bar.
    crosshair_label = _make_label("+", 44, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
    _place(crosshair_label, 0.5, 0.5, 0.5, 0.5, Vector4(-30, -34, 30, 20))
    hud_layer.add_child(crosshair_label)
    ammo_label = _make_label("30 / 90", 26, Color(1, 0.86, 0.42), HORIZONTAL_ALIGNMENT_CENTER)
    _place(ammo_label, 0.5, 1, 0.5, 1, Vector4(-90, -64, 90, -24))
    hud_layer.add_child(ammo_label)
    var hp_bg := ColorRect.new()
    hp_bg.color = Color(0, 0, 0, 0.55)
    _place(hp_bg, 0.5, 1, 0.5, 1, Vector4(-150, -22, 150, -10))
    hud_layer.add_child(hp_bg)
    health_bar = ColorRect.new()
    health_bar.color = Color(0.25, 0.95, 0.45, 0.95)
    _place(health_bar, 0.5, 1, 0.5, 1, Vector4(-148, -20, 148, -12))
    hud_layer.add_child(health_bar)

    # Context action buttons, bottom-right.
    var button_defs := [
        ["fire", "FIRE", Vector4(-172, -258, -24, -110)],
        ["jump", "JUMP", Vector4(-282, -172, -186, -76)],
        ["crouch", "CROUCH", Vector4(-282, -278, -186, -182)],
        ["run", "RUN", Vector4(-172, -96, -76, -16)],
        ["enter", "ENTER", Vector4(-402, -172, -292, -76)],
        ["gas", "GAS", Vector4(-172, -258, -24, -110)],
        ["brake", "BRAKE", Vector4(-282, -172, -186, -76)],
        ["horn", "HORN", Vector4(-282, -278, -186, -182)]
    ]
    for def in button_defs:
        var b := _make_button(str(def[1]), Vector2(100, 68))
        _place(b, 1, 1, 1, 1, def[2])
        hud_layer.add_child(b)
        context_buttons[str(def[0])] = b
    var fire_btn := context_buttons["fire"] as Button
    fire_btn.add_theme_font_size_override("font_size", 30)
    fire_btn.add_theme_stylebox_override("normal", _style(Color(0.72, 0.12, 0.08, 0.78), 70, Color(1, 0.75, 0.35, 0.9)))
    fire_btn.add_theme_stylebox_override("pressed", _style(Color(1.0, 0.32, 0.10, 0.95), 70, Color(1, 1, 1, 0.95)))
    fire_btn.button_down.connect(func() -> void: fire_held = true)
    fire_btn.button_up.connect(func() -> void: fire_held = false)
    (context_buttons["crouch"] as Button).button_down.connect(func() -> void:
        crouch_toggle = not crouch_toggle
        (context_buttons["crouch"] as Button).text = "STAND" if crouch_toggle else "CROUCH"
    )
    (context_buttons["jump"] as Button).button_down.connect(func() -> void: jump_queued = true; crouch_toggle = false)
    (context_buttons["run"] as Button).button_down.connect(func() -> void:
        run_toggle = not run_toggle
        (context_buttons["run"] as Button).text = "RUN ON" if run_toggle else "RUN"
    )
    (context_buttons["enter"] as Button).button_down.connect(func() -> void: interact_queued = true)
    (context_buttons["gas"] as Button).button_down.connect(func() -> void: gas_held = true)
    (context_buttons["gas"] as Button).button_up.connect(func() -> void: gas_held = false)
    (context_buttons["brake"] as Button).button_down.connect(func() -> void: brake_held = true)
    (context_buttons["brake"] as Button).button_up.connect(func() -> void: brake_held = false)
    (context_buttons["horn"] as Button).button_down.connect(func() -> void: _show_dialogue(["📯 Peeep! Cumilla traffic, side dao!"], 1.6))

    quality_button = _make_button("Graphics: Medium", Vector2(190, 46))
    quality_button.add_theme_font_size_override("font_size", 16)
    _place(quality_button, 1, 0, 1, 0, Vector4(-392, 16, -202, 62))
    quality_button.pressed.connect(func() -> void: _apply_quality((quality_index + 1) % 5))
    hud_layer.add_child(quality_button)

    weather_button = _make_button("Weather: Clear", Vector2(180, 46))
    weather_button.add_theme_font_size_override("font_size", 16)
    _place(weather_button, 1, 0, 1, 0, Vector4(-392, 68, -202, 114))
    weather_button.pressed.connect(func() -> void: _cycle_weather())
    hud_layer.add_child(weather_button)

    var pause_button := _make_button("II", Vector2(52, 46))
    _place(pause_button, 0, 0, 0, 0, Vector4(22, 92, 74, 138))
    pause_button.pressed.connect(func() -> void: _toggle_pause())
    hud_layer.add_child(pause_button)

    # --- Control bar: tap CONTROL to tune smooth movement/camera/steering ---
    var control_button := _make_button("🎛 CONTROL", Vector2(150, 46))
    control_button.add_theme_font_size_override("font_size", 16)
    _place(control_button, 0, 0, 0, 0, Vector4(82, 92, 232, 138))
    hud_layer.add_child(control_button)
    control_panel = PanelContainer.new()
    control_panel.add_theme_stylebox_override("panel", _style(Color(0.01, 0.05, 0.09, 0.92), 18, Color(1, 0.72, 0.20, 0.65)))
    _place(control_panel, 0.5, 0.5, 0.5, 0.5, Vector4(-300, -215, 300, 215))
    control_panel.visible = false
    hud_layer.add_child(control_panel)
    var cvbox := VBoxContainer.new()
    cvbox.add_theme_constant_override("separation", 12)
    control_panel.add_child(cvbox)
    cvbox.add_child(_make_label("🎛 CONTROL BAR", 30, Color(1, 0.86, 0.42), HORIZONTAL_ALIGNMENT_CENTER))
    cvbox.add_child(_make_label("Slider টেনে নিজের মতো smooth control সাজাও", 17, Color(0.82, 0.90, 0.96), HORIZONTAL_ALIGNMENT_CENTER))
    _add_control_slider(cvbox, "Camera Sensitivity", cam_sensitivity, func(v: float) -> void: cam_sensitivity = v; _save_game())
    _add_control_slider(cvbox, "Steering Sensitivity", steer_sensitivity, func(v: float) -> void: steer_sensitivity = v; _save_game())
    _add_control_slider(cvbox, "Joystick Sensitivity", joystick_sensitivity, func(v: float) -> void: joystick_sensitivity = v; _save_game())
    var control_row := HBoxContainer.new()
    control_row.alignment = BoxContainer.ALIGNMENT_CENTER
    control_row.add_theme_constant_override("separation", 14)
    cvbox.add_child(control_row)
    var reset_button := _make_button("RESET", Vector2(150, 54))
    reset_button.pressed.connect(func() -> void:
        cam_sensitivity = 1.0
        steer_sensitivity = 1.0
        joystick_sensitivity = 1.0
        _save_game()
        _show_dialogue(["Control reset hoye geche. Panel bondho kore abar khulle slider update dekhba."], 2.2)
    )
    control_row.add_child(reset_button)
    var close_button := _make_button("CLOSE", Vector2(150, 54))
    close_button.pressed.connect(func() -> void: control_panel.visible = false)
    control_row.add_child(close_button)
    control_button.pressed.connect(func() -> void: control_panel.visible = not control_panel.visible)
    outfit_button = _make_button("👕 BUNNY SUIT", Vector2(170, 46))
    outfit_button.add_theme_font_size_override("font_size", 16)
    _place(outfit_button, 0, 0, 0, 0, Vector4(242, 92, 412, 138))
    hud_layer.add_child(outfit_button)
    outfit_button.pressed.connect(func() -> void:
        outfit_index = (outfit_index + 1) % 4
        _apply_outfit()
    )
    outfit_button.text = "👕 " + ["BUNNY SUIT", "TATTOO", "WHITE PLAID", "ARIF"][clampi(outfit_index, 0, 3)]

    _build_menu()
    _refresh_context_buttons()


func _add_control_slider(parent: VBoxContainer, title: String, initial: float, on_change: Callable) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    parent.add_child(row)
    var label := _make_label(title, 19)
    label.custom_minimum_size = Vector2(235, 38)
    row.add_child(label)
    var slider := HSlider.new()
    slider.min_value = 0.45
    slider.max_value = 1.85
    slider.step = 0.05
    slider.value = initial
    slider.custom_minimum_size = Vector2(220, 42)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(slider)
    var value_label := _make_label("%.2fx" % initial, 19, Color(1, 0.86, 0.42), HORIZONTAL_ALIGNMENT_CENTER)
    value_label.custom_minimum_size = Vector2(72, 38)
    row.add_child(value_label)
    slider.value_changed.connect(func(v: float) -> void:
        value_label.text = "%.2fx" % v
        on_change.call(v)
    )

func _build_menu() -> void:
    menu_panel = PanelContainer.new()
    menu_panel.add_theme_stylebox_override("panel", _style(Color(0.01, 0.05, 0.09, 0.90), 24, Color(1, 0.72, 0.20, 0.75)))
    _place(menu_panel, 0.5, 0.5, 0.5, 0.5, Vector4(-360, -285, 360, 285))
    hud_layer.add_child(menu_panel)
    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", 13)
    menu_panel.add_child(vbox)
    var title := _make_label("CUMILLA CITY", 58, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
    vbox.add_child(title)
    var sub := _make_label("Kandirpar  •  Dharmasagar  •  Tomchom Bridge\nOriginal open-world game by XENO", 21, Color(1, 0.82, 0.42), HORIZONTAL_ALIGNMENT_CENTER)
    vbox.add_child(sub)
    var story := _make_label("Arif has returned to Cumilla. One package, three places,\nand the police are already watching...", 20, Color(0.88, 0.93, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
    vbox.add_child(story)
    var play := _make_button("▶  PLAY", Vector2(300, 72))
    play.add_theme_font_size_override("font_size", 30)
    play.pressed.connect(func() -> void: start_game())
    var play_center := CenterContainer.new()
    play_center.add_child(play)
    vbox.add_child(play_center)
    var controls := _make_label("Left joystick: move / steer    Drag right side: camera\nFIRE / JUMP / CROUCH / RUN on right    ENTER: car, bike or CNG\nKeyboard: WASD, Shift run, Space jump, C crouch, E enter/exit", 18, Color(0.78, 0.86, 0.94), HORIZONTAL_ALIGNMENT_CENTER)
    vbox.add_child(controls)
    var note := _make_label("v6 Godot fallback • Infinix NOTE 50S 5G: High/Ultra • Galaxy A07: Medium", 16, Color(0.62, 0.74, 0.84), HORIZONTAL_ALIGNMENT_CENTER)
    vbox.add_child(note)

func start_game() -> void:
    started = true
    paused_game = false
    menu_panel.visible = false
    if mission_index == 0 and dialogue_queue.is_empty():
        _show_dialogue([
            "Arif: Cumilla... onek din por firlam.",
            "Phone: Rafiq Kandirpar market-e opekkha kortese. Taratari asho!"
        ], 3.4)
    _update_mission_hud()

func _toggle_pause() -> void:
    if not started:
        return
    paused_game = not paused_game
    menu_panel.visible = paused_game

func _refresh_context_buttons() -> void:
    var driving := not current_vehicle.is_empty()
    (context_buttons["jump"] as Button).visible = not driving
    (context_buttons["fire"] as Button).visible = not driving
    (context_buttons["crouch"] as Button).visible = not driving
    if driving:
        fire_held = false
    if crosshair_label != null:
        crosshair_label.visible = not driving
    if ammo_label != null:
        ammo_label.visible = not driving
    (context_buttons["run"] as Button).visible = not driving
    (context_buttons["enter"] as Button).visible = true
    (context_buttons["enter"] as Button).text = "EXIT" if driving else "ENTER"
    (context_buttons["gas"] as Button).visible = driving
    (context_buttons["brake"] as Button).visible = driving
    (context_buttons["horn"] as Button).visible = driving

func _show_dialogue(lines: Array, seconds_per_line: float = 3.2) -> void:
    dialogue_queue.clear()
    for line in lines:
        dialogue_queue.append(str(line))
    dialogue_timer = seconds_per_line
    _advance_dialogue()

func _advance_dialogue() -> void:
    if dialogue_queue.is_empty():
        dialogue_panel.visible = false
        dialogue_label.text = ""
        return
    dialogue_label.text = str(dialogue_queue.pop_front())
    dialogue_panel.visible = true

# ---------------------------------------------------------------- missions
func _build_mission_marker() -> void:
    mission_marker = Node3D.new()
    add_child(mission_marker)
    mission_beam_material = mat(Color(1.0, 0.78, 0.10, 0.34), 0.25, 0.0, 1.5)
    add_cylinder(mission_marker, Vector3(0, 4.5, 0), 1.55, 9.0, mission_beam_material, Vector3.ZERO, 24)
    add_cylinder(mission_marker, Vector3(0, 0.18, 0), 2.15, 0.22, mat(Color(1.0, 0.78, 0.10), 0.35, 0.1, 1.2), Vector3.ZERO, 28)
    add_sphere(mission_marker, Vector3(0, 3.0, 0), 0.48, mat(Color(1.0, 0.84, 0.16), 0.25, 0.2, 1.8))
    _place_mission_marker()

func _place_mission_marker() -> void:
    if mission_marker == null:
        return
    if mission_index >= missions.size():
        mission_marker.visible = false
        return
    mission_marker.visible = true
    mission_marker.position = missions[mission_index]["pos"]

func _update_mission_hud() -> void:
    if mission_label == null:
        return
    if mission_index >= missions.size():
        mission_label.text = "STORY COMPLETE ✓\nFree roam Cumilla City"
    else:
        var m: Dictionary = missions[mission_index]
        mission_label.text = "%s\n%s" % [str(m["title"]), str(m["objective"])]

func _check_mission() -> void:
    if mission_index >= missions.size():
        return
    var target: Vector3 = missions[mission_index]["pos"]
    var actor_pos := _actor_position()
    var flat := Vector2(actor_pos.x - target.x, actor_pos.z - target.z)
    if flat.length() > 4.2:
        return
    var m: Dictionary = missions[mission_index]
    money += int(m["reward"])
    mission_index += 1
    _show_dialogue(m["dialogue"], 3.6)
    if mission_index == 2:
        # Mission 3 has just started: police watch the bridge route.
        wanted = maxi(wanted, 2)
        _spawn_police()
    _place_mission_marker()
    _update_mission_hud()
    _save_game()

func _actor_position() -> Vector3:
    if not current_vehicle.is_empty():
        return (current_vehicle["node"] as Node3D).global_position
    return player.global_position

func _actor_heading() -> float:
    if not current_vehicle.is_empty():
        return float(current_vehicle["heading"])
    return player_heading

# ---------------------------------------------------------------- save / quality / weather
func _load_save() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        money = int(cfg.get_value("player", "money", money))
        quality_index = clampi(int(cfg.get_value("settings", "quality", 2)), 0, 4)
        mission_index = clampi(int(cfg.get_value("story", "mission", 0)), 0, missions.size())
        cam_sensitivity = clampf(float(cfg.get_value("controls", "camera", 1.0)), 0.45, 1.85)
        steer_sensitivity = clampf(float(cfg.get_value("controls", "steering", 1.0)), 0.45, 1.85)
        joystick_sensitivity = clampf(float(cfg.get_value("controls", "joystick", 1.0)), 0.45, 1.85)
        outfit_index = clampi(int(cfg.get_value("player", "outfit", 0)), 0, 3)

func _save_game() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("player", "money", money)
    cfg.set_value("settings", "quality", quality_index)
    cfg.set_value("story", "mission", mission_index)
    cfg.set_value("controls", "camera", cam_sensitivity)
    cfg.set_value("controls", "steering", steer_sensitivity)
    cfg.set_value("controls", "joystick", joystick_sensitivity)
    cfg.set_value("player", "outfit", outfit_index)
    cfg.save(SAVE_PATH)

func _apply_quality(index: int) -> void:
    quality_index = clampi(index, 0, 4)
    var vp := get_viewport()
    match quality_index:
        0: # Low: Galaxy A07 safe mode
            vp.scaling_3d_scale = 0.62
            vp.msaa_3d = Viewport.MSAA_DISABLED
            sun.shadow_enabled = false
            environment.glow_enabled = false
            environment.fog_density = 0.0035
            rain.amount = 350
            _set_actor_counts(10, 14)
        1: # Medium: recommended
            vp.scaling_3d_scale = 0.82
            vp.msaa_3d = Viewport.MSAA_DISABLED
            sun.shadow_enabled = true
            sun.directional_shadow_max_distance = 145.0
            environment.glow_enabled = true
            environment.fog_density = 0.0022
            rain.amount = 750
            _set_actor_counts(15, 21)
        2: # High
            vp.scaling_3d_scale = 1.0
            vp.msaa_3d = Viewport.MSAA_2X
            sun.shadow_enabled = true
            sun.directional_shadow_max_distance = 190.0
            environment.glow_enabled = true
            environment.fog_density = 0.0016
            rain.amount = 1100
            _set_actor_counts(18, 26)
        3: # Ultra: Infinix NOTE 50S 5G target
            vp.scaling_3d_scale = 1.0
            vp.msaa_3d = Viewport.MSAA_4X
            sun.shadow_enabled = true
            sun.directional_shadow_max_distance = 260.0
            environment.glow_enabled = true
            environment.fog_density = 0.0011
            rain.amount = 1500
            _set_actor_counts(18, 26)
        4: # Experimental Extreme: maximum detail, may drop FPS
            vp.scaling_3d_scale = 1.0
            vp.msaa_3d = Viewport.MSAA_4X
            sun.shadow_enabled = true
            sun.directional_shadow_max_distance = 340.0
            environment.glow_enabled = true
            environment.fog_density = 0.0008
            rain.amount = 1900
            _set_actor_counts(99, 99)
    if quality_button != null:
        quality_button.text = "Graphics: " + quality_names[quality_index]
    _save_game()

func _set_actor_counts(traffic_visible: int, npc_visible: int) -> void:
    var ti := 0
    for v in vehicles:
        if bool(v["traffic"]):
            (v["node"] as Node3D).visible = ti < traffic_visible
            ti += 1
    for i in npcs.size():
        (npcs[i]["node"] as Node3D).visible = i < npc_visible

func _cycle_weather() -> void:
    weather = "Cloudy" if weather == "Clear" else ("Rain" if weather == "Cloudy" else "Clear")
    weather_timer = 90.0
    _apply_weather()

func _apply_weather() -> void:
    rain.emitting = weather == "Rain"
    if weather_button != null:
        weather_button.text = "Weather: " + weather
    var wet := weather == "Rain"
    for asphalt_mat in _asphalt_materials:
        var am := asphalt_mat as StandardMaterial3D
        am.roughness = 0.24 if wet else 0.94
        am.metallic = 0.38 if wet else 0.0
        am.albedo_color = Color(0.42, 0.44, 0.48) if wet else Color(0.72, 0.72, 0.74)
    if _puddle_material != null:
        _puddle_material.albedo_color.a = 0.72 if wet else 0.20
        _puddle_material.roughness = 0.03 if wet else 0.12
        _puddle_material.emission_energy_multiplier = 0.38 if wet else 0.12
    if _wet_streak_material != null:
        _wet_streak_material.albedo_color.a = 0.34 if wet else 0.05
    match weather:
        "Clear":
            environment.fog_density = 0.0016 if quality_index >= 2 else 0.0022
        "Cloudy":
            environment.fog_density = 0.0032
        "Rain":
            environment.fog_density = 0.0052

func _update_environment(delta: float) -> void:
    if started and not paused_game:
        time_of_day = fmod(time_of_day + delta / 55.0, 24.0) # 1 game hour ~= 55 sec
        weather_timer -= delta
        if weather_timer <= 0.0:
            weather_timer = rng.randf_range(80.0, 130.0)
            weather = ["Clear", "Clear", "Cloudy", "Rain"][rng.randi_range(0, 3)]
            _apply_weather()
    var day_factor := clampf(sin((time_of_day - 6.0) / 12.0 * PI), 0.0, 1.0)
    if time_of_day < 5.5 or time_of_day > 19.0:
        day_factor = 0.0
    var sunset_factor := clampf(1.0 - absf(time_of_day - 18.2) / 1.4, 0.0, 1.0) + clampf(1.0 - absf(time_of_day - 6.2) / 1.2, 0.0, 1.0)
    sunset_factor = clampf(sunset_factor, 0.0, 1.0)
    var cloud_factor := 0.55 if weather == "Cloudy" else (0.35 if weather == "Rain" else 1.0)
    var sun_angle := (time_of_day - 6.0) / 12.0 * PI
    sun.rotation_degrees = Vector3(-rad_to_deg(sin(sun_angle)) * 0.92 - 4.0, -35.0 - cos(sun_angle) * 55.0, 0)
    sun.light_energy = (0.08 + day_factor * 1.22) * cloud_factor
    sun.light_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.52, 0.26), sunset_factor * 0.75)
    environment.ambient_light_energy = (0.22 + day_factor * 0.58) * (0.75 + cloud_factor * 0.25)
    environment.ambient_light_color = Color(0.20, 0.28, 0.48).lerp(Color(0.62, 0.72, 0.86), day_factor)
    sky_material.sky_top_color = Color(0.015, 0.035, 0.10).lerp(Color(0.18, 0.45, 0.85), day_factor)
    sky_material.sky_horizon_color = Color(0.05, 0.08, 0.16).lerp(Color(0.72, 0.84, 0.95), day_factor).lerp(Color(0.98, 0.55, 0.30), sunset_factor * 0.45)
    environment.fog_light_color = sky_material.sky_horizon_color
    lamp_material.emission_energy_multiplier = lerpf(2.4, 0.25, day_factor)
    if _wet_streak_material != null:
        _wet_streak_material.emission_energy_multiplier = lerpf(1.65, 0.28, day_factor) * (1.7 if weather == "Rain" else 0.65)
    headlight_material.emission_energy_multiplier = lerpf(2.6, 0.65, day_factor)
    taillight_material.emission_energy_multiplier = lerpf(2.4, 0.8, day_factor)
    if water_material != null:
        water_material.uv1_offset.x = fmod(elapsed * 0.018, 1.0)
        water_material.uv1_offset.y = fmod(elapsed * 0.011, 1.0)
    for cloud in clouds:
        var c := cloud as Node3D
        c.position.x += delta * 1.15
        if c.position.x > 220.0:
            c.position.x = -220.0
    if rain != null:
        rain.global_position = cam_target + Vector3(0, 24, 0)

# ---------------------------------------------------------------- input / camera
func _unhandled_input(event: InputEvent) -> void:
    if not started or paused_game:
        return
    var vp_size := get_viewport().get_visible_rect().size
    if event is InputEventScreenDrag:
        var drag := event as InputEventScreenDrag
        if drag.position.x > vp_size.x * 0.38:
            cam_yaw -= drag.relative.x * 0.0062 * cam_sensitivity
            cam_pitch = clampf(cam_pitch + drag.relative.y * 0.0048 * cam_sensitivity, 0.08, 1.05)
    elif event is InputEventMouseMotion:
        var motion := event as InputEventMouseMotion
        if (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 or ((motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and motion.position.x > vp_size.x * 0.42):
            cam_yaw -= motion.relative.x * 0.0052 * cam_sensitivity
            cam_pitch = clampf(cam_pitch + motion.relative.y * 0.0042 * cam_sensitivity, 0.08, 1.05)
    elif event is InputEventMouseButton:
        var mb := event as InputEventMouseButton
        if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
            cam_dist = clampf(cam_dist - 0.7, 5.0, 13.0)
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            cam_dist = clampf(cam_dist + 0.7, 5.0, 13.0)
    elif event is InputEventKey:
        var key := event as InputEventKey
        if key.pressed and not key.echo:
            if key.keycode == KEY_SPACE:
                jump_queued = true
            elif key.keycode == KEY_E or key.keycode == KEY_F:
                interact_queued = true
            elif key.keycode == KEY_ESCAPE or key.keycode == KEY_P:
                _toggle_pause()
            elif key.keycode == KEY_C:
                crouch_toggle = not crouch_toggle
            elif key.keycode == KEY_R:
                _reset_actor()

func _input_vector() -> Vector2:
    if test_input_active:
        return Vector2(test_steer, -test_throttle)
    var v := Vector2.ZERO
    if joystick != null:
        v = joystick.get("value") * joystick_sensitivity
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        v.x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        v.x += 1.0
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        v.y -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        v.y += 1.0
    if v.length() < 0.035:
        return Vector2.ZERO
    if v.length() > 1.0:
        v = v.normalized()
    return v

func _update_camera(delta: float) -> void:
    var target := _actor_position() + Vector3(0, 1.25 if (crouch_toggle and current_vehicle.is_empty()) else 1.75, 0)
    var follow := 1.0 if delta >= 1.0 else 1.0 - exp(-delta * 9.0)
    cam_target = cam_target.lerp(target, follow)
    var driving := not current_vehicle.is_empty()
    var desired_dist := cam_dist + (2.6 if driving else 0.0)
    if driving and absf(float(current_vehicle["speed"])) > 4.0:
        # Smooth auto-centre behind the vehicle while driving fast.
        var behind := float(current_vehicle["heading"]) + PI
        cam_yaw = lerp_angle(cam_yaw, behind, 1.0 - exp(-delta * 1.7))
    var offset := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * desired_dist
    var desired := cam_target + offset
    desired.y = maxf(desired.y, 1.15)
    camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-delta * 11.0)) if delta < 1.0 else desired
    camera.look_at(cam_target + Vector3(0, 0.25, 0), Vector3.UP)
    var speed_now := absf(float(current_vehicle["speed"])) if driving else player_speed_now
    camera.fov = lerpf(camera.fov, 62.0 + clampf(speed_now / 30.0, 0.0, 1.0) * 7.0, 1.0 - exp(-delta * 4.0))

# ---------------------------------------------------------------- gameplay
func _physics_process(delta: float) -> void:
    elapsed += delta
    _update_environment(delta)
    if mission_marker != null and mission_marker.visible:
        mission_marker.rotation.y += delta * 0.9
        mission_marker.position.y = sin(elapsed * 2.4) * 0.12
    if not started or paused_game:
        _update_camera(delta)
        _update_hud()
        return

    crash_cooldown = maxf(0.0, crash_cooldown - delta)
    if dialogue_panel.visible:
        dialogue_timer -= delta
        if dialogue_timer <= 0.0:
            dialogue_timer = 3.4
            _advance_dialogue()

    if interact_queued:
        interact_queued = false
        _toggle_vehicle()

    if current_vehicle.is_empty():
        _update_player(delta)
    else:
        _update_driving(delta)
    _update_firing(delta)
    _update_traffic(delta)
    _update_pedestrians(delta)
    _update_streaming(delta)
    _update_police(delta)
    _check_mission()
    _update_camera(delta)
    _update_hud()

func _update_player(delta: float) -> void:
    var input := _input_vector()
    var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
    var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
    var wish := (forward * -input.y + right * input.x)
    var wish_len := wish.length()
    if wish_len > 0.001:
        wish = wish.normalized() * minf(1.0, wish_len)
    var running := (run_toggle or Input.is_key_pressed(KEY_SHIFT) or input.length() > 0.92) and not crouch_toggle
    var max_speed := 2.15 if crouch_toggle else (7.6 if running else 4.35)
    if player_visual != null:
        var target_sy := 0.70 if crouch_toggle else 1.0
        player_visual.scale.y = lerpf(player_visual.scale.y, target_sy, 1.0 - exp(-delta * 12.0))
    var horizontal := Vector3(player.velocity.x, 0, player.velocity.z)
    var blend := 1.0 - exp(-delta * (11.0 if player.is_on_floor() else 4.5))
    horizontal = horizontal.lerp(wish * max_speed, blend)
    player.velocity.x = horizontal.x
    player.velocity.z = horizontal.z
    if player.is_on_floor():
        player.velocity.y = -0.5
        if jump_queued:
            player.velocity.y = 8.6
            jump_queued = false
    else:
        player.velocity.y -= 23.0 * delta
        jump_queued = false
    player.move_and_slide()
    player.position.x = clampf(player.position.x, -CITY_HALF, CITY_HALF)
    player.position.z = clampf(player.position.z, -CITY_HALF, CITY_HALF)
    if player.position.y < -2.0:
        player.position = Vector3(13.5, 1.0, -7.5)
        player.velocity = Vector3.ZERO
    player_speed_now = Vector2(player.velocity.x, player.velocity.z).length()
    if wish_len > 0.08:
        var desired_heading := atan2(-wish.x, -wish.z)
        player_heading = lerp_angle(player_heading, desired_heading, 1.0 - exp(-delta * 13.0))
    player.rotation.y = player_heading
    walk_phase += delta * (4.0 + player_speed_now * 1.55)
    _animate_character(player_parts, player_speed_now, walk_phase, not player.is_on_floor())

func _update_firing(delta: float) -> void:
    fire_cooldown = maxf(0.0, fire_cooldown - delta)
    if reload_timer > 0.0:
        reload_timer -= delta
        if reload_timer <= 0.0:
            ammo = 30
    for i in range(tracers.size() - 1, -1, -1):
        tracers[i]["ttl"] = float(tracers[i]["ttl"]) - delta
        if float(tracers[i]["ttl"]) <= 0.0:
            (tracers[i]["node"] as Node3D).queue_free()
            tracers.remove_at(i)
    if not fire_held or not current_vehicle.is_empty() or fire_cooldown > 0.0 or reload_timer > 0.0:
        return
    if ammo <= 0:
        reload_timer = 1.2
        return
    fire_cooldown = 0.13
    ammo -= 1
    if ammo <= 0:
        reload_timer = 1.2
    player_heading = cam_yaw
    player.rotation.y = player_heading
    var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
    var origin := player.global_position + Vector3(0, 1.05 if crouch_toggle else 1.45, 0) + fwd * 0.55
    var tracer := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.035, 0.035, 16.0)
    tracer.mesh = mesh
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(1.0, 0.72, 0.22)
    tracer.material_override = m
    tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(tracer)
    tracer.global_position = origin + fwd * 8.0
    tracer.rotation.y = player_heading
    tracers.append({"node": tracer, "ttl": 0.07})
    var flash := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.16
    sm.height = 0.32
    flash.mesh = sm
    var fm := StandardMaterial3D.new()
    fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fm.albedo_color = Color(1.0, 0.55, 0.12)
    flash.material_override = fm
    flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(flash)
    flash.global_position = origin + fwd * 0.25
    tracers.append({"node": flash, "ttl": 0.05})

func _nearest_enterable_vehicle() -> Dictionary:
    var best: Dictionary = {}
    var best_dist := 5.0
    for v in vehicles:
        if bool(v["traffic"]) or bool(v["police"]):
            continue
        var node := v["node"] as Node3D
        var d := node.global_position.distance_to(player.global_position)
        if d < best_dist:
            best_dist = d
            best = v
    return best

func _toggle_vehicle() -> void:
    if current_vehicle.is_empty():
        var v := _nearest_enterable_vehicle()
        if v.is_empty():
            _show_dialogue(["Kache kono car, bike ba CNG nai. Parked vehicle-er kache jao."], 2.2)
            return
        current_vehicle = v
        smooth_throttle = 0.0
        smooth_steer_input = 0.0
        player.visible = false
        player.velocity = Vector3.ZERO
        cam_yaw = float(v["heading"]) + PI
        if v["rider"] != null:
            (v["rider"] as Node3D).visible = true
        _show_dialogue(["Vehicle ready. GAS chap dao, joystick diye steer koro."], 2.0)
    else:
        var node := current_vehicle["node"] as CharacterBody3D
        if absf(float(current_vehicle["speed"])) > 2.5:
            _show_dialogue(["Age vehicle thamaw, tarpor EXIT chap dao."], 1.8)
            return
        var side := Vector3(cos(float(current_vehicle["heading"])), 0, -sin(float(current_vehicle["heading"])))
        player.global_position = node.global_position + side * 2.1 + Vector3(0, 0.35, 0)
        player_heading = float(current_vehicle["heading"])
        player.rotation.y = player_heading
        player.visible = true
        if current_vehicle["rider"] != null:
            (current_vehicle["rider"] as Node3D).visible = false
        current_vehicle["speed"] = 0.0
        current_vehicle = {}
        gas_held = false
        brake_held = false
    _refresh_context_buttons()

func _vehicle_limits(kind: String) -> Vector3:
    # max forward m/s, acceleration, steering strength
    match kind:
        "bike":
            return Vector3(31.0, 15.5, 1.65)
        "cng":
            return Vector3(18.5, 9.5, 1.45)
        "rickshaw":
            return Vector3(11.5, 5.8, 1.55)
        "bus":
            return Vector3(20.0, 7.5, 0.82)
        "truck":
            return Vector3(21.0, 8.0, 0.88)
        _:
            return Vector3(29.0, 13.5, 1.35)

func _update_driving(delta: float) -> void:
    var v := current_vehicle
    var node := v["node"] as CharacterBody3D
    var input := _input_vector()
    var throttle := -input.y
    var steer_input := input.x
    if test_input_active:
        throttle = test_throttle
        steer_input = test_steer
    if gas_held:
        throttle = 1.0
    if brake_held:
        throttle = -1.0
    steer_input = clampf(steer_input * steer_sensitivity, -1.0, 1.0)
    smooth_throttle = lerpf(smooth_throttle, throttle, 1.0 - exp(-delta * 7.5))
    smooth_steer_input = lerpf(smooth_steer_input, steer_input, 1.0 - exp(-delta * 9.0))
    throttle = smooth_throttle
    steer_input = smooth_steer_input
    var limits := _vehicle_limits(str(v["kind"]))
    var speed := float(v["speed"])
    if throttle > 0.03:
        speed += limits.y * throttle * delta * (1.0 - clampf(speed / limits.x, 0.0, 0.92))
    elif throttle < -0.03:
        if speed > 0.6:
            speed -= 24.0 * absf(throttle) * delta # brake
        else:
            speed += limits.y * 0.55 * throttle * delta # reverse
    else:
        speed = move_toward(speed, 0.0, (2.2 + absf(speed) * 0.16) * delta)
    speed = clampf(speed, -8.5, limits.x)
    # Smooth steering: fast at low speed, calmer at high speed.
    var target_steer := steer_input * lerpf(0.62, 0.24, clampf(absf(speed) / limits.x, 0.0, 1.0))
    var steer := lerpf(float(v["steer"]), target_steer, 1.0 - exp(-delta * 10.0))
    v["steer"] = steer
    var heading := float(v["heading"])
    if absf(speed) > 0.08:
        heading -= steer * limits.z * clampf(absf(speed) / 7.0, 0.0, 1.0) * signf(speed) * delta
    v["heading"] = heading
    node.rotation.y = heading
    var forward := Vector3(-sin(heading), 0, -cos(heading))
    node.velocity = forward * speed
    if not node.is_on_floor():
        node.velocity.y -= 18.0 * delta
    else:
        node.velocity.y = -1.2
    var before_speed := speed
    node.move_and_slide()
    node.position.x = clampf(node.position.x, -CITY_HALF - 4.0, CITY_HALF + 4.0)
    node.position.z = clampf(node.position.z, -CITY_HALF, CITY_HALF)
    if node.get_slide_collision_count() > 0 and absf(before_speed) > 5.0:
        speed = before_speed * 0.28
        if crash_cooldown <= 0.0:
            crash_cooldown = 1.2
            health = maxf(12.0, health - absf(before_speed) * 0.45)
            wanted = mini(3, wanted + 1)
            _spawn_police()
            _show_dialogue(["💥 Crash! Police alert hoye geche. Wanted level barlo!"], 2.4)
    v["speed"] = speed
    player.global_position = node.global_position + Vector3(0, 0.4, 0)
    _spin_wheels(v, delta)

func _spin_wheels(v: Dictionary, delta: float) -> void:
    var speed := float(v["speed"])
    for wheel in v["wheels"]:
        (wheel as Node3D).rotation.x -= speed * delta / 0.39
    for wheel in v["steer_wheels"]:
        (wheel as Node3D).rotation.y = -float(v["steer"])

func _update_traffic(delta: float) -> void:
    var actor := _actor_position()
    for v in vehicles:
        if not bool(v["traffic"]) or not (v["node"] as Node3D).visible:
            continue
        var node := v["node"] as CharacterBody3D
        var route: Array = v["route"]
        var target: Vector3 = route[int(v["wp"])]
        var to_target := target - node.global_position
        to_target.y = 0
        if to_target.length() < 4.2:
            v["wp"] = (int(v["wp"]) + 1) % route.size()
            target = route[int(v["wp"])]
            to_target = target - node.global_position
            to_target.y = 0
        var desired_heading := atan2(-to_target.x, -to_target.z)
        var heading := lerp_angle(float(v["heading"]), desired_heading, 1.0 - exp(-delta * 2.4))
        v["heading"] = heading
        node.rotation.y = heading
        var forward := Vector3(-sin(heading), 0, -cos(heading))
        var cruise := float(v["cruise"])
        # Brake for the player / current vehicle and nearby traffic ahead.
        var obstacle := false
        var to_actor := actor - node.global_position
        if to_actor.length() < 10.5 and forward.dot(to_actor.normalized()) > 0.72:
            obstacle = true
        if not obstacle:
            for other in vehicles:
                if other == v:
                    continue
                var op := (other["node"] as Node3D).global_position
                var rel := op - node.global_position
                if rel.length() < 8.5 and forward.dot(rel.normalized()) > 0.78:
                    obstacle = true
                    break
        var speed := float(v["speed"])
        speed = move_toward(speed, 0.0 if obstacle else cruise, (16.0 if obstacle else 4.5) * delta)
        v["speed"] = speed
        node.velocity = forward * speed + Vector3(0, -1.2, 0)
        node.move_and_slide()
        v["steer"] = clampf(angle_difference(heading, desired_heading), -0.5, 0.5)
        _spin_wheels(v, delta)

func _update_pedestrians(delta: float) -> void:
    var actor := _actor_position()
    for npc in npcs:
        var root := npc["node"] as Node3D
        if not root.visible:
            continue
        var route: Array = npc["route"]
        var target: Vector3 = route[int(npc["wp"])]
        var to_target := target - root.global_position
        to_target.y = 0
        if to_target.length() < 1.2:
            npc["wp"] = (int(npc["wp"]) + 1) % route.size()
            target = route[int(npc["wp"])]
            to_target = target - root.global_position
            to_target.y = 0
        var dir := to_target.normalized()
        # Step aside if the player/vehicle comes close.
        var away := root.global_position - actor
        away.y = 0
        var speed := float(npc["speed"])
        if away.length() < 3.2:
            dir = (dir + away.normalized() * 1.6).normalized()
            speed *= 1.75
        root.global_position += dir * speed * delta
        root.global_position.y = 0.12
        var desired := atan2(-dir.x, -dir.z)
        npc["heading"] = lerp_angle(float(npc["heading"]), desired, 1.0 - exp(-delta * 8.0))
        root.rotation.y = float(npc["heading"])
        npc["phase"] = float(npc["phase"]) + delta * (5.0 + speed * 2.2)
        _animate_character(npc["parts"], speed, float(npc["phase"]), false)

# ---------------------------------------------------------------- police
func _spawn_police() -> void:
    if wanted <= 0 or not police_vehicle.is_empty():
        return
    var actor := _actor_position()
    var spawn := actor + Vector3(-sin(cam_yaw), 0, -cos(cam_yaw)) * -34.0
    spawn.x = clampf(spawn.x, -125, 125)
    spawn.z = clampf(spawn.z, -125, 125)
    spawn.y = 0.2
    police_vehicle = _create_vehicle("car", spawn, _actor_heading(), Color(0.94, 0.95, 0.97), false, [], true)
    police_vehicle["speed"] = 9.0

func _update_police(delta: float) -> void:
    if wanted <= 0:
        bust_timer = 0.0
        return
    if police_vehicle.is_empty():
        _spawn_police()
        return
    var node := police_vehicle["node"] as CharacterBody3D
    var actor := _actor_position()
    var to_actor := actor - node.global_position
    to_actor.y = 0
    var dist := to_actor.length()
    var desired_heading := atan2(-to_actor.x, -to_actor.z)
    var heading := lerp_angle(float(police_vehicle["heading"]), desired_heading, 1.0 - exp(-delta * 2.8))
    police_vehicle["heading"] = heading
    node.rotation.y = heading
    var max_speed := 24.0 + wanted * 2.2
    var speed := float(police_vehicle["speed"])
    speed = move_toward(speed, max_speed if dist > 5.0 else 0.0, 11.0 * delta)
    police_vehicle["speed"] = speed
    var forward := Vector3(-sin(heading), 0, -cos(heading))
    node.velocity = forward * speed + Vector3(0, -1.2, 0)
    node.move_and_slide()
    police_vehicle["steer"] = clampf(angle_difference(heading, desired_heading), -0.55, 0.55)
    _spin_wheels(police_vehicle, delta)
    # Flashing light bar.
    var visual := police_vehicle["visual"] as Node3D
    var red := visual.get_node_or_null("PoliceRed") as Node3D
    var blue := visual.get_node_or_null("PoliceBlue") as Node3D
    if red != null and blue != null:
        var flash := int(elapsed * 5.0) % 2 == 0
        red.visible = flash
        blue.visible = not flash
    if dist < 5.2:
        bust_timer += delta
        prompt_label.text = "🚓 POLICE! Palao! Busted hote %.0f sec" % ceilf(3.0 - bust_timer)
        if bust_timer >= 3.0:
            _busted()
    else:
        bust_timer = maxf(0.0, bust_timer - delta * 1.5)
    if dist > 95.0:
        evade_timer += delta
        if evade_timer > 9.0:
            evade_timer = 0.0
            wanted = maxi(0, wanted - 1)
            if wanted == 0:
                _remove_police()
                _show_dialogue(["Police hariye geche. Wanted level clear!"], 2.4)
    else:
        evade_timer = 0.0

func _remove_police() -> void:
    if police_vehicle.is_empty():
        return
    var node := police_vehicle["node"] as Node
    vehicles.erase(police_vehicle)
    police_vehicle = {}
    node.queue_free()

func _busted() -> void:
    var fine := mini(money, 500)
    money -= fine
    wanted = 0
    bust_timer = 0.0
    health = 100.0
    if not current_vehicle.is_empty():
        if current_vehicle["rider"] != null:
            (current_vehicle["rider"] as Node3D).visible = false
        current_vehicle["speed"] = 0.0
        current_vehicle = {}
    player.visible = true
    player.global_position = Vector3(13.5, 0.6, -7.5)
    player.velocity = Vector3.ZERO
    cam_yaw = deg_to_rad(145) + PI
    _remove_police()
    _refresh_context_buttons()
    _show_dialogue(["🚓 BUSTED! Police ৳%d fine nilo. Kandirpar theke abar shuru koro." % fine], 3.6)
    _save_game()

func _reset_actor() -> void:
    if current_vehicle.is_empty():
        player.global_position = Vector3(13.5, 0.8, -7.5)
        player.velocity = Vector3.ZERO
    else:
        var node := current_vehicle["node"] as CharacterBody3D
        node.global_position = Vector3(10.5, 0.8, -3.2)
        node.rotation.y = deg_to_rad(90)
        current_vehicle["heading"] = deg_to_rad(90)
        current_vehicle["speed"] = 0.0
    health = 100.0

# ---------------------------------------------------------------- HUD update
func _update_hud() -> void:
    if money_label == null:
        return
    money_label.text = "৳ %s" % _format_money(money)
    var stars := ""
    for i in 3:
        stars += "★" if i < wanted else "☆"
    var hour := int(time_of_day)
    var minute := int((time_of_day - hour) * 60.0)
    var speed_kmh := 0
    if not current_vehicle.is_empty():
        speed_kmh = int(absf(float(current_vehicle["speed"])) * 3.6)
    if ammo_label != null:
        ammo_label.text = "RELOADING..." if reload_timer > 0.0 else "%d / 90" % ammo
    if health_bar != null:
        health_bar.offset_right = -148.0 + 296.0 * clampf(health / 100.0, 0.0, 1.0)
        health_bar.color = Color(0.25, 0.95, 0.45, 0.95) if health > 35.0 else Color(0.95, 0.30, 0.25, 0.95)
    status_label.text = "❤ %d   %s   %02d:%02d   %s%s" % [int(health), stars, hour, minute, weather, ("   %d km/h" % speed_kmh) if not current_vehicle.is_empty() else ""]
    if bust_timer <= 0.0:
        if not current_vehicle.is_empty():
            prompt_label.text = "%s  •  %d km/h  •  EXIT chap diye namo" % [str(current_vehicle["kind"]).to_upper(), speed_kmh]
        else:
            var near := _nearest_enterable_vehicle()
            prompt_label.text = ("ENTER chap dao: " + str(near["kind"]).to_upper()) if not near.is_empty() else ""
    if minimap != null:
        minimap.set("player_pos", _actor_position())
        minimap.set("player_heading", _actor_heading())
        minimap.set("has_mission", mission_index < missions.size())
        if mission_index < missions.size():
            minimap.set("mission_pos", missions[mission_index]["pos"])
        var police_positions: Array = []
        if not police_vehicle.is_empty():
            police_positions.append((police_vehicle["node"] as Node3D).global_position)
        minimap.set("police_positions", police_positions)
        var traffic_positions: Array = []
        for v in vehicles:
            if bool(v["traffic"]) and (v["node"] as Node3D).visible:
                traffic_positions.append((v["node"] as Node3D).global_position)
        minimap.set("traffic_positions", traffic_positions)
        minimap.queue_redraw()

func _format_money(value: int) -> String:
    var s := str(value)
    var out := ""
    while s.length() > 3:
        out = "," + s.substr(s.length() - 3, 3) + out
        s = s.substr(0, s.length() - 3)
    return s + out
