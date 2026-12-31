class_name Fighter
extends CharacterBody3D
## One competitor. The player and the AI drive the same body through the i_* intent fields.
signal eliminated(f: Fighter, by: Fighter, how: String)
signal hurt(amount: float, by: Fighter, head: bool)
signal dealt(amount: float, to: Fighter, head: bool, pos: Vector3, shielded: bool)
signal inventory_changed
signal note(text: String)
enum {GROUND, AIR, SLIDE, MANTLE, SWIM, GLIDE, SKYFALL, ZIP, DEAD, RIDE, POSE}
const WALK := 2.4
const JOG := 5.3
const SPRINT := 7.5
const PIECES := ["b_wall", "b_floor", "b_ramp", "b_lift"]
const COST := {b_wall = ["alloy", 10], b_floor = ["fibre", 10], b_ramp = ["fibre", 10], b_lift = ["crystal", 15]}
const SUSPEND_COST := 5
# intents
var i_move := Vector3.ZERO
var i_yaw := 0.0
var i_pitch := 0.0
var i_sprint := false
var i_crouch := false
var i_aim := false
var i_fire := false
var i_jump := false
var aim_point := Vector3.ZERO
# state
var ctl: Node
var display := ""
var is_player := false
var state := GROUND
var hp := 100.0
var shield := 50.0
var res := {alloy = 30, fibre = 30, crystal = 15}
var ammo := {light = 60, shells = 8, heavy = 0, rockets = 0}
var slots: Array = [{}, {}, {}, {}, {}]
var slot := 0
var tool_on := true
var building := false
var piece := 0
var rot_off := 0
var elims := 0
var damage_done := 0.0
var placed := 0
var alive_time := 0.0
var bloom := 0.0
var recoil := 0.0
var cool := 0.0
var reload_t := 0.0
var use_t := 0.0
var use_slot := -1
var swing_t := 0.0
var draw_t := 0.0
var fire_t := 0.0
var fire_prev := false
var boots := 0.0
var ability_cd := 0.0
var utility_cd := 0.0
var last_hit_by: Fighter
var last_hit_t := -99.0
var height := 1.78
var clock := 0.0
# motion
var body_yaw := 0.0
var coyote := 0.0
var jump_buf := 0.0
var wall_jumps := 0
var soft_land := false
var slide_t := 0.0
var m_from := Vector3.ZERO
var m_to := Vector3.ZERO
var m_t := 0.0
var m_dur := 0.3
var zip := {}
var zip_k := 0.0
var zip_dir := 1.0
var step_d := 0.0
var fall_v := 0.0
var land_t := 0.0
var pose := ""
var prev_vel := Vector3.ZERO
var lean := Vector2.ZERO
var lift_lock := 0.0
var tilt := 0.0
var swim_lift := 0.0        # floats the prone body at the water surface
var rig: FighterRig
var shape: CapsuleShape3D
var col: CollisionShape3D

func setup(hero: String, cloth, nm: String) -> void:
	display = nm; collision_layer = G.L_FIGHTER; collision_mask = G.L_SOLID | G.L_FIGHTER; floor_max_angle = deg_to_rad(52); floor_snap_length = 0.4; floor_constant_speed = true; safe_margin = 0.02; platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	shape = CapsuleShape3D.new(); shape.radius = 0.33; shape.height = height; col = CollisionShape3D.new(); col.shape = shape; col.position.y = height * 0.5; add_child(col)
	rig = FighterRig.new(); add_child(rig); rig.setup(hero, cloth); _refresh()
func eye() -> Vector3: return global_position + Vector3.UP * (height - 0.26)
func aim_dir() -> Vector3: return Vector3(-sin(i_yaw) * cos(i_pitch), sin(i_pitch), -cos(i_yaw) * cos(i_pitch))
func flat_dir() -> Vector3: return Vector3(-sin(i_yaw), 0, -cos(i_yaw))
func alive() -> bool: return state != DEAD
func cur() -> Dictionary: return {} if tool_on or building else slots[slot]
func gun() -> bool: return Weapons.is_gun(cur())
func def() -> Dictionary: return Weapons.DEF[cur().id]
func altitude() -> float:
	var h := G.world.ray(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 120.0, G.L_SOLID); return global_position.y - h.position.y if h else 200.0
func shake(a: float) -> void: if ctl and ctl.has_method("shake"): ctl.shake(a)

# ---- inventory
func _refresh() -> void:
	reload_t = 0.0; use_t = 0.0; draw_t = 0.32; rig.hand_item.mesh = null; rig.hand_item_l.mesh = null; rig.mod.left_free = 0.0
	if building or (not tool_on and slots[slot].is_empty()): rig.set_weapon("")
	elif tool_on: rig.set_weapon(""); rig.hand_item.mesh = Assets.mesh("pickaxe"); rig.hand_item.transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	else:
		var it: Dictionary = slots[slot]
		if Weapons.is_gun(it): rig.set_weapon(it.id, G.GRADE_COL[it.grade]); rig.rocket_mesh.visible = it.id == "launcher" and it.mag > 0
		else:
			rig.set_weapon(""); var h := rig.hand_item if it.id == "grenade" else rig.hand_item_l; h.mesh = Assets.mesh(it.id); h.position = Vector3(0, 0.06, 0); h.set_instance_shader_parameter("tint_a", Color(0.4, 0.8, 1.0) if it.id == "shieldcell" else Color.WHITE)
	inventory_changed.emit()
func select(i: int) -> void:
	if state == DEAD or i < 0 or i > 4: return
	if i == slot and not tool_on and not building: return
	slot = i; tool_on = false; building = false; _refresh(); Sfx.play3d("switch", global_position, -6.0)
func cycle(d: int) -> void:
	if building: piece = posmod(piece + d, 4); inventory_changed.emit(); return
	if tool_on: tool_on = false; _refresh(); return
	for k in range(1, 5): var j := posmod(slot + d * k, 5); if not slots[j].is_empty(): select(j); return
