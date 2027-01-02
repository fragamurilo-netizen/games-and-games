extends SceneTree
## xvfb-run godot --fixed-fps 60 --path . --script res://tools/clinch_sheet.gd -- [--pegada=dividida,nuca] [--t=2] [--cameras=0,1,2] [--par=a,b] [--div=M77] [--div2=] [--lance=joelhada] [--grade] --out=folha.png
## As pegadas do clinch em volume (`clinch_positions.gd`) por câmeras soltas, para conferir de perto o encaixe dos dois.
## Uma linha por pegada e instante. `--lance=` solta esse golpe a partir da pegada e lê `--t` em fração do golpe.
## `--quem=1` faz o outro bater, `--zona=body` muda o alvo e `--errou` faz o golpe passar.

const W := 460
const H := 400
const ALL := ["dividida", "cintura", "cabeca_braco", "nuca", "colar", "grade_dupla", "grade_cabeca", "grade_perna", "grade_quadro"]
const GRIPS := {"dividida": "braco", "cintura": "cintura", "cabeca_braco": "cintura", "nuca": "nuca", "colar": "braco", "grade_dupla": "grade", "grade_cabeca": "grade", "grade_perna": "grade", "grade_quadro": "grade"}


func _beat(type: String, side: int, name: String, data: Dictionary) -> Dictionary:
	var out := {"r": 1, "t": 1.0, "type": type, "side": side, "pos": "clinch", "g": "", "top": -1, "cage": name.begins_with("grade"), "dist": 1, "control": 0, "grip": GRIPS[name]}
	out.merge(data, true)
	return out


## Uma linha com os números do encaixe: distância dos pescoços, braço esticado, palma até a pele e joelhos.
var detail := false


static func _at(turn: Basis, v: Vector3, u: float) -> String:
	var w := turn * v / u
	return "(%.2f %.2f %.2f)" % [w.x, w.y, w.z]


func _measure(view: FightView3D, name: String) -> void:
	var both: Array = view._tie.shown
	var units := [view._tie._build[0].u, view._tie._build[1].u]
	var Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")
	var out := "%-13s pescoços %.2f x %.2f  espaço %.2f/%.2f " % [name, absf(both[0][1].x - both[1][1].x) / units[0], absf(both[0][1].z - both[1][1].z) / units[0], view._tie._room[0].length(), view._tie._room[1].length()]
	for i in 2:
		var full := Solid._full(both[i], units[i], view._tie.gaze[i], view._tie.spine[i])
		var foe := Solid._full(both[1 - i], units[1 - i], view._tie.gaze[1 - i], view._tie.spine[1 - i])
		out += " |%s " % "TB"[i if view._tie._top == 0 else 1 - i]
		for s in 2:
			var arm: PackedFloat32Array = view._tie._build[i].arm
			var gap := 9.0
			for n in Solid.PARTS:
				var c := Solid.CAPS[n]
				var near := Geometry3D.get_closest_points_between_segments(full[7 + s], full[22 + s], foe[c.x], foe[c.y])
				gap = minf(gap, near[0].distance_to(near[1]) / units[i] - lerpf(view._tie._solid.girth[1 - i][n].x, view._tie._solid.girth[1 - i][n].y, Solid._along(near[1], foe[c.x], foe[c.y])) - 0.19)
			var ask: PackedVector3Array = view._tie._solid._asked[i]
			if detail:
				var turn := Basis(Vector3.UP, view._tie._yaw).transposed()
				print("   %s%d pedido %d%% ombro%s cotovelo %s punho %s -> cotovelo %s punho %s | pescoço do outro %s" % ["TB"[i if view._tie._top == 0 else 1 - i], s, 100.0 * ask[3 + s].distance_to(ask[7 + s]) / (arm[0] + arm[1]), _at(turn, ask[3 + s] - ask[1], units[i]), _at(turn, ask[5 + s] - ask[1], units[i]), _at(turn, ask[7 + s] - ask[1], units[i]), _at(turn, full[5 + s] - full[1], units[i]), _at(turn, full[7 + s] - full[1], units[i]), _at(turn, foe[1] - full[1], units[i])])
			out += "braço %d%% palma %+.0fcm " % [100.0 * full[3 + s].distance_to(full[7 + s]) / (arm[0] + arm[1]), gap * 21.5]
		out += "joelhos %.0f/%.0f" % [rad_to_deg((full[11] - full[9]).angle_to(full[13] - full[11])), rad_to_deg((full[12] - full[10]).angle_to(full[14] - full[12]))]
	print(out)


