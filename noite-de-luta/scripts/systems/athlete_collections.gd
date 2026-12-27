extends RefCounted
## Coleções locais. Uma única troca de arquivo inclui os modelos e o estado
## de ativação. Nomes, autores e identificadores nunca viram caminhos.
const Preset := preload("res://scripts/systems/athlete_preset.gd")
const Storage := preload("res://scripts/core/world_mod.gd")
const FORMAT := "CagePulse/colecao/1"
const PATH := "user://mods/colecoes.json"
const FIELDS := ["formato", "id", "nome", "autor", "licenca", "revisao", "jogo_min", "jogo_max", "requer", "modelos"]
const MAX_PACK := 1024 * 1024
const MAX_LIBRARY := 4 * MAX_PACK
const MAX_ITEMS := 24
const MAX_MODELS := 32


static func _id_ok(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 40:
		return false
	for c: String in value:
		if not "abcdefghijklmnopqrstuvwxyz0123456789-_".contains(c):
			return false
	return true


static func _version(value: Variant) -> int:
	if not value is String or value.length() > 11:
		return -1
	var parts: PackedStringArray = value.split(".")
	if parts.size() != 3:
		return -1
	var code := 0
	for part: String in parts:
		if not part.is_valid_int() or part != str(int(part)) or int(part) < 0 or int(part) > 999:
			return -1
		code = code * 1000 + int(part)
	return code


static func _revision(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 1 and value <= 999999 and value == int(value)


static func _parse(p: Variant) -> Dictionary:
	if not p is Dictionary or p.size() != FIELDS.size() or not p.has_all(FIELDS):
		return {}
	if not p.formato is String or p.formato != FORMAT or not _id_ok(p.id) or not _revision(p.revisao):
		return {}
	for key: String in ["nome", "autor", "licenca"]:
		var value: Variant = p[key]
		if not value is String or value.strip_edges().is_empty() or value.length() > 84 or not Preset.Edit._text_ok(value):
			return {}
	if _version(p.jogo_min) < 0 or _version(p.jogo_max) < _version(p.jogo_min):
		return {}
	if not p.requer is Dictionary or p.requer.size() >= MAX_ITEMS or p.requer.has(p.id):
		return {}
	for id: String in p.requer:
		if not _id_ok(id) or not _revision(p.requer[id]):
			return {}
	if not p.modelos is Array or p.modelos.is_empty() or p.modelos.size() > MAX_MODELS:
		return {}
	var names := {}
	for i in p.modelos.size():
		var model := Preset.decode(JSON.stringify(p.modelos[i]))
		if model.is_empty() or names.has(model.nome.strip_edges().to_lower()):
			return {}
		names[model.nome.strip_edges().to_lower()] = true
		p.modelos[i] = model
	return p


static func _read(path: String, limit: int) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > limit:
		return null
	var bytes := file.get_buffer(limit + 1)
	if bytes.is_empty() or bytes.size() > limit:
		return null
	var source := bytes.get_string_from_utf8()
	if source.to_utf8_buffer() != bytes:
		return null
	var json := JSON.new()
	return json.data if json.parse(source) == OK else null


static func read_pack(path: String) -> Dictionary:
	return _parse(_read(path, MAX_PACK))


## Uma biblioteca truncada fica intacta para recuperação. Os modelos pessoais
## ficam em outra pasta e continuam disponíveis.
static func library() -> Dictionary:
	var data := {"error":"", "items":{}}
	if not FileAccess.file_exists(PATH):
		return data
	var bad := {"error":I18n.t("Biblioteca de coleções ilegível. A gravação foi bloqueada."), "items":{}}
	var raw: Variant = _read(PATH, MAX_LIBRARY)
	if not raw is Array or raw.size() > MAX_ITEMS:
		return bad
	for row: Variant in raw:
		if not row is Dictionary or row.size() != 2 or not row.get("active") is bool:
			return bad
		var p := _parse(row.get("pack"))
		if p.is_empty() or data.items.has(p.id):
			return bad
		data.items[p.id] = row
	return data


## Analisa o grafo inteiro em até N passadas. Um ciclo nunca fica pronto.
## Não há recursão nem buscas repetidas por todos os caminhos possíveis.
static func issues(items: Dictionary) -> Dictionary:
	var pending := items.keys()
	var solved := {}
	var errors := {}
	var version := _version(ProjectSettings.get_setting("application/config/version", ""))
	while not pending.is_empty():
		var before := pending.size()
		for id: String in pending.duplicate():
			var row: Dictionary = items[id]
			var p: Dictionary = row.pack
			var waiting := false
			if not row.active:
				errors[id] = I18n.t("Desativada")
			elif version < _version(p.jogo_min) or version > _version(p.jogo_max):
				errors[id] = I18n.t("Requer CagePulse de %s a %s.") % [p.jogo_min, p.jogo_max]
			else:
				for dep: String in p.requer:
					if not items.has(dep) or items[dep].pack.revisao < p.requer[dep] or errors.has(dep):
						errors[id] = I18n.t("Ative %s na revisão %d ou mais recente.") % [dep, p.requer[dep]]
						break
					if not solved.has(dep):
						waiting = true
			if not waiting or errors.has(id):
				pending.erase(id)
				solved[id] = true
		if pending.size() == before:
			for id: String in pending:
				errors[id] = I18n.t("As dependências formam um ciclo.")
			break
	return errors


static func available() -> Array[Dictionary]:
	var items: Dictionary = library().items
	var blocked := issues(items)
	var packs: Array[Dictionary] = []
	for id: String in items:
		if not blocked.has(id):
			packs.append(items[id].pack)
	return packs


## Valida também na confirmação. Uma troca de revisão não pode tirar outra
## coleção de uso nem substituir a revisão atual por uma anterior.
static func install(pack: Dictionary, preview := false) -> String:
	var p := _parse(pack.duplicate(true))
	if p.is_empty() or JSON.stringify(p).to_utf8_buffer().size() > MAX_PACK:
		return I18n.t("Coleção inválida. Confira o formato e os modelos.")
	var data := library()
	if not data.error.is_empty():
		return data.error
	var items: Dictionary = data.items
	if items.has(p.id) and p.revisao <= items[p.id].pack.revisao:
		return I18n.t("A revisão instalada é igual ou mais recente.")
	items[p.id] = {"pack": p, "active": true}
	var problem := issues(items)
	if problem.has(p.id):
		return problem[p.id]
	return _commit(items, preview)


static func change(id: String, enable: bool, remove := false) -> String:
	var data := library()
	if not data.error.is_empty():
		return data.error
	var items: Dictionary = data.items
	if not items.has(id):
		return I18n.t("Coleção não encontrada.")
	if remove or not enable:
		for row: Dictionary in items.values():
			if row.active and row.pack.requer.has(id):
				return I18n.t("Desative primeiro a coleção %s.") % row.pack.nome
	if remove:
		items.erase(id)
	else:
		items[id].active = enable
		var problem := issues(items)
		if enable and problem.has(id):
			return problem[id]
	return _commit(items)


static func _commit(items: Dictionary, preview := false) -> String:
	var bytes := JSON.stringify(items.values()).to_utf8_buffer()
	if items.size() > MAX_ITEMS or bytes.size() > MAX_LIBRARY:
		return I18n.t("Biblioteca cheia. Remova outra coleção.")
	if not preview and (DirAccess.make_dir_recursive_absolute(Storage.ROOT) != OK or Storage._write(PATH, bytes) != OK):
		return I18n.t("Não foi possível salvar a coleção.")
	return ""