func toggle_tool() -> void: tool_on = not tool_on or building; building = false; _refresh()
func toggle_build() -> void: building = not building; rot_off = 0; _refresh(); Sfx.play3d("switch", global_position, -6.0)
func gain(r: String, n: int) -> void:
	res[r] = mini(res[r] + n, 300); if is_player: note.emit("res:%s:%d" % [r, n])
	inventory_changed.emit()
func has_room(it: Dictionary) -> bool:
	for s in slots: if s.is_empty() or (s.id == it.id and not Weapons.is_gun(it) and s.n < Weapons.DEF[it.id].stack): return true
	return false
func take(p: Pickup) -> bool:
	match p.kind:
		"ammo": ammo[p.sub] = mini(ammo[p.sub] + p.amount, 300)
		"res": gain(p.sub, p.amount)
		"item":
			var it := p.item
			if not Weapons.is_gun(it):
				for s in slots:
					if not s.is_empty() and s.id == it.id and s.n < Weapons.DEF[it.id].stack:
						var k := mini(it.n, Weapons.DEF[it.id].stack - s.n); s.n += k; it.n -= k
						if it.n <= 0: return _took(p)
			var j := -1
			for i in 5: if slots[i].is_empty(): j = i; break
			if j < 0: j = slot; drop_slot(j)
			slots[j] = it; if Weapons.is_gun(it) and (tool_on or slots[slot].is_empty()) and not building: slot = j; tool_on = false
			if j == slot: _refresh()
	return _took(p)
func _took(p: Pickup) -> bool:
	Sfx.play3d("pickup", global_position, -3.0); p.queue_free(); inventory_changed.emit(); if is_player: note.emit("got:" + p.label())
	return true
func drop_slot(i: int) -> void:
	if not slots[i].is_empty(): Pickup.drop(global_position + flat_dir() * 0.9, "item", slots[i]); slots[i] = {}; if i == slot: _refresh()
	inventory_changed.emit()
func near_pickup() -> Pickup:
	var b: Pickup = null; var bd := 2.4
	for p in Pickup.all: var d := p.global_position.distance_to(global_position + flat_dir() * 0.5); if d < bd: bd = d; b = p
	return b
func near_chest() -> Chest:
	for c in Chest.all: if not c.opened and c.global_position.distance_to(global_position) < (2.4 if not c.pod else 3.0): return c
	return null
func near_zip() -> Dictionary:
	for z in G.world.zips:
		if z.has("dead"): continue
		var c := Geometry3D.get_closest_point_to_segment(global_position + Vector3.UP * 2.2, z.a, z.b)
		if Vector2(c.x - global_position.x, c.z - global_position.z).length() < 2.6 and absf(c.y - global_position.y - 2.2) < 3.0: return z
	return {}
func interact() -> bool:
	var c := near_chest(); if c: c.open(self); rig.play_upper("interact"); return true
	var p := near_pickup(); if p: return take(p)
	var z := near_zip(); if z: ride_zip(z); return true
	return false

# ---- combat
func reload() -> void:
	if not gun() or reload_t > 0.0 or cur().mag >= def().mag or ammo[def().ammo] <= 0: return
	reload_t = def().reload; Sfx.play3d("reload", global_position, -2.0)
func _use_weapon(dt: float) -> void:
	cool -= dt; draw_t -= dt; fire_t -= dt; bloom = move_toward(bloom, 0.0, dt * (3.2 if i_aim else 2.4)); recoil = lerpf(recoil, 0.0, 1.0 - exp(-14.0 * dt)); var edge := i_fire and not fire_prev; fire_prev = i_fire
	if state in [MANTLE, SWIM, GLIDE, SKYFALL, RIDE, POSE]: reload_t = 0.0; use_t = 0.0; return
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0: var it := cur(); var d := def(); var k := mini(d.mag - it.mag, ammo[d.ammo]); it.mag += k; ammo[d.ammo] -= k; rig.rocket_mesh.visible = it.id == "launcher"; inventory_changed.emit()
	if use_t > 0.0:
		use_t -= dt
		if use_t <= 0.0: _consume()
	if swing_t > 0.0:
		var was := swing_t; swing_t -= dt
		if was > 0.28 and swing_t <= 0.28: _swing()
	if draw_t > 0.0: return
	if building:
		if edge or (i_fire and cool <= 0.0): cool = 0.16; place()
		return
	if tool_on:
		if i_fire and swing_t <= 0.0: swing_t = 0.52; rig.play_upper("chop", 1.0); Sfx.play3d("swing", global_position, -6.0)
		return
	var it := cur(); if it.is_empty(): return
	var d := def()
	match d.kind:
		"gun":
			if not (i_fire if d.auto else edge) or cool > 0.0: return
			if reload_t > 0.0:
				if it.mag > 0 and edge: reload_t = 0.0
				return
			if it.mag <= 0:
				if edge: Sfx.play3d("empty", global_position, -4.0)
				reload(); return
			_shoot(it, d)
		"throw":
			if edge and cool <= 0.0:
				cool = 0.9; swing_t = 0.0; rig.play_upper("grenade", 1.6); it.n -= 1; var v := aim_dir() * 19.0 + Vector3.UP * 4.5; get_tree().create_timer(0.22).timeout.connect(func(): if alive(): G.ball.grenade(self, eye() + aim_dir() * 0.5, v + velocity * 0.4, Weapons.DEF.grenade.dmg); Sfx.play3d("swing", global_position)); fire_t = 0.7; if it.n <= 0: get_tree().create_timer(0.6).timeout.connect(func(): if slots[slot] == it: slots[slot] = {}; _refresh())
				inventory_changed.emit()
		"use":
			if edge and use_t <= 0.0:
				if (it.id == "medkit" and hp >= 100.0) or (it.id == "shieldcell" and shield >= 100.0): note.emit("Already full"); return
				use_t = d.time; use_slot = slot; Sfx.play3d("use", global_position, -3.0)
