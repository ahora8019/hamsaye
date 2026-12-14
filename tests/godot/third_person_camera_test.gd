extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var camera := SpringArm3D.new()
	camera.set_script(load("res://scripts/camera/third_person_camera.gd"))
	root.add_child(camera)

	camera.apply_look_delta(Vector2(100.0, 50.0), 0.01)
	_expect(is_equal_approx(camera.rotation.y, -1.0), "Pointer delta should rotate camera yaw using the supplied sensitivity.")
	_expect(is_equal_approx(camera.rotation.x, -0.5), "Pointer delta should rotate camera pitch using the supplied sensitivity.")

	camera.apply_look_delta(Vector2.ZERO, 0.01)
	_expect(is_equal_approx(camera.rotation.x, -0.5), "Zero pointer delta should preserve the current camera orientation.")

	camera.apply_look_delta(Vector2(0.0, -10000.0), 0.01)
	_expect(
		is_equal_approx(camera.rotation.x, deg_to_rad(camera.maximum_pitch_degrees)),
		"Camera pitch must clamp to the configured maximum."
	)

	camera.apply_look_delta(Vector2(0.0, 10000.0), 0.01)
	_expect(
		is_equal_approx(camera.rotation.x, deg_to_rad(camera.minimum_pitch_degrees)),
		"Camera pitch must clamp to the configured minimum."
	)

	if failures > 0:
		push_error("Third-person camera tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye third-person camera tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
