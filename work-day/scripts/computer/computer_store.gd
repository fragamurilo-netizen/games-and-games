class_name ComputerStore
extends RefCounted
## Disco ficcional por empresa, separado de elenco/memória social/campanha.
## Só records serializáveis, nunca a autorização de acesso do dia.
const VERSION := 1
const MAX_BYTES := 384 * 1024
const LIMIT := 90
const SECTIONS := ["notes", "agenda", "tasks", "messages", "tickets"]

var _path := ""
var _company := ""
var data: Dictionary = {}
var load_warning := ""


func open_company(cid: String, persist := true) -> void:
	_company = cid
	_path = "user://work_day_computer_%s.json" % cid if persist and DB.companies.has(cid) else ""
	data = {"serial": 0, "day": 0, "sim_day": 0, "notes": {}, "agenda": [], "tasks": [], "messages": [], "tickets": []}
	if _path == "" or not FileAccess.file_exists(_path):
		return
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		load_warning = "Não deu para ler o arquivo deste computador."
		_path = ""
		return
	var decoder := JSON.new()
	var decoded := decoder.parse(file.get_as_text())
	file.close()
	if decoded != OK:
		load_warning = "O arquivo existente não foi alterado: dados incompletos ou inválidos."
		_path = ""
		return
	var payload: Variant = decoder.data
	if not payload is Dictionary or payload.get("v") != VERSION or payload.get("company") != cid or not payload.get("data") is Dictionary:
		load_warning = "O arquivo existente não foi alterado: versão de dados não reconhecida."
		_path = ""
		return
	var stored: Dictionary = payload["data"]
	data["serial"] = maxi(0, int(stored.get("serial", 0)))
	data["day"] = maxi(0, int(stored.get("day", 0)))
	data["sim_day"] = maxi(0, int(stored.get("sim_day", 0)))
	for section: String in SECTIONS:
		var values: Variant = stored.get(section)
		if section == "notes" and values is Dictionary:
			for author: Variant in values:
				if data["notes"].size() >= LIMIT:
					break
				if author is String and values[author] is String:
					data["notes"][author] = str(values[author]).substr(0, 600)
		elif values is Array:
			for entry: Variant in values.slice(maxi(0, values.size() - LIMIT)):
				if entry is Dictionary and entry.get("id", "") is String and entry.get("id", "") != "":
					data[section].append(entry)


func new_id(prefix: String) -> String:
	data["serial"] = int(data["serial"]) + 1
	return "%s_%d" % [prefix, int(data["serial"])]


func put(section: String, row: Dictionary) -> bool:
	var list: Array = data[section]
	if list.size() >= LIMIT:
		return false
	list.append(row)
	return true


func save(day: int, simulation_day := -1) -> bool:
	data["day"] = maxi(int(data["day"]), day)
	if simulation_day >= 0:
		data["sim_day"] = simulation_day
	if _path == "":
		return load_warning == ""
	var text := JSON.stringify({"v": VERSION, "company": _company, "data": data})
	if text.to_utf8_buffer().size() > MAX_BYTES:
		return false
	var f := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(_path + ".tmp"), ProjectSettings.globalize_path(_path)) == OK
