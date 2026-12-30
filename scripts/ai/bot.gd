class_name BotBrain
extends Node
## Opponent AI. It only knows what it has seen, heard or been hit by, and what the map warns everyone about.
const KINDS := {
	aggressive = {push = 1.0, caution = 0.25, loot = 0.6, build = 0.35, range = 0.7, react = 0.24, flee = 22.0},
	defensive = {push = 0.25, caution = 1.0, loot = 0.8, build = 0.8, range = 1.35, react = 0.34, flee = 48.0},
	explorer = {push = 0.5, caution = 0.5, loot = 1.5, build = 0.3, range = 1.0, react = 0.36, flee = 36.0},
	builder = {push = 0.45, caution = 0.6, loot = 0.9, build = 1.4, range = 1.0, react = 0.34, flee = 32.0},
	opportunist = {push = 0.6, caution = 0.6, loot = 1.0, build = 0.5, range = 1.2, react = 0.28, flee = 40.0}}
var f: Fighter
var kind := "aggressive"
var tr: Dictionary
var skill := 1.0
var mem := {}            # Fighter -> {pos, vel, seen (clock), vis, aware}
var target: Fighter
var goal := "roam"
var dest := Vector3.ZERO
var path := PackedVector2Array()
var pi := 0
var t_think := 0.0
var t_see := 0.0
var t_path := 0.0
var clock := 0.0
var stuck := 0.0
var last_pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var err := Vector2.ZERO
var err_t := 0.0
var on_target := 0.0
var burst := 0.0
var rest := 0.0
var strafe := 1.0
var strafe_t := 0.0
var heard := Vector3.ZERO
var heard_t := -99.0
var build_cd := 0.0
var item: Node3D
var ignore := {}
var drop_at := Vector3.ZERO
var gather_t := 0.0
var act_cd := 0.0
var detour := 0.0
var detour_dir := Vector3.ZERO
var log_goal := ""
func setup(fi: Fighter, k: String, sk: float) -> void:
	f = fi; kind = k; tr = KINDS[k]; skill = sk; t_think = randf() * 0.4; t_see = randf() * 0.2; f.hurt.connect(_hurt); yaw = randf() * TAU
func _hurt(_d: float, by: Fighter, _h: bool) -> void:
	if not by or by == f: return
	var m: Dictionary = mem.get_or_add(by, {pos = Vector3.ZERO, vel = Vector3.ZERO, seen = -99.0, vis = false, aware = 0.0}); m.pos = by.global_position + Vector3(randfn(0, 1), 0, randfn(0, 1)) * by.global_position.distance_to(f.global_position) * 0.06; m.seen = clock; m.aware = maxf(m.aware, 0.6)
	if not target or not mem[target].vis: target = by
	if build_cd <= 0.0 and randf() < tr.build * 0.75 and f.state == Fighter.GROUND and f.res.alloy >= 10: build_cd = randf_range(2.2, 5.0) / maxf(tr.build, 0.4); _wall_toward(m.pos)
func hear(p: Vector3, r: float) -> void:
	var d := p.distance_to(f.global_position); if d < r and d > 3.0: heard = p + Vector3(randfn(0, 1), 0, randfn(0, 1)) * d * 0.14; heard_t = clock
func _wall_toward(p: Vector3) -> void:
	var d := p - f.global_position; var oy := f.i_yaw; var op := f.i_pitch; f.i_yaw = atan2(-d.x, -d.z); f.i_pitch = 0.0; f.piece = 0; f.rot_off = 0; var q := f.plan(); if q.why == "" and not q.hold: f.build_at(q); f.rig.play_upper("interact", 1.6)
	f.i_yaw = oy; f.i_pitch = op
