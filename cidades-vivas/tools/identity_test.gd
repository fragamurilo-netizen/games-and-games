extends Node
## godot --headless --path . -- --tool=identity_test
## Testa o caminho da malha real e um conjunto de moradores com genes iguais
## de propósito: o último id, não a ordem do carregamento, diferencia o rosto.

var failures := 0


func _verify(ok: bool, msg: String) -> void:
	if not ok:
		if failures < 8:
			push_error(msg)
		failures += 1


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 36
	var base := Anatomy.generate(rng, "f", 34)
	base.merge({"sexo": "f", "idade": 34, "blusa": "camiseta", "calca": "calca_jeans", "cabelo": "curto"})
	var p := Person.new()
	p.looks = base
	p.work_looks = base.duplicate()
	p.work_looks["blusa"] = "camisa_polo"
	var seen := {}
	var frames := {}
	var prints := {}
	var sample_id := -1
	for i in 4096:
		p.id = i if i < 2048 else RegionSim.ID0 + i * RegionSim.PER_BUILDING
		var looks := p.current_looks()
		var f: Dictionary = Anatomy.derive(looks)["rosto"]
		var signature := Vector3(f["assimetria"], f["oleosidade"], f["fase"])
		_verify(not seen.has(signature), "Aparência duplicada: %d" % p.id)
		seen[signature] = true
		var lk := {}
		HumanBuilder.Accessories.dress(looks, lk)
		frames[lk["frame"]] = true
		if lk["print"] is Dictionary:
			prints[lk["print"]["tipo"]] = true
			if lk["frame"] != "nenhum":
				sample_id = p.id
	_verify(seen.size() == 4096 and frames.size() == 4 and prints.size() == 6 and sample_id >= RegionSim.ID0, "Faltam variações")
	_verify(not base.has("morador_id") and not p.work_looks.has("morador_id"), "Alterou a ficha original")
	print("Assinaturas: %d; armações: %d + sem óculos; estampas: %d + liso" % [seen.size(), frames.size() - 1, prints.size()])
	p.id = sample_id
	var casual := p.current_looks()
	var j := HumanBuilder.proportions(casual)
	var day := HumanBuilder._look(casual, j)
	p.in_uniform = true
	var uniform := p.current_looks()
	var uniform_j := HumanBuilder.proportions(uniform)
	var work := HumanBuilder._look(uniform, uniform_j)
	_verify(j["f"] == uniform_j["f"] and day["frame"] == work["frame"], "Mudou o rosto no trabalho")
	_verify(work["print"] == "liso", "Estampou o uniforme sem pedido")
	p.in_uniform = false
	p.looks = JSON.parse_string(JSON.stringify(base, "", true, true))
	p.looks["peso"] = 0.9
	p.looks["idade"] = 49
	p.looks["cabelo"] = "coque"
	var restored: Dictionary = Anatomy.derive(p.current_looks())["rosto"]
	for key: String in restored:
		var same: bool = is_equal_approx(float(restored[key]), float(j["f"][key])) if restored[key] is float else restored[key] == j["f"][key]
		_verify(same, "Rosto mudou ao reler ou envelhecer: " + key)
	# Trabalho fora da thread da cena e montagem com o material compartilhado.
	var job := HumanBuilder.start(uniform)
	var built := job.take()
	var mesh: ArrayMesh = built["mesh"]
	_verify(mesh.get_surface_count() == 2, "O NPC criou uma superfície avulsa")
	_verify(mesh.surface_get_material(1) == HumanBuilder.material_wear(), "Material exclusivo por NPC")
	var n := HumanBuilder.assemble(built)
	_verify(n.get_node("esqueleto").get_bone_count() == HumanBuilder.Bn.TOTAL, "Esqueleto incompatível")
	n.free()
	var plain := casual.duplicate()
	plain["oculos"] = "nenhum"
	var neutral := HumanBuilder.build_arrays(plain)
	for style: String in ["retangular", "redondo", "gatinho"]:
		var test := casual.duplicate()
		test["oculos"] = style
		var result := HumanBuilder.build_arrays(test)
		_verify(result["face"] == neutral["face"], "A armação mudou o rosto")
		_delta(neutral, result, style)
	var actor: Dictionary = DB.cfg("jogador.aparencia", {}).duplicate(true)
	var original := HumanBuilder.build_arrays(actor)
	actor["chave_abridor"] = false
	_delta(HumanBuilder.build_arrays(actor), original, "chave_abridor")
	actor["calca"] = "legging"
	var stored := HumanBuilder.build_arrays(actor)
	actor["chave_abridor"] = true
	_verify(HumanBuilder.build_arrays(actor)["surfaces"] == stored["surfaces"], "Chave flutuando sem passador")
	if failures == 0:
		print("identity_test OK")
	get_tree().quit(0 if failures == 0 else 1)


func _delta(before: Dictionary, after: Dictionary, label: String) -> void:
	_verify(after["surfaces"].size() == 2, "Superfície avulsa: " + label)
	var a: Dictionary = before["surfaces"][1]
	var b: Dictionary = after["surfaces"][1]
	var arr: Array = b["arrays"]
	var first: int = a["arrays"][Mesh.ARRAY_VERTEX].size()
	var count: int = arr[Mesh.ARRAY_VERTEX].size()
	_verify(count > first and count - first < 1000, "Geometria ausente ou acima do orçamento: " + label)
	for i in range(first, count):
		var pos: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
		var normal: Vector3 = arr[Mesh.ARRAY_NORMAL][i]
		_verify(pos.is_finite() and normal.is_normalized(), "Posição/normal inválida: " + label)
		var sum := 0.0
		for k in 4:
			var bone: int = arr[Mesh.ARRAY_BONES][i * 4 + k]
			_verify(bone >= 0 and bone < HumanBuilder.Bn.TOTAL, "Osso inválido: " + label)
			sum += float(arr[Mesh.ARRAY_WEIGHTS][i * 4 + k])
		_verify(is_equal_approx(sum, 1.0), "Peso inválido: " + label)
	var deltas := [(arr[Mesh.ARRAY_INDEX].size() - a["arrays"][Mesh.ARRAY_INDEX].size()) / 3]
	for distance: float in b["lods"]:
		var diff: int = b["lods"][distance].size() - a["lods"][distance].size()
		deltas.append(diff / 3)
		var indices: PackedInt32Array = b["lods"][distance]
		for index in indices:
			_verify(index >= 0 and index < count, "Índice de LOD inválido")
	_verify(deltas[0] > deltas[1] and deltas[1] > deltas[2] and deltas[2] > 0, "LOD inválido: " + label)
	print("%s: +%d vértices, triângulos LOD 0/1/2: %s" % [label, count - first, deltas])
