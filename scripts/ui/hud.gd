class_name HUD
extends CanvasLayer
## In-match interface, drawn in one canvas item.
var b: Battle
var c := Control.new()
var feed: Array = []
var notes: Array = []
var ban := {t = -9.0}
var hits: Array = []
var dirs: Array = []
var hit_t := 0.0
var hit_head := false
var clock := 0.0
var map_tex: Texture2D
var over_img: Image
var over_tex: ImageTexture
var map_open := false
var inv_open := false
var inv_i := 0
var ping := {}
var dirty := true
var hide_ui := false
var disp := Vector2(100, 50)
var gains := {}
func setup(battle: Battle) -> void:
	b = battle; layer = 5; c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.theme = UI.theme; add_child(c); c.draw.connect(_draw); map_tex = load("res://assets/tex/map.png"); over_img = Image.create(204, 204, false, Image.FORMAT_RGBA8); over_tex = ImageTexture.create_from_image(over_img)
	b.feed.connect(func(t, col): feed.push_front({t = clock, s = t, c = col}); feed.resize(mini(feed.size(), 5)))
	b.banner.connect(func(t, s): ban = {t = clock, a = t, s = s}); b.phase_changed.connect(func(): dirty = true); G.hud = self
func bind(p: Fighter) -> void:
	p.dealt.connect(func(a, _to, head, pos, sh): hit_t = 0.22; hit_head = head; Sfx.ui("hit_head" if head else "hitmark", -7.0); hits.append({t = clock, p = pos + Vector3.UP * 0.4, n = a, h = head, s = sh, o = Vector2(randf_range(-18, 18), 0)}))
	p.hurt.connect(func(_a, by, _h): if by: dirs.append({t = clock, f = by}))
	p.note.connect(func(s):
		if s.begins_with("res:"): var q: PackedStringArray = s.split(":"); gains[q[1]] = {n = int(q[2]) + (gains[q[1]].n if gains.has(q[1]) and clock - gains[q[1]].t < 1.2 else 0), t = clock}
		else: notes.append({t = clock, s = s.trim_prefix("got:")}))
func _process(dt: float) -> void:
	clock += dt; hit_t -= dt; hits = hits.filter(func(h): return clock - h.t < 0.8); dirs = dirs.filter(func(h): return clock - h.t < 1.4); notes = notes.filter(func(h): return clock - h.t < 1.8); feed = feed.filter(func(h): return clock - h.t < 7.0); if dirty: dirty = false; _overlay()
	if b.player and is_instance_valid(b.player): disp = disp.lerp(Vector2(b.player.hp, b.player.shield), 1.0 - exp(-10.0 * dt)); if b.ctl.enabled: _keys()
	c.visible = not hide_ui; c.queue_redraw()
func _keys() -> void:
	if Input.is_action_just_pressed("map"): map_open = not map_open; Sfx.ui("click", -8.0)
	if Input.is_action_just_pressed("inv"): inv_open = not inv_open; inv_i = b.player.slot; Sfx.ui("click", -8.0)
	if Input.is_action_just_pressed("comm"): ping = {p = b.player.aim_point, t = clock}; Sfx.ui("ping", -4.0)
	if inv_open:
		if Input.is_action_just_pressed("ui_right"): inv_i = (inv_i + 1) % 5
		if Input.is_action_just_pressed("ui_left"): inv_i = (inv_i + 4) % 5
		if Input.is_action_just_pressed("ui_accept"): b.player.select(inv_i); inv_open = false
		if Input.is_action_just_pressed("use"): b.player.drop_slot(inv_i)
func _overlay() -> void:
	var w := b.world; if not w: return
	var col := {}; for s in w.shards.values(): col[s.id] = Color(1.0, 0.30, 0.12, 0.62) if s.state == Shard.WARN else Color(1.0, 0.55, 0.15, 0.36) if s in b.doomed else Color(0, 0, 0, 0)
	var gone := Color(0.36, 0.42, 0.62, 0.96)
	for i in w.sid.size(): var s := w.sid[i]; over_img.set_pixel(i % 204, i / 204, Color(0, 0, 0, 0) if s < 0 else col.get(s, gone))
	over_tex.update(over_img)