func _consume() -> void:
	var it: Dictionary = slots[use_slot]; if it.is_empty() or use_slot != slot: return
	if it.id == "medkit": hp = minf(100.0, hp + Weapons.DEF.medkit.hp); G.fx.emit("heal", global_position + Vector3.UP)
	else: shield = minf(100.0, shield + Weapons.DEF.shieldcell.shield); G.fx.emit("heal", global_position + Vector3.UP, Vector3.UP, Color(0.4, 0.8, 1.0))
	Sfx.play3d("heal", global_position); it.n -= 1; if it.n <= 0: slots[use_slot] = {}; _refresh()
	inventory_changed.emit()
func spread() -> float:
	var d := def(); var s := lerpf(d.hip, d.ads, rig.mod.aim_w if i_aim else 0.0) + bloom; var v := Vector2(velocity.x, velocity.z).length(); s += v * (0.10 if i_aim else 0.22) * (0.0 if d.has("pellets") else 1.0); if state == AIR: s += 1.6
	if i_crouch and state == GROUND: s *= 0.75
	return s
func muzzle() -> Vector3: return rig.weapon_mount.global_transform * (def().tip as Vector3)
func _shoot(it: Dictionary, d: Dictionary) -> void:
	it.mag -= 1; cool = d.rate; fire_t = 0.45; var m := muzzle(); var o := eye(); var base := (aim_point - o).normalized(); var s := deg_to_rad(spread()); var dmg: float = d.dmg * Weapons.MULT[it.grade]
	if it.id == "launcher": rig.rocket_mesh.visible = false; G.ball.rocket(self, o + base * 0.7, (base + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * s * 0.4).normalized(), dmg); G.fx.emit("smoke", m - base * 1.4, -base, null, 0.35)
	else:
		for k in int(d.get("pellets", 1)): var r := s * sqrt(randf()); var a := randf() * TAU; var b := Basis.looking_at(base, Vector3.UP if absf(base.y) < 0.98 else Vector3.RIGHT); G.ball.fire(self, o, (base + b.x * cos(a) * r + b.y * sin(a) * r).normalized(), m, d, dmg)
	G.fx.emit("flash", m, base, null, 1.6 if it.id in ["shotgun", "sniper", "launcher"] else 1.0); if is_player or randf() < 0.5: G.fx.light(m, Color(1.0, 0.75, 0.4), 2.2, 0.07)
	Sfx.play3d(d.sfx, m, 3.0, 1.0, 260.0); bloom = minf(bloom + d.bloom, 3.0); recoil = minf(recoil + 0.35 + d.kick * 0.35, 1.6)
	if ctl and ctl.has_method("kick"): ctl.kick(d.kick)
	if G.battle: G.battle.noise(self, 90.0)
	inventory_changed.emit(); if it.mag <= 0: get_tree().create_timer(d.rate).timeout.connect(func(): if alive() and cur() == it: reload())
func _swing() -> void:
	var o := eye(); var dir := aim_dir(); var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.55; q.shape = s; q.collision_mask = G.L_SOLID | G.L_FIGHTER; q.exclude = [get_rid()]; var best: Object = null; var bd := 9.0; var bp := Vector3.ZERO
	var h := G.world.ray(o, o + dir * 2.9, G.L_SOLID | G.L_FIGHTER, [get_rid()])
	if h and h.collider.has_method("take_hit"): best = h.collider; bp = h.position
	else:
		q.transform.origin = o + dir * 1.5 + Vector3.DOWN * 0.35
		for r in get_world_3d().direct_space_state.intersect_shape(q, 8): if r.collider.has_method("take_hit"): var d: float = r.collider.global_position.distance_to(o); if d < bd: bd = d; best = r.collider; bp = o + dir * 1.6 + Vector3.DOWN * 0.3
	if best is Fighter: best.take_hit(22.0, self, bp, dir)
	elif best: best.take_hit(34.0, self, bp, dir, true); Sfx.play3d("chop", bp, 0.0); if is_player: shake(0.12)
	elif h: G.fx.impact(h.position, h.normal, "dirt"); Sfx.play3d("chop", h.position, -4.0)
	if G.battle: G.battle.noise(self, 24.0)
func take_hit(d: float, by: Fighter, pos: Vector3, dir: Vector3, head := false) -> void:
	if state == DEAD or state == RIDE or state == POSE or d <= 0.0: return
	var had := shield > 0.0; var s := minf(shield, d); shield -= s; hp -= d - s; use_t = 0.0; rig.hit(); last_hit_t = clock; if by and by != self: last_hit_by = by; by.damage_done += minf(d, s + maxf(hp + d - s, 0.0)); by.dealt.emit(d, self, head, pos, had)
	G.fx.emit("spark", pos, -dir, Color(0.4, 0.85, 1.0) if had else Color(1.0, 0.72, 0.5)); rig.set_flash(Color(0.45, 0.85, 1.0, 0.7) if had else Color(1.0, 0.45, 0.35, 0.7)); get_tree().create_timer(0.09).timeout.connect(func(): if is_instance_valid(rig): rig.set_flash(Color(1, 1, 1, 0)))
	if had and shield <= 0.0: Sfx.play3d("shield_break", global_position, 1.0); G.fx.shock(global_position + Vector3.UP, 1.6, Color(0.35, 0.75, 1.0), 0.3)
	else: Sfx.play3d("hit_shield" if had else "hit_body", pos, -3.0)
	hurt.emit(d, by, head); if hp <= 0.0: die(by, "")
