class_name PlayerCtl
extends Node3D
## Reads the controller or keyboard, drives the third-person camera and the player's Fighter.
var f: Fighter
var cam := Camera3D.new()
var yaw := 0.0
var pitch := -0.1
var sprint := false
var crouch := false
var dist := 3.2
var side := 0.55
var up := 1.55
var fov := 68.0
var trauma := 0.0
var kick_v := 0.0
var enabled := true
var auto: BotBrain        # test mode: an AI drives the player's body
var orbit := 0.0
var target_dist := 100.0
var assist: Fighter
var spectate: Fighter
var ghost := MeshInstance3D.new()   # shows where the selected piece will go
var ghost_mat := ShaderMaterial.new()
const GHOST_OK := Color(0.22, 0.88, 0.70)
const GHOST_HOLD := Color(0.62, 0.48, 1.0)
const GHOST_BAD := Color(1.0, 0.36, 0.28)
func _ready() -> void:
	cam.far = 5000.0; cam.near = 0.08; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.current = true; cam.top_level = true
	ghost_mat.shader = load("res://shaders/ghost.gdshader"); ghost.material_override = ghost_mat; ghost.top_level = true; ghost.visible = false; ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(ghost)
	f.hurt.connect(func(d, _b, _h): shake(clampf(d / 60.0, 0.12, 0.6)); Settings.rumble(0.3, clampf(d / 50.0, 0.2, 1.0), 0.18))
func shake(a: float) -> void: trauma = minf(1.0, trauma + a); if a > 0.25: Settings.rumble(a * 0.6, a, 0.25)
func kick(k: float) -> void: pitch += deg_to_rad(k * 0.75); yaw += deg_to_rad(randf_range(-0.3, 0.3) * k); kick_v += deg_to_rad(k * 0.42); trauma = minf(1.0, trauma + k * 0.035); Settings.rumble(clampf(k * 0.12, 0.05, 0.6), clampf(k * 0.22, 0.12, 1.0), 0.06 + k * 0.02)
func _unhandled_input(e: InputEvent) -> void:
	if enabled and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not auto:
		var s := 0.0024 * Settings.sens * (Settings.ads_sens * (cam.fov / 68.0) if f.i_aim else 1.0); yaw -= e.relative.x * s; pitch = clampf(pitch - e.relative.y * s * (-1.0 if Settings.invert_y else 1.0), -1.45, 1.35)
func _stick(x: int, y: int) -> Vector2:
	var v := Vector2.ZERO
	for d in Input.get_connected_joypads(): var q := Vector2(Input.get_joy_axis(d, x), Input.get_joy_axis(d, y)); if q.length() > v.length(): v = q
	var l := v.length(); return v / l * clampf((l - Settings.dead_zone) / (0.96 - Settings.dead_zone), 0.0, 1.0) if l > Settings.dead_zone else Vector2.ZERO
func think(dt: float) -> void:
	if auto: auto.think(dt); yaw = f.i_yaw; pitch = f.i_pitch; return
	if not enabled: f.i_move = Vector3.ZERO; f.i_fire = false; f.i_aim = false; return
	var ls := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y); var kb := Input.get_vector("left", "right", "up", "down"); if kb.length() > 0.1: ls = kb
	var b := Basis(Vector3.UP, yaw); f.i_move = b * Vector3(ls.x, 0, ls.y)
	if Input.is_action_just_pressed("sprint"): sprint = true; crouch = false if f.state != Fighter.SLIDE else crouch
	if ls.length() < 0.35 or (not Settings.pad and not Input.is_action_pressed("sprint")): sprint = false
	f.i_sprint = sprint and ls.y < 0.3
	if Input.is_action_just_pressed("crouch"): crouch = not crouch
	if Input.is_action_just_pressed("jump"): f.i_jump = true; if f.state != Fighter.SLIDE: crouch = false
	f.i_crouch = crouch; f.i_aim = Input.is_action_pressed("aim"); f.i_fire = Input.is_action_pressed("fire")
	if Input.is_action_just_pressed("build"): f.toggle_build()
	if Input.is_action_just_pressed("tool"): f.toggle_tool()
	if Input.is_action_just_pressed("next"): f.cycle(1)
	if Input.is_action_just_pressed("prev"): f.cycle(-1)
	if Input.is_action_just_pressed("ability"): f.ability()
	if Input.is_action_just_pressed("utility"): f.utility()
	if Input.is_action_just_pressed("use"):
		if f.building and Settings.pad: f.rot_off = (f.rot_off + 1) % 4
		elif not f.interact() and Settings.pad: f.reload()
	if Input.is_action_just_pressed("reload"):
		if f.building: f.rot_off = (f.rot_off + 1) % 4
		else: f.reload()
	for i in 5: if Input.is_action_just_pressed("slot%d" % (i + 1)): f.select(i)
	_look(dt); f.i_yaw = yaw; f.i_pitch = pitch; _aim()
