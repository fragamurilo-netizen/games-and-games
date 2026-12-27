extends Node
## Fotos dos corpos do reality. Precisa de janela:
##   godot --path . --resolution 1600x900 -- --tool=reality/avatar_shot --out=PASTA --folha=rostos
## folhas: rostos, corpos, roupas, poses, poses2, poses3, livre1 a livre3, pares, dancas, emocoes, close, criador, cortes, chapeus. --semente=N
## cama e bicicleta mostram a sequência de chegar, deitar (ou montar), levantar e sair.
## --filtro=a,b mostra só essas poses; --rot=graus gira todo mundo; --zoom=0.6 fecha no rosto; --t=segundos de animação.

const Leave = preload("res://scripts/reality/leave.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Portrait = preload("res://scripts/reality/view/portrait.gd")
const POSES := ["em_pe", "conversar", "ouvir", "discutir", "chorar", "rir", "andar", "apontar", "espelho", "banho", "celebrar",
	"dj", "cozinhar", "lavar_louca", "escovar", "limpar", "lavar_roupa", "beber", "treinar", "esteira", "prova_equilibrio", "prova_segurar",
	"sentado", "sentado_falando", "sentado_triste", "comer", "relaxar", "sentado_borda", "jogar_cartas", "dormir", "deitado", "sol", "nadar", "boiar", "saco", "bicicleta", "abdominal", "supino", "deitado_junto", "fumar", "vomitar"]
const SKIN := ["normal", "suado", "molhado", "bronzeado", "queimado", "bronze+agua"]
const PAIRS := ["abraco", "beijo", "aperto_mao", "danca_junto", "consolar", "discussao", "high_five", "maos_dadas", "sussurrar", "beijo_longo", "agarrado", "cara_a_cara", "empurrao", "copo_na_cara", "separar", "cocegas", "cafune", "beijo_rosto", "tapinha", "tapa"]
const DANCES := ["samba", "funk", "forro", "sertanejo", "eletronica", "timido", "animado", "desajeitado"]
const MOODS := ["neutro", "felicidade", "tristeza", "ansiedade", "raiva", "medo", "vergonha", "culpa", "orgulho", "esperanca", "frustracao",
	"solidao", "saudade", "tedio", "entusiasmo", "desconfianca", "alivio", "estresse", "euforia", "exaustao"]

var args := {"out": "user://fotos/corpos", "folha": "rostos", "semente": "7", "filtro": "", "rot": "0", "t": "3.0", "nome": "", "n": "24", "zoom": "1"}
var world: Node3D
var cam: Camera3D


var _dressed := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args["out"])
	if args.get("pano", "1") == "0":        # --pano=0: roupa só presa ao corpo, sem física
		preload("res://scripts/reality/view/avatar_pano.gd").on = false
	Wardrobe.data()
	# --folha=close,elenco,corpos tira várias numa abertura só (as de palco ficam por último)
	for kind: String in str(args["folha"]).split(","):
		args["folha"] = kind
		await _one()
	print("pronto em ", Time.get_ticks_msec(), " ms")
	Leave.close(get_tree())


func _one() -> void:
	for old in get_children():
		old.queue_free()
	world = null
	match str(args["folha"]):
		"rostos", "elenco":
			await _faces()
		"emocoes":
			await _moods()
		"cabelos":
			await _hair()
		"close":
			await _close()
		"maos":
			await _limbs()
		"criador", "cortes", "chapeus":
			await _creator(str(args["folha"]))
		"cama", "bicicleta":
			await _bedside(str(args["folha"]))
		_:
			await _stage()


func _cast(n: int) -> Array:
	## Gente como o jogo sorteia: lugar, profissão e jeito mandam na aparência.
	var s: RefCounted = load("res://scripts/reality/sim/season.gd").new()
	s.create({"participantes": n}, int(args["semente"]))
	return s.cast


func _people(n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args["semente"])
	var out: Array = []
	if args.has("elenco"):
		var people: Array = preload("res://scripts/reality/sim/cast_gen.gd").new().make(clampi(n, 12, 30), str(args.elenco), rng)
		for style: String in ["passarela", "autoral", "cotidiano", ""]:
			for person: RefCounted in people:
				if person.looks.get("proposta", "") == style:
					print(style, " ", person.apelido, " ", person.idade, " ", person.looks.biotipo)
					out.append(person.looks)
		return out.slice(0, n)
	for i in n:
		out.append(Wardrobe.random_looks("f" if i % 2 == 0 else "m", int(clampf(absf(rng.randfn(0.0, 11.0)) + 21.0, 21.0, 68.0)), rng))
	return out


