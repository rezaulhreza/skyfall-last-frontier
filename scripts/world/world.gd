class_name World
extends Node3D
## Loads the generated island and owns shards, props, water, sky and the collapse.
signal shard_warned(s: Shard)
signal shard_fell(s: Shard)
var data: Dictionary
var bin: PackedByteArray
var shards := {}
var heights: PackedFloat32Array
var sid: PackedInt32Array
var n := 205
var x0 := -204.0
var z0 := -204.0
var chests: Array[Vector4] = []
var chest_info: Array = []
var pads: Array[Vector3] = []
var zips: Array = []
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var core_orb: Node3D
var spinners: Array = []
var gravity_mul := 1.0
var time := 0.0
var sun_dir := Vector3.ZERO
const ZIPS := [[Vector2(-165, -14), Vector2(-206, -20)], [Vector2(150, -40), Vector2(200, -34)], [Vector2(28, 166), Vector2(58, 198)], [Vector2(-62, -168), Vector2(-68, -206)], [Vector2(152, 92), Vector2(188, 142)], [Vector2(90, -68), Vector2(22, -40)], [Vector2(-10, -40), Vector2(1, -24), true], [Vector2(8, -20), Vector2(54, 36), true]]

func _floats(a: Array) -> PackedFloat32Array: return bin.slice(int(a[0]), int(a[0] + a[1])).to_float32_array()
func _ints(a: Array) -> PackedInt32Array: return bin.slice(int(a[0]), int(a[0] + a[1])).to_int32_array()
func _v3(a: Array) -> PackedVector3Array: return bin.slice(int(a[0]), int(a[0] + a[1])).to_vector3_array()

func build() -> void:
	G.world = self
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json")); bin = FileAccess.get_file_as_bytes("res://data/world.bin")
	n = int(data.n); heights = _floats(data.height); var sb := bin.slice(int(data.sid[0]), int(data.sid[0] + data.sid[1])); sid.resize(sb.size() / 2)
	for i in sid.size(): sid[i] = sb.decode_s16(i * 2)
	_sky(); _terrain(); _water()
	G.nav = Nav.new(); G.nav.setup(self)
	G.structures = Structures.new(); add_child(G.structures); G.structures.build_all(data.buildings)
	_items(); _grass(); _zips()

func _terrain() -> void:
	var tm := ShaderMaterial.new(); tm.shader = load("res://shaders/terrain.gdshader")
	var det := Assets.tex_array(["grass", "soil", "rock", "sand", "paving"]); tm.set_shader_parameter("detail_tex", det); tm.set_shader_parameter("normal_tex", Assets.tex_array(["grass_n", "rock_n", "paving_n"])); tm.set_shader_parameter("noise_tex", Assets.noise)
	var cm := ShaderMaterial.new(); cm.shader = load("res://shaders/cliff.gdshader"); cm.set_shader_parameter("detail_tex", det); cm.set_shader_parameter("noise_tex", Assets.noise)
	var im := cm.duplicate(); im.set_shader_parameter("inner", 1.0)
	for r in data.shards:
		var s := Shard.new(); s.id = int(r.id); s.kind = r.kind; s.near = r.near; s.area = r.area; s.position = Vector3(r.origin[0], r.origin[1], r.origin[2]); s.center = s.position
		s.top = _surf(r.top, tm, s, true); s.side = _surf(r.side, cm, s, false)
		if r.has("inner"): s.inner = _surf(r.inner, im, s, false); s.inner.visible = false
		for m in [s.top, s.side]:
			var cs := CollisionShape3D.new(); var c := ConcavePolygonShape3D.new(); c.set_faces(m.mesh.get_faces()); c.backface_collision = false; cs.shape = c; s.add_child(cs)
		add_child(s); shards[s.id] = s
	for i in sid.size(): if sid[i] >= 0 and shards.has(sid[i]): shards[sid[i]].cells.append(i)

