class_name Pickup
extends Node3D
## Loot on the ground. kind: item | ammo | res | shield
static var all: Array[Pickup] = []
var kind := "item"
var item := {}
var sub := ""
var amount := 0
var spin: Node3D
var t := randf() * 6.0
static var beam_mat: ShaderMaterial
func setup(k: String, it: Dictionary, s := "", n := 0) -> Pickup:
	kind = k; item = it; sub = s; amount = n; spin = Node3D.new(); add_child(spin); var id := "crate"; var col := Color.WHITE; var sc := 1.0; var tint := Color.WHITE
	match kind:
		"item": id = item.id; col = G.GRADE_COL[item.grade] if Weapons.is_gun(item) else Color(0.4, 1.0, 0.55) if id == "medkit" else Color(0.35, 0.75, 1.0) if id == "shieldcell" else Color(1.0, 0.6, 0.35); sc = 1.15 if Weapons.is_gun(item) else 1.7; tint = col
		"ammo": id = "shieldcell"; col = Color(1.0, 0.85, 0.5); sc = 1.0; tint = Color(1.0, 0.8, 0.35)
		"res": id = {alloy = "chunk_metal", fibre = "chunk_wood", crystal = "crystal"}[sub]; col = G.RES_COL[sub]; sc = 0.22 if sub == "crystal" else 0.7
	var m := Assets.inst(id, tint); m.scale = Vector3.ONE * sc; m.position.y = -0.0; spin.add_child(m); spin.position.y = 0.62; if Weapons.is_gun(item): m.rotation.z = 0.35; m.position.z = 0.25
	m.visibility_range_end = 75.0; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not beam_mat: beam_mat = ShaderMaterial.new(); beam_mat.shader = load("res://shaders/beam.gdshader")
	var b := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.30; cm.bottom_radius = 0.34; cm.height = 1.0; cm.cap_top = false; cm.cap_bottom = false; cm.radial_segments = 14; cm.rings = 1; b.mesh = cm; b.material_override = beam_mat; b.set_instance_shader_parameter("col", col); var h: float = (1.6 + item.get("grade", 0) * 0.9) if kind == "item" else 0.7; b.scale.y = h; b.position.y = h * 0.5; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.visibility_range_end = 110.0; add_child(b)
	return self
func _enter_tree() -> void: all.append(self)
func _exit_tree() -> void: all.erase(self)
func _process(dt: float) -> void: t += dt; spin.rotation.y = t * 1.3; spin.position.y = 0.66 + sin(t * 2.2) * 0.07
func label() -> String:
	if kind == "item": return Weapons.label(item) + (" x%d" % item.n if item.n > 1 else "")
	return Weapons.AMMO.get(sub, sub) + " +%d" % amount
static func drop(pos: Vector3, k: String, it: Dictionary, s := "", n := 0, burst := true) -> Pickup:
	var p := Pickup.new().setup(k, it, s, n); var d := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.8, 1.7) if burst else Vector3.ZERO
	if burst and not G.world.ray(pos + Vector3.UP * 0.7, pos + d + Vector3.UP * 0.7, G.L_SOLID).is_empty(): d = Vector3.ZERO
	var h := G.world.ray(pos + d + Vector3.UP * 0.9, pos + d + Vector3.DOWN * 40.0, G.L_TERRAIN | G.L_STRUCT); var at: Vector3 = h.position if h else pos + d; var s2 := G.world.shard_at(at.x, at.z)
	if s2: s2.add_child(p)
	else: G.world.add_child(p)
	p.global_position = at
	if burst: p.spin.position.y = 1.4; p.scale = Vector3.ONE * 0.2; var tw := p.create_tween(); tw.tween_property(p, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return p
