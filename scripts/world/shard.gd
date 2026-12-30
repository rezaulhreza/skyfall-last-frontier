class_name Shard
extends AnimatableBody3D
## One breakable slab of the island. Everything standing on it is a child, so it all falls together.
enum {STABLE, WARN, FALL}
var id := 0
var state := STABLE
var center := Vector3.ZERO
var area := 0.0
var near: Array = []
var kind := "main"
var cells := PackedInt32Array()
var top: MeshInstance3D
var side: MeshInstance3D
var inner: MeshInstance3D
var t := 0.0
var warn_time := 20.0
var axis := Vector3.RIGHT
var speed := 0.0
var base := Transform3D()
func _init() -> void: sync_to_physics = false; collision_layer = G.L_TERRAIN; collision_mask = 0
func warn(sec: float) -> void:
	if state != STABLE: return
	state = WARN; warn_time = sec; t = 0.0; G.nav.danger_shard(self); set_physics_process(true)
func _ready() -> void: set_physics_process(false); base = transform; axis = Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
func _physics_process(dt: float) -> void:
	t += dt
	if state == WARN:
		var k := t / warn_time; top.set_instance_shader_parameter("danger", clampf(k * 1.1, 0.12, 1.0))
		var sh := smoothstep(0.65, 1.0, k) * 0.07
		transform.origin = base.origin + Vector3(randf_range(-sh, sh), randf_range(-sh, sh) - smoothstep(0.7, 1.0, k) * 0.35, randf_range(-sh, sh))
		if randf() < dt * (0.4 + k * 5.0): G.fx.dust(center + Vector3(randf_range(-18, 18), 0.5, randf_range(-18, 18)), 1.6, Color(0.85, 0.72, 0.62))
		if t >= warn_time: G.world.drop_shard(self)
	elif state == FALL:
		speed += dt * lerpf(1.2, 13.0, smoothstep(1.0, 7.0, t)); base.origin.y -= speed * dt
		transform = Transform3D(Basis(axis, minf(t * t * 0.009, 0.55)), base.origin)
		if t < 5.0 and randf() < dt * 14.0: G.fx.dust(global_position + Vector3(randf_range(-22, 22), randf_range(-6, 3), randf_range(-22, 22)), 3.5, Color(0.80, 0.68, 0.62))
		if t > 13.0: queue_free()
