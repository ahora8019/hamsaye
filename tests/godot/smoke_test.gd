extends SceneTree


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	if main_scene == null:
		_fail("Main scene could not be loaded.")
		return

	var world := main_scene.instantiate()
	root.add_child(world)

	var player := world.get_node_or_null("Player") as CharacterBody3D
	if player == null:
		_fail("Main scene must contain the player CharacterBody3D.")
		return

	for action_name in ["move_forward", "move_back", "move_left", "move_right", "jump"]:
		if not InputMap.has_action(action_name):
			_fail("Missing input action: " + action_name)
			return

	if player.get_node_or_null("CameraPivot/Camera3D") == null:
		_fail("Player camera rig is missing.")
		return

	print("Hamsaye Godot smoke test passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
