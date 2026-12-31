class_name Battle
extends Node3D
## Match director: drop, collapse timeline, world events, placement and results.
signal feed(text: String, color: Color)
signal banner(title: String, sub: String)
signal finished(win: bool, place: int)
signal phase_changed
enum {DROP, PLAY, OVER}
const BOTS := [["Rook", "orso", Color(0.62, 0.20, 0.20), "aggressive"], ["Sable", "kestra", Color(0.22, 0.24, 0.34), "opportunist"], ["Juno", "mira", Color(0.95, 0.62, 0.18), "explorer"], ["Tamsin", "kestra", Color(0.20, 0.55, 0.42), "defensive"], ["Bexley", "vale", Color(0.75, 0.36, 0.62), "builder"], ["Ikaro", "vale", Color(0.86, 0.80, 0.68), "aggressive"], ["Nyx", "mira", Color(0.16, 0.48, 0.70), "opportunist"], ["Harrow", "orso", Color(0.36, 0.46, 0.22), "builder"]]
const WAVES := [[70.0, 8], [52.0, 8], [46.0, 7], [42.0, 6], [38.0, 5], [34.0, 4], [30.0, 3], [28.0, 2], [26.0, 2]] # seconds until the wave falls, shards lost
const WARN := 22.0
var phase := DROP
var world: World
var fx: FX
var player: Fighter
var ctl: PlayerCtl
var clock := 0.0
var carrier: Node3D
var carrier_v := Vector3.ZERO
var carrier_t := 0.0
var order: Array = []
var wave := -1
var wave_t := 0.0
var warned := false
var doomed: Array = []
var center := Vector3.ZERO
var final_warn := false
var alive := 8
var place := 0
var event := ""
var event_t := 0.0
var next_event := 0
var meteors: Array = []
var pods: Array = []
var rng := RandomNumberGenerator.new()
var auto := false
var fast := 1.0
var ready_ok := false
var stats := {shots = 0}
const EVENTS := ["supply", "meteor", "supply", "gravity", "supply", "meteor", "gravity"]

func start(opts := {}) -> void:
	auto = opts.get("auto", false); rng.randomize(); if opts.has("seed"): rng.seed = int(opts.seed); seed(int(opts.seed))
	G.battle = self; G.fighters.clear(); G.player = null; Pickup.all.clear(); Chest.all.clear()
	fx = FX.new(); add_child(fx); G.ball = Ballistics.new(); add_child(G.ball); world = World.new(); add_child(world); await get_tree().physics_frame
	world.build(); Settings.apply(); world.shard_fell.connect(_fell); _order(); await get_tree().physics_frame; await get_tree().physics_frame
	_loot(); _carrier(); _fighters(); ready_ok = true; phase_changed.emit()
func _order() -> void:
	var main: Array = world.shards.values().filter(func(s): return s.kind == "main" and s.area > 700.0 and Vector2(s.center.x, s.center.z).length() < 120.0); center = main[rng.randi() % main.size()].center
	order = world.shards.values(); var key := {}
	for s in order: key[s] = Vector2(s.center.x - center.x, s.center.z - center.z).length() + rng.randf_range(-14, 14) + (40.0 if s.kind == "islet" and s.center.y < 40.0 else 0.0)
	order.sort_custom(func(a, b): return key[a] > key[b])
	for s in order.duplicate(): if s.kind == "islet" and s.center.y > 40.0: order.erase(s); order.insert(24, s)
func risk(s: Shard) -> float: # 0 safe for long, 1 falls next. Everyone can read this on the map.
	var i := order.find(s); if i < 0: return 1.5
	return 1.0 if s in doomed else clampf(1.0 - float(i) / maxf(order.size(), 1.0), 0.0, 1.0) * 0.8
