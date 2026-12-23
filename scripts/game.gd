class_name Game
extends Node3D

## Wires rendering, world, player, audio, interaction, UI and networking.
## The initial safe house is persistent; procedural houses and generated safe
## houses are disposable scene subtrees.

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var world_root: Node3D = $World
@onready var player: PlayerController = $Player
@onready var ui: GameUI = $UI

var environment: Environment
var post_layer: CanvasLayer
var post_rect: ColorRect
var first_room: FirstRoom
var initial_safehouse: Dictionary = {}
var current_safehouse: Dictionary = {}
var level: ProceduralLevel = null
var next_safehouse: ProceduralSafehouse = null
var safehouse_number: int = GameConfig.SAFEHOUSE_START_NUMBER
var safehouse_exit_open: bool = false
var next_safehouse_entry_open: bool = false
var world_epoch: int = 0
var applied_world_epoch: int = -1
var exit_cross_sent: bool = false
var spare_batteries: int = 0
var picked_up: Dictionary = {}
var used_medkits: Dictionary = {}
var interactions: InteractionSystem = InteractionSystem.new()
var audio: AudioManager
var ambient: AmbientAudio
var network: NetworkManager = null
var remote_root: Node3D
var remote_visuals: Dictionary = {}
var started: bool = false
var dead: bool = false
var debug: bool = false
var spectating: bool = false
var spectate_notice: String = ""
var debug_accumulator: float = 0.0
var dev_panel_visible: bool = false
var initial_flicker: float = 1.0
var action_prev: Dictionary = {}

func _ready() -> void:
	_setup_environment()
	_setup_postfx()
	remote_root = Node3D.new()
	remote_root.name = "RemotePlayers"
	add_child(remote_root)
	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	# The baked scene child is an editor-visible preview only; the live room is
	# assembled by FirstRoom below so all gameplay bindings stay dynamic.
	var preview := world_root.get_node_or_null("SafehousePreview")
	if preview != null:
		preview.visible = false
		preview.queue_free()
	first_room = FirstRoom.create(world_root)
	_setup_first_room_crt()
	initial_safehouse = _state_from_first(first_room)
	current_safehouse = initial_safehouse
	safehouse_number = GameConfig.SAFEHOUSE_START_NUMBER
	player.footstep.connect(_on_player_footstep)
	player.flashlight.depleted.connect(_handle_flashlight_depleted)
	_register_initial_ambient()
	_place_player_at_spawn(current_safehouse["spawn"])
	_apply_environment_for_state()
	_rebuild_interactables()
	_connect_ui()
	ui.set_safehouse_number(safehouse_number)
	ui.set_ready()
	ui.show_start_screen(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	player.set_input_active(false)
	update_hud()
	_refresh_debug_panel()

func _connect_ui() -> void:
	ui.start_requested.connect(_handle_start_request)
	ui.host_requested.connect(_handle_host_request)
	ui.join_requested.connect(_handle_join_request)
	ui.dev_generate_requested.connect(_handle_dev_generate)
	ui.dev_teleport_requested.connect(_handle_dev_teleport)
	ui.dev_validate_requested.connect(_handle_dev_validate)
	ui.dev_action_requested.connect(_handle_dev_action)

func _register_initial_ambient() -> void:
	ambient = AmbientAudio.new(audio, first_room.anchors)
	ambient.on_transmission_state_change = func(active: bool): _handle_transmission_state(active)
	ambient.on_transmission_pulse = func(): _handle_transmission_pulse()

func _setup_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = GameConfig.RENDER["clear_color"]
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.39, 0.33)
	environment.ambient_light_energy = 1.6
	environment.fog_enabled = true
	environment.fog_mode = 0
	environment.fog_density = 0.014
	environment.fog_light_color = Color(0.016, 0.014, 0.012)
	environment.fog_light_energy = 0.55
	environment.fog_sky_affect = 0.0
	environment.tonemap_mode = 0
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = false
	environment.ssao_enabled = false
	world_environment.environment = environment

func _setup_postfx() -> void:
	post_layer = CanvasLayer.new()
	post_layer.name = "PostFX"
	post_layer.layer = 1
	add_child(post_layer)
	post_rect = ColorRect.new()
	post_rect.name = "PsxPost"
	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/psx_post.gdshader")
	post_rect.material = mat
	post_layer.add_child(post_rect)

func _setup_first_room_crt() -> void:
	if first_room == null or first_room.builder == null:
		return
	var tv := first_room.builder.prop_root.get_node_or_null("focal_tv")
	if tv == null:
		return
	var static_mat := ShaderMaterial.new()
	static_mat.shader = load("res://shaders/crt_static.gdshader")
	for child in tv.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var mat := mesh.get_active_material(i)
			if mat != null and mat.resource_name.contains("crt_screen"):
				mesh.set_surface_override_material(i, static_mat)

func _state_from_first(room: FirstRoom) -> Dictionary:
	return {
		"kind": "initial",
		"number": room.spawn != null and 1 or 1,
		"config": {"kind": "initial", "number": 1, "seed": 0, "entry_x": 0.0, "entry_z": 0.0},
		"root": room.root,
		"first_room": room,
		"generated": null,
		"builder": room.builder,
		"colliders": room.colliders,
		"spawn": room.spawn,
		"exit_door": room.door,
		"entry_door": {},
		"exit_button_root": room.exit_button_root,
		"exit_button_body": room.exit_button_body,
		"pickups": room.pickups,
		"medkits": room.medkits,
		"entry_inside": {},
		"exit_outside": room.exit_outside,
		"exit_attach_z": room.exit_attach_z,
		"exit_floor_edge_z": room.exit_floor_edge_z,
		"light_rig": null,
		"lighting": room.lighting,
	}

func _state_from_generated(sh: ProceduralSafehouse) -> Dictionary:
	return {
		"kind": "generated",
		"number": int(sh.config.get("number", 1)),
		"config": sh.config.duplicate(true),
		"root": sh.root,
		"first_room": null,
		"generated": sh,
		"builder": sh.builder,
		"colliders": sh.colliders,
		"spawn": sh.spawn,
		"exit_door": sh.exit_door,
		"entry_door": sh.entry_door,
		"exit_button_root": sh.exit_button_root,
		"exit_button_body": sh.exit_button_body,
		"pickups": sh.pickups,
		"medkits": sh.medkits,
		"entry_inside": sh.entry_inside,
		"exit_outside": sh.exit_outside,
		"exit_attach_z": sh.exit_attach_z,
		"exit_floor_edge_z": sh.exit_floor_edge_z,
		"light_rig": sh.light_rig,
		"lighting": null,
	}

