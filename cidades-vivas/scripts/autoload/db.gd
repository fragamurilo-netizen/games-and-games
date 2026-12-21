extends Node
## Banco de dados do jogo. Lê tudo o que está em data/ (JSON) e guarda por id. Nada de conteúdo
## mora no código: NPCs, móveis, prédios, cidades, veículos, empregos e falas vêm daqui.
## Para criar conteúdo novo basta acrescentar JSON (ver docs/CONTEUDO.md).

const DATA := "res://data"

var config: Dictionary = {}
var needs: Array = []                 # lista ordenada (a ordem é a do painel)
var need_ids: PackedStringArray = []
var activities: Dictionary = {}
var objects: Dictionary = {}
var items: Dictionary = {}
var jobs: Dictionary = {}
var traits: Dictionary = {}
var names: Dictionary = {}
var looks: Dictionary = {}
var anatomy: Dictionary = {}        # crescimento, corpo e ancestralidade (data/anatomy.json)
var wardrobe: Dictionary = {}       # combinações para a rotina, por profissão e lugar
var clothes: Dictionary = {}        # peças de roupa, roupa de baixo e calçados (data/clothes.json)
var vehicles: Dictionary = {}
var lines: Dictionary = {}
var crimes: Dictionary = {}
var actions: Dictionary = {}        # catálogo do ActionGate (data/actions.json)
var loot: Dictionary = {}
var surfaces: Dictionary = {}
var street: Dictionary = {}          # acabamento de rua: calçada por lote, meio-fio, rampas (data/rua.json)
var weapons: Dictionary = {}        # armas por id (data/weapons.json, "armas")
var arms: Dictionary = {}           # o arquivo inteiro: calibres, munição, mods, resistência, violência, regiões
var calibres: Dictionary = {}
var buildings: Dictionary = {}
var cities: Dictionary = {}
var rides: Dictionary = {}          # bicicleta, skate e surf (data/rides.json)
var horses: Dictionary = {}         # raças, pelagens, nomes e montaria (data/horses.json)
var animals: Dictionary = {}        # bichos do campo e do mato (data/animais.json)
var fishing: Dictionary = {}        # peixes, iscas, águas e briga (data/fishing.json)
var story: Dictionary = {}          # campanha Maré Alta (data/story/mare_alta.json)
var characters: Dictionary = {}     # elenco da história (data/personagens.json)
var minigames: Dictionary = {}      # catálogo do cap. 15 (data/minigames.json)
var interiors: Dictionary = {}      # regras do gerador de interiores (data/interiors/*.json, por nome do arquivo)
var errors: PackedStringArray = []


func _init() -> void:
	load_all()


func load_all() -> void:
	errors.clear()
	config = _read("config.json", {})
	needs = _read("needs.json", [])
	need_ids.clear()
	for n in needs:
		need_ids.append(n["id"])
	activities = _by_id(_read("activities.json", []))
	objects = _by_id(_read("objects.json", []))
	items = _by_id(_read("items.json", []))
	jobs = _by_id(_read("jobs.json", []))
	traits = _by_id(_read("traits.json", []))
	names = _read("names.json", {})
	looks = _read("appearance.json", {})
	anatomy = _read("anatomy.json", {})
	clothes = _read("clothes.json", {})
	wardrobe = _read("life/figurino.json", {})
	vehicles = _by_id(_read("vehicles.json", []))
	lines = _read("lines.json", {})
	crimes = _by_id(_read("crimes.json", []))
	actions = _by_id(_read("actions.json", []))
	loot = _read("loot.json", {})
	surfaces = _read("surfaces.json", {})
	street = _read("rua.json", {})
	arms = _read("weapons.json", {})
	weapons = _by_id(arms.get("armas", []))
	calibres = _by_id(arms.get("calibres", []))
	rides = _read("rides.json", {})
	horses = _read("horses.json", {})
	animals = _read("animais.json", {})
	fishing = _read("fishing.json", {})
	story = _read("story/mare_alta.json", {})
	characters = _by_id(_read("personagens.json", []))
	minigames = _read("minigames.json", {})
	buildings = _read_dir("buildings")
	cities = _read_dir("cities")
	# catálogos extras: data/objects/*.json e data/vehicles/*.json somam aos arquivos principais
	surfaces.merge(_read("surfaces_interiores.json", {}))
	surfaces.merge(_read("surfaces_servicos.json", {}))
	objects.merge(_read_list_dir("objects"))
	vehicles.merge(_read_list_dir("vehicles"))
	interiors.clear()
	var di := DirAccess.open(DATA + "/interiors")
	if di:
		for f in di.get_files():
			if not f.ends_with(".json"):
				continue
			# "arranjos.servicos.json" soma ao "arranjos.json" (catálogos de cada frente)
			var key := f.get_basename().get_slice(".", 0)
			var part: Variant = _read("interiors/" + f, {})
			if not part is Dictionary:
				continue
			if interiors.has(key):
				(interiors[key] as Dictionary).merge(part, true)
			else:
				interiors[key] = part


