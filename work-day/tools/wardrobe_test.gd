extends Node
## Percorre as opções que os editores oferecem e monta os modelos de ambos
## os perfis adultos. Godot com --headless -- --tool=wardrobe_test.

var errors := 0
var built := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _check_blazer(arrays: Array) -> void:
	# As ilhas UV do terno são separadas. Misturar a camisa com o paletó
	# num triângulo tingiria o ombro com a cor da gravata.
	var trim: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var pieces := {}
	for i in range(0, triangles.size(), 3):
		var kind := int(trim[triangles[i] * 4]) & 7
		pieces[kind] = true
		if kind != (int(trim[triangles[i + 1] * 4]) & 7) or kind != (int(trim[triangles[i + 2] * 4]) & 7):
			_check(false, "Sobreposição da camisa e do paletó")
			return
	_check(6 in pieces and 7 in pieces, "Cor do paletó e da camisa")


func _ready() -> void:
	HumanBuilder.warm_up()
	var catalog: Dictionary = DB.looks.editor
	var before := JSON.stringify(NpcStore.load_all())
	var names: Array = catalog.cabelo.keys()
	var beards: Array = catalog.barba.keys()
	var patterns: Array = catalog.estampa_blusa.keys()
	var frames: Array = catalog.oculos.keys()
	var tops: Array = catalog.blusa.keys()
	for top: String in tops:
		_check(DB.clothes.pecas.has(top), "Peça ausente " + top)
	for sex: String in ["f", "m"]:
		var rigs := {}
		var genes := Anatomy.derive({"sexo": sex, "nome": "Teste", "idade": 37, "altura": 1.74})
		for i in names.size():
			var look := {"sexo": sex, "nome": "Teste", "idade": 37, "altura": 1.74,
				"barba": beards[i % beards.size()], "barba_cor": "#773311", "mechas_cor": "#dcb071",
				"cabelo": names[i], "oculos": frames[i % frames.size()], "cabelo_cor": "#241714",
				"blusa": tops[i % tops.size()], "cor_blusa": "#473242", "cor_camisa": "#beccee",
				"calca": "calca_social", "calcado": "sapato", "estampa_blusa": patterns[i % patterns.size()],
				"estampa_calca": {"tipo": "xadrez", "cor2": "#e8eaf0", "escala": 1.2},
				"acessorios": ["gravata_borboleta"] if i % 3 == 0 else ["gravata"]}
			look.corpo = genes.corpo.duplicate()
			look.rosto = genes.rosto.duplicate()
			var saved := look.duplicate(true)
			var info := HumanBuilder.build_arrays(look)
			built += 1
			_check(look == saved, "Alterou os dados do editor")
			rigs[hash(info.bones)] = true
			var cards := []
			for surface: Dictionary in info.surfaces:
				cards.append(surface.get("card", ""))
				var arrays: Array = surface.arrays
				for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
					if not point.is_finite() or absf(point.x) > 0.8 or absf(point.z) > 0.85:
						_check(false, "Geometria inválida " + str(look))
						break
			if look.cabelo not in ["careca", "raspado"]:
				var variants: Array = MhBody.HAIR_CARDS[look.cabelo]
				if sex == "f" and look.cabelo == "curto":
					variants = ["short03"]
				_check(cards.any(func(id: String) -> bool: return id in variants), "Penteado sem malha " + look.cabelo)
			if look.blusa == "blazer":
				_check(cards.count("roupa:male_elegantsuit01") == 2, "Blazer sem paletó")
				_check_blazer(info.surfaces[cards.find("roupa:male_elegantsuit01")].arrays)
			if "roupa:male_elegantsuit01" in cards:
				var lower: Array = info.surfaces[cards.rfind("roupa:male_elegantsuit01")].arrays
				var trim: PackedFloat32Array = lower[Mesh.ARRAY_CUSTOM1]
				_check(((int(trim[0]) >> 3) & 7) == 4, "Xadrez perdido na calça")
				_check(absf(trim[3] - 1.2) < 0.001, "Escala da estampa")
			var result := HumanBuilder.finish(info)
			_check(result.skeleton.get_bone_count() == 60, "Esqueleto")
			result.skeleton.free()
		_check(rigs.size() == 1, "Vestuário ou penteado mudou o esqueleto")
	_check(before == JSON.stringify(NpcStore.load_all()), "Salvamento alterado")
	print("WARDROBE_REPORT ", JSON.stringify({"built": built, "failed": errors}))
	get_tree().quit(0 if errors == 0 else 1)