func _pressed_edge(action: String) -> bool:
	var down := Input.is_action_pressed(action)
	var prev := bool(action_prev.get(action, false))
	action_prev[action] = down
	return down and not prev

func _process(delta: float) -> void:
	var dt := clampf(delta, 0.001, 0.05)
	if _pressed_edge("dev_debug"):
		debug = not debug
		ui.set_debug_visible(debug)
		_refresh_debug_panel()
	if _pressed_edge("dev_tools"):
		dev_panel_visible = ui.toggle_dev_panel()
		if dev_panel_visible:
			if started and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			player.set_input_active(false)
		elif started and not dead and not spectating and not ui.overlay.visible:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			player.set_input_active(true)
	if _pressed_edge("pause") and started and not dead and not spectating and not ui.overlay.visible:
		_pause_session()
	var active := started and not dead and not spectating and not ui.overlay.visible and not dev_panel_visible
	player.set_input_active(active)
	var spectate_target_id := -1
	if spectating:
		var target := network.get_spectate_state() if network != null else {}
		if not target.is_empty():
			spectate_target_id = int(target.get("id", -1))
			player.set_spectate_pose(Vector3(float(target.get("x", 0.0)), float(target.get("y", 0.0)), float(target.get("z", 0.0))), float(target.get("yaw", 0.0)), float(target.get("pitch", 0.0)))
			var label := network.get_player_label(spectate_target_id)
			var prefix := "SPECTATING" if spectate_notice == "SPECTATING" else "%s // SPECTATING" % spectate_notice
			ui.set_spectating("%s %s" % [prefix, label])
		else:
			ui.set_spectating("%s // WAITING FOR HOST" % spectate_notice)
		ui.set_prompt("")
	elif active:
		player.vitals.update(dt, player.sprinting)
		_handle_item_input()
		player.flashlight.update_flashlight(dt, true)
		if debug:
			if _pressed_edge("dev_hurt"):
				apply_damage(15.0)
			if _pressed_edge("dev_heal"):
				heal_player(25.0)
		var interact_pressed := _pressed_edge("interact")
		var prompt := interactions.update(player.camera, player.get_rid(), interact_pressed)
		ui.set_prompt(prompt)
		_process_triggers()
	else:
		_pressed_edge("interact")
		_pressed_edge("flashlight")
		player.flashlight.update_flashlight(dt, false)
		ui.set_prompt("")
	_update_door_animations(dt)
	_update_remote_visibility(spectate_target_id)
	if network != null:
		network.update(dt, {
			"x": player.global_position.x,
			"y": player.global_position.y,
			"z": player.global_position.z,
			"yaw": player.yaw,
			"pitch": player.pitch,
			"active": started and not dead and not spectating and not ui.overlay.visible,
		})
	_update_lighting(dt)
	var initial_room := str(current_safehouse.get("kind", "initial")) == "initial"
	if ambient != null:
		ambient.update(dt, initial_flicker if initial_room else 1.0)
		ambient.set_spatial_origin(player.global_position.x, player.global_position.z, initial_room)
	update_hud()
	if debug:
		debug_accumulator += dt
		if debug_accumulator >= 0.15:
			debug_accumulator = 0.0
			_refresh_debug_panel()
	if post_rect != null and post_rect.material != null:
		(post_rect.material as ShaderMaterial).set_shader_parameter("time_seconds", Time.get_ticks_msec() * 0.001)

func _process_triggers() -> void:
	var p := player.global_position
	if safehouse_exit_open and (network == null or not network.is_client()):
		var outside: Dictionary = current_safehouse["exit_outside"]
		if p.z < float(outside["z"]) and absf(p.x - float(outside["x"])) <= float(outside["half_width"]):
			_close_safehouse_exit_door()
	if next_safehouse != null and next_safehouse_entry_open:
		var trigger: Dictionary = next_safehouse.entry_inside
		if p.z < float(trigger["z"]) and absf(p.x - float(trigger["x"])) <= float(trigger["half_width"]):
			if network != null and network.is_client():
				if not exit_cross_sent:
					exit_cross_sent = true
					network.send_request("exit-crossed")
			else:
				_enter_next_safehouse(true)

func _update_lighting(dt: float) -> void:
	var p := player.global_position
	if current_safehouse != null and current_safehouse.get("lighting") != null:
		initial_flicker = (current_safehouse["lighting"] as FirstRoomLighting).update_lighting(dt)
	if level != null:
		level.update_lights(p.x, p.z)
		level.update_lighting(dt)
	if next_safehouse != null:
		next_safehouse.update_lights(p.x, p.z)
		next_safehouse.update_lighting(dt)
	if current_safehouse != null and current_safehouse.get("light_rig") != null:
		var rig := current_safehouse["light_rig"] as RoomLightRig
		rig.update_lights(p.x, p.z)
		rig.update_effects(dt)

func _update_door_animations(dt: float) -> void:
	var smoothing := 1.0 - exp(-9.0 * dt)
	_animate_door(current_safehouse.get("exit_door", {}), safehouse_exit_open, smoothing)
	var entry: Dictionary = current_safehouse.get("entry_door", {})
	if not entry.is_empty():
		_animate_door(entry, bool(entry.get("open", false)), smoothing)
	if next_safehouse != null:
		_animate_door(next_safehouse.entry_door, next_safehouse_entry_open, smoothing)
		_animate_door(next_safehouse.exit_door, false, smoothing)

func _animate_door(door: Dictionary, open: bool, smoothing: float) -> void:
	if door.is_empty():
		return
	var leaf = door.get("leaf")
	if leaf == null or not is_instance_valid(leaf):
		return
	var target := 1.0 if open else 0.0
	var progress := float(door.get("progress", 0.0))
	progress += (target - progress) * smoothing
	if absf(target - progress) < 0.001:
		progress = target
	door["progress"] = progress
	(leaf as Node3D).rotation.y = float(door.get("open_angle", 1.48)) * progress

func _set_body_enabled(body: StaticBody3D, enabled: bool) -> void:
	if body != null and is_instance_valid(body):
		body.collision_layer = GameConfig.WORLD_LAYER if enabled else 0

func _set_door_collider(door: Dictionary, enabled: bool) -> void:
	var body = door.get("body")
	if body != null and is_instance_valid(body):
		_set_body_enabled(body as StaticBody3D, enabled)

func _interaction_body_enabled(body: StaticBody3D, enabled: bool) -> void:
	if body != null and is_instance_valid(body):
		body.collision_layer = GameConfig.INTERACTION_LAYER if enabled else 0

