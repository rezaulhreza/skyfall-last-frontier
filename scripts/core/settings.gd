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
const PATH := "user://settings.cfg"
const KEYS := ["grass", "scale3d", "quality", "sens", "ads_sens", "dead_zone", "aim_assist", "vibration", "invert_y", "difficulty", "vol", "hero", "cloth", "stats"]
func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in KEYS: if c.has_section_key("s", k): set(k, c.get_value("s", k))
	apply()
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