func _surf(r: Dictionary, mat: Material, s: Shard, top: bool) -> MeshInstance3D:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = _v3(r.v); a[Mesh.ARRAY_NORMAL] = _v3(r.n); a[Mesh.ARRAY_INDEX] = _ints(r.i)
	if top:
		var cb := bin.slice(int(r.c[0]), int(r.c[0] + r.c[1])); var cols := PackedColorArray(); cols.resize(cb.size() / 4)
		for i in cols.size(): cols[i] = Color8(cb[i * 4], cb[i * 4 + 1], cb[i * 4 + 2], cb[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols; a[Mesh.ARRAY_TEX_UV2] = bin.slice(int(r.u[0]), int(r.u[0] + r.u[1])).to_vector2_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.set_instance_shader_parameter("origin", s.position); s.add_child(mi)
	if not top: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _sky() -> void:
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-33, 128, 0); sun.light_color = Color(1.0, 0.83, 0.62); sun.light_energy = 1.75; sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 150.0; sun.directional_shadow_split_1 = 0.07; sun.directional_shadow_split_2 = 0.2; sun.directional_shadow_split_3 = 0.5; sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.4; sun.shadow_blur = 1.4; sun.light_angular_distance = 0.0; add_child(sun); sun_dir = sun.global_basis.z
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we)
	sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://shaders/sky.gdshader"); sky_mat.set_shader_parameter("noise_tex", Assets.noise)
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.85; env.ambient_light_sky_contribution = 0.75; env.ambient_light_color = Color(0.62, 0.62, 0.92)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.18; env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_light_color = Color(0.93, 0.76, 0.66); env.fog_density = 0.0009; env.fog_aerial_perspective = 0.5; env.fog_sun_scatter = 0.22; env.fog_sky_affect = 0.0; env.fog_height = -26.0; env.fog_height_density = 0.045
	env.adjustment_enabled = true; env.adjustment_saturation = 1.2; env.adjustment_contrast = 1.14; env.adjustment_brightness = 0.98
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(9000, 9000); pm.subdivide_width = 150; pm.subdivide_depth = 150; sea.mesh = pm; sea.position.y = -105.0; sea.extra_cull_margin = 200.0
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/cloudsea.gdshader"); sm.set_shader_parameter("noise_tex", Assets.noise); sm.set_shader_parameter("sun_dir", sun_dir); sea.material_override = sm; sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := QuadMesh.new(); q.size = Vector2(2, 2); mm.mesh = q; var rng := RandomNumberGenerator.new(); rng.seed = 5; var xf: Array[Transform3D] = []
	for c in 34:
		var a := rng.randf() * TAU; var d := rng.randf_range(300, 900); var y := rng.randf_range(-50, 45) if c % 4 else rng.randf_range(80, 160); var sz := rng.randf_range(24, 58) * (d / 480.0)
		for k in 9: var o := Vector3(rng.randfn() * 1.25, absf(rng.randfn()) * 0.42 - 0.2, rng.randfn() * 0.8) * sz; xf.append(Transform3D(Basis().scaled(Vector3.ONE * sz * rng.randf_range(0.55, 1.1) * (1.15 - absf(o.x) / sz * 0.25)), Vector3(cos(a) * d, y, sin(a) * d) + o))
	mm.instance_count = xf.size(); for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var pu := ShaderMaterial.new(); pu.shader = load("res://shaders/puff.gdshader"); pu.set_shader_parameter("noise_tex", Assets.noise); pu.set_shader_parameter("sun_dir", sun_dir); mi.material_override = pu; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _water() -> void:
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/water.gdshader"); wm.set_shader_parameter("noise_tex", Assets.noise)
	for w in [data.lake, data.pond]:
		var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2.ONE * w[2] * (2.3 if w[2] > 20 else 2.0); m.mesh = p; m.material_override = wm; m.position = Vector3(w[0], w[3], w[1]); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := shard_at(w[0], w[1]); if s: s.add_child(m); m.position -= s.position
		else: add_child(m)
	# the pond spills off the rim
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var dir := Vector3(-0.78, 0, -0.62).normalized(); var side := dir.cross(Vector3.UP); var o := Vector3(data.pond[0], data.pond[3] + 0.05, data.pond[1]); var e := 8.0
	while e < 60.0 and ground(o.x + dir.x * e, o.z + dir.z * e) > -900.0: e += 1.0
	o += dir * (e - 2.5)
	for i in 21:
		var t := i / 20.0; var y := -72.0 * t * t; var f := 2.5 * minf(t * 8.0, 1.0) + 11.0 * t
		for u in [0.0, 1.0]: st.set_uv(Vector2(u, t)); st.set_normal(-dir); st.add_vertex(o + dir * f + Vector3(0, y, 0) + side * (u - 0.5) * lerpf(9.0, 15.0, t))
	for i in 20: for k in [0, 1, 2, 1, 3, 2]: st.add_index(i * 2 + k)
	var wf := MeshInstance3D.new(); wf.mesh = st.commit(); var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/waterfall.gdshader"); fm.set_shader_parameter("noise_tex", Assets.noise); wf.material_override = fm; wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ps := shard_at(data.pond[0], data.pond[1]); if ps: ps.add_child(wf); wf.position = -ps.position
	else: add_child(wf)

