extends NavigationRegion3D
class_name HamsayeNpcNavigationRegion

signal navigation_ready

var is_navigation_ready: bool = false
var navigation_failure_reason: String = ""


func _ready() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_mesh.geometry_source_group_name = &"npc_navigation_geometry"
	nav_mesh.geometry_collision_mask = 1
	nav_mesh.agent_radius = 0.35
	nav_mesh.agent_height = 1.8
	nav_mesh.agent_max_climb = 0.3
	nav_mesh.agent_max_slope = 35.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.filter_walkable_low_height_spans = true
	nav_mesh.filter_ledge_spans = true
	navigation_mesh = nav_mesh
	bake_finished.connect(_on_bake_finished)
	bake_navigation_mesh(true)


func _on_bake_finished() -> void:
	# Region data is uploaded first; the navigation map becomes queryable only
	# after the NavigationServer synchronizes on a physics frame.
	await get_tree().physics_frame
	var polygon_count := navigation_mesh.get_polygon_count() if navigation_mesh != null else 0
	is_navigation_ready = polygon_count > 0
	if not is_navigation_ready:
		navigation_failure_reason = "empty_navigation_mesh"
		push_error("NPC NavigationRegion3D bake produced no walkable polygons.")
	navigation_ready.emit()