# ---- senses
func _look(dt: float) -> void:
	t_see -= dt; if t_see > 0.0: return
	t_see = 0.16; var e := f.eye(); var fw := f.aim_dir()
	for o in G.fighters:
		if o == f: continue
		if not o.alive(): mem.erase(o); if target == o: target = null
		if not o.alive() or o.state == Fighter.RIDE: continue
		var to := o.global_position + Vector3.UP * o.height * 0.6 - e; var d := to.length(); var m: Dictionary = mem.get_or_add(o, {pos = Vector3.ZERO, vel = Vector3.ZERO, seen = -99.0, vis = false, aware = 0.0}); var see := d < (125.0 if o.fire_t > 0.0 else 85.0 if o.velocity.length() > 3.0 else 55.0) and (fw.dot(to / d) > 0.45 or d < 5.0)
		if see: see = G.world.ray(e, e + to, G.L_SOLID).is_empty() or G.world.ray(e, o.eye(), G.L_SOLID).is_empty()
		m.vis = false
		if see:
			m.aware += 0.16 * clampf(38.0 / d, 0.35, 3.0)
			if m.aware > tr.react / skill: m.vis = true; m.pos = o.global_position; m.vel = o.velocity; m.seen = clock
		else: m.aware = maxf(0.0, m.aware - 0.05)
func _pick_target() -> void:
	var best: Fighter = null; var bs := 0.0
	for o in mem:
		var m: Dictionary = mem[o]; if not is_instance_valid(o) or clock - m.seen > 7.0: continue
		var d: float = m.pos.distance_to(f.global_position); var s := 60.0 / (d + 12.0) * (2.0 if m.vis else 0.8) * (1.4 if o == target else 1.0) * (1.6 if o == f.last_hit_by and clock - m.seen < 4.0 else 1.0)
		if kind == "opportunist": s *= 1.0 + (160.0 - o.hp - o.shield) / 200.0 + (0.5 if o.clock - o.last_hit_t < 3.0 else 0.0)
		if s > bs: bs = s; best = o
	target = best
# ---- decisions
func _best_gun(d: float) -> int:
	var b := -1; var bs := 0.0
	for i in 5:
		var it: Dictionary = f.slots[i]; if not Weapons.is_gun(it): continue
		var am: int = it.mag + f.ammo[Weapons.DEF[it.id].ammo]; if am <= 0: continue
		var s: float = {carbine = 1.0 - absf(d - 24.0) / 90.0, shotgun = 1.5 - d / 11.0, sniper = clampf((d - 28.0) / 28.0, 0.1, 1.25), launcher = 0.95 if d > 12.0 and d < 50.0 else 0.05}[it.id] * (1.0 + it.grade * 0.08) * (1.0 if it.mag > 0 else 0.6); if i == f.slot: s *= 1.15
		if s > bs: bs = s; b = i
	return b
func _find(id: String) -> int:
	for i in 5: if not f.slots[i].is_empty() and f.slots[i].id == id: return i
	return -1
func _safe_spot() -> Vector3:
	var best := Vector3.ZERO; var bs := 1e9
	for s in G.world.shards.values():
		if s.state != Shard.STABLE or s.kind != "main": continue
		var c := s.center as Vector3; var sc: float = c.distance_to(f.global_position) + G.battle.risk(s) * 45.0; if sc < bs: bs = sc; best = c
	if best == Vector3.ZERO and not G.world.shards.is_empty(): best = G.world.shards.values()[0].center
	return best + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
func _wants(it: Dictionary) -> float:
	if Weapons.is_gun(it):
		var have := 0; var same := -1; for s in f.slots: if Weapons.is_gun(s): have += 1; if s.id == it.id: same = maxi(same, s.grade)
		if same >= it.grade: return 0.0
		return (3.0 if have == 0 else 1.4 if have < 3 else 0.6) + it.grade * 0.35
	return 0.9 if f.has_room(it) else 0.0
