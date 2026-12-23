class_name PlayerController
extends CharacterBody3D

## First-person controller preserving the original Half-Life-flavoured feel:
## fast acceleration, direct mouse look, sprint FOV kick, head bob, landing dip
## and a battery-powered flashlight attached to the camera.

signal footstep(sprinting: bool)

@onready var camera: Camera3D = $Camera3D
@onready var flashlight: Flashlight = $Camera3D/Flashlight

var vitals: PlayerVitals = PlayerVitals.new()
var inventory: Inventory = Inventory.new()

var yaw: float = float(GameConfig.SPAWN["yaw"])
var pitch: float = 0.0
var sprinting: bool = false
var strafe_input: float = 0.0
var input_active: bool = true
var look_enabled: bool = true
var spectating: bool = false

var roll: float = 0.0
var fov_degrees: float = float(GameConfig.PLAYER["base_fov"])
var bob_phase: float = 0.0
var bob_amplitude: float = 0.0
var was_moving: bool = false
var was_grounded: bool = true
var previous_velocity_y: float = 0.0
var landing_offset: float = 0.0
var landing_velocity: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var jump_was_down: bool = false

func _ready() -> void:
	floor_snap_length = 0.28
	floor_max_angle = deg_to_rad(46.0)
	safe_margin = 0.02
	max_slides = 6
	camera.current = true
	_apply_root_yaw()

func _unhandled_input(event: InputEvent) -> void:
	if spectating or not look_enabled:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var sens := float(GameConfig.PLAYER["mouse_sensitivity"])
		yaw -= mm.relative.x * sens
		pitch -= mm.relative.y * sens
		pitch = clampf(pitch, float(GameConfig.PLAYER["min_pitch"]), float(GameConfig.PLAYER["max_pitch"]))
		if yaw > PI * 100.0 or yaw < -PI * 100.0:
			yaw = fmod(yaw, PI * 2.0)
		_apply_root_yaw()

func _apply_root_yaw() -> void:
	rotation.y = PI + yaw

func set_input_active(active: bool) -> void:
	input_active = active
	look_enabled = active

func set_spectating(value: bool) -> void:
	spectating = value
	if value:
		velocity = Vector3.ZERO
		flashlight.set_enabled(false)

func place_at(pos: Vector3, new_yaw: float, new_pitch: float = 0.0) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	yaw = new_yaw
	pitch = new_pitch
	roll = 0.0
	fov_degrees = float(GameConfig.PLAYER["base_fov"])
	bob_phase = 0.0
	bob_amplitude = 0.0
	was_moving = false
	was_grounded = true
	previous_velocity_y = 0.0
	landing_offset = 0.0
	landing_velocity = 0.0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	_apply_root_yaw()
	_update_camera(0.001)

func reset_physics() -> void:
	velocity = Vector3.ZERO
	roll = 0.0
	bob_phase = 0.0
	bob_amplitude = 0.0
	was_moving = false
	was_grounded = true
	previous_velocity_y = 0.0
	landing_offset = 0.0
	landing_velocity = 0.0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0

func set_spectate_pose(pos: Vector3, target_yaw: float, target_pitch: float) -> void:
	global_position = pos
	rotation.y = PI + target_yaw
	camera.position = Vector3(0.0, float(GameConfig.PLAYER["eye_height"]), 0.0)
	camera.rotation = Vector3(target_pitch, 0.0, 0.0)

