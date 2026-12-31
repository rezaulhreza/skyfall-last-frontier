class_name Game
extends Node
## Boot, menus, match lifecycle and pause.
var battle: Battle
var hud: HUD
var ui := CanvasLayer.new()
var root := Control.new()
var stage: Node3D
var hero_rig: FighterRig
var cam: Camera3D
var world: World
var screen := ""
var busy := false
var t := 0.0
var cover: ColorRect
var rebind := ""
var rebind_pad := true
var opts := {}
var cam_goal := Transform3D()
var paused_by_menu := false
func _ready() -> void:
	UI.init(); process_mode = Node.PROCESS_MODE_ALWAYS; ui.layer = 20; add_child(ui); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.theme = UI.theme; root.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(root)
	var cl := CanvasLayer.new(); cl.layer = 30; add_child(cl); cover = ColorRect.new(); cover.color = UI.INK; cover.set_anchors_preset(Control.PRESET_FULL_RECT); cover.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(cover); var l := UI.label("Skyfall", 64, UI.display); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER); l.grow_horizontal = Control.GROW_DIRECTION_BOTH; l.grow_vertical = Control.GROW_DIRECTION_BOTH; cover.add_child(l)
	Icons.build(self); Settings.device_changed.connect(func(): if screen != "": _foot()); await get_tree().process_frame; await get_tree().process_frame
	if opts.has("play"): await play()
	else: await menu()
func _fade(on: bool) -> void: var tw := create_tween(); tw.tween_property(cover, "modulate:a", 1.0 if on else 0.0, 0.28); await tw.finished; cover.visible = on or cover.modulate.a > 0.01
func _clear() -> void:
	for c in root.get_children(): c.queue_free()
	screen = ""
func _teardown() -> void:
	for n in [battle, hud, stage]: if is_instance_valid(n): n.queue_free()
	battle = null; hud = null; stage = null; world = null; G.battle = null; G.hud = null; G.player = null; G.fighters.clear(); get_tree().paused = false; Engine.time_scale = 1.0; await get_tree().process_frame; await get_tree().process_frame; G.world = null
# ---- match
func play() -> void:
	if busy: return
	busy = true; cover.visible = true; await _fade(true); _clear(); await _teardown(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; battle = Battle.new(); battle.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(battle); await battle.start(opts)
	hud = HUD.new(); add_child(hud); hud.setup(battle); hud.bind(battle.player); battle.finished.connect(_results); Music.play("drop"); await get_tree().process_frame; busy = false; await _fade(false); Sfx.ui("vo_start", 0.0, 1.0, "Voice")
func _process(dt: float) -> void:
	t += dt
	if battle and battle.ready_ok and not busy:
		Music.intensity(_heat()); if screen == "" and Input.is_action_just_pressed("pause"): pause_menu()
		elif screen == "pause" and (Input.is_action_just_pressed("pause") or Input.is_action_just_released("ui_cancel")): resume()
	if stage and cam: var k := 1.0 - exp(-4.0 * dt); cam.global_transform = cam.global_transform.interpolate_with(cam_goal * Transform3D(Basis.from_euler(Vector3(sin(t * 0.31) * 0.006, sin(t * 0.23) * 0.012, 0)), Vector3(sin(t * 0.27) * 0.05, sin(t * 0.4) * 0.03, 0)), k)
	if screen in ["settings", "fighters", "controls"] and Input.is_action_just_pressed("ui_cancel") and rebind == "": _back()
func _heat() -> String:
	if battle.phase == Battle.OVER: return "calm"
	var p := battle.player; if not p.alive(): return "calm"
	if battle.order.size() <= 6 or battle.alive <= 2: return "final"
	if p.clock - p.last_hit_t < 8.0 or p.fire_t > -5.0 and p.gun(): return "combat"
	return "calm"
func pause_menu() -> void:
	hud.hide_ui = true; screen = "pause"; get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; paused_by_menu = true; var p := _side("Paused", 420); var first := UI.button("Resume", resume); p.add_child(first); p.add_child(UI.button("Settings", settings)); p.add_child(UI.button("Controls", controls)); p.add_child(UI.button("Leave match", func(): menu())); first.grab_focus.call_deferred(); _foot()
func resume() -> void: hud.hide_ui = false; _clear(); get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _results(win: bool, place: int) -> void:
	hud.hide_ui = true; Music.play("victory" if win else "menu"); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _clear(); screen = "results"; var p := battle.player; var v := _side("Champion of Skyfall" if win else "Finished %s of 8" % _nth(place), 640, 46 if win else 38)
	v.add_child(UI.label("You outlasted all seven rivals." if win else "Survived %d min %02d s" % [int(p.alive_time) / 60, int(p.alive_time) % 60], 24, null, UI.GOLD if win else UI.DIM)); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 34)
	for q in [["Eliminations", str(p.elims)], ["Damage", str(int(p.damage_done))], ["Built", str(p.placed)], ["Level", str(Cosmetics.level())]]: var bx := VBoxContainer.new(); bx.add_child(UI.label(q[1], 44, UI.display)); bx.add_child(UI.label(q[0], 20, null, UI.DIM)); g.add_child(bx)
	v.add_child(g); var bar := ProgressBar.new(); bar.min_value = 0; bar.max_value = 400; bar.value = 0; bar.show_percentage = false; bar.custom_minimum_size = Vector2(0, 12); bar.add_theme_stylebox_override("background", UI.box(Color(1, 1, 1, 0.15), 6, 0)); bar.add_theme_stylebox_override("fill", UI.box(UI.TEAL, 6, 0)); v.add_child(bar); create_tween().tween_property(bar, "value", fmod(Settings.stats.xp, 400), 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var first := UI.button("Rematch", play, 28); v.add_child(first); v.add_child(UI.button("Main menu", menu)); first.grab_focus.call_deferred(); _foot()
func _nth(n: int) -> String: return str(n) + ({1: "st", 2: "nd", 3: "rd"}.get(n, "th") as String)
# ---- menus
func _side(title: String, w: int, size := 38) -> VBoxContainer:
	var pc := PanelContainer.new(); pc.custom_minimum_size.x = w; pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT); pc.position.x = 90; pc.offset_left = 90; pc.offset_right = 90 + w; pc.grow_vertical = Control.GROW_DIRECTION_BOTH; pc.add_theme_stylebox_override("panel", UI.box(Color(UI.INK, 0.78), 20, 36)); root.add_child(pc); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 13); pc.add_child(v); v.add_child(UI.label(title, size, UI.display)); pc.modulate.a = 0.0; pc.create_tween().tween_property(pc, "modulate:a", 1.0, 0.2); return v
