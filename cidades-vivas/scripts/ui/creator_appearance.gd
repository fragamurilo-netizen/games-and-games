extends RefCounted
## Tradução entre os controles do estúdio, o genótipo HM08 e o guarda-roupa.
## Os modelos locais guardam só valores editáveis, nunca o estado da partida.

const Wardrobe := preload("res://scripts/life/player_wardrobe.gd")
const SLOTS := 4
const MARKS := ["nenhuma", "pinta", "cicatriz", "covinhas", "acne", "falha"]

var config: Dictionary
var initial: Dictionary
var wardrobe := Wardrobe.new()
var options: Dictionary
var palettes: Dictionary
var fields := []
var path := "user://personagem_"
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/criacao.json"))
	for section: Dictionary in config.secoes.values():
		for page: Dictionary in section.values():
			fields.append_array(page.campos.keys())
	options = config.opcoes.duplicate(true)
	options.merge(wardrobe.catalog.opcoes)
	palettes = {"pele": DB.looks.pele, "cabelo_cor": DB.looks.cabelo_cor,
		"olhos_cor": DB.anatomy.olhos.cores.values(), "olho_direito": DB.anatomy.olhos.cores.values()}
	for key: String in Wardrobe.COLORS + ["cor_oculos"]:
		palettes[key] = wardrobe.catalog.cores.keys()
	initial = DB.characters.protagonista.aparencia.duplicate(true)
	# Fixar o DNA uma única vez evita que trocar roupa, peso ou cabelo sorteie outro rosto.
	initial.merge(Anatomy.derive(initial), true)
	wardrobe.begin(initial, {})
	initial.merge(wardrobe.initial)
	var detail := HumanBuilder._look(initial, HumanBuilder.proportions(initial))
	initial.marca = MARKS[int(detail.details.z)]
	initial.merge({"sardas": detail.freckles, "olheiras": detail.details.w, "maquiagem": 0.0,
		"desvio_nariz": 0.0, "desvio_boca": 0.0, "desvio_queixo": 0.0,
		"heterocromia": false, "olho_direito": "#5d84a8", "cor_oculos": "#20242D"})


func dressed(p: Dictionary) -> Dictionary:
	wardrobe.begin(p, {})
	return wardrobe.apply_to(p)


func limits(key: String, mode: int) -> Array:
	return config.idades[mode] if key == "idade" else config.limites.get(key, [-1.0, 1.0, 0.01])


func _group(p: Dictionary, key: String) -> Dictionary:
	if key in Anatomy.FACE_GENES:
		return p.rosto
	if key in Anatomy.BODY_GENES or key in ["androide", "postura", "gordura"]:
		return p.corpo
	return p


func value(p: Dictionary, key: String) -> Variant:
	return _group(p, key)[key]


func _set_field(p: Dictionary, key: String, v: Variant) -> void:
	_group(p, key)[key] = v
	match key:
		"olhos_cor": p.rosto.olhos_cor = v
		"musculo": p.corpo.musculo = v
		"gordura": p.peso = v


func change(p: Dictionary, key: String, v: Variant) -> void:
	_set_field(p, key, v)
	if key == "sexo" and v == "f":
		p.barba = "nenhuma"
	if key not in ["gordura", "peso_kg", "altura", "musculo"]:
		return
	# Mesma relação de composição usada pelo treino. Calcular a partir da
	# referência evita acumular erro ao arrastar para um extremo e voltar.
	var area := float(p.altura) * float(p.altura)
	var mid := float(initial.peso_kg) / pow(float(initial.altura), 2) + 5.0 * (float(p.musculo) - float(initial.musculo))
	if key == "gordura":
		var kg := area * (mid + (float(v) - float(initial.peso)) / 0.039)
		var span: Array = config.limites.peso_kg
		p.peso_kg = clampf(snappedf(kg, span[2]), span[0], span[1])
	else:
		_set_field(p, "gordura", clampf(float(initial.peso) + 0.039 * (float(p.peso_kg) / area - mid), 0.04, 1.0))


