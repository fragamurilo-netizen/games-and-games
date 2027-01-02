class_name Workshop
extends RefCounted
## A Oficina guarda tudo o que o jogador cria: filtros, câmeras, transmissões, calções, rostos, jeitos de
## lutar, entradas e competições. Cada criação é um arquivo pequeno em user://oficina/<tipo>/, sempre limpo pela
## ficha do tipo (DesignSpec) antes de valer. As prontas do jogo e as dos pacotes ligados aparecem na mesma
## lista, só para ler: editar uma delas abre uma cópia.
##
## Filtro, câmera e transmissão valem para o jogo inteiro e têm uma criação em uso; as outras se aplicam em
## alguém (um atleta, uma competição). `rev` sobe a cada mudança: quem desenha compara e refaz só quando precisa.

const FORMAT := "CagePulse/criacao/1"
const MARK := "CAGE1."
const ROOT := "user://oficina/"
const STATE := ROOT + "estado.json"
const MAX_BYTES := 4 * 1024 * 1024
const MAX_ITEMS := 300
## Criação com imagem passa disto: aí o caminho é o arquivo, não o código.
const MAX_CODE := 12000

## tipo: [nome de uma, nome de várias, vale para o jogo inteiro]
const KINDS := {
	"calcao": ["Calção", "Calções", false],
	"rosto": ["Rosto", "Rostos", false],
	"corpo": ["Corpo", "Corpos", false],
	"tinta": ["Tatuagens", "Tatuagens", false],
	"movimento": ["Movimentação", "Movimentação", false],
	"golpes": ["Jogo de golpes", "Golpes", false],
	"noite": ["Noite de luta", "Noite de luta", false],
	"logo": ["Logo", "Logos", false],
	"competicao": ["Competição", "Competições", false],
	"transmissao": ["Transmissão", "Transmissão", true],
	"filtro": ["Filtro", "Filtros", true],
	"camera": ["Câmera", "Câmeras", true],
}

static var rev := 0
static var _mine := {}
static var _use := {}
static var _loaded := false
## O que o editor aberto está mostrando agora, por tipo. Vale no lugar da criação em uso e some ao sair.
static var _trial := {}


## A classe que conhece o tipo: `fields()`, `presets()` e `clean()`.
static func book(kind: String) -> GDScript:
	match kind:
		"calcao":
			return ShortsDesign
		"rosto":
			return FaceDesign
		"corpo":
			return BodyDesign
		"tinta":
			return InkDesign
		"movimento":
			return MovesDesign
		"golpes":
			return StrikesDesign
		"noite":
			return NightDesign
		"logo":
			return LogoDesign
		"competicao":
			return LeagueSheet
		"transmissao":
			return TvPackage
		"filtro":
			return ImageFilter
	return CameraKit


static func one(kind: String) -> String:
	return I18n.t(KINDS[kind][0])


static func many(kind: String) -> String:
	return I18n.t(KINDS[kind][1])


static func whole_game(kind: String) -> bool:
	return KINDS[kind][2]


static func fields(kind: String) -> Array:
	return book(kind).fields()


## Só o que a ficha do tipo conhece, sem repetir o que é igual ao padrão.
static func clean(kind: String, raw: Variant) -> Dictionary:
	return book(kind).clean(raw)


## O campo `k` da ficha inteira acabou de mudar no editor: o tipo que tem campos ligados entre si acerta o resto.
static func settle(kind: String, data: Dictionary, k := "") -> void:
	var b := book(kind)
	if b.has_method(&"settle"):
		b.call(&"settle", data, k)


## Troca o que está no grupo aberto por uma combinação sorteada. Tipo com sorteio próprio combina melhor.
static func shuffle(kind: String, group: String, rng: RandomNumberGenerator, now: Dictionary) -> Dictionary:
	var b := book(kind)
	if b.has_method(&"shuffle"):
		return b.call(&"shuffle", group, rng, now)
	return DesignSpec.random(fields(kind).filter(func(f: Dictionary) -> bool: return f.grupo == group), rng, now)


# --- No atleta ---------------------------------------------------------------------------------

## O atleta de amostra dos palcos e das miniaturas.
static func sample(sex: String) -> Fighter:
	var f := Fighter.new()
	f.id = 3 if sex == "m" else 4
	f.first = "Davi" if sex == "m" else "Lia"
	f.last = "Silva"
	f.nation = "BRA"
	f.sex = sex
	f.face_seed = 77123 if sex == "m" else 40211
	f.height_cm = 178 if sex == "m" else 168
	f.reach_cm = 182 if sex == "m" else 170
	f.natural_kg = 80.0 if sex == "m" else 61.0
	f.base = "muay_thai"
	f.birth_year = 2026 - 27
	return f


