extends SceneTree
## Edição da loja: grava em --out uma cópia do jogo sem nenhum nome, logo, foto ou medida de gente de
## verdade. O porte, o cabelo, a pele e o jeito de lutar seguem com a chave do nome fictício. --com-rostos leva também o rosto.
## A cópia da pasta, a importação e a conferência ficam em tools/edicao_loja.sh.
##
## A troca usa o mesmo dicionário do mundo fictício (espelho.json e MirrorBrands), só que na hora de
## gerar o pacote: dados, traduções e textos do código saem já com os nomes fictícios, e o dicionário
## não vai junto. tools/edicao_loja_conferir.py procura sobras com uma leitura independente.

const Mirror := preload("res://scripts/systems/history_mirror.gd")
const Gyms := preload("res://scripts/systems/real_gyms.gd")
const WORLD := "data/world/"
## Medidas, aparência, fotos e curiosidades de pessoas reais. Sai o conteúdo, fica a estrutura.
const EMPTY := {
	"fotos_ufc":{}, "fotos_pfl":{}, "fotos_one":{}, "fotos_aca":{}, "fotos_paginas":{},
	"curiosidades":{"consulta":"", "atletas":{}},
	"musicas_entrada":{"atletas":{}, "generos":{}}, "ufc_sample":{},
	"catalogo_verificado":{"schema":1, "sources":{}, "identity_refs":{}, "memorial_keys":[], "athletes":{}, "teams":{}},
}
## Rosto, cabelo e porte medidos de cada atleta.
const FACES := {"retratos_reais":{}, "modelos_foto":{"atletas":{}, "versao":1}, "scan_rostos":{"versao":1, "medidas":[], "atletas":{}},
	"atletas_reais":{"versao":1, "atletas":{}}}
const FACE_BINS := ["rostos3d", "peles3d", "moldes_rosto"]
const REMOVE := ["data/mods/mundo_real.json",
	# Os elencos prontos guardam o nome de origem de cada um. A cópia grava o dela (tools/elencos.gd), já dos dados trocados.
	"data/world/elencos_real.bin", "data/world/elencos_ficticio.bin",
	"assets/brand/real", "assets/brand/ufc", "assets/fonts/ufc",
	"assets/ui/menu/alex-pereira.jpg", "assets/ui/menu/alex-cinturoes.jpg", "assets/ui/menu/ilia-topuria.jpg", "assets/ui/menu/kayla-harrison.jpg",
	"assets/ui/menu/FONTES.md",
	"assets/audio/voz/cabine/reais_pt.bin", "assets/audio/voz/cabine/reais_en.bin", "assets/audio/voz/cabine/reais_es.bin",
	"assets/audio/voz/cabine/reais_pt.json", "assets/audio/voz/cabine/reais_en.json", "assets/audio/voz/cabine/reais_es.json",
	"tools/audio/locucao/nomes_reais.txt",
	"tools/audio/locucao/nomes_arena_reais.txt", "pc/audio/reais_locutor.bin", "pc/audio/reais_locutor.json",
	# Os três cinturões que lembram peças de verdade; as casas da loja usam os outros dezoito.
	"data/modelagem/cinturoes/legado.bin", "data/modelagem/cinturoes/pesado.bin", "data/modelagem/cinturoes/real.bin",
	"pc/cinturoes/legado.bin", "pc/cinturoes/pesado.bin", "pc/cinturoes/real.bin", "tools/cinturoes/legado.py"]
## Campos que descrevem a pessoa ou apontam para a página dela.
const PRIVATE := ["bio", "fonte", "fontes", "fonte_eventos", "source", "sources", "site", "url", "espn", "path", "ufc", "cidade_natal", "sherdog", "wiki",
	"evidence", "publisher", "espelho", "ufcstats_url", "_doc", "curiosidade", "elenco"]
