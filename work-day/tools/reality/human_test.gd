extends Node


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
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
			var forced := Wardrobe.random_looks(sex, 77, rng, {"corpo": row[0]})
			check(forced.biotipo == row[0], "escolha de biotipo")
	await _editor(rng, out)
	print("Diversidade e editor: ", "OK" if errors == 0 else "FALHOU")
	get_tree().quit(0 if errors == 0 else 1)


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
	ed.queue_free()
	await get_tree().process_frame