func _foot() -> void:
	var o := root.get_node_or_null("foot"); if o: o.name = "old"; o.queue_free()
	var f := Control.new(); f.name = "foot"; f.set_anchors_preset(Control.PRESET_FULL_RECT); f.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(f); var pad := Settings.pad
	f.draw.connect(func():
		var y := f.size.y - 48; var x := 108.0; x += UI.glyph(f, Vector2(x, y), "CROSS" if pad else "Enter", 15); UI.text(f, Vector2(x + 2, y + 8), "Select", 21, UI.CREAM); x += 100
		if screen in ["settings", "fighters", "controls"]: x += UI.glyph(f, Vector2(x, y), "CIRCLE" if pad else "Escape", 15); UI.text(f, Vector2(x + 2, y + 8), "Back", 21, UI.CREAM))
func _stage() -> void: # the live island is the menu background
	stage = Node3D.new(); add_child(stage); var fx := FX.new(); stage.add_child(fx); world = World.new(); stage.add_child(world); await get_tree().physics_frame; world.build(); Settings.apply(); cam = Camera3D.new(); cam.far = 5000; cam.fov = 42; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; stage.add_child(cam); cam.current = true; _spawn_hero()
const SPOT := Vector3(4.0, 6.0, 55.5)
func _spawn_hero() -> void:
	if is_instance_valid(hero_rig): hero_rig.queue_free()
	hero_rig = FighterRig.new(); stage.add_child(hero_rig); hero_rig.setup(Settings.hero, Cosmetics.cloth(Settings.hero, Settings.cloth)); hero_rig.global_position = Vector3(SPOT.x, world.ground(SPOT.x, SPOT.z), SPOT.z); hero_rig.rotation.y = 0.12; hero_rig.play_lower("idle"); hero_rig.set_weapon("carbine", G.GRADE_COL[4]); hero_rig.mod.hold = "carbine"; hero_rig.mod.aim_w = 0.0; hero_rig.reset_physics_interpolation()
func _view(mode: String) -> void:
	var h := hero_rig.global_position; cam_goal = Transform3D(Basis.IDENTITY, h + Vector3(-1.15, 1.45, -5.0)).looking_at(h + Vector3(0.95, 1.22, 0)) if mode == "menu" else Transform3D(Basis.IDENTITY, h + Vector3(0.2, 1.25, -4.1)).looking_at(h + Vector3(0.75, 0.98, 0))
	if t < 1.0 or cam.global_position.length() < 1.0: cam.global_transform = cam_goal
