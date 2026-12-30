extends Node3D
## Dev tool: poses the fighters and saves a multi-angle sheet. -- chars=<rows> where a row is hero:lower:weapon:aim[:pitch[:sprint]] separated by commas
var args := {}
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new(); add_child(env); var e := env.environment
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.54, 0.66); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.65, 0.7, 0.9); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.25
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 155, 0); sun.light_color = Color(1, 0.88, 0.72); sun.light_energy = 1.7; sun.shadow_enabled = true; add_child(sun)
	var rows: PackedStringArray = args.chars.split(","); var angles := [0.0, 45.0, 90.0, 180.0, 270.0, 315.0]
	var cw := float(args.get("w", "1.7")); var ch := float(args.get("h", "2.1"))
	var floor_m := MeshInstance3D.new(); 
	for r in rows.size():
		var p := rows[r].split(":")
		for a in angles.size():
			var rig := FighterRig.new(); add_child(rig); rig.setup(p[0]); rig.position = Vector3((a - 2.5) * cw, -r * ch, 0); rig.rotation.y = PI + deg_to_rad(angles[a])
			rig.play_lower(p[1] if p.size() > 1 else "idle")
			var w := p[2] if p.size() > 2 else ""
			rig.set_weapon(w); rig.mod.hold = w; rig.mod.ik_w = 1.0 if w != "" else 0.0; rig.upper_goal = 1.0 if w != "" else 0.0; rig.upper_w = rig.upper_goal
			rig.mod.aim_w = float(p[3]) if p.size() > 3 else 0.0; rig.mod.pitch = deg_to_rad(float(p[4])) if p.size() > 4 else 0.0; rig.mod.sprint_w = float(p[5]) if p.size() > 5 else 0.0
			rig.mod.left_free = float(p[6]) if p.size() > 6 else 0.0
			if p.size() > 7: rig.play_upper(p[7]); rig.hand_item.mesh = Assets.mesh(p[8]); rig.upper_goal = 1.0; rig.upper_w = 1.0
			if p[1] == "glide": rig.wing_goal = 1.0; rig.wing_t = 0.95
		var pl := MeshInstance3D.new(); pl.mesh = BoxMesh.new(); pl.mesh.size = Vector3(cw * 6, 0.02, 1.2); pl.position = Vector3(0, -r * ch - 0.01, 0); add_child(pl)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = rows.size() * ch; cam.position = Vector3(0, -(rows.size() - 1) * ch / 2.0 + 0.95, 30); cam.far = 60; add_child(cam)
	get_window().size = Vector2i(1500, int(1500.0 * rows.size() * ch / (cw * 6)))
	for k in int(args.get("frames", "40")): await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args.get("out", "res://shots/chars.png")); get_tree().quit()
