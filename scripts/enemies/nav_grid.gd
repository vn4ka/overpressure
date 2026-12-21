class_name NavGrid
extends RefCounted
## 1 m A* grid over the active open world for bot pathfinding (AStarGrid2D), built from ArenaLayout.
## Built by rasterising every blocking obstacle's OBB into the grid (fast for 120 x 120 m).

const INFLATE := 0.55
const WALL_MARGIN := 1.7
const BLOCK_KINDS := ["container", "barrier", "crate", "pillar", "column", "tank", "building"]

var _astar := AStarGrid2D.new()
var _solid: Array[bool] = []
var _half := 60.0
var _size := 120


func _init() -> void:
	_half = ArenaLayout.half
	_size = int(round(_half * 2.0))
	_astar.region = Rect2i(0, 0, _size, _size)
	_astar.cell_size = Vector2(1.0, 1.0)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_build()


static func world_to_cell(pos: Vector3) -> Vector2i:
	var half := ArenaLayout.half
	var size := int(round(half * 2.0))
	return Vector2i(
		clampi(int(floor(pos.x + half)), 0, size - 1), clampi(int(floor(pos.z + half)), 0, size - 1)
	)


static func cell_to_world(c: Vector2i) -> Vector3:
	var half := ArenaLayout.half
	return Vector3(-half + (float(c.x) + 0.5), 0.0, -half + (float(c.y) + 0.5))


func _cell_center(c: Vector2i) -> Vector3:
	return cell_to_world(c)


func _raster_obb(o: Dictionary, inflate: float) -> void:
	var yaw := deg_to_rad(float(o.yaw))
	var cs := cos(yaw)
	var sn := sin(yaw)
	var hx := float(o.sx) * 0.5 + inflate
	var hz := float(o.sz) * 0.5 + inflate
	var ox := float(o.x)
	var oz := float(o.z)
	var ex := absf(hx * cs) + absf(hz * sn)
	var ez := absf(hx * sn) + absf(hz * cs)
	var i0 := clampi(int(floor(ox - ex + _half)), 0, _size - 1)
	var i1 := clampi(int(floor(ox + ex + _half)), 0, _size - 1)
	var j0 := clampi(int(floor(oz - ez + _half)), 0, _size - 1)
	var j1 := clampi(int(floor(oz + ez + _half)), 0, _size - 1)
	for j in range(j0, j1 + 1):
		var wz := -_half + (float(j) + 0.5)
		for i in range(i0, i1 + 1):
			var idx := j * _size + i
			if _solid[idx]:
				continue
			var wx := -_half + (float(i) + 0.5)
			var dx := wx - ox
			var dz := wz - oz
			var lx := dx * cs - dz * sn
			var lz := dx * sn + dz * cs
			if absf(lx) <= hx and absf(lz) <= hz:
				_solid[idx] = true


func _build() -> void:
	_solid.resize(_size * _size)
	_solid.fill(false)
	var restrict_walk: bool = ArenaLayout.needs_walk_whitelist()
	# world boundary margin + the central round platform (+ walk whitelist on generated worlds)
	for j in _size:
		for i in _size:
			var wx := -_half + (float(i) + 0.5)
			var wz := -_half + (float(j) + 0.5)
			if absf(wx) > _half - WALL_MARGIN or absf(wz) > _half - WALL_MARGIN:
				_solid[j * _size + i] = true
				continue
			if restrict_walk and not ArenaLayout.point_in_walk(wx, wz):
				_solid[j * _size + i] = true
				continue
			if (
				ArenaLayout.center_radius > 0.0
				and Vector2(wx, wz).length() < ArenaLayout.center_radius + 0.65
			):
				_solid[j * _size + i] = true
	for o: Dictionary in ArenaLayout.obstacles:
		if str(o.kind) in BLOCK_KINDS:
			_raster_obb(o, INFLATE)
	_astar.update()
	for j in _size:
		for i in _size:
			if _solid[j * _size + i]:
				_astar.set_point_solid(Vector2i(i, j), true)


func is_solid_cell(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= _size or c.y >= _size:
		return true
	return _solid[c.y * _size + c.x]


func is_free(pos: Vector3) -> bool:
	return not is_solid_cell(world_to_cell(pos))


func nearest_free_cell(c: Vector2i, max_ring: int = 12) -> Vector2i:
	var cc := Vector2i(clampi(c.x, 0, _size - 1), clampi(c.y, 0, _size - 1))
	if not is_solid_cell(cc):
		return cc
	for r in range(1, max_ring + 1):
		var best := Vector2i(-1, -1)
		var best_d := 1.0e9
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if absi(di) != r and absi(dj) != r:
					continue
				var c2 := cc + Vector2i(di, dj)
				if c2.x < 0 or c2.y < 0 or c2.x >= _size or c2.y >= _size:
					continue
				if is_solid_cell(c2):
					continue
				var d := float(di * di + dj * dj)
				if d < best_d:
					best_d = d
					best = c2
		if best.x >= 0:
			return best
	return cc


## Nearest free world point (y = 0 plane) to pos.
func clamp_free_point(pos: Vector3) -> Vector3:
	var c := nearest_free_cell(world_to_cell(pos))
	return cell_to_world(c)


func grid_los(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var dist := d.length()
	if dist < 0.01:
		return true
	var steps := int(ceil(dist / 0.3))
	for k in range(steps + 1):
		var p := a + (b - a) * (float(k) / float(steps))
		if is_solid_cell(world_to_cell(p)):
			return false
	return true


## Path in world coordinates (y = 0) from `from` to `to`, smoothed with grid line-of-sight.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := nearest_free_cell(world_to_cell(Vector3(from.x, 0.0, from.z)))
	var goal := nearest_free_cell(world_to_cell(Vector3(to.x, 0.0, to.z)))
	var out := PackedVector3Array()
	var ids := _astar.get_id_path(start, goal)
	if ids.is_empty():
		out.append(cell_to_world(goal))
		return out
	var pts: Array[Vector3] = []
	for c: Vector2i in ids:
		pts.append(cell_to_world(c))
	# string pulling: skip waypoints while direct grid LOS exists
	var anchor: Vector3 = pts[0]
	out.append(anchor)
	var i := 1
	while i < pts.size() - 1:
		if not grid_los(anchor, pts[i + 1]):
			anchor = pts[i]
			out.append(anchor)
		i += 1
	if pts.size() > 1:
		out.append(pts[pts.size() - 1])
	return out