func _find_loot() -> Node3D:
	var best: Node3D = null; var bs := 0.25; var p := f.global_position; var need := 0 if _best_gun(20.0) >= 0 else 1; var kit := 0.0
	for q in f.slots: if not q.is_empty(): kit += 0.22 + (0.07 * q.grade if Weapons.is_gun(q) else 0.0)
	var greed := maxf(0.08, 1.15 - kit) * clampf(1.25 - clock / 160.0, 0.35, 1.0)
	for c in Chest.all:
		if c.opened or ignore.has(c): continue
		var d := c.global_position.distance_to(p); if d > 75.0 or absf(c.global_position.y - p.y) > 5.0 or not _ok(c.global_position): continue
		var s: float = (2.4 * greed + need * 2.0) * tr.loot / (1.0 + d / 14.0); if s > bs: bs = s; best = c
	for i in Pickup.all:
		if ignore.has(i): continue
		var d := i.global_position.distance_to(p); if d > 42.0 or absf(i.global_position.y - p.y) > 3.0 or not _ok(i.global_position): continue
		var w := _wants(i.item) if i.kind == "item" else 0.5; var s: float = w * (greed + need) * tr.loot / (1.0 + d / 9.0); if s > bs: bs = s; best = i
	return best
func _ok(p: Vector3) -> bool: var s := G.world.shard_at(p.x, p.z); return s != null and s.state == Shard.STABLE
func _decide() -> void:
	_pick_target(); var p := f.global_position; var s := G.world.shard_at(p.x, p.z); var hpv := f.hp + f.shield; var fight := target != null and _best_gun(20.0) >= 0; var g := "roam"; if goal == "roam" and dest.distance_to(p) > 5.0 and _ok(dest): g = "roam"
	elif goal == "roam": dest = Vector3.ZERO
	var dang := s == null or s.state != Shard.STABLE
	if dang: g = "escape"
	elif fight and hpv < tr.flee and not (mem[target].vis and p.distance_to(mem[target].pos) < 12.0): g = "heal" if _find("medkit") >= 0 or _find("shieldcell") >= 0 else "cover"
	elif fight and (mem[target].vis or clock - mem[target].seen < 2.0 + tr.push * 5.0): g = "fight"
	elif (f.hp < 70 and _find("medkit") >= 0) or (f.shield < 55 and _find("shieldcell") >= 0): g = "heal"
	elif f.use_t > 0.0: g = "heal"
	else:
		item = _find_loot() if not is_instance_valid(item) or item.is_queued_for_deletion() or (item is Chest and item.opened) or goal != "loot" else item
		if item: g = "loot"
		elif fight == false and target != null and mem[target].vis: g = "cover"
		elif clock - heard_t < 6.0 and tr.push > randf() * 0.9 and _best_gun(20.0) >= 0 and _ok(heard): g = "hunt"; dest = heard
		elif f.res.alloy < 40 + 60 * tr.build or f.res.fibre < 30: g = "gather"
	if g != goal: path = PackedVector2Array(); t_path = 0.0; gather_t = 0.0; if g == "gather": item = null
	if g == "escape" and (goal != "escape" or not _ok(dest)): dest = _safe_spot()
	if g == "roam" and dest == Vector3.ZERO: dest = G.battle.roam_point(p, tr.push)
	if g == "gather" and (not is_instance_valid(item) or item.dead): item = _find_prop(); if not item: g = "roam"
	goal = g
func _find_prop() -> Node3D:
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 32.0; q.shape = s; q.transform.origin = f.global_position; q.collision_mask = G.L_PROP; var best: Node3D = null; var bd := 99.0; var need := "alloy" if f.res.alloy < f.res.fibre else "fibre"
	for h in f.get_world_3d().direct_space_state.intersect_shape(q, 40):
		var o: Object = h.collider; if not o is Prop or ignore.has(o) or not _ok(o.global_position): continue
		var d: float = o.global_position.distance_to(f.global_position) * (1.0 if o.spec[1] == need else 1.8); if d < bd and absf(o.global_position.y - f.global_position.y) < 4.0: bd = d; best = o
	return best