func knock(v: Vector3) -> void: if state in [GROUND, AIR, SLIDE, GLIDE]: velocity += v; if v.y > 2.0: _state(AIR)
func die(by: Fighter, how: String) -> void:
	if state == DEAD: return
	if not by and clock - last_hit_t < 12.0 and is_instance_valid(last_hit_by): by = last_hit_by
	hp = 0.0; state = DEAD; collision_layer = 0; velocity = Vector3.ZERO; if by and by != self: by.elims += 1
	rig.mod.ik_w = 0.0; rig.upper_goal = 0.0; rig.wing_goal = 0.0; rig.set_weapon(""); rig.hand_item.mesh = null; rig.play_lower(["death_a", "death_b", "death_c"].pick_random(), 1.3); Sfx.play3d("elim", global_position, 4.0, 1.0, 200.0)
	if how != "fell":
		for i in 5: if not slots[i].is_empty(): Pickup.drop(global_position, "item", slots[i]); slots[i] = {}
		for a in ammo: if ammo[a] > 0: Pickup.drop(global_position, "ammo", {}, a, mini(ammo[a], Weapons.AMMO_PACK[a] * 2))
		for r in res: if res[r] > 9: Pickup.drop(global_position, "res", {}, r, mini(res[r], 60))
	eliminated.emit(self, by, how); var tw := create_tween(); tw.tween_interval(0.55 if how != "fell" else 0.0); tw.tween_callback(func(): G.fx.emit("elim", global_position + Vector3.UP * 0.7); G.fx.emit("elim", global_position + Vector3.UP * 0.3); G.fx.light(global_position + Vector3.UP, Color(0.5, 0.95, 1.0), 5.0, 0.7)); tw.tween_method(func(k: float): rig.set_flash(Color(0.5, 0.95, 1.0, k)), 0.0, 1.0, 0.4); tw.tween_property(rig, "scale", Vector3(0.02, 1.2, 0.02), 0.22); tw.tween_callback(func(): rig.visible = false)

# ---- abilities
func ability() -> void:
	if ability_cd > 0.0 or state in [DEAD, MANTLE, SKYFALL, RIDE, POSE]: return
	ability_cd = 24.0; boots = 7.0; velocity.y = 10.5; soft_land = true; _state(AIR); G.fx.shock(global_position, 6.0, Color(0.4, 1.0, 0.9)); G.fx.emit("grav", global_position, Vector3.UP, null, 2.0); G.fx.dust(global_position, 2.0); Sfx.play3d("gravity", global_position, 3.0)
	for f in G.fighters: if f != self and f.alive() and f.global_position.distance_to(global_position) < 6.0: f.knock((f.global_position - global_position).normalized() * 9.0 + Vector3.UP * 8.0)
	for p in get_tree().get_nodes_in_group("mov"): if p.global_position.distance_to(global_position) < 8.0: p.apply_central_impulse(((p.global_position - global_position).normalized() * 5.0 + Vector3.UP * 7.0) * p.mass)
func utility() -> void:
	if utility_cd > 0.0 or state in [DEAD, SKYFALL, RIDE, POSE]: return
	utility_cd = 30.0; shield = minf(100.0, shield + 25.0); G.fx.shock(global_position + Vector3.UP * 0.5, 8.0, Color(0.45, 0.75, 1.0), 0.7); G.fx.emit("heal", global_position + Vector3.UP, Vector3.UP, Color(0.4, 0.8, 1.0)); Sfx.play3d("repair", global_position, 2.0)
	for p in G.structures.pieces.values(): if p.global_position.distance_to(global_position) < 9.0: p.repair(90.0)
	inventory_changed.emit()

# ---- construction
func plan() -> Dictionary: # where the current piece would go
	var id: String = PIECES[piece]; var y := global_position.y; var p := global_position; var f := aim_dir(); var h := flat_dir(); var d := posmod(roundi(i_yaw / (PI / 2.0)), 4); var k := Vector4i.ZERO; var dir := 0
	var up := 1 if i_pitch > 0.62 else 0; var ci := func(v: float) -> int: return floori((v - Structures.OFF) / Structures.CELL)
	var walk := roundi(y / 3.0) if absf(y - 3.0 * roundi(y / 3.0)) < 0.4 else -99
	match id:
		"b_wall":
			var l: int = (walk if walk > -99 else ceili((y - 0.6) / 3.0)) + up; var q := p + h * (1.1 if i_pitch < 0.3 else 0.6); var c := Vector2i(ci.call(q.x), ci.call(q.z))
			var dd := posmod(d + rot_off, 4); k = [Vector4i(c.x, l, c.y, 1), Vector4i(c.x, l, c.y, 2), Vector4i(c.x, l, c.y + 1, 1), Vector4i(c.x + 1, l, c.y, 2)][dd]; dir = 1 if dd in [2, 3] else 0
			if G.structures.pieces.has(k) and rot_off == 0: k.y += 1
		"b_floor", "b_lift":
			var l: int = (walk if walk > -99 else roundi((y + 0.2) / 3.0)) + up; var q := p + h * (3.0 if i_pitch > -0.75 else 0.0); k = Vector4i(ci.call(q.x), l, ci.call(q.z), 0)
			if G.structures.pieces.has(k) and i_pitch > -0.75: q = p + h * 4.6; k = Vector4i(ci.call(q.x), l, ci.call(q.z), 0)
		"b_ramp":
			var l: int = (walk if walk > -99 else floori((y + 0.7) / 3.0)); var q := p + h * 2.3; dir = posmod(d + rot_off, 4); k = Vector4i(ci.call(q.x), l + (1 if up and walk > -99 and G.structures.pieces.has(Vector4i(ci.call(p.x), l, ci.call(p.z), 3)) else 0), ci.call(q.z), 3)
	var cost: Array = COST[id]; var why := ""; var hold := false
	if G.structures.pieces.has(k): why = "Space is occupied"
	elif res[cost[0]] < cost[1]: why = "Not enough " + {alloy = "alloy", fibre = "biofibre", crystal = "crystals"}[cost[0]]
	elif k.y * 3.0 > 78.0: why = "Too high"
	else:
		var t := G.structures.xf(k, dir).origin; var g := G.world.ground(t.x, t.z)
		if g > k.y * 3.0 + (2.7 if id != "b_floor" and id != "b_lift" else 0.9): why = "Blocked by terrain"
		elif not G.structures.supported(k, dir):
			hold = true; if res.crystal < SUSPEND_COST + (15 if id == "b_lift" else 0): why = "No support: needs %d crystals" % SUSPEND_COST
	return {id = id, key = k, dir = dir, why = why, hold = hold}
