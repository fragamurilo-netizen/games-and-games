extends Node
## --tool=figurino_test verifica o armário sem depender de janela ou de um mapa aberto.

const Wardrobe = preload("res://scripts/life/wardrobe.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")
const Foot = preload("res://scripts/actors/body/foot_mesh.gd")
const Cage = preload("res://scripts/actors/body/body_cage.gd")
var _failed := false

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true


func _ready() -> void:
	var p := Person.new()
	p.looks = {"pele": "#926344", "cabelo": "curto", "altura": 1.78, "olhos": "#4a3840"}
	p.money = 1300
	var before := p.looks.duplicate(true)
	# Este id ganharia óculos escuros no sorteio de uma ficha sem figurino.
	var face := {"id": 1, "idade": 30}
	_check(HumanBuilder._glasses_of(face) == "sol", "Sorteio da ficha antiga")
	face.oculos = ""
	_check(HumanBuilder._glasses_of(face) == "", "Sem óculos por escolha do figurino")
	face.oculos = "grau"
	_check(HumanBuilder._glasses_of(face) == "grau", "Óculos de grau preservados")
	_meshes()
	var outfits := {}
	var pieces := {}
	var patterns := {}
	var cities: Array = DB.wardrobe.cidades.keys()
	for i in 3000:
		p.sex = "m" if i % 2 == 0 else "f"
		p.id = i
		var ctx := {"ocasiao": "casual", "cidade": cities[i % cities.size()], "dia": 3}
		var lk := Wardrobe.outfit(p, ctx)
		var pattern: String = lk.get("estampa_blusa", {}).get("tipo", "liso")
		var key := [lk.blusa, lk.cor_blusa, lk.calca, lk.cor_calca, lk.calcado, lk.cor_calcado, pattern]
		outfits[key] = true
		pieces[lk.blusa] = true
		patterns[pattern] = true
		_check(lk.pele == p.looks.pele and lk.altura == p.looks.altura and lk.cabelo == p.looks.cabelo, "Mudou identidade")
		_check(lk == Wardrobe.outfit(p, ctx), "Instabilidade")
		ctx.dia += 8
		_check(lk == Wardrobe.outfit(p, ctx), "Não repetiu a peça no ciclo seguinte")
	_check(outfits.size() > 2850 and patterns.size() >= 7, "Pouca diversidade")
	_check(p.looks == before, "Alterou o cadastro original")
	var life: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/vida.json"))
	var jobs := DB.jobs.keys()
	jobs.append_array(life.emprego_longe)
	for group: Array in life.empregos.values():
		jobs.append_array(group)
	var distinct := {}
	var styles := {}
	for job: String in jobs:
		p.job = job
		var style := Wardrobe.uniform_for(job)
		_check(style != "" and (style in DB.looks.estilos or style == "oficina"), "Sem uniforme para " + job)
		distinct[job] = true
		styles[style] = true
		_valid(Wardrobe.outfit(p, {"ocasiao": "trabalho"}))
	for occasion: String in DB.wardrobe.ocasioes:
		for i in 48:
			p.id = i
			p.sex = "m" if i % 2 == 0 else "f"
			p.age = 12 if occasion == "juvenil" else 30
			_valid(Wardrobe.outfit(p, {"ocasiao": occasion}))
	p.job = "policial"
	p.age = 30
	p.in_uniform = true
	_check(p.current_looks().blusa == "farda" and not p.outfit_changed(), "Uniforme de plantão")
	p.in_uniform = false
	_check(p.outfit_changed() and not p.current_looks().has("coldre"), "Folga sem farda")
	var work := {"pos": Vector3.RIGHT, "nome": "plantao"}
	p.set_meta("trabalho", work)
	p.goal = {"act": "ir", "place": work}
	_check(p.current_looks().blusa == "farda", "Ida ao trabalho")
	p.set_meta("plano", [Clock.day(), [[-1.0, work], [Clock.minute_of_day(), {"nome": "casa"}]]])
	p.goal = {"act": "ir", "place": {"nome": "casa"}}
	_check(p.current_looks().blusa == "farda", "Volta do trabalho")
	p.goal = {"act": "lugar", "place": {"faz": "roda", "pausa_trabalho": true}}
	_check(p.current_looks().blusa == "farda", "Pausa para almoço")
	p.goal = {"act": "lugar", "place": {"faz": "pelada"}}
	_check(Wardrobe.context(p).ocasiao == "esporte" and p.current_looks().calcado == "tenis", "Esporte")
	p.goal.place.faz = "praia"
	_check(p.current_looks().calcado in ["chinelo", "sandalia"], "Praia")
	_check(Wardrobe._occasion(p, 11.0, true, "") == "chuva", "Chuva na rua")
	p.goal.place.faz = "praca"
	_check(Wardrobe._occasion(p, 6.0, false, "serra_azul") == "serra", "Frio matinal")
	p.age = 13
	_check(not Wardrobe.outfit(p, {"ocasiao": "trabalho"}).has("coldre"), "Menor sem coldre")
	print("Figurino: %d/3000 combinações casuais, %d cortes superiores casuais, %d padronagens, %d ocupações ou IDs, %d estilos de trabalho. Falhou? %s" % [outfits.size(), pieces.size(), patterns.size(), distinct.size(), styles.size(), _failed])
	get_tree().quit(1 if _failed else 0)


