extends Node
## Dev tool: opens menu screens and match moments in the real game and saves screenshots. -- tour=<name,...>
var args := {}
var g: Game
func snap(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(args.get("out", "res://shots") + "/t_%s.png" % n); print("PRINT snap ", n, " fps ", Engine.get_frames_per_second())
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
				Input.action_press("aim"); await wait(0.5); Input.action_press("fire"); await wait(0.35); await snap("fire"); Input.action_release("fire"); Input.action_release("aim"); p.toggle_build(); await wait(0.5); await snap("build"); p.place(); p.piece = 2; await wait(0.3); b.ctl.yaw += PI / 2.0; await wait(0.3); p.place(); await wait(0.4); await snap("built"); p.toggle_build(); p.select(3); b.ctl.yaw -= PI / 2.0; b.ctl.pitch = 0.0; await wait(0.7); Input.action_press("fire"); await wait(0.1); Input.action_release("fire"); await wait(0.28); await snap("rpg"); await wait(0.5); await snap("boom"); await pad(JOY_BUTTON_TOUCHPAD); await wait(0.3); await snap("map"); await pad(JOY_BUTTON_TOUCHPAD); await pad(JOY_BUTTON_DPAD_UP); await wait(0.3); await snap("inv"); await pad(JOY_BUTTON_DPAD_UP); await pad(JOY_BUTTON_START); await wait(0.5); await snap("pause"); g.resume()
			"padmenu":
				await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_A); await wait(0.8); print("PRINT 1 want fighters: ", g.screen); await pad(JOY_BUTTON_B); await wait(0.5); print("PRINT 2 want main: ", g.screen)
				var e := InputEventJoypadMotion.new(); e.axis = JOY_AXIS_LEFT_Y; for v in [1.0, 0.0, 1.0, 0.0]: e.axis_value = v; Input.parse_input_event(e.duplicate()); await wait(0.1)
				await pad(JOY_BUTTON_A); await wait(0.6); print("PRINT 3 want settings: ", g.screen); await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_DPAD_RIGHT); print("PRINT 4 focus ", get_viewport().gui_get_focus_owner()); await snap("pad_settings"); await pad(JOY_BUTTON_B); await wait(0.5)
				for i in 5: await pad(JOY_BUTTON_DPAD_UP)
				await pad(JOY_BUTTON_A); var n := 0
				while (g.busy or not g.battle or not g.battle.ready_ok) and n < 900: n += 1; await get_tree().process_frame
				print("PRINT 5 want match: ", g.battle != null, " screen '", g.screen, "'"); await pad(JOY_BUTTON_START); await wait(0.3); await pad(JOY_BUTTON_B); await wait(0.4); print("PRINT 6 after circle: ", g.screen, " paused ", get_tree().paused)
			"end":
				await g.play(); var b := g.battle; var p := b.player; b.deploy(p); p.global_position = Vector3(4, 6.2, 56); p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.reset_physics_interpolation(); p.slots[0] = Weapons.make("carbine", 3); p.select(0); await wait(0.8)
				for o in G.fighters.duplicate(): if o != p: b.deploy(o); o.take_hit(999.0, p, o.global_position, Vector3.FORWARD)
				await wait(0.3); await snap("win_a"); await wait(1.5); await snap("win_b"); await wait(3.2); await snap("win_c"); print("PRINT screen ", g.screen, " place ", b.place, " elims ", p.elims); var old := b
				await pad(JOY_BUTTON_A); var n := 0
				while (g.busy or g.battle == old or not g.battle.ready_ok) and n < 900: n += 1; await get_tree().process_frame
				b = g.battle; p = b.player; print("PRINT rematch new ", b != old, " alive ", b.alive, " state ", p.state, " frames ", n); await wait(0.8); await snap("again"); b.deploy(p); p.global_position = Vector3(4, 6.2, 56); p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.reset_physics_interpolation(); await wait(0.6)
				var foe: Fighter = G.fighters.filter(func(o): return o != p)[0]; b.deploy(foe); foe.global_position = Vector3(8, 6.2, 50); foe.velocity = Vector3.ZERO; foe.state = Fighter.GROUND; foe.reset_physics_interpolation(); await wait(0.3); p.take_hit(999.0, foe, p.global_position, Vector3.FORWARD); await wait(0.5); await snap("lose_a"); await wait(3.0); await snap("lose_b"); print("PRINT screen ", g.screen, " place ", b.place)
			"moves":
				await g.play(); var b := g.battle; var p := b.player; b.deploy(p); g.hud.hide_ui = true; b.ready_ok = false; p.ctl = null; for o in G.fighters: if o != p: o.process_mode = Node.PROCESS_MODE_DISABLED
				var cam := Camera3D.new(); cam.fov = 40; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.current = true
				var shot := func(nm: String, off: Vector3): var o := p.get_global_transform_interpolated().origin; cam.global_position = o + off; cam.look_at(o + Vector3(0, 0.9, 0)); cam.current = true; p.rig.visible = true
				var put := func(at: Vector3, yaw: float): p.global_position = at; p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.i_yaw = yaw; p.i_move = Vector3.ZERO; p.i_pitch = 0.0; p.i_sprint = false; p.reset_physics_interpolation()
				var lk: Array = b.world.data.lake; var w := Vector3(lk[0], lk[3] - 0.6, lk[1])
				print("PRINT water at ", w); put.call(w, 0.0); await wait(0.8); p.i_move = Vector3(0, 0, -1); await wait(1.2); print("PRINT swim state ", p.state); shot.call("", Vector3(-3.0, 1.6, -2.0)); await snap("m_swim"); _head(p, lk[3]); p.i_move = Vector3.ZERO; await wait(1.2); shot.call("", Vector3(-2.4, 2.6, -2.4)); await snap("m_tread"); _head(p, lk[3])
				var z: Dictionary = b.world.zips[0]; put.call(z.a, 0.0); p.global_position = z.a - Vector3.UP * 4.6; p.ride_zip(z); await wait(1.0); print("PRINT zip state ", p.state); shot.call("", Vector3(-3.0, 0.6, -3.0)); await snap("m_zip")
				put.call(Vector3(-22, 6.4, 40), 0.0); await wait(0.3)
				var st: Array = G.structures.pieces.values().filter(func(q): return q.kind == "stairs"); var good := 0; print("PRINT stairs ", st.size())
				for i in int(args.get("stairs", "6")):
					var q: Piece = st[i * st.size() / 6]; var fw := -q.global_basis.z; var up := false
					for sgn in [1.0]:
						put.call(q.global_position - fw * 1.9 * sgn + q.global_basis.x * q.get_meta("sx", 0.0) + Vector3.UP * 0.35, atan2(-fw.x, -fw.z)); await wait(0.15); var y0 := p.global_position.y; p.i_move = fw * sgn; await wait(1.1); if i == 0: shot.call("", Vector3(1.2, 1.8, 1.2)); await snap("m_stairs")
						await wait(0.5); print("PRINT stairs climb %.2f" % (p.global_position.y - y0), " at ", q.key)
				put.call(Vector3(4, 6.1, 52), 0.0); p.i_move = Vector3.ZERO; var fo := p.global_position; for pr in b.world.find_children("*", "StaticBody3D", true, false): if pr is Prop and pr.type == "stall": fo = pr.global_position; break
				put.call(fo + Vector3(0, 0.2, 3.4), 0.0); p.i_move = Vector3(0, 0, -1); p.i_sprint = true; await wait(0.32); p.i_jump = true
				for i in 40: await get_tree().physics_frame; if p.state == Fighter.MANTLE: break
				await wait(0.12); print("PRINT mantle state ", p.state); shot.call("", Vector3(-3.0, 1.0, 1.6)); await snap("m_mantle")
			"boom":
				await g.play(); var b := g.battle; var p := b.player; b.deploy(p); p.global_position = Vector3(4, 6.2, 56); p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.reset_physics_interpolation(); await wait(1.0); for i in 3: G.fx.explode(p.global_position + p.flat_dir() * 14.0 + Vector3.UP * 2.0, 7.0, 0.0, null); await wait([0.12, 0.3, 0.6][i]); await snap("ex%d" % (i + 1)); await wait(1.2)
			"overlay":
				await g.play(); var b := g.battle; var p := b.player; b.deploy(p); p.global_position = Vector3(4, 6.2, 56); p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.reset_physics_interpolation(); p.slots = [Weapons.make("carbine", 3), Weapons.make("shotgun", 2), Weapons.make("sniper", 4), Weapons.make("launcher", 1), Weapons.make("medkit", 0, 2)]; p.ammo = {light = 120, shells = 20, heavy = 12, rockets = 4}; p.select(3); await wait(0.6)
				await pad(JOY_BUTTON_TOUCHPAD); await wait(0.3); await snap("map"); await pad(JOY_BUTTON_TOUCHPAD); await pad(JOY_BUTTON_DPAD_UP); await wait(0.3); await snap("inv"); await pad(JOY_BUTTON_DPAD_UP); await pad(JOY_BUTTON_START); await wait(0.5); await snap("pause"); await pad(JOY_BUTTON_START); await wait(0.4)
			"build":
				await g.play(); var b := g.battle; var p := b.player; b.deploy(p); p.global_position = Vector3(4, 6.2, 56); p.velocity = Vector3.ZERO; p.state = Fighter.GROUND; p.reset_physics_interpolation(); p.res = {alloy = 200, fibre = 200, crystal = 60}; for o in G.fighters: if o != p: o.process_mode = Node.PROCESS_MODE_DISABLED
				b.ctl.yaw = 0.0; b.ctl.pitch = -0.1; await wait(0.8); await pad(JOY_BUTTON_B); await wait(0.5); await snap("g_wall"); await trig(1.0); await wait(0.3); await pad(JOY_BUTTON_RIGHT_SHOULDER); await pad(JOY_BUTTON_RIGHT_SHOULDER); await wait(0.3); print("PRINT piece ", p.PIECES[p.piece], " placed ", p.placed); b.ctl.yaw = PI / 2.0; await wait(0.4); await snap("g_ramp"); await trig(1.0); await wait(0.3); await pad(JOY_BUTTON_X); await wait(0.2); await snap("g_turn"); await pad(JOY_BUTTON_LEFT_SHOULDER); b.ctl.pitch = 0.75; await wait(0.4); await snap("g_hold"); p.res = {alloy = 0, fibre = 0, crystal = 0}; await wait(0.3); await snap("g_bad"); print("PRINT placed ", p.placed)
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

## Sends the same events a DualSense sends, so the real input path is tested.
func pad(b: int) -> void:
	for on in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = on; e.pressure = 1.0 if on else 0.0; Input.parse_input_event(e); await wait(0.08)
func trig(v: float) -> void:
	for q in [v, 0.0]:
		var e := InputEventJoypadMotion.new(); e.axis = JOY_AXIS_TRIGGER_RIGHT; e.axis_value = q; Input.parse_input_event(e); await wait(0.1)
func _head(p: Fighter, level: float) -> void:
	var sk: Skeleton3D = p.rig.find_children("*", "Skeleton3D", true, false)[0]; var o := []
	for n in ["Head", "pelvis", "spine_03"]: var i := sk.find_bone(n); if i >= 0: o.append("%s %.2f" % [n, (sk.global_transform * sk.get_bone_global_pose(i)).origin.y - level])
	print("PRINT above water: ", o, " origin %.2f lift %.2f" % [p.global_position.y - level, p.swim_lift])
