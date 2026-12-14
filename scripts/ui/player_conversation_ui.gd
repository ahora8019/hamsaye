extends CanvasLayer
## Minimal player-facing free-text conversation surface.
## NPC prose generation is intentionally not fabricated by this UI.

const MAX_INTERACTION_DISTANCE_METERS: float = 2.5

var player_body: CharacterBody3D
var simulation_runtime: Node
var active_session_id: String = ""
var active_target_id: String = ""

var _panel: PanelContainer
var _header: Label
var _transcript: RichTextLabel
var _status: Label
var _utterance_input: LineEdit
var _send_button: Button


func _ready() -> void:
	player_body = get_node_or_null("../Player") as CharacterBody3D
	var slice := get_node_or_null("../FirstSlice")
	simulation_runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.physical_keycode != KEY_E:
		return
	if _panel != null and _panel.visible:
		return
	open_nearest_conversation()
	get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "ConversationPanel"
	_panel.anchor_left = 0.05
	_panel.anchor_top = 0.60
	_panel.anchor_right = 0.95
	_panel.anchor_bottom = 0.96
	_panel.offset_left = 0.0
	_panel.offset_top = 0.0
	_panel.offset_right = 0.0
	_panel.offset_bottom = 0.0
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var content := VBoxContainer.new()
	content.name = "ConversationContent"
	_panel.add_child(content)

	_header = Label.new()
	_header.name = "ConversationHeader"
	_header.text = "Conversation"
	_header.add_theme_font_size_override("font_size", 22)
	content.add_child(_header)

	_transcript = RichTextLabel.new()
	_transcript.name = "ConversationTranscript"
	_transcript.bbcode_enabled = false
	_transcript.scroll_active = true
	_transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_transcript.custom_minimum_size = Vector2(0.0, 100.0)
	content.add_child(_transcript)

	_status = Label.new()
	_status.name = "ConversationStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "متن خودت را بنویس."
	content.add_child(_status)

	var composer := HBoxContainer.new()
	composer.name = "Composer"
	content.add_child(composer)

	_utterance_input = LineEdit.new()
	_utterance_input.name = "UtteranceInput"
	_utterance_input.placeholder_text = "پیامت را بنویس..."
	_utterance_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_utterance_input.max_length = 1000
	_utterance_input.text_submitted.connect(_on_text_submitted)
	composer.add_child(_utterance_input)

	_send_button = Button.new()
	_send_button.name = "SendButton"
	_send_button.text = "ارسال"
	_send_button.pressed.connect(submit_draft)
	composer.add_child(_send_button)

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "بستن"
	close_button.pressed.connect(close_conversation)
	composer.add_child(close_button)


func open_nearest_conversation() -> bool:
	if player_body == null or simulation_runtime == null:
		return false
	var actors_value: Variant = simulation_runtime.get("actors")
	if not actors_value is Dictionary:
		return false
	var actors: Dictionary = actors_value
	var target_ids: Array = actors.keys()
	target_ids.sort()
	var nearest_id := ""
	var nearest_distance := INF
	for target_id_value in target_ids:
		var target_id := str(target_id_value)
		var actor: Node = actors[target_id]
		var target_body := actor.get_node_or_null("Body") as Node3D
		if target_body == null:
			continue
		var offset := Vector2(
			player_body.global_position.x - target_body.global_position.x,
			player_body.global_position.z - target_body.global_position.z
		)
		var distance_m := offset.length()
		if not is_finite(distance_m) or distance_m > MAX_INTERACTION_DISTANCE_METERS:
			continue
		if distance_m < nearest_distance:
			nearest_distance = distance_m
			nearest_id = target_id
	if nearest_id.is_empty():
		return false
	return begin_conversation_with(nearest_id)


func begin_conversation_with(target_id: String) -> bool:
	if player_body == null or simulation_runtime == null or not active_session_id.is_empty():
		return false
	var outcome: Dictionary = simulation_runtime.call(
		"begin_player_conversation", player_body, target_id, "greeting"
	)
	if not bool(outcome.get("started", false)):
		_status.text = "این NPC در حال حاضر نمی‌تواند گفتگو کند."
		return false
	var session: Dictionary = outcome.get("session", {})
	active_session_id = str(session.get("session_id", ""))
	active_target_id = target_id
	if active_session_id.is_empty():
		return false
	_header.text = "گفتگو با %s" % target_id.capitalize()
	_transcript.clear()
	_transcript.append_text("گفتگو شروع شد.\n")
	_status.text = "پیامت را بنویس؛ متن ورودی بدون بازنویسی نگه داشته می‌شود."
	_utterance_input.editable = true
	_send_button.disabled = false
	_panel.visible = true
	_utterance_input.grab_focus()
	return true


func submit_draft() -> bool:
	if active_session_id.is_empty() or _utterance_input == null:
		return false
	var utterance := _utterance_input.text
	if utterance.strip_edges().is_empty():
		return false
	var result: Dictionary = simulation_runtime.call(
		"submit_player_utterance", player_body, active_session_id, utterance
	)
	if not bool(result.get("accepted", false)):
		_status.text = "پیام ارسال نشد: %s" % str(result.get("reason", "unknown"))
		return false
	_transcript.append_text("تو: " + utterance + "\n")
	_utterance_input.clear()
	_utterance_input.editable = false
	_send_button.disabled = true
	_status.text = "پیام ثبت شد. تولید پاسخ طبیعی NPC هنوز به موتور گفتگو متصل نشده است."
	return true


func close_conversation() -> void:
	if not active_session_id.is_empty() and simulation_runtime != null:
		simulation_runtime.call("end_player_conversation", active_session_id, "player_closed_chat")
	active_session_id = ""
	active_target_id = ""
	if _panel != null:
		_panel.visible = false
	if _utterance_input != null:
		_utterance_input.clear()
		_utterance_input.editable = true
	if _send_button != null:
		_send_button.disabled = false


func get_active_session_id() -> String:
	return active_session_id


func _on_text_submitted(_text: String) -> void:
	submit_draft()