func _loot() -> void:
	for c in world.chest_info: var h := Chest.new().setup(c.rare); c.shard.add_child(h); h.global_transform = Transform3D(Basis(Vector3.UP, c.rot), c.pos)
	for l in world.data.loot:
		var p := Vector3(l[0], l[1], l[2]); var r := rng.randf(); var s := world.shard_at(p.x, p.z); if not s: continue
		if r < 0.16 : var h := Chest.new().setup(rng.randf() < 0.18); s.add_child(h); h.global_transform = Transform3D(Basis(Vector3.UP, rng.randi_range(0, 3) * PI / 2.0), p)
		elif r < 0.52: var w := Weapons.roll(0); Pickup.drop(p, "item", w, "", 0, false); Pickup.drop(p + Vector3(0.7, 0, 0.3), "ammo", {}, Weapons.DEF[w.id].ammo, Weapons.AMMO_PACK[Weapons.DEF[w.id].ammo], false)
		elif r < 0.72: Pickup.drop(p, "item", Weapons.make(["medkit", "shieldcell", "shieldcell"][rng.randi() % 3], 0, rng.randi_range(1, 2)), "", 0, false)
		elif r < 0.80: Pickup.drop(p, "item", Weapons.make("grenade", 0, 2), "", 0, false)
		elif r < 0.92: var a: String = ["light", "light", "shells", "heavy", "rockets"][rng.randi() % 5]; Pickup.drop(p, "ammo", {}, a, Weapons.AMMO_PACK[a], false)
		else: Pickup.drop(p, "res", {}, ["alloy", "fibre", "crystal"][rng.randi() % 3], 20, false)
func _carrier() -> void:
	carrier = Assets.inst("carrier"); add_child(carrier); var a := rng.randf() * TAU; var d := Vector3(cos(a), 0, sin(a)); var o := Vector3(-d.z, 0, d.x) * rng.randf_range(-50, 50); carrier.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), o - d * 265.0 + Vector3.UP * 185.0); carrier_v = d * 21.0; carrier.reset_physics_interpolation()
func _fighters() -> void:
	var roster := BOTS.duplicate(); roster.shuffle(); player = Fighter.new(); player.is_player = true; add_child(player); player.setup(Settings.hero, Cosmetics.cloth(Settings.hero, Settings.cloth), "You"); ctl = PlayerCtl.new(); ctl.f = player; add_child(ctl); player.ctl = ctl; G.player = player; G.fighters.append(player); ctl.yaw = atan2(-carrier_v.x, -carrier_v.z); ctl.pitch = -0.42
	for i in 7: var r: Array = roster[i]; var b := Fighter.new(); add_child(b); b.setup(r[1], r[2], r[0]); var br := BotBrain.new(); b.add_child(br); br.setup(b, r[3], [0.62, 0.9, 1.25][Settings.difficulty] * rng.randf_range(0.88, 1.12)); b.ctl = br; G.fighters.append(b); br.drop_at = _drop_point(i)
	if auto: var br := BotBrain.new(); ctl.add_child(br); br.setup(player, "aggressive", 1.1); br.drop_at = _drop_point(7); ctl.auto = br
	for f in G.fighters: f.state = Fighter.RIDE; f.rig.visible = false; f.collision_layer = 0; f.global_position = carrier.global_position; f.reset_physics_interpolation(); f.eliminated.connect(_eliminated)
	alive = G.fighters.size()
func _drop_point(i: int) -> Vector3:
	var regs: Array = world.data.regions; var r: Dictionary = regs[(i * 3 + rng.randi() % 2) % regs.size()] if i % 3 else regs[0]
	for k in 30: var a := rng.randf() * TAU; var q := Vector2(r.x, r.z) + Vector2(cos(a), sin(a)) * rng.randf_range(4, r.r); var c := G.nav.cell(Vector3(q.x, 0, q.y)); if G.nav.grid.is_in_boundsv(c) and not G.nav.grid.is_point_solid(c): return Vector3(q.x, world.ground(q.x, q.y), q.y)
	return Vector3(r.x, world.ground(r.x, r.z), r.z)
