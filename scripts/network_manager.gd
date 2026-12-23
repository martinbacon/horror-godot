class_name NetworkManager
extends Node

## ENet star topology: the host owns world authority and relays player
## transforms. Room codes map deterministically to a UDP port on the LAN (or
## localhost); the original PeerJS cloud broker is replaced by native ENet.

signal status_changed(text: String)
signal world_received(world: Dictionary)
signal spawn_allowed(allow: bool)
signal player_state(player: Dictionary)
signal player_left(id: int)
signal client_request(request: Dictionary)
signal disconnected

const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const SEND_INTERVAL := 0.1

var role: String = "solo"
var room_code: String = ""
var local_id: int = 0
var host_id: int = 0
var host_state: Dictionary = {}
var remote_states: Dictionary = {}
var world_state: Dictionary = {}
var send_accumulator: float = 0.0
var was_welcomed: bool = false
var join_host: String = "127.0.0.1"
var disposed: bool = false

func _ready() -> void:
	join_host = str(ProjectSettings.get_setting("network/join_host", "127.0.0.1"))
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_host() -> bool:
	return role == "host" and not disposed

func is_client() -> bool:
	return role == "client" and not disposed

func get_role() -> String:
	return role

func get_room_code() -> String:
	return room_code

func get_host_id() -> int:
	return host_id

func get_local_id() -> int:
	return local_id

func _random_room_code() -> String:
	var code := ""
	for i in range(4):
		code += CODE_ALPHABET[randi() % CODE_ALPHABET.length()]
	return code

func _normalize_room_code(input: String) -> String:
	var clean := input.strip_edges().to_upper().replace(" ", "")
	var out := ""
	for i in range(clean.length()):
		var ch := clean.substr(i, 1)
		if CODE_ALPHABET.find(ch) != -1:
			out += ch
		if out.length() >= 4:
			break
	return out

func _port_for_code(code: String) -> int:
	var hash_v := 0
	for i in range(code.length()):
		hash_v = (hash_v * 33 + code.unicode_at(i)) & 0x7fffffff
	return 40000 + (hash_v % 10000)

func host() -> void:
	stop_session()
	role = "host"
	room_code = _random_room_code()
	var port := _port_for_code(room_code)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 8)
	if err != OK:
		_fail("NET ERROR // COULD NOT HOST")
		return
	multiplayer.multiplayer_peer = peer
	local_id = 1
	host_id = 1
	status_changed.emit("ROOM %s // HOSTING" % room_code)

func join(input: String) -> void:
	var code := _normalize_room_code(input)
	if code.length() != 4:
		status_changed.emit("ENTER A 4-CHARACTER ROOM CODE")
		return
	stop_session()
	role = "client"
	room_code = code
	status_changed.emit("CONNECTING TO ROOM %s..." % code)
	var peer := ENetMultiplayerPeer.new()
	var port := _port_for_code(code)
	var err := peer.create_client(join_host, port)
	if err != OK:
		_fail("NET ERROR // COULD NOT CONNECT")
		return
	multiplayer.multiplayer_peer = peer

func dispose() -> void:
	if disposed:
		return
	disposed = true
	stop_session()

func stop_session() -> void:
	close_connections()
	role = "solo"
	room_code = ""
	local_id = 0
	host_id = 0
	was_welcomed = false
	remote_states.clear()
	host_state = {}
	world_state = {}
	send_accumulator = 0.0
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func close_connections() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		var peer := multiplayer.multiplayer_peer
		if peer is ENetMultiplayerPeer:
			var enet := peer as ENetMultiplayerPeer
			if enet.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
				enet.close()

func set_world_state(world: Dictionary) -> void:
	world_state = world.duplicate(true)
	if role != "host":
		return
	status_changed.emit(_host_status_text())
	_rpc_world.rpc(world)

func broadcast_spawn() -> void:
	if role != "host":
		return
	_rpc_spawn.rpc()

func send_request(request_type: String) -> void:
	if role != "client" or local_id == 0:
		return
	_rpc_request.rpc_id(1, request_type)

