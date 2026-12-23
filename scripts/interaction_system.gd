class_name InteractionSystem
extends RefCounted

## A camera-centre raycast against registered interactables. The interface is
## intentionally tiny: id, prompt callable, enabled callable and action callable.

var targets: Dictionary = {}
var current_prompt: String = ""

func clear() -> void:
	targets.clear()
	current_prompt = ""

func register(id: String, prompt_fn: Callable, on_interact: Callable, enabled_fn: Callable = Callable()) -> void:
	unregister(id)
	targets[id] = {"prompt": prompt_fn, "enabled": enabled_fn, "interact": on_interact}

func unregister(id: String) -> void:
	if targets.has(id):
		targets.erase(id)
		current_prompt = ""

func _is_enabled(target: Dictionary) -> bool:
	if target["enabled"].is_valid():
		return bool(target["enabled"].call())
	return true

func update(camera: Camera3D, exclude_rid: RID, interact_pressed: bool) -> String:
	current_prompt = ""
	if camera == null or not camera.is_inside_tree():
		return ""
	var world := camera.get_world_3d()
	if world == null:
		return ""
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * float(GameConfig.PLAYER["interact_distance"]), GameConfig.INTERACTION_LAYER)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if exclude_rid.is_valid():
		query.exclude = [exclude_rid]
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	var collider = hit.get("collider")
	if collider == null or not (collider is Object):
		return ""
	var id := str(collider.get_meta("interactable_id", ""))
	if id.is_empty() or not targets.has(id):
		return ""
	var target: Dictionary = targets[id]
	if not _is_enabled(target):
		return ""
	current_prompt = str(target["prompt"].call())
	if interact_pressed:
		target["interact"].call()
		if targets.has(id):
			var refreshed: Dictionary = targets[id]
			current_prompt = str(refreshed["prompt"].call()) if _is_enabled(refreshed) else ""
		else:
			current_prompt = ""
	return current_prompt