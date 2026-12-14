extends CanvasLayer
## Lightweight touch controls for the web/mobile first-slice build.

const BUTTON_SIZE := Vector2(68.0, 68.0)
const BUTTON_COLOR := Color(0.10, 0.13, 0.19, 0.78)
const BUTTON_PRESSED_COLOR := Color(0.24, 0.34, 0.48, 0.96)

var _root: Control
var _look_area: Control
var _camera_pivot: SpringArm3D
var _held_actions: Array[StringName] = []


func _ready() -> void:
	visible = should_show_touch_controls(_get_platform_features())
	_camera_pivot = get_node_or_null("../Player/CameraPivot") as SpringArm3D
	_build_controls()
	_layout_controls()
	get_viewport().size_changed.connect(_layout_controls)


func _get_platform_features() -> PackedStringArray:
	var features := PackedStringArray()
	for feature in ["android", "ios", "mobile", "web"]:
		if OS.has_feature(feature):
			features.append(feature)
	return features


func should_show_touch_controls(platform_features: PackedStringArray) -> bool:
	return (
		platform_features.has("android")
		or platform_features.has("ios")
		or platform_features.has("mobile")
		or platform_features.has("web")
	)


func _build_controls() -> void:
	_root = Control.new()
	_root.name = "TouchOverlay"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_look_area = Control.new()
	_look_area.name = "CameraLookArea"
	_look_area.anchor_left = 0.45
	_look_area.anchor_top = 0.0
	_look_area.anchor_right = 1.0
	_look_area.anchor_bottom = 1.0
	_look_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_look_area.gui_input.connect(_on_look_input)
	_root.add_child(_look_area)

	_add_action_button("▲", &"move_forward", Vector2.ZERO)
	_add_action_button("◀", &"move_left", Vector2.ZERO)
	_add_action_button("▼", &"move_back", Vector2.ZERO)
	_add_action_button("▶", &"move_right", Vector2.ZERO)
	_add_action_button("JUMP", &"jump", Vector2.ZERO, Vector2(82.0, 68.0))
	_add_talk_button()


func _add_action_button(label: String, action: StringName, initial_position: Vector2, button_size: Vector2 = BUTTON_SIZE) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = button_size
	button.size = button_size
	button.position = initial_position
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 18 if label != "JUMP" else 14)
	button.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	button.add_theme_stylebox_override("normal", _button_style(BUTTON_COLOR))
	button.add_theme_stylebox_override("pressed", _button_style(BUTTON_PRESSED_COLOR))
	button.add_theme_stylebox_override("hover", _button_style(BUTTON_COLOR))
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	_root.add_child(button)



func _add_talk_button() -> void:
	var button := Button.new()
	button.name = "TalkButton"
	button.text = "TALK"
	button.custom_minimum_size = Vector2(82.0, 68.0)
	button.size = button.custom_minimum_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	button.add_theme_stylebox_override("normal", _button_style(BUTTON_COLOR))
	button.add_theme_stylebox_override("pressed", _button_style(BUTTON_PRESSED_COLOR))
	button.pressed.connect(_on_talk_pressed)
	_root.add_child(button)


func _on_talk_pressed() -> void:
	var conversation_ui := get_node_or_null("../PlayerConversationUI")
	if conversation_ui != null:
		conversation_ui.open_nearest_conversation()


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 18
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.72, 0.79, 0.9, 0.45)
	return style


func _layout_controls() -> void:
	if _root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var buttons := _root.get_children()
	if buttons.size() < 7:
		return

	var scale_factor := clampf(minf(viewport_size.x / 640.0, viewport_size.y / 360.0), 0.8, 1.0)
	var action_size := BUTTON_SIZE * scale_factor
	var jump_size := Vector2(82.0, 68.0) * scale_factor
	var margin := 20.0 * scale_factor
	var gap := 12.0 * scale_factor
	var step_x := action_size.x + gap
	var bottom := viewport_size.y - action_size.y - margin

	for index in range(1, 5):
		var button := buttons[index] as Button
		button.custom_minimum_size = action_size
		button.size = action_size

	(buttons[1] as Button).position = Vector2(margin + step_x, bottom - action_size.y - gap)
	(buttons[2] as Button).position = Vector2(margin, bottom)
	(buttons[3] as Button).position = Vector2(margin + step_x, bottom)
	(buttons[4] as Button).position = Vector2(margin + step_x * 2.0, bottom)

	var jump_x := maxf(viewport_size.x - margin - jump_size.x, margin + step_x * 3.0)
	var jump_y := viewport_size.y - margin - jump_size.y
	var jump_button := buttons[5] as Button
	jump_button.custom_minimum_size = jump_size
	jump_button.size = jump_size
	jump_button.position = Vector2(jump_x, jump_y)

	var talk_button := buttons[6] as Button
	talk_button.custom_minimum_size = jump_size
	talk_button.size = jump_size
	talk_button.position = Vector2(jump_x, jump_y - jump_size.y - gap)


func _press_action(action: StringName) -> void:
	if not _held_actions.has(action):
		_held_actions.append(action)
	Input.action_press(action)


func _release_action(action: StringName) -> void:
	_held_actions.erase(action)
	Input.action_release(action)


func _on_look_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and _camera_pivot != null:
		_camera_pivot.rotate_y(-event.relative.x * 0.004)
		_camera_pivot.rotation.x = clampf(
			_camera_pivot.rotation.x - event.relative.y * 0.004,
			deg_to_rad(-25.0),
			deg_to_rad(42.0)
		)


func _exit_tree() -> void:
	for action in _held_actions:
		Input.action_release(action)
	_held_actions.clear()
