extends Node
## Estado da campanha (autoload "Campanha"): em que papel o jogador está (chefe hoje, funcionário
## no futuro), em que cena (escritório, trajeto, casa), as necessidades dele, as opções do menu
## (censura com mosaico) e o salvamento. Nada de tela aqui: a interface e os sistemas leem e
## escrevem por esta fachada, então o mesmo estado vale com e sem tela (testes headless).
##
## Salvar: cada sistema que quer entrar no save se registra com `register(chave, objeto)`; o
## objeto precisa ter `to_save() -> Dictionary` e `from_save(d: Dictionary)`. O arquivo fica em
## user://work_day_save_<vaga>.json com versão, para dar para migrar depois.

signal scene_changed(scene: String)
signal needs_changed
signal settings_changed

const SAVE_VERSION := 1
const SETTINGS_PATH := "user://work_day_opcoes.json"
const NEEDS := ["fome", "sede", "energia", "higiene", "bexiga", "humor", "estresse"]
const NEED_START := {"fome": 0.3, "sede": 0.2, "energia": 0.85, "higiene": 0.9, "bexiga": 0.1, "humor": 0.6, "estresse": 0.25}

var role: PlayerRole
var scene := "escritorio"          # escritorio, trajeto, casa
var company_id := ""
var boss_sex := "m"
var day := 1
var needs: Dictionary = {}
var settings: Dictionary = {"censura_mosaico": false}
var _providers: Dictionary = {}


func _ready() -> void:
	reset()
	load_settings()


func reset(role_id := "chefe") -> void:
	role = PlayerRole.find(role_id)
	scene = "escritorio"
	day = 1
	needs = NEED_START.duplicate()
	_providers.clear()


# ------------------------------------------------------------------ cena e papel

func set_scene(s: String) -> void:
	if s == scene:
		return
	scene = s
	scene_changed.emit(s)


func set_role(role_id: String) -> bool:
	## Troca de papel (chefe -> funcionário). Só aceita papel liberado em data/papeis.json.
	var r := PlayerRole.find(role_id)
	if r == null or not r.unlocked:
		return false
	role = r
	return true


func is_boss() -> bool:
	return role != null and role.id == "chefe"


# ------------------------------------------------------------------ necessidades do jogador

func need(k: String) -> float:
	return float(needs.get(k, 0.5))


func apply_effects(ef: Dictionary) -> void:
	## Soma efeitos (0..1) nas necessidades; chaves desconhecidas são ignoradas.
	for k: String in ef:
		if k in NEEDS:
			needs[k] = clampf(need(k) + float(ef[k]), 0.0, 1.0)
	needs_changed.emit()


func pass_time(minutes: float, per_hour: Dictionary) -> void:
	## Necessidades andando sozinhas com o tempo (taxas por hora, de data/casa.json).
	var h := minutes / 60.0
	for k: String in per_hour:
		if k in NEEDS:
			needs[k] = clampf(need(k) + float(per_hour[k]) * h, 0.0, 1.0)
	# fome e cansaço pesam no humor
	needs["humor"] = clampf(need("humor") - maxf(0.0, need("fome") - 0.7) * 0.05 * h - maxf(0.0, 0.25 - need("energia")) * 0.05 * h, 0.0, 1.0)
	needs_changed.emit()


func needs_summary() -> String:
	var parts := PackedStringArray()
	for k: String in ["fome", "energia", "higiene", "humor", "estresse"]:
		parts.append("%s %d%%" % [k.capitalize(), int(round(need(k) * 100.0))])
	return "  ·  ".join(parts)


# ------------------------------------------------------------------ opções

## A censura com mosaico tem um lugar só: GameOptions (user://work_day_opcoes.cfg). O menu
## principal e o painel de estrutura mexem na mesma opção.
func censor_on() -> bool:
	return GameOptions.censura()


func set_setting(k: String, v: Variant) -> void:
	if k == "censura_mosaico":
		GameOptions.set_value("censura", bool(v))
	settings[k] = v
	save_settings()
	settings_changed.emit()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if d is Dictionary:
		settings.merge(d, true)


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings, " "))


# ------------------------------------------------------------------ salvar e carregar

func register(key: String, obj: Object) -> void:
	if obj != null and obj.has_method("to_save") and obj.has_method("from_save"):
		_providers[key] = obj


func unregister(key: String) -> void:
	_providers.erase(key)


func save_path(slot: String) -> String:
	return "user://work_day_save_%s.json" % slot.validate_filename()


func snapshot() -> Dictionary:
	var d := {"versao": SAVE_VERSION, "empresa": company_id, "chefe_sexo": boss_sex, "papel": role.id if role else "chefe",
		"cena": scene, "dia": day, "necessidades": needs.duplicate(), "sistemas": {}}
	for k: String in _providers:
		d["sistemas"][k] = (_providers[k] as Object).call("to_save")
	return d


func restore(d: Dictionary) -> void:
	company_id = str(d.get("empresa", company_id))
	boss_sex = str(d.get("chefe_sexo", boss_sex))
	role = PlayerRole.find(str(d.get("papel", "chefe")))
	scene = str(d.get("cena", "escritorio"))
	day = int(d.get("dia", 1))
	needs = NEED_START.duplicate()
	needs.merge(d.get("necessidades", {}), true)
	var sys: Dictionary = d.get("sistemas", {})
	for k: String in sys:
		if _providers.has(k):
			(_providers[k] as Object).call("from_save", sys[k])


func save_game(slot := "1") -> bool:
	var f := FileAccess.open(save_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(snapshot(), " "))
	return true


func read_save(slot := "1") -> Dictionary:
	if not FileAccess.file_exists(save_path(slot)):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path(slot)))
	return d if d is Dictionary else {}


func load_game(slot := "1") -> bool:
	var d := read_save(slot)
	if d.is_empty() or int(d.get("versao", 0)) > SAVE_VERSION:
		return false
	restore(d)
	return true
