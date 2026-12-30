class_name Structures
extends Node3D
## Unified 4 x 4 x 3 m build grid for city buildings and player pieces, with a support graph.
## key = (i, level, j, slot): slot 0 floor, 1 wall on -z edge, 2 wall on -x edge, 3 ramp, 4 roof cap, 5 / 6 parapet on -z / -x edge
const CELL := 4.0
const STOREY := 3.0
const OFF := 0.5
const SPAN := 4            # floors further than this from a support need gravity suspension
const SUSPEND_TIME := 20.0
const HP := {wall_plain = 190.0, wall_window = 170.0, wall_door = 170.0, wall_arch = 170.0, floor = 200.0, stairs = 180.0, parapet = 90.0, b_wall = 150.0, b_floor = 140.0, b_ramp = 140.0}
var pieces := {}
var by_edge := {}
var falling: Array = []
var held: Array[Piece] = []
var shapes := {}

func edges_of(k: Vector4i, dir := 0) -> Array:
	var i := k.x; var l := k.y; var j := k.z
	match k.w:
		0, 4: return [Vector4i(i, l, j, 0), Vector4i(i, l, j + 1, 0), Vector4i(i, l, j, 1), Vector4i(i + 1, l, j, 1)]
		1: return [Vector4i(i, l, j, 0), Vector4i(i, l + 1, j, 0), Vector4i(i, l, j, 2), Vector4i(i + 1, l, j, 2)]
		2: return [Vector4i(i, l, j, 1), Vector4i(i, l + 1, j, 1), Vector4i(i, l, j, 2), Vector4i(i, l, j + 1, 2)]
		5: return [Vector4i(i, l, j, 0)]
		6: return [Vector4i(i, l, j, 1)]
		3:
			var e := [Vector4i(i, l, j + 1, 0), Vector4i(i + 1, l, j, 1), Vector4i(i, l, j, 0), Vector4i(i, l, j, 1)] # low edge for dir 0..3
			var a: Vector4i = e[dir]; var b: Vector4i = e[(dir + 2) % 4]; b.y += 1; return [a, b]
	return []
func xf(k: Vector4i, dir := 0) -> Transform3D:
	var o := Vector3(k.x * CELL + OFF, k.y * STOREY, k.z * CELL + OFF)
	match k.w:
		0, 4: return Transform3D(Basis(Vector3.UP, dir * PI / 2.0), o + Vector3(2, 0.04, 2))
		1, 5: return Transform3D(Basis(Vector3.UP, PI if dir else 0.0), o + Vector3(2, 0, 0))
		2, 6: return Transform3D(Basis(Vector3.UP, -PI / 2.0 if dir else PI / 2.0), o + Vector3(0, 0, 2))
		3: return Transform3D(Basis(Vector3.UP, dir * PI / 2.0), o + Vector3(2, 0.02, 2))
	return Transform3D()
func _shape(kind: String) -> Array: # list of [Shape3D, Vector3 offset, rotation x]
	if shapes.has(kind): return shapes[kind]
	var bx := func(s: Vector3, p: Vector3, r := 0.0) -> Array: var b := BoxShape3D.new(); b.size = s; return [b, p, r]
	var out := []
	match kind:
		"wall_plain", "b_wall": out = [bx.call(Vector3(4, 3, 0.28), Vector3(0, 1.5, 0))]
		"wall_window": out = [bx.call(Vector3(1.45, 3, 0.28), Vector3(-1.275, 1.5, 0)), bx.call(Vector3(1.45, 3, 0.28), Vector3(1.275, 1.5, 0)), bx.call(Vector3(1.1, 0.95, 0.28), Vector3(0, 0.475, 0)), bx.call(Vector3(1.1, 0.7, 0.28), Vector3(0, 2.65, 0))]
		"wall_door": out = [bx.call(Vector3(1.12, 3, 0.28), Vector3(-1.44, 1.5, 0)), bx.call(Vector3(1.12, 3, 0.28), Vector3(1.44, 1.5, 0)), bx.call(Vector3(1.76, 0.62, 0.28), Vector3(0, 2.69, 0))]
		"wall_arch": out = [bx.call(Vector3(0.45, 3, 0.28), Vector3(-1.775, 1.5, 0)), bx.call(Vector3(0.45, 3, 0.28), Vector3(1.775, 1.5, 0)), bx.call(Vector3(3.1, 0.4, 0.28), Vector3(0, 2.8, 0))]
		"floor", "b_floor": out = [bx.call(Vector3(4, 0.22, 4), Vector3(0, -0.11, 0))]
		"parapet": out = [bx.call(Vector3(4, 0.92, 0.26), Vector3(0, 0.46, 0))]
		"stairs", "b_ramp": out = [bx.call(Vector3(3.92 if kind == "b_ramp" else 1.96, 0.16, 5.0), Vector3(0, 1.45, 0), atan2(3.0, 4.0))]
		_: var m := Assets.mesh(kind); out = [[m.create_convex_shape(true, true), Vector3.ZERO, 0.0]]
	shapes[kind] = out; return out

