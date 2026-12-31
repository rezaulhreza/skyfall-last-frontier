extends Node
## Player options, saved to user://settings.cfg.
signal changed
var grass := 1.0
var scale3d := 0.75
var quality := 1 # 0 performance, 1 balanced, 2 quality
var sens := 1.0
var ads_sens := 0.6
var dead_zone := 0.14
var aim_assist := 1.0
var vibration := true
var invert_y := false
var difficulty := 1
var vol := {Master = 0.9, Music = 0.7, SFX = 1.0, Voice = 1.0}
var hero := "vale"
var cloth := 0
var stats := {matches = 0, wins = 0, elims = 0, xp = 0}
var pad := false          # last device used was a controller
var binds := {}           # action -> [events] overrides
signal device_changed
const ACTIONS := { # action: [controller button or axis, keyboard / mouse]
	fire = ["R2", "LMB"], aim = ["L2", "RMB"], jump = ["CROSS", "Space"], sprint = ["L3", "Shift"], crouch = ["R3", "C"], build = ["CIRCLE", "B"], use = ["SQUARE", "F"], reload = ["", "R"], tool = ["TRIANGLE", "V"],
	prev = ["L1", "Q"], next = ["R1", "E"], inv = ["UP", "Tab"], comm = ["DOWN", "T"], utility = ["LEFT", "Z"], ability = ["RIGHT", "X"], map = ["TOUCHPAD", "M"], pause = ["OPTIONS", "Escape"],
	slot1 = ["", "1"], slot2 = ["", "2"], slot3 = ["", "3"], slot4 = ["", "4"], slot5 = ["", "5"], left = ["", "A"], right = ["", "D"], up = ["", "W"], down = ["", "S"]}
const LABEL := {fire = "Fire / place", aim = "Aim", jump = "Jump, mantle, glide", sprint = "Sprint", crouch = "Crouch / slide", build = "Construction", use = "Interact / reload", reload = "Reload / rotate piece", tool = "Gathering tool", prev = "Previous item", next = "Next item", inv = "Inventory", comm = "Quick message", utility = "Repair pulse", ability = "Gravity boots", map = "Map", pause = "Pause"}
const JOY := {CROSS = 0, CIRCLE = 1, SQUARE = 2, TRIANGLE = 3, CREATE = 4, OPTIONS = 6, L3 = 7, R3 = 8, L1 = 9, R1 = 10, UP = 11, DOWN = 12, LEFT = 13, RIGHT = 14, TOUCHPAD = 20}
const PATH := "user://settings.cfg"
const KEYS := ["grass", "scale3d", "quality", "sens", "ads_sens", "dead_zone", "aim_assist", "vibration", "invert_y", "difficulty", "vol", "hero", "cloth", "stats", "binds"]
func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in KEYS: if c.has_section_key("s", k): set(k, c.get_value("s", k))
	bind_all(); apply()
func _event(k: String) -> InputEvent:
	if k == "": return null
	if k in ["L2", "R2"]: var a := InputEventJoypadMotion.new(); a.axis = JOY_AXIS_TRIGGER_LEFT if k == "L2" else JOY_AXIS_TRIGGER_RIGHT; a.axis_value = 1.0; a.device = -1; return a
	if JOY.has(k): var b := InputEventJoypadButton.new(); b.button_index = JOY[k]; b.device = -1; return b
	if k in ["LMB", "RMB", "MMB"]: var m := InputEventMouseButton.new(); m.button_index = {LMB = 1, RMB = 2, MMB = 3}[k]; m.device = -1; return m
	var e := InputEventKey.new(); e.physical_keycode = OS.find_keycode_from_string(k); e.device = -1; return e
func keys(a: String) -> Array: return binds.get(a, ACTIONS[a])
func bind_menus() -> void: # the engine's menu actions have no controller events of their own
	var m := {ui_accept = ["CROSS"], ui_cancel = ["CIRCLE"], ui_up = ["UP", JOY_AXIS_LEFT_Y, -1.0], ui_down = ["DOWN", JOY_AXIS_LEFT_Y, 1.0], ui_left = ["LEFT", JOY_AXIS_LEFT_X, -1.0], ui_right = ["RIGHT", JOY_AXIS_LEFT_X, 1.0]}
	for a in m:
		for e in InputMap.action_get_events(a): if e is InputEventJoypadButton or e is InputEventJoypadMotion: InputMap.action_erase_event(a, e)
		InputMap.action_add_event(a, _event(m[a][0])); InputMap.action_set_deadzone(a, 0.5)
		if m[a].size() > 1: var s := InputEventJoypadMotion.new(); s.axis = m[a][1]; s.axis_value = m[a][2]; s.device = -1; InputMap.action_add_event(a, s)
func bind_all() -> void:
	bind_menus()
	for a in ACTIONS:
		if InputMap.has_action(a): InputMap.erase_action(a)
		InputMap.add_action(a, 0.35)
		for k in keys(a):
			var e := _event(k)
			if e: InputMap.action_add_event(a, e)
func key_of(e: InputEvent) -> String: # turns a pressed event into a bind name
	if e is InputEventJoypadButton: var k = JOY.find_key(e.button_index); return k if k else ""
	if e is InputEventJoypadMotion and absf(e.axis_value) > 0.6: return "L2" if e.axis == JOY_AXIS_TRIGGER_LEFT else "R2" if e.axis == JOY_AXIS_TRIGGER_RIGHT else ""
	if e is InputEventMouseButton and e.pressed: return {1: "LMB", 2: "RMB", 3: "MMB"}.get(e.button_index, "")
	if e is InputEventKey: return OS.get_keycode_string(e.physical_keycode)
	return ""
func glyph(a: String) -> String: var k: Array = keys(a); return k[0] if pad and k[0] != "" else k[1]
func _input(e: InputEvent) -> void:
	var p := pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.45): p = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 6.0): p = false
	if p != pad: pad = p; device_changed.emit()
func rumble(weak: float, strong: float, t: float) -> void:
	if vibration and pad: for d in Input.get_connected_joypads(): Input.start_joy_vibration(d, weak, strong, t)
func save() -> void:
	var c := ConfigFile.new()
	for k in KEYS: c.set_value("s", k, get(k))
	c.save(PATH)
func apply() -> void:
	var v := get_viewport()
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if RenderingServer.get_current_rendering_driver_name() == "metal" and scale3d < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = scale3d; v.msaa_3d = Viewport.MSAA_DISABLED; v.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if quality > 0 else Viewport.SCREEN_SPACE_AA_FXAA
	v.mesh_lod_threshold = [3.0, 1.6, 1.0][quality]
	RenderingServer.directional_shadow_atlas_set_size([1536, 2048, 4096][quality], true)
	for b in vol: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), linear_to_db(maxf(vol[b], 0.0001)))
	if G.world and is_instance_valid(G.world) and G.world.sun:
		G.world.sun.directional_shadow_max_distance = [80.0, 120.0, 170.0][quality]; G.world.env.ssao_enabled = quality == 2
	changed.emit()
