extends SpringArm3D
class_name HamsayeThirdPersonCamera

@export var mouse_sensitivity: float = 0.0025
@export var touch_sensitivity: float = 0.004
@export var minimum_pitch_degrees: float = -25.0
@export var maximum_pitch_degrees: float = 42.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func apply_look_delta(pointer_delta: Vector2, sensitivity: float) -> void:
	if not is_finite(sensitivity) or sensitivity <= 0.0:
		return

	rotate_y(-pointer_delta.x * sensitivity)
	rotation.x = clampf(
		rotation.x - pointer_delta.y * sensitivity,
		deg_to_rad(minimum_pitch_degrees),
		deg_to_rad(maximum_pitch_degrees)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look_delta(event.relative, mouse_sensitivity)
