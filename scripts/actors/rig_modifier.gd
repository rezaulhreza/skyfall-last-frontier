class_name RigModifier
extends SkeletonModifier3D
## Runs after animation: spine aim, weapon placement, two-bone arm and leg IK. Everything in model space (character faces +z there).
const HOLD := { # shoulder: weapon origin offset from the right shoulder (right, up, forward). left: support hand point on the weapon (weapon space).
	carbine = {shoulder = Vector3(-0.045, -0.035, 0.235), left = Vector3(0, -0.012, -0.30), vertical = true},
	shotgun = {shoulder = Vector3(-0.045, -0.03, 0.315), left = Vector3(0, 0.004, -0.37), vertical = false},
	sniper = {shoulder = Vector3(-0.045, -0.045, 0.325), left = Vector3(0, 0.002, -0.30), vertical = false},
	launcher = {shoulder = Vector3(-0.01, 0.025, 0.20), left = Vector3(0, -0.012, 0.150), vertical = true},
}
var rig: Node3D
var hold := ""
var aim_w := 0.0       # 0 low ready, 1 shouldered
var sprint_w := 0.0
var ik_w := 1.0        # weapon hold strength
var left_free := 0.0   # 0 on the handguard, 1 at the belt pouch (reload)
var pitch := 0.0
var twist := 0.0
var lean := Vector2.ZERO
var recoil := 0.0
var foot_ik := false
var foot_off := [0.0, 0.0]
var foot_n := [Vector3.UP, Vector3.UP]
var pelvis_drop := 0.0
var ids := {}
var muzzle := Transform3D()

func _ready() -> void:
	var s := get_skeleton()
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "middle_01_r", "upperarm_l", "lowerarm_l", "hand_l", "middle_01_l", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]: ids[n] = s.find_bone(n)

func _process_modification_with_delta(_dt: float) -> void:
	var s := get_skeleton()
	if not s or ids.is_empty(): return
	if lean != Vector2.ZERO: _rot(s, "pelvis", Basis(Vector3.BACK, lean.x) * Basis(Vector3.RIGHT, lean.y))
	if foot_ik: _feet(s)
	if ik_w > 0.01 and hold != "":
		var p := pitch * ik_w
		_rot(s, "spine_01", Basis(Vector3.UP, twist * 0.3)); _rot(s, "spine_02", Basis(Vector3.UP, twist * 0.4) * Basis(Vector3.RIGHT, -p * 0.22)); _rot(s, "spine_03", Basis(Vector3.UP, twist * 0.3) * Basis(Vector3.RIGHT, -p * 0.24))
		_weapon(s)
	elif absf(pitch) > 0.01: _rot(s, "neck_01", Basis(Vector3.RIGHT, -clampf(pitch, -0.6, 0.6) * 0.5))

func _rot(s: Skeleton3D, bone: String, r: Basis) -> void:
	var i: int = ids[bone]; var g := s.get_bone_global_pose(i); g.basis = r * g.basis; s.set_bone_global_pose(i, g)

func _weapon(s: Skeleton3D) -> void:
	var h: Dictionary = HOLD[hold]
	var chest := s.get_bone_global_pose(ids.spine_03)
	var sh := s.get_bone_global_pose(ids.upperarm_r).origin
	# model space: forward +z, right is -x
	var ready := Basis.from_euler(Vector3(0.52, 0.42, 0.0)); var port := Basis.from_euler(Vector3(-0.55, 0.95, 0.15))
	var aim := Basis.from_euler(Vector3(-pitch, 0, 0))
	if hold == "launcher": ready = Basis.from_euler(Vector3(-0.18, 0.12, 0)); port = ready
	var q := Quaternion(ready).slerp(Quaternion(port), sprint_w).slerp(Quaternion(aim), aim_w)
	var o: Vector3 = h.shoulder; var low := Vector3(o.x - 0.0, o.y - 0.16, o.z - 0.02); var prt := Vector3(o.x + 0.02, o.y - 0.15, o.z + 0.02)
	if hold == "launcher": low = o; prt = o
	var off := low.lerp(prt, sprint_w).lerp(o, aim_w); off.z -= recoil * 0.05
	var b := Basis(q) * Basis(Vector3.RIGHT, -recoil * 0.09)
	var base := Basis(q).orthonormalized() if aim_w > 0.5 else Basis()
	var pos := sh + Vector3(-off.x, 0, 0) + (base * Vector3(0, off.y, off.z))
	# weapon space looks down -z, so flip into model space
	var w := Transform3D(b * Basis(Vector3.UP, PI), pos)
	var hg := Vector3(0, -0.035, 0.0)
	_arm(s, "_r", w, w * hg, w.basis * Vector3(0.05, -0.42, -0.9), w.basis * Vector3(-1, 0.05, 0), Vector3(-0.38, -1.0, -0.12), 0.075, 0.022)
	var lp: Vector3 = h.left; var lt := w * lp
	var lf := w.basis * Vector3(0.10, 0.30, -0.95); var lpalm := w.basis * Vector3(1, 0.0, 0.0)
	if not h.vertical: lf = w.basis * Vector3(0.55, 0.25, -0.80); lpalm = w.basis * Vector3(0.30, 0.95, 0.0)
	if left_free > 0.0: # reach to the magazine, then the belt
		var mag := w * Vector3(0, -0.11, -0.11); var belt := s.get_bone_global_pose(ids.pelvis).origin + Vector3(0.17, 0.06, 0.12)
		lt = lt.lerp(mag, clampf(left_free * 2.0, 0, 1)).lerp(belt, clampf(left_free * 2.0 - 1.0, 0, 1))
	_arm(s, "_l", w, lt, lf, lpalm, Vector3(0.55, -1.0, 0.1), 0.085, 0.030)
	var root := s.global_transform
	muzzle = root * w
	rig.weapon_mount.global_transform = muzzle.orthonormalized()