## Arenas, emissoras, patrocinadores e ligas citadas fora de MirrorBrands.
const TRADE := {
	"T-Mobile Arena":"Arena Meridian", "Madison Square Garden":"Garden Hall", "Rocket Arena":"Arena Lakeside", "Kia Center":"Orlando Dome",
	"IG Arena":"Phoenix Dome", "Afterpay Arena":"Harbour Arena", "Qudos Bank Arena":"Harbour Arena", "Farmasi Arena":"Arena da Barra",
	"Rio Arena":"Arena da Barra", "Toyota Center":"Bayou Center", "Honda Center":"Orange Grove Center", "Prudential Center":"Newark Hall",
	"Kaseya Center":"Biscayne Center", "United Center":"Lakefront Center", "American Airlines Center":"Trinity Center", "Ball Arena":"Mile High Hall",
	"TD Garden":"Beacon Hall", "Scotiabank Arena":"Maple Hall", "Accor Arena":"Arena Bercy", "Adidas Arena":"Arena du Nord", "Etihad Arena":"Yas Hall",
	"Singapore Indoor Stadium":"Kallang Hall", "Saitama Super Arena":"Saitama Hall", "Lumpinee Boxing Stadium":"Bangkok Fight Hall",
	"Lumpinee Stadium":"Bangkok Fight Hall", "Impact Arena":"Bangkok Hall", "O2 Arena":"Thames Hall", "BEC Arena":"Trafford Hall", "Arena CDMX":"Arena Azteca Norte",
	"Delta Center":"Wasatch Center", "Xfinity Mobile Arena":"Liberty Hall", "Climate Pledge Arena":"Puget Hall", "Bridgestone Arena":"Cumberland Hall",
	"T-Mobile Center":"Fountain Center", "Frost Bank Center":"Mission Center", "State Farm Arena":"Peachtree Hall", "Moody Center":"Barton Center",
	"Golden 1 Center":"River City Center", "Paycom Center":"Red Dirt Center", "KFC Yum! Center":"Derby City Center", "Spectrum Center":"Queen City Center",
	"VyStar Veterans Memorial Arena":"St. Johns Arena", "Rogers Arena":"Burrard Arena", "Canada Life Centre":"Prairie Centre", "RAC Arena":"Swan River Arena",
	"Galaxy Arena":"Cotai Hall", "ABHA Arena":"Arena da Baía", "anb Arena":"Arena Najd", "Crystal Hall":"Caspian Hall",
	"Belgrade Arena":"Sava Hall", "Shanghai Indoor Stadium":"Xuhui Hall",
	"MGM Grand":"Strip Garden", "Ginásio do Ibirapuera":"Ginásio do Parque", "Ibirapuera":"Ginásio do Parque", "Brave":"Dune", "Arquivo Sherdog":"Arquivo", "Jeunesse Arena":"Arena da Barra",
	"ESPN+":"Canal Luta+", "ESPN":"Canal Luta", "Paramount+":"Stream Luta", "Paramount":"Stream Luta", "DAZN":"Stream Luta", "UFCStats":"Arquivo", "Sherdog":"Arquivo", "Tapology":"Arquivo",
	"Venum":"Kombo", "Monster Energy":"Volt Energia", "Crypto.com":"Cofre", "Reebok":"Kombo", "Deezer":"internet", "Zuffa":"a direção", "Endeavor":"a direção", "WSOF":"liga anterior",
	"Titan FC":"Kronos FC", "Invicta FC":"Aurora FC", "Invicta":"Aurora", "Hexagone MMA":"Prisma MMA", "Hexagone":"Prisma", "Rizin":"KIBA", "PRIDE":"RAIKOU", "DREAM":"YUME",
	"ACB":"TAIGA", "Absolute Championship":"Taiga Championship", "MVP MMA":"Vanguard MMA", "Most Valuable Promotions":"Vanguard Promotions", "Samourai MMA":"Bushi MMA",
	"M-1":"N-1", "Combate Global":"Global Sul", "AMC Neva Fight":"Neva Fight", "GLORY":"APEX KB", "Karate Combat":"Tatame Pro", "Dirty Boxing":"Boxe Sujo",
	"Affliction":"Ember", "EliteXC":"Ember XC", "World Series of Fighting":"liga anterior", "Shooto":"Shutoden", "Pancrase":"Hagane", "Oktagon":"VOLT",
	"Lumpinee":"Bangkok Fight Hall",
	"Dana White's Tuesday Night Contender Series":"VANTA Prospect Series",
	"Dana White's Tuesday Night VANTA Prospect Series":"VANTA Prospect Series", "Dana White's Contender":"VANTA Prospect", "Wikipedia":"enciclopédia",
	"Marc Goddard":"Miles Godwin", "Jason Herzog":"Jude Hartman", "Dan Miragliotta":"Dino Moretti", "Joe Martinez":"Joel Marston",
	"Lilian Garcia":"Lívia Graça", "Olivier Coste":"Olivier Cassel", "Dom Lau":"Don Lam",
	"BMF":"BRV", "Contender Series":"Prospect Series", "Octagon Girl":"Ring girl", "Octagon":"Tengri",
}
const HOSTS := "(?i)(?:[a-z0-9-]+\\.)*(?:ufc(?:stats|espanol)?|espn(?:cdn)?|sherdog|onefc|pflmma|pflmma-prod\\.s3\\.amazonaws|aca-mma|kswmma|rizinff|thesportsdb|fighthub-app|glory(?:kickboxing|\\.pinkyellow)?|bing|google|deezer|wikipedia|wikimedia|wikidata|mostvaluablepromotions|x|cagewarriors|bravecf|oktagonmma)\\.(?:com|org|net|network)(?:\\.br)?"

