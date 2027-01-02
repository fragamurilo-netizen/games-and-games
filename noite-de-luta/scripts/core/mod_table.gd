class_name ModTable
extends RefCounted
## O jeito fácil de encher um pacote: uma planilha ou lista colada, e imagens com o nome de quem
## elas mostram. A mesma leitura serve ao editor do jogo e ao zip que chega sem manifesto.
##
## Planilha: uma linha por nome, com ponto e vírgula, tabulação ou vírgula. Também vale
## "Nome do jogo = Nome novo (Apelido)".

const PARTS := {"atletas": ["jogo", "nome", "apelido"], "academias": ["jogo", "nome", "cor1", "cor2", "sigla", "cidade"],
	"ligas": ["jogo", "nome", "sigla", "cor", "painel", "lema", "canal"]}
const PICTURES := ["png", "jpg", "jpeg", "webp"]
static var _index := {}
## As colunas da ficha na planilha completa dos atletas; os atributos entram com o nome que têm no jogo.
const SHEET := {"país": "nation", "cidade": "city", "idade": "age", "altura": "height_cm", "envergadura": "reach_cm", "peso": "natural_kg",
	"estilo": "base", "segundo estilo": "base2", "guarda": "stance", "potencial": "potential", "popularidade": "popularity"}
const STANCES := {"destra": "orthodox", "ortodoxa": "orthodox", "canhota": "southpaw", "alternada": "switch"}
static var _columns := {}


## Título da coluna → campo da ficha.
static func columns() -> Dictionary:
	if _columns.is_empty():
		for title: String in SHEET:
			_columns[key_of(title)] = SHEET[title]
			_columns[key_of(SHEET[title])] = SHEET[title]
		for key: String in Fighter.ATTRS:
			_columns[key_of(String(Fighter.ATTR_NAMES.get(key, key)))] = key
			_columns[key_of(key)] = key
	return _columns


## "Brasil" vira "BRA", "Muay thai" vira "muay_thai", "canhota" vira "southpaw".
static func _entry(field: String, text: String) -> String:
	var key := key_of(text)
	match field:
		"nation":
			for code: String in DataDB.nations_doc().nations:
				if key in [key_of(code), key_of(DataDB.nation_name(code)), key_of(I18n.t(DataDB.nation_name(code)))]:
					return code
		"base", "base2":
			for id: String in Styles.bases():
				if key in [key_of(id), key_of(Styles.name(id))]:
					return id
		"stance":
			for word: String in STANCES:
				if key in [key_of(word), key_of(STANCES[word])]:
					return STANCES[word]
		"height_cm", "reach_cm", "natural_kg":
			# "1,80", "1,80 m" e "180 cm" são a mesma altura.
			var n := float(text.replace(",", "."))
			return str(roundi(n * 100.0)) if field != "natural_kg" and n > 0.0 and n < 3.0 else str(snappedf(n, 0.1) if field == "natural_kg" else float(roundi(n)))
	return text


## Todos os nomes do mundo fictício que um pacote pode trocar, na forma original do jogo.
static func names(part: String) -> Array:
	var out := {}
	match part:
		"atletas":
			var book := DataDB._load(MirrorWorld.BOOK)
			for name: String in book.get("nomes", []):
				out[name] = true
			for name: String in (book.get("pessoas", {}) as Dictionary).values():
				out[name] = true
		"academias":
			for name: String in (DataDB._load(MirrorWorld.BOOK).get("academias", {}) as Dictionary).values():
				out[name] = true
			for card: Dictionary in preload("res://scripts/systems/real_gyms.gd").directory().values():
				out[String(card.mirror)] = true
		"ligas":
			for id: String in MirrorBrands.BRANDS:
				out[String(MirrorBrands.BRANDS[id][2])] = true
	return out.keys()


static func key_of(text: String) -> String:
	return RealPhotos.slug(text, "").replace("-", "")


