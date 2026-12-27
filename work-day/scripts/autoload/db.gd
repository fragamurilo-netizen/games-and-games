extends Node
## Banco de dados do Work Day. Lê os JSON de data/ e guarda por id. Nada de conteúdo mora no
## código: funcionários, salas, móveis, ações do chefe, atividades, eventos e falas vêm daqui.

const DATA := "res://data"

var config: Dictionary = {}
var looks: Dictionary = {}          # paleta de pele e cabelo (appearance.json, herdado do Cidades Vivas)
var anatomy: Dictionary = {}        # crescimento, corpo e ancestralidade (anatomy.json)
var clothes: Dictionary = {}        # peças de roupa e calçados (clothes.json)
var surfaces: Dictionary = {}       # materiais procedurais (surfaces*.json)
var companies: Dictionary = {}      # tipos de empresa jogáveis (empresas.json)
var company: Dictionary = {}        # empresa escolhida nesta partida
var office: Dictionary = {}         # planta e móveis do escritório da empresa (escritorios/<id>.json)
var generation: Dictionary = {}     # nomes, histórias e cargos para gerar o resto do elenco (geracao.json)
var furniture: Dictionary = {}      # receitas dos móveis (moveis.json)
var traits: Dictionary = {}         # eixos de personalidade (personalidade.json)
var staff: Array = []               # elenco escrito à mão da empresa (funcionarios/<id>.json)
var activities: Dictionary = {}     # o que um funcionário pode fazer sozinho (atividades.json)
var boss_actions: Dictionary = {}   # o que o chefe pode fazer com alguém (acoes_chefe.json)
var events: Dictionary = {}         # eventos do escritório (eventos.json)
var lines: Dictionary = {}          # falas por contexto (falas.json)
var details: Dictionary = {}        # gostos, manias, vida pessoal e acessórios (detalhes.json)
var expressions: Dictionary = {}    # rosto, postura e jeito de andar por emoção (expressoes.json)
var pbr: Dictionary = {}
var objects: Dictionary = {}
var graphics: Dictionary = {}       # níveis de qualidade gráfica e luz do dia (graficos.json)
var errors: PackedStringArray = []


func _init() -> void:
	load_all()


func load_all() -> void:
	errors.clear()
	config = _read("config.json", {})
	pbr = _read("materiais_pbr.json", {})
	objects = _read("objetos.json", {})
	looks = _read("appearance.json", {})
	anatomy = _read("anatomy.json", {})
	clothes = _read("clothes.json", {})
	surfaces = _read("surfaces.json", {})
	surfaces.merge(_read("surfaces_interiores.json", {}))
	surfaces.merge(_read("surfaces_escritorio.json", {}))
	companies = _by_id(_read("empresas.json", []))
	generation = _read("geracao.json", {})
	furniture = _read("moveis.json", {})
	var extra: Dictionary = _read("moveis_extra.json", {})   # casa e sala de entrevista (estrutura)
	extra.erase("_doc")
	furniture.merge(extra)
	traits = _by_id(_read("personalidade.json", {}).get("tracos", []))
	activities = _by_id(_read("atividades.json", []))
	boss_actions = _by_id(_read("acoes_chefe.json", []))
	events = _by_id(_read("eventos.json", []))
	lines = _read("falas.json", {})
	details = _read("detalhes.json", {})
	expressions = _read("expressoes.json", {})
	graphics = _read("graficos.json", {})


func use_company(id: String) -> void:
	## Carrega a planta e o elenco da empresa escolhida.
	company = companies.get(id, {})
	if company.is_empty() and not companies.is_empty():
		company = companies.values()[0]
	var cid: String = company.get("id", id)
	office = _read("escritorios/%s.json" % company.get("escritorio", cid), {})
	staff = _read("funcionarios/%s.json" % company.get("elenco", cid), [])


func cfg(path: String, fallback: Variant = null) -> Variant:
	## Lê config com caminho "a.b.c".
	var cur: Variant = config
	for k in path.split("."):
		if cur is Dictionary and (cur as Dictionary).has(k):
			cur = cur[k]
		else:
			return fallback
	return cur


func line(context: String, rng: RandomNumberGenerator) -> String:
	var arr: Array = lines.get(context, [])
	if arr.is_empty():
		return ""
	return str(arr[rng.randi() % arr.size()])


func person(id: String) -> Dictionary:
	for p: Dictionary in staff:
		if p.get("id", "") == id:
			return p
	return {}


static func col(v: Variant, fallback := Color.WHITE) -> Color:
	if v is Color:
		return v
	if v is String and (v as String).length() > 0:
		return Color.from_string(v, fallback)
	if v is Array and (v as Array).size() >= 3:
		return Color(v[0], v[1], v[2], v[3] if v.size() > 3 else 1.0)
	return fallback


func _read(file: String, fallback: Variant) -> Variant:
	var path := DATA + "/" + file
	if not FileAccess.file_exists(path):
		errors.append("faltando: " + path)
		return fallback
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s:%d %s" % [path, j.get_error_line(), j.get_error_message()])
		push_error("JSON inválido em %s linha %d: %s" % [path, j.get_error_line(), j.get_error_message()])
		return fallback
	return j.data


func _by_id(arr: Variant) -> Dictionary:
	var out := {}
	if arr is Array:
		for e: Variant in arr:
			if e is Dictionary and (e as Dictionary).has("id"):
				out[e["id"]] = e
	return out
