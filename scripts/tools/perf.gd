extends Node
## Dev tool: measures frame cost at fixed viewpoints. -- perf=1 [off=shadow,grass,...] [w= h=]
var args := {}
var b: Battle
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); get_window().size = Vector2i(int(args.get("w", "1440")), int(args.get("h", "900"))); UI.init(); b = Battle.new(); add_child(b); await b.start({auto = true, seed = "3"}); var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for f in G.fighters: b.deploy(f)
	var cam := Camera3D.new(); cam.far = 5000; cam.fov = 68; add_child(cam); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var spots := [[Vector3(-3, 8, 38), Vector3(4, 7.5, 70)], [Vector3(-60, 16, -40), Vector3(-98, 9, -92)], [Vector3(20, 40, 130), Vector3(0, 6, 40)]]
	for off in ["none", "shadow", "grass", "fighters", "pickups", "structs", "props", "clouds", "glow", "ssaa", "half"] if args.get("off", "") == "" else args.off.split(","):
		_tog(off, false); var line := ""
		for s in spots:
			cam.global_position = s[0]; cam.look_at(s[1]); cam.current = true; for i in 12: await get_tree().process_frame
			var g := 0.0; var c := 0.0; var t := Time.get_ticks_usec(); for i in 40: await get_tree().process_frame; g += RenderingServer.viewport_get_measured_render_time_gpu(vp); c += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
			line += " | gpu %5.1f cpu %4.1f frame %5.1f tris %.2fM draws %d" % [g / 40, c / 40, (Time.get_ticks_usec() - t) / 40000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
		print("PRINT %-9s" % off, line); _tog(off, true)
	print("PRINT physics ms %.2f process ms %.2f" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PROCESS) * 1000]); get_tree().quit()
func _tog(k: String, on: bool) -> void:
	match k:
		"shadow": b.world.sun.shadow_enabled = on
		"grass": for m in b.world.find_children("*", "MultiMeshInstance3D", true, false): if m.visibility_range_end > 0: m.visible = on
		"fighters": for f in G.fighters: f.visible = on; f.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		"pickups": for q in Pickup.all: q.visible = on; q.set_process(on)
		"structs": for q in G.structures.pieces.values(): q.visible = on
		"props": for q in b.world.find_children("*", "StaticBody3D", true, false): if q is Prop: q.visible = on
		"clouds": for m in b.world.get_children(): if m is MultiMeshInstance3D: m.visible = on
		"glow": b.world.env.glow_enabled = on
		"ssaa": get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED
		"half": get_viewport().scaling_3d_scale = Settings.scale3d if on else 0.5