func _uv(p: Vector3) -> Vector2: return Vector2((p.x + 204.0) / 408.0, (p.z + 204.0) / 408.0)
func _arrow(p: Vector2, yaw: float, r: float, col: Color) -> void: var f := Vector2(-sin(yaw), -cos(yaw)); var s := f.orthogonal(); c.draw_colored_polygon(PackedVector2Array([p + f * r, p - f * r * 0.7 + s * r * 0.7, p - f * r * 0.3, p - f * r * 0.7 - s * r * 0.7]), col)
func _draw() -> void:
	if not b or not b.ready_ok or not is_instance_valid(b.player): return
	var p: Fighter = b.player; var vs := c.size; var cam := b.ctl.cam
	if map_open: _map(vs, p); return
	if p.state != Fighter.RIDE and p.alive() and b.ctl.enabled: _cross(vs, p); _vitals(vs, p); _bar(vs, p); _prompt(vs, p)
	elif p.state == Fighter.RIDE: UI.text(c, Vector2(vs.x * 0.5, vs.y - 118), "Pick your landing spot", 26, UI.CREAM, null, 1); _hint(Vector2(vs.x * 0.5, vs.y - 78), "jump", "Jump", 1)
	_mini(vs, p); _feed(vs)
	for h in hits: # damage numbers
		if cam.is_position_behind(h.p): continue
		var k: float = (clock - h.t) / 0.8; var q: Vector2 = cam.unproject_position(h.p) + h.o + Vector2(24, -46.0 * k); UI.text(c, q, str(roundi(h.n)), 34 if h.h else 27, Color(UI.GOLD if h.h else Color(0.55, 0.85, 1.0) if h.s else Color.WHITE, 1.0 - k * k), UI.display)
	for d in dirs: # where the hit came from
		if not is_instance_valid(d.f): continue
		var v: Vector3 = d.f.global_position - p.global_position; var a := atan2(-v.x, -v.z) - b.ctl.yaw; var ang := -PI / 2.0 - a; var al = 1.0 - (clock - d.t) / 1.4; c.draw_arc(vs * 0.5, 150, ang - 0.28, ang + 0.28, 16, Color(UI.CORAL, al * 0.9), 9.0 * al + 2.0, true)
	if ping and clock - ping.t < 14.0 and not cam.is_position_behind(ping.p): var q := cam.unproject_position(ping.p); c.draw_circle(q, 6, UI.GOLD); c.draw_arc(q, 12 + fmod(clock, 1.0) * 10.0, 0, TAU, 24, Color(UI.GOLD, 1.0 - fmod(clock, 1.0)), 2.0, true); UI.text(c, q + Vector2(0, -20), "%d m" % int(ping.p.distance_to(p.global_position)), 18, UI.GOLD, null, 1)
	var bt: float = clock - ban.t
	if bt < 4.2 and ban.has("a"): var al := clampf(minf(bt * 4.0, (4.2 - bt) * 2.5), 0, 1); var y := 142.0 - (1.0 - minf(bt * 4.0, 1.0)) * 18.0; UI.text(c, Vector2(vs.x * 0.5, y), ban.a, 38, Color(UI.CREAM, al), UI.display, 1); UI.text(c, Vector2(vs.x * 0.5, y + 34), ban.s, 23, Color(UI.GOLD, al), null, 1)
	if p.alive() and p.hp < 35.0: for i in 5: c.draw_rect(Rect2(Vector2.ONE * i * 7.0, vs - Vector2.ONE * i * 14.0), Color(1.0, 0.16, 0.10, (0.16 + 0.08 * sin(clock * 5.0)) * (1.0 - i * 0.18)), false, 7.0)
	if b.ctl.spectate and is_instance_valid(b.ctl.spectate): UI.text(c, Vector2(vs.x * 0.5, vs.y - 60), "Watching " + b.ctl.spectate.display, 22, UI.DIM, null, 1)
func _hint(p: Vector2, a: String, t: String, al := 0) -> void:
	var w := UI.theme.default_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x; var x := p.x - (w + 44.0) * 0.5 * al; UI.glyph(c, Vector2(x + 16, p.y), Settings.glyph(a), 15); UI.text(c, Vector2(x + 42 + (14 if Settings.glyph(a).length() > 3 and not Settings.glyph(a) in ["CROSS", "CIRCLE", "SQUARE", "TRIANGLE"] else 0), p.y + 8), t, 22)
