extends Node3D
## Dev tool: world only, saves one screenshot per camera. -- fly=<x,y,z,tx,ty,tz;...>
var args := {}
func _ready() -> void:
	var fx := FX.new(); add_child(fx)
	var t0 := Time.get_ticks_msec(); var w := World.new(); add_child(w); await get_tree().physics_frame; w.build(); print("PRINT world ms ", Time.get_ticks_msec() - t0, " pieces ", G.structures.pieces.size(), " unsupported ", G.structures.check(G.structures.pieces.values()).size())
	Settings.apply(); var cam := Camera3D.new(); cam.far = 6000; cam.fov = 62; add_child(cam); cam.current = true; get_window().size = Vector2i(1280, 800); var i := 0
	if args.has("drop"): for s in args.drop.split(","): w.drop_shard(w.shards[int(s)])
	for v in args.fly.split(";"):
		var f: PackedFloat64Array = v.split_floats(","); cam.global_position = Vector3(f[0], f[1], f[2]); cam.look_at(Vector3(f[3], f[4], f[5])); cam.reset_physics_interpolation()
		for k in int(args.get("frames", "20")): await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/fly%d.png" % i); i += 1
		var rid := get_viewport().get_viewport_rid(); print("PRINT cam ", i, " fps ", Engine.get_frames_per_second(), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