var out := ""
var faces := false
var codes := {}
var slugs := {}
var _hosts: RegEx
var _table := {}
var _trade: RegEx
var _quote: RegEx
var _cache := {}
var _pending := {}
var _solo := {}
var _solo_re: RegEx
var _name_pair := RegEx.create_from_string("^\\p{Lu}[\\p{L}'’. -]*\\|\\p{L}[\\p{L}'’. -]*$|^\\|\\p{Lu}[\\p{L}'’. -]+$|^\\p{Lu}[\\p{L}'’. -]+\\|[A-Z]{3}$")
var ids := {}
var in_data := true
var pt := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6).trim_suffix("/") + "/"
		elif arg == "--com-rostos":
			faces = true
	if out == "" or not DirAccess.dir_exists_absolute(out + "scripts") or ProjectSettings.globalize_path("res://").begins_with(out):
		printerr("Use --out=PASTA com uma cópia do jogo")
		quit(1)
		return
	_hosts = RegEx.create_from_string("(?<![\\w@.-])" + HOSTS + "(?![\\w-])(?:/[^\\s\"')]*)?")
	_table = TRADE.duplicate()
	_trade = MirrorBrands._pattern(_table)
	_quote = RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	MirrorWorld._load()
	for source: String in MirrorWorld._people:
		_slug(source, String(MirrorWorld._people[source]))
	for source: String in MirrorWorld._book.academias:
		_slug(source, String(MirrorWorld._book.academias[source]))
	# O código da liga ("brave", "lfa") é chave no jogo inteiro, mesmo quando há academia igual.
	for key: String in Leagues.KINDS:
		ids[key] = true
	for sheet: Dictionary in _read(WORLD + "competicoes_reais.json").orgs.values():
		for field in ["id", "elenco"]:
			if String(sheet.get(field, "")) != "":
				ids[String(sheet[field])] = true
	_seed()
	for path: String in REMOVE:
		_remove(out + path)
	_codes()
	_faces()
	_data()
	for folder in ["data/i18n", "data/names", "data/mods"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.ends_with(".json") and FileAccess.file_exists(out + folder + "/" + file):
				in_data = folder != "data/i18n"
				if in_data:
					_save(folder + "/" + file, _walk(_read(folder + "/" + file)))
				else:
					_translations(folder + "/" + file)
	_reserved()
	in_data = false
	_seed()
	_scripts("scripts")
	_mark()
	print("Edição da loja escrita em ", out)
	quit()


## Quem já ganhou nome fictício não passa de novo pelo dicionário.
func _seed() -> void:
	_cache.clear()
	for book: Dictionary in [MirrorWorld._people, MirrorWorld._book.academias]:
		for source: String in book:
			var alias := String(book[source])
			if not MirrorWorld._people.has(alias) and not MirrorWorld._book.academias.has(alias):
				_cache[alias] = alias


# --- Texto -------------------------------------------------------------------------------------

func _slug(source: String, alias: String) -> void:
	var key := RealPhotos.slug(source, "")
	var other := RealPhotos.slug(alias, "")
	if key != "" and other != "":
		slugs[key] = other
		if key.contains("-"):
			slugs[key.replace("-", "")] = other.replace("-", "")
			slugs["arquivo_" + key.replace("-", "_")] = "arquivo_" + other.replace("-", "_")


func trade(text: String) -> String:
	var t := MirrorBrands._apply(text, _trade, _table)
	if _hosts.search(t) != null:
		t = _hosts.sub(t, "indisponivel.invalid", true)
	return MirrorBrands.feminine(t) if pt else t


## Qualquer texto dos dados: chave de nome, "Nome|Sobrenome", página ou frase.
func text(s: String) -> String:
	if s.length() < 2:
		return s
	if _cache.has(s):
		return _cache[s]
	var r := s
	if ids.has(s):
		pass
	elif s.begins_with("h:"):
		r = "h:" + String(codes.get(s.substr(2), text(s.substr(2))))
	elif s.begins_with("arquivo_") and codes.has(s):
		r = codes[s]
	elif slugs.has(s) and (in_data or s.contains("-")):
		r = slugs[s]
	elif s == s.to_upper() and MirrorWorld._phrases.has(s.to_lower()) and s.contains(" "):
		r = String(MirrorWorld._phrases[s.to_lower()]).to_upper()
	elif s.contains("|") and _is_pair(s):
		r = _pair(s)
	else:
		r = trade(MirrorWorld.mask(s))
		r = r.replace("Fight Nights", "Nightfall").replace("Fight Night", "Nightfall").replace("fight night", "nightfall").replace("FIGHT NIGHT", "NIGHTFALL")
	_cache[s] = r
	return r


## Nos dados, "Nome|Sobrenome" é uma pessoa. No código e nas traduções a barra também separa
## variações ("{o|a}") e formatos, então só vale para quem está no dicionário.
func _is_pair(s: String) -> bool:
	if s.length() > 80:
		return false
	for prefix in ["N:", "r:", "l:"]:
		s = s.trim_prefix(prefix)
	return _name_pair.search(s) != null if in_data else MirrorWorld._people.has(s.replace("|", " "))


## "Alex|Pereira", "N:Joseph Benavidez|USA" e "r:Luana|Santos".
func _pair(s: String) -> String:
	var head := ""
	for prefix in ["N:", "r:", "l:"]:
		if s.begins_with(prefix):
			head = prefix
	var body := s.trim_prefix(head)
	if head == "N:":
		return head + MirrorWorld.rival(body.get_slice("|", 0)) + "|" + body.get_slice("|", 1)
	var alias := MirrorWorld.rival(body.replace("|", " "))
	return head + alias.get_slice(" ", 0) + "|" + alias.substr(alias.get_slice(" ", 0).length() + 1)


func _walk(value: Variant) -> Variant:
	if value is String:
		return text(value)
	if value is Array:
		return (value as Array).map(_walk)
	if value is Dictionary:
		var r := {}
		for key: Variant in value:
			if key is String and key in PRIVATE:
				continue
			var k: Variant = text(key) if key is String else key
			var v: Variant = codes[value[key]] if key is String and key == "history" and codes.has(value[key]) else _walk(value[key])
			# Duas grafias da mesma pessoa viram um só personagem: fica a ficha mais completa.
			if r.has(k) and var_to_str(r[k]).length() >= var_to_str(v).length():
				continue
			r[k] = v
		return r
	return value


## Frases sobre a história do esporte citam muita gente só pelo sobrenome.
func _story(value: Variant) -> Variant:
	if value is String:
		var line := trade(Mirror.text(value))
		var parts := ""
		var at := 0
		for hit: RegExMatch in _solo_re.search_all(line):
			parts += line.substr(at, hit.get_start() - at) + String(_solo[hit.get_string()])
			at = hit.get_end()
		return (parts + line.substr(at)).replace("do liga anterior", "da liga anterior")
	if value is Array:
		return (value as Array).map(_story)
	if value is Dictionary:
		for key: Variant in value:
			value[key] = _story(value[key])
	return value


## A chave é a frase em português do código; o valor já está em outro idioma.
func _real_story() -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + WORLD + "historia_real.json"))
	var out_: Array = [d.org.donos, d.org.texto]
	for era: Dictionary in d.eras:
		out_.append(era.texto)
	for seat: Array in d.hall.values():
		out_.append(seat[1])
	return out_


