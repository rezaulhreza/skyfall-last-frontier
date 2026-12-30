class_name FighterRig
extends Node3D
## Visual body of a fighter: authored clips in, hands-on-weapon and feet-on-ground IK out.
const HEROES := {
	vale = {name = "Vale", tex = "ranger", skin = "male", cloth = Color(0.10, 0.46, 0.50), leather = Color(1.0, 0.92, 0.85), hair = Color(0.30, 0.18, 0.10), hair_tex = 1, gear = ["headset"]},
	kestra = {name = "Kestra", tex = "ranger", skin = "female", cloth = Color(0.86, 0.27, 0.16), leather = Color(0.75, 0.70, 0.72), hair = Color(0.90, 0.82, 0.70), hair_tex = 2, gear = ["goggles"]},
	orso = {name = "Orso", tex = "peasant", skin = "male", cloth = Color(0.86, 0.58, 0.20), leather = Color(0.80, 0.85, 0.80), hair = Color(0.10, 0.08, 0.07), hair_tex = 1, gear = ["helmet"]},
	mira = {name = "Mira", tex = "peasant", skin = "female", cloth = Color(0.45, 0.30, 0.72), leather = Color(0.85, 0.80, 0.85), hair = Color(0.55, 0.20, 0.14), hair_tex = 2, gear = ["headset"]},
}
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]
const LOWER_CLIPS := ["idle", "walk", "jog", "sprint", "crouch_idle", "crouch_walk", "jump_start", "jump_loop", "jump_land", "swim_fwd", "swim_idle", "slide", "climb", "glide", "freefall", "strafe_l", "strafe_r", "back", "rope", "death_a", "death_b", "death_c", "victory", "dance", "charleston", "arm_pump", "cheer", "fold_arms", "salute", "roll", "rifle_run", "knockback"]
const UPPER_CLIPS := ["rifle_idle", "mining", "chop", "grenade", "consume", "interact", "fold_arms", "rope"]
static var mats := {}
static var library: AnimationLibrary

var hero := "vale"
var skel: Skeleton3D
var body: MeshInstance3D
var tree: AnimationTree
var mod: RigModifier
var weapon_mount := Node3D.new()
var weapon_mesh: MeshInstance3D
var rocket_mesh: MeshInstance3D
var hand_item: MeshInstance3D
var hand_item_l: MeshInstance3D
var wings: Array[Node3D] = []
var lower := ""
var upper := ""
var upper_w := 0.0
var upper_goal := 0.0
var wing_t := 0.0
var wing_goal := 0.0
var gear_nodes: Array[Node3D] = []

func setup(hero_id: String, cloth = null) -> void:
	hero = hero_id
	var h: Dictionary = HEROES[hero]
	var root: Node3D = load("res://assets/models/char_%s.glb" % hero).instantiate()
	root.rotation.y = PI # authored facing +z, the game faces -z
	add_child(root)
	skel = root.find_children("*", "Skeleton3D", true, false)[0]
	body = root.find_children("*", "MeshInstance3D", true, false)[0]
	for i in body.mesh.get_surface_count():
		var id: String = body.mesh.surface_get_material(i).resource_name
		body.set_surface_override_material(i, _mat(id, h))
	body.set_instance_shader_parameter("tint_a", cloth if cloth else h.cloth)
	body.set_instance_shader_parameter("tint_b", h.leather)
	body.set_instance_shader_parameter("tint_c", h.hair)
	body.extra_cull_margin = 1.0
	_build_tree(root)
	add_child(weapon_mount)
	weapon_mesh = MeshInstance3D.new(); weapon_mount.add_child(weapon_mesh)
	rocket_mesh = Assets.inst("rocket"); rocket_mesh.position = Vector3(0, 0.085, -0.40); rocket_mesh.visible = false; weapon_mount.add_child(rocket_mesh)
	mod = RigModifier.new(); mod.rig = self; skel.add_child(mod)
	hand_item = MeshInstance3D.new(); attach(hand_item, "hand_r"); hand_item_l = MeshInstance3D.new(); attach(hand_item_l, "hand_l")
	if Assets.meshes.has("vest_m"): _gear(h, cloth if cloth else h.cloth)

func _mat(id: String, h: Dictionary) -> ShaderMaterial:
	var key: String = id + (h.tex if id == "outfit" else h.skin if id == "skin" else str(h.hair_tex) if id == "hair" else "")
	if mats.has(key): return mats[key]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/fighter.gdshader")
	var base := "res://assets/tex/char/"
	match id:
		"outfit":
			m.set_shader_parameter("albedo_tex", load(base + h.tex + ".png")); m.set_shader_parameter("normal_tex", load(base + h.tex + "_n.png")); m.set_shader_parameter("orm_tex", load(base + h.tex + "_orm.png"))
			m.set_shader_parameter("dye", true); m.set_shader_parameter("use_orm", true)
		"skin": m.set_shader_parameter("albedo_tex", load(base + "skin_" + h.skin + ".png")); m.set_shader_parameter("normal_tex", load(base + "skin_" + h.skin + "_n.png"))
		"hair": m.set_shader_parameter("albedo_tex", load(base + "hair_%d.png" % h.hair_tex)); m.set_shader_parameter("normal_tex", load(base + "hair_%d_n.png" % h.hair_tex)); m.set_shader_parameter("hair", true)
		_: m.set_shader_parameter("albedo_tex", load(base + "eye.png")); m.set_shader_parameter("rough", 0.15)
	mats[key] = m
	return m

