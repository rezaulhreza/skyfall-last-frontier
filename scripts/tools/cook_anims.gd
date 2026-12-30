extends SceneTree
## Builds one rotation-only AnimationLibrary from the CC0 source clips, so it fits every body on the shared rig.
## godot --headless --path . -s scripts/tools/cook_anims.gd
const DIR := "art/third_party/anim/"
# output name -> [file, clip ("" = first), loop]
const CLIPS := {
	idle = ["UAL1_Standard", "Idle_Loop", true], walk = ["UAL1_Standard", "Walk_Loop", true], jog = ["UAL1_Standard", "Jog_Fwd_Loop", true], sprint = ["UAL1_Standard", "Sprint_Loop", true],
	crouch_idle = ["UAL1_Standard", "Crouch_Idle_Loop", true], crouch_walk = ["UAL1_Standard", "Crouch_Fwd_Loop", true],
	jump_start = ["UAL1_Standard", "Jump_Start", false], jump_loop = ["UAL1_Standard", "Jump_Loop", true], jump_land = ["UAL1_Standard", "Jump_Land", false],
	swim_fwd = ["UAL1_Standard", "Swim_Fwd_Loop", true], swim_idle = ["UAL1_Standard", "Swim_Idle_Loop", true], roll = ["UAL1_Standard", "Roll", false],
	hit_chest = ["UAL1_Standard", "Hit_Chest", false], hit_head = ["UAL1_Standard", "Hit_Head", false], death_a = ["UAL1_Standard", "Death01", false], dance = ["UAL1_Standard", "Dance_Loop", true], interact = ["UAL1_Standard", "Interact", false],
	slide_start = ["UAL2_Standard", "Slide_Start", false], slide = ["UAL2_Standard", "Slide_Loop", true], slide_exit = ["UAL2_Standard", "Slide_Exit", false],
	climb = ["UAL2_Standard", "ClimbUp_1m", false], throw = ["UAL2_Standard", "OverhandThrow", false], chop = ["UAL2_Standard", "TreeChopping_Loop", true], consume = ["UAL2_Standard", "Consume", false], fold_arms = ["UAL2_Standard", "Idle_FoldArms_Loop", true], knockback = ["UAL2_Standard", "Hit_Knockback", false],
	rifle_idle = ["rifle-idle", "", true], rifle_walk = ["rifle-walk", "", true], rifle_run = ["rifle-run", "", true], rifle_fire = ["rifle-fire", "", false], rifle_reload = ["rifle-reload", "", false],
	glide = ["glide", "", true], freefall = ["freefall", "", true], grenade = ["grenade-throw", "", false], mining = ["mining", "", true], strafe_l = ["strafe-left", "", true], strafe_r = ["strafe-right", "", true], back = ["walk-backwards", "", true],
	victory = ["victory", "", false], fist_pump = ["victory-fist-pump", "", false], charleston = ["dance-charleston", "", true], arm_pump = ["dance-arm-pump", "", true], cheer = ["cheer-two-arms", "", false], death_b = ["death-b", "", false], death_c = ["death-c", "", false], hang = ["ledge-hang", "", true], rope = ["rope-hang", "", true], salute = ["salute", "", false],
}
func _init() -> void:
	var lib := AnimationLibrary.new()
	var cache := {}
	for id in CLIPS:
		var c: Array = CLIPS[id]
		if not cache.has(c[0]):
			var doc := GLTFDocument.new(); var st := GLTFState.new()
			if doc.append_from_file(ProjectSettings.globalize_path("res://") + DIR + c[0] + ".glb", st) != OK: push_error("missing " + c[0]); continue
			cache[c[0]] = doc.generate_scene(st)
		var root: Node = cache[c[0]]
		var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var src: Animation = ap.get_animation(ap.get_animation_list()[0] if c[1] == "" else c[1])
		var a := Animation.new(); a.length = src.length; a.step = src.step; a.loop_mode = Animation.LOOP_LINEAR if c[2] else Animation.LOOP_NONE
		var pel_h := sk.get_bone_global_rest(sk.find_bone("pelvis")).origin.y
		for t in src.get_track_count():
			var bone := String(src.track_get_path(t).get_concatenated_subnames())
			if bone == "head": bone = "Head"
			if bone == "root" or bone.contains("leaf") or bone.is_empty(): continue
			var ty := src.track_get_type(t)
			if ty == Animation.TYPE_ROTATION_3D:
				var n := a.add_track(ty); a.track_set_path(n, "Skeleton3D:" + bone)
				for k in src.track_get_key_count(t): a.rotation_track_insert_key(n, src.track_get_key_time(t, k), src.track_get_key_value(t, k))
			elif ty == Animation.TYPE_POSITION_3D and bone == "pelvis": # store hip travel relative to hip height; applied by the rig
				var n := a.add_track(ty); a.track_set_path(n, "Skeleton3D:" + bone)
				var first: Vector3 = src.track_get_key_value(t, 0)
				for k in src.track_get_key_count(t):
					var v: Vector3 = src.track_get_key_value(t, k)
					if c[2]: v.x -= first.x; v.y -= first.y - 0.03 # root space: z is height
					a.position_track_insert_key(n, src.track_get_key_time(t, k), v * (0.93 / pel_h) )
		a.optimize(0.002, 0.002)
		a.compress()
		lib.add_animation(id, a)
		print("%s %.2fs tracks %d hip %.2f" % [id, a.length, a.get_track_count(), pel_h])
	print("saved ", ResourceSaver.save(lib, "res://assets/anim/library.res", ResourceSaver.FLAG_COMPRESS))
	quit()
