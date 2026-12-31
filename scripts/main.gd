extends Node
## Entry point. Dev flags after `--`: view=<glb set>, see scripts/tools/viewer.gd.
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("view"):
		var v = load("res://scripts/tools/viewer.gd").new()
		v.args = args
		add_child(v)
	elif args.has("chars"):
		var v = load("res://scripts/tools/char_view.gd").new()
		v.args = args
		add_child(v)
	elif args.has("fly"):
		var v = load("res://scripts/tools/fly.gd").new()
		v.args = args
		add_child(v)
	elif args.has("sim"):
		var v = load("res://scripts/tools/sim.gd").new()
		v.args = args
		add_child(v)
	elif args.has("uitest"):
		add_child(load("res://scripts/tools/uitest.gd").new())
	elif args.has("perf"):
		var v = load("res://scripts/tools/perf.gd").new()
		v.args = args
		add_child(v)
	elif args.has("tour"):
		var v = load("res://scripts/tools/tour.gd").new()
		v.args = args
		add_child(v)
	else:
		var g := Game.new()
		g.opts = args
		add_child(g)
