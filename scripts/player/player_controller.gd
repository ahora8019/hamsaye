extends CharacterBody3D
class_name HamsayePlayerController

@export var move_speed: float = 5.2
@export var acceleration: float = 18.0
@export var jump_velocity: float = 4.5

@onready var camera_pivot: SpringArm3D = $CameraPivot

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _physics_process(delta: float) -> void:
	var input_vector := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)

	var camera_forward := -camera_pivot.global_transform.basis.z
	var camera_right := camera_pivot.global_transform.basis.x
	camera_forward.y = 0.0
	camera_right.y = 0.0
	camera_forward = camera_forward.normalized()
	camera_right = camera_right.normalized()

	var move_direction := (
		camera_right * input_vector.x
		+ camera_forward * -input_vector.y
	).normalized()

	velocity.x = move_toward(
		velocity.x,
		move_direction.x * move_speed,
		acceleration * delta
	)
	velocity.z = move_toward(
		velocity.z,
		move_direction.z * move_speed,
		acceleration * delta
	)

	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta

	move_and_slide()