func _apply_environment_for_state() -> void:
	if current_safehouse.is_empty():
		return
	if str(current_safehouse.get("kind", "initial")) == "initial":
		environment.ambient_light_color = Color(0.45, 0.39, 0.33)
		environment.ambient_light_energy = 1.6
		environment.fog_density = 0.014
		environment.fog_light_color = Color(0.016, 0.014, 0.012)
		environment.fog_light_energy = 0.55
		return
	var rig: RoomLightRig = level.light_rig if level != null else current_safehouse.get("light_rig")
	if rig != null:
		environment.ambient_light_color = rig.fill_diffuse
		var gain := 2.4 if level != null else 2.8
		environment.ambient_light_energy = clampf(rig.fill_intensity * gain, 0.3, 0.9)
		environment.fog_density = 0.026 if level != null else 0.024
		environment.fog_light_color = Color(0.01, 0.014, 0.018)
		environment.fog_light_energy = 0.5
	if first_room != null and first_room.lighting != null:
		first_room.lighting.set_active(false)

func _place_player_at_spawn(spawn: Dictionary) -> void:
	player.set_spectating(false)
	player.place_at(Vector3(float(spawn.get("x", 0.0)), float(spawn.get("y", 0.0)), float(spawn.get("z", 0.0))), float(spawn.get("yaw", 0.0)))
	player.reset_physics()

func _reset_current_safehouse_items() -> void:
	for pickup in current_safehouse.get("pickups", []):
		var root_node = pickup.get("root")
		if root_node != null and is_instance_valid(root_node):
			(root_node as Node3D).visible = true
		var body = pickup.get("body")
		if body != null and is_instance_valid(body):
			(body as StaticBody3D).collision_layer = GameConfig.INTERACTION_LAYER
	for medkit in current_safehouse.get("medkits", []):
		var root_node2 = medkit.get("root")
		if root_node2 != null and is_instance_valid(root_node2):
			(root_node2 as Node3D).visible = true
		var body2 = medkit.get("body")
		if body2 != null and is_instance_valid(body2):
			(body2 as StaticBody3D).collision_layer = GameConfig.INTERACTION_LAYER

func _disable_entry_door_interaction(state: Dictionary) -> void:
	var entry: Dictionary = state.get("entry_door", {})
	if entry.is_empty():
		return
	var ib = entry.get("interact_body")
	if ib != null and is_instance_valid(ib):
		(ib as StaticBody3D).collision_layer = 0
	entry["interact_body"] = null

func _reset_entry_door(state: Dictionary) -> void:
	var entry: Dictionary = state.get("entry_door", {})
	if entry.is_empty():
		return
	entry["open"] = false
	entry["progress"] = 0.0
	var leaf = entry.get("leaf")
	if leaf != null and is_instance_valid(leaf):
		(leaf as Node3D).rotation.y = 0.0
	_set_door_collider(entry, true)

func _reset_exit_door(state: Dictionary) -> void:
	var exit_d: Dictionary = state.get("exit_door", {})
	if exit_d.is_empty():
		return
	exit_d["open"] = false
	exit_d["progress"] = 0.0
	var leaf = exit_d.get("leaf")
	if leaf != null and is_instance_valid(leaf):
		(leaf as Node3D).rotation.y = 0.0
	_set_door_collider(exit_d, true)

# ---------------------------------------------------------------------------
# Interactions
# ---------------------------------------------------------------------------

func _rebuild_interactables() -> void:
	interactions.clear()
	var st := current_safehouse
	if str(st.get("kind", "initial")) == "initial" and first_room != null and first_room.radio_body != null:
		interactions.register(
			"radio",
			func() -> String: return "SILENCE THE RADIO" if ambient.is_transmitting() else "PLAY TRANSMISSION",
			func(): ambient.toggle_transmission(),
		)
	var button_body = st.get("exit_button_body")
	if button_body != null and is_instance_valid(button_body):
		interactions.register(
			"safehouse_door_button",
			func() -> String: return "PRESS DOOR CONTROL",
			func(): _open_safehouse_exit(),
			func() -> bool: return not safehouse_exit_open and level == null,
		)
	for pickup in st.get("pickups", []):
		_register_pickup(pickup)
	for medkit in st.get("medkits", []):
		_register_medkit(medkit)
	if level != null:
		for pickup in level.pickups:
			_register_pickup(pickup)
		if next_safehouse != null and next_safehouse.entry_door.get("interact_body") != null:
			interactions.register(
				"entry_door_interact",
				func() -> String: return "UNLOCK EXIT DOOR" if player.inventory.count("key") > 0 else "LOCKED // FIND KEY",
				func(): _interact_level_exit_door(),
				func() -> bool: return not next_safehouse_entry_open,
			)

func _register_pickup(pickup: Dictionary) -> void:
	var id := str(pickup.get("id", ""))
	if id.is_empty():
		return
	var item_id := str(pickup.get("item_id", "battery"))
	var root_node = pickup.get("root")
	var body = pickup.get("body")
	if item_id == "battery":
		interactions.register(
			id,
			func() -> String: return "TAKE SPARE BATTERY",
			func(): _collect_pickup(id, root_node, body, "battery"),
			func() -> bool: return not picked_up.has(id),
		)
	else:
		var label := str(Inventory.ITEM_LABELS.get(item_id, item_id.to_upper()))
		interactions.register(
			id,
			func() -> String: return ("TAKE %s" % label) if player.inventory.can_add(item_id) else "INVENTORY FULL",
			func(): _collect_pickup(id, root_node, body, item_id),
			func() -> bool: return not picked_up.has(id),
		)

func _collect_pickup(id: String, root_node: Variant, body: Variant, item_id: String) -> void:
	if picked_up.has(id):
		return
	if item_id == "battery":
		picked_up[id] = true
		if root_node != null and is_instance_valid(root_node):
			(root_node as Node3D).visible = false
		if body != null and is_instance_valid(body):
			(body as StaticBody3D).collision_layer = 0
		spare_batteries += 1
		audio.play("uiClick", {"volume": 0.45, "restart": true})
		ui.show_subtitle("SPARE BATTERY TAKEN // %d" % spare_batteries, 1600)
		return
	if not player.inventory.add(item_id):
		ui.show_subtitle("INVENTORY FULL.", 1600)
		return
	picked_up[id] = true
	if root_node != null and is_instance_valid(root_node):
		(root_node as Node3D).visible = false
	if body != null and is_instance_valid(body):
		(body as StaticBody3D).collision_layer = 0
	audio.play("uiClick", {"volume": 0.45, "restart": true})
	ui.show_subtitle("TAKEN: %s" % str(Inventory.ITEM_LABELS.get(item_id, item_id.to_upper())), 1600)