## Os tipos que moram num atleta. O calção, o rosto, o corpo e as tatuagens ficam no visual dele; os outros, na vida.
const WORN := ["calcao", "rosto", "corpo", "tinta", "golpes", "movimento", "noite"]
const CARD := ["golpes", "movimento", "noite"]


## Veste a criação no atleta. {} devolve o que o jogo dá a ele.
static func put_on(kind: String, f: Fighter, data: Dictionary) -> void:
	book(kind).call(&"put_on", f, data)


## Uma cópia solta: to_dict entrega os dicionários do próprio atleta, e mexer neles seria mexer nele.
static func double_of(f: Fighter) -> Fighter:
	return Fighter.from_dict(f.to_dict().duplicate(true))


## O jogador já escreveu este pedaço do atleta?
static func has_own(kind: String, f: Fighter) -> bool:
	match kind:
		"calcao":
			return not ShortsDesign.of(f.look).is_empty()
		"rosto":
			return FaceDesign.has_own(f)
		"corpo":
			return BodyDesign.has_own(f)
		"tinta":
			return InkDesign.has_own(f)
	return card_of(f).has(kind)


## O que a Oficina mudou neste atleta fora do visual, para a ficha guardar e devolver.
static func card_of(f: Fighter) -> Dictionary:
	var out := {}
	for kind: String in CARD:
		var own: Variant = f.vida.get(kind)
		if own is Dictionary and not (own as Dictionary).is_empty():
			out[kind] = (own as Dictionary).duplicate(true)
	return out


static func set_card(f: Fighter, card: Dictionary) -> void:
	for kind: String in CARD:
		put_on(kind, f, card.get(kind, {}))


## As criações de um atleta vindas de um arquivo ou de um pacote, limpas: {tipo: dados}.
static func clean_parts(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for kind: String in WORN:
			if raw.get(kind) is Dictionary:
				var d := clean(kind, raw[kind])
				if not d.is_empty():
					out[kind] = d
	return out


static func wear_all(f: Fighter, parts: Dictionary) -> void:
	for kind: String in WORN:
		if parts.get(kind) is Dictionary:
			put_on(kind, f, parts[kind])


## O que o atleta tem hoje, para abrir no editor ou guardar na Oficina.
static func taken_from(kind: String, f: Fighter, w: GameWorld) -> Dictionary:
	match kind:
		"calcao":
			return ShortsDesign.taken_from(f, w)
		"rosto":
			return FaceDesign.taken_from(f, w)
		"corpo":
			return BodyDesign.taken_from(f, w)
		"tinta":
			return InkDesign.taken_from(f, w)
	return book(kind).call(&"taken_from", f)


## O mesmo, para mexer nele: o corpo vem com a altura e o peso do atleta, que não entram na criação guardada.
static func sheet_of(kind: String, f: Fighter, w: GameWorld) -> Dictionary:
	return BodyDesign.own(f, w) if kind == "corpo" else taken_from(kind, f, w)


## Os resumos das imagens que uma criação usa.
static func images_in(kind: String, data: Dictionary) -> Array:
	return _images(fields(kind), data)


static func _images(sheet: Array, data: Dictionary) -> Array:
	var out := []
	for f: Dictionary in sheet:
		if f.tipo == "imagem" and String(data.get(f.k, "")) != "":
			out.append(data[f.k])
		elif f.has("criar"):
			out.append_array(_images(fields(f.criar), data.get(f.k, {})))
		elif f.tipo == "itens":
			for it: Dictionary in data.get(f.k, []):
				out.append_array(_images((f.ficha as Callable).call(it), it))
	return out


static func has_thumb(kind: String) -> bool:
	return book(kind).has_method(&"thumb")


static func thumb(kind: String, data: Dictionary) -> Texture2D:
	return book(kind).call(&"thumb", data, Vector2i(132, 96))


# --- Lista -------------------------------------------------------------------------------------

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_mine = {}
	_use = {}
	for kind: String in KINDS:
		var rows := []
		var folder := ROOT + kind
		if DirAccess.dir_exists_absolute(folder):
			for file in DirAccess.get_files_at(folder):
				if file.ends_with(".json") and rows.size() < MAX_ITEMS:
					var row := _read(kind, folder + "/" + file)
					if not row.is_empty():
						rows.append(row)
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.nome).naturalnocasecmp_to(b.nome) < 0)
		_mine[kind] = rows
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
	if raw is Dictionary and raw.get("usar") is Dictionary:
		for kind: Variant in raw.usar:
			if KINDS.has(kind) and whole_game(kind) and raw.usar[kind] is String:
				_use[kind] = raw.usar[kind]


