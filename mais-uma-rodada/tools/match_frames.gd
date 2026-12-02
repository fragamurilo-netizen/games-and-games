extends SceneTree
## Quadros da partida 2D durante os lances encenados (revisão do movimento dos jogadores).
##   xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/match_frames.gd -- --out=DIR [--n=24] [--every=6]


func _initialize() -> void:
	process_frame.connect(func():
		var r: Node = load("res://tools/match_frames_runner.gd").new()
		for a in OS.get_cmdline_user_args():
			var kv := a.trim_prefix("--").split("=")
			if kv.size() == 2:
				r.set("opt_" + kv[0], kv[1])
		root.add_child(r), CONNECT_ONE_SHOT)
