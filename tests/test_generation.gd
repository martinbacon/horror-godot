@tool
extends McpTestSuite

## Deterministic generation and navigation smoke tests.

func suite_name() -> String:
	return "generation"

func test_seeded_rng_is_deterministic() -> void:
	var a := SeededRandom.create(12345)
	var b := SeededRandom.create(12345)
	var c := SeededRandom.create(54321)
	var first_a: float = a.call()
	var first_b: float = b.call()
	var first_c: float = c.call()
	assert_eq(first_a, first_b, "same seed produces same first value")
	assert_ne(first_a, first_c, "different seed changes the stream")
	assert_eq(SeededRandom.stream_seed(7, "layout"), SeededRandom.stream_seed(7, "layout"), "stream seed stable")

func test_generation_config_is_bounded_and_stable() -> void:
	var a := GenerationConfig.resolve(99)
	var b := GenerationConfig.resolve(99)
	assert_eq(a.width, b.width)
	assert_eq(a.depth, b.depth)
	assert_eq(a.style, b.style)
	assert_eq(a.condition, b.condition)
	assert_eq(a.lighting_mood, b.lighting_mood)
	assert_true(a.room_count >= 5 and a.room_count <= 7, "room count bounded")
	assert_true(a.hall_width >= 1.85 and a.hall_width <= 3.1, "hall width bounded")

func test_layout_is_deterministic_and_varies_by_seed() -> void:
	var cfg := GenerationConfig.resolve(12345)
	var a := HouseLayout.generate(0.0, -6.46, 12345, cfg)
	var b := HouseLayout.generate(0.0, -6.46, 12345, cfg)
	var c := HouseLayout.generate(0.0, -6.46, 2468, GenerationConfig.resolve(2468))
	assert_eq(a.rooms.size(), b.rooms.size())
	for i in range(a.rooms.size()):
		assert_eq(str(a.rooms[i]["id"]), str(b.rooms[i]["id"]), "room id stable")
		assert_eq(str(a.rooms[i]["archetype"]), str(b.rooms[i]["archetype"]), "archetype stable")
		assert_true(is_equal_approx(float(a.rooms[i]["bounds"]["x_min"]), float(b.rooms[i]["bounds"]["x_min"])), "bounds stable")
	var signature_a := ""
	var signature_c := ""
	for room in a.rooms:
		signature_a += str(room["id"]) + ":" + str(room["archetype"]) + ";"
	for room in c.rooms:
		signature_c += str(room["id"]) + ":" + str(room["archetype"]) + ";"
	assert_true(signature_a != signature_c or a.rooms.size() != c.rooms.size(), "different seed changes the house")

func test_doors_and_windows_stay_on_wall_spans() -> void:
	for seed_v in [1, 42, 2468, 12345]:
		var layout := HouseLayout.generate(0.0, -6.46, seed_v, GenerationConfig.resolve(seed_v))
		for space in layout.spaces:
			var b: Dictionary = space["bounds"]
			for door in space["doors"]:
				var side := str(door["side"])
				var along := float(door["along"])
				if side == "north" or side == "south":
					assert_true(along > float(b["x_min"]) + 0.5 and along < float(b["x_max"]) - 0.5, "%s door within x span" % str(space["id"]))
				else:
					assert_true(along > float(b["z_min"]) + 0.5 and along < float(b["z_max"]) - 0.5, "%s door within z span" % str(space["id"]))
			for win in space["windows"]:
				var side2 := str(win["side"])
				var along2 := float(win["along"])
				if side2 == "north" or side2 == "south":
					assert_true(along2 > float(b["x_min"]) + 0.6 and along2 < float(b["x_max"]) - 0.6, "%s window within x span" % str(space["id"]))
				else:
					assert_true(along2 > float(b["z_min"]) + 0.6 and along2 < float(b["z_max"]) - 0.6, "%s window within z span" % str(space["id"]))

func test_lighting_profiles_cover_all_archetypes() -> void:
	for archetype in ["living", "bedroom", "study", "dining", "storage", "hallway"]:
		assert_has_key(LightingProfiles.ARCHETYPE_LIGHTING, archetype, "profile for %s" % archetype)
	var base := {"x": 0.0, "y": 2.5, "z": 0.0, "color": Color(1.0, 0.8, 0.5), "intensity": 4.0, "range": 6.0, "kind": "spot", "role": "key", "flicker": "unstable", "shadow": true}
	var resolved := LightingProfiles.resolve_room_light(base, {"mood": "warm", "style": "suburban", "condition": "lived", "safehouse": true, "index": 0, "role": "key", "kind": "spot"})
	assert_eq(str(resolved["flicker"]), "none", "safehouse lights are steady")
	assert_true(float(resolved["intensity"]) > 0.0)
	assert_has_key(resolved, "color")

func test_asset_registry_loads_core_models() -> void:
	for model in ["door_mp_1_loose", "chair_wooden_1", "table_large_3", "bed_1", "sofa_1", "tv_mp_1", "keypad_1", "battery_mp_1", "ceiling_lamp_1_on", "wall_1_plain"]:
		assert_true(AssetLibrary.load_scene(model) != null, "model %s loads" % model)

func test_procedural_house_navigation_and_environment() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for seed_v in [12345, 42, 2468]:
		var holder := Node3D.new()
		tree.root.add_child(holder)
		var level := ProceduralLevel.create(holder, seed_v, 0.0, -6.46, {}, {"north": 0.44, "south": 0.22})
		var nav := NavigationValidator.validate(level)
		var env := level.validate_environment()
		assert_true(bool(nav["ok"]), "seed %d navigation ok: %s" % [seed_v, str(nav["issues"])])
		assert_true(bool(env["ok"]), "seed %d environment ok: %s" % [seed_v, str(env["issues"])])
		assert_true(level.light_count() >= 10, "seed %d has practical lights" % seed_v)
		assert_true(level.pickups.size() >= 2, "seed %d places key and battery" % seed_v)
		holder.free()