func deploy(f: Fighter) -> void:
	if f.state != Fighter.RIDE: return
	f.collision_layer = G.L_FIGHTER; f.global_position = carrier.global_position + Vector3(rng.randf_range(-1.5, 1.5), -6.0, rng.randf_range(-1.5, 1.5)); f.reset_physics_interpolation(); f.rig.visible = true; f._state(Fighter.SKYFALL); f.velocity = carrier_v * 0.6 + Vector3.DOWN * 6.0; f.rig.play_lower("freefall"); Sfx.play3d("deploy", f.global_position, 3.0, 1.0, 300.0)
func noise(f: Fighter, r: float) -> void: for o in G.fighters: if o != f and o.ctl is BotBrain and o.alive(): o.ctl.hear(f.global_position, r)
func roam_point(p: Vector3, push: float) -> Vector3:
	var best := center; var bs := -1e9
	for k in 9:
		var ss: Array = world.shards.values().filter(func(s): return s.kind == "main" and s.state == Shard.STABLE); if ss.is_empty(): return center
		var s: Shard = ss[randi() % ss.size()]; var q := s.center + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12)); var sc := -q.distance_to(p) * 0.012 - risk(s) * 1.6 + (0.5 if world.region_name(q) != "" else 0.0) + randf() * 0.7 + push * 0.3 * (1.0 - q.distance_to(center) / 200.0); if sc > bs: bs = sc; best = q
	return best

func _physics_process(dt: float) -> void:
	if not ready_ok: return
	clock += dt
	if is_instance_valid(carrier):
		carrier.global_position += carrier_v * dt; carrier_t += dt
		for f in G.fighters:
			if f.state != Fighter.RIDE: continue
			f.global_position = carrier.global_position; var past: float = (carrier.global_position - (f.ctl.drop_at if f.ctl is BotBrain else ctl.auto.drop_at if ctl.auto else Vector3(9999, 0, 0))).slide(Vector3.UP).dot(carrier_v.normalized())
			if ((f.ctl is BotBrain or ctl.auto) and past > -78.0 and carrier_t > 4.0) or (f == player and f.i_jump and carrier_t > 1.0) or carrier.global_position.dot(carrier_v.normalized()) > 165.0: f.i_jump = false; deploy(f)
			f.i_jump = false
		if carrier_t > 34.0: carrier.queue_free()
	if phase == DROP and clock > 24.0: phase = PLAY; _next_wave()
	if phase >= PLAY: _collapse(dt)
	_events(dt)
func _next_wave() -> void:
	wave += 1; warned = false; if wave < WAVES.size(): wave_t = WAVES[wave][0] / fast; doomed = order.slice(0, mini(WAVES[wave][1], maxi(order.size() - 1, 0)))
	else: wave_t = 55.0 / fast; doomed = order.duplicate()
	phase_changed.emit()
func _collapse(dt: float) -> void:
	if doomed.is_empty(): return
	wave_t -= dt
	if not warned and wave_t < WARN:
		warned = true; for s in doomed: s.warn(maxf(wave_t + rng.randf_range(0.0, 4.0), 0.5)); order.erase(s)
		if wave >= WAVES.size(): final_warn = true; banner.emit("Last ground is breaking", "Nothing below will hold. Outlast them."); Sfx.ui("vo_final", 0.0, 1.0, "Voice")
		else: banner.emit("Ground failing", "%d sections fall in %d seconds" % [doomed.size(), int(wave_t)]); Sfx.ui("vo_collapse" if wave > 0 else "vo_first", 0.0, 1.0, "Voice")
		Sfx.ui("alarm", -6.0)
	if wave_t <= 0.0 and order.size() > 0:
		_next_wave(); if order.size() == 1: banner.emit("Final platform", "Hold the last piece of Skyfall"); Sfx.ui("vo_platform", 0.0, 1.0, "Voice")
	elif wave_t <= -8.0: doomed = []