func _cross(vs: Vector2, p: Fighter) -> void:
	var m := vs * 0.5; var col := Color(1, 1, 1, 0.92); if b.ctl.assist: col = Color(1.0, 0.45, 0.35)
	if p.state in [Fighter.GLIDE, Fighter.SKYFALL, Fighter.SWIM, Fighter.ZIP, Fighter.MANTLE]: return
	if p.gun():
		var id: String = p.cur().id
		if id == "sniper" and p.i_aim and p.rig.mod.aim_w > 0.85: # scope
			var r := vs.y * 0.44; c.draw_arc(m, r + 1200.0, 0, TAU, 96, Color(0.01, 0.015, 0.03, 1.0), 2400.0); c.draw_arc(m, r, 0, TAU, 96, Color(0.02, 0.03, 0.05), 10.0, true); c.draw_line(m - Vector2(r, 0), m - Vector2(26, 0), Color(0, 0, 0, 0.85), 2.0); c.draw_line(m + Vector2(26, 0), m + Vector2(r, 0), Color(0, 0, 0, 0.85), 2.0); c.draw_line(m + Vector2(0, 26), m + Vector2(0, r), Color(0, 0, 0, 0.85), 2.0); c.draw_circle(m, 2.5, UI.CORAL)
			for i in range(1, 5): c.draw_line(m + Vector2(-9, i * 38), m + Vector2(9, i * 38), Color(0, 0, 0, 0.8), 2.0)
			UI.text(c, m + Vector2(r * 0.55, r * 0.55), "%d m" % int(b.ctl.target_dist), 20, UI.CREAM)
		else:
			var g := clampf(tan(deg_to_rad(p.spread())) / tan(deg_to_rad(b.ctl.fov * 0.5)) * vs.y * 0.5, 5.0, 160.0)
			if id == "shotgun": c.draw_arc(m, g, 0, TAU, 48, Color(INK_(), 0.5), 5.0, true); c.draw_arc(m, g, 0, TAU, 48, col, 2.4, true)
			elif id == "launcher": for i in 3: var a := -PI / 2.0 + i * TAU / 3.0; var o := Vector2(cos(a), sin(a)); c.draw_line(m + o * (g + 6), m + o * (g + 20), Color(INK_(), 0.5), 5.0, true); c.draw_line(m + o * (g + 6), m + o * (g + 20), col, 2.6, true)
			else: for o in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: c.draw_line(m + o * g, m + o * (g + 12), Color(INK_(), 0.5), 5.0); c.draw_line(m + o * g, m + o * (g + 12), col, 2.6)
			c.draw_circle(m, 2.2, col)
	else: c.draw_circle(m, 4.0, Color(INK_(), 0.5)); c.draw_circle(m, 2.6, col)
	if hit_t > 0.0: var k := hit_t / 0.22; var r2 := 10.0 + 9.0 * (1.0 - k); for o in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: c.draw_line(m + o * r2, m + o * (r2 + 9), Color(UI.GOLD if hit_head else Color.WHITE, k), 3.4, true)
	var pr := 0.0; var lab := ""
	if p.reload_t > 0.0 and p.gun(): pr = 1.0 - p.reload_t / p.def().reload; lab = "Reloading"
	elif p.use_t > 0.0: pr = 1.0 - p.use_t / Weapons.DEF[p.slots[p.use_slot].id].time; lab = "Using " + Weapons.label(p.slots[p.use_slot])
	if lab != "": c.draw_arc(m, 34, 0, TAU, 40, Color(INK_(), 0.55), 6.0, true); c.draw_arc(m, 34, -PI / 2.0, -PI / 2.0 + TAU * pr, 40, UI.TEAL, 5.0, true); UI.text(c, m + Vector2(0, 66), lab, 20, UI.CREAM, null, 1)
	elif p.gun() and p.cur().mag == 0 and p.ammo[p.def().ammo] == 0: UI.text(c, m + Vector2(0, 66), "No ammo", 22, UI.CORAL, null, 1)