func shuffle(p: Dictionary, mode: int, keys: Array) -> void:
	var age: Array = config.idades[mode]
	var sex: String = _pick(options.sexo.keys()) if "sexo" in keys else p.sexo
	var years := _rng.randi_range(age[0], age[1]) if "idade" in keys else int(p.idade)
	var draft := p.duplicate(true)
	var genes := Anatomy.generate(_rng, sex, years)
	draft.merge(genes, true)
	draft.sexo = sex
	draft.idade = years
	draft.altura = snappedf(clampf(draft.altura, 1.5, 1.99), 0.01)
	change(draft, "gordura", draft.peso)
	draft.marca = "nenhuma" if _rng.randf() < 0.6 else _pick(options.marca.keys())
	draft.sardas = pow(_rng.randf(), 3.0)
	draft.olheiras = _rng.randf_range(0, 0.6)
	draft.maquiagem = _rng.randf_range(0, 0.65)
	draft.heterocromia = false
	for key: String in ["desvio_nariz", "desvio_queixo", "desvio_boca"]:
		draft[key] = _rng.randf_range(-0.55, 0.55)
	# As combinações têm paleta, calçado e estampas coerentes com a ocasião.
	outfit(draft, _pick(wardrobe.catalog.conjuntos.keys()))
	for key: String in ["cabelo", "barba"]:
		draft[key] = _pick(options[key].keys())
	if "oculos" in keys and "blusa" not in keys:
		for key: String in ["chapeu", "oculos"]:
			draft[key] = _pick(options[key].keys())
		draft.cor_oculos = _pick(palettes.cor_oculos)
	for key: String in keys:
		_set_field(p, key, value(draft, key))
	if p.sexo == "f":
		p.barba = "nenhuma"


func outfit(p: Dictionary, id: String) -> void:
	var record: Dictionary = wardrobe.catalog.conjuntos[id]
	var pieces := wardrobe._clean(record, wardrobe._clean(initial, {}))
	if p.sexo == "f":
		pieces = wardrobe._clean(record.get("f", {}), pieces)
	p.merge(pieces, true)


func _pick(items: Array) -> Variant:
	return items[_rng.randi_range(0, items.size() - 1)]


func save_slot(index: int, p: Dictionary, title: String, mode: int) -> bool:
	var data := {}
	for key: String in fields:
		data[key] = value(p, key)
	var dest := path + str(index) + ".json"
	var file := FileAccess.open(dest + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"versao": 1, "nome": title.strip_edges(), "modo": mode, "valores": data}, "", false, true))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(dest + ".tmp", dest) == OK


func read_slot(index: int) -> Dictionary:
	var path_slot := path + str(index) + ".json"
	if not FileAccess.file_exists(path_slot):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path_slot)) != OK:
		return {}
	var data = json.data
	if not data is Dictionary or data.get("versao") != 1 or not data.get("valores") is Dictionary:
		return {}
	if typeof(data.get("modo")) not in [TYPE_INT, TYPE_FLOAT] or not data.get("nome") is String:
		return {}
	if data.modo != 0 and data.modo != 1:
		return {}
	var p := initial.duplicate(true)
	for key: String in fields:
		var v = data.valores.get(key)
		if options.has(key):
			if not v is String or not options[key].has(v):
				return {}
		elif palettes.has(key):
			if not v is String or not v.is_valid_html_color():
				return {}
		elif key == "heterocromia":
			if not v is bool:
				return {}
		else:
			if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(v):
				return {}
			var span := limits(key, data.modo)
			v = clampf(v, span[0], span[1])
			if key == "idade":
				v = roundi(v)
		_set_field(p, key, v)
	if p.sexo == "f":
		p.barba = "nenhuma"
	return {"nome": data.nome.left(24), "modo": int(data.modo), "aparencia": p}
