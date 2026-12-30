class_name Movable
extends RigidBody3D
## Crates, fuel barrels and buggies: pushable, breakable, some explode.
var type := ""
var hp := 50.0
var dead := false
var fuse := -1.0
func setup(t: String) -> void:
	type = t; collision_layer = G.L_PROP; collision_mask = G.L_SOLID | G.L_FIGHTER; var m := Assets.inst(t); add_child(m)
	var cs := CollisionShape3D.new(); can_sleep = true; continuous_cd = false
	match t:
		"crate": var b := BoxShape3D.new(); b.size = Vector3(1, 1, 1); cs.shape = b; cs.position.y = 0.5; mass = 18; hp = 45
		"barrel": var c := CylinderShape3D.new(); c.radius = 0.3; c.height = 0.9; cs.shape = c; cs.position.y = 0.45; mass = 22; hp = 30; m.set_instance_shader_parameter("tint_a", Color(3.2, 0.62, 0.42))
		"buggy": var b := BoxShape3D.new(); b.size = Vector3(1.6, 1.05, 3.0); cs.shape = b; cs.position.y = 0.72; mass = 260; hp = 190; m.set_instance_shader_parameter("tint_a", [Color(1, 1, 1), Color(0.3, 1.3, 1.6), Color(1.05, 1.6, 0.9), Color(1.0, 1.5, 2.2)].pick_random())
	add_to_group("mov"); add_child(cs); sleeping = true; m.visibility_range_end = 190.0
func take_hit(dmg: float, by: Fighter, pos: Vector3, dir: Vector3, tool := false) -> void:
	if dead: return
	hp -= dmg; apply_impulse(dir * minf(dmg, 60.0) * 0.12 * sqrt(mass), pos - global_position)
	G.fx.impact(pos, -dir, "wood" if type == "crate" else "metal")
	if tool and by: by.gain("fibre" if type == "crate" else "alloy", randi_range(8, 13))
	if hp <= 0: destroy(by)
func destroy(by: Fighter = null) -> void:
	if dead: return
	dead = true
	if type == "crate": G.fx.burst(global_position + Vector3.UP * 0.5, "wood", 8, Color.WHITE); Sfx.play3d("break_wood", global_position); queue_free()
	else:
		await get_tree().create_timer(randf_range(0.05, 0.22)).timeout
		if is_inside_tree(): G.fx.explode(global_position + Vector3.UP * 0.5, 5.5 if type == "barrel" else 6.5, 75.0, by); G.fx.burst(global_position, "metal", 7, Color.WHITE); queue_free()
func _physics_process(_dt: float) -> void:
	if global_position.y < -160.0: queue_free()
