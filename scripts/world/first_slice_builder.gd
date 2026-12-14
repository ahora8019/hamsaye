extends Node3D
## Deterministic, lightweight first-slice greybox for layout C.
## All dimensions are provisional Godot world units (metres).

const GROUND_Y := 0.04
const PATH_COLOR := Color(0.58, 0.56, 0.49)
const GREEN_COLOR := Color(0.30, 0.43, 0.31)
const BUILDING_COLOR := Color(0.68, 0.65, 0.59)
const SHOP_COLOR := Color(0.72, 0.57, 0.43)
const WATER_COLOR := Color(0.25, 0.48, 0.58, 0.72)
const ROUTE_GRAPH_SCRIPT = preload("res://scripts/world/location_route_graph.gd")
const NPC_LOCATION_ADAPTER_SCRIPT = preload("res://scripts/world/npc_location_adapter.gd")
const NPC_SIMULATION_RUNTIME_SCRIPT = preload("res://scripts/world/npc_simulation_runtime.gd")
const NPC_PERCEPTION_SYSTEM_SCRIPT = preload("res://scripts/world/npc_perception_system.gd")
const NPC_NAVIGATION_REGION_SCRIPT = preload("res://scripts/world/npc_navigation_region.gd")
const NPC_ACTOR_SCENE = preload("res://scenes/npc/npc_actor.tscn")


func _ready() -> void:
	_build_school()
	_build_residential_block()
	_build_shopping_street()
	_build_green_wedge()
	_build_pedestrian_loop()
	_build_waterway_reserve()
	_build_outer_hills()
	_build_npc_navigation_region()
	_build_route_graph()
	_build_npc_perception_system()
	_build_npc_simulation_runtime()
	_build_npc_actors()


func _build_npc_navigation_region() -> void:
	# NavigationRegion3D must be a sibling of FirstSlice so its bake root can
	# include the world Ground and the generated static building colliders.
	var world_root := get_parent()
	if world_root == null:
		push_error("FirstSlice cannot create NPC navigation without a world root.")
		return
	var ground := world_root.get_node_or_null("Ground") as StaticBody3D
	if ground != null:
		ground.add_to_group("npc_navigation_geometry")
	var region := NavigationRegion3D.new()
	region.name = "NpcNavigationRegion"
	region.set_script(NPC_NAVIGATION_REGION_SCRIPT)
	world_root.add_child.call_deferred(region)


func _build_route_graph() -> void:
	var route_graph := Node.new()
	route_graph.name = "LocationRouteGraph"
	route_graph.set_script(ROUTE_GRAPH_SCRIPT)
	add_child(route_graph)

	var npc_location_adapter := Node.new()
	npc_location_adapter.name = "NpcLocationAdapter"
	npc_location_adapter.set_script(NPC_LOCATION_ADAPTER_SCRIPT)
	npc_location_adapter.route_graph = route_graph
	add_child(npc_location_adapter)


func _build_npc_perception_system() -> void:
	var perception_system := Node.new()
	perception_system.name = "NpcPerceptionSystem"
	perception_system.set_script(NPC_PERCEPTION_SYSTEM_SCRIPT)
	add_child(perception_system)


func _build_school() -> void:
	var school := Node3D.new()
	school.name = "School"
	add_child(school)
	_add_solid_box(school, "MainBuilding", Vector3(16, 6, 9), Vector3(0, 3, -17), BUILDING_COLOR)
	_add_visual_box(school, "FrontCourtyard", Vector3(22, 0.08, 7), Vector3(0, GROUND_Y, -8), GREEN_COLOR)


func _build_residential_block() -> void:
	var district := Node3D.new()
	district.name = "ResidentialBlock"
	add_child(district)
	var homes := [
		Vector3(-27, 2, -15),
		Vector3(-19, 2, -15),
		Vector3(-27, 2, -5),
		Vector3(-19, 2, -5)
	]
	for index in range(homes.size()):
		_add_solid_box(district, "Home_%02d" % index, Vector3(6, 4, 6), homes[index], BUILDING_COLOR)


func _build_shopping_street() -> void:
	var district := Node3D.new()
	district.name = "ShoppingCafeStreet"
	add_child(district)
	_add_solid_box(district, "Cafe", Vector3(7, 4, 7), Vector3(17, 2, 8), SHOP_COLOR)
	_add_solid_box(district, "Bookshop", Vector3(7, 4, 7), Vector3(26, 2, 8), BUILDING_COLOR)
	_add_visual_box(district, "PedestrianPromenade", Vector3(20, 0.08, 5), Vector3(21.5, GROUND_Y, 14), PATH_COLOR)


func _build_green_wedge() -> void:
	var green := Node3D.new()
	green.name = "GreenWedge"
	add_child(green)
	_add_visual_box(green, "ParkGround", Vector3(19, 0.08, 17), Vector3(23, GROUND_Y, -25), GREEN_COLOR)
	_add_visual_box(green, "MeadowPath", Vector3(2.2, 0.06, 14), Vector3(18, 0.10, -25), PATH_COLOR)