func _arm(s: Skeleton3D, side: String, _w: Transform3D, grip: Vector3, fdir: Vector3, palm: Vector3, pole: Vector3, reach: float, thick: float) -> void:
	var iu: int = ids["upperarm" + side]; var il: int = ids["lowerarm" + side]; var ih: int = ids["hand" + side]; var im: int = ids["middle_01" + side]
	var f := fdir.normalized(); var n := (palm - f * palm.dot(f)).normalized()
	var rh := s.get_bone_global_rest(ih); var f0 := (s.get_bone_global_rest(im).origin - rh.origin).normalized(); var n0 := (Vector3.DOWN - f0 * Vector3.DOWN.dot(f0)).normalized()
	var r := Basis(f, n, f.cross(n)) * Basis(f0, n0, f0.cross(n0)).transposed()
	var wrist := grip - f * reach - n * thick
	_two_bone(s, iu, il, ih, wrist, pole, ik_w)
	var g := s.get_bone_global_pose(ih); g.basis = Basis(g.basis.get_rotation_quaternion().slerp((r * rh.basis).get_rotation_quaternion(), ik_w)); s.set_bone_global_pose(ih, g)

func _two_bone(s: Skeleton3D, a: int, b: int, c: int, target: Vector3, pole: Vector3, w: float) -> void:
	var ga := s.get_bone_global_pose(a); var gb := s.get_bone_global_pose(b); var gc := s.get_bone_global_pose(c)
	var la := ga.origin.distance_to(gb.origin); var lb := gb.origin.distance_to(gc.origin)
	target = gc.origin.lerp(target, w)
	var d := target - ga.origin; var l := clampf(d.length(), absf(la - lb) + 0.02, (la + lb) * 0.998); var dir := d.normalized()
	var ca := clampf((la * la + l * l - lb * lb) / (2.0 * la * l), -1, 1)
	var pp := pole - dir * pole.dot(dir)
	var cur := gb.origin - ga.origin; cur -= dir * cur.dot(dir)
	pp = pp.normalized() if w > 0.99 or cur.length() < 0.001 else cur.normalized().slerp(pp.normalized(), w) if cur.normalized().dot(pp.normalized()) > -0.99 else pp.normalized()
	var elbow := ga.origin + dir * (ca * la) + pp * (sqrt(maxf(0, 1.0 - ca * ca)) * la)
	var end := ga.origin + dir * l
	ga.basis = Basis(Quaternion((gb.origin - ga.origin).normalized(), (elbow - ga.origin).normalized())) * ga.basis; s.set_bone_global_pose(a, ga)
	gb = s.get_bone_global_pose(b); gc = s.get_bone_global_pose(c)
	gb.basis = Basis(Quaternion((gc.origin - gb.origin).normalized(), (end - gb.origin).normalized())) * gb.basis; s.set_bone_global_pose(b, gb)

func _feet(s: Skeleton3D) -> void:
	if pelvis_drop != 0.0:
		var g := s.get_bone_global_pose(ids.pelvis); g.origin.y += pelvis_drop; s.set_bone_global_pose(ids.pelvis, g)
	var i := 0
	for side in ["_l", "_r"]:
		var f: int = ids["foot" + side]; var g := s.get_bone_global_pose(f); var fb := g.basis
		var t := g.origin + Vector3(0, foot_off[i] - pelvis_drop, 0)
		var knee := s.get_bone_global_pose(ids["calf" + side]).origin; var mid := (s.get_bone_global_pose(ids["thigh" + side]).origin + g.origin) * 0.5
		_two_bone(s, ids["thigh" + side], ids["calf" + side], f, t, (knee - mid) + Vector3(0, 0, 0.15), 1.0)
		g = s.get_bone_global_pose(f); g.basis = Basis(Quaternion(Vector3.UP, foot_n[i])) * fb; s.set_bone_global_pose(f, g)
		i += 1