func _fell(s: Shard) -> void:
	if player and is_instance_valid(player): player.shake(clampf(1.1 - s.center.distance_to(player.global_position) / 150.0, 0.0, 0.8))
	phase_changed.emit()
# ---- events
func _events(dt: float) -> void:
	event_t -= dt
	if event == "gravity":
		if event_t <= 0.0: event = ""; world.gravity_mul = 1.0; banner.emit("Gravity restored", ""); phase_changed.emit()
		elif fmod(event_t, 0.5) < dt: for b in get_tree().get_nodes_in_group("mov"): if b.global_position.distance_to(player.global_position) < 90.0 and b.linear_velocity.y < 0.6: b.apply_central_impulse(Vector3(rng.randf_range(-1, 1), 5.2, rng.randf_range(-1, 1)) * b.mass); b.angular_velocity = Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.8
	if event == "meteor":
		if event_t <= 0.0: event = ""
		elif fmod(event_t, 0.85) < dt: _meteor()
	if phase == PLAY and event == "" and wave >= 1 and next_event < EVENTS.size() and wave > next_event and wave_t < WARN + 14.0: trigger(EVENTS[next_event]); next_event += 1
	for i in range(meteors.size() - 1, -1, -1):
		var m: Dictionary = meteors[i]; m.n.global_position += m.v * dt; m.n.rotate_x(dt * 4.0); fx.emit("trail", m.n.global_position, Vector3.UP, Color(1.0, 0.55, 0.25, 0.9), 3.5)
		if m.n.global_position.y <= m.y: fx.explode(m.n.global_position, 7.0, 60.0, null); fx.burst(m.n.global_position, "stone", 9); if is_instance_valid(m.ring): m.ring.queue_free()
		if m.n.global_position.y <= m.y or m.n.global_position.y < -100.0: m.n.queue_free(); meteors.remove_at(i)
	for i in range(pods.size() - 1, -1, -1):
		if not is_instance_valid(pods[i]): pods.remove_at(i); continue
		var c: Chest = pods[i]
		var g := world.ground(c.global_position.x, c.global_position.z); if c.global_position.y > g + 0.05 and not c.has_meta("down"): c.global_position.y = maxf(g, c.global_position.y - 13.0 * dt)
		elif not c.has_meta("down"): c.set_meta("down", 1); fx.dust(c.global_position, 3.0); Sfx.play3d("explosion", c.global_position, -4.0, 1.4); if g > -900.0: c.reparent(world.shard_at(c.global_position.x, c.global_position.z))
func trigger(e: String) -> void:
	match e:
		"gravity": event = e; event_t = 24.0; world.gravity_mul = 0.4; banner.emit("Gravity storm", "Jump high. Loose objects float."); Sfx.ui("vo_gravity", 0.0, 1.0, "Voice"); Sfx.ui("gravity", 0.0, 0.6)
		"meteor": event = e; event_t = 15.0; banner.emit("Meteor shower", "Watch the ground markers"); Sfx.ui("vo_meteor", 0.0, 1.0, "Voice")
		"supply":
			var ss: Array = world.shards.values().filter(func(s): return s.kind == "main" and s.state == Shard.STABLE and risk(s) < 0.75); if ss.is_empty(): return
			var s: Shard = ss[rng.randi() % ss.size()]; var c := Chest.new().setup(true, true); world.add_child(c); c.global_position = s.center + Vector3(rng.randf_range(-7, 7), 95.0, rng.randf_range(-7, 7)); pods.append(c); var b := Pickup.new(); b.queue_free(); var m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.7; cm.bottom_radius = 0.7; cm.height = 60; cm.cap_top = false; cm.cap_bottom = false; m.mesh = cm; m.material_override = Pickup.beam_mat; m.set_instance_shader_parameter("col", Color(1.0, 0.75, 0.3)); m.position.y = 30; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.add_child(m)
			banner.emit("Supply capsule inbound", world.region_name(s.center) if world.region_name(s.center) != "" else "Follow the golden light"); Sfx.ui("vo_supply", 0.0, 1.0, "Voice")