func place() -> bool:
	var q := plan(); if q.why != "": if is_player: note.emit(q.why); Sfx.ui("deny", -6.0)
	if q.why != "": return false
	return build_at(q)
func build_at(q: Dictionary) -> bool:
	var c: Array = COST[q.id]; if res[c[0]] < c[1]: return false
	var p := G.structures.add("b_floor" if q.id == "b_lift" else q.id, q.key, q.dir, Color.WHITE, Color.WHITE, self); if not p: return false
	res[c[0]] -= c[1]; placed += 1; if q.hold: res.crystal -= SUSPEND_COST; G.structures.suspend(p); if is_player: note.emit("Suspended for %d s" % int(Structures.SUSPEND_TIME))
	if q.id == "b_lift": var m := Assets.inst("jump_pad"); m.position.y = 0.03; m.scale = Vector3.ONE * 0.9; p.add_child(m); p.set_meta("lift", true)
	Sfx.play3d("build", p.global_position, 0.0); G.fx.dust(p.global_position, 1.2); p.mesh.scale = Vector3.ONE * 0.86; p.create_tween().tween_property(p.mesh, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); if G.battle: G.battle.noise(self, 30.0)
	inventory_changed.emit(); return true

# ---- motion
func _state(s: int) -> void:
	if s == state: return
	if state == SLIDE or s == SLIDE: _crouch_shape(s == SLIDE)
	if state == GLIDE: rig.wing_goal = 0.0
	if s == GLIDE: rig.wing_goal = 1.0; Sfx.play3d("wing", global_position, 0.0)
	if s == GROUND: wall_jumps = 0; soft_land = false
	state = s
func _crouch_shape(on: bool) -> void:
	height = 1.12 if on else 1.78; shape.height = height; col.position.y = height * 0.5
func start_glide() -> void: if state in [AIR, SKYFALL]: _state(GLIDE); velocity.y = maxf(velocity.y, -9.0)
func ride_zip(z: Dictionary) -> void:
	zip = z; var d: Vector3 = z.b - z.a; zip_k = clampf((global_position + Vector3.UP * 2.0 - z.a).dot(d) / d.length_squared(), 0.0, 1.0); zip_dir = 1.0 if zip_k < 0.12 else -1.0 if zip_k > 0.88 else signf(aim_dir().dot(d)); _state(ZIP); Sfx.play3d("zip", global_position, 0.0)
func launch(v: Vector3) -> void: velocity = v; soft_land = true; _state(AIR); lift_lock = 0.5; coyote = 0.0; Sfx.play3d("jump_pad", global_position, 2.0); G.fx.emit("grav", global_position, Vector3.UP)
func _ledge(dir: Vector3) -> Dictionary:
	var p := global_position + dir * 0.72; var h := G.world.ray(p + Vector3.UP * 2.55, p + Vector3.UP * 0.55, G.L_SOLID); if h.is_empty() or h.normal.y < 0.7: return {}
	var r: float = h.position.y - global_position.y; if G.world.ray(global_position + Vector3.UP * (r - 0.12), global_position + Vector3.UP * (r - 0.12) + dir * 0.9, G.L_SOLID).is_empty(): return {}
	if not G.world.ray(global_position + Vector3.UP * 1.0, global_position + Vector3.UP * (r + 1.0), G.L_SOLID).is_empty(): return {}
	var to: Vector3 = h.position + Vector3.UP * 0.05; if test_move(Transform3D(global_basis, to + Vector3.UP * 0.04), Vector3.UP * 0.02): return {}
	return {to = to, r = r}
func _mantle(l: Dictionary) -> void: m_from = global_position; m_to = l.to; m_t = 0.0; m_dur = 0.20 + 0.15 * l.r; _state(MANTLE); Sfx.play3d("mantle", global_position, -4.0)
func _physics_process(dt: float) -> void:
	clock += dt; if state == DEAD: return
	alive_time += dt; ability_cd = maxf(0.0, ability_cd - dt); utility_cd = maxf(0.0, utility_cd - dt); lift_lock -= dt; land_t -= dt
	if boots > 0.0: boots -= dt; if fmod(boots, 0.25) < dt and is_player: G.fx.emit("grav", global_position, Vector3.DOWN, null, 0.6)
	if ctl: ctl.think(dt)
	_use_weapon(dt); if state == DEAD: return
	_move(dt); _animate(dt); prev_vel = velocity
	if global_position.y < -50.0: die(null, "fell")