func _items() -> void:
	for it in data.items:
		var s: Shard = shards.get(int(it.sh)); if not s: continue
		var p := Vector3(it.p[0], it.p[1], it.p[2]); var t: String = it.t; var b := Basis(Vector3.UP, it.r)
		match t:
			"bush", "bush_flower":
				var m := Assets.inst(t); m.transform = Transform3D(b.scaled(Vector3.ONE * it.s), p - s.position); m.visibility_range_end = 120.0; s.add_child(m)
			"crate", "barrel", "buggy":
				var r := Movable.new(); r.setup(t); r.transform = Transform3D(b, p + Vector3.UP * 0.05); add_child(r)
			"jump_pad":
				var m := Assets.inst(t); m.transform = Transform3D(b, p - s.position + Vector3.UP * 0.02); s.add_child(m); pads.append(p)
			"chest": chest_info.append({pos = p, rot = it.r, shard = s, rare = it.has("rare")})
			"core": _landmark(s, p, b, "core_base"); _core(s, p); G.nav.block_disc(p, 3.0, true)
			"observatory":
				_landmark(s, p, b, "obs_wall"); _landmark(s, p + Vector3.UP * 5.0, Basis(Vector3.UP, 0.7), "obs_dome", Color(0.30, 0.70, 0.74)); _landmark(s, p, Basis(Vector3.UP, 0.7), "telescope")
				for k in 40: # wall ring in the nav grid, doorways stay open
					var a := TAU * k / 40.0; var gap := false
					for d in 3: if absf(wrapf(a - (PI / 2.0 - TAU * d / 3.0), -PI, PI)) < 0.16: gap = true
					if not gap: G.nav.block_disc(p + Vector3(cos(a), 0, sin(a)) * 9.0, 0.6, true)
				G.nav.block_disc(p, 2.0, true)
			_:
				if not Prop.SPEC.has(t): continue
				var q := Prop.new(); q.setup(t, it.s); q.transform = Transform3D(b, p - s.position); q.shard = s; s.add_child(q)
				if Prop.SPEC[t][4] > 0.0: G.nav.block_disc(p, Prop.SPEC[t][4] * maxf(it.s, 0.7), true)
				if t == "turbine": var bl := Assets.inst("turbine_blades"); bl.position = Vector3(0, 15.2, -1.35); q.add_child(bl); spinners.append([bl, Vector3.BACK, 0.7])