func _meteor() -> void:
	var ps: Array = G.fighters.filter(func(f): return f.alive()); var f: Fighter = ps[rng.randi() % ps.size()]; var p := f.global_position + Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-24, 24)); var y := world.ground(p.x, p.z); if y < -900.0: return
	var m := Assets.inst("rock_red"); m.scale = Vector3.ONE * 0.8; add_child(m); m.set_instance_shader_parameter("flash", Color(1.0, 0.35, 0.08, 0.75)); m.global_position = Vector3(p.x + 30, y + 78, p.z + 12); m.reset_physics_interpolation(); var r := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 5.6; tm.outer_radius = 6.0; r.mesh = tm; r.scale.y = 0.2; r.material_override = Pickup.beam_mat; var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.albedo_color = Color(1.0, 0.35, 0.15); r.material_override = rm; add_child(r); r.global_position = Vector3(p.x, y + 0.25, p.z)
	meteors.append({n = m, v = Vector3(-30, -78, -12) / 2.1, y = y, ring = r}); Sfx.play3d("meteor", m.global_position, 4.0, 1.0, 260.0)
# ---- results
func _eliminated(f: Fighter, by: Fighter, how: String) -> void:
	alive -= 1; var who := f.display; feed.emit(("%s eliminated %s" % [by.display, who]) if by and by != f else ("%s fell from Skyfall" % who if how == "fell" else "%s was eliminated" % who), Color(1.0, 0.82, 0.4) if by == player else Color(1.0, 0.5, 0.45) if f == player else Color.WHITE)
	phase_changed.emit(); if phase == OVER: return
	if by == player and f != player: Sfx.ui("elim_ui", 0.0); Settings.rumble(0.5, 0.8, 0.25); Settings.stats.elims += int(not auto)
	if f == player: place = alive + 1; phase = OVER; ctl.enabled = false; Engine.time_scale = 0.35 if not auto else Engine.time_scale; _end(false, by)
	elif alive == 1 and player.alive(): place = 1; phase = OVER; _end(true, null)
func _fireworks() -> void:
	for i in 14:
		if not is_instance_valid(player): return
		var a := rng.randf() * TAU; fx.emit(["elim", "grav", "heal"][i % 3], player.global_position + Vector3(cos(a) * 2.6, rng.randf_range(2.2, 4.0), sin(a) * 2.6), Vector3.UP, [UI.GOLD, UI.TEAL, UI.CORAL][i % 3]); await get_tree().create_timer(0.35).timeout
func _end(win: bool, by: Fighter) -> void:
	if not auto: # simulated matches do not count
		Settings.stats.matches += 1; Settings.stats.wins += int(win); Settings.stats.xp += 60 + (8 - place) * 25 + player.elims * 40 + (200 if win else 0); Settings.save()
	if win:
		Engine.time_scale = 0.3 if not auto else Engine.time_scale; Sfx.ui("victory", 2.0); await get_tree().create_timer(1.1, true, false, true).timeout; Engine.time_scale = 1.0 if not auto else Engine.time_scale; Sfx.ui("vo_victory", 0.0, 1.0, "Voice"); ctl.enabled = false; player.building = false; player.tool_on = false; player.set("i_move", Vector3.ZERO)
		if player.is_on_floor(): player.pose = "victory"; player.rig.set_weapon(""); player.state = Fighter.POSE; _fireworks(); get_tree().create_timer(2.4).timeout.connect(func(): if is_instance_valid(player): player.pose = "arm_pump"); for s in world.shards.values(): s.set_physics_process(false)
	else:
		Sfx.ui("defeat", 0.0); await get_tree().create_timer(1.6, true, false, true).timeout; Engine.time_scale = 1.0 if not auto else Engine.time_scale; Sfx.ui("vo_defeat", 0.0, 1.0, "Voice"); if is_instance_valid(by) and by.alive() and by != player: ctl.spectate = by
	finished.emit(win, place)
