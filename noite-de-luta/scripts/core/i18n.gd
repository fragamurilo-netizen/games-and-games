class_name I18n
extends RefCounted
## Idiomas do jogo. O texto-fonte é o português escrito direto no código e nos JSON de dados;
## os outros idiomas ficam em data/i18n/<idioma>.json no formato {"texto em pt": "tradução"}.
##
## Os Controls do Godot traduzem sozinhos o que recebem em .text (auto_translate), então a
## maior parte das telas não precisa chamar nada. Textos montados com "%s"/"%d" ou "{nome}"
## viram moldes: a chave "Semana %s" → "Week %s" traduz o texto pronto "Semana 12".
## Na tradução, "{1}", "{2}"... reordenam os trechos capturados; "[[m|f]]" escolhe pela
## concordância que o português marcou com {o}/{a}/{ao} na frase original.
## Textos que faltarem continuam aparecendo em português (nada quebra).
## tools/i18n_check.py lista o que falta; os passeios de tela com --i18n-miss=ARQ gravam o que
## apareceu na tela sem tradução.

const DEFAULT := "pt"
const LANGS: Array[String] = ["pt", "en", "es", "de", "fr", "ru", "zh"]
## Cada idioma escrito nele mesmo (é assim que quem não lê português acha o seu).
const LANG_NAMES: Array[String] = ["Português", "English", "Español", "Deutsch", "Français", "Русский", "中文"]
const _LOCALES := {"pt": "pt_BR", "en": "en", "es": "es", "de": "de", "fr": "fr", "ru": "ru", "zh": "zh_CN"}

static var lang: String = DEFAULT
static var _tables: Dictionary = {} # idioma → PatternTranslation
## Textos que chegaram à tela sem tradução (só quando `log_misses`, para as ferramentas).
static var log_misses := false
static var misses: Dictionary = {}
## Arquivo onde cada texto sem tradução entra numa linha (JSON), assim que aparece.
static var miss_path := ""


## Idioma do aparelho, se o jogo tiver; senão inglês.
static func detect() -> String:
	var l := OS.get_locale_language()
	if l in LANGS:
		return l
	return "en"


## Aplica o idioma (chamado ao abrir o app e ao trocar nas Opções).
static func apply(code: String) -> void:
	if code == "" or code not in LANGS:
		code = detect()
	lang = code
	# Só a tabela do idioma escolhido fica registrada: o Godot cai no locale "en" como
	# reserva, então deixar o inglês carregado traduziria até quando o jogo está em português.
	for other in _tables:
		TranslationServer.remove_translation(_tables[other])
	if code != DEFAULT:
		if not _tables.has(code):
			var t := _build(code)
			if t != null:
				_tables[code] = t
		if _tables.has(code):
			TranslationServer.add_translation(_tables[code])
	TranslationServer.set_locale(_LOCALES[code])


## Antes de o jogo fechar: tira as tabelas do TranslationServer e solta as referências.
## Sem isso a tabela (um objeto de script) sobrevive ao próprio script e o Godot aborta na saída.
static func shutdown() -> void:
	for code in _tables:
		TranslationServer.remove_translation(_tables[code])
	_tables.clear()


## Traduz um texto que não vai para um Control (desenhado à mão, comparado, cortado).
static func t(text: String) -> String:
	if lang == DEFAULT or text == "":
		return text
	var table: PatternTranslation = _tables.get(lang, null)
	if table == null:
		return text
	var out := table.lookup(text)
	return text if out == "" else out


## Tradução com contexto: a chave "contexto|texto" do catálogo vale antes da do texto sozinho
## (a mesma palavra em português com dois sentidos: "Mosca" é categoria e é barba).
static func tc(ctx: String, text: String) -> String:
	if lang == DEFAULT or text == "":
		return text
	var table: PatternTranslation = _tables.get(lang, null)
	if table == null:
		return text
	var out := table.exact(ctx + "|" + text)
	return out if out != "" else t(text)


## Só a chave com contexto "ctx|texto"; sem ela o texto volta como veio (e segue para a tradução
## comum do Control, se for o caso). "nivel|Médio" (volume, ritmo) contra "Médio" (o peso).
static func ctx(c: String, text: String) -> String:
	var table: PatternTranslation = _tables.get(lang, null)
	if lang == DEFAULT or table == null:
		return text
	var out := table.exact(c + "|" + text)
	return out if out != "" else text


