extends RefCounted
## NavGrid (AStarGrid2D) tests against the generated ArenaLayout.


func test_center_and_obstacles_are_blocked() -> Array:
	var nav := NavGrid.new()
	if not nav.is_solid_cell(NavGrid.world_to_cell(Vector3(0, 0, 0))):
		return [false, "central platform should be solid for bots"]
	if not nav.is_solid_cell(NavGrid.world_to_cell(Vector3(-10.5, 0, -10.0))):
		return [false, "container cell should be solid"]
	if nav.is_solid_cell(NavGrid.world_to_cell(Vector3(0, 0, 15.0))):
		return [false, "player spawn should be free"]
	return [true, ""]


func test_path_across_arena_exists_and_stays_free() -> Array:
	var nav := NavGrid.new()
	var from := Vector3(0, 0, 15)
	var to := Vector3(0, 0, -18)
	var path := nav.find_path(from, to)
	if path.size() < 2:
		return [false, "path too short: %d points" % path.size()]
	for p in path:
		if nav.is_solid_cell(NavGrid.world_to_cell(p)):
			return [false, "waypoint %s is inside a solid cell" % str(p)]
	var end_d := Vector2(path[path.size() - 1].x - to.x, path[path.size() - 1].z - to.z).length()
	if end_d > 1.6:
		return [false, "path does not reach the goal (end distance %f)" % end_d]
	return [true, ""]


func test_path_from_each_gate_reaches_player_spawn() -> Array:
	var nav := NavGrid.new()
	var spawn := Vector3(ArenaLayout.PLAYER_SPAWN.x, 0, ArenaLayout.PLAYER_SPAWN.y)
	for g: Dictionary in ArenaLayout.GATES:
		var from := Vector3(float(g.x), 0, float(g.z))
		var path := nav.find_path(from, spawn)
		if path.size() < 2:
			return [false, "no path from gate %d" % int(g.id)]
		var last := path[path.size() - 1]
		if Vector2(last.x - spawn.x, last.z - spawn.z).length() > 1.6:
			return [false, "gate %d path ends far from spawn" % int(g.id)]
	return [true, ""]


func test_nearest_free_cell_escapes_solids() -> Array:
	var nav := NavGrid.new()
	var c := nav.nearest_free_cell(NavGrid.world_to_cell(Vector3(0, 0, 0)))
	if nav.is_solid_cell(c):
		return [false, "nearest_free_cell returned a solid cell"]
	var p := nav.clamp_free_point(Vector3(-10.5, 0, -10.0))
	if not nav.is_free(p):
		return [false, "clamp_free_point returned a blocked point"]
	return [true, ""]


func test_grid_los() -> Array:
	var nav := NavGrid.new()
	var open := nav.grid_los(Vector3(-2, 0, 15), Vector3(2, 0, 15))
	var blocked := nav.grid_los(Vector3(0, 0, 15), Vector3(0, 0, -15))
	return [open and not blocked, "grid LOS wrong (open=%s blocked=%s)" % [str(open), str(blocked)]]


func test_path_smoothing_reduces_waypoints() -> Array:
	var nav := NavGrid.new()
	var path := nav.find_path(Vector3(15, 0, 15), Vector3(15, 0, -15))
	# raw grid path would be ~30 cells; smoothing should cut it down a lot
	return [
		path.size() > 1 and path.size() < 18, "unexpected smoothed path length %d" % path.size()
	]
