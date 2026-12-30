extends Node
## Layered soundtrack: stems play in sync and fade with the intensity of the match.
var layers := {}
var goal := {}
var one: AudioStreamPlayer
var mode := ""
const STEMS := ["calm", "combat", "final"]
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for s in STEMS + ["menu"]: var p := AudioStreamPlayer.new(); p.bus = "Music"; p.volume_db = -60.0; add_child(p); layers[s] = p; goal[s] = 0.0; var path := "res://assets/audio/mus_%s.ogg" % s; if ResourceLoader.exists(path): p.stream = load(path); p.stream.loop = true
	one = AudioStreamPlayer.new(); one.bus = "Music"; add_child(one)
func play(m: String) -> void:
	if m == mode: return
	mode = m; for s in goal: goal[s] = 0.0
	if m == "menu": goal.menu = 1.0; _start(["menu"])
	elif m == "drop": goal.calm = 1.0; _start(STEMS)
	elif m == "victory": var p := "res://assets/audio/mus_victory.ogg"; if ResourceLoader.exists(p): one.stream = load(p); one.play()
func _start(a: Array) -> void: for s in a: if layers[s].stream: layers[s].volume_db = -60.0; layers[s].play()
func intensity(k: String) -> void:
	if mode != "drop": return
	goal.calm = 1.0; goal.combat = 1.0 if k in ["combat", "final"] else 0.0; goal.final = 1.0 if k == "final" else 0.0
func _process(dt: float) -> void:
	for s in layers:
		var p: AudioStreamPlayer = layers[s]; if not p.playing: continue
		var v := move_toward(db_to_linear(p.volume_db), goal[s], dt * (0.9 if goal[s] > 0.5 else 0.35)); p.volume_db = linear_to_db(maxf(v, 0.0008)); if v < 0.002 and goal[s] == 0.0 and mode == ("drop" if s == "menu" else "menu"): p.stop()