func _sheet(tex: Array, labels: Array, cols: int, cell: Vector2i, name_: String) -> void:
	var rows := int(ceil(tex.size() / float(cols)))
	var img := Image.create(cols * cell.x, rows * cell.y, false, Image.FORMAT_RGB8)
	for i in tex.size():
		var q: Image = (tex[i] as Texture2D).get_image()
		if q.has_mipmaps():
			q.clear_mipmaps()
		q.convert(Image.FORMAT_RGB8)
		img.blit_rect(q, Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
	img.save_png("%s/%s.png" % [args["out"], name_])
	print(name_, " ", labels)


func _wait(studio: Node, n: Array, count: int) -> void:
	while n.size() < count:
		await get_tree().process_frame


func _faces() -> void:
	var studio := Portrait.new()
	add_child(studio)
	var cast := _cast(int(args["n"])) if str(args["folha"]) == "elenco" else []
	var ps := _people(int(args["n"])) if cast.is_empty() else cast.map(func(q: RefCounted) -> Dictionary: return q.looks)
	studio.framing = float(args.get("zoom", "1"))
	var cell := Vector2i(320, 360) if ps.size() > 12 else Vector2i(640, 720)
	var tex: Array = []
	var labels: Array = []
	for i in ps.size():
		var p: Dictionary = ps[i]
		labels.append("%d:%s%d %s %s %s" % [i, p["sexo"], p["idade"], p["biotipo"], p["cabelo"], p["barba"]])
		if not cast.is_empty():
			print("%d %s, %d, %s, %s | %s %s mel %.2f %s | %s" % [i, cast[i].nome, cast[i].idade, cast[i].profissao, cast[i].bio["origem"], p["textura"], p["cabelo"], p["melanina"], p["estilo"], p["barba"]])
		studio.request(p, int(p["semente"]), cell, func(t: Texture2D) -> void: tex.append(t))
	await _wait(studio, tex, ps.size())
	var cols := 8 if ps.size() > 12 else 3
	_sheet(tex, labels, cols, cell, "rostos" + str(args["nome"]))


func _shots(list: Array, cell: Vector2i, cols: int, name_: String, zoom := 1.0) -> void:
	## lista: [aparência, nome, humor, força]. Uma foto de cada, na ordem, e uma folha a cada 24.
	var studio := Portrait.new()
	add_child(studio)
	studio.framing = zoom
	studio.side = deg_to_rad(float(args["rot"]))
	var tex: Array = []
	var names: Array = []
	for i in list.size():
		var q: Array = list[i]
		studio.mood = q[2]
		studio.mood_w = q[3]
		studio.request(q[0], i, cell, func(t: Texture2D) -> void: tex.append(t))
		while studio.pending() > 0:
			await get_tree().process_frame
		names.append(q[1])
		if tex.size() == 24 or i == list.size() - 1:
			_sheet(tex, names, cols, cell, "%s_%d" % [name_, i / 24])
			tex = []
			names = []
	studio.queue_free()


func _close() -> void:
	## Só o rosto, grande: é aqui que se vê se a pele, o olho e o cabelo convencem.
	## --de=6 começa em outra pessoa; --quem=0,4 só essas; --humor=neutro põe todo mundo na mesma expressão.
	var from := int(args.get("de", "0"))
	var ps := _people(from + 6)
	var only: PackedStringArray = str(args.get("quem", "")).split(",", false)
	var list: Array = []
	for i in 6:
		if not only.is_empty() and str(i) not in only:
			continue
		var m: Array = [["neutro", 0.0], ["felicidade", 0.9], ["tristeza", 1.0], ["raiva", 1.0], ["medo", 0.9], ["euforia", 1.0]][i]
		if args.has("humor"):
			m = [args["humor"], 0.9]
		list.append([ps[from + i], str(i), m[0], m[1]])
	await _shots(list, Vector2i(640, 720), 3, "close", 0.62)


func _limbs() -> void:
	## Mãos e pés de perto, mais o corpo mexendo de lado: cabelo solto, bíceps e chuveiro com espuma.
	_build_stage()
	var ps := _people(8)
	var shots: Array = [["mao_frente", 2, "conversar", "casual", "MAO_E", Vector3(0.10, 0.05, 0.42)], ["mao_costas", 1, "em_pe", "casual", "MAO_D", Vector3(-0.40, 0.06, 0.10)], ["pes_frente", 0, "em_pe", "banho", "PE_E", Vector3(-0.10, 0.30, 0.62)],
		["pes_lado", 3, "em_pe", "banho", "PE_D", Vector3(-0.62, 0.16, 0.12)], ["fumando", 5, "fumar", "casual", "CABECA", Vector3(0.35, 0.02, 0.85)], ["taca", 4, "beber", "festa", "CABECA", Vector3(0.40, 0.0, 0.95)],
		["comendo", 6, "comer", "casual", "PEITO", Vector3(0.35, 0.35, 1.05)], ["biceps", 1, "treinar", "treino", "BRACO_D", Vector3(-0.55, 0.05, 0.75)], ["espuma", 2, "banho", "banho", "PEITO", Vector3(0.45, 0.10, 1.35)], ["cabelo_solto", 2, "dancar", "festa", "PEITO", Vector3(0.9, 0.2, 1.5)]]
	for q: Array in shots:
		var p: Dictionary = (ps[q[1]] as Dictionary).duplicate(true)
		if q[0] == "cabelo_solto":
			p["cabelo"] = "longo"
			p["cabeca"] = ""
		var a := _av(p)
		a.set_outfit(q[3])
		while not a.ready_body() or a.outfit_id != a._wanted:
			a.tick({"pos": Vector3.ZERO}, 0.0, 0.0)
			await get_tree().process_frame
		var st := {"pos": Vector3.ZERO, "yaw": 0.0, "pose": q[2], "seat": 0.46, "talking": q[2] == "conversar", "prop": "taca"}
		for k in (420 if q[2] == "banho" else 130):
			st["warp"] = k == 0
			a.tick(st, 0.033, 0.033)
			if k % 40 == 0:
				await get_tree().process_frame
		var b: int = {"MAO_E": HumanBuilder.MAO_E, "MAO_D": HumanBuilder.MAO_D, "PE_E": HumanBuilder.PE_E, "PE_D": HumanBuilder.PE_D, "CABECA": HumanBuilder.CABECA, "PEITO": HumanBuilder.PEITO, "BRACO_D": HumanBuilder.BRACO_D}[q[4]]
		var at: Vector3 = a.anim.sk.global_transform * a.anim.sk.get_bone_global_pose(b).origin
		if str(q[4]).begins_with("MAO"):
			at.y -= 0.07
		cam.fov = 32
		cam.position = at + (q[5] as Vector3)
		cam.look_at(at)
		for k in 5:
			a.tick(st, 0.033, 0.033)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["out"], q[0]])
		print("foto ", q[0])
		a.queue_free()