func cfg(path: String, fallback: Variant = null) -> Variant:
	## Lê config com caminho "a.b.c".
	var cur: Variant = config
	for k in path.split("."):
		if cur is Dictionary and (cur as Dictionary).has(k):
			cur = cur[k]
		else:
			return fallback
	return cur


func need(id: String) -> Dictionary:
	for n in needs:
		if n["id"] == id:
			return n
	return {}


func line(context: String, rng: RandomNumberGenerator = null) -> String:
	var arr: Array = lines.get(context, [])
	if arr.is_empty():
		return ""
	if rng:
		return arr[rng.randi() % arr.size()]
	return arr[randi() % arr.size()]


static func col(v: Variant, fallback := Color.WHITE) -> Color:
	if v is Color:
		return v
	if v is String and (v as String).length() > 0:
		return Color.from_string(v, fallback)
	if v is Array and (v as Array).size() >= 3:
		return Color(v[0], v[1], v[2], v[3] if v.size() > 3 else 1.0)
	return fallback


static func v3(a: Variant, fallback := Vector3.ZERO) -> Vector3:
	if a is Array:
		match (a as Array).size():
			2: return Vector3(a[0], 0.0, a[1])
			3: return Vector3(a[0], a[1], a[2])
	return fallback


func _read(file: String, fallback: Variant) -> Variant:
	var path := DATA + "/" + file
	if not FileAccess.file_exists(path):
		errors.append("faltando: " + path)
		return fallback
	var txt := FileAccess.get_file_as_string(path)
	var j := JSON.new()
	if j.parse(txt) != OK:
		errors.append("%s:%d %s" % [path, j.get_error_line(), j.get_error_message()])
		push_error("JSON inválido em %s linha %d: %s" % [path, j.get_error_line(), j.get_error_message()])
		return fallback
	return j.data


func _read_dir(sub: String) -> Dictionary:
	var out := {}
	var d := DirAccess.open(DATA + "/" + sub)
	if d == null:
		return out
	var files := d.get_files()
	files.sort()
	for f in files:
		if not f.ends_with(".json"):
			continue
		var data: Variant = _read(sub + "/" + f, null)
		if data is Dictionary:
			out[data.get("id", f.get_basename())] = data
		elif data is Array:
			for e in data:
				out[e["id"]] = e
	return out


func _read_list_dir(sub: String) -> Dictionary:
	## Pasta de catálogos: cada arquivo é uma lista de entradas com "id" (como objects.json).
	var out := {}
	var d := DirAccess.open(DATA + "/" + sub)
	if d == null:
		return out
	var files := d.get_files()
	files.sort()
	for f in files:
		if f.ends_with(".json"):
			out.merge(_by_id(_read(sub + "/" + f, [])), true)
	return out


func _by_id(arr: Variant) -> Dictionary:
	var out := {}
	if arr is Array:
		for e in arr:
			if e is Dictionary and e.has("id"):
				out[e["id"]] = e
	return out


## Ao fechar: solta os moldes de veículo guardados fora da árvore (VehicleCache), senão o Godot
## acusa nós, malhas e materiais vazados na saída (e a verificação do GitHub reprova).
func _exit_tree() -> void:
	VehicleCache.clear()