func INK_() -> Color: return UI.INK
func _panel(r: Rect2, a := 0.58, rad := 12, border := Color.TRANSPARENT, bw := 0) -> void: c.draw_style_box(UI.box(Color(UI.INK, a), rad, 0, border, bw), r)
func _vitals(vs: Vector2, p: Fighter) -> void:
	var o := Vector2(36, vs.y - 116); var w := 340.0
	for i in 2:
		var y := o.y + i * 38.0; var v: float = [disp.y, disp.x][i]; var col: Color = [Color(0.30, 0.70, 1.0), Color(0.42, 0.86, 0.42) if p.hp > 35 else UI.CORAL][i]; _panel(Rect2(o.x, y, w, 30), 0.66, 8)
		if v > 1.0: c.draw_style_box(UI.box(col, 6, 0), Rect2(o.x + 3, y + 3, (w - 6) * v / 100.0, 24))
		UI.text(c, Vector2(o.x + w + 14, y + 24), str(ceili([p.shield, p.hp][i])), 26, Color.WHITE, UI.bold)
	var x := o.x
	for r in G.RES:
		_panel(Rect2(x, o.y - 48, 106, 36), 0.58, 9); _res_icon(Vector2(x + 21, o.y - 30), r, 10.0); UI.text(c, Vector2(x + 42, o.y - 22), str(p.res[r]), 23, Color.WHITE, UI.bold)
		if gains.has(r) and clock - gains[r].t < 1.2: UI.text(c, Vector2(x + 42, o.y - 54 - (clock - gains[r].t) * 14.0), "+%d" % gains[r].n, 21, Color(G.RES_COL[r], 1.2 - (clock - gains[r].t)))
		x += 116
func _res_icon(q: Vector2, r: String, s: float) -> void:
	var col: Color = G.RES_COL[r]
	match r:
		"alloy": c.draw_colored_polygon(PackedVector2Array([q + Vector2(-s, s * 0.6), q + Vector2(-s * 0.6, -s * 0.6), q + Vector2(s * 0.6, -s * 0.6), q + Vector2(s, s * 0.6)]), col)
		"fibre": c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -s), q + Vector2(s * 0.75, 0), q + Vector2(0, s), q + Vector2(-s * 0.75, 0)]), col); c.draw_line(q + Vector2(0, -s * 0.6), q + Vector2(0, s), UI.INK, 1.6)
		"crystal": c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -s), q + Vector2(s * 0.6, -s * 0.3), q + Vector2(s * 0.4, s), q + Vector2(-s * 0.4, s), q + Vector2(-s * 0.6, -s * 0.3)]), col)
func _slot(r: Rect2, id: String, on: bool, grade: Color, txt: String) -> void:
	c.draw_style_box(UI.box(Color(UI.INK.lerp(grade, 0.30 if id != "" else 0.0), 0.86 if on else 0.60), 11, 0, Color.WHITE if on else Color(grade, 0.75 if id != "" else 0.12), 3 if on else 2), r)
	if id != "" and Icons.tex.has(id): var s := Vector2(r.size.x - 8, (r.size.x - 8) * 144.0 / 224.0); c.draw_texture_rect(Icons.tex[id], Rect2(r.position + Vector2(4, (r.size.y - s.y) * 0.5 - 4), s), false)
	if txt != "": UI.text(c, r.position + Vector2(r.size.x - 8, r.size.y - 8), txt, 19, Color.WHITE, UI.bold, 2)