func _register_medkit(medkit: Dictionary) -> void:
	var id := str(medkit.get("id", ""))
	if id.is_empty():
		return
	var root_node = medkit.get("root")
	var body = medkit.get("body")
	interactions.register(
		id,
		func() -> String: return "VITALS ARE FULL" if player.vitals.hp >= player.vitals.max_hp else "USE FIRST AID KIT",
		func(): _use_medkit(id, root_node, body),
		func() -> bool: return not used_medkits.has(id),
	)

func _use_medkit(id: String, root_node: Variant, body: Variant) -> void:
	if used_medkits.has(id):
		return
	if player.vitals.hp >= player.vitals.max_hp:
		ui.show_subtitle("VITALS ARE ALREADY FULL.", 1500)
		return
	var healed := player.vitals.heal(float(GameConfig.VITALS["medkit_heal"]))
	if healed > 0.0:
		used_medkits[id] = true
		if root_node != null and is_instance_valid(root_node):
			(root_node as Node3D).visible = false
		if body != null and is_instance_valid(body):
			(body as StaticBody3D).collision_layer = 0
		audio.play("uiClick", {"volume": 0.5, "restart": true})
		ui.show_subtitle("FIRST AID USED // +%d VITALS" % int(round(healed)), 1800)

func _interact_level_exit_door() -> void:
	if next_safehouse == null or next_safehouse_entry_open:
		return
	if not player.inventory.consume("key"):
		ui.show_subtitle("THE EXIT IS LOCKED. FIND THE KEY.", 2200)
		return
	if network != null and network.is_client():
		network.send_request("unlock-exit")
		ui.show_subtitle("REQUESTING EXIT UNLOCK...", 1600)
		return
	_open_level_exit_door()

# ---------------------------------------------------------------------------
# Progression
# ---------------------------------------------------------------------------

func _open_safehouse_exit() -> void:
	if network != null and network.is_client():
		network.send_request("open-door")
		ui.show_subtitle("REQUESTING DOOR RELEASE...", 1600)
		return
	if safehouse_exit_open or level != null:
		return
	safehouse_exit_open = true
	var exit_d: Dictionary = current_safehouse["exit_door"]
	exit_d["open"] = true
	_set_door_collider(exit_d, false)
	_generate_level()
	var outside: Dictionary = current_safehouse["exit_outside"]
	audio.play("oneRustyGate", {
		"volume": 0.55,
		"position": Vector3(float(outside["x"]), 1.5, float(outside["z"]) + 0.72),
		"restart": true,
	})
	ui.show_subtitle("DOOR LOCK RELEASED // SECTOR GENERATING", 2400)

func _generate_level() -> void:
	_destroy_level_and_next()
	var origin_x := float(current_safehouse["exit_outside"]["x"])
	var origin_z := float(current_safehouse["exit_attach_z"])
	var seed_v := random_seed()
	var bridges := {
		"north": maxf(0.02, float(current_safehouse["exit_floor_edge_z"]) - float(current_safehouse["exit_attach_z"])),
		"south": float(GameConfig.PROCEDURAL["attachment_offset"]),
	}
	level = ProceduralLevel.create(world_root, seed_v, origin_x, origin_z, {}, bridges)
	var next_config := {
		"kind": "generated",
		"number": safehouse_number + 1,
		"seed": random_seed(),
		"entry_x": level.exit_x,
		"entry_z": level.exit_z - float(GameConfig.PROCEDURAL["attachment_offset"]),
	}
	next_safehouse = ProceduralSafehouse.create(world_root, next_config)
	if next_safehouse != null:
		_set_door_collider(next_safehouse.entry_door, true)
		_set_door_collider(next_safehouse.exit_door, true)
	world_epoch += 1
	exit_cross_sent = false
	_rebuild_interactables()
	_apply_environment_for_state()
	if ui.dev_panel.visible:
		ui.update_dev_rooms(level.layout.rooms)
	_publish_world(false)

func random_seed() -> int:
	var s := randi() & 0x7fffffff
	return s if s != 0 else 0x1e3779b9

func _destroy_level_and_next() -> void:
	if level != null:
		level.dispose()
		level = null
	if next_safehouse != null:
		next_safehouse.dispose()
		next_safehouse = null
	next_safehouse_entry_open = false
	exit_cross_sent = false

func _close_safehouse_exit_door() -> void:
	if not safehouse_exit_open:
		return
	safehouse_exit_open = false
	var exit_d: Dictionary = current_safehouse["exit_door"]
	exit_d["open"] = false
	_set_door_collider(exit_d, true)
	_publish_world(false)
	var outside: Dictionary = current_safehouse["exit_outside"]
	audio.play("oneRustyGate", {
		"volume": 0.45,
		"position": Vector3(float(outside["x"]), 1.4, float(outside["z"]) + 0.72),
		"restart": true,
	})

func _open_level_exit_door() -> void:
	if level == null or next_safehouse == null or next_safehouse_entry_open:
		return
	next_safehouse_entry_open = true
	var entry: Dictionary = next_safehouse.entry_door
	entry["open"] = true
	_set_door_collider(entry, false)
	exit_cross_sent = false
	_publish_world(false)
	var trigger: Dictionary = next_safehouse.entry_inside
	audio.play("oneRustyGate", {
		"volume": 0.6,
		"position": Vector3(float(trigger["x"]), 1.2, float(trigger["z"]) + 0.72),
		"restart": true,
	})
	ui.show_subtitle("KEY ACCEPTED // EXIT UNLOCKED", 2400)

func _enter_next_safehouse(host_crossed: bool) -> void:
	if next_safehouse == null:
		return
	var entered := next_safehouse
	var old_safehouse := current_safehouse
	var old_level := level
	next_safehouse = null
	level = null
	safehouse_exit_open = false
	next_safehouse_entry_open = false
	if old_level != null:
		old_level.dispose()
	entered.entry_door["open"] = false
	entered.entry_door["progress"] = 0.0
	var entry_leaf = entered.entry_door.get("leaf")
	if entry_leaf != null and is_instance_valid(entry_leaf):
		(entry_leaf as Node3D).rotation.y = 0.0
	_set_door_collider(entered.entry_door, true)
	_set_door_collider(entered.exit_door, true)
	entered.exit_door["open"] = false
	entered.exit_door["progress"] = 0.0
	var exit_leaf = entered.exit_door.get("leaf")
	if exit_leaf != null and is_instance_valid(exit_leaf):
		(exit_leaf as Node3D).rotation.y = 0.0
	current_safehouse = _state_from_generated(entered)
	_disable_entry_door_interaction(current_safehouse)
	safehouse_number = entered.config.number
	if str(old_safehouse.get("kind", "initial")) == "generated" and old_safehouse.get("generated") != null:
		(old_safehouse["generated"] as ProceduralSafehouse).dispose()
	dead = false
	player.vitals.stamina = player.vitals.max_stamina
	player.vitals.exhausted = false
	player.vitals.dead = false
	player.inventory.reset()
	picked_up.clear()
	used_medkits.clear()
	_reset_current_safehouse_items()
	ambient.reset()
	world_epoch += 1
	exit_cross_sent = false
	if not host_crossed:
		_place_player_at_spawn(current_safehouse["spawn"])
		ui.flash_transition()
	ui.hide_subtitle()
	ui.set_prompt("")
	ui.set_safehouse_number(safehouse_number)
	ui.show_subtitle("SAFE HOUSE %02d // RESTING" % safehouse_number, 2600)
	_apply_environment_for_state()
	_rebuild_interactables()
	update_hud()
	_publish_world(true)