## O nome do jogo que o jogador quis dizer: sem acento, maiúscula ou traço. "" quando não existe.
static func find(part: String, text: String) -> String:
	if not _index.has(part):
		var table := {}
		for name: String in names(part):
			table[key_of(name)] = name
		if part == "ligas":
			for id: String in MirrorBrands.BRANDS:
				table[key_of(String(MirrorBrands.BRANDS[id][1]))] = String(MirrorBrands.BRANDS[id][2])
		_index[part] = table
	var key := key_of(text)
	return String((_index[part] as Dictionary).get(key, "")) if key != "" else ""


## {linhas: {nome do jogo: linha do manifesto}, sobras: [o que não foi reconhecido]}
static func parse(part: String, text: String) -> Dictionary:
	var out := {"linhas": {}, "sobras": []}
	var fields: Array = PARTS[part]
	var plain := text.replace("\r\n", "\n").replace("\r", "\n").trim_prefix("\ufeff")
	var sep := _separator(plain)
	for line: String in plain.split("\n", false):
		if line.strip_edges() == "" or line.begins_with("#"):
			continue
		var cells := _cells(line, sep)
		if cells.size() < 2 or cells[0] == "":
			out.sobras.append(line.strip_edges().left(60))
			continue
		if cells[0].to_lower() in ["jogo", "nome do jogo", "original"]:
			fields = _header(part, cells)
			continue
		var raw := {}
		for i in mini(cells.size(), fields.size()):
			if cells[i] == "" or fields[i] == "":
				continue
			if String(fields[i]).begins_with("ficha:"):
				var field := String(fields[i]).trim_prefix("ficha:")
				(raw.get_or_add("ficha", {}) as Dictionary)[field] = _entry(field, cells[i])
			else:
				raw[fields[i]] = cells[i]
		raw.erase("jogo")
		var name := find(part, cells[0])
		if name == "":
			out.sobras.append(cells[0].left(60))
			continue
		for key: String in ModPacks.COLORS[part]:
			if raw.has(key) and Color.html_is_valid(raw[key]):
				raw[key] = "#" + String(raw[key]).trim_prefix("#")
		if String(raw.get("nome", "")) == name:
			raw.erase("nome")
		var row := ModPacks.clean(part, raw)
		if not row.is_empty():
			out.linhas[name] = (out.linhas.get(name, {}) as Dictionary).merged(row, true)
	return out


static func _header(part: String, cells: PackedStringArray) -> Array:
	const WORDS := {"nome novo": "nome", "novo": "nome", "cor 1": "cor1", "cor 2": "cor2", "destaque": "cor", "fundo": "painel"}
	var out := []
	for i in cells.size():
		var word := cells[i].to_lower()
		word = String(WORDS.get(word, word))
		if i == 0:
			out.append("jogo")
		elif word in PARTS[part]:
			out.append(word)
		else:
			out.append("ficha:" + String(columns()[key_of(word)]) if part == "atletas" and columns().has(key_of(word)) else "")
	return out


static func _separator(text: String) -> String:
	var best := ""
	var most := 0
	for sep: String in ["\t", ";", " = ", ","]:
		var n := text.count(sep)
		if n > 0 and (best == "" or (sep != "," and n > most)):
			best = sep
			most = n
	return best if best != "" else "="


static func _cells(line: String, sep: String) -> PackedStringArray:
	var out := PackedStringArray()
	if sep.strip_edges() == "=":
		# "Nome do jogo = Nome novo (Apelido)"
		out.append(line.get_slice(sep, 0).strip_edges())
		var rest := line.substr(line.find(sep) + sep.length()).strip_edges() if sep in line else ""
		if rest == "":
			return out
		var open := rest.rfind("(")
		if open >= 0 and rest.ends_with(")"):
			out.append(rest.left(open).strip_edges())
			out.append(rest.substr(open + 1).trim_suffix(")").strip_edges())
		else:
			out.append(rest)
		return out
	var cell := ""
	var quoted := false
	var i := 0
	while i < line.length():
		var c := line[i]
		if c == "\"":
			if quoted and i + 1 < line.length() and line[i + 1] == "\"":
				cell += c
				i += 1
			else:
				quoted = not quoted
		elif c == sep and not quoted:
			out.append(cell.strip_edges())
			cell = ""
		else:
			cell += c
		i += 1
	out.append(cell.strip_edges())
	return out


