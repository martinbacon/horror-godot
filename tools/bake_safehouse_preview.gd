extends SceneTree

## Regenerates the editor-visible baked preview of the initial safe house.
## Run: godot --headless --path . --script res://tools/bake_safehouse_preview.gd

var _holder: Node3D
var _done := false

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	_holder = Node3D.new()
	_holder.name = "PreviewHolder"
	get_root().add_child(_holder)
	await process_frame
	var room := FirstRoom.create(_holder)
	await process_frame
	await process_frame
	var cam := Camera3D.new()
	cam.name = "PreviewCamera"
	room.root.add_child(cam)
	cam.position = Vector3(0.0, 1.62, -4.35)
	cam.rotation = Vector3(-0.04, PI, 0.0)
	cam.fov = 74.0
	cam.current = true
	_set_owner_recursive(room.root, room.root)
	var packed := PackedScene.new()
	var err := packed.pack(room.root)
	if err != OK:
		push_error("Failed to pack safehouse preview: %s" % err)
	else:
		var out := "res://scenes/levels/first_room_preview.tscn"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/levels"))
		err = ResourceSaver.save(packed, out)
		if err != OK:
			push_error("Failed to save safehouse preview: %s" % err)
		else:
			print("Saved safehouse preview: ", out)
	_done = true
	quit()
	# unreachable

func _set_owner_recursive(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_set_owner_recursive(child, owner)