func _translations(path: String) -> void:
	var from: Dictionary = _read(path)
	# A história real do UFC não aparece nesta edição: a tradução dela também não vai no pacote.
	for real: String in _real_story():
		from.erase(real)
	var keys := {}
	_seed()
	for key: String in from:
		keys[key] = text(key)
	_seed()
	pt = false
	I18n.lang = "en"
	var r := {}
	for key: String in from:
		r[keys[key]] = text(_ring_word(from[key], path)) if from[key] is String else _walk(from[key])
	pt = true
	I18n.lang = I18n.DEFAULT
	_seed()
	_save(path, r)


## "Octagon" é marca registrada. Em português "octógono" é palavra comum e fica.
func _ring_word(line: String, path: String) -> String:
	if path.ends_with("de.json"):
		for pair: Array in [["durch das Octagon", "durch den Käfig"], ["ins Octagon", "in den Käfig"], ["des Octagons", "des Käfigs"], ["Octagon", "Käfig"]]:
			line = line.replace(pair[0], pair[1])
	elif path.ends_with("en.json"):
		line = line.replace("Octagon", "Cage").replace("octagon", "cage")
	return line


# --- Dados -------------------------------------------------------------------------------------

func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://" + path))


func _save(path: String, value: Variant) -> void:
	DirAccess.make_dir_recursive_absolute((out + path).get_base_dir())
	var f := FileAccess.open(out + path, FileAccess.WRITE)
	f.store_string(JSON.stringify(value, "", false))
	f.close()


func _remove(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		for sub in DirAccess.get_directories_at(path):
			_remove(path + "/" + sub)
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path + "/" + file)
		DirAccess.remove_absolute(path)
	else:
		for file in [path, path + ".import"]:
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)


func _event(name: String) -> String:
	return "" if name == "" else trade(RealBouts.shown_event(name))


func _fight(b: Array, event_at := 7) -> Array:
	b[2] = RealBouts.opponent_name(MirrorWorld.rival(String(b[2])))
	if b.size() > event_at and b[event_at] is String:
		b[event_at] = _event(b[event_at])
	if b.size() > 9 and b[9] is String:
		b[9] = text(b[9])
	return b


func _nick(name: String, had: bool, woman: bool, culture: String) -> String:
	if MirrorWorld._book.apelidos.has(name):
		return MirrorWorld._book.apelidos[name]
	if not had:
		return ""
	var pool: Dictionary = DataDB.mma().get("nick_f" if woman else "nicknames", {})
	var choices: Array = pool.get(FighterGenerator._lang_of(culture), pool.get("en", []))
	return String(choices[absi(hash(name)) % choices.size()]) if not choices.is_empty() else ""


