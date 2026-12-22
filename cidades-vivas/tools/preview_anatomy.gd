extends Node
## Vitrine da anatomia: gente de todas as idades e corpos lado a lado, de frente, de lado e de
## perto, para conferir o visual (fotos em PNG).
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_anatomy --out=/tmp/anatomia
## Opções: --cabelo=careca (troca o corte de todos, para ver a cabeça), --so=corpo|rosto|cabeca|maos|ficha (só uma parte), --quem=5,6 (monta só essas pessoas;
## com cabeca e ficha: cada uma sozinha, em vários ângulos), --pose=em_pe (pose de todos),
## --roupa=intima (adultos só de roupa de baixo, para conferir o corpo; menores ficam vestidos)

var _out := "/tmp/anatomia"
var _only := ""
var _pose := "em_pe"
var _who: Array = []
var _strip := ""
var _hair := ""
var _expr := ""

const ROW := [
	{"nome": "bebê", "sexo": "m", "idade": 1, "peso": 0.4, "blusa": "camiseta", "cor_blusa": "#f5cba7", "calca": "short", "cor_calca": "#5dade2", "cabelo": "curto", "cabelo_cor": "#7a5232", "pele": "#e8bfa0"},
	{"nome": "criança", "sexo": "f", "idade": 6, "peso": 0.35, "blusa": "camiseta", "cor_blusa": "#f1948a", "calca": "short", "cor_calca": "#1f618d", "cabelo": "rabo", "cabelo_cor": "#3d2a1d", "pele": "#c68a63"},
	{"nome": "menino", "sexo": "m", "idade": 11, "peso": 0.3, "blusa": "camiseta", "cor_blusa": "#ffffff", "calca": "bermuda", "cor_calca": "#1f3a5f", "cabelo": "cacheado_curto", "cabelo_cor": "#1b1410", "pele": "#7a4b31"},
	{"nome": "adolescente", "sexo": "f", "idade": 15, "peso": 0.33, "blusa": "camiseta", "cor_blusa": "#76d7c4", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cabelo": "longo", "cabelo_cor": "#2b1d15", "pele": "#dcae8a"},
	{"nome": "rapaz magro", "sexo": "m", "idade": 22, "calcado": "chinelo", "cor_calcado": "#2e86c1", "peso": 0.12, "musculo": 0.35, "blusa": "regata", "cor_blusa": "#f7dc6f", "calca": "short", "cor_calca": "#e74c3c", "cabelo": "raspado", "cabelo_cor": "#1b1410", "pele": "#4a2c1d"},
	{"nome": "forte", "sexo": "m", "idade": 29, "pelos": 0.85, "calcado": "descalco", "peso": 0.22, "musculo": 0.9, "blusa": "nenhuma", "calca": "bermuda", "cor_calca": "#283747", "cabelo": "militar", "cabelo_cor": "#2b1d15", "pele": "#c68a63", "barba": "rala"},
	{"nome": "mulher", "sexo": "f", "idade": 31, "peso": 0.38, "blusa": "regata", "cor_blusa": "#16a085", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cabelo": "longo", "cabelo_cor": "#7a5232", "pele": "#f0c9a8"},
	{"nome": "mulher gorda", "sexo": "f", "idade": 44, "peso": 0.82, "blusa": "camiseta", "cor_blusa": "#8e44ad", "calca": "calca_social", "cor_calca": "#1c2833", "cabelo": "cacheado", "cabelo_cor": "#1b1410", "pele": "#94603f"},
	{"nome": "homem gordo", "sexo": "m", "idade": 52, "peso": 0.85, "musculo": 0.35, "blusa": "camisa_polo", "cor_blusa": "#ecf0f1", "calca": "bermuda", "cor_calca": "#d5c4a1", "cabelo": "careca", "cabelo_cor": "#b8b4ad", "barba": "bigode", "pele": "#b0754f"},
	{"nome": "executiva", "sexo": "f", "idade": 38, "calcado": "salto", "peso": 0.3, "blusa": "blusa_social", "cor_blusa": "#fdebd0", "calca": "saia_social", "cor_calca": "#1c2833", "cabelo": "coque", "cabelo_cor": "#1b1410", "pele": "#603a25"},
	{"nome": "policial", "sexo": "m", "idade": 34, "calcado": "coturno", "peso": 0.35, "musculo": 0.7, "blusa": "farda", "cor_blusa": "#3c4a5c", "calca": "calca_social", "cor_calca": "#2a3442", "cor_calcado": "#0f0f0f", "cabelo": "militar", "cabelo_cor": "#2b1d15", "chapeu": "boina", "cinto": true, "pele": "#d9a582"},
	{"nome": "grávida", "sexo": "f", "idade": 27, "peso": 0.42, "blusa": "camiseta", "cor_blusa": "#f5cba7", "calca": "calca_jeans", "cor_calca": "#5d6d7e", "cabelo": "medio", "cabelo_cor": "#5a3c26", "pele": "#e8bfa0", "corpo": {"gravidez": 0.85}},
	{"nome": "idoso", "sexo": "m", "idade": 81, "calcado": "sapato", "cor_calcado": "#3b2416", "peso": 0.4, "musculo": 0.2, "blusa": "camisa", "cor_blusa": "#a9cce3", "calca": "calca_social", "cor_calca": "#4d5656", "cabelo": "curto", "cabelo_cor": "#dcdad6", "pele": "#e8bfa0"},
	{"nome": "idosa", "sexo": "f", "idade": 76, "peso": 0.55, "musculo": 0.12, "blusa": "camisa", "cor_blusa": "#d6eaf8", "calca": "calca_social", "cor_calca": "#4d5656", "cabelo": "chanel", "cabelo_cor": "#b8b4ad", "pele": "#c68a63"},
]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--so="):
			_only = a.substr(5)
		elif a.begins_with("--quem="):
			_who = []
			for t in a.substr(7).split(","):
				_who.append(int(t))
		elif a.begins_with("--pose="):
			_pose = a.substr(7)
		elif a.begins_with("--roupa="):
			_strip = a.substr(8)
		elif a.begins_with("--cabelo="):
			_hair = a.substr(9)
		elif a.begins_with("--expr="):
			_expr = a.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 10.5
	world.add_child(sky)
	# foto de perto: a sombra do sol do jogo cobre 140 m e fica em blocos no rosto
	for ch in sky.get_children():
		if ch is DirectionalLight3D:
			var dl := ch as DirectionalLight3D
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			dl.directional_shadow_max_distance = 14.0
			dl.shadow_bias = 0.02
			dl.shadow_normal_bias = 0.6
			dl.shadow_blur = 1.5
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = Mats.surface("calcada")
	world.add_child(ground)
	# luz de estúdio: acompanha a câmera para o rosto não ficar na sombra
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.55
	fill.shadow_enabled = false
	world.add_child(fill)
	HumanBuilder.warm_up()
	var t0 := Time.get_ticks_msec()
	var anims: Array = []
	var nodes: Array = []
	var x := 0.0
	var xs: Array = []
	var ids: Array = _who.duplicate()
	if ids.is_empty():
		for i in ROW.size():
			ids.append(i)
	var heights: Array = []
	for i: int in ids:
		var p: Dictionary = ROW[i].duplicate(true)
		if not p.has("altura"):
			p["altura"] = Anatomy.height_for(p["sexo"], float(p["idade"]), 0.0)
		if _hair != "":
			p["cabelo"] = _hair
		if _strip == "intima" and int(p["idade"]) >= 18:
			p["blusa"] = "nenhuma"
			p["calca"] = "nenhuma"
			p["calcado"] = "descalco"
			p.erase("chapeu")
			p.erase("cinto")
		var n := HumanBuilder.instantiate(p)
		var w := 0.32 + float(p["altura"]) * 0.18 + float(p.get("peso", 0.4)) * 0.25
		x += w * 0.5
		n.position = Vector3(x, 0, 0)
		xs.append(x)
		heights.append(float(p["altura"]))
		x += w * 0.5
		world.add_child(n)
		nodes.append(n)
		var an := HumanAnimator.new()
		an.setup(n.get_node("esqueleto"), n.get_meta("j"), i * 37)
		an.set_pose(_pose, 0.01)
		anims.append(an)
	print("%d pessoas em %d ms" % [ids.size(), Time.get_ticks_msec() - t0])
	var mid := x * 0.5
	for an: HumanAnimator in anims:
		if _expr == "punho":
			an.aiming = true
		elif _expr == "sorriso":
			an.smile = 1.0
		elif _expr == "falando":
			an.talking = true
	for k in 12:
		for an: HumanAnimator in anims:
			if _expr == "piscar" and k == 11:
				an._blink_in = 0.0
				an._blink_t = 0.08 - 1.0 / 30.0
			an.update(1.0 / 30.0)
		await get_tree().process_frame
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	cam.current = true
	_fill = fill
	if _only == "" or _only == "corpo":
		# grupos de 5, de frente, de lado e de 3/4
		var gi := 0
		var i0 := 0
		while i0 < xs.size():
			var i1 := mini(i0 + 4, xs.size() - 1)
			var cx := (float(xs[i0]) + float(xs[i1])) * 0.5
			var span := float(xs[i1]) - float(xs[i0]) + 0.9
			var sz := maxf(span * 9.0 / 16.0, 2.05)
			_aim(cam, Vector3(cx, 0.95, 0), Vector3(0, 0.0, 1.0), sz)
			await _shot("%s/frente_%d.png" % [_out, gi])
			_aim(cam, Vector3(cx, 0.95, 0), Vector3(0.6, 0.35, 1.0), sz)
			await _shot("%s/tres_quartos_%d.png" % [_out, gi])
			_aim(cam, Vector3(cx, 0.95, 0), Vector3(-0.5, 0.15, -1.0), sz)
			await _shot("%s/costas_%d.png" % [_out, gi])
			i0 += 5
			gi += 1
	if _only == "" or _only == "rosto":
		for k in nodes.size():
			_aim(cam, Vector3(xs[k], float(heights[k]) * 0.92, 0), Vector3(0.35, 0.1, 1.0), 0.42)
			await _shot("%s/rosto_%d.png" % [_out, ids[k]])
	if _only == "cabeca" or _only == "ficha":
		if OS.get_cmdline_user_args().has("--sem_lod"):
			get_viewport().mesh_lod_threshold = 0.0
		for k in nodes.size():
			for q in nodes.size():
				(nodes[q] as Node3D).visible = q == k
			var hgt: float = heights[k]
			var at := Vector3(xs[k], hgt * 0.935, 0.01)
			var views := {"frente": Vector3(0, 0.05, 1), "tq": Vector3(0.7, 0.1, 1), "lado": Vector3(1, 0.02, 0)}
			if _only == "cabeca":
				views["baixo"] = Vector3(0.3, -0.6, 1)
				views["costas"] = Vector3(-0.5, 0.2, -1)
			for v: String in views:
				_aim(cam, at, views[v], 0.3 * hgt / 1.7 + 0.06)
				await _shot("%s/cab_%d_%s.png" % [_out, ids[k], v])
			if _only == "ficha":
				_aim(cam, Vector3(xs[k], hgt * 0.5, 0), Vector3(0.25, 0.1, 1.0), hgt * 1.12)
				await _shot("%s/corpo_%d_frente.png" % [_out, ids[k]])
				_aim(cam, Vector3(xs[k], hgt * 0.5, 0), Vector3(-0.7, 0.15, -1.0), hgt * 1.12)
				await _shot("%s/corpo_%d_costas.png" % [_out, ids[k]])
				_aim(cam, Vector3(xs[k], hgt * 0.72, 0), Vector3(0.5, 0.15, 1.0), hgt * 0.5)
				await _shot("%s/busto_%d.png" % [_out, ids[k]])
		for q in nodes.size():
			(nodes[q] as Node3D).visible = true
	if _only == "maos":
		for k in nodes.size():
			var hgt: float = heights[k]
			var jj: Dictionary = (nodes[k] as Node3D).get_meta("j")
			var wr: Vector3 = HumanBuilder.joint_positions(jj)[HumanBuilder.MAO_E]
			_aim(cam, Vector3(xs[k], 0, 0) + wr + Vector3(0, -0.07 * hgt / 1.7, 0), Vector3(1.0, 0.1, 0.5), 0.3)
			await _shot("%s/mao_%d_fora.png" % [_out, ids[k]])
			_aim(cam, Vector3(xs[k], 0, 0) + wr + Vector3(0, -0.07 * hgt / 1.7, 0), Vector3(0.2, 0.1, 1.0), 0.3)
			await _shot("%s/mao_%d_frente.png" % [_out, ids[k]])
			_aim(cam, Vector3(xs[k], 0, 0) + wr + Vector3(0, -0.08 * hgt / 1.7, 0), Vector3(0.5, -0.2, 0.8), 0.16)
			await _shot("%s/mao_%d_perto.png" % [_out, ids[k]])
			_aim(cam, Vector3(xs[k], 0, 0) + wr + Vector3(0, -0.08 * hgt / 1.7, 0), Vector3(0.3, 0.0, -1.0), 0.16)
			await _shot("%s/mao_%d_tras.png" % [_out, ids[k]])
			_aim(cam, Vector3(xs[k], 0.06, 0.05), Vector3(0.6, 0.4, 1.0), 0.45)
			await _shot("%s/pes_%d.png" % [_out, ids[k]])
	if _only == "" or _only == "jogo":
		# distância de jogo (câmera isométrica de verdade)
		fill.visible = false
		var rig := CameraRig.new()
		world.add_child(rig)
		rig.focus = Vector3(mid, 0.9, 0)
		rig.zoom = 9.0
		rig.yaw_deg = 30.0
		rig._apply(true)
		await _shot("%s/jogo_perto.png" % _out)
		rig.zoom = 22.0
		rig._apply(true)
		await _shot("%s/jogo_longe.png" % _out)
	get_tree().quit()


var _fill: DirectionalLight3D


func _aim(cam: Camera3D, at: Vector3, dir: Vector3, size: float) -> void:
	cam.current = true
	cam.size = size
	cam.global_position = at + dir.normalized() * 8.0
	cam.look_at(at, Vector3.UP)
	if _fill:
		_fill.global_transform = cam.global_transform.rotated_local(Vector3.UP, 0.35).rotated_local(Vector3.RIGHT, -0.3)


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