func _creator(kind: String) -> void:
	var ps := _people(8)
	var list: Array = []
	match kind:
		"cortes":
			var k := 0
			for id: String in Hair.STYLES:
				if args["filtro"] != "" and not id in str(args["filtro"]).split(","):
					k += 1
					continue
				var p: Dictionary = (ps[(k * 3) % 8] as Dictionary).duplicate(true)
				p["cabelo"] = id
				p["cabeca"] = ""
				p["cabelo_cor"] = ["#2b1d15", "#6e4a2c", "#14100e", "#a97142", "#7a341c", "#e2c98f"][k % 6]
				if args.has("cor"):      # --cor=#cdb98c --escura=1: o caso difícil, fio claro em pele retinta
					p["cabelo_cor"] = str(args["cor"])
				if args.has("escura"):
					ps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["melanina"]) > float(b["melanina"]))
					p = (ps[0] as Dictionary).duplicate(true)
					p.merge({"cabelo": id, "cabeca": "", "cabelo_cor": str(args.get("cor", "#14100e"))}, true)
				list.append([p, id, "neutro", 0.0])
				k += 1
		"chapeus":
			var k := 0
			for id: String in Hair.HATS:
				if id != "":
					var p: Dictionary = (ps[k % 8] as Dictionary).duplicate(true)
					p["cabeca"] = id
					p["cor_cabeca"] = ["#c1121f", "#1c1c22", "#2f7a5a", "#d0a12c"][k % 4]
					list.append([p, id, "felicidade", 0.5])
					k += 1
			for a: String in ["argola", "alargador", "gargantilha", "piercing_nariz", "septo", "piercing_sobrancelha", "piercing_labio"]:
				var p: Dictionary = (ps[2 if k % 2 == 0 else 4] as Dictionary).duplicate(true)
				p["acessorios"] = [a]
				p["cabelo"] = "coque"
				list.append([p, a, "neutro", 0.0])
				k += 1
		_:
			# combinações sorteadas do criador inteiro: formas, pele, tatuagem, maquiagem, cabelo e acessório
			var rng := RandomNumberGenerator.new()
			rng.seed = int(args["semente"]) + 5
			for i in 24:
				var p: Dictionary = Wardrobe.random_looks("f" if i % 2 == 0 else "m", rng.randi_range(21, 66), rng)
				for f: String in p.get("formas", {}):
					p["formas"][f] = clampf(float(p["formas"][f]) * 1.8, -1.0, 1.0)
				list.append([p, str(i), ["neutro", "felicidade", "desconfianca"][i % 3], 0.6])
	await _shots(list, Vector2i(320, 360), 6, kind + str(args["nome"]), float(args["zoom"]))