func _reset_to_current_safehouse(full_reset: bool) -> void:
	_destroy_level_and_next()
	safehouse_exit_open = false
	_reset_exit_door(current_safehouse)
	_reset_entry_door(current_safehouse)
	_disable_entry_door_interaction(current_safehouse)
	dead = false
	world_epoch += 1
	exit_cross_sent = false
	_place_player_at_spawn(current_safehouse["spawn"])
	if full_reset:
		player.vitals.reset()
		player.flashlight.reset()
		spare_batteries = 0
	else:
		player.vitals.stamina = player.vitals.max_stamina
		player.vitals.exhausted = false
		player.vitals.dead = false
	player.inventory.reset()
	picked_up.clear()
	used_medkits.clear()
	_reset_current_safehouse_items()
	ambient.reset()
	if str(current_safehouse.get("kind", "initial")) == "initial" and first_room != null:
		first_room.lighting.reset()
	_apply_environment_for_state()
	ui.hide_subtitle()
	ui.set_prompt("")
	ui.set_safehouse_number(safehouse_number)
	ui.flash_transition()
	_rebuild_interactables()
	update_hud()
	_publish_world(true)

func _replace_current_safehouse(config: Dictionary) -> void:
	var old := current_safehouse
	if str(old.get("kind", "initial")) == "generated" and old.get("generated") != null:
		(old["generated"] as ProceduralSafehouse).dispose()
	if str(config.get("kind", "initial")) == "initial":
		current_safehouse = initial_safehouse
	else:
		var sh := ProceduralSafehouse.create(world_root, config)
		current_safehouse = _state_from_generated(sh)
		_disable_entry_door_interaction(current_safehouse)
	safehouse_number = int(current_safehouse.get("number", 1))
	_reset_exit_door(current_safehouse)
	_reset_entry_door(current_safehouse)
	player.inventory.reset()
	picked_up.clear()
	used_medkits.clear()
	_reset_current_safehouse_items()
	_apply_environment_for_state()

# ---------------------------------------------------------------------------
# Session start / pause / death
# ---------------------------------------------------------------------------

func _handle_start_request() -> void:
	if player == null:
		return
	if dead:
		_reset_to_current_safehouse(true)
		dead = false
		ui.show_subtitle("SAFE HOUSE %02d // RESTORED" % safehouse_number, 2400)
	audio.start()
	audio.set_global_volume(float(GameConfig.AUDIO["master_volume"]))
	ambient.set_paused(false)
	if not started:
		ambient.play_ui_click()
	started = true
	dead = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	ui.hide_overlay()
	player.set_input_active(true)

func _pause_session() -> void:
	if not started or dead or spectating:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	audio.set_global_volume(float(GameConfig.AUDIO["master_volume"]) * 0.35)
	ambient.set_paused(true)
	ui.set_prompt("")
	ui.hide_subtitle()
	ui.show_pause_screen()
	player.set_input_active(false)

func _handle_host_request() -> void:
	if network != null:
		_teardown_network()
	network = NetworkManager.new()
	network.name = "Network"
	_connect_network()
	add_child(network)
	network.host()
	network.set_world_state(_get_world_state())

func _handle_join_request(code: String) -> void:
	if network != null:
		_teardown_network()
	network = NetworkManager.new()
	network.name = "Network"
	_connect_network()
	add_child(network)
	network.join(code)

func _connect_network() -> void:
	network.status_changed.connect(func(text: String): ui.set_network_status(text))
	network.world_received.connect(_apply_remote_world)
	network.spawn_allowed.connect(_handle_network_allow_spawn)
	network.player_state.connect(_upsert_remote_player)
	network.player_left.connect(_remove_remote_player)
	network.client_request.connect(_handle_client_request)
	network.disconnected.connect(_handle_network_disconnected)

func _teardown_network() -> void:
	if network != null:
		network.dispose()
		network.queue_free()
		network = null
	_clear_remote_players()
	if spectating:
		_leave_spectator()

func _handle_network_disconnected() -> void:
	_clear_remote_players()
	ui.set_network_status("HOST DISCONNECTED // LOCAL MODE")
	if spectating:
		_leave_spectator()

func _handle_client_request(request: Dictionary) -> void:
	if network == null or not network.is_host():
		return
	var type := str(request.get("type", ""))
	if type == "open-door":
		if not safehouse_exit_open and level == null:
			_open_safehouse_exit()
	elif type == "unlock-exit":
		if level != null and not next_safehouse_entry_open:
			_open_level_exit_door()
	elif type == "exit-crossed" and level != null and next_safehouse_entry_open:
		_enter_next_safehouse(false)

func _handle_network_allow_spawn(allow: bool) -> void:
	if network == null or not network.is_client():
		return
	if allow:
		if spectating:
			_leave_spectator()
		_place_client_at_safehouse_spawn()
		ui.show_subtitle("SPAWNED IN SAFE HOUSE", 1800)
	elif not spectating:
		_enter_spectator("SPECTATING")

func _place_client_at_safehouse_spawn() -> void:
	var id := network.get_local_id() if network != null else 0
	var offsets := [-1.35, 1.35, -2.2, 2.2]
	var spawn: Dictionary = current_safehouse["spawn"]
	var x := float(spawn.get("x", 0.0)) + float(offsets[absi(id) % offsets.size()])
	player.place_at(Vector3(x, float(spawn.get("y", 0.0)), float(spawn.get("z", 0.0))), float(spawn.get("yaw", PI)))

func _enter_spectator(notice: String) -> void:
	if spectating:
		spectate_notice = notice
		return
	spectating = true
	spectate_notice = notice
	player.set_spectating(true)
	player.flashlight.set_enabled(false)
	ui.set_prompt("")
	ui.set_spectating("%s // WAITING FOR HOST" % notice)
	ui.hud.visible = started and not ui.overlay.visible

