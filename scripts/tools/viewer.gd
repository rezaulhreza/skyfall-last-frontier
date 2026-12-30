extends Node3D
## Dev tool: lays out a model set in a grid and saves a contact-sheet screenshot.
## godot --path . -- view=weapons [cell=1.5] [cols=4] [only=a,b] [yaw=30] [pitch=-15] [out=path]
var args := {}
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new(); add_child(env)
	var e := env.environment
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.42, 0.52, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.68, 0.9); e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.25; e.glow_enabled = true; e.glow_intensity = 0.5
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 150, 0) if args.get("back", "0") == "1" else Vector3(-38, -35, 0)
	sun.light_color = Color(1, 0.86, 0.68); sun.light_energy = 1.7; sun.shadow_enabled = true; add_child(sun)
	var root: Node = load("res://assets/models/%s.glb" % args.view).instantiate()
	var names := []
	for n in root.find_children("*", "MeshInstance3D", true, false): names.append(String(n.name))
	if args.has("only"): names = Array(args.only.split(","))
	var cell := float(args.get("cell", "1.4")); var cols := int(args.get("cols", "4")); var yaw := float(args.get("yaw", "115"))
	var rows := ceili(names.size() / float(cols))
	for i in names.size():
		var m: MeshInstance3D = Assets.inst(names[i]); add_child(m)
		var bb := m.mesh.get_aabb(); var s := cell * 0.86 / maxf(bb.size.length(), 0.01) if args.get("fit", "1") == "1" else 1.0
		var b := Basis.from_euler(Vector3(deg_to_rad(float(args.get("pitch", "14"))), 0, 0)) * Basis(Vector3.UP, deg_to_rad(yaw)) * Basis().scaled(Vector3.ONE * s)
		m.transform = Transform3D(b, Vector3((i % cols - (cols - 1) / 2.0) * cell, -(i / cols - (rows - 1) / 2.0) * cell, 0) - b * bb.get_center())
		var l := Label3D.new(); l.text = names[i]; l.pixel_size = cell * 0.0016; l.position = Vector3(m.position.x + (b * bb.get_center()).x, -(i / cols - (rows - 1) / 2.0) * cell - cell * 0.46, cell * 0.5); add_child(l)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = rows * cell * 1.04; cam.position.z = 40; cam.far = 100; add_child(cam)
	get_window().size = Vector2i(int(1500), int(1500.0 * rows / cols)); 
	for k in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args.get("out", "res://shots/view.png"))
	get_tree().quit()