func _hair() -> void:
	var studio := Portrait.new()
	add_child(studio)
	var ps := _people(8)
	var tex: Array = []
	var styles: Array = ["degrade", "risca_lateral", "curto", "topete", "militar", "raspado", "cacheado_curto", "black", "cacheado", "ondulado", "longo", "rabo",
		"coque", "trancas", "tranca_lateral", "medio", "chanel", "franja", "repicado", "pixie", "social"]
	if args["filtro"] != "":
		styles = Array(str(args["filtro"]).split(","))
	for i in styles.size():
		var p: Dictionary = (ps[1 if i < 8 else 2] as Dictionary).duplicate(true)
		p["cabelo"] = styles[i]
		p["cabelo_cor"] = ["#2b1d15", "#5a3c26", "#1b1410"][i % 3]
		p["oculos"] = ""
		for side: float in [0.0, 1.1]:
			studio.side = side
			studio.request(p, i * 2 + int(side > 0.0) * 1000, Vector2i(320, 340), func(t: Texture2D) -> void: tex.append(t))
			while studio.pending() > 0:
				await get_tree().process_frame
	_sheet(tex, styles, 8, Vector2i(320, 340), "cabelos" + str(args["nome"]))


func _moods() -> void:
	var studio := Portrait.new()
	add_child(studio)
	var ps := _people(4)
	var p: Dictionary = ps[int(args["n"]) % 4]
	var tex: Array = []
	for m: String in MOODS:
		studio.mood = m
		studio.mood_w = 1.0
		studio.framing = 0.72
		studio.request(p, int(p["semente"]), Vector2i(320, 340), func(t: Texture2D) -> void: tex.append(t))
		while studio.pending() > 0:
			await get_tree().process_frame
	_sheet(tex, MOODS, 7, Vector2i(320, 340), "emocoes" + str(args["nome"]))


func _build_stage() -> void:
	world = Node3D.new()
	add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.38, 0.42)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.76, 0.86)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	we.environment = e
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 32, 0)
	key.light_energy = 1.35
	key.light_color = Color(1, 0.95, 0.88)
	key.shadow_enabled = str(args["folha"]) not in ["poses", "poses2", "poses3", "dancas"] or args["filtro"] != ""
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 205, 0)
	rim.light_energy = 0.55
	world.add_child(rim)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.40, 0.38)
	fl.material_override = m
	world.add_child(fl)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().mesh_lod_threshold = 0.5
	cam = Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	cam.current = true
	Avatar.view_cam = cam


func _block(size: Vector3, at: Vector3, col := Color(0.55, 0.5, 0.44)) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	world.add_child(mi)