func _landmark(s: Shard, p: Vector3, b: Basis, id: String, tint := Color.WHITE) -> StaticBody3D:
	var body := StaticBody3D.new(); body.collision_layer = G.L_TERRAIN; body.collision_mask = 0; var m := Assets.inst(id, Color.WHITE, tint); body.add_child(m); var cs := CollisionShape3D.new(); cs.shape = Assets.mesh(id).create_trimesh_shape(); body.add_child(cs); body.transform = Transform3D(b, p - s.position); s.add_child(body); return body
func _core(s: Shard, p: Vector3) -> void:
	core_orb = Node3D.new(); core_orb.position = p - s.position + Vector3.UP * 6.2; s.add_child(core_orb)
	var o := Assets.inst("core_orb"); o.scale = Vector3.ONE * 1.7; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; core_orb.add_child(o); spinners.append([o, Vector3(0.3, 1, 0.1).normalized(), 0.5])
	for k in 3: var r := Assets.inst("core_ring"); r.scale = Vector3.ONE * (2.7 + k * 0.75); r.rotation = Vector3(0.5 * k, 0, 0.7 - 0.6 * k); core_orb.add_child(r); spinners.append([r, Vector3(sin(k * 2.0), 0.4, cos(k * 2.0)).normalized(), 0.55 - 0.12 * k])
	var l := OmniLight3D.new(); l.light_color = Color(0.45, 0.95, 1.0); l.light_energy = 5.0; l.omni_range = 26.0; core_orb.add_child(l)

func _zips() -> void:
	var cab := StandardMaterial3D.new(); cab.albedo_color = Color(0.1, 0.12, 0.16); cab.emission_enabled = true; cab.emission = Color(0.3, 0.9, 0.85); cab.emission_energy_multiplier = 0.7
	for z in ZIPS:
		var e: Array[Vector3] = []; var hs: Array[Shard] = []; var ok := true
		for i in 2:
			var up: float = 60.0 if (z.size() > 2 and i == 1 and z[0].x < 0) or (z.size() > 2 and i == 0 and z[0].x > 0) else 40.0
			var hit := ray(Vector3(z[i].x, 90 if up == 60.0 else 40, z[i].y), Vector3(z[i].x, -40, z[i].y), G.L_TERRAIN)
			if hit.is_empty() or not hit.collider is Shard: ok = false; break
			e.append(hit.position); hs.append(hit.collider)
		if not ok: continue
		for i in 2: var q := Prop.new(); q.setup("pylon", 1.0); q.position = e[i] - hs[i].position; q.shard = hs[i]; hs[i].add_child(q)
		var a := e[0] + Vector3.UP * 4.75; var b := e[1] + Vector3.UP * 4.75; var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.035; cm.bottom_radius = 0.035; cm.height = a.distance_to(b); cm.radial_segments = 6; c.mesh = cm; c.material_override = cab
		add_child(c); c.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5); zips.append({a = a, b = b, sa = hs[0], sb = hs[1], cable = c})

