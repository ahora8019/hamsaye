extends SceneTree

const RouteGraph = preload("res://scripts/world/location_route_graph.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var graph = RouteGraph.new()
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
