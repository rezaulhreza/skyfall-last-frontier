class_name UI
## Shared look: fonts, colours, panels, buttons and controller glyphs.
const INK := Color(0.055, 0.085, 0.15)
const CREAM := Color(1.0, 0.965, 0.90)
const DIM := Color(0.80, 0.83, 0.90, 0.78)
const CORAL := Color(1.0, 0.42, 0.24)
const TEAL := Color(0.25, 0.88, 0.80)
const GOLD := Color(1.0, 0.78, 0.36)
static var display: FontVariation
static var body: Font
static var bold: Font
static var theme: Theme
static func init() -> void:
	if theme: return
	display = FontVariation.new(); display.base_font = load("res://assets/fonts/Unbounded.ttf"); display.variation_opentype = {"wght": 720}; body = load("res://assets/fonts/Barlow-Medium.ttf"); bold = load("res://assets/fonts/Barlow-Bold.ttf")
	theme = Theme.new(); theme.default_font = load("res://assets/fonts/Barlow-SemiBold.ttf"); theme.default_font_size = 22
	theme.set_color("font_color", "Label", CREAM)
	for t in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", t, box(Color(INK, 0.62), 10, 14)); theme.set_stylebox("hover", t, box(Color(0.16, 0.24, 0.38, 0.85), 10, 14)); theme.set_stylebox("pressed", t, box(CORAL.darkened(0.15), 10, 14)); theme.set_stylebox("disabled", t, box(Color(INK, 0.35), 10, 14))
		var f := box(CORAL, 10, 14); theme.set_stylebox("focus", t, box(Color(0, 0, 0, 0), 10, 14, CORAL, 3)); theme.set_stylebox("hover_pressed", t, f)
		theme.set_color("font_color", t, CREAM); theme.set_color("font_focus_color", t, Color.WHITE); theme.set_color("font_hover_color", t, Color.WHITE); theme.set_color("font_disabled_color", t, Color(CREAM, 0.35))
	theme.set_stylebox("panel", "PanelContainer", box(Color(INK, 0.80), 16, 24)); var g := box(Color(1, 1, 1, 0.16), 5, 0); g.content_margin_top = 5; g.content_margin_bottom = 5; theme.set_stylebox("slider", "HSlider", g); var a := box(TEAL, 5, 0); a.content_margin_top = 5; a.content_margin_bottom = 5; theme.set_stylebox("grabber_area", "HSlider", a); theme.set_stylebox("grabber_area_highlight", "HSlider", a); theme.set_stylebox("focus", "HSlider", box(Color(0, 0, 0, 0), 8, 4, CORAL, 3))
static func box(c: Color, r := 10, pad := 12, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6; s.border_color = border; s.set_border_width_all(bw); s.anti_aliasing_size = 0.8; return s
static func label(t: String, size := 22, f: Font = null, c := CREAM) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); if f: l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_color", c); return l
static func button(t: String, cb: Callable, size := 24, w := 0) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_size_override("font_size", size); b.custom_minimum_size = Vector2(w, size * 2.1); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(func(): Sfx.ui("click", -4.0); cb.call()); b.focus_entered.connect(func(): Sfx.ui("tick", -10.0)); b.mouse_entered.connect(func(): if b.is_visible_in_tree() and not b.disabled: b.grab_focus()); return b
static func text(ci: CanvasItem, p: Vector2, t: String, size := 20, c := CREAM, f: Font = null, al := 0, shadow := true) -> void: # al: 0 left, 1 centre, 2 right
	var fo: Font = f if f else theme.default_font; var w := fo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x; var q := p - Vector2(w * 0.5 * al, 0)
	if shadow: ci.draw_string_outline(fo, q + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(5, size / 4), Color(INK, 0.78 * c.a))
	ci.draw_string(fo, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
static func glyph(ci: CanvasItem, c: Vector2, key: String, r := 15.0) -> float: # returns width used
	var names := {UP = "▲", DOWN = "▼", LEFT = "◀", RIGHT = "▶", TOUCHPAD = "Pad", OPTIONS = "≡", CREATE = "Share", Space = "Space", Escape = "Esc", LMB = "LMB", RMB = "RMB"}
	if key in ["CROSS", "CIRCLE", "SQUARE", "TRIANGLE"]:
		ci.draw_circle(c, r, Color(INK, 0.92)); ci.draw_arc(c, r, 0, TAU, 28, Color(1, 1, 1, 0.28), 1.5, true); var k := r * 0.45
		match key:
			"CROSS": ci.draw_line(c - Vector2(k, k), c + Vector2(k, k), Color(0.55, 0.72, 1.0), 2.6, true); ci.draw_line(c + Vector2(-k, k), c + Vector2(k, -k), Color(0.55, 0.72, 1.0), 2.6, true)
			"CIRCLE": ci.draw_arc(c, k * 1.12, 0, TAU, 24, Color(1.0, 0.48, 0.45), 2.6, true)
			"SQUARE": ci.draw_rect(Rect2(c - Vector2(k, k) * 0.95, Vector2(k, k) * 1.9), Color(1.0, 0.62, 0.86), false, 2.6)
			"TRIANGLE": ci.draw_polyline(PackedVector2Array([c + Vector2(0, -k * 1.2), c + Vector2(k * 1.15, k * 0.8), c + Vector2(-k * 1.15, k * 0.8), c + Vector2(0, -k * 1.2)]), Color(0.45, 0.92, 0.75), 2.6, true)
		return r * 2.0
	if key in ["UP", "DOWN", "LEFT", "RIGHT"]:
		var a := r * 0.34; for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var on: bool = {UP = Vector2.UP, DOWN = Vector2.DOWN, LEFT = Vector2.LEFT, RIGHT = Vector2.RIGHT}[key] == d; var s: Vector2 = Vector2(a, r * 0.62) if d.x == 0 else Vector2(r * 0.62, a); ci.draw_rect(Rect2(c + d * r * 0.62 - s, s * 2.0), CREAM if on else Color(0.42, 0.50, 0.64, 0.75))
		return r * 2.0
	var t: String = names.get(key, key); var fs := int(r * 1.05); var w := maxf(r * 2.0, bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + r * 0.9); var bx := box(Color(INK, 0.92), int(r * 0.45), 0, Color(1, 1, 1, 0.28), 1); ci.draw_style_box(bx, Rect2(c - Vector2(w * 0.5, r * 0.9), Vector2(w, r * 1.8))); text(ci, c + Vector2(0, fs * 0.36), t, fs, CREAM, bold, 1, false); return w