func update(dt: float, local: Dictionary) -> void:
	if role == "solo" or local_id == 0:
		return
	send_accumulator += dt
	if send_accumulator < SEND_INTERVAL:
		return
	send_accumulator = 0.0
	var player := {
		"id": local_id,
		"x": float(local.get("x", 0.0)),
		"y": float(local.get("y", 0.0)),
		"z": float(local.get("z", 0.0)),
		"yaw": float(local.get("yaw", 0.0)),
		"pitch": float(local.get("pitch", 0.0)),
		"active": bool(local.get("active", false)),
	}
	if role == "host":
		host_state = player
		_rpc_player.rpc(player)
	else:
		_rpc_client_player.rpc_id(1, player)

func get_spectate_state() -> Dictionary:
	if role != "client":
		return {}
	if not host_state.is_empty() and bool(host_state.get("active", false)):
		return host_state
	for id in remote_states:
		var state: Dictionary = remote_states[id]
		if bool(state.get("active", false)):
			return state
	return {}

func get_player_label(id: int) -> String:
	if id == host_id:
		return "HOST"
	var clean := str(id)
	return clean.substr(maxi(0, clean.length() - 4)).to_upper()

func _host_status_text() -> String:
	var count := maxi(0, multiplayer.get_peers().size())
	if count > 0:
		return "ROOM %s // HOSTING // %d CONNECTED" % [room_code, count]
	return "ROOM %s // HOSTING" % room_code

func _on_peer_connected(peer_id: int) -> void:
	if role != "host":
		return
	var players: Array = []
	if not host_state.is_empty():
		players.append(host_state)
	for id in remote_states:
		if int(id) != peer_id:
			players.append(remote_states[id])
	var allow := not world_state.is_empty() and str(world_state.get("phase", "safehouse")) == "safehouse"
	_rpc_welcome.rpc_id(peer_id, host_id, peer_id, world_state, players, allow)
	status_changed.emit(_host_status_text())

func _on_peer_disconnected(peer_id: int) -> void:
	if role == "host":
		remote_states.erase(peer_id)
		player_left.emit(peer_id)
		_rpc_left.rpc(peer_id)
		status_changed.emit(_host_status_text())

func _on_connected_to_server() -> void:
	if role != "client":
		return
	local_id = multiplayer.get_unique_id()
	status_changed.emit("CONNECTED TO ROOM %s // WAITING FOR HOST" % room_code)

func _on_connection_failed() -> void:
	if role != "client":
		return
	_fail("ROOM %s NOT FOUND" % room_code)

func _on_server_disconnected() -> void:
	if role != "client":
		return
	var had_connection := was_welcomed
	role = "solo"
	remote_states.clear()
	host_state = {}
	world_state = {}
	local_id = 0
	host_id = 0
	was_welcomed = false
	status_changed.emit("HOST DISCONNECTED // LOCAL MODE" if had_connection else "CONNECTION FAILED")
	if had_connection:
		disconnected.emit()

func _fail(message: String) -> void:
	var had_connection := was_welcomed
	stop_session()
	status_changed.emit(message)
	if had_connection:
		disconnected.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_welcome(new_host_id: int, self_id: int, world: Dictionary, players: Array, allow_spawn: bool) -> void:
	host_id = new_host_id
	local_id = self_id
	remote_states.clear()
	if not world.is_empty():
		world_state = world
		world_received.emit(world)
	for candidate in players:
		if candidate is Dictionary and int(candidate.get("id", 0)) != local_id:
			var p: Dictionary = candidate
			remote_states[int(p["id"])] = p
			player_state.emit(p)
	was_welcomed = true
	status_changed.emit("ROOM %s // CONNECTED" % room_code)
	spawn_allowed.emit(allow_spawn)

@rpc("authority", "call_remote", "reliable")
func _rpc_world(world: Dictionary) -> void:
	world_state = world
	world_received.emit(world)

@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_player(player: Dictionary) -> void:
	var id := int(player.get("id", 0))
	if id == local_id or id == 0:
		return
	remote_states[id] = player
	player_state.emit(player)

@rpc("authority", "call_remote", "reliable")
func _rpc_left(id: int) -> void:
	remote_states.erase(id)
	player_left.emit(id)

@rpc("authority", "call_remote", "reliable")
func _rpc_spawn() -> void:
	spawn_allowed.emit(true)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_client_player(player: Dictionary) -> void:
	if role != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		return
	var p := player.duplicate(true)
	p["id"] = sender
	remote_states[sender] = p
	player_state.emit(p)
	_rpc_player.rpc(p)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(request_type: String) -> void:
	if role != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		return
	client_request.emit({"type": request_type, "peer_id": sender})