func _build_pedestrian_loop() -> void:
	var loop := Node3D.new()
	loop.name = "PedestrianLoop"
	add_child(loop)
	_add_visual_box(loop, "WestPath", Vector3(2.4, 0.06, 23), Vector3(-12, 0.09, -2), PATH_COLOR)
	_add_visual_box(loop, "NorthPath", Vector3(27, 0.06, 2.4), Vector3(1.5, 0.09, -10), PATH_COLOR)
	_add_visual_box(loop, "EastPath", Vector3(2.4, 0.06, 26), Vector3(15, 0.09, 1), PATH_COLOR)
	_add_visual_box(loop, "SouthPath", Vector3(29, 0.06, 2.4), Vector3(1.5, 0.09, 14), PATH_COLOR)
	_add_visual_box(loop, "GreenConnection", Vector3(2.4, 0.06, 12), Vector3(18, 0.09, -15), PATH_COLOR)


func _build_waterway_reserve() -> void:
	var reserve := Node3D.new()
	reserve.name = "WaterwayReserve"
	add_child(reserve)
	_add_visual_box(reserve, "ReservedCorridor", Vector3(72, 0.04, 5), Vector3(0, 0.025, 34), WATER_COLOR)


func _build_outer_hills() -> void:
	var hills := Node3D.new()
	hills.name = "OuterGreenHills"
	add_child(hills)
	_add_hill(hills, "WestHill", Vector3(-34, 2.5, -31), Vector3(11, 5, 10))
	_add_hill(hills, "NorthHill", Vector3(5, 3.0, -37), Vector3(15, 6, 8))
	_add_hill(hills, "EastHill", Vector3(34, 2.5, -28), Vector3(10, 5, 12))


func _add_solid_box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.add_to_group("npc_navigation_geometry")
	body.name = node_name
	body.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	parent.add_child(body)


func _add_visual_box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	visual.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = position
	visual.material_override = _material(color)
	parent.add_child(visual)


func _add_hill(parent: Node3D, node_name: String, position: Vector3, scale: Vector3) -> void:
	var hill := MeshInstance3D.new()
	hill.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	hill.mesh = mesh
	hill.position = position
	hill.scale = scale
	hill.material_override = _material(GREEN_COLOR.darkened(0.12))
	parent.add_child(hill)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material


func _build_npc_simulation_runtime() -> void:
	var runtime := Node.new()
	runtime.name = "NpcSimulationRuntime"
	runtime.set_script(NPC_SIMULATION_RUNTIME_SCRIPT)
	runtime.call("configure", [
		{
			"npc_id": "mina",
			"social_profile": {"initiative": 0.35, "temperament": "balanced"},
			"schedule": [
				{"activity_id": "morning_at_school", "location_id": "school", "start_minute": 420, "end_minute": 421},
				{"activity_id": "visit_cafe", "location_id": "cafe", "start_minute": 421, "end_minute": 720},
				{"activity_id": "afternoon_at_park", "location_id": "park", "start_minute": 720, "end_minute": 1080},
				{"activity_id": "evening_at_home", "location_id": "residential", "start_minute": 1080, "end_minute": 1440}
			]
		},
		{
			"npc_id": "yui",
			"social_profile": {"initiative": 0.25, "temperament": "reserved"},
			"schedule": [
				{"activity_id": "morning_at_home", "location_id": "residential", "start_minute": 420, "end_minute": 422},
				{"activity_id": "morning_at_park", "location_id": "park", "start_minute": 422, "end_minute": 1080},
				{"activity_id": "evening_at_home", "location_id": "residential", "start_minute": 1080, "end_minute": 1440}
			]
		}
	], 1, 420)
	runtime.call("add_npc_goal", "mina", {
		"goal_id": "eat_lunch",
		"kind": "short_term",
		"action": "eat_snack",
		"need": "hunger",
		"priority": 0.8,
		"preferred_location": "cafe",
		"preferred_activity": "visit_cafe",
	})
	runtime.call("register_npc_behavior_option", "mina", {
		"option_id": "eat_snack_option",
		"action": "eat_snack",
		"serves_needs": ["hunger"],
	})
	runtime.call("add_npc_goal", "yui", {
		"goal_id": "quiet_park_break",
		"kind": "short_term",
		"action": "rest_in_park",
		"need": "energy",
		"priority": 0.52,
		"preferred_location": "park",
		"preferred_activity": "morning_at_park",
	})
	runtime.call("register_npc_behavior_option", "yui", {
		"option_id": "rest_in_park_option",
		"action": "rest_in_park",
		"serves_needs": ["energy"],
	})
	add_child(runtime)


func _build_npc_actors() -> void:
	_add_npc_actor("mina", "Npc_Mina", "school")
	_add_npc_actor("yui", "Npc_Yui", "residential", Vector3(-3.0, 0.0, 1.5))


func _add_npc_actor(npc_id: String, actor_name: String, start_location_id: String, spawn_offset: Vector3 = Vector3.ZERO) -> void:
	var npc := NPC_ACTOR_SCENE.instantiate()
	npc.name = actor_name
	npc.npc_id = npc_id
	npc.position = ROUTE_GRAPH_SCRIPT.LOCATION_POSITIONS[start_location_id] + spawn_offset
	add_child(npc)