# ---- acting
func think(dt: float) -> void:
	clock += dt; build_cd -= dt; act_cd -= dt; f.i_fire = false; f.i_aim = false; f.i_sprint = false; f.i_crouch = false; f.i_jump = false; var p := f.global_position
	match f.state:
		Fighter.RIDE, Fighter.POSE: return
		Fighter.SKYFALL, Fighter.GLIDE:
			var to := drop_at - p; if not _ok(drop_at): drop_at = _safe_spot(); drop_at.y = G.world.ground(drop_at.x, drop_at.z)
			var flat := Vector2(to.x, to.z).length(); yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-3.0 * dt)); f.i_yaw = yaw; f.i_move = Vector3(to.x, 0, to.z).limit_length(1.0) if flat > 2.5 else Vector3.ZERO
			f.i_pitch = (-1.25 if flat < 30.0 or to.y < -60.0 else -0.5) if f.state == Fighter.SKYFALL else clampf(-atan2(p.y - drop_at.y - 1.0, maxf(flat, 1.0)) * 1.5, -0.95, 0.3)
			if f.state == Fighter.GLIDE and flat < 6.0 and p.y - drop_at.y > 3.0: f.i_pitch = -0.7; f.i_move = -f.flat_dir() * 0.6
			return
	_look(dt); t_think -= dt
	if t_think <= 0.0 or (target == null and goal in ["fight", "cover"]) or (target != null and (not is_instance_valid(target) or not mem.has(target))): t_think = 0.32; _decide()
	# over the void: glide, or boots if low
	if f.state == Fighter.AIR and f.velocity.y < 1.0 and G.world.ground(p.x, p.z) < -900.0 and f.altitude() > 60.0:
		drop_at = _safe_spot(); if p.y < drop_at.y + 1.0 and f.ability_cd <= 0.0: f.ability()
		elif act_cd <= 0.0: act_cd = 0.3; f.i_jump = true
		return
	var look := Vector3.ZERO
	match goal:
		"fight": _fight(dt); return
		"escape": _go(dest, dt, true); if p.distance_to(dest) < 6.0: dest = _safe_spot()
		"loot":
			if is_instance_valid(item):
				var flat := Vector2(item.global_position.x - p.x, item.global_position.z - p.z).length(); _go(item.global_position, dt, flat > 12.0)
				if flat < 1.9 and absf(item.global_position.y - p.y) < 2.4 and act_cd <= 0.0:
					act_cd = 0.35; if item is Chest: item.open(f); f.rig.play_upper("interact")
					elif item.kind != "item" or _wants(item.item) > 0.0: _make_room(item); f.take(item)
					else: ignore[item] = 1
					item = null
				gather_t += dt; if gather_t > 14.0: ignore[item] = 1; item = null; gather_t = 0.0
		"gather":
			if is_instance_valid(item):
				var flat := Vector2(item.global_position.x - p.x, item.global_position.z - p.z).length(); var r: float = 1.5 + (item.spec[4] if item.spec[3] != "tree" else 0.0) * 0.8
				if flat > r: _go(item.global_position, dt, flat > 14.0, r)
				else: f.i_move = Vector3.ZERO; look = item.global_position + Vector3.UP * 1.0; if not f.tool_on: f.toggle_tool()
				if flat <= r + 0.3: f.i_fire = true
				gather_t += dt; if gather_t > 13.0: ignore[item] = 1; item = null; gather_t = 0.0
		"heal":
			var i := _find("medkit") if f.hp < 70 and _find("medkit") >= 0 else _find("shieldcell"); if i < 0: i = _find("medkit")
			f.i_move = Vector3.ZERO; f.i_crouch = true
			if target and tr.build > 0.4 and build_cd <= 0.0 and f.res.alloy >= 10: build_cd = 3.0; _wall_toward(mem[target].pos)
			if i >= 0:
				if f.slot != i or f.tool_on: f.select(i)
				elif f.use_t <= 0.0 and f.draw_t <= 0.0: f.i_fire = not f.fire_prev
			look = mem[target].pos + Vector3.UP if target else Vector3.ZERO
		"cover":
			var away: Vector3 = p - (mem[target].pos if target else p + Vector3.FORWARD); if dest.distance_to(p) < 4.0 or path.is_empty(): dest = p + away.normalized() * 24.0; if not _ok(dest): dest = _safe_spot()
			_go(dest, dt, true)
		"hunt": _go(dest, dt, p.distance_to(dest) > 30.0); if p.distance_to(dest) < 5.0: heard_t = -99.0
		_: _go(dest, dt, kind != "defensive"); if Vector2(dest.x - p.x, dest.z - p.z).length() < 5.0: dest = Vector3.ZERO
	if goal in ["roam", "hunt", "escape", "loot"] and f.tool_on and _best_gun(25.0) >= 0: f.select(_best_gun(25.0))
	if f.gun() and f.cur().mag < f.def().mag * 0.5 and not target: f.reload()
	_face(look, dt)
