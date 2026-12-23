class_name AudioManager
extends Node3D

## Thin wrapper around Godot audio players. Owns every registered 2D/3D sound
## and centralises looping, one-shots, spatial positioning and teardown.

var entries: Dictionary = {}
var started: bool = false

func _ready() -> void:
	_ensure_buses()

func _ensure_buses() -> void:
	for bus_name in ["Music", "Ambient", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func _db(volume: float) -> float:
	if volume <= 0.0001:
		return -80.0
	return linear_to_db(clampf(volume, 0.0001, 4.0))

func _bus_for(id: String, def: Dictionary) -> String:
	if def.has("bus"):
		return str(def["bus"])
	if id in ["music"]:
		return "Music"
	if id in ["pressure", "lightBuzz", "radioStatic"]:
		return "Ambient"
	if id in ["uiClick", "switchClick"]:
		return "UI"
	return "SFX"

func register(id: String, definition: Dictionary) -> Node:
	if entries.has(id):
		return entries[id]["player"]
	var file_name := str(definition.get("file", ""))
	var stream := AssetLibrary.load_audio(file_name)
	if stream == null:
		push_warning("[AudioManager] Missing audio stream: %s" % file_name)
		return null
	if bool(definition.get("loop", false)):
		if stream.get("loop") != null:
			stream.set("loop", true)
		elif stream.get("loop_mode") != null:
			stream.set("loop_mode", AudioStreamWAV.LOOP_FORWARD)
	var spatial := bool(definition.get("spatial", false))
	var player: Node
	if spatial:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "sfx3d_%s" % id
		p3.stream = stream
		p3.max_distance = float(definition.get("max_distance", 18.0))
		p3.unit_size = float(definition.get("ref_distance", 1.2))
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.bus = _bus_for(id, definition)
		p3.volume_db = _db(float(definition.get("volume", 1.0)))
		add_child(p3)
		player = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.name = "sfx_%s" % id
		p2.stream = stream
		p2.bus = _bus_for(id, definition)
		p2.volume_db = _db(float(definition.get("volume", 1.0)))
		add_child(p2)
		player = p2
	entries[id] = {"player": player, "definition": definition}
	return player

func start() -> void:
	if started:
		return
	started = true
	for id in entries:
		var def: Dictionary = entries[id]["definition"]
		if bool(def.get("start_on_unlock", false)):
			var player := entries[id]["player"] as Node
			if player != null and not player.get("playing"):
				player.call("play")

func is_started() -> bool:
	return started

func play(id: String, options: Dictionary = {}) -> void:
	if not entries.has(id):
		return
	var def: Dictionary = entries[id]["definition"]
	var player := entries[id]["player"] as Node
	if player == null:
		return
	if bool(def.get("spatial", false)) and options.has("position") and player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).global_position = options["position"]
	if options.has("rate"):
		player.set("pitch_scale", float(options["rate"]))
	player.set("volume_db", _db(float(options.get("volume", def.get("volume", 1.0)))))
	if bool(player.get("playing")):
		if not bool(options.get("restart", false)):
			return
		player.call("stop")
	player.call("play")

func stop(id: String) -> void:
	if entries.has(id):
		var player := entries[id]["player"] as Node
		if player != null and bool(player.get("playing")):
			player.call("stop")

func set_volume(id: String, volume: float) -> void:
	if entries.has(id):
		var player := entries[id]["player"] as Node
		if player != null:
			player.set("volume_db", _db(volume))

func set_sound_position(id: String, position: Vector3) -> void:
	if entries.has(id):
		var player := entries[id]["player"] as Node
		if player is AudioStreamPlayer3D:
			(player as AudioStreamPlayer3D).global_position = position

func set_global_volume(volume: float) -> void:
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		AudioServer.set_bus_volume_db(master, _db(volume))

func stop_all() -> void:
	for id in entries:
		stop(id)

func dispose() -> void:
	for id in entries:
		var player := entries[id]["player"] as Node
		if player != null:
			player.queue_free()
	entries.clear()
	started = false