func _podium(dt: float, p: Vector3) -> void: # swings round to the winner's face and keeps them right of the results
	var first := orbit == 0.0; orbit += dt; ghost.visible = false; f.rig.visible = true; var a := yaw + 0.42 * sin(orbit * 0.22) - 0.25; var b := Basis(Vector3.UP, a); var d := 4.3
	var h := G.world.ray(p + Vector3.UP * 1.3, p + Vector3.UP * 1.3 + b * Vector3(0, 0.1, -d - 0.3), G.L_SOLID, [f.get_rid()]); if h: d = maxf(2.2, h.position.distance_to(p + Vector3.UP * 1.3) - 0.3)
	var o := p + b * Vector3(0, 1.05, -d); var goal := Transform3D(Basis.IDENTITY, o).looking_at(p + Vector3.UP * 1.0 + b * Vector3(d * 0.30, 0, 0)); cam.global_transform = goal if first else cam.global_transform.interpolate_with(goal, 1.0 - exp(-3.2 * dt)); cam.fov = 46.0
	RenderingServer.global_shader_parameter_set("hero_pos", p)
func _preview() -> void:
	ghost.visible = f.building and enabled and not auto and f.alive() and f.state in [Fighter.GROUND, Fighter.AIR, Fighter.SLIDE]
	if not ghost.visible: return
	var q := f.plan(); var id: String = "b_floor" if q.id == "b_lift" else q.id
	if ghost.get_meta("id", "") != id: ghost.mesh = Assets.mesh(id); ghost.set_meta("id", id)
	ghost.global_transform = G.structures.xf(q.key, q.dir); ghost_mat.set_shader_parameter("tint", GHOST_BAD if q.why != "" else GHOST_HOLD if q.hold else GHOST_OK)
func _look(dt: float) -> void:
	var rs := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y); var sp := Settings.sens * (Settings.ads_sens * clampf(cam.fov / 60.0, 0.4, 1.0) if f.i_aim else 1.0); assist = null
	if Settings.pad and Settings.aim_assist > 0.0 and f.gun(): # slow the reticle over a target and nudge it gently
		var best := 0.10
		for o in G.fighters:
			if o == f or not o.alive(): continue
			var d := o.global_position + Vector3.UP * o.height * 0.62 - cam.global_position; var l := d.length(); if l > 110.0: continue
			var a := (-cam.global_basis.z).angle_to(d); if a < best and a < 0.035 + 1.1 / l and G.world.ray(cam.global_position, o.eye(), G.L_SOLID).is_empty(): best = a; assist = o
		if assist:
			sp *= lerpf(1.0, 0.52, Settings.aim_assist)
			if rs.length() > 0.08 or f.i_move.length() > 0.3:
				var d := assist.global_position + Vector3.UP * assist.height * 0.62 - cam.global_position; var pull := dt * 3.2 * Settings.aim_assist * (1.4 if f.i_aim else 0.7); yaw += wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI) * pull; pitch += (atan2(d.y, Vector2(d.x, d.z).length()) - pitch) * pull
	var c := rs * rs.length(); yaw -= c.x * 4.1 * sp * dt; pitch -= c.y * 2.9 * sp * dt * (-1.0 if Settings.invert_y else 1.0)
	var r := minf(kick_v, kick_v * 7.0 * dt + 0.0004); kick_v -= r; pitch = clampf(pitch - r, -1.45, 1.35)
