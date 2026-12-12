extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var presets := ConfigFile.new()
	var load_error := presets.load("res://export_presets.cfg")
	_expect(load_error == OK, "Web export preset must exist and be readable.")
	if load_error == OK:
		_expect(presets.get_value("preset.0", "name", "") == "Web", "Export preset must be named Web.")
		_expect(presets.get_value("preset.0.options", "progressive_web_app/enabled", false), "Web export must enable PWA offline caching.")
		_expect(not presets.get_value("preset.0.options", "variant/thread_support", true), "Web export must remain single-threaded for iOS Safari compatibility.")
		_expect(presets.get_value("preset.0.options", "progressive_web_app/display", -1) == 1, "PWA must use standalone display mode.")
		_expect(presets.get_value("preset.0.options", "progressive_web_app/orientation", -1) == 1, "PWA must request landscape orientation.")

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	_expect(main_scene != null, "Main scene must load.")
	if main_scene != null:
		var world := main_scene.instantiate()
		root.add_child(world)
		await process_frame
		var controls := world.get_node_or_null("MobileControls")
		_expect(controls is CanvasLayer, "Main scene must include a mobile controls overlay.")
		if controls != null:
			_expect(controls.has_method("_layout_controls"), "Mobile controls must provide responsive layout.")
		world.queue_free()

	if failures > 0:
		push_error("Web export configuration tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye web export configuration tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