static func _read(kind: String, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var got := _open(JSON.parse_string(f.get_as_text()))
	if got.is_empty() or got.tipo != kind:
		return {}
	return {"id": "meu:" + path.get_file().get_basename(), "nome": got.nome, "autor": got.autor, "origem": "meu", "pacote": "", "dados": got.dados}


## Uma criação vinda de fora, já limpa: {tipo, nome, autor, dados}. Vazia quando não serve.
static func _open(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.get("formato") != FORMAT or not raw.get("tipo") is String or not KINDS.has(raw.tipo):
		return {}
	var name := ModPacks._text(raw.get("nome"), 40)
	if name == "" or not raw.get("dados") is Dictionary:
		return {}
	WorkshopImages.unpack(raw.get("imagens"))
	return {"tipo": raw.tipo, "nome": name, "autor": ModPacks._text(raw.get("autor"), 40), "dados": clean(raw.tipo, raw.dados)}


## Uma criação de um arquivo solto, já limpa. {} quando o arquivo é outra coisa.
static func read_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	return read_text(f.get_as_text())


static func read_text(text: String) -> Dictionary:
	var got := _open(JSON.parse_string(text)) if text.strip_edges().begins_with("{") else {}
	return got if not got.is_empty() else read_code(text)


static func reset() -> void:
	_loaded = false
	_trial = {}
	rev += 1


static func _row(id: String, name: String, author: String, from: String, pack: String, data: Dictionary) -> Dictionary:
	return {"id": id, "nome": name, "autor": author, "origem": from, "pacote": pack, "dados": data}


static func presets(kind: String) -> Array:
	var out := []
	for p: Array in book(kind).presets():
		out.append(_row("jogo:" + String(p[0]), I18n.t(String(p[1])), "", "jogo", "", p[2]))
	return out


static func mine(kind: String) -> Array:
	_load()
	return _mine[kind]


## As criações dos pacotes ligados.
static func packed(kind: String) -> Array:
	var out := []
	for p: Dictionary in ModPacks.library():
		if not p.ativo or not (p.get("criacoes", {}) as Dictionary).has(kind):
			continue
		var rows: Dictionary = p.criacoes[kind]
		for id: String in rows:
			out.append(_row("pacote:%s/%s" % [p.id, id], rows[id].nome, p.autor, "pacote", p.nome, rows[id].dados))
	return out


static func all(kind: String) -> Array:
	return mine(kind) + packed(kind) + presets(kind)


static func find(kind: String, id: String) -> Dictionary:
	if id == "":
		return {}
	var rows := mine(kind) if id.begins_with("meu:") else (packed(kind) if id.begins_with("pacote:") else presets(kind))
	for row: Dictionary in rows:
		if row.id == id:
			return row
	return {}


# --- Guardar -----------------------------------------------------------------------------------

## Grava e devolve o id ("" quando não deu). Sem `id`, cria uma nova.
static func put(kind: String, name: String, data: Dictionary, id := "", author := "") -> String:
	_load()
	name = ModPacks._text(name, 40)
	if name == "" or not id in ["", "meu:"] and not id.begins_with("meu:"):
		return ""
	var fresh := id.trim_prefix("meu:") == ""
	if fresh and _mine[kind].size() >= MAX_ITEMS:
		return ""
	var stem := Crypto.new().generate_random_bytes(5).hex_encode() if fresh else id.trim_prefix("meu:")
	if not ModPacks.Collections._id_ok(stem):
		return ""
	if book(kind).has_method(&"shelf"):
		data = book(kind).call(&"shelf", data)
	var row := _row("meu:" + stem, name, author, "meu", "", clean(kind, data))
	WorkshopImages.adopt(images_in(kind, row.dados))
	var folder := ROOT + kind
	if DirAccess.make_dir_recursive_absolute(folder) != OK or not _write(folder + "/" + stem + ".json", pack_up(kind, row)):
		return ""
	var rows: Array = _mine[kind].filter(func(r: Dictionary) -> bool: return r.id != row.id)
	rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.nome).naturalnocasecmp_to(b.nome) < 0)
	_mine[kind] = rows
	rev += 1
	return row.id


static func pack_up(kind: String, row: Dictionary) -> Dictionary:
	return {"formato": FORMAT, "tipo": kind, "nome": row.nome, "autor": row.get("autor", ""), "dados": row.dados}


## O mesmo, com as imagens dentro: é o que vai num arquivo para outro aparelho.
static func parcel(kind: String, row: Dictionary) -> Dictionary:
	var out := pack_up(kind, row)
	var pictures := {}
	for id: String in images_in(kind, row.dados):
		var bytes := WorkshopImages.bytes_of(id)
		if not bytes.is_empty():
			pictures[id] = Marshalls.raw_to_base64(bytes)
	if not pictures.is_empty():
		out["imagens"] = pictures
	return out


