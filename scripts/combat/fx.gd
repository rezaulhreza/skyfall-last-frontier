class_name FX
extends Node3D
## Pooled particles, debris bodies, tracers, explosions and damage numbers.
const CHUNKS := 64
var pools := {}
var next := {}
var chunks: Array[RigidBody3D] = []
var ci := 0
var chunk_t := PackedFloat32Array()
var tracers: Array = []
var ti := 0
var lights: Array[OmniLight3D] = []
var rings: Array[MeshInstance3D] = []
var ri := 0
static var tex: Dictionary = {}

func _ready() -> void:
	G.fx = self
	if tex.is_empty(): _make_tex()
	_pool("dust", 14, 14, 1.5, tex.smoke, false, 1.6, 2.2, -0.6, Color(1, 1, 1, 0.55)); _pool("smoke", 6, 26, 2.4, tex.smoke, false, 3.2, 3.0, -1.2, Color(0.30, 0.27, 0.32, 0.8))
	_pool("fire", 6, 30, 0.62, tex.smoke, false, 2.0, 6.8, -1.0, Color(2.5, 1.75, 0.22)); _pool("spark", 16, 12, 0.45, tex.spark, true, 0.16, 7.0, 12.0, Color(1.0, 0.78, 0.4)); _pool("chip", 16, 9, 0.7, tex.chip, false, 0.13, 4.5, 14.0, Color(1, 1, 1))
	_pool("flash", 12, 3, 0.07, tex.star, true, 0.55, 0.4, 0.0, Color(1.0, 0.80, 0.45)); _pool("grav", 10, 26, 1.0, tex.spark, true, 0.26, 3.2, -5.0, Color(0.45, 1.0, 0.92)); _pool("elim", 4, 60, 1.6, tex.spark, true, 0.30, 5.0, -4.5, Color(0.55, 0.95, 1.0)); _pool("heal", 6, 16, 1.0, tex.spark, true, 0.2, 1.4, -2.5, Color(0.5, 1.0, 0.55))
	_pool("trail", 40, 5, 1.3, tex.smoke, false, 0.75, 0.7, -0.5, Color(0.92, 0.88, 0.88, 0.7))
	for i in CHUNKS:
		var b := RigidBody3D.new(); b.collision_layer = 0; b.collision_mask = G.L_TERRAIN | G.L_STRUCT; b.freeze = true; b.visible = false; b.mass = 4.0; var m := MeshInstance3D.new(); m.name = "m"; b.add_child(m)
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(0.34, 0.28, 0.14); c.shape = s; b.add_child(c); add_child(b); chunks.append(b); chunk_t.append(0.0)
	var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; tm.albedo_color = Color(1.0, 0.82, 0.5, 0.9); tm.emission_enabled = true; tm.emission = Color(1, 0.7, 0.35); tm.emission_energy_multiplier = 3.0; tm.disable_receive_shadows = true
	for i in 40: var t := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(0.022, 0.022, 1.0); t.mesh = cm; t.material_override = tm; t.visible = false; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(t); tracers.append({n = t, t = 0.0})
	for i in 4: var l := OmniLight3D.new(); l.light_energy = 0.0; l.omni_range = 12.0; l.visible = false; add_child(l); lights.append(l)
	for i in 6: var r := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 32; s.rings = 16; r.mesh = s; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/shock.gdshader"); r.material_override = sm; r.visible = false; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(r); rings.append(r)
func _make_tex() -> void:
	var mk := func(f: Callable) -> ImageTexture:
		var im := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		for y in 96: for x in 96: im.set_pixel(x, y, f.call(Vector2(x - 47.5, y - 47.5) / 48.0))
		im.generate_mipmaps(); return ImageTexture.create_from_image(im)
	var nz := FastNoiseLite.new(); nz.frequency = 0.035; nz.fractal_octaves = 3; nz.seed = 4
	tex.smoke = mk.call(func(p: Vector2): var r := p.length() + nz.get_noise_2d(p.x * 60, p.y * 60) * 0.55; var s := clampf(0.72 - p.y * 0.35 - p.x * 0.15 + nz.get_noise_2d(p.x * 90 + 50, p.y * 90) * 0.4, 0, 1); return Color(s, s, s, smoothstep(0.85, 0.35, r)))
	tex.spark = mk.call(func(p: Vector2): var r := p.length(); return Color(1, 1, 1, clampf(pow(maxf(1.0 - r, 0.0), 2.2) * 1.6, 0, 1)))
	tex.star = mk.call(func(p: Vector2): var r := p.length(); var a := atan2(p.y, p.x); var k := 0.35 + 0.65 * pow(absf(cos(a * 2.5)), 6.0); return Color(1, 1, 1, clampf((1.0 - r / k) * 2.0, 0, 1)))
	tex.chip = mk.call(func(p: Vector2): var s := 1.0 if absf(p.x) * 1.1 + absf(p.y + p.x * 0.3) < 0.8 else 0.0; var v := 0.75 + 0.25 * signf(p.x - p.y); return Color(v, v, v, s))