## Planilha salva pelo Excel antigo vem em Windows-1252, não em UTF-8.
static func text_of(bytes: PackedByteArray) -> String:
	if bytes.size() >= 2 and bytes[0] == 0xFF and bytes[1] == 0xFE:
		return bytes.slice(2).get_string_from_utf16()
	var need := 0
	for b: int in bytes:
		if need > 0:
			if b & 0xC0 != 0x80:
				return _latin(bytes)
			need -= 1
		elif b >= 0x80:
			need = 1 if b & 0xE0 == 0xC0 else (2 if b & 0xF0 == 0xE0 else (3 if b & 0xF8 == 0xF0 else -1))
			if need < 0:
				return _latin(bytes)
	return bytes.get_string_from_utf8() if need == 0 else _latin(bytes)


static func _latin(bytes: PackedByteArray) -> String:
	const HIGH := {0x91: "‘", 0x92: "’", 0x93: "“", 0x94: "”", 0x96: "–", 0x97: "—", 0x8A: "Š", 0x9A: "š", 0x8E: "Ž", 0x9E: "ž"}
	var out := PackedStringArray()
	for b: int in bytes:
		out.append(String(HIGH[b]) if HIGH.has(b) else char(b))
	return "".join(out)


## A planilha pronta para preencher, já com o que o pacote troca. `list` são os nomes do jogo. `full` acrescenta
## a ficha do atleta: país, medidas, estilo e todos os atributos.
static func sheet(part: String, list: Array, rows: Dictionary, full := false) -> String:
	var fields: Array = PARTS[part]
	var heads := PackedStringArray(fields)
	var extra := []
	if full and part == "atletas":
		for title: String in SHEET:
			heads.append(title)
			extra.append(SHEET[title])
		for key: String in Fighter.ATTRS:
			heads.append(String(Fighter.ATTR_NAMES.get(key, key)).to_lower())
			extra.append(key)
	var out := PackedStringArray([";".join(heads)])
	for name: String in list:
		var row: Dictionary = rows.get(name, {})
		var cells := PackedStringArray([_cell(name)])
		for i in range(1, fields.size()):
			cells.append(_cell(String(row.get(fields[i], ""))))
		for key: String in extra:
			var v: Variant = (row.get("ficha", {}) as Dictionary).get(key, "")
			cells.append(_cell(String.num(v, 1).trim_suffix(".0") if v is float else str(v)))
		out.append(";".join(cells))
	# O Excel só reconhece os acentos com esta marca no começo.
	return "\ufeff" + "\n".join(out) + "\n"


static func _cell(text: String) -> String:
	return "\"" + text.replace("\"", "\"\"") + "\"" if ";" in text or "\"" in text else text


## De quem é a imagem, pelo nome do arquivo: "Alan Peres.jpg", "alan_peres-2.png".
static func owner(part: String, file: String) -> String:
	var stem := file.uri_decode().get_file().get_basename()
	var name := find(part, stem)
	if name == "":
		name = find(part, RegEx.create_from_string("[ _.-]*\\(?\\d+\\)?$").sub(stem, ""))
	return name


