extends Node


const Atelier = preload("res://scripts/reality/view/atelier.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Editor = preload("res://scripts/reality/ui/editor.gd")
const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Cast = preload("res://scripts/reality/sim/cast_gen.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const CASES := [
	["casual", "Viela 38 / Graffiti / Bloco"],
	["casual", "Fio de Sal / Concha / Jardim"],
	["festa", "Lumea / Cenário / Trilha"],
	["festa", "Terno Oito / Bossa / Risco"],
	["casual", "Sela 71 / Rodeio / Grade"],
	["treino", "Vox 5K / Volta / Bloco"],
	["banho", "Azulejo 9 / Norte / Jardim"],
	["banho", "Vento Sul / Garopaba / Grade"],
	["pijama", "Luar 03 / Lua nova / Jardim"],
	["pijama", "Luar 03 / Nuvem / Puro"],
	["festa", "Auréola / Cristal / Puro"],
	["casual", "Linha 12 / Corte / Risco"],
	["festa", "Frequência / Palco B / Bloco"],
	["casual", "Brisa Alta / Vereda / Jardim"]
]
var errors := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func _ready() -> void:
	var folder := ""
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--casos="): only = arg.trim_prefix("--casos=").split(",", false)
		if arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
	var data := Atelier.catalog()
	var valid := {}
	for group: Dictionary in Wardrobe.data().catalogo.values():
		for items: Dictionary in group.values(): valid.merge(items)
	var unique := {}
	var shapes := {}
	for id: String in data.modelos:
		var item := Atelier.collection(id)
		check(valid.has(item.blusa) and valid.has(item.calca) and valid.has(item.calcado), id)
		check(item.calca != "nenhuma" or str(item.blusa).begins_with("vestido"), id)
		var key := id.get_slice(" / ", 0)
		var occasion: String = data.marcas[key].ocasioes[0]
		var closet := {occasion: [item]}
		var look := Wardrobe.outfit({"sexo": "f", "armario": closet}, 42, occasion)
		check(item.atelie == look.atelie and item.calcado == look.calcado and item.calca == look.calca and item.blusa == look.blusa, id)
		unique[JSON.stringify(item)] = true
		shapes[[item.blusa, item.calca]] = true
		look.atelie.volume = -1.0
		check(data.modelos[id].atelie.volume >= 0.0, "Cópia profunda " + id)
	check(unique.size() == 390 and shapes.size() == 65, "Identidade das combinações")
	var night := Atelier.collection("Luar 03 / Lua nova / Jardim")
	check(night.estampa_blusa.escala > 4.0 and night.estampa_calca.escala > 4.0, "Renda nos dois forros")
	var scale := float(night.estampa_blusa.escala)
	Atelier.Collection.set_lace(night, false)
	check(is_equal_approx(night.estampa_blusa.escala, scale - 4.0), "Escala original do motivo")
	Atelier.Collection.set_lace(night, true)
	check(is_equal_approx(night.estampa_blusa.escala, scale), "Reativar renda")
	var pieces: Dictionary = Wardrobe.data().pecas
	var suit := {"top": pieces.biquini_cima, "bottom": pieces.biquini_alto, "shoe": {}}
	Atelier.size_shell(suit, {"alca": "alta", "altura_cos": 1.0}, "biquini_alto")
	check(suit.top.gola == "alta" and pieces.biquini_cima.gola == "alca" and suit.bottom.cos > pieces.biquini_alto.cos, "Independência dos ajustes")
	for sex: String in ["m", "f"]:
		for occasion: String in ["casual", "festa", "treino", "banho", "pijama"]:
			var sampled := {}
			for k in 128:
				var look := Wardrobe.outfit({"sexo": sex, "estilo": "basico", "colecao": true}, 42, "%s:%d" % [occasion, k])
				if look.get("atelie", {}).has("marca"):
					sampled[look.atelie.marca] = true
					check(occasion in data.marcas[look.atelie.marca].ocasioes, "Ocasião " + occasion)
					check(look.blusa != "nenhuma" or sex == "m", "Combinação " + sex)
			check(not sampled.is_empty(), "Seleção automática " + occasion)
	var gen := Cast.new()
	gen.rng = RandomNumberGenerator.new()
	gen.rng.seed = 583
	var card := Cast.card(gen._person("f", "anonimos", 1))
	var ed := Editor.new()
	ed.open(card)
	ed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ed)
	if folder != "": DirAccess.make_dir_recursive_absolute(folder)
	for i in CASES.size():
		if not only.is_empty() and str(i) not in only: continue
		var test: Array = CASES[i]
		ed._wear(test[0])
		ed._fashion_brand = test[1].get_slice(" / ", 0)
		ed._fashion_base = test[1].get_slice(" / ", 1)
		ed._apply_line(test[1])
		ed._frame_mode = "corpo"
		ed._focus = 0.0
		var result: Dictionary = HM.dec(JSON.parse_string(JSON.stringify(HM._enc(ed.result()))))
		var worn := Wardrobe.outfit(result.looks, 42, test[0])
		check(worn.atelie.marca == ed._fashion_brand and result.looks.armario[test[0]][0].linha == test[1], "Gravar " + test[1])
		if folder != "":
			var limit := Time.get_ticks_msec() + 25000
			while (ed._dirty >= 0 or ed._av._job != null or not ed._av.ready_body()) and Time.get_ticks_msec() < limit:
				await get_tree().process_frame
			check(ed._av.ready_body(), "Provador " + test[1])
			for j in 5: await RenderingServer.frame_post_draw
			var file := folder.path_join("look-%02d.jpg" % i)
			check(get_viewport().get_texture().get_image().save_jpg(file, 0.96) == OK, file)
			print(file, "  ", test[1])
		else:
			if i % 2 == 1 and test[0] != "banho": worn.sexo = "m"
			var built := Body.build_arrays(worn)
			check(built.surfaces.size() >= 2, "Superfícies " + test[1])
			var finite := true
			for part: Dictionary in built.surfaces:
				if not part.get("wear", false): continue
				for point: Vector3 in part.arrays[Mesh.ARRAY_VERTEX]:
					if not point.is_finite() or point.length() > 3: finite = false
			check(finite, "Silhueta " + test[1])
			if worn.blusa == "camisa_curta" or worn.calca in Atelier.BOTTOM:
				var plain: Dictionary = worn.duplicate(true)
				plain.erase("atelie")
				check(_points(built) != _points(Body.build_arrays(plain)), "O ateliê muda o corte de " + test[1])
	ed.queue_free()
	await get_tree().process_frame
	print("Ateliê • ", unique.size(), " conjuntos / ", shapes.size(), " bases • ", checks, " verificações • ", errors, " erros")
	get_tree().quit(0 if errors == 0 else 1)


func _points(built: Dictionary) -> int:
	var all := []
	for part: Dictionary in built.surfaces:
		if part.get("wear", false): all.append(hash(part.arrays[Mesh.ARRAY_VERTEX]))
	return hash(all)