func _make_room(p: Node3D) -> void:
	if p is Pickup and p.kind == "item" and Weapons.is_gun(p.item):
		var full := true; var worst := f.slot; var wg := 99
		for i in 5:
			if f.slots[i].is_empty(): full = false
			elif Weapons.is_gun(f.slots[i]) and f.slots[i].grade < wg: wg = f.slots[i].grade; worst = i
		if full: f.slot = worst; f.tool_on = false
func _face(look: Vector3, dt: float) -> void:
	var y := yaw; var pt := 0.0
	if look != Vector3.ZERO: var d := look - f.eye(); y = atan2(-d.x, -d.z); pt = atan2(d.y, Vector2(d.x, d.z).length())
	elif f.i_move.length() > 0.2: y = atan2(-f.i_move.x, -f.i_move.z) + sin(clock * 0.9 + skill * 9.0) * 0.45
	yaw = rotate_toward(yaw, y, 5.5 * dt); pitch = lerpf(pitch, pt, 1.0 - exp(-6.0 * dt)); f.i_yaw = yaw; f.i_pitch = pitch; f.aim_point = f.eye() + f.aim_dir() * 40.0
func _go(to: Vector3, dt: float, run: bool, stop := 0.9) -> void:
	var p := f.global_position; t_path -= dt; detour -= dt
	if t_path <= 0.0 or (path.is_empty() and t_path < 0.7): t_path = 1.3 + randf() * 0.5; path = G.nav.path(p, to); pi = 0
	var aim := Vector2(to.x, to.z); var me := Vector2(p.x, p.z)
	if not path.is_empty():
		while pi < path.size() - 1 and me.distance_to(path[pi]) < 1.1: pi += 1
		aim = path[pi]; if pi >= path.size() - 1 and me.distance_to(aim) < 0.8 and stop < 1.5: aim = Vector2(to.x, to.z)
	var d := aim - me; f.i_move = Vector3(d.x, 0, d.y).normalized() if me.distance_to(Vector2(to.x, to.z)) > stop else Vector3.ZERO; f.i_sprint = run and f.use_t <= 0.0
	if detour > 0.0: f.i_move = detour_dir
	if f.i_move.length() > 0.5: # unstick: hop, sidestep, then break or climb
		stuck = stuck + dt if p.distance_to(last_pos) < 0.9 * dt else maxf(0.0, stuck - dt * 2.0)
		if stuck > 0.35 and act_cd <= 0.0: act_cd = 0.7; f.i_jump = true
		if stuck > 1.6: stuck = 0.6; detour = 0.7; detour_dir = f.i_move.rotated(Vector3.UP, [1.6, -1.6, 2.6].pick_random()); t_path = 0.0
	last_pos = p