func add(kind: String, k: Vector4i, dir := 0, tint := Color.WHITE, trim := Color.WHITE, by: Fighter = null) -> Piece:
	if pieces.has(k): return null
	var p := Piece.new(); p.kind = kind; p.key = k; p.dir = dir; p.owner_f = by; p.tint = tint; p.max_hp = HP.get(kind, 260.0); p.hp = p.max_hp
	p.mat = "metal" if kind == "b_wall" else "wood" if kind in ["b_floor", "b_ramp"] else "stone"
	p.collision_layer = G.L_STRUCT; p.collision_mask = 0
	p.mesh = Assets.inst(kind, tint, trim); p.add_child(p.mesh)
	for s in _shape(kind): var cs := CollisionShape3D.new(); cs.shape = s[0]; cs.position = s[1]; cs.rotation.x = s[2]; p.add_child(cs)
	var t := xf(k, dir); p.shard = G.world.shard_at(t.origin.x, t.origin.z)
	if p.shard: p.transform = p.shard.global_transform.affine_inverse() * t; p.shard.add_child(p)
	else: p.transform = t; add_child(p)
	p.edges = edges_of(k, dir); pieces[k] = p
	for e in p.edges:
		if not by_edge.has(e): by_edge[e] = []
		by_edge[e].append(p)
	if kind == "b_wall": # fill the gap between the wall and uneven ground
		var gap := k.y * STOREY - G.world.ground(t.origin.x, t.origin.z)
		if gap > 0.12 and gap < 2.9 and not pieces.has(Vector4i(k.x, k.y - 1, k.z, k.w)):
			var m := Assets.inst(kind, tint, trim); m.scale.y = (gap + 0.5) / 3.0; m.position.y = -gap - 0.5; p.add_child(m)
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(4, gap + 0.5, 0.28); cs.shape = bx; cs.position.y = -(gap + 0.5) * 0.5; p.add_child(cs)
	_nav(p, true); return p

func _nav(p: Piece, on: bool) -> void:
	var t := xf(p.key, p.dir); var y := G.world.ground(t.origin.x, t.origin.z)
	if y < -900.0 or t.origin.y - y > 2.8 or y - t.origin.y > 1.6: return
	if p.key.w == 1 or p.key.w == 2:
		var gap := [2] if p.kind == "wall_door" else [1, 2, 3] if p.kind == "wall_arch" else []
		for c in 5: if not c in gap: G.nav.block(G.nav.cell(Vector3(p.key.x * 4 + OFF + (c if p.key.w == 1 else 0), 0, p.key.z * 4 + OFF + (0 if p.key.w == 1 else c)) + Vector3(0.01, 0, 0.01)), on)
	elif p.key.w == 3:
		for a in 3: for b in 3: G.nav.block(G.nav.cell(t.origin + Vector3(a - 1, 0, b - 1)), on)

func grounded(p: Piece) -> bool:
	var t := xf(p.key, p.dir).origin; var y := p.key.y * STOREY
	if p.key.w == 4 or p.key.w >= 5: return false
	var pts := [t] if p.key.w in [1, 2] else [t, t + Vector3(1.7, 0, 0), t - Vector3(1.7, 0, 0), t + Vector3(0, 0, 1.7), t - Vector3(0, 0, 1.7)]
	var reach := 2.7 if p.kind.begins_with("b_") else 0.75
	for q in pts: if G.world.ground(q.x, q.z) > y - reach: return true
	return false

func neighbours(p: Piece) -> Array:
	var o := []
	for e in p.edges: for q in by_edge.get(e, []): if q != p and not q.dead: o.append(q)
	return o
## Flood the connected component, then measure span from supports. Returns unsupported pieces.
func check(start: Array) -> Array:
	var seen := {}; var stack := start.filter(func(p): return is_instance_valid(p) and not p.dead)
	while not stack.is_empty():
		var p: Piece = stack.pop_back(); if seen.has(p): continue
		seen[p] = 999; for q in neighbours(p): if not seen.has(q): stack.append(q)
	var cur := []; for p in seen: if p.suspend > 0.0 or grounded(p): seen[p] = 0; cur.append(p)
	while not cur.is_empty():
		var nxt := []
		for p in cur:
			for q in neighbours(p):
				var c: int = seen[p] + (0 if q.key.w in [1, 2, 4, 5, 6] and q.key.y >= p.key.y else 1)
				if c < seen.get(q, 0): seen[q] = c; nxt.append(q)
		cur = nxt
	return seen.keys().filter(func(p): return seen[p] > SPAN)