func _build_tree(root: Node3D) -> void:
	if not library: library = load("res://assets/anim/library.res")
	var ap := AnimationPlayer.new(); root.add_child(ap)
	ap.root_node = ap.get_path_to(skel.get_parent())
	ap.add_animation_library("", library)
	tree = AnimationTree.new()
	var bt := AnimationNodeBlendTree.new()
	var lo := _transition(LOWER_CLIPS, bt, "L", 0.18)
	var up := _transition(UPPER_CLIPS, bt, "U", 0.12)
	var ts := AnimationNodeTimeScale.new()
	bt.add_node("lower", lo[0]); bt.add_node("upper", up[0]); bt.add_node("speed", ts)
	var us := AnimationNodeTimeScale.new(); bt.add_node("uspeed", us)
	var mix := AnimationNodeBlend2.new(); mix.filter_enabled = true
	var hit := AnimationNodeOneShot.new(); hit.filter_enabled = true; hit.fadein_time = 0.05; hit.fadeout_time = 0.2; hit.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND
	for b in skel.get_bone_count():
		var n := skel.get_bone_name(b)
		var p := NodePath("Skeleton3D:" + n)
		var is_up := n in UPPER or n.contains("index") or n.contains("middle") or n.contains("ring") or n.contains("pinky") or n.contains("thumb")
		if is_up: mix.set_filter_path(p, true)
		if n in ["spine_02", "spine_03", "neck_01", "Head"]: hit.set_filter_path(p, true)
	bt.add_node("mix", mix); bt.add_node("hit", hit)
	var ha := AnimationNodeAnimation.new(); ha.animation = "hit_chest"; bt.add_node("hit_anim", ha)
	bt.connect_node("speed", 0, "lower"); bt.connect_node("uspeed", 0, "upper"); bt.connect_node("mix", 0, "speed"); bt.connect_node("mix", 1, "uspeed")
	bt.connect_node("hit", 0, "mix"); bt.connect_node("hit", 1, "hit_anim"); bt.connect_node("output", 0, "hit")
	for i in LOWER_CLIPS.size(): bt.connect_node("lower", i, "L_" + LOWER_CLIPS[i])
	for i in UPPER_CLIPS.size(): bt.connect_node("upper", i, "U_" + UPPER_CLIPS[i])
	tree.tree_root = bt
	root.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	tree.root_node = tree.get_path_to(skel.get_parent())
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	tree.active = true
	play_lower("idle"); play_upper("rifle_idle")

func _transition(clips: Array, bt: AnimationNodeBlendTree, prefix: String, xf: float) -> Array:
	var t := AnimationNodeTransition.new(); t.input_count = clips.size(); t.xfade_time = xf
	for i in clips.size():
		t.set_input_name(i, clips[i]); t.set_input_reset(i, true)
		var a := AnimationNodeAnimation.new(); a.animation = clips[i]; bt.add_node(prefix + "_" + clips[i], a)
	return [t]

func play_lower(id: String, speed := 1.0) -> void:
	if id != lower: tree.set("parameters/lower/transition_request", id); lower = id
	tree.set("parameters/speed/scale", speed)
func play_upper(id: String, speed := 1.0) -> void:
	if id != upper: tree.set("parameters/upper/transition_request", id); upper = id
	tree.set("parameters/uspeed/scale", speed)
func hit() -> void: tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func attach(n: Node3D, bone: String, model_space := false) -> void:
	var ba := BoneAttachment3D.new(); skel.add_child(ba); ba.bone_name = bone
	if model_space: # gear is authored around the rest pose, facing -z
		n.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse() * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * n.transform
	ba.add_child(n)

func _gear(h: Dictionary, cloth: Color) -> void:
	var s := "_m" if h.skin == "male" else "_f"
	var put := func(id: String, bone: String):
		var g: MeshInstance3D = Assets.inst(id, cloth.lerp(Color(0.62, 0.60, 0.52), 0.72)); attach(g, bone, true); gear_nodes.append(g)
	put.call("vest" + s, "spine_03"); put.call("belt" + s, "pelvis"); put.call("pack" + s, "spine_03")
	for g in h.gear:
		if Assets.meshes.has(g + s): put.call(g + s, "Head")
	for sx in [1.0, -1.0]:
		var w := Node3D.new(); var m: MeshInstance3D = Assets.inst("wing", cloth); m.scale.x = sx; w.add_child(m)
		w.position = Vector3(0.10 * sx, 1.36 if h.skin == "male" else 1.30, 0.26); w.scale = Vector3.ONE * 0.001; w.visible = false
		attach(w, "spine_03", true); w.set_meta("rest", w.transform.basis.orthonormalized()); w.set_meta("side", sx); wings.append(w)

func set_weapon(id: String, tint := Color.WHITE) -> void:
	weapon_mesh.visible = id != ""
	if id == "": rocket_mesh.visible = false; return
	weapon_mesh.mesh = Assets.mesh(id); weapon_mesh.set_instance_shader_parameter("tint_a", tint)
	rocket_mesh.visible = id == "launcher"

func set_flash(c: Color) -> void:
	body.set_instance_shader_parameter("flash", c)
	for g in gear_nodes: g.set_instance_shader_parameter("flash", c)

func _physics_process(dt: float) -> void:
	upper_w = move_toward(upper_w, upper_goal, dt * 7.0)
	tree.set("parameters/mix/blend_amount", upper_w)
	if wing_t != wing_goal:
		wing_t = move_toward(wing_t, wing_goal, dt * 3.5)
		for w in wings:
			var k := ease(wing_t, 0.35); w.visible = wing_t > 0.01
			w.transform.basis = (w.get_meta("rest") as Basis) * Basis(Vector3.UP, (1.0 - k) * 1.35 * -float(w.get_meta("side"))) * Basis().scaled(Vector3.ONE * maxf(0.02, k * 1.12))