## Monta um manifesto para o zip que não trouxe um. A pasta diz o assunto (atletas, academias ou
## ligas); fora delas a imagem procura o nome nos três. {} quando não há nada do jogo ali dentro.
static func loose(zip: ZIPReader, title: String) -> Dictionary:
	var m := {"atletas": {}, "academias": {}, "ligas": {}}
	var lost := []
	for file: String in zip.get_files():
		if file.begins_with("__MACOSX") or file.ends_with("/") or file.get_file().begins_with("."):
			continue
		var place := key_of(file.get_base_dir() + " " + file.get_file().get_basename())
		var ext := file.get_extension().to_lower()
		if ext in ["csv", "txt", "tsv"]:
			var part := "academias" if "academia" in place or "gym" in place else ("ligas" if "liga" in place or "league" in place else "atletas")
			var got := parse(part, text_of(zip.read_file(file)))
			for name: String in got.linhas:
				m[part][name] = (m[part].get(name, {}) as Dictionary).merged(got.linhas[name], true)
			# Um leia-me não é uma planilha: só conta como sobra o que veio junto de linhas boas.
			if not got.linhas.is_empty():
				lost.append_array(got.sobras)
		elif ext in PICTURES:
			var folder := key_of(file.get_base_dir())
			var order := ["atletas", "academias", "ligas"]
			for hint: Array in [["academia", "academias"], ["gym", "academias"], ["liga", "ligas"], ["league", "ligas"]]:
				if hint[0] in folder:
					order = [hint[1]]
			var part := ""
			var name := ""
			for k: String in order:
				name = owner(k, file)
				if name != "":
					part = k
					break
			if part == "":
				lost.append(file.get_file().left(60))
			elif ModPacks._inside(file):
				(m[part].get_or_add(name, {}) as Dictionary)[ModPacks.IMAGES[part]] = file
	if m.atletas.is_empty() and m.academias.is_empty() and m.ligas.is_empty():
		return {}
	var nice := title.get_file().get_basename().strip_edges().left(60)
	if nice == "" or not ModPacks.Collections.Preset.Edit._text_ok(nice):
		nice = "Pacote"
	var id := RealPhotos.slug(nice, "").left(40).trim_suffix("-")
	m.merge({"formato": ModPacks.FORMAT, "id": id if id != "" else "pacote-" + nice.md5_text().left(8), "revisao": 1, "nome": nice,
		"autor": "Autor não informado", "licenca": "", "resumo": ""})
	return {"manifesto": m, "sobras": lost}


## Os nomes para escolher na lista: [{nome, info, id}]. Com carreira aberta são os dela, do mais
## conhecido para o menos; sem carreira, o elenco de fábrica. `id` é o do objeto na carreira ou -1.
static func roster(part: String, w: GameWorld) -> Array:
	var out := []
	var seen := {}
	if part == "ligas":
		for id: String in MirrorBrands.BRANDS:
			out.append({"nome": String(MirrorBrands.BRANDS[id][2]), "info": String(MirrorBrands.BRANDS[id][1]), "id": -1})
		return out
	if part == "academias":
		if w != null:
			for t: Team in w.teams.values():
				if t.kind == "academia" and not t.is_user:
					var name := ModPacks.gym_base(t.name)
					seen[name] = true
					out.append({"nome": name, "info": t.city, "id": t.id})
		else:
			for name: String in names(part):
				out.append({"nome": name, "info": "", "id": -1})
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.nome.naturalnocasecmp_to(b.nome) < 0)
		return out
	if w != null:
		var list := w.fighters.values().filter(func(f: Fighter) -> bool: return f.vida.has("espelho") and not f.retired)
		list.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity if a.popularity != b.popularity else a.id < b.id)
		for f: Fighter in list:
			out.append({"nome": String(f.vida.get("base", f.display_name().strip_edges())), "info": Matchmaker.division_short(f.division), "id": f.id, "div": f.division})
		return out
	for doc: Dictionary in [DataDB._load(RealWorld.BUNDLED), DataDB._load(RealWorld.REGIONAL)]:
		for div: String in doc.get("categorias", {}):
			for row: Dictionary in doc.categorias[div]:
				var name := ModPacks.base_of(MirrorWorld.athlete("%s %s" % [row.get("nome", ""), row.get("sobrenome", "")]))
				if not seen.has(name) and find("atletas", name) == name:
					seen[name] = true
					out.append({"nome": name, "info": Matchmaker.division_short(div), "id": -1, "div": div})
	return out
