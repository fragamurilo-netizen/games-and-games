extends RefCounted
## Os perfis só guardam ajustes visuais. Nem um JSON editado à mão pode
## conceder itens, trocar a chave herdada, mudar a semente ou criar um menor.
## O slot ativo vale tanto para Mundo Livre quanto para o diário de Maré Alta.

const COUNT := 3
const VERSION := 1
const LIMIT := 131072
const GENE := [-1.0, 1.0, 0.01]
static var path := "user://bastos_v1.json"

var active := 0
var slots := [{}, {}, {}]
var groups: Array = []
var fields := {}


func _init() -> void:
	groups = DB._read("bastos.json", {}).get("grupos", [])
	for group: Dictionary in groups:
		for spec: Array in group["campos"]:
			fields[spec[0]] = spec


func active_looks(base: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(path):
		return base.duplicate(true)
	read()
	return compose(base)


func _clean(changes: Dictionary) -> Dictionary:
	var clean := {}
	for key: String in fields:
		if not changes.has(key):
			continue
		var spec: Array = fields[key]
		var rule: Variant = spec[2] if spec.size() > 2 else GENE
		var value: Variant = changes[key]
		if rule is Array:
			if (value is int or value is float) and is_finite(value):
				var v := clampf(float(value), rule[0], rule[1])
				clean[key] = snappedf(v, rule[2])
		elif rule is Dictionary:
			if value is String and rule.has(value):
				clean[key] = value
		elif rule == "cor" and value is String:
			if value.length() == 7 and value.begins_with("#") and Color.html_is_valid(value):
				clean[key] = value.to_lower()
		elif rule == "sim_nao" and value is bool:
			clean[key] = value
		elif rule == "nome" and value is String:
			var first := ""
			for letter: String in value.left(24):
				if letter.to_lower() != letter.to_upper() or letter in [" ", "-", "'", "’"]:
					first += letter
			if not first.strip_edges().is_empty():
				clean[key] = first.strip_edges()
	return clean


func read() -> void:
	active = 0
	slots = [{}, {}, {}]
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > LIMIT:
		return
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return
	var doc: Dictionary = json.data
	var selected: Variant = doc.get("ativo")
	var profiles: Variant = doc.get("perfis")
	if doc.get("versao") != VERSION or not (selected is int or selected is float):
		return
	if not profiles is Array or profiles.size() != COUNT or not selected in [0.0, 1.0, 2.0]:
		return
	active = int(selected)
	for index in COUNT:
		if profiles[index] is Dictionary:
			slots[index] = _clean(profiles[index])


func save() -> Error:
	var clean := []
	for slot: Dictionary in slots:
		clean.append(_clean(slot))
	var text := JSON.stringify({"versao": VERSION, "ativo": active, "perfis": clean}, "", true, true)
	# Só substitui um perfil anterior depois de verificar a gravação inteira.
	var pending := path + ".tmp"
	var f := FileAccess.open(pending, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK or FileAccess.get_file_as_string(pending) != text:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(pending, path)


func compose(base: Dictionary) -> Dictionary:
	var looks := base.duplicate(true)
	var changes := _clean(slots[active])
	for key: String in changes:
		if key == "prenome":
			looks["nome"] = "%s Bastos" % changes[key]
		elif "." in key:
			var part := key.get_slice(".", 0)
			if not looks.get(part) is Dictionary:
				looks[part] = {}
			looks[part][key.get_slice(".", 1)] = changes[key]
		else:
			looks[key] = changes[key]
	if changes.has("rosto.olhos_cor") and not changes.has("rosto.olho_d_cor"):
		looks["rosto"]["olho_d_cor"] = Anatomy.derive(base)["rosto"]["olho_d_cor"]
	if changes.has("estampa_blusa.tipo") and not changes.has("estampa_blusa.cor2"):
		looks["estampa_blusa"]["cor2"] = fields["estampa_blusa.cor2"][3]
	if looks.get("sexo") == "f":
		looks["barba"] = "nenhuma"
	# Guarda o corte no perfil; só comprime o cabelo enquanto usa o chapéu.
	if looks.get("chapeu", "") != "" and looks.get("cabelo", "") not in ["careca", "raspado"]:
		looks["cabelo"] = "militar"
		looks["textura"] = "liso"
	return looks


## Exibe a genética efetiva, não um zero artificial para cada traço sem ajuste.
func values(base: Dictionary) -> Dictionary:
	var looks := compose(base)
	var derived := Anatomy.derive(looks)
	var values_by_key := {}
	for key: String in fields:
		var spec: Array = fields[key]
		var fallback: Variant = spec[3] if spec.size() > 3 else 0.0
		if spec.size() > 2 and spec[2] is Dictionary:
			fallback = spec[2].keys()[0]
		if key == "prenome":
			fallback = ""
		var part := key.get_slice(".", 0)
		var value: Variant
		if "." in key:
			var dict: Dictionary = derived.get(part, looks.get(part, {}))
			value = dict.get(key.get_slice(".", 1), fallback)
		else:
			value = looks.get(key, derived.get(key, fallback))
		values_by_key[key] = slots[active].get(key, value)
	return values_by_key
