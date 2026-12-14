extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var presets := ConfigFile.new()
	var load_error := presets.load("res://export_presets.cfg")
	_expect(load_error == OK, "Export presets must load.")
	if load_error == OK:
		_expect(presets.get_value("preset.1", "name", "") == "Android", "An Android export preset must exist.")
		_expect(presets.get_value("preset.1", "platform", "") == "Android", "The second preset must target Android.")
		_expect(presets.get_value("preset.1.options", "package/unique_name", "") == "com.ahora8019.hamsaye", "Android package ID must remain stable.")
		_expect(presets.get_value("preset.1.options", "architectures/arm64-v8a", false), "Android export must include ARM64 devices.")
		_expect(presets.get_value("preset.1.options", "permissions/internet", false), "Android must allow the updater to access GitHub.")
		_expect(presets.get_value("preset.1.options", "screen/immersive_mode", false), "Android export must use immersive mode.")

	_expect(ProjectSettings.get_setting("display/window/handheld/orientation", -1) == 0, "Handheld orientation must be landscape.")
	_expect(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false), "Android export must import ETC2/ASTC texture formats.")

	var controls_script := load("res://scripts/ui/mobile_controls.gd")
	_expect(controls_script != null, "Mobile controls script must load.")
	if controls_script != null:
		var controls = controls_script.new()
		_expect(controls.should_show_touch_controls(PackedStringArray(["android"])), "Android must show touch controls.")
		_expect(controls.should_show_touch_controls(PackedStringArray(["ios"])), "iOS must show touch controls.")
		_expect(controls.should_show_touch_controls(PackedStringArray(["web"])), "Web must show touch controls.")
		_expect(not controls.should_show_touch_controls(PackedStringArray(["windows"])), "Desktop must not show touch controls.")
		controls.free()

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	_expect(main_scene != null, "Main scene must load for Android.")
	if main_scene != null:
		var world := main_scene.instantiate()
		root.add_child(world)
		await process_frame
		var mobile_controls := world.get_node_or_null("MobileControls")
		_expect(mobile_controls != null, "Main scene must include mobile controls.")
		if mobile_controls != null:
			var overlay := mobile_controls.get_node_or_null("TouchOverlay")
			_expect(overlay != null, "Touch overlay must be created.")
			if overlay != null:
				var viewport_size := get_root().get_visible_rect().size
				var talk_button := overlay.get_node_or_null("TalkButton") as Button
				_expect(talk_button != null, "Talk button must exist.")
				if talk_button != null:
					_expect(talk_button.position.x >= 0.0 and talk_button.position.y >= 0.0, "Talk button must not start outside the viewport.")
					_expect(talk_button.position.x + talk_button.size.x <= viewport_size.x + 1.0, "Talk button must fit horizontally.")
					_expect(talk_button.position.y + talk_button.size.y <= viewport_size.y + 1.0, "Talk button must fit vertically.")
		world.queue_free()

	if failures > 0:
		push_error("Android export configuration tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye Android export configuration tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