func _label(txt: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 40
	l.pixel_size = 0.0028
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 10
	l.position = at
	world.add_child(l)


func _stage() -> void:
	_build_stage()
	var kind := str(args["folha"])
	var list: Array = []
	match kind:
		"poses": list = POSES.slice(0, 12)
		"poses2": list = POSES.slice(12, 24)
		"poses3": list = POSES.slice(24)
		"usos": list = Avatar.Anim.Poses.Use.POSES
		"livre1": list = Avatar.Anim.Acts.POSES.slice(0, 12)
		"livre2": list = Avatar.Anim.Acts.POSES.slice(12, 24)
		"livre3": list = Avatar.Anim.Acts.POSES.slice(24)
		"pares": list = PAIRS
		"reacoes": list = ["gargalhada", "cobre_rosto", "esfrega_braco", "chega_perto", "mao_queixo", "susto"]
		"dancas": list = DANCES
		"pele": list = SKIN + SKIN
		"roupas": list = range(24)
		"corpos": list = range(12)
	if args["filtro"] != "":
		list = Array(str(args["filtro"]).split(","))
	var pairs := kind == "pares"
	var cols := 5 if pairs else (4 if kind == "dancas" else (8 if kind == "roupas" else 6))
	cols = mini(cols, list.size())
	var gap := Vector2(2.3 if pairs else (1.15 if kind in ["roupas", "corpos"] else 1.5), 2.25)
	var ps := _people(24)
	var avs: Array = []
	var states: Array = []
	var rot := deg_to_rad(float(args["rot"]))
	var rows := int(ceil(list.size() / float(cols)))
	for i in list.size():
		var row := i / cols
		var x := (i % cols - (mini(cols, list.size()) - 1) * 0.5) * gap.x
		var at := Vector3(x, (rows - 1 - row) * gap.y, 0)
		if rows > 1:
			_block(Vector3(gap.x * cols, 0.05, 1.6), Vector3(0, at.y - 0.026, 0), Color(0.42, 0.40, 0.38))
		if pairs:
			var p := str(list[i])
			var a := _av(ps[(i * 2 + 1) % 24])
			var b := _av(ps[(i * 2 + 4) % 24])
			var sa := {"pos": at + Vector3(-0.4, 0, 0).rotated(Vector3.UP, rot), "yaw": PI * 0.5 + rot, "pose": "em_pe"}
			var sb := {"pos": at + Vector3(0.4, 0, 0).rotated(Vector3.UP, rot), "yaw": -PI * 0.5 + rot, "pose": "em_pe"}
			if p == "maos_dadas":
				sa["yaw"] = rot
			if p in ["consolar", "sussurrar", "tapinha", "beijo_rosto"]:
				sb["yaw"] = rot
			avs.append([a, sa, p, b, sb])
			_label(p, at + Vector3(0, 2.1, 0))
		else:
			var p := ps[i % 24] as Dictionary
			var a := _av(p)
			var st := {"pos": at, "yaw": rot, "pose": "em_pe", "emotion": "neutro"}
			var tag := ""
			match kind:
				"roupas":
					var occ: String = Wardrobe.OCCASIONS[(i % 8) * 6 / 8] if int(args["n"]) == 24 else Wardrobe.OCCASIONS[int(args["n"]) % 6]
					a.set_outfit(occ)
					tag = "%s %s" % [occ, p["estilo"]]
				"corpos":
					tag = "%s %.2f" % [p["biotipo"], p["altura"]]
				"reacoes":
					tag = list[i]
				"pele":
					a.set_outfit("banho")
					tag = list[i]
					st["pose"] = "em_pe"
					st.merge({"suado": {"sweat": 1.0}, "molhado": {"pose": "banho"}, "bronzeado": {"tan": 1.0}, "queimado": {"burn": 1.0, "tan": 0.2}, "bronze+agua": {"tan": 1.0, "pose": "banho"}}.get(tag, {}), true)
				"dancas":
					a.set_outfit("festa")
					a.dance_style = list[i]
					st["pose"] = "dancar"
					tag = list[i]
				_:
					var pose := str(list[i]).get_slice(":", 0)       # "chao:violao" = pose com o objeto da ação
					st["pose"] = pose
					st["act"] = str(list[i]).get_slice(":", 1) if ":" in str(list[i]) else ""
					tag = str(list[i])
					if pose in ["nadar", "boiar", "sol", "sentado_borda", "banho"]:
						a.set_outfit("banho")
					elif pose in ["treinar", "esteira", "saco", "bicicleta", "abdominal", "supino"]:
						a.set_outfit("treino")
					elif pose in ["prova_equilibrio", "prova_segurar"]:
						a.set_outfit("prova")
					elif pose in ["dormir", "deitado", "deitado_junto"]:
						a.set_outfit("pijama")
					if pose in ["dormir", "deitado", "sol", "nadar", "boiar", "abdominal", "supino", "deitado_junto"] and args["rot"] == "0":
						st["yaw"] = 1.25
					if pose in ["conversar", "discutir", "sentado_falando"]:
						st["talking"] = true
					if pose in ["dormir", "deitado_junto"]:
						st["cover"] = true
					if pose == "bicicleta":
						st["seat"] = 0.97
					if pose in ["dormir", "deitado", "sol", "abdominal", "supino", "deitado_junto"]:
						st["seat"] = 0.45
						_block(Vector3(0.9, 0.45, 1.95), at + Vector3(0, 0.225, 0), Color(0.75, 0.74, 0.78))
						(world.get_child(world.get_child_count() - 1) as Node3D).rotation.y = float(st["yaw"])
					elif pose == "sentado_borda":
						st["seat"] = 0.0
						st["pos"] = at + Vector3(0, 0.6, 0)
						_block(Vector3(1.0, 0.6, 0.8), at + Vector3(0, 0.3, 0).rotated(Vector3.UP, rot) + Vector3(0, 0, -0.42).rotated(Vector3.UP, rot))
						(world.get_child(world.get_child_count() - 1) as Node3D).rotation.y = float(st["yaw"])
					elif pose in ["nadar", "boiar"]:
						st["pos"] = at + Vector3(0, 0.7, 0)
					elif Avatar.Anim.seated(pose):
						_block(Vector3(0.46, 0.45, 0.44), at + Vector3(0, 0.225, -0.05).rotated(Vector3.UP, rot))
						(world.get_child(world.get_child_count() - 1) as Node3D).rotation.y = float(st["yaw"])
						st["seat"] = 0.46
			_label(tag, at + Vector3(0, 2.02, 0))
			avs.append([a, st])
	var W := gap.x * cols
	var Hh := gap.y * rows
	var dist := maxf(Hh * 0.5 / tan(deg_to_rad(15.0)), W * 0.5 / tan(deg_to_rad(15.0)) / 1.778) * 1.0 + 0.6
	cam.position = Vector3(0, Hh * 0.5 + 0.05, dist)
	cam.look_at(Vector3(0, Hh * 0.5 - 0.1, 0))
	if float(args["zoom"]) < 1.0:
		# --zoom=0.5 chega mais perto, na altura de --alto (metros)
		cam.position = Vector3(0, float(args.get("alto", "1.15")) + 0.1, dist * float(args["zoom"]))
		cam.look_at(Vector3(0, float(args.get("alto", "1.15")), 0))
	# sem placa de vídeo, desenhar quadro que ninguém vê é quase todo o tempo. A física do pano continua rodando
	get_viewport().disable_3d = true
	while true:
		var ok := true
		for q: Array in avs:
			for z: Variant in q:
				if z is Node3D and (not z.ready_body() or z.outfit_id != z._wanted):
					z.tick({"pos": Vector3.ZERO}, 0.0, 0.0)
					ok = false
		if ok:
			break
		await get_tree().process_frame
	var T := float(args["t"])
	var n := int(T / 0.033)
	for k in n + 6:
		var dt := 0.033 if k < n else 0.0
		for q: Array in avs:
			_step(q, k, n, dt)
			if kind == "reacoes" and k == 0:
				q[0].react(str(list[avs.find(q)]), 1.0, 0.0)
		if k == n - 1:
			get_viewport().disable_3d = false
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var nm := "%s%s" % [kind, args["nome"]]
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["out"], nm])
	print(nm, " ", list)