func _bar(vs: Vector2, p: Fighter) -> void:
	var s := Vector2(88, 80); var n := 5; var x0 := vs.x - 36 - (s.x + 8) * n; var y := vs.y - 78 - 36
	if p.building:
		var names := ["Wall", "Platform", "Ramp", "Lift"]; var ic := ["b_wall", "b_floor", "b_ramp", "jump_pad"]; x0 = vs.x - 36 - (s.x + 18) * 4
		for i in 4: var r := Rect2(x0 + i * (s.x + 18), y - (6 if i == p.piece else 0), s.x + 10, s.y); var k: Array = Fighter.COST[Fighter.PIECES[i]]; var ok: bool = p.res[k[0]] >= k[1]; _slot(r, ic[i], i == p.piece, UI.TEAL if ok else UI.CORAL, ""); _res_icon(r.position + Vector2(r.size.x - 40, r.size.y - 14), k[0], 7.0); UI.text(c, r.position + Vector2(r.size.x - 8, r.size.y - 7), str(k[1]), 18, Color.WHITE if ok else UI.CORAL, UI.bold, 2); UI.text(c, r.position + Vector2(r.size.x * 0.5, -10), names[i], 18, UI.CREAM if i == p.piece else UI.DIM, null, 1)
		_hint(Vector2(x0, y - 58), "fire", "Place"); _hint(Vector2(x0 + 112, y - 58), "use" if Settings.pad else "reload", "Rotate"); _hint(Vector2(x0 + 236, y - 58), "build", "Exit")
	else:
		for i in n: var it: Dictionary = p.slots[i]; var on := i == p.slot and not p.tool_on; _slot(Rect2(x0 + i * (s.x + 8), y - (6 if on else 0), s.x, s.y), it.get("id", ""), on, G.GRADE_COL[it.grade] if Weapons.is_gun(it) else Color(0.75, 0.85, 0.95), "" if it.is_empty() else str(it.mag) if Weapons.is_gun(it) else "x%d" % it.n)
		_slot(Rect2(x0 - s.x - 20, y - (6 if p.tool_on else 0), s.x, s.y), "pickaxe", p.tool_on, Color(0.75, 0.85, 0.95), "")
		var it := p.cur()
		if Weapons.is_gun(it): var a := "%d" % it.mag; UI.text(c, Vector2(vs.x - 104, y - 26), a, 46, Color.WHITE if it.mag > p.def().mag * 0.25 else UI.CORAL, UI.display, 2); UI.text(c, Vector2(vs.x - 38, y - 28), str(p.ammo[p.def().ammo]), 26, UI.DIM, UI.bold, 2); UI.text(c, Vector2(vs.x - 200, y - 28), Weapons.label(it), 20, G.GRADE_COL[it.grade], null, 2)
	for i in 2: # abilities
		var q := Vector2(vs.x * 0.5 - 38 + i * 76, vs.y - 70); var cd: float = [p.utility_cd / 30.0, p.ability_cd / 24.0][i]; var col: Color = [Color(0.45, 0.72, 1.0), UI.TEAL][i]; c.draw_circle(q, 28, Color(UI.INK, 0.66))
		if i == 1 and p.boots > 0.0: c.draw_arc(q, 28, -PI / 2.0, -PI / 2.0 + TAU * p.boots / 7.0, 40, Color.WHITE, 5.0, true)
		else: c.draw_arc(q, 28, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - cd), 40, Color(col, 1.0 if cd <= 0.0 else 0.6), 4.0, true)
		var ic := Color(col if cd <= 0.0 else UI.DIM, 1.0 if cd <= 0.0 else 0.55)
		if i == 0: c.draw_rect(Rect2(q - Vector2(4, 13), Vector2(8, 26)), ic); c.draw_rect(Rect2(q - Vector2(13, 4), Vector2(26, 8)), ic)
		else: for k in 2: c.draw_polyline(PackedVector2Array([q + Vector2(-11, 4 - k * 11 + 4), q + Vector2(0, -7 - k * 11 + 10), q + Vector2(11, 4 - k * 11 + 4)]), ic, 4.5, true)
		if cd > 0.0 and not (i == 1 and p.boots > 0.0): UI.text(c, q + Vector2(0, 8), str(ceili([p.utility_cd, p.ability_cd][i])), 22, Color.WHITE, UI.bold, 1)
		UI.glyph(c, q + Vector2(0, 42), Settings.glyph(["utility", "ability"][i]), 11)
	if inv_open: _inv(vs, p)
func _prompt(vs: Vector2, p: Fighter) -> void:
	var y := vs.y * 0.5 + 118.0; var q := Vector2(vs.x * 0.5, y); var ch := p.near_chest(); var pk := p.near_pickup(); var zp := {} if ch or pk else p.near_zip()
	if p.state == Fighter.GLIDE: _hint(q + Vector2(0, 150), "jump", "Fold wings", 1)
	elif p.state == Fighter.SKYFALL: _hint(q + Vector2(0, 150), "jump", "Open wings", 1)
	elif p.building: pass
	elif ch: _hint(q, "use", "Open " + ("capsule" if ch.pod else "cache"), 1)
	elif pk:
		var col = G.GRADE_COL[pk.item.grade] if pk.kind == "item" and Weapons.is_gun(pk.item) else UI.CREAM; var t := pk.label(); var w := maxf(UI.bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 90, 240); _panel(Rect2(q.x - w * 0.5, y - 34, w, 70), 0.72, 12, Color(col, 0.8), 2); UI.glyph(c, Vector2(q.x - w * 0.5 + 32, y), Settings.glyph("use"), 16); UI.text(c, Vector2(q.x - w * 0.5 + 62, y - 3), t, 24, Color.WHITE, UI.bold); UI.text(c, Vector2(q.x - w * 0.5 + 62, y + 21), G.GRADES[pk.item.grade] if pk.kind == "item" and Weapons.is_gun(pk.item) else "Pick up", 18, col)
	elif zp: _hint(q, "use", "Ride the line", 1)
	var i := 0; for n in notes: UI.text(c, Vector2(vs.x * 0.5, y + 74 + i * 28), n.s, 21, Color(UI.CREAM, clampf((1.8 - (clock - n.t)) * 2.0, 0, 1)), null, 1); i += 1