func supported(k: Vector4i, dir: int) -> bool: # would a new piece here stand on its own?
	var t := Piece.new(); t.key = k; t.dir = dir; t.kind = "b_"; t.edges = edges_of(k, dir); var ok := grounded(t)
	if not ok:
		pieces[k] = t; for e in t.edges: if not by_edge.has(e): by_edge[e] = []
		for e in t.edges: by_edge[e].append(t)
		ok = not t in check([t]); pieces.erase(k); for e in t.edges: by_edge[e].erase(t)
	t.free(); return ok
func touches(k: Vector4i, dir: int) -> bool:
	for e in edges_of(k, dir): if not by_edge.get(e, []).is_empty(): return true
	return false

func suspend(p: Piece) -> void: p.suspend = SUSPEND_TIME; held.append(p); p.mesh.set_instance_shader_parameter("flash", Color(0.5, 0.4, 1.0, 0.22))
func _unlink(p: Piece) -> void:
	p.dead = true; pieces.erase(p.key); _nav(p, false); held.erase(p)
	for e in p.edges: if by_edge.has(e): by_edge[e].erase(p)
func destroy(p: Piece, d := Vector3.ZERO, quiet := false) -> void:
	if p.dead: return
	var nb := neighbours(p); _unlink(p); var c := p.global_transform * (Vector3(0, 1.4, 0) if p.key.w in [1, 2, 3] else Vector3.ZERO)
	G.fx.burst(c, "wall" if p.mat == "stone" else p.mat, 7, p.tint, d); if not quiet: Sfx.play3d("break_" + p.mat, c, 1.0)
	p.queue_free(); collapse(check(nb))
func collapse(list: Array) -> void:
	if list.is_empty(): return
	list.sort_custom(func(a, b): return a.key.y < b.key.y); var i := 0
	Sfx.play3d("crumble", list[0].global_position, 2.0)
	for p in list: _unlink(p); falling.append({p = p, v = Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), w = Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)) * 0.8, t = -0.05 - 0.035 * i}); i += 1
func shard_lost(s: Shard) -> void:
	var lost := []; var nb := {}
	for p in pieces.values(): if p.shard == s: lost.append(p)
	for p in lost: for q in neighbours(p): if q.shard != s: nb[q] = 1
	for p in lost: _unlink(p); if randf() < 0.10: falling.append({p = p, v = Vector3.ZERO, w = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), t = -randf_range(0.5, 3.0)})
	collapse(check(nb.keys()))
func _physics_process(dt: float) -> void:
	for p in held.duplicate():
		p.suspend -= dt
		if p.suspend < 5.0: p.mesh.set_instance_shader_parameter("flash", Color(1.0, 0.45, 0.2, 0.18 + 0.18 * sin(p.suspend * 12.0)))
		if p.suspend <= 0.0:
			held.erase(p); p.suspend = 0.0; p.mesh.set_instance_shader_parameter("flash", Color(1, 1, 1, 0)); collapse(check([p]))
	for i in range(falling.size() - 1, -1, -1):
		var f: Dictionary = falling[i]; var p: Piece = f.p
		if not is_instance_valid(p): falling.remove_at(i); continue
		f.t += dt; if f.t < 0.0: continue
		if p.collision_layer:
			p.collision_layer = 0
			if p.get_parent() != self: p.reparent(self)
		f.v.y -= 15.0 * dt * G.world.gravity_mul; p.global_position += f.v * dt; p.rotation += f.w * dt; var o := p.global_position + Vector3.UP * 0.6
		var hit: bool = p.key.w >= 0 and f.t > 0.25 and G.world.ground(o.x, o.z) > o.y - 0.5
		if hit or f.t > 3.2:
			G.fx.burst(o, "wall" if p.mat == "stone" else p.mat, 5, p.tint)
			if hit and randf() < 0.4: Sfx.play3d("break_" + p.mat, o)
			p.queue_free(); falling.remove_at(i)

# ---- authored buildings
func build_all(list: Array) -> void:
	for b in list: _building(b)
