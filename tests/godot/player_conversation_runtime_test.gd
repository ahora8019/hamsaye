extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load for player conversation runtime tests.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	var slice := world.get_node_or_null("FirstSlice")
	var runtime = slice.get_node_or_null("NpcSimulationRuntime") if slice != null else null
	var player := world.get_node_or_null("Player") as CharacterBody3D
	var yui = slice.get_node_or_null("Npc_Yui") if slice != null else null
	var yui_body := yui.get_node_or_null("Body") as CharacterBody3D if yui != null else null
	_expect(runtime != null and player != null and yui_body != null, "The scene must provide runtime, player body, and Yui actor.")
	if runtime == null or player == null or yui_body == null:
		quit(1)
		return

	_expect(runtime.has_method("begin_player_conversation"), "Runtime must expose a physically validated player conversation start API.")
	_expect(runtime.has_method("submit_player_utterance"), "Runtime must expose a player utterance submission API.")
	_expect(runtime.has_method("submit_npc_conversation_response"), "Runtime must expose a target NPC response API.")
	_expect(runtime.has_method("end_player_conversation"), "Runtime must expose a player disengage API.")
	if not runtime.has_method("begin_player_conversation"):
		quit(1)
		return

	player.global_position = yui_body.global_position + Vector3(1.0, 0.0, 0.0)
	var event_count_before := _world_event_count(runtime)
	var yui_memory_count_before: int = runtime.get_npc_snapshot("yui").get("memories", []).size()
	var start: Dictionary = runtime.call("begin_player_conversation", player, "yui", "greeting")
	_expect(start.get("started", false), "A nearby, available NPC should accept a valid player conversation request.")
	var session: Dictionary = start.get("session", {})
	var session_id := str(session.get("session_id", ""))
	_expect(not session_id.is_empty(), "A started player conversation must return a session id.")
	_expect(session.get("next_speaker_id") == "player", "The player must own the first turn.")

	var utterance := "  سلام Yui، امروز حالت چطوره؟ 🌸  "
	var player_turn: Dictionary = runtime.call("submit_player_utterance", player, session_id, utterance)
	_expect(player_turn.get("accepted", false), "A nearby player should be able to submit free-form text.")
	_expect(player_turn.get("turn", {}).get("text", "") == utterance, "Runtime must preserve the exact player-entered text.")
	_expect(runtime.call("get_player_conversation_session", session_id).get("next_speaker_id") == "yui", "The NPC should own the turn after the player submits text.")

	var proposal: Dictionary = runtime.call("propose_npc_conversation_response", player, session_id)
	_expect(proposal.get("response_type") == "answer", "Runtime should expose a deterministic advisory response proposal for a neutral context.")
	_expect(proposal.get("authoritative") == false, "Runtime response proposals must remain non-authoritative.")
	_expect(runtime.call("get_player_conversation_session", session_id).get("turns", []).size() == 1, "Requesting a response proposal must not commit an NPC turn.")

	var npc_turn: Dictionary = runtime.call("submit_npc_conversation_response", player, session_id, "ask_back")
	_expect(npc_turn.get("accepted", false), "The target NPC should be able to submit a supported response action.")
	_expect(runtime.call("get_player_conversation_session", session_id).get("next_speaker_id") == "player", "The player should receive the next turn after the NPC response.")

	var event_count_after := _world_event_count(runtime)
	var yui_memory_count_after: int = runtime.get_npc_snapshot("yui").get("memories", []).size()
	_expect(event_count_after == event_count_before, "Player conversation turns must not fabricate authoritative world events.")
	_expect(yui_memory_count_after == yui_memory_count_before, "Player conversation turns must not write NPC memories before a future explicit commit contract.")

	var ended: Dictionary = runtime.call("end_player_conversation", session_id, "player_closed_chat")
	_expect(ended.get("status") == "disengaged", "The player must be able to end the conversation explicitly.")

	# A physically distant player must not start a conversation merely because
	# the target's scheduled destination or current district is known.
	player.global_position = Vector3(0.0, 0.9, 8.0)
	var distant: Dictionary = runtime.call("begin_player_conversation", player, "yui", "greeting")
	_expect(not distant.get("started", false), "Out-of-range player conversation requests must be rejected.")

	if failures > 0:
		push_error("Player conversation runtime tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye player conversation runtime tests passed.")
	quit(0)


func _world_event_count(runtime: Node) -> int:
	var simulation_world = runtime.get("simulation_world")
	if simulation_world == null:
		return -1
	return simulation_world.event_log.snapshot().size()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
