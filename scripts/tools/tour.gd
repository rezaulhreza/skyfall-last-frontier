extends Node
## Dev tool: opens menu screens and match moments in the real game and saves screenshots. -- tour=<name,...>
var args := {}
var g: Game
func snap(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/t_%s.png" % n); print("PRINT snap ", n, " fps ", Engine.get_frames_per_second())
func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(1440, 900); g = Game.new(); g.opts = {seed = args.get("seed", "4")}; add_child(g); var ts: PackedStringArray = args.tour.split(",")
	var k := 0
	while g.busy or g.screen != "main":
		k += 1
		if k % 60 == 0: print("PRINT wait ", g.busy, " ", g.screen, " ", g.cover.modulate.a, " ", g.stage)
		await get_tree().process_frame
	await wait(1.6)
	for t in ts:
		match t:
			"main": await snap("main")
			"fighters": g.fighters(); await wait(1.6); await snap("fighters"); g._back(); await wait(0.2)
			"settings": g.settings(); await wait(0.6); await snap("settings"); g._back(); await wait(0.2)
			"controls": g.controls(); await wait(0.6); await snap("controls"); g._back(); await wait(0.2)
			"match":
				await g.play(); var b := g.battle; var p := b.player; await wait(1.0); await snap("ride"); b.deploy(p); await wait(1.2); await snap("fall"); p.global_position = Vector3(-6, 48, 24); p.reset_physics_interpolation(); g.battle.ctl.yaw = PI; p._state(Fighter.AIR); p.start_glide(); await wait(1.2); await snap("glide"); p.global_position = Vector3(-4, 7, 30); p.velocity = Vector3.ZERO; p._state(Fighter.AIR); p.reset_physics_interpolation(); p.slots = [Weapons.make("carbine", 3), Weapons.make("shotgun", 2), Weapons.make("sniper", 4), Weapons.make("launcher", 1), Weapons.make("medkit", 0, 2)]; p.ammo = {light = 120, shells = 20, heavy = 12, rockets = 4}; p.res = {alloy = 200, fibre = 200, crystal = 60}; p.select(0); await wait(1.2); await snap("carbine")
				Input.action_press("aim"); await wait(0.5); Input.action_press("fire"); await wait(0.35); await snap("fire"); Input.action_release("fire"); Input.action_release("aim"); p.toggle_build(); await wait(0.5); await snap("build"); p.place(); p.piece = 2; await wait(0.3); b.ctl.yaw += PI / 2.0; await wait(0.3); p.place(); await wait(0.4); await snap("built"); p.toggle_build(); p.select(3); b.ctl.yaw -= PI / 2.0; b.ctl.pitch = 0.0; await wait(0.7); Input.action_press("fire"); await wait(0.1); Input.action_release("fire"); await wait(0.28); await snap("rpg"); await wait(0.5); await snap("boom"); Input.action_press("map"); await wait(0.1); Input.action_release("map"); await wait(0.3); await snap("map"); g.hud.map_open = false; g.hud.inv_open = true; await wait(0.3); await snap("inv"); g.hud.inv_open = false; g.pause_menu(); await wait(0.5); await snap("pause"); g.resume()
			"poses":
				await g.play(); var b := g.battle; var p := b.player; b.deploy(p); g.hud.hide_ui = true; b.ready_ok = false; var cam := Camera3D.new(); cam.fov = 34; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); var base := Vector3(4, 6.1, 56); p.ctl = null
				for q in args.get("set", "idle,run,aim,sprint,strafe,back,crouch,slide,reload,shotgun,sniper,launcher").split(","):
					p.global_position = base; p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.height = 1.78; p.i_yaw = 0.0; p.i_pitch = 0.0; p.i_move = Vector3.ZERO; p.i_aim = false; p.i_sprint = false; p.i_crouch = false; p.reload_t = 0.0; p.use_t = 0.0; p.i_fire = false; p.building = false; p.slots = [Weapons.make("carbine", 3), Weapons.make("shotgun", 2), Weapons.make("sniper", 4), Weapons.make("launcher", 1), Weapons.make("medkit", 0, 2)]; p.ammo.light = 90; p.tool_on = true; p.select({shotgun = 1, sniper = 2, launcher = 3, heal = 4}.get(q, 0)); p.reset_physics_interpolation(); await wait(0.45); var d := 0.55
					match q:
						"run": p.i_move = Vector3(0, 0, -1)
						"aim", "shotgun", "sniper", "launcher": p.i_aim = true; d = 0.8
						"sprint": p.i_move = Vector3(0, 0, -1); p.i_sprint = true; d = 0.8
						"strafe": p.i_move = Vector3(1, 0, 0); p.i_aim = true
						"back": p.i_move = Vector3(0, 0, 1); p.i_aim = true
						"crouch": p.i_crouch = true
						"slide": p.i_move = Vector3(0, 0, -1); p.i_sprint = true; await wait(0.5); p.i_crouch = true; d = 0.35
						"reload": p.slots[0].mag = 3; await wait(0.4); p.reload(); d = 0.9
						"glide": p.global_position += Vector3(0, 30, 0); p.reset_physics_interpolation(); p._state(Fighter.AIR); p.start_glide(); d = 1.0
						"fall": p.global_position += Vector3(0, 60, 0); p.reset_physics_interpolation(); p.state = Fighter.SKYFALL; p.i_pitch = -0.9; d = 0.8
						"heal": p.hp = 40; p.shield = 0; await wait(0.1); p.i_fire = true; d = 0.7
						"tool": p.toggle_tool(); await wait(0.4); p.i_fire = true; d = 0.22
						"jump": p.i_jump = true; p.i_move = Vector3(0, 0, -1); d = 0.3
						"up": p.i_aim = true; p.i_pitch = 0.9; d = 0.8
						"down": p.i_aim = true; p.i_pitch = -0.9; d = 0.8
						"victory": p.pose = "victory"; p.state = Fighter.POSE; d = 1.2
					await wait(d); get_tree().paused = true; cam.current = true
					for v in 2: var o := p.get_global_transform_interpolated().origin; cam.global_position = o + (Vector3(-2.3, 1.7, -3.1) if v == 0 else Vector3(1.7, 1.9, 3.3)); cam.look_at(o + Vector3(0, 0.88, 0)); p.rig.visible = true; await get_tree().process_frame; await get_tree().process_frame; await snap("p_%s_%d" % [q, v])
					get_tree().paused = false
	get_tree().quit()