func _circle_map(m: Vector2, r: float, ctr: Vector3, span: float, tex: Texture2D) -> void:
	var pts := PackedVector2Array(); var uv := PackedVector2Array(); for i in 48: var a := TAU * i / 48.0; var d := Vector2(cos(a), sin(a)); pts.append(m + d * r); uv.append(_uv(ctr) + d * span / 408.0)
	c.draw_polygon(pts, PackedColorArray([Color.WHITE]), uv, tex)
func _mini(vs: Vector2, p: Fighter) -> void:
	var r := 112.0; var m := Vector2(vs.x - 36 - r, 36 + r); var t: Fighter = b.ctl.spectate if is_instance_valid(b.ctl.spectate) else p; var pos := t.global_position; var span := 82.0
	c.draw_circle(m, r + 5, Color(UI.INK, 0.8)); c.draw_circle(m, r, Color(0.47, 0.56, 0.78)); _circle_map(m, r, pos, span, map_tex); _circle_map(m, r, pos, span, over_tex)
	var mk := func(w: Vector3, col: Color, sz: float) -> void:
		var d := Vector2(w.x - pos.x, w.z - pos.z) / span * r
		if d.length() > r - 6: d = d.normalized() * (r - 6)
		c.draw_circle(m + d, sz + 2, UI.INK); c.draw_circle(m + d, sz, col)
	for pod in b.pods: if is_instance_valid(pod): mk.call(pod.global_position, UI.GOLD, 6.0)
	if ping and clock - ping.t < 14.0: mk.call(ping.p, UI.GOLD, 4.0)
	for f in G.fighters: if f != t and f.alive() and f.fire_t > 0.0 and f.global_position.distance_to(pos) < 80.0: mk.call(f.global_position, UI.CORAL, 5.0) # only shooters show up
	_arrow(m, b.ctl.yaw, 13, Color.WHITE); c.draw_arc(m, r + 3, 0, TAU, 64, Color(1, 1, 1, 0.28), 2.0, true); UI.text(c, m + Vector2(0, -r + 20), "N", 16, UI.DIM, UI.bold, 1)
	var y := m.y + r + 18; _panel(Rect2(m.x - r, y, r * 2, 44), 0.62, 10); var s := G.world.shard_at(pos.x, pos.z); var hot := s != null and (s.state == Shard.WARN or s in b.doomed)
	if b.phase >= Battle.PLAY and not b.doomed.is_empty(): c.draw_circle(Vector2(m.x - r + 22, y + 22), 6, UI.CORAL if b.warned else UI.GOLD); UI.text(c, Vector2(m.x - r + 38, y + 30), ("Falling in " if b.warned else "Next fall ") + "%d:%02d" % [int(maxf(b.wave_t, 0)) / 60, int(maxf(b.wave_t, 0)) % 60], 22, UI.CORAL if b.warned else UI.CREAM)
	else: UI.text(c, Vector2(m.x, y + 30), "Ground is stable", 21, UI.DIM, null, 1)
	_panel(Rect2(m.x - r, y + 52, r - 4, 44), 0.62, 10); _panel(Rect2(m.x + 4, y + 52, r - 4, 44), 0.62, 10); UI.text(c, Vector2(m.x - r + 14, y + 82), str(b.alive), 25, Color.WHITE, UI.bold); UI.text(c, Vector2(m.x - r + 40, y + 81), "left", 19, UI.DIM); UI.text(c, Vector2(m.x + 18, y + 82), str(p.elims), 25, UI.GOLD, UI.bold); UI.text(c, Vector2(m.x + 44, y + 81), "elims", 19, UI.DIM)
	if hot and p.alive() and p.state != Fighter.RIDE: var al := 0.75 + 0.25 * sin(clock * 6.0); UI.text(c, Vector2(vs.x * 0.5, 60), "Leave this ground" if b.warned else "This ground falls next", 26, Color(UI.CORAL if b.warned else UI.GOLD, al), UI.bold, 1)
	elif p.alive() and G.world.region_name(pos) != "": UI.text(c, Vector2(vs.x * 0.5, 52), G.world.region_name(pos), 22, UI.CREAM, UI.bold, 1)