func _move(dt: float) -> void:
	var g: float = 22.0 * G.world.gravity_mul * (0.32 if boots > 0.0 else 1.0); var mv := i_move.limit_length(1.0); var hv := Vector3(velocity.x, 0, velocity.z); if i_jump: jump_buf = 0.14
	i_jump = false; jump_buf -= dt; coyote -= dt; var deep := G.world.water_depth(global_position)
	match state:
		RIDE, POSE: velocity = Vector3.ZERO; return
		MANTLE:
			m_t += dt / m_dur; var k := clampf(m_t, 0.0, 1.0); var p := m_from.lerp(m_to, smoothstep(0.45, 1.0, k)); p.y = lerpf(m_from.y, m_to.y, smoothstep(0.0, 0.62, k)); global_position = p
			if k >= 1.0: velocity = mv * JOG; _state(GROUND)
			return
		ZIP:
			var d: Vector3 = zip.b - zip.a; var l := d.length(); zip_k += zip_dir * 17.0 * dt / l; var out: bool = (zip_k > 0.985 if zip_dir > 0.0 else zip_k < 0.015) or jump_buf > 0.0 or zip.has("dead"); global_position = global_position.lerp(zip.a + d * clampf(zip_k, 0, 1) - Vector3.UP * 2.25, 1.0 - exp(-16.0 * dt)); velocity = d / l * zip_dir * 11.0
			if out: jump_buf = 0.0; velocity.y = maxf(velocity.y, 0.0) + 6.0; soft_land = true; _state(AIR)
			return
		SKYFALL:
			var dive := smoothstep(-0.35, -1.1, i_pitch); velocity.y = move_toward(velocity.y, -lerpf(26.0, 44.0, dive), 26.0 * dt); hv = hv.move_toward(mv * lerpf(17.0, 10.0, dive), 22.0 * dt); velocity.x = hv.x; velocity.z = hv.z; move_and_slide(); var a := altitude()
			if a < 34.0 or (a > 150.0 and global_position.y < 40.0) or jump_buf > 0.0: jump_buf = 0.0; start_glide()
			if is_on_floor() and altitude() < 3.0: _state(GROUND) # touching another fighter in the air is not a landing
			return
		GLIDE:
			var p := clampf(i_pitch, -1.0, 0.45); var k := clampf((0.35 - p) / 1.2, 0.0, 1.0); var sp := lerpf(9.5, 21.0, k); var sink := lerpf(1.9, 12.5, k * k) * (0.4 if boots > 0.0 else 1.0); var f := flat_dir(); var side := f.cross(Vector3.UP); var fw := mv.dot(f)
			var want := f * sp * (1.0 + 0.15 * fw if fw >= 0.0 else 1.0 + 0.45 * fw) + side * mv.dot(side) * 6.0; hv = hv.lerp(want, 1.0 - exp(-2.2 * dt)); velocity = Vector3(hv.x, lerpf(velocity.y, -sink, 1.0 - exp(-2.6 * dt)), hv.z); move_and_slide()
			if jump_buf > 0.0: jump_buf = 0.0; soft_land = true; _state(AIR)
			elif is_on_floor(): _state(GROUND); land_t = 0.18; G.fx.dust(global_position, 1.0); Sfx.play3d("land", global_position, -3.0)
			elif is_on_wall(): soft_land = true; velocity = get_wall_normal() * 2.5; _state(AIR); var l := _ledge(-get_wall_normal().slide(Vector3.UP).normalized()); if l: _mantle(l)
			elif deep > 0.6: _state(SWIM)
			return
		SWIM:
			var s := 4.8 if i_sprint else 3.6; hv = hv.lerp(mv * s, 1.0 - exp(-5.0 * dt)); velocity = Vector3(hv.x, (deep - 1.18) * 5.0, hv.z); move_and_slide(); step_d += hv.length() * dt; if step_d > 2.2: step_d = 0.0; Sfx.play3d("swim", global_position, -6.0)
			if jump_buf > 0.0:
				var l := _ledge(flat_dir()); jump_buf = 0.0
				if l: _mantle(l)
				else: velocity.y = 7.5; _state(AIR)
			elif deep < 0.95 and state == SWIM: _state(GROUND)
			return
	var speed := JOG
	if use_t > 0.0: speed = 2.8
	elif i_aim and (gun() or building): speed = 3.1
	elif i_crouch: speed = WALK
	elif i_sprint and mv.length() > 0.5 and reload_t <= 0.0 and fire_t <= 0.0: speed = SPRINT
	if boots > 0.0: speed *= 1.18
	if deep > 0.35: speed *= 0.7
	if deep > 1.25: _state(SWIM); Sfx.play3d("splash", global_position, 0.0); return
	if state == SLIDE:
		slide_t += dt; var n := get_floor_normal() if is_on_floor() else Vector3.UP; hv += Vector3(n.x, 0, n.z) * 26.0 * dt; hv = hv.move_toward(Vector3.ZERO, (4.5 + slide_t * 5.0) * dt); hv = hv.lerp(hv.length() * (hv.normalized() + mv * 0.6 * dt * 3.0).normalized(), 0.9); hv = hv.limit_length(14.0)
		if fmod(slide_t, 0.12) < dt: G.fx.dust(global_position, 0.5)
		if jump_buf > 0.0 and _headroom(): _jump(); hv = hv.limit_length(11.0)
		elif (hv.length() < 3.4 or not i_crouch) and _headroom(): _state(GROUND)
	elif state == GROUND: hv = hv.move_toward(mv * speed, (44.0 if mv.length() > 0.1 else 36.0) * dt)
	else: hv = (hv + mv * 17.0 * dt).limit_length(maxf(hv.length(), speed))
	velocity.x = hv.x; velocity.z = hv.z
	if state == GROUND:
		if i_crouch and hv.length() > 6.2 and i_sprint: velocity += hv.normalized() * 3.4; slide_t = 0.0; _state(SLIDE); Sfx.play3d("slide", global_position, -2.0)
		elif (i_crouch or not _headroom()) != (height < 1.5): _crouch_shape(i_crouch)
	if state in [GROUND, SLIDE]:
		if is_on_floor(): coyote = 0.13
		elif coyote <= 0.0: _state(AIR)
		if jump_buf > 0.0 and coyote > 0.0 and state == GROUND:
			var l := _ledge(mv.normalized() if mv.length() > 0.3 else flat_dir()); if l and mv.length() > 0.3: jump_buf = 0.0; _mantle(l); return
			_jump()
	elif state == AIR:
		if mv.length() > 0.3 and (is_on_wall() or jump_buf > 0.0): var l := _ledge(mv.normalized()); if l and velocity.y < 6.0: jump_buf = 0.0; _mantle(l); return
		if jump_buf > 0.0:
			if is_on_wall_only() and wall_jumps < 3: var w := get_wall_normal(); velocity = Vector3(w.x, 0, w.z).normalized() * 6.8 + mv * 1.5 + Vector3.UP * 8.6; wall_jumps += 1; jump_buf = 0.0; Sfx.play3d("jump", global_position, -2.0); G.fx.dust(global_position + Vector3.UP * 0.6 - w * 0.3, 0.6)
			elif altitude() > 3.2 and lift_lock < 0.25: jump_buf = 0.0; start_glide(); return
	if state == AIR and velocity.y < -27.0 and altitude() < 190.0 and altitude() > 8.0: start_glide(); return # never a lethal fall over solid ground
	velocity.y -= g * dt; fall_v = velocity.y; var pre := Vector3(velocity.x, 0, velocity.z); move_and_slide()
	for i in get_slide_collision_count(): var c := get_slide_collision(i).get_collider(); if c is Movable: c.apply_impulse(-get_slide_collision(i).get_normal() * minf(pre.length(), 7.0) * 1.4 * sqrt(c.mass) * dt * 12.0, get_slide_collision(i).get_position() - c.global_position)
	if state != AIR and is_on_wall() and mv.length() > 0.2: _step(pre, dt)
	if state == AIR and is_on_floor() and velocity.y <= 0.1:
		var hit := -fall_v - 21.0; Sfx.play3d("land", global_position, -4.0 if hit < 0 else 2.0); if fall_v < -7.0: land_t = 0.16; G.fx.dust(global_position, 0.8 if hit < 0 else 1.6)
		if hit > 0.0 and not soft_land and boots <= 0.0: take_hit(hit * 5.5, null, global_position, Vector3.DOWN)
		if state == AIR: _state(GROUND)
	if lift_lock <= 0.0 and state in [GROUND, SLIDE, AIR]: _pads()
	if state == GROUND and is_on_floor():
		step_d += hv.length() * dt; var stride := 2.5 if hv.length() > 6.0 else 1.9 if hv.length() > 3.4 else 1.3
		if step_d > stride:
			step_d = 0.0; var surf := "grass"; var f := G.world.ray(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.4, G.L_SOLID)
			if f and f.collider is Piece: surf = "wood" if f.collider.mat == "wood" else "stone"
			elif G.world.region_name(global_position) in ["Sunspire City", "The Core"]: surf = "stone"
			Sfx.play3d("step_" + surf, global_position, (-15.0 if i_crouch else -7.0 if hv.length() < 6.0 else -3.0) - (4.0 if is_player else 0.0), 1.0, 42.0); if G.battle and not i_crouch: G.battle.noise(self, 13.0 if hv.length() < 6.0 else 20.0)
