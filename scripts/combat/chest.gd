class_name Chest
extends StaticBody3D
static var all: Array[Chest] = []
var opened := false
var rare := false
var lid: Node3D
var pod := false
func setup(is_rare: bool, is_pod := false) -> Chest:
	rare = is_rare; pod = is_pod; collision_layer = G.L_PROP; collision_mask = 0; var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.1, 0.8, 0.7) if not pod else Vector3(1.5, 1.9, 1.5); cs.shape = b; cs.position.y = b.size.y * 0.5; add_child(cs); var c: Color = G.GRADE_COL[4] if rare else Color(0.45, 0.95, 0.90)
	if pod: add_child(Assets.inst("pod", c)); lid = Node3D.new(); add_child(lid)
	else: add_child(Assets.inst("chest_base", c)); lid = Assets.inst("chest_lid", c); lid.position = Vector3(0, 0.5, 0.3); add_child(lid)
	return self
func _enter_tree() -> void: all.append(self)
func _exit_tree() -> void: all.erase(self)
func take_hit(_d: float, _by: Fighter, p: Vector3, dir: Vector3, _t := false) -> void: G.fx.impact(p, -dir, "metal")
func open(_by: Fighter) -> void:
	if opened: return
	opened = true; Sfx.play3d("chest", global_position, 2.0); G.fx.emit("grav", global_position + Vector3.UP * 0.5, Vector3.UP, G.GRADE_COL[4] if rare else Color(0.6, 1.0, 0.95))
	var tw := create_tween(); tw.tween_property(lid, "rotation:x", 1.9, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); var at := global_position + global_basis.z * -0.9 + Vector3.UP * 0.2
	var luck := 6 if pod else 3 if rare else 1; var w := Weapons.roll(luck); if pod: w.grade = maxi(w.grade, 3)
	Pickup.drop(at, "item", w); Pickup.drop(at, "ammo", {}, Weapons.DEF[w.id].ammo, Weapons.AMMO_PACK[Weapons.DEF[w.id].ammo] * 2); Pickup.drop(at, "item", Weapons.make(["medkit", "shieldcell", "shieldcell", "grenade"].pick_random(), 0, randi_range(1, 2)))
	Pickup.drop(at, "res", {}, ["alloy", "fibre", "crystal"].pick_random(), 30 if rare or pod else 20); if pod: Pickup.drop(at, "item", Weapons.make("launcher", 3)); Pickup.drop(at, "ammo", {}, "rockets", 4)
	if pod: await get_tree().create_timer(2.0).timeout; if is_inside_tree(): queue_free()
