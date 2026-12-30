extends Node
## Dev tool: plays full matches with an AI in every body and logs what happens. -- sim=<time scale> [seed=] [shots=t1,t2] [limit=s]
var args := {}
var b: Battle
var t0 := 0
var next := 0.0
var shots: Array = []
var frames := 0
var ft := 0.0
var goals := {}
func _ready() -> void:
	Engine.time_scale = float(args.sim); Engine.physics_ticks_per_second = int(60 * maxf(1.0, float(args.sim))); Engine.max_physics_steps_per_frame = 64; b = Battle.new(); add_child(b); b.feed.connect(func(t, _c): print("PRINT %6.1f feed %s  alive %d" % [b.clock, t, b.alive])); b.banner.connect(func(a, s): print("PRINT %6.1f banner %s | %s" % [b.clock, a, s])); b.finished.connect(func(w, p): print("PRINT %6.1f FINISHED win=%s place=%d" % [b.clock, w, p]); _sum(); if not args.has("full"): get_tree().quit())
	if args.has("shots"): for s in args.shots.split(","): shots.append(float(s))
	b.fast = float(args.get("fast", "1")); await b.start({auto = true, seed = args.get("seed", "1")}); if DisplayServer.get_name() == "headless": for f in G.fighters: f.rig.tree.active = false; f.rig.mod.active = false
	t0 = Time.get_ticks_msec()
func _sum() -> void: for f in G.fighters: print("PRINT  ", f.display, " ", f.ctl.kind if f.ctl is BotBrain else "player", " alive ", snappedf(f.alive_time, 1), " at ", Vector3i(f.global_position), " elims ", f.elims, " dmg ", int(f.damage_done), " built ", f.placed, " goals ", goals.get(f, {}))
func _process(dt: float) -> void:
	if not b or not b.ready_ok: return
	frames += 1; ft += dt / Engine.time_scale
	if not shots.is_empty() and b.clock >= shots[0]: var n: float = shots.pop_front(); await _snap(n); print("PRINT shot ", n); if shots.is_empty() and args.has("quit"): _sum(); get_tree().quit()
	if b.clock > next:
		next += 1.0; for f in G.fighters: var br: BotBrain = f.ctl if f.ctl is BotBrain else f.ctl.auto; var g: Dictionary = goals.get_or_add(f, {}); if f.alive(): var k := br.goal + ("*" if br.stuck > 0.5 else "") if f.state < 4 else "air"; g[k] = g.get(k, 0) + 1
		if int(next) % 30 == 0: print("PRINT %6.1f fps %.0f shards %d alive %d pieces %d" % [b.clock, frames / maxf(ft, 0.01), b.world.shards.size(), b.alive, G.structures.pieces.size()]); frames = 0; ft = 0.0
	if args.has("full") and b.alive <= 1: print("PRINT %6.1f LAST" % b.clock); _sum(); get_tree().quit()
	if b.clock > float(args.get("limit", "700")): print("PRINT time limit"); _sum(); get_tree().quit()
func _snap(n: float) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/sim_%03d.png" % int(n))