func _roster(path: String) -> void:
	var d: Dictionary = _read(path)
	for div: String in d.categorias:
		for row: Dictionary in d.categorias[div]:
			var full: String = (String(row.get("nome", "")) + " " + String(row.sobrenome)).strip_edges()
			var alias := String(MirrorWorld._book.homonimos.get(row.get("chave_ligas", ""), MirrorWorld.rival(full)))
			row["nome"] = alias.get_slice(" ", 0)
			row["sobrenome"] = alias.substr(String(row.nome).length() + 1)
			row["apelido"] = _nick(alias, String(row.get("apelido", "")) != "", div.begins_with("F"), String(row.get("cultura", "en")))
	var clean: Dictionary = _walk({"academias":d.get("academias", {}), "organizacoes":d.get("organizacoes", {})})
	d.erase("_doc")
	for key: String in clean:
		if d.has(key):
			d[key] = clean[key]
	for div: String in d.categorias:
		for row: Dictionary in d.categorias[div]:
			for key: String in PRIVATE + ([] if faces else ["rosto", "visual"]):
				row.erase(key)
			if row.has("academia"):
				row.academia = MirrorWorld.gym(row.academia)
			for key in ["liga", "circuito", "chave_ligas", "pfl"]:
				if row.has(key) and row[key] is String:
					row[key] = text(row[key])
	_save(path, d)


func _data() -> void:
	for name: String in EMPTY:
		if FileAccess.file_exists("res://" + WORLD + name + ".json"):
			_save(WORLD + name + ".json", EMPTY[name])
	for name in ["mundo_real", "elenco_regional", "promessas"]:
		_roster(WORLD + name + ".json")

	var d: Dictionary = _read(WORLD + "carreiras.json")
	d.p = (d.p as Array).map(func(v: Variant) -> Variant: return _pair(v) if v is String and String(v).contains("|") else MirrorWorld.rival(String(v)))
	d.ev = (d.ev as Array).map(func(v: Variant) -> Variant: return _event(String(v)))
	var careers := {}
	for key: String in d.a:
		var rows := PackedStringArray()
		for row: String in String(d.a[key]).split(";"):
			var cell := row.split("~")
			if cell.size() > 2 and not String(cell[2]).is_valid_int():
				cell[2] = RealBouts.opponent_name(MirrorWorld.rival(cell[2])).replace("~", " ").replace(";", " ")
			for i in range(3, cell.size()):
				if cell[i].contains("|"):
					cell[i] = _pair(cell[i])
			rows.append("~".join(cell))
		careers[text(key)] = ";".join(rows)
	d.a = careers
	_save(WORLD + "carreiras.json", d)

	d = _read(WORLD + "lutas_ligas.json")
	var leagues := {}
	for key: String in d:
		var row: Dictionary = d[key]
		row.lutas = (row.lutas as Array).map(func(b: Array) -> Array: return _fight(b))
		for private in PRIVATE + ["apelido"]:
			row.erase(private)
		if row.has("equipe"):
			row.equipe = MirrorWorld.gym(String(row.equipe).split(" / ")[0].strip_edges())
		leagues[text(key)] = row
	_save(WORLD + "lutas_ligas.json", leagues)

	d = _read(WORLD + "lutas_ufc.json")
	for key: String in d:
		if d[key] is Array:
			d[key] = (d[key] as Array).map(func(b: Array) -> Array: return _fight(b))
	_save(WORLD + "lutas_ufc.json", d)

	d = _read(WORLD + "arquivo_mma.json")
	for row: Dictionary in d.athletes.values():
		row.name = MirrorWorld.rival(row.name)
		row.fights = (row.fights as Array).map(func(b: Array) -> Array: return _fight(b))
	_save(WORLD + "arquivo_mma.json", _walk(d))

	d = _read(WORLD + "scout.json")
	for row: Dictionary in d.athletes.values():
		row.name = MirrorWorld.rival(row.name)
		row.nickname = MirrorWorld.nickname_of(row.name)
		row.recent = (row.get("recent", []) as Array).map(func(b: Array) -> Array: return _fight(b, 6))
	_save(WORLD + "scout.json", _walk(d))

	d = _read(WORLD + "academias_reais.json")
	var gyms := {}
	for row: Dictionary in Gyms.directory().values():
		var card := row.duplicate(true)
		card.name = card.mirror
		for item: Dictionary in card.members:
			var alias := MirrorWorld.rival(item.name)
			item.name = alias
			item.first = alias.get_slice(" ", 0)
			item.last = alias.substr(String(item.first).length() + 1)
			item.gym = card.name
			item.source = ""
		gyms[card.name] = _walk(card)
	_save(WORLD + "academias_reais.json", {"checked":d.checked, "legacy":(d.legacy as Array).map(func(n: String) -> String: return MirrorWorld.gym(n)), "teams":gyms})

	d = _read(WORLD + "competicoes_reais.json")
	var orgs := {}
	for name: String in d.orgs:
		var sheet := MirrorBrands.sheet(d.orgs[name])
		orgs[text(name)] = _walk(sheet)
	_save(WORLD + "competicoes_reais.json", {"orgs":orgs})

	d = _read(WORLD + "ufc_ativos.json")
	for row: Dictionary in d.atletas.values() + (d.get("convidados", {}) as Dictionary).values():
		if row.has("apelido"):
			row.apelido = ""
		for past: Dictionary in row.get("ultimas", []):
			past.erase("rival")
			past.erase("evento")
		if row.get("proxima") is Dictionary:
			row.proxima = {"data":row.proxima.get("data", ""), "evento":"e%08x" % String(row.proxima.get("evento", "")).hash(),
				"ordem":row.proxima.get("ordem", 0), "canto":row.proxima.get("canto", 0), "titulo":row.proxima.get("titulo", "")}
	_save(WORLD + "ufc_ativos.json", _walk(d))
	d = _read(WORLD + "ufc_rankings.json")
	for group: Array in d.categorias.values() + d.p4p.values() + (d.get("meta", {}).get("categorias", {}) as Dictionary).values():
		for row: Dictionary in group:
			row.ficha = MirrorWorld.athlete(row.ficha)
			row.nome = row.ficha
	_save(WORLD + "ufc_rankings.json", _walk(d))
	for name in ["perfis_ufc", "perfis_ligas"]:
		d = _read(WORLD + name + ".json")
		for row: Dictionary in d.atletas.values():
			row.erase("cidade")
			if row.has("equipe"):
				row.equipe = _team(String(row.equipe).split(" - ")[0])
				if row.equipe == "":
					row.erase("equipe")
		_save(WORLD + name + ".json", _walk(d))

	d = _read(WORLD + "cinturoes_ligas.json")
	for house: Dictionary in d.casas.values():
		for reigns: Variant in house.values():
			if not reigns is Array:
				continue
			for reign: Dictionary in reigns:
				reign.n = MirrorWorld.rival(reign.n)
				if reign.get("v") is String and reign.v != "":
					reign.v = MirrorWorld.rival(reign.v)
				if reign.get("e") is String:
					reign.e = _event(reign.e)
				for pair: Array in reign.get("def", []):
					pair[0] = MirrorWorld.rival(pair[0])
	_save(WORLD + "cinturoes_ligas.json", _walk(d))

	_history()
	_nights()
	var dedicated := ["atletas_refino", "espelho", "historia_real", "lutas_historicas", "carreiras", "lutas_ligas", "lutas_ufc", "arquivo_mma", "scout", "academias_reais", "competicoes_reais",
		"ufc_ativos", "ufc_rankings", "perfis_ufc", "perfis_ligas", "cinturoes_ligas", "mundo_real", "elenco_regional", "promessas"]
	d = _read(WORLD + "atletas_refino.json")
	_drop_teams(d)
	_save(WORLD + "atletas_refino.json", _walk(d))

	for file in DirAccess.get_files_at("res://" + WORLD):
		var name := file.get_basename()
		if file.ends_with(".json") and name not in dedicated and not EMPTY.has(name) and not FACES.has(name):
			_save(WORLD + file, _walk(_read(WORLD + file)))
	_save(WORLD + "espelho.json", _book())