func _leave_spectator() -> void:
	if not spectating:
		return
	spectating = false
	spectate_notice = ""
	player.set_spectating(false)
	if player.vitals.dead or player.vitals.hp <= 0.0:
		player.vitals.reset()
	else:
		player.vitals.stamina = player.vitals.max_stamina
		player.vitals.exhausted = false
		player.vitals.dead = false
	dead = false
	player.reset_physics()
	ui.set_spectating("")
	ui.set_prompt("")
	ui.hud.visible = started and not ui.overlay.visible

func _same_safehouse_config(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return str(a.get("kind", "")) == str(b.get("kind", "")) \
		and int(a.get("number", 0)) == int(b.get("number", 0)) \
		and int(a.get("seed", 0)) == int(b.get("seed", 0)) \
		and is_equal_approx(float(a.get("entry_x", 0.0)), float(b.get("entry_x", 0.0))) \
		and is_equal_approx(float(a.get("entry_z", 0.0)), float(b.get("entry_z", 0.0)))

func _get_world_state() -> Dictionary:
	return {
		"safehouse_number": safehouse_number,
		"safehouse": current_safehouse.get("config", {}).duplicate(true),
		"phase": "level" if level != null else "safehouse",
		"seed": level.seed_value if level != null else 0,
		"level_origin_x": level.origin_x if level != null else 0.0,
		"level_origin_z": level.origin_z if level != null else 0.0,
		"next_safehouse": next_safehouse.config.duplicate(true) if next_safehouse != null else {},
		"safehouse_door_open": safehouse_exit_open,
		"level_exit_door_open": next_safehouse_entry_open,
		"epoch": world_epoch,
	}

func _publish_world(broadcast_spawn: bool) -> void:
	if network == null or not network.is_host():
		return
	network.set_world_state(_get_world_state())
	if broadcast_spawn:
		network.broadcast_spawn()

func _apply_remote_world(world: Dictionary) -> void:
	if network == null or not network.is_client():
		return
	var epoch := int(world.get("epoch", 0))
	var epoch_changed := epoch != applied_world_epoch
	applied_world_epoch = epoch
	safehouse_number = int(world.get("safehouse_number", 1))
	ui.set_safehouse_number(safehouse_number)
	var safehouse_cfg: Dictionary = world.get("safehouse", {})
	var safehouse_changed := not _same_safehouse_config(current_safehouse.get("config", {}), safehouse_cfg)
	var structure_changed := false
	if safehouse_changed:
		_replace_current_safehouse(safehouse_cfg)
		_destroy_level_and_next()
		safehouse_exit_open = false
		next_safehouse_entry_open = false
		exit_cross_sent = false
		ui.flash_transition()
		ui.show_subtitle("SAFE HOUSE %02d // RESTING" % safehouse_number, 2400)
		if spectating or player.vitals.dead:
			player.vitals.reset()
			player.flashlight.reset()
			spare_batteries = 0
		else:
			player.vitals.stamina = player.vitals.max_stamina
			player.vitals.exhausted = false
			_place_player_at_spawn(current_safehouse["spawn"])
		ambient.reset()
		structure_changed = true
	if str(world.get("phase", "safehouse")) == "level" and int(world.get("seed", 0)) != 0:
		var seed_v := int(world["seed"])
		var ox := float(world.get("level_origin_x", 0.0))
		var oz := float(world.get("level_origin_z", 0.0))
		var mismatch := level == null or level.seed_value != seed_v or not is_equal_approx(level.origin_x, ox) or not is_equal_approx(level.origin_z, oz)
		if mismatch:
			if level != null:
				level.dispose()
				level = null
			level = ProceduralLevel.create(world_root, seed_v, ox, oz, {}, {"north": 0.44, "south": 0.22})
			exit_cross_sent = false
			structure_changed = true
		var next_cfg: Dictionary = world.get("next_safehouse", {})
		var next_mismatch := false
		if next_cfg.is_empty():
			next_mismatch = next_safehouse != null
		else:
			next_mismatch = next_safehouse == null or not _same_safehouse_config(next_safehouse.config, next_cfg)
		if next_mismatch:
			if next_safehouse != null:
				next_safehouse.dispose()
				next_safehouse = null
			if not next_cfg.is_empty():
				next_safehouse = ProceduralSafehouse.create(world_root, next_cfg)
			exit_cross_sent = false
			structure_changed = true
	elif level != null or next_safehouse != null:
		_destroy_level_and_next()
		structure_changed = true
	if not safehouse_changed and epoch_changed and str(world.get("phase", "safehouse")) == "safehouse":
		_destroy_level_and_next()
		safehouse_exit_open = false
		next_safehouse_entry_open = false
		_reset_exit_door(current_safehouse)
		_reset_entry_door(current_safehouse)
		player.inventory.reset()
		picked_up.clear()
		used_medkits.clear()
		_reset_current_safehouse_items()
		structure_changed = true
	safehouse_exit_open = bool(world.get("safehouse_door_open", false))
	var exit_d: Dictionary = current_safehouse.get("exit_door", {})
	exit_d["open"] = safehouse_exit_open
	_set_door_collider(exit_d, not safehouse_exit_open)
	next_safehouse_entry_open = next_safehouse != null and bool(world.get("level_exit_door_open", false))
	if next_safehouse != null:
		next_safehouse.entry_door["open"] = next_safehouse_entry_open
		_set_door_collider(next_safehouse.entry_door, not next_safehouse_entry_open)
	if not bool(world.get("level_exit_door_open", false)):
		exit_cross_sent = false
	if str(world.get("phase", "safehouse")) == "level":
		if not spectating:
			_enter_spectator("SPECTATING")
	else:
		if spectating:
			_leave_spectator()
		if structure_changed or safehouse_changed:
			_place_client_at_safehouse_spawn()
	_apply_environment_for_state()
	if structure_changed:
		_rebuild_interactables()
	update_hud()

func _upsert_remote_player(player_state: Dictionary) -> void:
	var id := int(player_state.get("id", 0))
	if id == 0 or (network != null and id == network.get_local_id()):
		return
	var node: Node3D
	if remote_visuals.has(id):
		node = remote_visuals[id]
	else:
		node = Node3D.new()
		node.name = "Remote_%d" % id
		var mesh := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.3
		capsule.height = 1.7
		mesh.mesh = capsule
		mesh.position = Vector3(0, 0.85, 0)
		mesh.material_override = AssetLibrary.make_color_material(Color(0.19, 0.21, 0.24), false, 0.9)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mesh)
		remote_root.add_child(node)
		remote_visuals[id] = node
	node.position = Vector3(float(player_state.get("x", 0.0)), float(player_state.get("y", 0.0)), float(player_state.get("z", 0.0)))
	node.rotation.y = PI + float(player_state.get("yaw", 0.0))
	node.set_meta("active", bool(player_state.get("active", false)))