func _meshes() -> void:
	# Costura as peças na malha de dois adultos, além de validar os registros do catálogo.
	var sim := SimWorld.new()
	sim.rng.seed = 9025
	var people := [sim._make_person("f", 37, "", null, null), sim._make_person("m", 62, "", null, null)]
	var tops := ["linho", "raglan", "blusa_tres_quartos", "pulover", "flanela", "jaqueta_jeans", "corta_vento", "malha_corrida", "camisa_sol", "vestido_midi"]
	var pants := ["sarja", "calca_cargo", "pescador", "bermuda_corrida"]
	var state := sim.rng.state
	for i in tops.size():
		var p: Person = people[0 if tops[i] == "vestido_midi" else i % 2]
		var lk := Wardrobe.outfit(p, {"ocasiao": "casual"})
		_check(p.looks.rosto == lk.rosto and p.looks.altura == lk.altura, "Identidade do modelo")
		lk.blusa = tops[i]
		lk.calca = "nenhuma" if DB.clothes.pecas[lk.blusa].has("saia") else pants[i % pants.size()]
		var result := HumanBuilder.build_arrays(lk)
		_check(result.surfaces.size() == 2 and result.surfaces[1].wear, "Sem roupa 3D em " + lk.blusa)
	_check(sim.rng.state == state, "O figurino mudou a semente da simulação")
	var uniform := Wardrobe.outfit(people[0], {"ocasiao": "casual"})
	uniform.merge({"blusa": "farda", "calca": "calca_social", "calcado": "coturno",
			"estampa_blusa": {"tipo": "listras", "escala": 1.25}}, true)
	var dressed := HumanBuilder.build_arrays(uniform)
	_cut(dressed.surfaces[1])
	_trousers(dressed.j)
	sim.free()


func _trousers(j: Dictionary) -> void:
	var fit := Wear.fit_of(Wear.piece("farda"), Wear.piece("calca_social"), true)
	var points := Cage.positions(j, HumanBuilder.joint_positions(j), fit)
	var ids: Dictionary = Cage.topo().ids
	for side in 2:
		var hip := absf(points[ids.T[0][4 if side == 0 else 12]].x)
		var thigh := absf(points[ids.L[side][0][4]].x)
		var below := absf(points[ids.L[side][1][4]].x)
		_check(thigh <= maxf(hip, below) + j.H * 0.002, "Ressalto no alto da coxa da calça social")


func _cut(surface: Dictionary) -> void:
	# A troca de LOD precisa conservar o molde e a escala da estampa.
	var arrays: Array = surface.arrays
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var data: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var shoe: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var levels: Array = [arrays[Mesh.ARRAY_INDEX]]
	levels.append_array(surface.lods.values())
	for indices: PackedInt32Array in levels:
		var chest := false
		var knee := false
		var instep := false
		for i in indices:
			var cut := int(uv[i].y)
			if int(uv[i].x) == Foot.M_SHOE:
				if (cut & Foot.LACES) != 0 and absf(shoe[i * 4 + 1]) < 0.09 and absf(shoe[i * 4 + 2] - 0.28) < 0.13:
					instep = true
				continue
			if (cut & Wear.CUT) == 0:
				continue
			var ring := data[i * 4 + 2]
			var limb := data[i * 4 + 3]
			if cut == (Wear.CUT | Wear.PLACKET | Wear.POCKETS | 1):
				if absf(ring - 6.0) < 0.6 and absf(limb) < 0.1 and is_equal_approx(data[i * 4], 1.25):
					chest = true
			elif (cut & (Wear.TROUSERS | Wear.PRESSED)) == (Wear.TROUSERS | Wear.PRESSED):
				if absf(ring + 4.0) < 0.6 and limb < -0.9:
					knee = true
		_check(chest and knee, "Bolsos, estampa e vinco da roupa nos três níveis de detalhe")
		_check(instep, "Cadarço do coturno no peito do pé")


func _valid(lk: Dictionary) -> void:
	_check(lk.blusa in DB.clothes.pecas, "Sem camisa " + lk.blusa)
	_check(lk.calca in DB.clothes.pecas or DB.clothes.pecas[lk.blusa].has("saia"), "Sem calça " + lk.calca)
	_check(lk.calcado in DB.clothes.calcados, "Sem calçado " + lk.calcado)
