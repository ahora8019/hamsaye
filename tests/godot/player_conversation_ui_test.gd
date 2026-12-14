extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load with the player conversation UI.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	var ui = world.get_node_or_null("PlayerConversationUI")
	var player := world.get_node_or_null("Player") as CharacterBody3D
	var slice := world.get_node_or_null("FirstSlice")
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var yui = slice.get_node_or_null("Npc_Yui") if slice != null else null
	var yui_body := yui.get_node_or_null("Body") as CharacterBody3D if yui != null else null
	_expect(ui != null and player != null and runtime != null and yui_body != null, "The scene must provide the player conversation UI, player, runtime, and Yui.")
	if ui == null or player == null or runtime == null or yui_body == null:
		quit(1)
		return

	_expect(ui.get_node_or_null("ConversationPanel") != null, "The conversation panel must be created.")
	var mobile_controls = world.get_node_or_null("MobileControls")
	_expect(
		mobile_controls != null and mobile_controls.get_node_or_null("TouchOverlay/TalkButton") != null,
		"Mobile controls must expose a Talk button."
	)

	player.global_position = yui_body.global_position + Vector3(1.0, 0.0, 0.0)
	_expect(ui.call("open_nearest_conversation"), "The UI should open a session with the nearest in-range NPC.")
	_expect(ui.get_node("ConversationPanel").visible, "Starting a conversation must reveal the panel.")
	var session_id := str(ui.call("get_active_session_id"))
	_expect(not session_id.is_empty(), "The UI must retain the active session id.")

	var input := ui.get_node("ConversationPanel/ConversationContent/Composer/UtteranceInput") as LineEdit
	var send_button := ui.get_node("ConversationPanel/ConversationContent/Composer/SendButton") as Button
	var status := ui.get_node("ConversationPanel/ConversationContent/ConversationStatus") as Label
	var utterance := "  سلام Yui، امروز حالت چطوره؟ 🌸  "
	input.text = utterance
	_expect(ui.call("submit_draft"), "The UI should submit a non-empty player draft.")
	var session: Dictionary = runtime.call("get_player_conversation_session", session_id)
	_expect(session.get("turns", []).size() == 1, "The UI must create exactly one player turn.")
	_expect(session.get("turns", [])[0].get("text", "") == utterance, "The UI must preserve the exact typed text.")
	_expect(not input.editable and send_button.disabled, "The composer must wait for an NPC response before accepting another turn.")
	_expect(status.text.contains("تولید پاسخ طبیعی"), "The UI must disclose that natural NPC response generation is not connected yet.")

	ui.call("close_conversation")
	_expect(not ui.get_node("ConversationPanel").visible, "Closing must hide the conversation panel.")
	_expect(ui.call("get_active_session_id").is_empty(), "Closing must clear the UI's active session handle.")
	_expect(runtime.call("get_player_conversation_session", session_id).get("status") == "disengaged", "Closing must explicitly disengage the runtime session.")

	player.global_position = Vector3(0.0, 0.9, 8.0)
	_expect(not ui.call("open_nearest_conversation"), "The UI must not open a conversation with a distant NPC.")

	if failures > 0:
		push_error("Player conversation UI tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye player conversation UI tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