func menu() -> void:
	if busy: return
	busy = true; cover.visible = true; if cover.modulate.a < 0.9: await _fade(true)
	_clear(); if not stage: await _teardown(); await _stage(); _view("menu"); cam.global_transform = cam_goal
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; Music.play("menu"); busy = false; _main(); await get_tree().process_frame; _fade(false)
func _main() -> void:
	_clear(); screen = "main"; _view("menu"); var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT); v.offset_left = 96; v.grow_vertical = Control.GROW_DIRECTION_BOTH; v.add_theme_constant_override("separation", 12); root.add_child(v); var ti := UI.label("Skyfall", 104, UI.display); ti.add_theme_constant_override("outline_size", 18); ti.add_theme_color_override("font_outline_color", Color(UI.INK, 0.55)); v.add_child(ti); var su := UI.label("Last Frontier", 40, UI.display, UI.GOLD); su.add_theme_constant_override("outline_size", 12); su.add_theme_color_override("font_outline_color", Color(UI.INK, 0.55)); v.add_child(su); var sp := Control.new(); sp.custom_minimum_size.y = 34; v.add_child(sp)
	var first := UI.button("Play", play, 34, 360); first.add_theme_stylebox_override("normal", UI.box(UI.CORAL, 12, 20)); first.add_theme_stylebox_override("hover", UI.box(UI.CORAL.lightened(0.1), 12, 20)); first.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), 12, 20, Color.WHITE, 4)); v.add_child(first); v.add_child(UI.button("Fighters", fighters, 26, 360)); v.add_child(UI.button("Settings", settings, 26, 360)); v.add_child(UI.button("Controls", controls, 26, 360)); v.add_child(UI.button("Quit", func(): get_tree().quit(), 26, 360))
	var s := Settings.stats; var st := UI.label("%s, level %d. %d %s from %d %s." % [FighterRig.HEROES[Settings.hero].name, Cosmetics.level(), s.wins, "win" if s.wins == 1 else "wins", s.matches, "match" if s.matches == 1 else "matches"], 21, null, UI.CREAM); st.add_theme_constant_override("outline_size", 8); st.add_theme_color_override("font_outline_color", Color(UI.INK, 0.5)); v.add_child(st); first.grab_focus.call_deferred(); _foot()
const BIO := {vale = "Cloud-harbour courier. Knows every roofline in Sunspire.", kestra = "Canyon racer turned prize fighter. Never brakes.", orso = "Rig foreman from Rustwater. Builds first, shoots second.", mira = "Observatory navigator. Reads the storms before they break."}
func fighters() -> void:
	_clear(); screen = "fighters"; _view("hero"); var v := _side("Fighters", 480); var h: String = Settings.hero; v.add_child(UI.label(FighterRig.HEROES[h].name, 34, UI.display, UI.GOLD)); var bi := UI.label(BIO[h], 21, null, UI.DIM); bi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bi.custom_minimum_size = Vector2(400, 56); v.add_child(bi); var g := GridContainer.new(); g.columns = 2; v.add_child(g); var foc: Control
	for id in FighterRig.HEROES:
		var b := UI.button(FighterRig.HEROES[id].name, func(): Settings.hero = id; Settings.cloth = 0; Settings.save(); _spawn_hero(); hero_rig.play_lower("salute"); fighters(), 25, 198); if id == h: b.add_theme_stylebox_override("normal", UI.box(Color(0.20, 0.30, 0.46, 0.95), 10, 14)); foc = b
		g.add_child(b)
	v.add_child(UI.label("Outfit", 22, null, UI.DIM)); var o := GridContainer.new(); o.columns = 4; v.add_child(o)
	for i in 4:
		var q: Array = Cosmetics.CLOTH[h][i]; var ok := Cosmetics.unlocked(h, i); var b := UI.button("" if ok else "Lv %d" % q[2], func(): Settings.cloth = i; Settings.save(); _spawn_hero(); fighters(), 20, 95); b.alignment = HORIZONTAL_ALIGNMENT_CENTER; b.custom_minimum_size.y = 58; b.disabled = not ok; for st in ["normal", "hover", "disabled"]: b.add_theme_stylebox_override(st, UI.box(q[1] if ok else Color(q[1], 0.35), 10, 8, Color.WHITE if i == Settings.cloth else Color.TRANSPARENT, 3))
		o.add_child(b)
	v.add_child(UI.label(Cosmetics.CLOTH[h][Settings.cloth][0], 21)); v.add_child(UI.button("Done", _back)); if foc: foc.grab_focus.call_deferred()
	_foot()
func _back() -> void:
	Settings.save(); if battle: _clear(); pause_menu()
	else: _main()
