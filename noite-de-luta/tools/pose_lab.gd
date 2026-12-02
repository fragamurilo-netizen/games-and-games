extends SceneTree
## Bancada das cenas de chão: desenha cada cena de SubScenes em alguns instantes, com régua em U,
## sem molas nem câmera. Serve para acertar as poses das finalizações antes de ver no jogo.
## xvfb-run -a -s "-screen 0 2400x2400x24" godot --path . --resolution 2200x2200 --script res://tools/pose_lab.gd -- --out=/tmp/lab.png [--only=mata_leao,armbar_t] [--ps=0.15,0.35,0.7,1.0] [--u=30] [--fem] [--from=meia]


class Board extends Control:
	var rigs: Array = []
	var tiles: Array = []  # {key, p, ev}
	var U := 30.0
	var cols := 4
	var tw := 460.0
	var th := 300.0

	func _draw() -> void:
		var font := get_theme_default_font()
		for i in tiles.size():
			var t: Dictionary = tiles[i]
			var o := Vector2(4 + (i % cols) * (tw + 4), 4 + (i / cols) * (th + 4))
			draw_rect(Rect2(o, Vector2(tw, th)), Color("#2A2C33"))
			var gy := o.y + th - 34.0
			var ox := o.x + tw * 0.6
			for k in range(-8, 8):
				var x := ox + k * U
				if x < o.x or x > o.x + tw:
					continue
				draw_line(Vector2(x, o.y), Vector2(x, gy), Color(1, 1, 1, 0.12 if k != 0 else 0.4), 1.0)
				draw_string(font, Vector2(x + 2, gy + 14), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.5))
			for k in range(0, 8):
				draw_line(Vector2(o.x, gy - k * U), Vector2(o.x + tw, gy - k * U), Color(1, 1, 1, 0.1 if k > 0 else 0.6), 1.0)
			draw_string(font, o + Vector2(6, 16), "%s  p=%.2f" % [String(t["key"]), float(t["p"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#FFCF0D"))
			var ev: Dictionary = t["ev"]
			var who := {"B": rigs[0], "T": rigs[1]}
			for role: String in ["B", "T"]:
				var r: Rig2D = who[role]
				var pose: Dictionary = (ev[role] as Dictionary).duplicate()
				r.px = float(pose["px"])
				r.dir = float(pose["f"])
				r.pose = pose
				r.plant = false
				r.hold = {"nl": 0.0, "fl": 0.0}
				r.swing = {"nl": float(pose.get("sw_nl", 0.0)), "fl": float(pose.get("sw_fl", 0.0))}
			var ref := SubScenes.support_ref(who)
			SubScenes.support(who, ev.get("on", []), ev.get("lean", []), ref)
			SubScenes.apply_grabs(who, ev.get("grab", []), float(t["p"]), 1.0, 1.0)
			SubScenes.support(who, ev.get("on", []), ev.get("lean", []), ref)
			var solved := {"B": (who["B"] as Rig2D).pose.duplicate(), "T": (who["T"] as Rig2D).pose.duplicate()}
			for role: String in ["B", "T"]:
				solved[role]["px"] = ev[role]["px"]
				solved[role]["f"] = ev[role]["f"]
			ev = {"B": solved["B"], "T": solved["T"], "draw": ev["draw"]}
			var plan: Array = ev["draw"]
			for st: Array in plan:
				var r: Rig2D = who[String(st[0])]
				# o rig guarda um estado só: repõe a pose antes de cada passada
				var pose: Dictionary = ev[String(st[0])]
				r.px = float(pose["px"])
				r.dir = float(pose["f"])
				r.pose = pose
				r.draw(self, ox, gy + float(pose.get("zz", 0.0)) * U * 0.35, U, int(st[1]))


func _initialize() -> void:
	var out := "/tmp/lab.png"
	var only := ""
	var ps := [0.15, 0.35, 0.7, 1.0]
	var u := 30.0
	var fem := false
	var cols_arg := 0
	var from_g := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--ps="):
			ps = []
			for part in a.substr(5).split(","):
				ps.append(float(part))
		elif a.begins_with("--u="):
			u = float(a.substr(4))
		elif a.begins_with("--cols="):
			cols_arg = int(a.substr(7))
		elif a == "--fem":
			fem = true
		elif a.begins_with("--from="):
			from_g = a.substr(7)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 5
	var div := "F57" if fem else "M77"
	var fa := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(6000, 6000)
	root.add_child(bg)
	var board := Board.new()
	board.rigs = st.rigs
	# Tons bem diferentes, para saber de quem é cada braço e perna no embolado.
	(st.rigs[0] as Rig2D).skin = Color("#E2B48E")
	(st.rigs[1] as Rig2D).skin = Color("#7A4A2C")
	(st.rigs[0] as Rig2D).shorts = Color("#1F4FA8")
	(st.rigs[1] as Rig2D).shorts = Color("#D9A521")
	board.U = u
	board.cols = cols_arg if cols_arg > 0 else ps.size()
	board.tw = u * 13.0
	board.th = u * 8.0 + 40.0
	var keys: Array = SubScenes.all().keys()
	if only != "":
		keys = Array(only.split(","))
	for k: String in keys:
		for p: float in ps:
			board.tiles.append({"key": k, "p": p, "ev": SubScenes.eval(k, p, from_g if from_g != "" else String((SubScenes.all()[k] as Dictionary)["g"]), true)})
	var W := int(4 + board.cols * (board.tw + 4))
	var H := int(4 + ceil(float(board.tiles.size()) / board.cols) * (board.th + 4))
	board.size = Vector2(W, H)
	root.add_child(board)
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image().get_region(Rect2i(0, 0, mini(W, root.size.x), mini(H, root.size.y)))
	img.save_png(out)
	print("ok ", out, " ", W, "x", H, " cenas=", keys.size())
	quit()