func _feed(_vs: Vector2) -> void:
	var y := 60.0; for f in feed: var a := clampf((7.0 - (clock - f.t)), 0, 1); var w := UI.theme.default_font.get_string_size(f.s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x; c.draw_style_box(UI.box(Color(UI.INK, 0.5 * a), 8, 0), Rect2(36, y - 23, w + 26, 32)); UI.text(c, Vector2(49, y), f.s, 20, Color(f.c, a), null, 0, false); y += 38
func _map(vs: Vector2, p: Fighter) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(UI.INK, 0.72)); var s := vs.y - 130.0; var o := Vector2(vs.x * 0.5 - s * 0.5, 74); c.draw_style_box(UI.box(Color(0.47, 0.56, 0.78), 18, 0), Rect2(o, Vector2(s, s))); c.draw_texture_rect(map_tex, Rect2(o, Vector2(s, s)), false); c.draw_texture_rect(over_tex, Rect2(o, Vector2(s, s)), false)
	for r in G.world.data.regions: UI.text(c, o + _uv(Vector3(r.x, 0, r.z)) * s, r.name, 22, Color.WHITE, UI.bold, 1)
	for pod in b.pods: if is_instance_valid(pod): var q := o + _uv(pod.global_position) * s; c.draw_circle(q, 9, UI.INK); c.draw_circle(q, 7, UI.GOLD)
	var at: Vector3 = p.global_position if p.state != Fighter.RIDE else b.carrier.global_position if is_instance_valid(b.carrier) else p.global_position; _arrow(o + _uv(at) * s, b.ctl.yaw, 17, Color.WHITE); if ping and clock - ping.t < 14.0: c.draw_circle(o + _uv(ping.p) * s, 6, UI.GOLD)
	UI.text(c, Vector2(vs.x * 0.5, 50), "Skyfall island", 28, UI.CREAM, UI.display, 1); var y := vs.y - 26; UI.text(c, Vector2(vs.x * 0.5 - 170, y), "Orange ground falls next. Blue-grey ground is gone.", 20, UI.DIM); _hint(Vector2(vs.x * 0.5 - 330, y - 7), "map", "Close map")
func _inv(vs: Vector2, p: Fighter) -> void:
	var w := 860.0; var o := Vector2(vs.x * 0.5 - w * 0.5, vs.y * 0.5 - 190); _panel(Rect2(o, Vector2(w, 330)), 0.88, 18); UI.text(c, o + Vector2(28, 46), "Inventory", 26, UI.CREAM, UI.display)
	for i in 5:
		var it: Dictionary = p.slots[i]; var r := Rect2(o + Vector2(28 + i * 163, 72), Vector2(152, 128)); _slot(r, it.get("id", ""), i == inv_i, G.GRADE_COL[it.grade] if Weapons.is_gun(it) else Color(0.75, 0.85, 0.95), "" if it.is_empty() else str(it.mag) if Weapons.is_gun(it) else "x%d" % it.n); if it.is_empty(): UI.text(c, r.get_center() + Vector2(0, 7), "Empty", 20, UI.DIM, null, 1)
	var it: Dictionary = p.slots[inv_i]; if not it.is_empty(): UI.text(c, o + Vector2(28, 240), Weapons.label(it), 26, G.GRADE_COL[it.grade] if Weapons.is_gun(it) else UI.CREAM, UI.bold); var d: Dictionary = Weapons.DEF[it.id]; UI.text(c, o + Vector2(28, 268), "%s. Damage %d. Magazine %d. %s left: %d" % [G.GRADES[it.grade], int(d.dmg * Weapons.MULT[it.grade] * d.get("pellets", 1)), d.mag, Weapons.AMMO[d.ammo], p.ammo[d.ammo]] if Weapons.is_gun(it) else "Restores %d health" % d.hp if d.has("hp") else "Restores %d shield" % d.shield if d.has("shield") else "Explodes after a short fuse", 20, UI.DIM)
	_hint(o + Vector2(28, 304), "jump", "Equip"); _hint(o + Vector2(160, 304), "use", "Drop"); _hint(o + Vector2(290, 304), "inv", "Close")