func _row(v: Control, name_: String, ctl: Control) -> void: var h := HBoxContainer.new(); var l := UI.label(name_, 22); l.custom_minimum_size.x = 250; h.add_child(l); ctl.custom_minimum_size = Vector2(300, 38); ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(ctl); v.add_child(h)
func _slider(v: Control, n: String, key: String, lo: float, hi: float, step: float, dict := "") -> HSlider:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = Settings.vol[key] if dict != "" else Settings.get(key); s.value_changed.connect(_slid.bind(key, dict)); _row(v, n, s); return s
func _slid(x: float, key: String, dict: String) -> void:
	if dict != "": Settings.vol[key] = x
	else: Settings.set(key, x)
	Settings.apply()
func _choice(v: Control, n: String, key: String, names: Array) -> Button:
	var b := UI.button(names[int(Settings.get(key))], func(): pass, 21); b.pressed.connect(func(): var i := (int(Settings.get(key)) + 1) % names.size(); Settings.set(key, bool(i) if Settings.get(key) is bool else i); b.text = names[i]; Settings.apply()); _row(v, n, b); return b
func settings() -> void:
	_clear(); screen = "settings"; var side := _side("Settings", 1130); var v := GridContainer.new(); v.columns = 2; v.add_theme_constant_override("h_separation", 36); v.add_theme_constant_override("v_separation", 12); side.add_child(v); var f := _choice(v, "Graphics", "quality", ["Performance", "Balanced", "Quality"]); _slider(v, "Render resolution", "scale3d", 0.5, 1.0, 0.05); _slider(v, "Grass", "grass", 0.0, 1.0, 0.25); _choice(v, "Rival skill", "difficulty", ["Relaxed", "Standard", "Fierce"]); _slider(v, "Camera speed", "sens", 0.3, 2.5, 0.05); _slider(v, "Aiming speed", "ads_sens", 0.2, 1.5, 0.05); _slider(v, "Stick dead zone", "dead_zone", 0.04, 0.35, 0.01); _slider(v, "Aim assist", "aim_assist", 0.0, 1.0, 0.1); _choice(v, "Vibration", "vibration", ["Off", "On"]); _choice(v, "Invert vertical look", "invert_y", ["Off", "On"])
	for k in ["Master", "Music", "SFX", "Voice"]: _slider(v, {Master = "Volume", Music = "Music", SFX = "Effects", Voice = "Announcer"}[k], k, 0.0, 1.0, 0.05, "vol")
	var fs := UI.button("Full screen", func(): var w := get_window(); w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN, 21); side.add_child(fs); side.add_child(UI.button("Done", _back)); f.grab_focus.call_deferred(); _foot()
func controls() -> void:
	_clear(); screen = "controls"; rebind = ""; var v := _side("Controls", 760); v.add_child(UI.label("Choose a row, then press the new button or key.", 21, null, UI.DIM)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 14); v.add_child(g); var first: Button = null
	for a in Settings.LABEL:
		var b := UI.button("", func(): pass, 20, 335); b.set_meta("a", a); b.pressed.connect(func(): await get_tree().process_frame; rebind = a; b.queue_redraw())
		b.draw.connect(_bind_row.bind(b, a)); g.add_child(b); if not first: first = b
	v.add_child(UI.button("Restore defaults", func(): Settings.binds = {}; Settings.bind_all(); Settings.save(); controls())); v.add_child(UI.button("Done", _back)); first.grab_focus.call_deferred(); _foot()
func _bind_row(b: Button, a: String) -> void:
	UI.text(b, Vector2(14, 28), Settings.LABEL[a] if rebind != a else "Press a button", 19, UI.CREAM if rebind != a else UI.GOLD, null, 0, false); var k := Settings.keys(a); var x := b.size.x - 28.0
	if k[1] != "": x -= UI.glyph(b, Vector2(x - (10 if k[1].length() > 2 else 0), 21), k[1], 12) + 14
	if k[0] != "": UI.glyph(b, Vector2(x - 6, 21), k[0], 12)
func _input(e: InputEvent) -> void:
	if rebind == "" or not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton or e is InputEventJoypadMotion) or not e.is_pressed() and not e is InputEventJoypadMotion: return
	var k := Settings.key_of(e); if k == "": return
	get_viewport().set_input_as_handled(); var i := 0 if Settings.JOY.has(k) or k in ["L2", "R2"] else 1; var cur: Array = Settings.keys(rebind).duplicate()
	for a in Settings.ACTIONS: var o: Array = Settings.keys(a).duplicate(); if a != rebind and o[i] == k: o[i] = cur[i]; Settings.binds[a] = o
	cur[i] = k; Settings.binds[rebind] = cur; rebind = ""; Settings.bind_all(); Settings.save(); for b in root.find_children("*", "Button", true, false): b.queue_redraw()
