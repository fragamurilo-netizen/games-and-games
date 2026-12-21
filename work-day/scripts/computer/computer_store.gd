class_name ComputerStore
extends RefCounted
## Disco ficcional por empresa, separado de elenco/memória social/campanha.
## Só records serializáveis, nunca a autorização de acesso do dia.
const VERSION := 1
const MAX_BYTES := 384 * 1024
const LIMIT := 90
const SECTIONS := ["notes", "agenda", "tasks", "messages", "tickets", "files"]

var _path := ""
var _company := ""
var data: Dictionary = {}
var load_warning := ""


func open_company(cid: String, persist := true) -> void:
	load_warning = ""
	_company = cid
	_path = "user://work_day_computer_%s.json" % cid if persist and DB.companies.has(cid) else ""
	data = {"serial": 0, "day": 0, "notes": {}, "agenda": [], "tasks": [], "messages": [], "tickets": [], "files": []}
	if _path == "" or not FileAccess.file_exists(_path):
		return
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		load_warning = "Não deu para ler o arquivo deste computador."
		_path = ""
		return
	var payload: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not payload is Dictionary or payload.get("v") != VERSION or payload.get("company") != cid or not payload.get("data") is Dictionary:
		load_warning = "O arquivo existente não foi alterado: versão de dados não reconhecida."
		_path = ""
		return
	var stored: Dictionary = payload["data"]
	data["serial"] = maxi(0, int(stored.get("serial", 0)))
	data["day"] = maxi(0, int(stored.get("day", 0)))
	for section: String in SECTIONS:
		var values: Variant = stored.get(section)
		if section == "notes" and values is Dictionary:
			for author: Variant in values:
				if data["notes"].size() >= LIMIT:
					break
				if author is String and values[author] is String:
					data["notes"][author] = str(values[author]).substr(0, 600)
		elif section != "notes" and values is Array:
			for entry: Variant in values.slice(maxi(0, values.size() - LIMIT)):
				if entry is Dictionary and entry.get("id", "") is String and entry.get("id", "") != "":
					if section != "files" or _valid_file(entry):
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


func save(day: int) -> bool:
	data["day"] = maxi(int(data["day"]), day)
	if _path == "":
		return load_warning == ""
	var text := JSON.stringify({"v": VERSION, "company": _company, "data": data})
	if text.to_utf8_buffer().size() > MAX_BYTES:
		return false
	var f := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	if not f.store_string(text):
		f.close()
		return false
	f.flush()
	var written := f.get_error() == OK
	f.close()
	if not written:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(_path + ".tmp"), ProjectSettings.globalize_path(_path)) == OK


## Só publica as alterações depois da troca atômica do arquivo. O instantâneo é
## criado por comando ou mudança de estado, nunca por quadro.
func commit(before: Dictionary, day: int) -> bool:
	if save(day):
		return true
	data = before
	return false


static func _valid_file(entry: Dictionary) -> bool:
	for key: String in ["kind", "owner", "title", "body", "clock", "project"]:
		if not entry.get(key) is String:
			return false
	for key: String in ["day", "revision"]:
		if typeof(entry.get(key)) not in [TYPE_INT, TYPE_FLOAT] or int(entry[key]) < 0:
			return false
	if entry.owner == "" or entry.title == "":
		return false
	match entry.kind:
		"draft":
			return not entry.has("peer")
		"copy":
			return entry.get("peer") is String and entry.peer != ""
		"delivery":
			if entry.get("peer") != "_chefe" or not entry.get("project_name") is String or not entry.get("instruction") is String:
				return false
			if entry.get("status") == "working":
				return typeof(entry.get("work_day")) in [TYPE_INT, TYPE_FLOAT] and typeof(entry.get("finish")) in [TYPE_INT, TYPE_FLOAT]
			return entry.get("status") in ["queued", "review", "revise", "approved", "canceled"]
	return false