static func _write(path: String, what: Dictionary) -> bool:
	var f := FileAccess.open(path + ".part", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(what)):
		return false
	f.close()
	return DirAccess.rename_absolute(path + ".part", path) == OK


static func erase(kind: String, id: String) -> void:
	_load()
	if not id.begins_with("meu:"):
		return
	DirAccess.remove_absolute(ROOT + kind + "/" + id.trim_prefix("meu:") + ".json")
	_mine[kind] = _mine[kind].filter(func(r: Dictionary) -> bool: return r.id != id)
	if _use.get(kind, "") == id:
		use(kind, "")
	rev += 1


## Um nome que ainda não existe na lista: "Cinema", "Cinema 2"...
static func free_name(kind: String, wish: String) -> String:
	var taken := mine(kind).map(func(r: Dictionary) -> String: return String(r.nome).to_lower())
	var base := wish.left(36).strip_edges()
	if base == "":
		base = one(kind)
	var name := base
	var n := 2
	while name.to_lower() in taken:
		name = "%s %d" % [base, n]
		n += 1
	return name


# --- Em uso ------------------------------------------------------------------------------------

## O id da criação em uso; "" é o padrão do jogo.
## A criação que a lista abre escolhida: a que está em uso ou, nos tipos que se aplicam em alguém, a primeira.
static func first(kind: String) -> String:
	if whole_game(kind):
		return current(kind)
	for list: Array in [mine(kind), packed(kind), presets(kind)]:
		if not list.is_empty():
			return list[0].id
	return ""


static func current(kind: String) -> String:
	_load()
	var id := String(_use.get(kind, ""))
	return id if id != "" and not find(kind, id).is_empty() else ""


static func use(kind: String, id: String) -> void:
	_load()
	if id == "":
		_use.erase(kind)
	else:
		_use[kind] = id
	DirAccess.make_dir_recursive_absolute(ROOT)
	_write(STATE, {"usar": _use})
	rev += 1


## O que vale agora: a criação aberta no editor ou a que está em uso. Vazio é o padrão do jogo.
static func now(kind: String) -> Dictionary:
	if _trial.has(kind):
		return _trial[kind]
	return find(kind, current(kind)).get("dados", {})


static func try_on(kind: String, data: Dictionary) -> void:
	_trial[kind] = data
	rev += 1


static func stop_trial(kind: String) -> void:
	if _trial.erase(kind):
		rev += 1


## Para as listas de escolha: [[chave, nome], ...] com o padrão na frente.
static func options(kind: String, none := "Padrão") -> Array:
	var out := [["", I18n.t(none)]]
	for row: Dictionary in all(kind):
		out.append([row.id, row.nome])
	return out


# --- Código ------------------------------------------------------------------------------------

## A criação em um texto que cabe numa mensagem. "" quando é grande demais (tem imagem dentro).
static func code(kind: String, row: Dictionary) -> String:
	var plain := JSON.stringify(parcel(kind, row)).to_utf8_buffer()
	var tight := plain.compress(FileAccess.COMPRESSION_DEFLATE)
	var body := Marshalls.raw_to_base64(tight).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")
	var text := MARK + body.md5_text().left(4) + "." + body
	return text if text.length() <= MAX_CODE else ""


## Abre um código colado. Aceita o texto inteiro da mensagem em volta. {} quando não há código bom nele.
static func read_code(text: String) -> Dictionary:
	var at := text.find(MARK)
	if at < 0 or text.length() > MAX_CODE * 2:
		return {}
	var body := ""
	for c: String in text.substr(at + MARK.length()):
		if c in [" ", "\n", "\r", "\t"] and body.length() > 5:
			# O aplicativo de mensagem pode ter quebrado a linha no meio; o fim é o que não fecha mais a conta.
			continue
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.".contains(c):
			break
		body += c
	if body.length() < 10 or body[4] != ".":
		return {}
	var sum := body.left(4)
	body = body.substr(5)
	while body.length() > 8 and body.md5_text().left(4) != sum:
		# Palavras grudadas depois do código.
		body = body.left(body.length() - 1)
	if body.md5_text().left(4) != sum:
		return {}
	var tight := Marshalls.base64_to_raw(body.replace("-", "+").replace("_", "/") + "=".repeat((4 - body.length() % 4) % 4))
	if tight.is_empty():
		return {}
	var plain := tight.decompress_dynamic(MAX_BYTES, FileAccess.COMPRESSION_DEFLATE)
	return _open(JSON.parse_string(plain.get_string_from_utf8())) if not plain.is_empty() else {}