func _physics_process(dt: float) -> void:
	if spectating:
		return
	var cfg: Dictionary = GameConfig.PLAYER
	var grounded_now := is_on_floor()
	var input_vec := Vector2.ZERO
	var wants_sprint := false
	if input_active:
		input_vec = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
		wants_sprint = Input.is_action_pressed("sprint")
	var input_len := input_vec.length()
	if input_len > 1.0:
		input_vec = input_vec.normalized()
		input_len = 1.0
	strafe_input = input_vec.x
	var has_input := input_len > 0.001
	var basis_now := global_transform.basis
	var move_dir := basis_now.x * input_vec.x - basis_now.z * input_vec.y
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
	sprinting = has_input and wants_sprint and vitals.can_sprint()
	var target_speed := float(cfg["sprint_speed"]) if sprinting else float(cfg["walk_speed"])

	if grounded_now:
		coyote_timer = float(cfg["coyote_time"])
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)
	var jump_down := Input.is_action_pressed("jump")
	if input_active and jump_down and not jump_was_down:
		jump_buffer_timer = float(cfg["jump_buffer_time"])
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - dt)
	jump_was_down = jump_down
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = GameConfig.pitch_to_jump_velocity()
		grounded_now = false
		coyote_timer = 0.0
		jump_buffer_timer = 0.0

	if grounded_now:
		var rate := (float(cfg["ground_acceleration"]) if has_input else float(cfg["ground_deceleration"])) * dt
		velocity.x = move_toward(velocity.x, move_dir.x * target_speed, rate)
		velocity.z = move_toward(velocity.z, move_dir.z * target_speed, rate)
	elif has_input:
		var incoming_speed := Vector2(velocity.x, velocity.z).length()
		velocity.x += move_dir.x * float(cfg["air_acceleration"]) * dt
		velocity.z += move_dir.z * float(cfg["air_acceleration"]) * dt
		var outgoing := Vector2(velocity.x, velocity.z).length()
		var allowed := maxf(target_speed, minf(incoming_speed, float(cfg["sprint_speed"])))
		if outgoing > allowed and outgoing > 0.0:
			var scale := allowed / outgoing
			velocity.x *= scale
			velocity.z *= scale

	velocity.y -= float(cfg["gravity"]) * dt
	if velocity.y < -45.0:
		velocity.y = -45.0

	_apply_root_yaw()
	move_and_slide()
	_update_camera(dt)
	flashlight.update_flashlight(dt, input_active)

func _update_camera(dt: float) -> void:
	var cfg: Dictionary = GameConfig.PLAYER
	var grounded_now := is_on_floor()
	if grounded_now and not was_grounded:
		var impact := -previous_velocity_y
		if impact > 2.5:
			landing_velocity -= minf(impact * 0.0065, 0.1)
	was_grounded = grounded_now
	previous_velocity_y = velocity.y

	landing_velocity += (-landing_offset * 220.0 - landing_velocity * 26.0) * dt
	landing_offset += landing_velocity * dt
	if absf(landing_offset) < 0.00004 and absf(landing_velocity) < 0.001:
		landing_offset = 0.0
		landing_velocity = 0.0

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var moving := grounded_now and horizontal_speed > 0.6
	if moving:
		if not was_moving and bob_amplitude < 0.05:
			bob_phase = 0.0
		var previous_phase := bob_phase
		bob_phase += horizontal_speed * float(cfg["bob_rate"]) * dt
		if floori(bob_phase / PI) > floori(previous_phase / PI):
			footstep.emit(sprinting)
	var target_amplitude := minf(horizontal_speed / float(cfg["walk_speed"]), 1.45) if moving else 0.0
	bob_amplitude += (target_amplitude - bob_amplitude) * (1.0 - exp(-9.0 * dt))
	was_moving = moving

	var target_roll := -strafe_input * float(cfg["strafe_roll"])
	roll += (target_roll - roll) * (1.0 - exp(-11.0 * dt))
	var sprint_fov_active := sprinting and horizontal_speed > float(cfg["walk_speed"]) + 0.4
	var target_fov := float(cfg["sprint_fov"]) if sprint_fov_active else float(cfg["base_fov"])
	fov_degrees += (target_fov - fov_degrees) * (1.0 - exp(-7.0 * dt))
	camera.fov = fov_degrees

	var bob_y := sin(bob_phase * 2.0) * float(cfg["bob_vertical"]) * bob_amplitude
	var bob_x := cos(bob_phase) * float(cfg["bob_horizontal"]) * bob_amplitude
	var bob_roll := cos(bob_phase) * float(cfg["bob_roll"]) * bob_amplitude
	camera.position = Vector3(bob_x, float(cfg["eye_height"]) + bob_y + landing_offset, 0.0)
	camera.rotation = Vector3(pitch, 0.0, roll + bob_roll)

func get_camera_forward() -> Vector3:
	return -camera.global_transform.basis.z

func get_camera_origin() -> Vector3:
	return camera.global_position

func get_eye_height() -> float:
	return float(GameConfig.PLAYER["eye_height"])