func _aim() -> void:
	var o := cam.global_position; var d := -cam.global_basis.z; var skip := maxf(0.0, (f.eye() - o).dot(d)); var h := G.world.ray(o + d * skip, o + d * 400.0, G.L_SOLID | G.L_FIGHTER, [f.get_rid()]); f.aim_point = h.position if h else o + d * 300.0; target_dist = f.aim_point.distance_to(f.eye())
	if target_dist < 1.2: f.aim_point = f.eye() + d * 5.0
func _process(dt: float) -> void:
	var t: Fighter = spectate if is_instance_valid(spectate) else f; var st := t.state; var p := t.get_global_transform_interpolated().origin; var scope := false; var w := {}
	if t.gun(): w = t.def()
	var aim := t.i_aim and (t.gun() or t.building) and st in [Fighter.GROUND, Fighter.AIR, Fighter.SLIDE]; var tf := 68.0; var td := 3.3; var ts := 0.62; var tu := 1.58 if t.height > 1.5 else 1.05
	if t.building: td = 4.3; tu += 0.25
	if aim and w: tf = w.fov; td = 1.75; ts = 0.52; scope = t.cur().id == "sniper"
	elif st == Fighter.GLIDE: td = 6.4; ts = 0.0; tu = 1.7; tf = 74.0 + clampf(t.velocity.length() - 12.0, 0.0, 10.0)
	elif st == Fighter.SKYFALL: td = 6.0; ts = 0.0; tf = 82.0
	elif st == Fighter.RIDE: td = 26.0; ts = 0.0; tu = 6.0; tf = 66.0
	elif st == Fighter.DEAD: td = 5.5; ts = 0.0; tu = 1.0
	elif st == Fighter.SLIDE or (t.i_sprint and t.velocity.length() > 6.0): tf = 74.0; td = 3.6
	if st == Fighter.POSE: _podium(dt, p); return
	if G.battle.phase == Battle.OVER: ts = -1.15; td = maxf(td, 4.2) # leaves room for the results panel
	var k := 1.0 - exp(-dt * (16.0 if aim else 9.0)); fov = lerpf(fov, tf, k); dist = lerpf(dist, td, k); side = lerpf(side, ts, k); up = lerpf(up, tu, k); trauma = maxf(0.0, trauma - dt * 1.9)
	var y := yaw; var pi := pitch
	if spectate: y = lerp_angle(cam.global_rotation.y, spectate.i_yaw, 1.0 - exp(-3.0 * dt)); pi = -0.18
	var b := Basis.from_euler(Vector3(pi, y, 0)); var head := p + Vector3.UP * up; var ex: Array[RID] = [t.get_rid()]; var s := side
	var h := G.world.ray(head, head + b.x * (s + 0.25), G.L_SOLID, ex); if h: s = maxf(0.0, head.distance_to(h.position) - 0.25)
	var piv := head + b.x * s; var d := dist
	for o in [Vector3.ZERO, b.x * 0.2, -b.x * 0.2, b.y * 0.2, -b.y * 0.2]: h = G.world.ray(piv + o * 0.4, piv + b.z * (d + 0.25) + o, G.L_SOLID, ex); if h: d = maxf(0.25, minf(d, piv.distance_to(h.position) - 0.22))
	var full := scope and t.rig.mod.aim_w > 0.85; if full: piv = p + Vector3.UP * (t.height - 0.2); d = 0.0
	if d < dist: dist = d if not full else dist
	var sh := trauma * trauma; var n := Time.get_ticks_msec() * 0.03; b = b * Basis.from_euler(Vector3(sin(n * 1.7) * 0.030, sin(n * 2.1 + 1.0) * 0.030, sin(n * 1.3 + 2.0) * 0.045) * sh)
	_preview()
	cam.global_transform = Transform3D(b, piv + b.z * d); cam.fov = fov; if st != Fighter.DEAD: t.rig.visible = not full and d > 0.55
	RenderingServer.global_shader_parameter_set("hero_pos", p)
