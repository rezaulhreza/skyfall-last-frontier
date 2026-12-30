extends Node
## Pooled 3D and UI sound playback.
var bank := {}
var pool3: Array[AudioStreamPlayer3D] = []
var pool2: Array[AudioStreamPlayer] = []
var a := 0
var b := 0
func _ready() -> void:
	for i in 28: var p := AudioStreamPlayer3D.new(); p.bus = "SFX"; p.unit_size = 9.0; p.attenuation_filter_cutoff_hz = 9000; add_child(p); pool3.append(p)
	for i in 10: var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); pool2.append(p)
func stream(id: String) -> AudioStream:
	if not bank.has(id):
		var path := "res://assets/audio/%s.wav" % id; bank[id] = load(path) if ResourceLoader.exists(path) else null
	return bank[id]
func play3d(id: String, pos: Vector3, db := 0.0, pitch := 1.0, dist := 120.0) -> void:
	var s := stream(id); if not s: return
	var c := get_viewport().get_camera_3d(); if c and c.global_position.distance_to(pos) > dist: return
	var p := pool3[a]; a = (a + 1) % pool3.size(); p.stream = s; p.global_position = pos; p.volume_db = db; p.pitch_scale = pitch * randf_range(0.95, 1.05); p.max_distance = dist; p.play()
func ui(id: String, db := 0.0, pitch := 1.0, bus := "SFX") -> void:
	var s := stream(id); if not s: return
	var p := pool2[b]; b = (b + 1) % pool2.size(); p.stream = s; p.volume_db = db; p.pitch_scale = pitch; p.bus = bus; p.play()