func _remove_remote_player(id: int) -> void:
	if remote_visuals.has(id):
		var node: Node3D = remote_visuals[id]
		if is_instance_valid(node):
			node.queue_free()
		remote_visuals.erase(id)

func _clear_remote_players() -> void:
	for id in remote_visuals:
		var node: Node3D = remote_visuals[id]
		if is_instance_valid(node):
			node.queue_free()
	remote_visuals.clear()

func _update_remote_visibility(spectate_target_id: int) -> void:
	if remote_visuals.is_empty():
		return
	var target := int(spectate_target_id)
	for id in remote_visuals:
		var node: Node3D = remote_visuals[id]
		if not is_instance_valid(node):
			continue
		var is_active := bool(node.get_meta("active", false))
		node.visible = is_active and (not spectating or int(id) != target)

# ---------------------------------------------------------------------------
# Items / damage / status
# ---------------------------------------------------------------------------

func _handle_item_input() -> void:
	if not _pressed_edge("flashlight"):
		return
	if player.flashlight.battery <= 0.0:
		if spare_batteries <= 0:
			ui.show_subtitle("NO SPARE BATTERY.", 1500)
			return
		spare_batteries -= 1
		player.flashlight.recharge(float(GameConfig.FLASHLIGHT["battery_refill_amount"]))
		player.flashlight.set_enabled(true)
		audio.play("switchClick", {"volume": 0.45, "restart": true})
		ui.show_subtitle("BATTERY SWAPPED // %d LEFT" % spare_batteries, 1600)
		return
	if player.flashlight.toggle():
		audio.play("switchClick", {"volume": 0.35, "restart": true})

func apply_damage(amount: float) -> void:
	if dead or not started:
		return
	var dealt := player.vitals.apply_damage(amount)
	if dealt <= 0.0:
		return
	ui.pulse_damage()
	audio.play("oneImpact10", {"volume": 0.42, "rate": 0.72, "position": player.global_position, "restart": true})
	if player.vitals.dead:
		_handle_death()

func heal_player(amount: float) -> void:
	var healed := player.vitals.heal(amount)
	if healed > 0.0:
		ui.show_subtitle("DEBUG HEAL // +%d VITALS" % int(round(healed)), 1200)

func _handle_flashlight_depleted() -> void:
	ui.show_subtitle(
		"FLASHLIGHT DEAD // PRESS F TO SWAP BATTERY" if spare_batteries > 0 else "FLASHLIGHT DEAD // NO SPARE BATTERY",
		2000,
	)
	audio.play("switchClick", {"volume": 0.35, "restart": true})

func _handle_death() -> void:
	if dead:
		return
	if network != null and network.is_client():
		if level == null:
			player.vitals.reset()
			_place_client_at_safehouse_spawn()
			ui.flash_transition()
			ui.show_subtitle("RESPAWNED IN SAFE HOUSE", 1800)
			return
		_enter_spectator("YOU DIED")
		return
	if network != null and network.is_host():
		_reset_to_current_safehouse(true)
		ui.show_subtitle("SAFE HOUSE %02d // REBOOTED" % safehouse_number, 2400)
		return
	dead = true
	player.flashlight.set_enabled(false)
	ambient.set_paused(true)
	ui.set_prompt("")
	ui.hide_subtitle()
	ui.show_death_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	player.set_input_active(false)

func _handle_transmission_pulse() -> void:
	if not started or dead or spectating or ui.overlay.visible:
		return
	var p := player.global_position
	var anchor: Vector3 = first_room.anchors["radio"]
	var dx := p.x - anchor.x
	var dz := p.z - anchor.z
	var radius := float(GameConfig.HAZARDS["radio_pulse_radius"])
	if dx * dx + dz * dz <= radius * radius:
		apply_damage(float(GameConfig.HAZARDS["radio_pulse_damage"]))

func _handle_transmission_state(active: bool) -> void:
	if active:
		if first_room != null and first_room.lighting != null:
			first_room.lighting.trigger_disturbance(AmbientAudio.TRANSMISSION_DURATION + 0.5)
		ui.show_subtitle('[TRANSMISSION]  "...you came back. You said you wouldn\'t come back."', 8400)
	else:
		ui.hide_subtitle()

func _on_player_footstep(sprinting: bool) -> void:
	if ambient != null:
		ambient.play_footstep(sprinting)

func update_hud() -> void:
	ui.update_vitals(player.vitals.hp, player.vitals.max_hp, player.vitals.stamina, player.vitals.max_stamina, player.vitals.exhausted)
	ui.update_flashlight(player.flashlight.enabled, player.flashlight.battery, float(GameConfig.FLASHLIGHT["max_battery"]), float(GameConfig.FLASHLIGHT["low_battery_threshold"]), spare_batteries)
	ui.update_inventory(player.inventory.slots)

func _refresh_debug_panel() -> void:
	var p := player.global_position
	var v := player.velocity
	var role_text := "solo"
	if network != null:
		role_text = "%s %s" % [network.get_role(), network.get_room_code()]
		if spectating:
			role_text += "  SPECTATING"
	var lines := [
		"SAFE HOUSE %02d // DEBUG" % safehouse_number,
		"FPS       %.1f" % Engine.get_frames_per_second(),
		"POSITION  %.2f / %.2f / %.2f" % [p.x, p.y, p.z],
		"VELOCITY  %.2f / %.2f / %.2f" % [v.x, v.y, v.z],
		"GROUNDED  %s   SPRINT %s" % ["YES" if player.is_on_floor() else "NO", "ON" if player.sprinting else "OFF"],
		"HP        %.0f/%.0f   STAMINA %.0f/%.0f%s" % [player.vitals.hp, player.vitals.max_hp, player.vitals.stamina, player.vitals.max_stamina, " EXHAUSTED" if player.vitals.exhausted else ""],
		"FLASHLIGHT %s   BATTERY %d%%   SPARES %d   KEYS %d" % ["ON" if player.flashlight.enabled else "OFF", int(ceil(player.flashlight.battery)), spare_batteries, player.inventory.count("key")],
		"PHASE     %s   SEED %s" % ["PROCEDURAL" if level != null else "SAFEHOUSE", str(level.seed_value) if level != null else "-"],
		"NETWORK   %s" % role_text,
		"LOOK      YAW %.2f  PITCH %.2f" % [player.yaw, player.pitch],
		"COLLIDERS %d SAFE / %d LEVEL" % [current_safehouse.get("colliders", []).size(), level.colliders.size() if level != null else 0],
		"DEBUG: [F4] HURT 15   [F5] HEAL 25   [F6] DEV   [F3] HIDE",
	]
	ui.update_debug_text("\n".join(PackedStringArray(lines)))

