extends RefCounted
## Um conjunto por ocasião. Guardamos apenas as peças e suas cores.
## O rosto, a idade e o corpo vêm sempre da ficha atual, mesmo após meses de treino.

const COLORS := ["cor_blusa", "cor_calca", "cor_calcado"]
const PRINTS := ["estampa_blusa", "estampa_calca"]

var catalog: Dictionary
var initial: Dictionary
var outfits: Dictionary = {}
var active := "casual"
var selected := "casual"


func _init() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/armario.json"))
	for key: String in PRINTS:
		catalog.opcoes[key] = catalog.estampas


func _clean(source: Dictionary, defaults: Dictionary) -> Dictionary:
	# Restringe os campos gravados à escolha de roupas. Fichas antigas têm só parte deles.
	var result := defaults.duplicate()
	for key: String in catalog.opcoes:
		var choice = source.get(key)
		if choice is Dictionary and key in PRINTS:
			choice = choice.get("tipo")
		if choice is String and catalog.opcoes[key].has(choice):
			result[key] = choice
	for key: String in COLORS:
		var color = source.get(key)
		if color is String and color.is_valid_html_color():
			result[key] = color
	return result


func begin(looks: Dictionary, saved: Dictionary) -> void:
	var base: Dictionary = catalog.conjuntos.casual
	var defaults := _clean(base, {"oculos": "", "chapeu": "", "estampa_blusa": "liso", "estampa_calca": "liso"})
	var origin: Variant = saved.get("inicial", looks)
	initial = _clean(origin if origin is Dictionary else looks, defaults)
	active = str(saved.get("atual", "casual"))
	if not catalog.conjuntos.has(active):
		active = "casual"
	selected = active
	outfits.clear()
	var stored = saved.get("conjuntos", {})
	for key: String in catalog.conjuntos:
		var record: Dictionary = catalog.conjuntos[key]
		var pieces := _clean(record, defaults)
		if looks.get("sexo") == "f":
			pieces = _clean(record.get("f", {}), pieces)
		if key == "casual":
			pieces = initial.duplicate()
		elif initial.oculos == "grau" and not record.has("oculos"):
			pieces.oculos = "grau"
		var preset = stored.get(key) if stored is Dictionary else null
		outfits[key] = _clean(preset, pieces) if preset is Dictionary else pieces


func has_dress() -> bool:
	return DB.clothes.pecas[outfits[selected].blusa].has("saia")


func apply_to(looks: Dictionary) -> Dictionary:
	var target := looks.duplicate(true)
	target.merge(outfits[selected], true)
	# Preserva a escolha da parte de baixo quando o jogador experimenta um vestido.
	if has_dress():
		target.calca = "nenhuma"
		target.estampa_calca = "liso"
	target.cinto = target.calca == "calca_social"
	target.chinelo = target.calcado == "chinelo"
	return target


func snapshot() -> Dictionary:
	return {"inicial": initial.duplicate(), "atual": selected, "conjuntos": outfits.duplicate(true)}
