class_name Icons
## Renders item icons from the real models once, at start-up.
static var tex := {}
static func build(parent: Node) -> void:
	if not tex.is_empty(): return
	var set_ := {carbine = [0.0, 0.95], shotgun = [0.0, 1.15], sniper = [0.0, 1.4], launcher = [0.0, 1.25], grenade = [0.5, 0.24], medkit = [0.5, 0.5], shieldcell = [0.4, 0.42], pickaxe = [0.0, 0.95], b_wall = [0.5, 5.2], b_floor = [0.6, 5.4], b_ramp = [0.6, 5.8], jump_pad = [0.6, 3.0]}
	for id in set_:
		var v := SubViewport.new(); v.size = Vector2i(224, 144); v.transparent_bg = true; v.own_world_3d = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ONCE; parent.add_child(v)
		var m := Assets.inst(id, Color(0.9, 0.95, 1.0)); v.add_child(m); var a := m.mesh.get_aabb(); var c := a.get_center(); var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; v.add_child(cam); var y: float = set_[id][0]; var d := Vector3(-1.0, 0.28 if y == 0.0 else 0.7, -y * 1.4 - 0.12).normalized() if not id.begins_with("b_") else Vector3(-0.75, 0.55, 1.0 if id != "b_ramp" else 0.25).normalized(); cam.look_at_from_position(c + d * 12.0, c); cam.far = 40.0
		var mx := 0.0; var my := 0.0; for i in 8: var e := cam.global_transform.affine_inverse() * a.get_endpoint(i); mx = maxf(mx, absf(e.x)); my = maxf(my, absf(e.y))
		cam.size = maxf(my * 2.0, mx * 2.0 * 144.0 / 224.0) * 1.08
		var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -60, 0); l.light_energy = 2.6; v.add_child(l); var we := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color(0, 0, 0, 0); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color(0.85, 0.9, 1.0); en.ambient_light_energy = 1.7; we.environment = en; v.add_child(we); tex[id] = v.get_texture()