func _pool(id: String, n: int, amount: int, life: float, t: Texture2D, add: bool, size: float, speed: float, grav: float, col: Color) -> void:
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if add or id == "fire" else BaseMaterial3D.SHADING_MODE_PER_VERTEX; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX; mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mat.billboard_keep_scale = true; mat.vertex_color_use_as_albedo = true; mat.albedo_texture = t; mat.disable_receive_shadows = true
	if not add and id != "chip": mat.proximity_fade_enabled = true; mat.proximity_fade_distance = 0.6
	if add: mat.albedo_color = Color(2.2, 2.2, 2.2)
	pools[id] = []; next[id] = 0
	for i in n:
		var p := GPUParticles3D.new(); var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = 0.15 if size < 1.0 else 0.5; pm.direction = Vector3.UP; pm.spread = 75.0; pm.initial_velocity_min = speed * 0.35; pm.initial_velocity_max = speed; pm.gravity = Vector3(0, -grav, 0); pm.damping_min = 1.0; pm.damping_max = 3.0; pm.angle_min = -180; pm.angle_max = 180; pm.angular_velocity_min = -60; pm.angular_velocity_max = 60; pm.scale_min = 0.5; pm.scale_max = 1.2; pm.color = col
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.12, Color(1, 1, 1, 1)); if id == "fire": g.set_color(2, Color(0.12, 0.05, 0.05, 0)); g.add_point(0.42, Color(0.95, 0.34, 0.05, 0.97)); g.add_point(0.75, Color(0.22, 0.10, 0.10, 0.6))
		var gt := GradientTexture1D.new(); gt.gradient = g; pm.color_ramp = gt; var sc := Curve.new(); sc.add_point(Vector2(0, 0.45 if size > 1.0 else 1.0)); sc.add_point(Vector2(1, 1.3 if size > 1.0 else 0.2)); var ct := CurveTexture.new(); ct.curve = sc; pm.scale_curve = ct
		p.process_material = pm; var q := QuadMesh.new(); q.size = Vector2.ONE * size; q.material = mat; p.draw_pass_1 = q; p.amount = amount; p.lifetime = life; p.one_shot = true; p.explosiveness = 0.95 if life < 2.0 else 0.8; p.emitting = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3.ONE * -8, Vector3.ONE * 16); add_child(p); pools[id].append(p)
func emit(id: String, pos: Vector3, normal := Vector3.UP, col = null, sc := 1.0) -> void:
	var cam := get_viewport().get_camera_3d(); if cam and cam.global_position.distance_squared_to(pos) > 40000.0 and sc < 3.0: return
	var a: Array = pools[id]; var p: GPUParticles3D = a[next[id]]; next[id] = (next[id] + 1) % a.size()
	p.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal.normalized())) if normal.y > -0.98 else Basis(Vector3.RIGHT, PI), pos).scaled_local(Vector3.ONE * sc); p.reset_physics_interpolation()
	if col != null: p.process_material.color = col
	p.restart(); p.emitting = true
func dust(pos: Vector3, sc := 1.0, col := Color(0.92, 0.84, 0.74)) -> void: emit("dust", pos, Vector3.UP, Color(col, 0.5), sc)
const CHIP := {stone = Color(0.92, 0.84, 0.76), wall = Color(0.95, 0.88, 0.78), wood = Color(0.80, 0.55, 0.32), metal = Color(0.72, 0.78, 0.84), dirt = Color(0.66, 0.50, 0.34)}
func impact(pos: Vector3, n: Vector3, mat := "stone") -> void:
	emit("chip", pos, n, CHIP.get(mat, CHIP.stone)); if mat == "metal": emit("spark", pos, n)
	else: emit("dust", pos, n, Color(CHIP.get(mat, CHIP.stone), 0.4), 0.35)
func burst(pos: Vector3, mat: String, count: int, tint := Color.WHITE, dir := Vector3.ZERO) -> void:
	dust(pos, 1.5, CHIP.get(mat, CHIP.stone) * Color(tint.r, tint.g, tint.b).lerp(Color.WHITE, 0.6)); emit("chip", pos, Vector3.UP, CHIP.get(mat, CHIP.stone) * tint, 2.2)
	var cam := get_viewport().get_camera_3d(); if cam and cam.global_position.distance_squared_to(pos) > 10000.0: count = mini(count, 2)
	var id: String = {"wood": "chunk_wood", "metal": "chunk_metal", "wall": "chunk_wall"}.get(mat, "rock_c")
	for i in count:
		var b := chunks[ci]; chunk_t[ci] = randf_range(3.0, 5.5); ci = (ci + 1) % CHUNKS; var m: MeshInstance3D = b.get_node("m"); m.mesh = Assets.mesh(id); m.scale = Vector3.ONE * randf_range(0.28, 0.62) * (0.7 if id == "rock_c" else 1.0); m.set_instance_shader_parameter("tint_a", tint)
		b.visible = true; b.freeze = false; b.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), pos + Vector3(randf_range(-1.3, 1.3), randf_range(-0.9, 1.1), randf_range(-1.3, 1.3))); b.reset_physics_interpolation(); b.linear_velocity = dir * 4.0 + Vector3(randf_range(-3, 3), randf_range(1, 5), randf_range(-3, 3)); b.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
