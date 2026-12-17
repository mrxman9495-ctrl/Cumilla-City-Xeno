extends SceneTree
## Headless smoke test: city builds, player starts, vehicle driving works,
## traffic/NPCs exist, and the first mission can complete.

func _initialize() -> void:
    var packed := load("res://scenes/main.tscn") as PackedScene
    assert(packed != null, "main scene failed to load")
    var main = packed.instantiate()
    root.add_child(main)
    for i in 12:
        await physics_frame

    assert(main.player != null, "player missing")
    assert(main.building_count >= 35, "too few buildings: %d" % main.building_count)
    assert(main.vehicles.size() >= 24, "too few vehicles: %d" % main.vehicles.size())
    assert(main.npcs.size() >= 20, "too few pedestrians: %d" % main.npcs.size())
    assert(main.tree_count >= 25, "too few trees: %d" % main.tree_count)
    assert(main.lamp_count >= 25, "too few lamps: %d" % main.lamp_count)

    main.mission_index = 0
    main.money = 1500
    main.wanted = 0
    main.start_game()
    for i in 20:
        await physics_frame

    # Walk/turn simulation through the same physics path as touch input.
    var start_pos: Vector3 = main.player.global_position
    main.test_input_active = true
    main.test_throttle = 1.0
    main.test_steer = 0.0
    for i in 45:
        await physics_frame
    main.test_input_active = false
    main.test_throttle = 0.0
    var walked := Vector2(main.player.global_position.x - start_pos.x, main.player.global_position.z - start_pos.z).length()
    assert(walked > 0.8, "player did not move smoothly, walked=%f" % walked)

    # Enter the parked car near Kandirpar and drive it.
    main.player.global_position = Vector3(12.6, 0.5, -11.5)
    main.player.velocity = Vector3.ZERO
    for i in 4:
        await physics_frame
    main._toggle_vehicle()
    assert(not main.current_vehicle.is_empty(), "could not enter vehicle")
    var car_start: Vector3 = (main.current_vehicle["node"] as Node3D).global_position
    main.test_input_active = true
    main.test_throttle = 1.0
    main.test_steer = 0.18
    for i in 150:
        await physics_frame
    main.test_input_active = false
    var car_end: Vector3 = (main.current_vehicle["node"] as Node3D).global_position
    var driven := Vector2(car_end.x - car_start.x, car_end.z - car_start.z).length()
    assert(driven > 6.0, "vehicle did not drive, driven=%f speed=%f" % [driven, float(main.current_vehicle["speed"])])
    main.current_vehicle["speed"] = 0.0
    main._toggle_vehicle()
    assert(main.current_vehicle.is_empty(), "could not exit vehicle")
    assert(main.player.visible, "player not visible after exit")

    # Complete mission 1 by reaching Rafiq's marker.
    main.player.global_position = main.missions[0]["pos"] + Vector3(0, 0.5, 0)
    for i in 8:
        await physics_frame
    assert(main.mission_index == 1, "mission 1 did not complete")
    assert(main.money == 2000, "mission reward wrong: %d" % main.money)

    # v6 HUD: crouch + fire must work through physics path.
    assert(main.context_buttons.has("fire"), "fire button missing")
    assert(main.context_buttons.has("crouch"), "crouch button missing")
    main.crouch_toggle = true
    main.fire_held = true
    for i in 12:
        await physics_frame
    main.fire_held = false
    main.crouch_toggle = false
    assert(main.ammo < 30, "firing did not consume ammo: %d" % main.ammo)

    # Quality + weather switches must not crash.
    for q in 4:
        main._apply_quality(q)
        await physics_frame
    main._apply_quality(1)
    for w in 3:
        main._cycle_weather()
        await physics_frame

    print("CUMILLA_SIM_OK buildings=%d vehicles=%d npcs=%d trees=%d lamps=%d walked=%.2f driven=%.2f mission=%d money=%d" % [
        main.building_count, main.vehicles.size(), main.npcs.size(), main.tree_count, main.lamp_count, walked, driven, main.mission_index, main.money
    ])
    quit(0)
