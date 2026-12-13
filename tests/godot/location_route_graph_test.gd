extends SceneTree

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_expect(packed != null, "Main scene must load before checking the route graph.")
	if packed == null:
		quit(1)
		return

	var world := packed.instantiate()
	root.add_child(world)
	var slice := world.get_node_or_null("FirstSlice")
	var graph = slice.get_node_or_null("LocationRouteGraph") if slice != null else null
	_expect(graph != null, "FirstSlice must expose its LocationRouteGraph service.")
	if graph == null:
		quit(1)
		return

	var required_locations := [
		"school",
		"residential",
		"cafe",
		"bookshop",
		"park"
	]
	for location_id in required_locations:
		_expect(graph.has_location(location_id), "Route graph is missing location: " + location_id)

	var route: Array = graph.find_route("school", "park")
	_expect(not route.is_empty(), "School must have a traversable route to the park.")
	if not route.is_empty():
		_expect(route.front() == "school", "Route must begin at the requested origin.")
		_expect(route.back() == "park", "Route must end at the requested destination.")

	_expect(
		not graph.find_route("park", "school").is_empty(),
		"Pedestrian routes must be traversable in both directions."
	)
	_expect(
		graph.find_route("school", "unknown").is_empty(),
		"Unknown destinations must return an empty route."
	)
	_expect(
		graph.get_location_position("cafe") is Vector3,
		"Every known destination must expose a world-space anchor."
	)
	_expect(
		graph.get_neighbors("unknown").is_empty(),
		"Unknown locations must not expose route neighbors."
	)

	# P-001: physical presence must be resolved from authored district regions,
	# not from a tiny radius around a route destination anchor.
	_expect(
		graph.get_location_at_position(Vector3(0.0, 0.9, -17.0)) == "school",
		"An NPC standing inside the school building footprint must be classified as at school."
	)
	_expect(
		graph.get_location_at_position(Vector3(-27.0, 0.9, -15.0)) == "residential",
		"A resident standing beside a home must be classified inside the residential district."
	)
	_expect(
		graph.get_location_at_position(Vector3(17.0, 0.9, 8.0)) == "cafe",
		"An NPC inside the cafe building footprint must be classified at the cafe."
	)
	_expect(
		graph.get_location_at_position(Vector3(26.0, 0.9, 8.0)) == "bookshop",
		"An NPC inside the bookshop building footprint must be classified at the bookshop."
	)
	_expect(
		graph.get_location_at_position(Vector3(23.0, 0.9, -25.0)) == "park",
		"An NPC anywhere inside the park region must be classified at the park."
	)
	_expect(
		graph.get_location_at_position(Vector3(0.0, 0.9, 25.0)).is_empty(),
		"An NPC outside all authored location regions must have no verified location."
	)
	_expect(
		graph.get_location_at_position(Vector3(INF, 0.0, 0.0)).is_empty(),
		"Non-finite world positions must never resolve to a location."
	)
	_expect(
		graph.get_location_at_position(Vector3.ZERO, -1.0).is_empty(),
		"Negative region tolerance must be rejected."
	)

	if failures > 0:
		push_error("Hamsaye route graph tests failed: %d" % failures)
		quit(1)
		return

	print("Hamsaye route graph tests passed.")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