func _initialize() -> void:
	var names := PackedStringArray(ALL)
	var times := PackedFloat64Array([1.6])
	var pair := PackedStringArray(["wrestling", "muay_thai"])
	var path := "/tmp/clinch.png"
	var cams := [0, 1, 2]
	var div := "M77"
	var div2 := ""
	var act := ""
	var who := 0
	var zone := ""
	var hit := true
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--pegada="):
			names = v.split(",")
		elif a.begins_with("--t="):
			times = v.split_floats(",")
		elif a.begins_with("--par="):
			pair = v.split(",")
		elif a.begins_with("--cameras="):
			cams = Array(v.split(",")).map(func(n: String) -> int: return int(n))
		elif a.begins_with("--div="):
			div = v
		elif a.begins_with("--div2="):
			div2 = v
		elif a.begins_with("--lance="):
			act = v
		elif a.begins_with("--quem="):
			who = int(v)
		elif a.begins_with("--zona="):
			zone = v
		elif a == "--detalhe":
			detail = true
		elif a == "--errou":
			hit = false
		elif a.begins_with("--out="):
			path = v
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	AppSettings.fight_quality = 1
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div2 if div2 != "" else div, 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var shots: Array[Image] = []
	# Sem desenhar enquanto a luta anda até a pegada: só as fotos precisam da tela (roda com --fixed-fps 60).
	await process_frame
	RenderingServer.render_loop_enabled = false
	for name in names:
		var warm := false
		var st := FightStage2D.new()
		st.setup(w, fa, fb)
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		st.size = Vector2(W, H)
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view._tie.pin = name
		view.size = Vector2(W, H)
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		if name.begins_with("grade"):
			(st.rigs[0] as Rig2D).px = st.bounds - 3.4
			(st.rigs[1] as Rig2D).px = st.bounds - 0.6
			st._cx = st.bounds - 2.0
		st.add_beat(_beat("clinch", 0, name, {}))
		var clock := 0.0
		var held := -1.0
		var sent := false
		var next := 0
		while next < times.size() and clock < 12.0:
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
			clock += 1.0 / 60.0
			if held < 0.0:
				if view._tie.weight >= 1.0:
					held = clock
				continue
			if act != "":
				if not sent:
					if clock - held < 1.3:
						continue
					sent = true
					var data := {"k": act, "hit": hit, "dmg": 0.6}
					data.z = zone if zone != "" else ("body" if act.begins_with("joelhada") else "head")
					st.add_beat(_beat("golpe", who, name, data))
				if String(st._act.get("type", "")) != "golpe" or float(st._act.p) < times[next]:
					continue
			elif clock - held < times[next]:
				continue
			next += 1
			_measure(view, name)
			var mid := Vector3.ZERO
			for n in 2:
				mid += (view._figs[n].spots[0] as PackedVector3Array)[1] * 0.5
			mid.y = 3.2
			for node: Node in view.find_children("*", "Node3D", true, false):
				if view._ref_fig.values().has(node):
					(node as Node3D).visible = false
			view._hud.visible = false
			view._cam.fov = 26.0
			for n: int in cams:
				var c: Vector3 = [Vector3(0.0, 1.0, 17.0), Vector3(11.5, 3.0, 11.5), Vector3(0.0, 1.0, -17.0), Vector3(-11.5, 3.0, 11.5), Vector3(0.0, 16.0, 0.4)][n]
				view._cam.look_at_from_position(mid + c, mid, Vector3.UP if n != 4 else Vector3.FORWARD)
				RenderingServer.render_loop_enabled = true
				if not warm:
					# A primeira leitura depois de andar sem desenhar sai preta.
					warm = true
					for k in 3:
						await process_frame
				await process_frame
				await process_frame
				RenderingServer.render_loop_enabled = false
				var im := root.get_texture().get_image().get_region(Rect2i(0, 0, W, H))
				im.convert(Image.FORMAT_RGB8)
				shots.append(im)
		view.queue_free()
		await process_frame
	var cols := cams.size() * (times.size() if act != "" else 1)
	var sheet := Image.create(cols * (W + 4), ceili(shots.size() / float(cols)) * (H + 4), false, Image.FORMAT_RGB8)
	for n in shots.size():
		sheet.blit_rect(shots[n], Rect2i(0, 0, W, H), Vector2i((n % cols) * (W + 4), (n / cols) * (H + 4)))
	sheet.save_png(path)
	quit()
