class_name Ballistics
extends Node3D
## Simulated bullets, rockets and grenades. Bullets travel and drop, they are not instant.
var shots: Array = []
var bodies: Array = []
func fire(by: Fighter, origin: Vector3, dir: Vector3, muzzle: Vector3, d: Dictionary, dmg: float) -> void:
	shots.append({by = by, p = origin, v = dir * float(d.speed), m = muzzle, dmg = dmg, d = d, dist = 0.0})
func rocket(by: Fighter, from: Vector3, dir: Vector3, dmg: float) -> void:
	var m := Assets.inst("rocket"); add_child(m); m.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), from); m.reset_physics_interpolation()
	bodies.append({k = "rocket", n = m, by = by, v = dir * 38.0, t = 0.0, dmg = dmg}); Sfx.play3d("rocket_fly", from, 2.0)
func grenade(by: Fighter, from: Vector3, vel: Vector3, dmg: float) -> void:
	var m := Assets.inst("grenade"); add_child(m); m.global_position = from; m.scale = Vector3.ONE * 1.35; m.reset_physics_interpolation()
	bodies.append({k = "grenade", n = m, by = by, v = vel, t = 0.0, dmg = dmg, b = 0.0})
func _hit_body(o: Object, by: Fighter, dmg: float, p: Vector3, dir: Vector3, d: Dictionary, dist: float) -> void:
	if o is Fighter:
		var fall := lerpf(1.0, float(d.min), clampf((dist - d.far * 0.5) / (d.far * 0.8), 0.0, 1.0)); var head: bool = p.y > o.global_position.y + o.height - 0.33
		o.take_hit(dmg * fall * (float(d.head) if head else 1.0), by, p, dir, head)
	elif o.has_method("take_hit"): o.take_hit(dmg * (0.85 if o is Piece else 1.0), by, p, dir)
	else: G.fx.impact(p, -dir, "stone" if G.world.region_name(p) in ["Sunspire City", "The Core"] else "dirt")
func _physics_process(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]; var a: Vector3 = s.p; s.v.y -= 5.0 * dt; var b: Vector3 = a + s.v * dt; var by: Fighter = s.by if is_instance_valid(s.by) else null; var ex: Array[RID] = []; if by: ex.append(by.get_rid())
		var h := G.world.ray(a, b, G.L_SOLID | G.L_FIGHTER, ex); var e: Vector3 = h.position if h else b
		if s.dist == 0.0: G.fx.tracer(s.m, e)
		else: G.fx.tracer(a, e)
		s.dist += a.distance_to(e); s.p = b
		if h: _hit_body(h.collider, by, s.dmg, h.position, s.v.normalized(), s.d, s.dist); if by and h.collider is Fighter == false and s.dist > 4.0 and randf() < 0.3: Sfx.play3d("ricochet", h.position, -8.0)
		if h or s.dist > 420.0: shots.remove_at(i)
		elif G.player and by != G.player and s.dist > 6.0 and Geometry3D.get_closest_point_to_segment(G.player.eye(), a, b).distance_to(G.player.eye()) < 1.6 and randf() < 0.6: Sfx.play3d("whiz", G.player.eye(), -4.0)
	for i in range(bodies.size() - 1, -1, -1):
		var s: Dictionary = bodies[i]; var n: Node3D = s.n; s.t += dt; var by: Fighter = s.by if is_instance_valid(s.by) else null; var ex: Array[RID] = []; if by and s.t < 0.6: ex.append(by.get_rid())
		var a := n.global_position; var boom := false
		if s.k == "rocket":
			s.v.y -= 1.6 * dt; var b: Vector3 = a + s.v * dt; var h := G.world.ray(a, b, G.L_SOLID | G.L_FIGHTER, ex); n.global_transform = Transform3D(Basis.looking_at(s.v.normalized(), Vector3.UP if absf(s.v.normalized().y) < 0.98 else Vector3.RIGHT), h.position if h else b)
			G.fx.emit("trail", a, -s.v.normalized()); boom = not h.is_empty() or s.t > 7.0
			if boom: G.fx.explode(n.global_position - s.v.normalized() * 0.3, 6.0, s.dmg, by)
		else:
			s.v.y -= 16.0 * dt * G.world.gravity_mul; var b: Vector3 = a + s.v * dt; var h := G.world.ray(a, b, G.L_SOLID | G.L_FIGHTER, ex)
			if h: s.v = s.v.bounce(h.normal) * (0.42 if h.collider is not Fighter else 0.1); b = h.position + h.normal * 0.07; if s.v.length() > 1.5: Sfx.play3d("clink", b, -4.0)
			n.global_position = b; n.rotate_x(s.v.length() * dt * 1.3); s.b += dt * lerpf(4.0, 22.0, s.t / 2.6); n.set_instance_shader_parameter("flash", Color(1.0, 0.3, 0.1, 0.8 if fmod(s.b, 2.0) > 1.0 else 0.0)); boom = s.t > 2.6 or b.y < -80.0
			if boom: G.fx.explode(b + Vector3.UP * 0.2, 6.5, s.dmg, by)
		if boom: n.queue_free(); bodies.remove_at(i)