func _headroom() -> bool: return height > 1.5 or G.world.ray(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 1.8, G.L_SOLID).is_empty()
func _jump() -> void: jump_buf = 0.0; coyote = 0.0; velocity.y = 8.3; _state(AIR); Sfx.play3d("jump", global_position, -7.0)
func _step(v: Vector3, dt: float) -> void:
	var d := v.normalized() * maxf(v.length() * dt, 0.12); var t := global_transform.translated(Vector3.UP * 0.48); if test_move(global_transform, Vector3.UP * 0.48) or test_move(t, d): return
	var c := KinematicCollision3D.new(); t = t.translated(d); if test_move(t, Vector3.DOWN * 0.5, c) and c.get_normal().y > 0.7: var p := t.origin + c.get_travel(); if p.y > global_position.y + 0.04: global_position = p; velocity.x = v.x; velocity.z = v.z
func _pads() -> void:
	for p in G.world.pads: if absf(p.y - global_position.y) < 0.7 and Vector2(p.x - global_position.x, p.z - global_position.z).length() < 1.35 and G.world.shard_at(p.x, p.z): launch(Vector3(velocity.x * 1.3, 21.0, velocity.z * 1.3)); return
	if is_on_floor():
		for i in get_slide_collision_count(): var c := get_slide_collision(i).get_collider(); if c is Piece and c.has_meta("lift") and Vector2(c.global_position.x - global_position.x, c.global_position.z - global_position.z).length() < 1.4: launch(Vector3(velocity.x * 1.2, 17.0, velocity.z * 1.2)); return