## Academia sem nome fictício fica de fora: o jogo escolhe uma das suas.
func _team(name: String) -> String:
	return String(MirrorWorld._book.academias.get(name.strip_edges(), ""))


func _drop_teams(value: Variant) -> void:
	if value is Array:
		for item: Variant in value:
			_drop_teams(item)
	elif value is Dictionary:
		# O apelido do atleta real também o identifica.
		if value.get("ap") is String:
			value.erase("ap")
		if value.get("eq") is String:
			value.eq = _team(value.eq)
			if value.eq == "":
				value.erase("eq")
		for item: Variant in value.values():
			_drop_teams(item)


func _history() -> void:
	var d: Dictionary = _read(WORLD + "historia_real.json")
	d.org = Mirror.organization(d.org)
	d.eras = Mirror.periods(d.eras)
	# Sobrenomes soltos das crônicas, tirados de quem aparece na própria história.
	var people := []
	for hero: Dictionary in d.lendas.values():
		people.append((String(hero.n) + " " + String(hero.s)).strip_edges())
	for bout: Dictionary in d.lutas:
		for side in ["a", "b"]:
			if String(bout[side]).begins_with("N:"):
				people.append(String(bout[side]).substr(2).get_slice("|", 0))
	for source: String in people:
		var alias := MirrorWorld.rival(source)
		var last := source.get_slice(" ", source.get_slice_count(" ") - 1)
		if last.length() > 3 and alias != source and not _solo.has(last):
			_solo[last] = alias.get_slice(" ", alias.get_slice_count(" ") - 1)
	_solo_re = RegEx.create_from_string("\\b(?:\\Q" + "\\E|\\Q".join(_solo.keys()) + "\\E)\\b")
	for hero: Dictionary in d.lendas.values():
		var alias := MirrorWorld.rival((String(hero.n) + " " + String(hero.s)).strip_edges())
		hero.n = alias.get_slice(" ", 0)
		hero.s = alias.substr(String(hero.n).length() + 1)
		hero.a = _nick(alias, String(hero.a) != "", hero.get("sexo", "m") == "f", String(hero.cu))
		hero.bio = []
	for bout: Dictionary in d.lutas + d.torneios:
		for side in ["a", "b"]:
			if String(bout[side]).begins_with("N:"):
				bout[side] = _pair(bout[side])
		if bout.has("nota"):
			bout.nota = _story(bout.nota)
	for div: String in d.linhagem:
		d.linhagem[div] = _story(d.linhagem[div])
	for key: String in d.hall:
		d.hall[key][1] = "Campeão que marcou uma geração." if d.lendas.get(key, {}).get("sexo", "m") == "m" else "Campeã que marcou uma geração."
	for league: Dictionary in d.outras:
		league.nome = text(league.nome)
		league.sigla = text(league.sigla)
		league.texto = _story(league.texto)
		league.campeoes = _story(league.campeoes)
		for hero: Array in league.get("titulares", []):
			hero[0] = MirrorWorld.rival(hero[0])
	d.erase("_doc")
	_save(WORLD + "historia_real.json", _recode(d))


