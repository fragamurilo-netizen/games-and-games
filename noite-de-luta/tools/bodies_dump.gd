extends SceneTree
## Ferramenta local: grava a malha e os ossos dos dois corpos, quadro a quadro, para medir fora do jogo.
## -- --out=/tmp/d --parte=0/4 --pares=M77,M57,M120 [--so=chave_joelho] [--passo=0.2]
const Probe := preload("res://tools/ground_legs_probe.gd")
const Positions := preload("res://scripts/ui/fight2d/mat_positions.gd")
const Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")


class Loose extends Solid:
	func part(_a: Array, _b: PackedFloat32Array, _c: Array[Vector3], _s: Array, _d: Array[Vector2], _e: float, _q := Vector2i(-1, -1)) -> void:
		pass


var raw_too := false


func _raw(v: Variant) -> String:
	return Marshalls.raw_to_base64(v.to_byte_array())


func _beat(type: String, side: int, g: String, top: int, data: Dictionary) -> Dictionary:
	var out := {"r": 1, "t": 1.0, "type": type, "side": side, "pos": "chao", "g": g, "top": top, "cage": false, "dist": 1}
	out.merge(data, true)
	return out


func _initialize() -> void:
	var o := {"out": "/tmp/d", "parte": "0/1", "pares": "M77", "so": "", "passo": "0.2", "tipo": "fin,pos,troca,golpe"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var jobs: Array = []
	var kinds := String(o.tipo).split(",")
	if "fin" in kinds:
		for c: Array in Probe.CASES:
			if c[0] != "":
				jobs.append([c[0] + ("_t" if c[1] else "_b"), c[2], -1, c[0], c[1]])
	for g: String in ["guarda", "meia", "lateral", "montada", "costas"]:
		if "pos" in kinds:
			for n in (Positions.V[g] as Array).size() + (1 if g == "costas" else 0):
				jobs.append(["pos_%s%d" % [g, n], g, n, "", true])
		if "troca" in kinds:
			for h: String in ["guarda", "meia", "lateral", "montada", "costas"]:
				if h != g:
					jobs.append(["passa_%s_%s" % [g, h], g, 0, ">" + h, true])
			jobs.append(["raspa_%s" % g, g, 0, "<guarda", true])
		if "golpe" in kinds:
			for k: String in ["soco", "martelo", "cotovelada", "joelhada"]:
				jobs.append(["gnp_%s_%s" % [g, k], g, 0, "!" + k, true])
	raw_too = o.has("solto")
	var part := Vector2i(int(String(o.parte).get_slice("/", 0)), int(String(o.parte).get_slice("/", 1)))
	var w := GameWorld.new()
	w.rng.seed = 5
	for duo in String(o.pares).split(","):
		for n in jobs.size():
			if n % part.y != part.x or o.so != "" and String(jobs[n][0]) not in String(o.so).split("+"):
				continue
			await _case(w, duo, jobs[n], String(o.out), float(o.passo), n % 2)
	quit()


func _case(w: GameWorld, duo: String, job: Array, out: String, step: float, top: int) -> void:
	var a := FighterGenerator.make(w, duo.get_slice("x", 0), 74.0, 0, false, "BRA")
	var b := FighterGenerator.make(w, duo.get_slice("x", 1) if "x" in duo else duo, 74.0, 0, false, "USA")
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(640, 440)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view._floor.pinned = job[2]
	view.size = st.size
	if raw_too:
		view._floor._solid = Loose.new()
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st.add_beat(_beat("queda", top, job[1], top, {"td": "duas_pernas", "ok": true}))
	var data := {"nome": "%s %s" % [job[0], duo], "top": top, "u": [], "malha": [], "quadros": []}
	var landed := -1.0
	var sent := false
	var clock := 0.0
	var next := 0.0
	var ask := String(job[3])
	var last := 3.2 if ask != "" and ask[0] not in ["<", ">", "!"] else (1.8 if ask == "" else 2.2)
	while clock < 14.0:
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
		clock += 1.0 / 60.0
		if landed < 0.0:
			if st._act.is_empty() and clock > 0.5:
				landed = clock
			continue
		if ask != "" and not sent:
			if clock - landed < 1.0:
				continue
			sent = true
			landed = clock
			match ask[0]:
				">", "<":
					st.add_beat(_beat("passa" if ask[0] == ">" else "raspa", top if ask[0] == ">" else 1 - top, ask.substr(1), top if ask[0] == ">" else 1 - top, {}))
				"!":
					st.add_beat(_beat("gnp", top, job[1], top, {"gk": ask.substr(1), "hit": true, "dmg": 0.6, "z": "body" if ask == "!joelhada" else "head"}))
				_:
					st.add_beat(_beat("fin", top if job[4] else 1 - top, job[1], top, {"sub": ask, "lock": true}))
		var t := clock - landed
		if ask == "" and t < 1.0:
			continue
		if t < next:
			continue
		next = maxf(next, t) + step
		if t > last:
			break
		var shot := {"t": t, "k": view._floor._key, "e": view._floor._stage, "m": view._floor._u, "topo": view._floor._top, "ossos": [], "pontos": [], "postos": [], "coluna": []}
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var body: Human3D = fig.body
			if data.malha.size() <= i:
				data.u.append(view._floor._build[i].u)
				var parts := {}
				for m: MeshInstance3D in body.skel.get_children().filter(func(q: Node) -> bool: return q is MeshInstance3D):
					var tag := "corpo" if m == body.mesh_i else "cabeca" if m == body.head_mesh else "pano" if m == body.cloth_mesh else ""
					if tag == "":
						continue
					var arr := m.mesh.surface_get_arrays(0)
					var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
					var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
					parts[tag] = {"v": _raw(arr[Mesh.ARRAY_VERTEX]), "n": _raw(arr[Mesh.ARRAY_NORMAL]), "b": _raw(bones), "w": _raw(ws), "i": _raw(arr[Mesh.ARRAY_INDEX])}
				data.malha.append(parts)
			var flat := PackedFloat32Array()
			for q in body.skel.get_bone_count():
				var x: Transform3D = body.skel.global_transform * body.skel.get_bone_global_pose(q) * body._inv[q]
				for c: Vector3 in [x.basis.x, x.basis.y, x.basis.z, x.origin]:
					flat.append_array([c.x, c.y, c.z])
			shot.ossos.append(_raw(flat))
			var line: Array = view._floor.spine[i]
			shot.coluna.append(_raw(PackedVector3Array([line[0], line[1], view._floor.gaze[i]])))
			shot.postos.append(_raw(view._floor.shown[i]))
			shot.pontos.append(_raw(view._free[i].points if not (view._free[i] as Dictionary).is_empty() else view._floor.shown[i]))
		data.quadros.append(shot)
	var f := FileAccess.open("%s/%s_%s.json" % [out, job[0], duo], FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	view.queue_free()
	await process_frame