func tracer(a: Vector3, b: Vector3) -> void:
	var t: Dictionary = tracers[ti]; ti = (ti + 1) % tracers.size(); t.t = 0.07; t.a = a; t.b = b; t.n.visible = true; _tr(t, 0.0)
func _tr(t: Dictionary, k: float) -> void:
	var d: Vector3 = t.b - t.a; var l := d.length(); if l < 0.5: t.n.visible = false; return
	var s := minf(l, 9.0); var p: Vector3 = t.a + d / l * lerpf(s * 0.5, l - s * 0.5, k); t.n.global_transform = Transform3D(Basis.looking_at(d / l, Vector3.UP if absf(d.y / l) < 0.99 else Vector3.RIGHT).scaled_local(Vector3(1, 1, s)), p); t.n.reset_physics_interpolation()
func light(pos: Vector3, col: Color, e: float, dur: float) -> void:
	for l in lights:
		if not l.visible: l.visible = true; l.global_position = pos; l.light_color = col; l.light_energy = e; l.reset_physics_interpolation(); var tw := create_tween(); tw.tween_property(l, "light_energy", 0.0, dur); tw.tween_callback(func(): l.visible = false); return
func shock(pos: Vector3, r: float, col: Color, dur := 0.45) -> void:
	var m := rings[ri]; ri = (ri + 1) % rings.size(); m.visible = true; m.global_position = pos; m.scale = Vector3.ONE * 0.2; m.reset_physics_interpolation(); m.material_override.set_shader_parameter("col", col); var tw := create_tween().set_parallel(); tw.tween_property(m, "scale", Vector3.ONE * r, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); tw.tween_method(func(k: float): m.material_override.set_shader_parameter("fade", k), 1.0, 0.0, dur); tw.chain().tween_callback(func(): m.visible = false)
func explode(pos: Vector3, r: float, dmg: float, by: Fighter) -> void:
	emit("fire", pos, Vector3.UP, null, r / 5.0); emit("smoke", pos + Vector3.UP * 0.5, Vector3.UP, null, r / 4.5); emit("spark", pos, Vector3.UP, null, 2.5); dust(pos, 2.4); shock(pos, r, Color(1.0, 0.72, 0.4)); light(pos + Vector3.UP, Color(1.0, 0.6, 0.25), 9.0, 0.5); Sfx.play3d("explosion", pos, 6.0, randf_range(0.92, 1.06), 220.0)
	if G.player and is_instance_valid(G.player): G.player.shake(clampf(1.2 - G.player.global_position.distance_to(pos) / 28.0, 0.0, 1.0))
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = r; q.shape = s; q.transform.origin = pos; q.collision_mask = G.L_STRUCT | G.L_PROP | G.L_FIGHTER; var done := {}
	for h in get_world_3d().direct_space_state.intersect_shape(q, 48):
		var o: Object = h.collider; if done.has(o) or not is_instance_valid(o): continue
		done[o] = true; var c: Vector3 = o.global_position + Vector3.UP * (0.9 if o is Fighter else 1.2 if o is Piece else 0.4); var d := c - pos; var k := clampf(1.15 - d.length() / r, 0.15, 1.0)
		if o is Fighter:
			if G.world.ray(pos + Vector3.UP * 0.2, c, G.L_TERRAIN | G.L_STRUCT).is_empty() or d.length() < 1.6: o.take_hit(dmg * k, by, c, d.normalized()); o.knock(d.normalized() * 9.0 * k + Vector3.UP * 5.0 * k)
		elif o.has_method("take_hit"): o.take_hit(dmg * k * (2.6 if o is Piece else 1.6), by, c, d.normalized())
	for c in chunks: if c.visible and c.global_position.distance_to(pos) < r: c.apply_impulse((c.global_position - pos).normalized() * 18.0)
func _physics_process(dt: float) -> void:
	for t in tracers: if t.n.visible: t.t -= dt; if t.t <= 0.0: t.n.visible = false
	for t in tracers: if t.n.visible: _tr(t, 1.0 - t.t / 0.07)
	for i in CHUNKS:
		if chunk_t[i] > 0.0:
			chunk_t[i] -= dt; var b := chunks[i]
			if chunk_t[i] < 0.4: b.get_node("m").scale *= 0.86
			if chunk_t[i] <= 0.0 or b.global_position.y < -90.0: chunk_t[i] = 0.0; b.visible = false; b.freeze = true; b.position = Vector3(0, -300, 0)