## As noites das lutas históricas: o evento troca de nome, a casa sai e a ficha segue o personagem.
func _nights() -> void:
	var d: Dictionary = _read(WORLD + "lutas_historicas.json")
	d.erase("_doc")
	for night: Dictionary in d.lutas:
		night.ev = _event(night.ev)
		night.erase("loc")
	var people := {}
	for key: String in d.gente:
		people[_pair(key) if key.begins_with("N:") else key] = d.gente[key]
	d.gente = people
	_save(WORLD + "lutas_historicas.json", _recode(d))


## As chaves ("royce") também lembram a pessoa: cada uma vira o sobrenome do personagem.
func _codes() -> void:
	var d: Dictionary = _read(WORLD + "historia_real.json")
	var used := {}
	for key: String in d.lendas:
		var alias := MirrorWorld.rival((String(d.lendas[key].n) + " " + String(d.lendas[key].s)).strip_edges())
		var base := RealPhotos.slug(alias.substr(alias.get_slice(" ", 0).length() + 1), "").replace("-", "")
		var code := base
		var i := 2
		while used.has(code):
			code = base + str(i)
			i += 1
		used[code] = true
		codes[key] = code


func _faces() -> void:
	for name: String in FACES:
		var d: Dictionary = FACES[name].duplicate(true)
		if faces:
			var from: Dictionary = _read(WORLD + name + ".json")
			var rows: Dictionary = from.get("atletas", from)
			var kept := {}
			for key: String in rows:
				if slugs.has(key) and not kept.has(slugs[key]):
					kept[slugs[key]] = _walk(rows[key])
			d = from if from.has("atletas") else kept
			d.erase("_doc")
			if d.has("atletas"):
				d.atletas = kept
		elif name == "atletas_reais":
			RealPhotos.study("")
			d.atletas = _builds(_read(WORLD + name + ".json").atletas)
		_save(WORLD + name + ".json", d)
	# A leitura da foto oficial de cada atleta real não entra na loja de jeito nenhum.
	_remove(out + WORLD + "semelhanca3d.bin")
	_remove(out + WORLD + "feicoes2d.bin")
	for name: String in FACE_BINS:
		_remove(out + WORLD + name + ".bin")
		if faces:
			_rename_bin(WORLD + name + ".bin")


## Porte, cabelo, barba e pele do personagem (decisão do dono em 2027-01-02). Não vão os traços do rosto nem o desenho e o
## lugar das tatuagens: só quanto da pele é tatuada, para o jogo sortear peças do catálogo próprio.
func _builds(rows: Dictionary) -> Dictionary:
	var kept := {}
	var women := FileAccess.get_file_as_string("res://tools/modelagem/mulheres.txt").split("\n")
	for key: String in slugs:
		if kept.has(slugs[key]) or not (rows.has(key) or RealPhotos._profiles.has(key) or HumanLikeness.has(key) or not RealPhotos.baked_model(key).is_empty()):
			continue
		var row := MirrorWorld.build_of(key, key in women)
		var seen: Dictionary = rows.get(key, {})
		if seen.has("eth"):
			row["eth"] = seen.eth
		if seen.has("tt"):
			row["tt"] = MirrorWorld.ink_level(seen)
		if not row.is_empty():
			kept[slugs[key]] = row
	return kept


## Os binários trazem a lista de atletas em JSON logo depois do tamanho dela.
func _rename_bin(path: String) -> void:
	var b := FileAccess.get_file_as_bytes("res://" + path)
	var at: int = {"CPR1":16, "CPS1":24, "CPM1":4}[b.slice(0, 4).get_string_from_ascii()]
	var head := b.decode_s32(at)
	var names: Array = JSON.parse_string(b.slice(at + 4, at + 4 + head).get_string_from_utf8())
	var used := {}
	for i in names.size():
		var alias := String(slugs.get(names[i], ""))
		if alias == "" or used.has(alias):
			alias = "x-%d" % i
		used[alias] = true
		names[i] = alias
	var list := JSON.stringify(names, "", false).to_utf8_buffer()
	var start := at + 4 + head
	if at != 4:
		start = at + 4 + ((head + 3) & ~3)
	while list.size() % 4 != 0:
		list.append(32)
	var result := b.slice(0, at + 4)
	result.encode_s32(at, list.size())
	result.append_array(list)
	result.append_array(b.slice(start))
	var f := FileAccess.open(out + path, FileAccess.WRITE)
	f.store_buffer(result)
	f.close()


