class_name NavGrid
extends RefCounted
## 1 m A* grid over the arena for bot pathfinding (AStarGrid2D), built from ArenaLayout.

const HALF := 24.0
const SIZE := 48
const INFLATE := 0.55
const WALL_MARGIN := 1.7
const BLOCK_KINDS := ["container", "barrier", "crate", "pillar", "column"]

var _astar := AStarGrid2D.new()
var _solid: Array[bool] = []


func _init() -> void:
	_astar.region = Rect2i(0, 0, SIZE, SIZE)
	_astar.cell_size = Vector2(1.0, 1.0)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_build()


static func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(int(floor(pos.x + HALF)), 0, SIZE - 1), clampi(int(floor(pos.z + HALF)), 0, SIZE - 1)
	)


static func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(-HALF + (float(c.x) + 0.5), 0.0, -HALF + (float(c.y) + 0.5))


func _cell_center(c: Vector2i) -> Vector3:
	return cell_to_world(c)


func _is_blocked_point(x: float, z: float) -> bool:
	if absf(x) > HALF - WALL_MARGIN or absf(z) > HALF - WALL_MARGIN:
		return true
	if Vector2(x, z).length() < ArenaLayout.CENTER_RADIUS + 0.65:
		return true
	for o: Dictionary in ArenaLayout.OBSTACLES:
		if not (o.kind in BLOCK_KINDS):
			continue
		var yaw := deg_to_rad(float(o.yaw))
		var c := cos(yaw)
		var s := sin(yaw)
		var dx := x - float(o.x)
		var dz := z - float(o.z)
		var lx := dx * c - dz * s
		var lz := dx * s + dz * c
		if absf(lx) <= float(o.sx) * 0.5 + INFLATE and absf(lz) <= float(o.sz) * 0.5 + INFLATE:
			return true
	return false


func _build() -> void:
	_solid.resize(SIZE * SIZE)
	for j in SIZE:
		for i in SIZE:
			var center := cell_to_world(Vector2i(i, j))
			var blocked := _is_blocked_point(center.x, center.z)
			_solid[j * SIZE + i] = blocked
	_astar.update()
	for j in SIZE:
		for i in SIZE:
			if _solid[j * SIZE + i]:
				_astar.set_point_solid(Vector2i(i, j), true)


func is_solid_cell(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= SIZE or c.y >= SIZE:
		return true
	return _solid[c.y * SIZE + c.x]


func is_free(pos: Vector3) -> bool:
	return not is_solid_cell(world_to_cell(pos))


func nearest_free_cell(c: Vector2i, max_ring: int = 10) -> Vector2i:
	var cc := Vector2i(clampi(c.x, 0, SIZE - 1), clampi(c.y, 0, SIZE - 1))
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
				if c2.x < 0 or c2.y < 0 or c2.x >= SIZE or c2.y >= SIZE:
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
