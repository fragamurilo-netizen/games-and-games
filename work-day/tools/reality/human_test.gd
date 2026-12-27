extends Node


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const Editor = preload("res://scripts/reality/ui/editor.gd")
const Cast = preload("res://scripts/reality/sim/cast_gen.gd")
const OPTICS := {"pupila": 0.23, "esclera": 0.74, "reflexo_ocular": 0.67}
const DERMIS := {"translucidez": 0.25, "subtom": 0.8}
var errors := 0


func check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	errors += 1


func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	var rng := RandomNumberGenerator.new()
	rng.seed = 414
	Wardrobe.data()
	var seen := {}
	var styles := {}
	var kinds := {}
	for i in 2000:
		var p := Wardrobe.random_looks("m" if i % 2 else "f", 22 + i % 61, rng)
		check(Hair.STYLES.has(p.cabelo), "Corte ausente: " + str(p.cabelo))
		seen[hash([p.rosto, p.formas, p.pele_det])] = true
		styles[p.cabelo] = true
		kinds[p.biotipo] = true
	check(seen.size() > 1990 and styles.size() >= 55 and kinds.size() == 20, "diversidade")
	print(seen.size(), " assinaturas de rosto, formas e pele em 2000 fichas. Cortes sorteados ", styles.size(), "/", Hair.STYLES.size(), ". Biotipos ", kinds.size())
	for sex: String in ["f", "m"]:
		for row: Array in Wardrobe.data().aparencia.corpos[sex]:
			var forced := Wardrobe.random_looks(sex, 77, rng, row[0])
			check(forced.biotipo == row[0], "escolha de biotipo")
	if DisplayServer.get_name() == "headless":
		HumanBuilder.warm_up()
		if Body.available(): _geometry(rng)
	await _editor(rng, out)
	print("Diversidade, geometria e editor: ", "OK" if errors == 0 else "FALHOU")
	get_tree().quit(0 if errors == 0 else 1)


func _geometry(rng: RandomNumberGenerator) -> void:
	var p := Wardrobe.random_looks("m", 47, rng)
	p.cabeca = ""
	p.cabelo_fx = {}
	p.barba = "cheia"
	p.rosto.merge(OPTICS, true)
	p.pele_det.merge(DERMIS, true)
	for id: String in ["liso_repartido", "corte_italiano", "crespo_medio", "curto_irregular", "careca"]:
		p.cabelo = id
		var raw := Body.build_arrays(p)
		if id == "liso_repartido": _face_data(raw.surfaces[0].arrays)
		var count: int = raw.j.guide_vertices
		check(count == 0 if id == "careca" else count > 500, "curvas de " + id)
		if not count: continue
		var surface: Dictionary = raw.surfaces[-1]
		var a: Array = surface.arrays
		var n: int = a[Mesh.ARRAY_VERTEX].size()
		var lods: Array = surface.lods.values()
		var lod0: int = a[Mesh.ARRAY_INDEX].size()
		check(lods.size() == 2 and lod0 > lods[0].size() and lods[0].size() > lods[1].size(), "níveis de detalhe")
		for i in count:
			var p0: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			check(p0.is_finite() and p0.length() < 3.0 and a[Mesh.ARRAY_TEX_UV][i].y == 16384.0, "malha de " + id)
		print(id, "  vértices novos ", count, "/", n, "  triângulos do lote de fios ", lod0 / 3, " / ", lods[0].size() / 3, " / ", lods[1].size() / 3)


func _face_data(a: Array) -> void:
	var tags: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var data: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var eyes := Vector2i.ZERO
	var ambient := 0
	var calibrated := 0
	for i in vertices.size():
		var tag := tags[i]
		if tag.x == Body.M_EYE:
			var side := 0 if data[i * 4 + 3] > 0.0 else 1
			eyes[side] += 1
			for k in 3:
				check(is_equal_approx(data[i * 4 + k], OPTICS.values()[k]), "canal ocular")
			check(vertices[i].is_finite() and a[Mesh.ARRAY_NORMAL][i].is_normalized(), "normal do olho")
		elif int(tag.y) & 4096:
			if a[Mesh.ARRAY_COLOR][i].a < 0.95: ambient += 1
			var optics := roundi(tag.x * 10000.0)
			var translucency := float(optics >> 6) / 63.0
			var tone := float(optics & 63) / 63.0
			if absf(translucency - DERMIS.translucidez) < 0.009 and absf(tone - DERMIS.subtom) < 0.009: calibrated += 1
	check(eyes == Vector2i(450, 450), "duas córneas completas")
	check(ambient > 300 and calibrated > 14000, "oclusão e sinais da pele")
	print("Olhos ", eyes, ". Vértices de pele calibrados ", calibrated, ", em cavidades ", ambient)


func _editor(rng: RandomNumberGenerator, out: String) -> void:
	var gen := Cast.new()
	gen.rng = rng
	var ed := Editor.new()
	ed.open(Cast.card(gen._person("f", "anonimos", 0)))
	ed.looks.cabelo = "ondas_praia"
	ed.looks.rosto.merge(OPTICS, true)
	ed.looks.pele_det.merge(DERMIS, true)
	ed.looks.cabeca = ""
	ed.looks.oculos = ""
	ed.looks.cabelo_fx = {"densidade": 0.7, "onda": 0.73, "soltura": 0.61, "grisalho": 0.12}
	add_child(ed)
	ed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ed.show_tab("olhos")
	ed.show_tab("pele")
	ed.show_tab("rosto")
	ed._apply_strength = 1.0
	ed._blend_profile({"mandibula": 0.23})
	check(is_equal_approx(ed.looks.rosto.mandibula, 0.23), "mistura do perfil")
	var until := Time.get_ticks_msec() + 35000
	while (ed._av._job != null or ed._dirty >= 0.0) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	check(ed._av.ready_body(), "avatar montado")
	ed.show_tab("barba")
	for name_ in ["corte", "cores", "ajuste"]:
		ed._hair_page = name_
		ed.show_tab("cabelo")
		if out != "" and name_ != "cores" and DisplayServer.get_name() != "headless":
			DirAccess.make_dir_recursive_absolute(out)
			for i in 4: await RenderingServer.frame_post_draw
			check(get_viewport().get_texture().get_image().save_png(out.path_join("editor_" + name_ + ".png")) == OK, "captura do editor")
	var saved := gen.from_card(ed.result())
	check(saved.looks.cabelo == "ondas_praia" and is_equal_approx(saved.looks.cabelo_fx.densidade, 0.7), "preservar acabamento")
	for key: String in OPTICS: check(is_equal_approx(saved.looks.rosto[key], OPTICS[key]), "preservar " + key)
	for key: String in DERMIS: check(is_equal_approx(saved.looks.pele_det[key], DERMIS[key]), "preservar " + key)
	var actor := ed._av.anim
	actor.face_on = true
	for i in 32:
		actor._muscle = Vector2(i / 31.0, 1.0 - i / 31.0)
		for sweat: float in [0.0, 0.315, 1.0]:
			var v := actor.expressive_skin(Vector4(0.5, 0.2, sweat, 137.75))
			check(absf(fmod(v.z, 2.0) - sweat) < 0.0002 and v.w == 137.75, "preservar suor, cansaço e bronzeado")
			check((floori(v.z / 2.0) % 32) == i and floori(v.z / 64.0) == 31 - i, "máscara de expressão")
	print("5 campos no editor, 96 combinações nos músculos do rosto")
	ed.queue_free()
	await get_tree().process_frame