func _recode(value: Variant) -> Variant:
	if value is String:
		return codes.get(value, value)
	if value is Array:
		return (value as Array).map(_recode)
	if value is Dictionary:
		var r := {}
		for key: Variant in value:
			r[codes.get(key, key)] = value[key] if key in ["n", "s", "c", "cu", "et", "p", "base", "div"] else _recode(value[key])
		return r
	return value


## O dicionário da loja só diz quais nomes já são de personagens. Não há nome de origem nele.
func _book() -> Dictionary:
	var names := {}
	for alias: String in MirrorWorld._people.values():
		names[alias] = true
	return {"pessoas":{}, "academias":{}, "apelidos":MirrorWorld._book.apelidos, "homonimos":{}, "nomes":names.keys()}


## O gerador precisa continuar evitando nomes conhecidos. Vai só o resumo de cada um.
func _reserved() -> void:
	NameGenerator._prepare()
	var veiled := {}
	for key: String in NameGenerator._famous:
		veiled[NameGenerator.veiled(key)] = true
	for source: String in MirrorWorld._people:
		veiled[NameGenerator.veiled(NameGenerator._key(source))] = true
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out + "data/names/names.json"))
	names.famous = veiled.keys()
	_save("data/names/names.json", names)
	var mma: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out + WORLD + "mma.json"))
	mma.famous = []
	mma.famous_teams = []
	_save(WORLD + "mma.json", mma)


# --- Código ------------------------------------------------------------------------------------

func _scripts(folder: String) -> void:
	for sub in DirAccess.get_directories_at("res://" + folder):
		_scripts(folder + "/" + sub)
	for file in DirAccess.get_files_at("res://" + folder):
		if not file.ends_with(".gd") or file == "mod_packs.gd":
			continue
		var path := folder + "/" + file
		var source := FileAccess.get_file_as_string("res://" + path)
		var result := _tables(file, source)
		var lines := result.split("\n")
		for i in lines.size():
			var line: String = lines[i]
			if line.strip_edges().begins_with("#"):
				lines[i] = ""
				continue
			lines[i] = _literals(line)
		result = "\n".join(lines)
		if result != source:
			var f := FileAccess.open(out + path, FileAccess.WRITE)
			f.store_string(result)
			f.close()


func _literals(line: String) -> String:
	if not line.contains("\""):
		return line
	var r := ""
	var at := 0
	for hit: RegExMatch in _quote.search_all(line):
		var raw := hit.get_string()
		var body := raw.substr(1, raw.length() - 2)
		if not (body.begins_with("res://") or body.begins_with("user://")):
			# A guarda, a entrada e o calção próprios seguem com a chave do personagem. "nome-sobrenome-0" é a segunda página da
			# mesma pessoa.
			var tail := body.rfind("-")
			body = slugs[body.left(tail)] + body.substr(tail) if tail > 0 and slugs.has(body.left(tail)) and body.substr(tail + 1).is_valid_int() else text(body)
			if body.begins_with("UFC") and body.is_valid_identifier() and body.length() > 3:
				body = "VANTA" + body.substr(3)
		r += line.substr(at, hit.get_start() - at) + "\"" + body + "\""
		at = hit.get_end()
	return r + line.substr(at)


func _tables(file: String, source: String) -> String:
	var from := source.find("# edicao_loja: inicio")
	if from < 0:
		return source
	var to := source.find("# edicao_loja: fim", from)
	var block := "const ALIASES := {}\n"
	if file == "history_mirror.gd":
		block = "const SHORT := {}\n"
	elif file == "real_photos.gd":
		block = "const PAGES := {}\nconst HEADINGS := {}\nconst HOMONYMS := {}\n"
	elif file == "venue_design.gd":
		block = "const ALIAS := {}\n"
	elif file == "mirror_brands.gd":
		var same := func(table: Dictionary) -> Dictionary:
			var r := {}
			for name: String in table.values():
				r[name] = name
			return r
		var brands := {}
		for id: String in MirrorBrands.BRANDS:
			var row: Array = MirrorBrands.BRANDS[id].duplicate()
			row[0] = row[1]
			brands[id] = row
		block = "const SERIES := %s\nconst BRANDS := %s\nconst ARCHIVE := %s\nconst SHORTS := {}\nconst LOOSE := {}\n" % [
			JSON.stringify(same.call(MirrorBrands.SERIES)), JSON.stringify(brands), JSON.stringify(same.call(MirrorBrands.ARCHIVE))]
	return source.substr(0, from) + block + source.substr(to)


func _mark() -> void:
	_save("data/edicao_loja.json", {"edicao":"loja", "rostos":faces, "versao":ProjectSettings.get_setting("application/config/version")})