func _fight(dt: float) -> void:
	var m: Dictionary = mem[target]; var p := f.global_position; var d: float = p.distance_to(m.pos); var b := _best_gun(d); if b >= 0 and (f.slot != b or f.tool_on or f.building) and f.reload_t <= 0.0 and rest <= 0.0: f.select(b)
	# aim with human error that settles over time
	err_t -= dt; if err_t <= 0.0: err_t = randf_range(0.22, 0.5); var amp := lerpf(5.2, 1.25, clampf(on_target / 1.8, 0.0, 1.0)) / skill * (1.0 + target.velocity.length() * 0.05); err = Vector2(randfn(0, 1), randfn(0, 0.7)) * deg_to_rad(amp)
	on_target = on_target + dt if m.vis else maxf(0.0, on_target - dt * 1.5); var sp := 330.0; if f.gun(): sp = f.def().speed
	var tp: Vector3 = m.pos + m.vel * (d / sp) * (0.85 if m.vis else 0.0) + Vector3.UP * (target.height * 0.62 if m.vis else 1.1); if f.gun() and f.cur().id == "launcher": tp.y -= 0.7
	var to := tp - f.eye(); var ty := atan2(-to.x, -to.z) + err.x; var tpch := atan2(to.y, Vector2(to.x, to.z).length()) + err.y; yaw = rotate_toward(yaw, ty, (4.2 + skill * 2.0) * dt); pitch = lerpf(pitch, tpch, 1.0 - exp(-9.0 * dt)); f.i_yaw = yaw; f.i_pitch = pitch; f.aim_point = f.eye() + f.aim_dir() * maxf(d, 4.0)
	var id: String = f.cur().id if f.gun() else ""; f.i_aim = m.vis and d > 9.0 and id != "shotgun"
	# movement
	var want: float = {carbine = 20.0, shotgun = 5.0, sniper = 48.0, launcher = 26.0}.get(id, 14.0) * tr.range; strafe_t -= dt; if strafe_t <= 0.0: strafe_t = randf_range(0.6, 1.7); strafe = [1.0, -1.0, 0.0].pick_random() if tr.caution > 0.8 else [1.0, -1.0].pick_random(); if randf() < 0.22 * skill and d < 25.0: f.i_jump = true
	var fw := Vector3(to.x, 0, to.z).normalized()
	if not m.vis or d > want * 1.7: _go(m.pos, dt, d > want * 2.0 and not m.vis); if m.vis: f.i_move = (f.i_move + fw.cross(Vector3.UP) * strafe * 0.8).normalized()
	else: f.i_move = (fw.cross(Vector3.UP) * strafe + fw * clampf((d - want) / 8.0, -0.8, 0.8)).limit_length(1.0)
	var np := p + f.i_move * 2.2; if not _ok(np) or G.world.ground(np.x, np.z) < p.y - 9.0: f.i_move = -f.i_move * 0.6; strafe = -strafe
	if tr.caution > 0.7 and m.vis and d > 22.0 and f.reload_t > 0.0: f.i_crouch = true
	# trigger
	burst -= dt; rest -= dt
	if m.vis and id != "" and f.reload_t <= 0.0:
		var off := f.aim_dir().angle_to(m.pos + Vector3.UP * target.height * 0.6 - f.eye()); var tol := 0.045 + 0.55 / maxf(d, 2.0) + (0.05 if id == "shotgun" else 0.0)
		if burst <= 0.0 and rest <= 0.0: burst = randf_range(0.35, 0.95); rest = burst + randf_range(0.18, 0.55) / skill
		if off < tol and burst > 0.0 and not (id == "launcher" and d < 8.0): f.i_fire = true if f.def().auto else not f.fire_prev
	if build_cd <= 0.0 and clock - f.last_hit_t > 0.0 and tr.build > 0.9 and m.vis and d > 10.0 and f.res.fibre >= 10 and randf() < 0.02: build_cd = 4.0; f.piece = 2; f.rot_off = 0; var q := f.plan(); if q.why == "" and not q.hold: f.build_at(q)
	if not m.vis and clock - m.seen > 0.7 and clock - m.seen < 3.0 and d < 26.0 and d > 7.0 and act_cd <= 0.0 and _find("grenade") >= 0 and f.state == Fighter.GROUND:
		act_cd = 5.0; var i := _find("grenade"); var it: Dictionary = f.slots[i]; it.n -= 1; if it.n <= 0: f.slots[i] = {}
		var fl := Vector3(to.x, 0, to.z); G.ball.grenade(f, f.eye() + fw * 0.5, fl.normalized() * clampf(fl.length() * 0.95, 6.0, 20.0) + Vector3.UP * (6.5 + to.y * 0.3), Weapons.DEF.grenade.dmg); f.rig.play_upper("grenade", 1.5)
	if f.hp < 45.0 and f.ability_cd <= 0.0 and randf() < 0.01: f.ability(); strafe = -strafe
	if f.shield < 40.0 and f.utility_cd <= 0.0: f.utility()