## Palavra de marca (nome de equipe, organização ou arena): só a chave "marca|palavra", nunca o
## sentido comum ("Samurai" o coque, "Âncora" a barba). Sem chave, fica como está.
static func brand(word: String) -> String:
	return ctx("marca", word)


## Formas da tradução separadas por "|" no catálogo ([texto] se não houver tradução).
static func forms(text: String) -> PackedStringArray:
	var table: PatternTranslation = _tables.get(lang, null)
	if lang == DEFAULT or table == null:
		return PackedStringArray([text])
	var f := table.forms(text)
	return f if not f.is_empty() else PackedStringArray([text])


static func is_pt() -> bool:
	return lang == DEFAULT


## Idiomas sem espaço entre palavras e sem caixa alta.
static func is_cjk() -> bool:
	return lang == "zh"


static func lang_name(code: String) -> String:
	var i := LANGS.find(code)
	return LANG_NAMES[i] if i >= 0 else code


static func _build(code: String) -> PatternTranslation:
	var path := "res://data/i18n/%s.json" % code
	if not FileAccess.file_exists(path):
		push_warning("I18n: sem arquivo de tradução para '%s'" % code)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("I18n: %s inválido" % path)
		return null
	var t := PatternTranslation.new()
	t.locale = _LOCALES[code]
	t.lang = code
	t.load_entries(parsed)
	t.people = _people_names()
	t.places = _place_names()
	t.regions = _regions
	return t


## Nomes e sobrenomes que o gerador usa (data/names): a tradução não mexe neles dentro das frases.
static var _people: Dictionary = {}


static func _people_names() -> Dictionary:
	if _people.is_empty():
		for path: String in ["res://data/names/names.json", "res://data/names/fight_names.json"]:
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not j is Dictionary:
				continue
			var cult: Dictionary = (j as Dictionary).get("cultures", {})
			for c in cult:
				if cult[c] is Dictionary:
					for list in ["first", "last", "compound"]:
						for n in (cult[c] as Dictionary).get(list, []):
							_people[String(n)] = true
			var fem: Variant = (j as Dictionary).get("female", {})
			if fem is Dictionary:
				for c in fem:
					if fem[c] is Array:
						for n in fem[c]:
							_people[String(n)] = true
	return _people


## Cidades de onde vêm os lutadores (nações, terras da biografia e lendas): a tradução não mexe
## nelas ("Rio de Janeiro", "Juiz de Fora").
static var _places: Dictionary = {}
static var _regions: Dictionary = {}


static func _place_names() -> Dictionary:
	if _places.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/nations.json"))
		if j is Dictionary:
			var nats: Dictionary = (j as Dictionary).get("nations", {})
			for code in nats:
				for c in (nats[code] as Dictionary).get("cities", []):
					if c is Array and not (c as Array).is_empty():
						_places[String(c[0])] = true
						if (c as Array).size() > 2 and String(c[2]) != "":
							_regions[String(c[2])] = true
		j = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/bio.json"))
		if j is Dictionary:
			var homes: Dictionary = (j as Dictionary).get("homes", {})
			for nat in homes:
				if not homes[nat] is Dictionary:
					continue
				for c in homes[nat]:
					if homes[nat][c] is Dictionary:
						for city in (homes[nat][c] as Dictionary).get("cities", []):
							_places[String(city)] = true
						if String((homes[nat][c] as Dictionary).get("region", "")) != "":
							_regions[String(homes[nat][c]["region"])] = true
		j = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/historia.json"))
		if j is Dictionary:
			var legs: Dictionary = (j as Dictionary).get("lendas", {})
			for k in legs:
				var city := String((legs[k] as Dictionary).get("c", ""))
				if city != "":
					_places[city] = true
	return _places


static func note_miss(src: String) -> void:
	if misses.has(src) or misses.size() >= 20000:
		return
	misses[src] = true
	if miss_path == "":
		return
	var f := FileAccess.open(miss_path, FileAccess.READ_WRITE if FileAccess.file_exists(miss_path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(src))