# ---- animation
func _animate(dt: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z); var sp := hv.length(); var m := rig.mod; var armed := gun() and state in [GROUND, AIR, SLIDE]; var aiming := armed and (i_aim or fire_t > 0.0); var face := i_yaw; var clip := "idle"; var rate := 1.0; var up := ""; var urate := 1.0; var ty := i_yaw; var lean_t := Vector2.ZERO
	if sp > 0.6: face = atan2(-hv.x, -hv.z)
	match state:
		GROUND:
			var act := aiming or use_t > 0.0 or swing_t > 0.0 or building or (armed and not i_sprint) or fire_t > 0.0
			if act and sp > 0.6: # keep the chest on target, turn the hips with the movement
				var a := wrapf(face - i_yaw, -PI, PI); var rev := absf(a) > 1.95; if rev: a = wrapf(a - PI, -PI, PI)
				ty = i_yaw + clampf(a, -1.05, 1.05); rate = -1.0 if rev else 1.0
			elif sp > 0.6: ty = face
			elif not act and absf(wrapf(i_yaw - body_yaw, -PI, PI)) < 1.2: ty = body_yaw
			if height < 1.5: clip = "crouch_walk" if sp > 0.5 else "crouch_idle"; rate *= clampf(sp / 1.25, 0.6, 2.2) if sp > 0.5 else 1.0
			elif sp < 0.5: clip = "jump_land" if land_t > 0.0 else "idle"
			elif sp < 1.9: clip = "walk"; rate *= sp / 1.1
			elif sp < 4.2: clip = "rifle_run"; rate *= sp / 2.9
			elif sp < 6.4: clip = "jog"; rate *= sp / 5.7
			else: clip = "sprint"; rate *= sp / 6.5
			var acc := (velocity - prev_vel) / maxf(dt, 0.001); acc.y = 0; var loc := Basis(Vector3.UP, -body_yaw) * acc.limit_length(40.0); lean_t = Vector2(clampf(-loc.x * 0.006, -0.16, 0.16), clampf(-loc.z * 0.0035, -0.12, 0.12) + (0.06 if sp > 6.4 else 0.0))
		AIR: clip = "jump_start" if velocity.y > 3.0 else "jump_loop"; if sp > 1.0 and not aiming and not armed: ty = face
		SLIDE: clip = "slide"; ty = face
		MANTLE: clip = "climb"; rate = 1.6; var d := m_to - m_from; ty = atan2(-d.x, -d.z)
		SWIM: clip = "swim_fwd" if sp > 0.8 else "swim_idle"; ty = face if sp > 0.8 else i_yaw
		GLIDE: clip = "freefall"; ty = face; var side := wrapf(i_yaw - body_yaw, -PI, PI); lean_t = Vector2(clampf(side * 1.2 + i_move.dot(flat_dir().cross(Vector3.UP)) * -0.4, -0.7, 0.7), 0.0)
		SKYFALL: clip = "freefall"; ty = i_yaw
		ZIP: clip = "rope"; ty = face
		POSE: clip = pose; ty = i_yaw
	body_yaw = lerp_angle(body_yaw, ty, 1.0 - exp(-(16.0 if state != GLIDE else 5.0) * dt)); rig.rotation.y = body_yaw
	rig.wing_goal = 1.0 if state == GLIDE else 0.0
	var prone := 1.08 + clampf(-i_pitch, -0.2, 0.7) * 0.35 if state == GLIDE else 0.35 + smoothstep(-0.3, -1.1, i_pitch) * 0.9 if state == SKYFALL else 0.0
	tilt = lerpf(tilt, prone, 1.0 - exp(-7.0 * dt)); rig.rotation.x = -tilt; rig.position = Vector3(0, 0.95, 0) - rig.basis * Vector3(0, 0.95, 0) if tilt > 0.01 else Vector3.ZERO
	swim_lift = lerpf(swim_lift, (1.19 if Vector2(velocity.x, velocity.z).length() > 0.8 else 1.02) + sin(clock * 2.4) * 0.03 if state == SWIM else 0.0, 1.0 - exp(-6.0 * dt)); rig.position.y += swim_lift
	lean = lean.lerp(lean_t, 1.0 - exp(-8.0 * dt)); m.lean = lean; rig.play_lower(clip, rate)
	if state in [GROUND, AIR]:
		if use_t > 0.0: up = "consume" if cur().get("id", "") == "shieldcell" else "interact"
		elif swing_t > 0.0: up = "chop"; urate = 1.5
		elif not cur().is_empty() and cur().id == "grenade" and fire_t > 0.0: up = "grenade"; urate = 1.5
		elif rig.upper == "interact" and rig.upper_goal > 0.0 and rig.upper_w < 0.98: up = "interact"
	if up != "": rig.play_upper(up, urate)
	rig.upper_goal = 1.0 if up != "" else 0.0
	m.hold = cur().id if armed else m.hold; m.ik_w = move_toward(m.ik_w, 1.0 if armed and draw_t < 0.22 else 0.0, dt * 9.0); rig.weapon_mount.visible = armed; rig.hand_item.visible = state in [GROUND, AIR, SLIDE]; rig.hand_item_l.visible = rig.hand_item.visible; m.aim_w = move_toward(m.aim_w, 1.0 if aiming else 0.0, dt * 8.5); m.sprint_w = move_toward(m.sprint_w, 1.0 if armed and i_sprint and sp > 6.0 and not aiming else 0.0, dt * 6.0)
	m.pitch = i_pitch if armed or state == GROUND else 0.0; m.twist = clampf(wrapf(i_yaw - body_yaw, -PI, PI), -1.35, 1.35) if armed and (aiming or not i_sprint) else lerpf(m.twist, 0.0, 0.2); m.recoil = recoil
	m.left_free = 0.0
	if reload_t > 0.0 and gun(): var k: float = 1.0 - reload_t / def().reload; m.left_free = smoothstep(0.05, 0.3, k) * (1.0 - smoothstep(0.62, 0.9, k))
	_feet(sp)
func _feet(sp: float) -> void:
	var m := rig.mod; var cam := get_viewport().get_camera_3d(); var on: bool = state == GROUND and sp < 0.6 and is_on_floor() and cam != null and cam.global_position.distance_squared_to(global_position) < 900.0; m.foot_ik = on or absf(m.pelvis_drop) > 0.005
	var lo := 0.0; var off := [0.0, 0.0]
	if on:
		for i in 2:
			var b := rig.skel.global_transform * rig.skel.get_bone_global_pose(m.ids["foot_l" if i == 0 else "foot_r"]).origin; var h := G.world.ray(Vector3(b.x, global_position.y + 0.5, b.z), Vector3(b.x, global_position.y - 0.45, b.z), G.L_SOLID)
			if h: off[i] = clampf(h.position.y - global_position.y, -0.4, 0.4); m.foot_n[i] = (m.foot_n[i] as Vector3).lerp(rig.skel.global_basis.inverse() * (h.normal as Vector3), 0.2).normalized()
			lo = minf(lo, off[i])
	m.pelvis_drop = lerpf(m.pelvis_drop, lo, 0.2)
	for i in 2: m.foot_off[i] = lerpf(m.foot_off[i], off[i], 0.25)