func _c(a: Array) -> Color: return Color(a[0], a[1], a[2])
func _building(b: Dictionary) -> void:
	var r := RandomNumberGenerator.new(); r.seed = int(b.seed); var i0 := int(b.i); var j0 := int(b.j); var w := int(b.w); var d := int(b.d); var f := int(b.floors); var l0 := int(b.level); var tint := _c(b.color); var trim := _c(b.trim)
	var door_side := r.randi() % 4; var st := Vector2i(0, r.randi() % d) # stairs run along x in the first two columns
	for l in f + 1:
		for i in w: for j in d:
			var hole: bool = l > 0 and Vector2i(i, j) == st and (l < f or b.roof in ["flat", "tower"])
			if hole: # stairs come up through one half, the other half is the landing
				var h := add("floor", Vector4i(i0 + i, l0 + l, j0 + j, 0), 0); h.scale.z = 0.5; h.position.z += 1.0
			else: add("floor", Vector4i(i0 + i, l0 + l, j0 + j, 0), 0)
		if l == f: break
		if l + 1 < f or b.roof in ["flat", "tower"]:
			var q := add("stairs", Vector4i(i0 + st.x, l0 + l, j0 + st.y, 3), 1, Color.WHITE, trim); q.position.z -= 1.0
		for i in w:
			for s in 2: _wall(b, r, Vector4i(i0 + i, l0 + l, j0 + (d if s else 0), 1), s, l, door_side == s and i == w - 1 or (l == 0 and i == w - 1 and r.randf() < 0.45), tint, trim)
		for j in d:
			for s in 2: _wall(b, r, Vector4i(i0 + (w if s else 0), l0 + l, j0 + j, 2), s, l, door_side == s + 2 and j == (st.y + 1) % d or (l == 0 and s == 1 and j != st.y and r.randf() < 0.35), tint, trim)
	var top := l0 + f
	if b.roof in ["flat", "tower"]:
		for i in w: for s in 2: add("parapet", Vector4i(i0 + i, top, j0 + (d if s else 0), 5), s, tint)
		for j in d: for s in 2: add("parapet", Vector4i(i0 + (w if s else 0), top, j0 + j, 6), s, tint)
		if b.roof == "tower": # a small room with a cap on the roof corner
			var ti := i0 + w - 1; var tj := j0 + (0 if st.y > 0 or d == 1 else d - 1)
			for s in 2: _set_wall("wall_arch" if s else "wall_window", Vector4i(ti, top, tj + s, 1), s, tint, trim); _set_wall("wall_window" if s else "wall_door", Vector4i(ti + s, top, tj, 2), s, tint, trim)
			add("floor", Vector4i(ti, top + 1, tj, 0)); add(["roof_tile4", "dome4"][r.randi() % 2], Vector4i(ti, top + 1, tj, 4), 0, tint, trim)
		else: var v := add("chimney_vent", Vector4i(i0 + w - 1, top, j0 + d - 1, 4), 0, tint); if v: v.position += Vector3(1, 0, 1)
	else:
		var q := add("roof_tile8" if b.roof == "tile8" else "dome8", Vector4i(i0, top, j0, 4), 0, tint, trim); if q: q.position += Vector3(2, 0.02, 2)
func _set_wall(kind: String, k: Vector4i, s: int, tint: Color, trim: Color) -> Piece:
	if pieces.has(k): return null
	return add(kind, k, s, tint, trim)
func _wall(b: Dictionary, r: RandomNumberGenerator, k: Vector4i, s: int, l: int, door: bool, tint: Color, trim: Color) -> void:
	var kind := "wall_door" if door and l == 0 else "wall_window" if r.randf() < 0.62 else "wall_plain"
	if l == 0 and b.kind in ["barn", "mine", "temple"] and r.randf() < 0.3: kind = "wall_arch"
	var p := _set_wall(kind, k, s, tint, trim); if not p: return
	var deco := func(id: String, pos: Vector3, t2 := Color.WHITE) -> void:
		var m := Assets.inst(id, Color.WHITE, t2); m.position = pos; m.visibility_range_end = 170.0; p.add_child(m)
		if id != "ivy":
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); cs.shape = bx; p.add_child(cs)
			if id == "balcony": bx.size = Vector3(2.7, 0.22, 1.0); cs.position = pos + Vector3(0, 0.0, -0.6)
			else: bx.size = Vector3(2.6, 0.08, 1.35); cs.position = pos + Vector3(0, 2.62, -0.72); cs.rotation.x = -0.42
	if kind == "wall_door" and r.randf() < 0.75: deco.call("awning", Vector3.ZERO, trim)
	elif kind == "wall_plain" and r.randf() < 0.55: deco.call("ivy", Vector3(r.randf_range(-0.6, 0.6), 0, -0.24))
	elif kind == "wall_window" and l > 0 and r.randf() < 0.5: deco.call("balcony", Vector3(0, 0.1, 0))
	elif kind == "wall_window" and l == 0 and r.randf() < 0.4: deco.call("awning", Vector3(0, 0.05, 0.1), trim)
