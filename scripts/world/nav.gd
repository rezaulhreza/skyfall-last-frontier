class_name Nav
extends RefCounted
## 1 m grid A* over the island top. Walls, props, water and fallen shards are blocked cells.
const O := 204
const N := 408
var grid := AStarGrid2D.new()
var blocks := {} # cell -> count
func setup(w: World) -> void:
	grid.region = Rect2i(0, 0, N, N); grid.cell_size = Vector2.ONE; grid.offset = Vector2(0.5 - O, 0.5 - O)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE; grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for z in N:
		for x in N:
			var wx := x + 0.5 - O; var wz := z + 0.5 - O
			var i := w.cell_index(wx, wz)
			if i < 0 or w.sid[i] < 0: grid.set_point_solid(Vector2i(x, z)); continue
			var h := w.heights; var n := w.n; var k := (i / (n - 1)) * n + i % (n - 1)
			var steep := maxf(maxf(absf(h[k] - h[k + 1]), absf(h[k] - h[k + n])), absf(h[k] - h[k + n + 1]) * 0.7)
			if steep > 2.1: grid.set_point_solid(Vector2i(x, z))
			elif w.water_depth(Vector3(wx, h[k], wz)) > 0.9: grid.set_point_weight_scale(Vector2i(x, z), 5.0)
			elif steep > 1.2: grid.set_point_weight_scale(Vector2i(x, z), 1.8)
func cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x) + O, floori(p.z) + O)
func block(c: Vector2i, on: bool) -> void:
	if not grid.is_in_boundsv(c): return
	var k: int = blocks.get(c, 0) + (1 if on else -1); blocks[c] = maxi(k, 0)
	if on: grid.set_point_solid(c, true)
	elif k <= 0 and G.world.ground(c.x + 0.5 - O, c.y + 0.5 - O) > -900.0: grid.set_point_solid(c, false)
func block_disc(p: Vector3, r: float, on: bool) -> void:
	for x in range(floori(p.x - r), ceili(p.x + r)):
		for z in range(floori(p.z - r), ceili(p.z + r)):
			if Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() < r + 0.25: block(Vector2i(x + O, z + O), on)
func close_shard(s: Shard) -> void:
	for i in s.cells:
		var x := int(i % (G.world.n - 1)) * 2; var z := int(i / (G.world.n - 1)) * 2
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var c := Vector2i(x, z) + d
			if grid.is_in_boundsv(c): grid.set_point_solid(c, true)
func danger_shard(s: Shard) -> void:
	for i in s.cells:
		var x := int(i % (G.world.n - 1)) * 2; var z := int(i / (G.world.n - 1)) * 2
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var c := Vector2i(x, z) + d
			if grid.is_in_boundsv(c): grid.set_point_weight_scale(c, 6.0)
func open_near(p: Vector3, r := 6) -> Vector2i:
	var c := cell(p); if grid.is_in_boundsv(c) and not grid.is_point_solid(c): return c
	for k in range(1, r + 1):
		for x in range(-k, k + 1):
			for z in ([-k, k] if absi(x) != k else range(-k, k + 1)):
				var q := c + Vector2i(x, z)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q): return q
	return Vector2i(-1, -1)
func path(a: Vector3, b: Vector3) -> PackedVector2Array:
	var ca := open_near(a); var cb := open_near(b)
	if ca.x < 0 or cb.x < 0: return PackedVector2Array()
	return grid.get_point_path(ca, cb, true)