## Deitar e levantar quadro a quadro, com as mesmas beiradas que a casa usa.
func _bedside(kind: String) -> void:
	_build_stage()
	var bed := kind == "cama"
	if bed:
		_block(Vector3(1.06, 0.56, 2.08), Vector3(0, 0.28, -0.04), Color(0.80, 0.78, 0.74))
		_block(Vector3(1.06, 1.1, 0.08), Vector3(0, 0.55, -1.12), Color(0.45, 0.30, 0.24))
	else:
		_block(Vector3(0.10, 0.92, 0.10), Vector3(0, 0.46, -0.27), Color(0.2, 0.2, 0.22))
		_block(Vector3(0.10, 1.10, 0.10), Vector3(0, 0.55, 0.42), Color(0.2, 0.2, 0.22))
	var a := _av(_people(int(args["n"]) if int(args["n"]) < 24 else 1)[-1])
	while not a.ready_body() or a.outfit_id != a._wanted:
		a.tick({"pos": Vector3.ZERO}, 0.0, 0.0)
		await get_tree().process_frame
	cam.fov = 34
	cam.position = Vector3(4.4, 2.3, 3.4)
	cam.look_at(Vector3(0.35, 0.6, 0.1))
	var gate := Vector3(0.83, 0, 0.17) if bed else Vector3(0.58, 0, -0.27)
	var there := Vector3(0, 0, 0.02) if bed else Vector3(0, 0, -0.27)
	var out := PI * 0.5 if bed else 0.0
	var pose := str(args["filtro"]) if args["filtro"] != "" else ("deitado" if bed else "bicicleta")
	var img: Image = null
	var cell := Vector2i(400, 300)
	var shot := 0
	for k in 330:
		var t := k * 0.033
		var st := {"pos": there, "yaw": 0.0, "pose": pose, "seat": 0.56 if bed else 0.97, "gate": gate, "out": out}
		if t < 1.4:
			st = {"pos": gate + Vector3(0, 0, 1.6) * (1.0 - t / 1.4), "yaw": PI, "pose": "andar", "moving": true}
		elif t > 6.6:
			st = {"pos": gate + Vector3(0, 0, 1.6) * clampf((t - 6.6) / 1.4, 0.0, 1.0), "yaw": 0.0, "pose": "andar" if t < 8.0 else "em_pe", "moving": t < 8.0}
		st["warp"] = k == 0
		a.tick(st, 0.033, 0.033)
		if t > float(args.get("desde", "1.1")) and k % int(args.get("passo", "12")) == 0 and shot < 20 and not (t > 4.9 and t < 6.5):
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var q := get_viewport().get_texture().get_image()
			q.convert(Image.FORMAT_RGB8)
			q.resize(cell.x * 4 / 3, cell.y, Image.INTERPOLATE_LANCZOS)
			if img == null:
				img = Image.create(cell.x * 5, cell.y * 4, false, Image.FORMAT_RGB8)
			img.blit_rect(q, Rect2i(Vector2i(cell.x / 6, 0), cell), Vector2i(shot % 5, shot / 5) * cell)
			shot += 1
	img.save_png("%s/%s%s.png" % [args["out"], kind, args["nome"]])
	print(kind, " ", shot, " quadros")