# ---------------------------------------------------------------------------
# Dev tools
# ---------------------------------------------------------------------------

func _handle_dev_generate(seed_value: int) -> void:
	dev_generate_house(seed_value, {})

func dev_generate_house(seed_value: int, overrides: Dictionary = {}) -> void:
	if network != null and network.is_client():
		return
	_destroy_level_and_next()
	safehouse_exit_open = true
	var exit_d: Dictionary = current_safehouse["exit_door"]
	exit_d["open"] = true
	_set_door_collider(exit_d, false)
	var origin_x := float(current_safehouse["exit_outside"]["x"])
	var origin_z := float(current_safehouse["exit_attach_z"])
	var bridges := {
		"north": maxf(0.02, float(current_safehouse["exit_floor_edge_z"]) - float(current_safehouse["exit_attach_z"])),
		"south": float(GameConfig.PROCEDURAL["attachment_offset"]),
	}
	level = ProceduralLevel.create(world_root, seed_value & 0x7fffffff, origin_x, origin_z, overrides, bridges)
	var next_config := {
		"kind": "generated",
		"number": safehouse_number + 1,
		"seed": random_seed(),
		"entry_x": level.exit_x,
		"entry_z": level.exit_z - float(GameConfig.PROCEDURAL["attachment_offset"]),
	}
	next_safehouse = ProceduralSafehouse.create(world_root, next_config)
	world_epoch += 1
	exit_cross_sent = false
	dead = false
	spectating = false
	player.set_spectating(false)
	player.vitals.dead = false
	player.vitals.stamina = player.vitals.max_stamina
	player.vitals.exhausted = false
	player.place_at(Vector3(origin_x, 0.0, origin_z - 1.3), PI)
	ambient.reset()
	ui.hide_subtitle()
	ui.set_prompt("")
	ui.show_subtitle("DEV HOUSE // SEED %d" % level.seed_value, 2400)
	ui.update_dev_rooms(level.layout.rooms)
	ui.set_dev_status("DEV HOUSE // SEED %d // %d ROOMS" % [level.seed_value, level.layout.rooms.size()])
	_apply_environment_for_state()
	_rebuild_interactables()
	update_hud()
	_publish_world(false)

func _dev_teleport_to_room(room_id: String) -> void:
	if level == null:
		return
	var room: Dictionary = {}
	for candidate in level.layout.rooms:
		if str(candidate["id"]) == room_id:
			room = candidate
			break
	if room.is_empty():
		return
	var b: Dictionary = room["bounds"]
	var cx := (float(b["x_min"]) + float(b["x_max"])) * 0.5
	var cz := (float(b["z_min"]) + float(b["z_max"])) * 0.5
	var candidates: Array[Vector2] = [Vector2(cx, cz)]
	for ring in range(1, 7):
		for a in range(8):
			var angle := (float(a) / 8.0) * PI * 2.0
			candidates.append(Vector2(cx + cos(angle) * ring * 0.45, cz + sin(angle) * ring * 0.45))
	var chosen := Vector2(cx, cz)
	for candidate in candidates:
		if candidate.x <= float(b["x_min"]) + 0.5 or candidate.x >= float(b["x_max"]) - 0.5 or candidate.y <= float(b["z_min"]) + 0.5 or candidate.y >= float(b["z_max"]) - 0.5:
			continue
		if not _point_blocked(candidate.x, candidate.y, 0.34):
			chosen = candidate
			break
	var yaw := atan2(cx - chosen.x, cz - chosen.y)
	player.place_at(Vector3(chosen.x, 0.0, chosen.y), yaw)
	ui.show_subtitle("%s // %s" % [room_id.to_upper(), str(room["archetype"]).to_upper()], 2200)

func _point_blocked(x: float, z: float, radius: float) -> bool:
	if level == null:
		return false
	for body in level.colliders:
		if not is_instance_valid(body) or body.collision_layer == 0:
			continue
		var shape_node := body.get_child(0) as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			continue
		var size := (shape_node.shape as BoxShape3D).size
		var center := body.global_position
		var min_y := center.y - size.y * 0.5
		var max_y := center.y + size.y * 0.5
		if max_y <= 0.12 or min_y >= 1.62:
			continue
		if x > center.x - size.x * 0.5 - radius and x < center.x + size.x * 0.5 + radius and z > center.z - size.z * 0.5 - radius and z < center.z + size.z * 0.5 + radius:
			return true
	return false

func _handle_dev_teleport(room_id: String) -> void:
	_dev_teleport_to_room(room_id)

func _handle_dev_action(action: String) -> void:
	if action == "key":
		player.inventory.add("key")
		ui.set_dev_status("KEY GRANTED")
		update_hud()
	elif action == "unlock":
		if level != null and next_safehouse != null:
			_open_level_exit_door()
			ui.set_dev_status("EXIT UNLOCKED")
		else:
			ui.set_dev_status("NO LEVEL // PRESS GENERATE")
	elif action == "to_exit":
		if level != null and next_safehouse != null:
			var trigger: Dictionary = next_safehouse.entry_inside
			player.place_at(Vector3(float(trigger["x"]), 0.0, float(level.exit_z) + 1.8), PI)
			ui.set_dev_status("TELEPORTED TO LEVEL EXIT // WALK FORWARD")
		else:
			ui.set_dev_status("NO LEVEL // PRESS GENERATE")

func _handle_dev_validate() -> void:
	if level == null:
		ui.set_dev_status("NO GENERATED LEVEL // PRESS GENERATE")
		ui.show_subtitle("DEV VALIDATE // NO LEVEL", 1800)
		return
	var nav := NavigationValidator.validate(level)
	var env := level.validate_environment()
	var ok := bool(nav.get("ok", false)) and bool(env.get("ok", false))
	var summary := "NAV %s // reach=%d rooms=%d issues=%d\nENV %s // issues=%d" % [
		"OK" if bool(nav.get("ok", false)) else "FAIL", int(nav.get("reachable", 0)), int(nav.get("rooms_checked", 0)), nav.get("issues", []).size(),
		"OK" if bool(env.get("ok", false)) else "FAIL", env.get("issues", []).size(),
	]
	ui.set_dev_status(summary)
	ui.show_subtitle("DEV VALIDATE // %s" % ("OK" if ok else "ISSUES"), 2400)
	print("[DEV VALIDATE] seed=", level.seed_value, " ", summary.replace("\n", " | "))
	if not nav.get("issues", []).is_empty():
		print("[DEV NAV ISSUES] ", nav.get("issues"))
	if not env.get("issues", []).is_empty():
		print("[DEV ENV ISSUES] ", env.get("issues"))
