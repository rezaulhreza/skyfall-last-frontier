class_name Prop
extends StaticBody3D
## Static scenery that can be harvested or shot apart.
const SPEC := { # hp, resource, yield per hit, collider, nav radius, debris
	blossom = [110, "fibre", 9, "tree", 0.4, "wood"], gold_tree = [120, "fibre", 9, "tree", 0.4, "wood"], cypress = [100, "fibre", 9, "tree", 0.4, "wood"], pine_a = [130, "fibre", 9, "tree", 0.4, "wood"], pine_b = [120, "fibre", 9, "tree", 0.4, "wood"], olive = [100, "fibre", 9, "tree", 0.4, "wood"],
	rock_a = [140, "alloy", 6, "hull", 0.9, "stone"], rock_b = [220, "alloy", 7, "hull", 1.5, "stone"], rock_red = [240, "alloy", 7, "hull", 1.8, "stone"], spire_a = [900, "alloy", 7, "mesh", 2.6, "stone"], spire_b = [900, "alloy", 7, "mesh", 3.0, "stone"], rock_arch = [2000, "alloy", 7, "mesh", 0.0, "stone"],
	crystal = [70, "crystal", 6, "hull", 0.7, "stone"], planter = [40, "fibre", 5, "hull", 0.5, "stone"], bench = [40, "fibre", 8, "hull", 0.6, "wood"], cafe = [50, "fibre", 8, "cafe", 0.7, "wood"], stall = [60, "fibre", 9, "hull", 1.1, "wood"], lamp = [70, "alloy", 9, "pole", 0.3, "metal"], boat = [80, "fibre", 9, "mesh", 1.2, "wood"], tank = [260, "alloy", 9, "mesh", 1.4, "metal"],
	fountain = [500, "alloy", 7, "mesh", 2.3, "stone"], gate = [2000, "alloy", 7, "mesh", 0.0, "stone"], lighthouse = [3000, "alloy", 7, "mesh", 2.6, "stone"], crane = [900, "alloy", 9, "mesh", 1.2, "metal"], turbine = [700, "alloy", 9, "mesh", 0.7, "metal"], pylon = [4000, "alloy", 9, "mesh", 0.6, "metal"]}
static var shapes := {}
var type := ""
var hp := 100.0
var spec: Array
var mesh: MeshInstance3D
var shard: Shard
var dead := false
func setup(t: String, sc: float) -> void:
	type = t; spec = SPEC[t]; hp = spec[0] * maxf(sc, 0.6); collision_layer = G.L_PROP; collision_mask = 0
	mesh = Assets.inst(t); mesh.scale = Vector3.ONE * sc; add_child(mesh)
	var cs := CollisionShape3D.new(); cs.shape = _shape(t, sc); add_child(cs)
	if spec[3] == "tree": cs.position.y = 2.2 * sc
	elif spec[3] == "pole": cs.position.y = 1.8
	elif spec[3] == "cafe": # table, plus the canopy so the camera and players never end up inside it
		cs.position.y = 0.4; var top := CollisionShape3D.new(); var c := CylinderShape3D.new(); var bb := mesh.mesh.get_aabb(); c.radius = minf(bb.size.x, bb.size.z) * 0.46 * sc; c.height = 0.4 * sc; top.shape = c; top.position.y = (bb.end.y - 0.38) * sc; add_child(top)
	if t in ["bench", "planter", "cafe", "stall"]: mesh.visibility_range_end = 140.0
	if t in ["stall", "cafe"]: mesh.set_instance_shader_parameter("tint_b", [Color(0.95, 0.42, 0.32), Color(0.16, 0.62, 0.64), Color(0.96, 0.72, 0.28), Color(0.30, 0.46, 0.80)].pick_random())
func _shape(t: String, sc: float) -> Shape3D:
	match spec[3]:
		"tree": var c := CylinderShape3D.new(); c.radius = 0.27 * sc; c.height = 4.4 * sc; return c
		"pole": var c := CylinderShape3D.new(); c.radius = 0.12; c.height = 3.6; return c
		"cafe": var c := CylinderShape3D.new(); c.radius = 0.55; c.height = 0.8; return c
	var key := "%s%.2f" % [t, snappedf(sc, 0.1)]
	if not shapes.has(key):
		var m := Assets.mesh(t); var s: Shape3D
		if spec[3] == "hull":
			var h := m.create_convex_shape(true, true); var p := h.points; for i in p.size(): p[i] *= sc
			h.points = p; s = h
		else:
			var h := m.create_trimesh_shape(); var f := h.get_faces(); for i in f.size(): f[i] *= sc
			h.set_faces(f); s = h
		shapes[key] = s
	return shapes[key]
func take_hit(dmg: float, by: Fighter, pos: Vector3, dir: Vector3, tool := false) -> void:
	if dead: return
	hp -= dmg * (1.0 if spec[0] < 900 or tool else 0.35)
	if tool and by: by.gain(spec[1], int(spec[2] * randf_range(0.85, 1.3)))
	G.fx.impact(pos, -dir, spec[5])
	var tw := create_tween(); var r := mesh.rotation; tw.tween_property(mesh, "rotation", r + Vector3(dir.z, 0, -dir.x) * 0.03, 0.05); tw.tween_property(mesh, "rotation", r, 0.18)
	if hp <= 0: destroy(dir)
func destroy(dir := Vector3.FORWARD) -> void:
	if dead: return
	dead = true; collision_layer = 0
	if spec[4] > 0.0 and shard and shard.state != Shard.FALL: G.nav.block_disc(global_position, spec[4], false)
	if spec[3] == "tree" or type in ["lamp", "turbine", "crane", "lighthouse", "tank"]: # topple, then burst along the trunk
		var ax := Vector3.UP.cross(Vector3(dir.x, 0, dir.z).normalized()); if ax.length() < 0.1: ax = Vector3.RIGHT
		var b := global_basis; var tw := create_tween(); var big := 1.1 if spec[3] == "tree" or type == "lamp" else 2.4
		tw.tween_method(func(a: float): global_basis = Basis(ax.normalized(), a) * b, 0.0, 1.5, big).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			for i in 5: G.fx.burst(global_position + global_basis.y.normalized() * (1.0 + i * (1.1 if big < 2.0 else 2.6)), spec[5], 3, Color.WHITE)
			Sfx.play3d("break_" + spec[5], global_position, 0.0); queue_free())
	else:
		G.fx.burst(global_position + Vector3.UP * 0.6, spec[5], 8, Color(0.75, 0.62, 1.0) if type == "crystal" else Color.WHITE); Sfx.play3d("break_crystal" if type == "crystal" else "break_" + spec[5], global_position, 0.0); queue_free()
