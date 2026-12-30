class_name Piece
extends StaticBody3D
## One structural panel (building module or player-built).
var kind := ""      # wall_plain, wall_window, wall_door, wall_arch, floor, stairs, roof_*, dome*, parapet, b_wall, b_floor, b_ramp
var key := Vector4i.ZERO
var dir := 0
var hp := 100.0
var max_hp := 100.0
var edges: Array = []
var owner_f: Fighter
var shard: Shard
var mesh: MeshInstance3D
var suspend := 0.0
var mat := "stone"
var dead := false
var tint := Color.WHITE
func take_hit(dmg: float, by: Fighter, pos: Vector3, d: Vector3, tool := false) -> void:
	if dead: return
	hp -= dmg; G.fx.impact(pos, -d, mat)
	if tool and by: by.gain("alloy" if mat != "wood" else "fibre", randi_range(4, 8))
	mesh.set_instance_shader_parameter("damage", clampf(1.0 - hp / max_hp, 0.0, 1.0) * 0.95)
	if hp <= 0.0: G.structures.destroy(self, d)
func repair(a: float) -> void: hp = minf(hp + a, max_hp); mesh.set_instance_shader_parameter("damage", clampf(1.0 - hp / max_hp, 0.0, 1.0) * 0.95)
