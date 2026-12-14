extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var controls_script := load("res://scripts/ui/mobile_controls.gd")
	_expect(controls_script != null, "Mobile controls script must load.")
	if controls_script == null:
		quit(1)
		return

	var controls = controls_script.new()
	_expect(
		controls.has_method("calculate_control_layout"),
		"Mobile controls must expose a deterministic layout calculator for responsive sizing."
	)
	if not controls.has_method("calculate_control_layout"):
		controls.free()
		quit(1)
		return

	var viewport_sizes: Array[Vector2] = [
		Vector2(320.0, 180.0),
		Vector2(568.0, 320.0),
		Vector2(844.0, 390.0),
		Vector2(1280.0, 720.0),
		Vector2(240.0, 320.0)
	]
	for viewport_size in viewport_sizes:
		_assert_layout_fits(controls.call("calculate_control_layout", viewport_size), viewport_size)

	var compact_layout: Dictionary = controls.call("calculate_control_layout", Vector2(320.0, 180.0))
	var desktop_layout: Dictionary = controls.call("calculate_control_layout", Vector2(1280.0, 720.0))
	_expect(
		float(compact_layout.get("scale_factor", 1.0)) < 1.0,
		"Compact viewports must scale touch controls down."
	)
	_expect(
		is_equal_approx(float(desktop_layout.get("scale_factor", 0.0)), 1.0),
		"Large viewports must retain the base touch-control scale."
	)

	controls.free()
	if failures > 0:
		push_error("Mobile controls layout tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye mobile controls layout tests passed.")
	quit(0)


func _assert_layout_fits(layout: Dictionary, viewport_size: Vector2) -> void:
	_expect(not layout.is_empty(), "Layout calculation must return geometry for %s." % viewport_size)
	if layout.is_empty():
		return

	var action_size: Vector2 = layout.get("action_size", Vector2.ZERO)
	var jump_size: Vector2 = layout.get("jump_size", Vector2.ZERO)
	var action_positions: Array = layout.get("action_positions", [])
	_expect(action_positions.size() == 4, "Layout must position all four movement buttons.")
	if action_positions.size() != 4:
		return

	var action_rects: Array[Rect2] = []
	for position in action_positions:
		var rect := Rect2(position, action_size)
		_expect(_rect_fits(rect, viewport_size), "Movement button must remain inside viewport %s." % viewport_size)
		action_rects.append(rect)

	for first_index in range(action_rects.size()):
		for second_index in range(first_index + 1, action_rects.size()):
			_expect(
				not action_rects[first_index].intersects(action_rects[second_index]),
				"Movement buttons must not overlap on viewport %s." % viewport_size
			)

	var jump_rect := Rect2(layout.get("jump_position", Vector2.ZERO), jump_size)
	var talk_rect := Rect2(layout.get("talk_position", Vector2.ZERO), jump_size)
	_expect(_rect_fits(jump_rect, viewport_size), "Jump button must remain inside viewport %s." % viewport_size)
	_expect(_rect_fits(talk_rect, viewport_size), "Talk button must remain inside viewport %s." % viewport_size)
	_expect(not jump_rect.intersects(talk_rect), "Jump and talk buttons must not overlap.")
	for action_rect in action_rects:
		_expect(not action_rect.intersects(jump_rect), "Jump button must not overlap movement controls.")
		_expect(not action_rect.intersects(talk_rect), "Talk button must not overlap movement controls.")


func _rect_fits(rect: Rect2, viewport_size: Vector2) -> bool:
	return (
		rect.position.x >= 0.0
		and rect.position.y >= 0.0
		and rect.end.x <= viewport_size.x + 0.5
		and rect.end.y <= viewport_size.y + 0.5
		and rect.size.x > 0.0
		and rect.size.y > 0.0
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