func _grass() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 3
	for k in 7:
		var a := rng.randf() * TAU; var o := Vector3(cos(a * 1.7), 0, sin(a * 1.7)) * rng.randf_range(0.02, 0.24); var d := Vector3(cos(a), 0, sin(a)); var s := d.cross(Vector3.UP); var h := rng.randf_range(0.30, 0.56); var w := rng.randf_range(0.022, 0.036); var b := rng.randf_range(0.08, 0.22)
		var v := [o - s * w, o + s * w, o - s * w * 0.8 + d * b * 0.3 + Vector3.UP * h * 0.5, o + s * w * 0.8 + d * b * 0.3 + Vector3.UP * h * 0.5, o + d * b + Vector3.UP * h]; var uy := [0.0, 0.0, 0.5, 0.5, 1.0]
		for t in [0, 1, 2, 1, 3, 2, 2, 3, 4]: st.set_uv(Vector2(0.5, uy[t])); st.set_normal(Vector3.UP); st.add_vertex(v[t])
	var mesh := st.commit(); var gm := ShaderMaterial.new(); gm.shader = load("res://shaders/grass.gdshader"); gm.set_shader_parameter("noise_tex", Assets.noise); mesh.surface_set_material(0, gm)
	var g := _floats(data.grass); var cells := {}; var dens := Settings.grass
	for i in g.size() / 6:
		if fmod(i * 0.618, 1.0) > dens: continue
		var key := Vector3i(int(g[i * 6 + 5]), floori(g[i * 6] / 24.0), floori(g[i * 6 + 2] / 24.0))
		if not cells.has(key): cells[key] = []
		cells[key].append(i)
	for key in cells:
		var s: Shard = shards.get(key.x); if not s: continue
		var ids: Array = cells[key]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = ids.size(); var c := Vector3((key.y + 0.5) * 24.0, s.position.y, (key.z + 0.5) * 24.0)
		for k in ids.size(): var i: int = ids[k] * 6; mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, i * 1.37).scaled(Vector3.ONE * g[i + 3]), Vector3(g[i], g[i + 1], g[i + 2]) - c)); mm.set_instance_color(k, Color(1, 0.0 if hash(i) % 17 == 0 else 1.0, float(hash(i * 7) % 2)))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = c - s.position; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 92.0; s.add_child(mi)

# ---- queries
func cell_index(x: float, z: float) -> int:
	var i := floori((x - x0) / 2.0); var j := floori((z - z0) / 2.0)
	return j * (n - 1) + i if i >= 0 and j >= 0 and i < n - 1 and j < n - 1 else -1
func shard_at(x: float, z: float) -> Shard:
	var i := cell_index(x, z); return shards.get(sid[i]) if i >= 0 and sid[i] >= 0 else null
func ground(x: float, z: float) -> float:
	var s := shard_at(x, z); if not s or s.state == Shard.FALL: return -999.0
	var fx := (x - x0) / 2.0; var fz := (z - z0) / 2.0; var i := int(fx); var j := int(fz); var u := fx - i; var v := fz - j; var k := j * n + i
	return lerpf(lerpf(heights[k], heights[k + 1], u), lerpf(heights[k + n], heights[k + n + 1], u), v)
func water_depth(p: Vector3) -> float: # how deep a point is under a lake surface
	for w in [data.lake, data.pond]:
		if Vector2(p.x - w[0], p.z - w[1]).length() < w[2] * 1.25:
			var s := shard_at(w[0], w[1]); if s and s.state != Shard.FALL: return w[3] - p.y
	return 0.0
func ray(a: Vector3, b: Vector3, mask: int, ex: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, ex); return get_world_3d().direct_space_state.intersect_ray(q)
func region_name(p: Vector3) -> String:
	for r in data.regions: if Vector2(p.x - r.x, p.z - r.z).length() < r.r + 8.0: return r.name
	return ""
# ---- collapse
func drop_shard(s: Shard) -> void:
	if s.state == Shard.FALL: return
	s.state = Shard.FALL; s.t = 0.0; s.set_physics_process(true)
	if s.inner: s.inner.visible = true
	for i in s.near: var o: Shard = shards.get(int(i)); if o and is_instance_valid(o) and o.inner: o.inner.visible = true
	s.top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; shards.erase(s.id); G.nav.close_shard(s); G.structures.shard_lost(s); shard_fell.emit(s)
	Sfx.play3d("collapse", s.center, 6.0, 1.0, 400.0)
	for z in zips: if z.sa == s or z.sb == s: if is_instance_valid(z.cable): z.cable.queue_free(); z.dead = true
	for c in get_children(): if c is Movable and shard_at(c.global_position.x, c.global_position.z) == null: c.sleeping = false
func _process(dt: float) -> void:
	time += dt
	for s in spinners: if is_instance_valid(s[0]): s[0].rotate_object_local(s[1], s[2] * dt)