func _av(p: Dictionary) -> Node3D:
	var a := Avatar.new()
	world.add_child(a)
	var pieces: PackedStringArray = str(args.get("pecas", "")).split(",", false)      # --pecas=vestido_curto,regata+saia_curta: uma por pessoa
	if not pieces.is_empty():
		var two := pieces[_dressed % pieces.size()].split("+")
		_dressed += 1
		p = p.duplicate(true)
		p["armario"] = {"casual": [{"blusa": two[0], "calca": two[1] if two.size() > 1 else "", "cor_blusa": "#7f6aa8", "cor_calca": "#2f3a52", "estampa_blusa": "liso"}]}
	a.setup(p, int(p["semente"]))
	a.selected = true
	return a


func _step(q: Array, k: int, n: int, dt: float) -> void:
	var a: Node3D = q[0]
	var st: Dictionary = (q[1] as Dictionary).duplicate()
	st["warp"] = k == 0
	if q.size() == 2:
		if st["pose"] == "andar":
			# anda até o ponto
			st["pos"] = (st["pos"] as Vector3) - Vector3(sin(st["yaw"]), 0, cos(st["yaw"])) * 1.25 * (n - mini(k, n)) * 0.033
			st["moving"] = true
			dt = 0.033 if k < n else 0.0
		a.tick(st, dt, dt)
		return
	var b: Node3D = q[3]
	var sb: Dictionary = (q[4] as Dictionary).duplicate()
	sb["warp"] = k == 0
	var t := minf(0.5, 0.05 + 0.45 * k / maxf(n - 25, 1.0))
	if args.get("video", "0") == "1": t = clampf(float(k) / maxi(n, 1), 0.0, 1.0)
	if q[2] == "high_five":
		t = 0.47
	st["pair"] = {"kind": q[2], "role": "a", "partner": b, "t": t}
	sb["pair"] = {"kind": q[2], "role": "b", "partner": a, "t": t}
	st["talking"] = q[2] in ["discussao"]
	a.tick(st, dt, dt)
	b.tick(sb, dt, dt)
