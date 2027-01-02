class_name MirrorWorld
extends RefCounted
## A carreira espelhada nasce do mesmo recorte esportivo. Os nomes são
## persistidos nos objetos do save, sem alterar o catálogo compartilhado.
static var pending := false
static var _on := false
static var _building := false
const BOOK := "res://data/world/espelho.json"
static var _book := {}
static var _people := {}
static var _reverse := {}
## Nomes de origem sem acento, para um personagem montado não cair em cima de alguém.
static var _plain := {}
static var _phrases := {}
static var _width := {}
static var _last := {}
static var _words: RegEx
static var _givens := {}
static var _given_names: Array = []
static var _surnames: Array = []


static func active() -> bool:
	return _on


static func ready() -> bool:
	return _on and not _building


static func is_mirror(w: GameWorld) -> bool:
	return w != null and int(w.event_counters.get("_mirror", 0)) == 1


## A liga principal do mundo fictício se chamava AFC até a 4.22. Leva o nome novo ao save antes de
## o mundo ser montado. "AFC" sozinho é também o código da Ásia, então só muda onde é nome da liga.
static func refit(d: Dictionary) -> void:
	var counters: Dictionary = d.get("ev_count", {})
	if int(counters.get("_mirror", 0)) != 1 or counters.has("_vanta"):
		return
	counters["_vanta"] = 1
	var league := RegEx.create_from_string("\\bAFC\\b(?!( \\d+)?( -|:)? \\p{L}+ (Fighters|Fighting|FC)\\b)")
	_renamed(d, league)
	for row: Dictionary in d.get("teams", []):
		for field: String in ["name", "short"]:
			if row.get(field) == "AFC":
				row[field] = MirrorBrands.short("ufc")
	if counters.get("_top") == "AFC":
		counters["_top"] = MirrorBrands.short("ufc")


static func _renamed(value: Variant, league: RegEx) -> void:
	if not (value is Dictionary or value is Array):
		return
	for key: Variant in (value if value is Dictionary else range((value as Array).size())):
		var item: Variant = value[key]
		if item is String:
			if item != "AFC" and item.contains("AFC"):
				value[key] = MirrorBrands.feminine(league.sub(item, MirrorBrands.short("ufc"), true))
			elif item.contains("Atlas "):
				value[key] = item.replace("Atlas Fighting Championship", MirrorBrands._BROADCAST.ufc[0]).replace("Atlas Live", MirrorBrands._BROADCAST.ufc[1])
		else:
			_renamed(item, league)


## Os nomes mudaram (um pacote entrou ou saiu): o dicionário é montado de novo no próximo uso.
static func reset() -> void:
	_book = {}
	_people = {}
	for table: Dictionary in [_reverse, _plain, _phrases, _width, _last, _givens]:
		table.clear()
	_given_names.clear()
	_surnames.clear()


## O dicionário é compartilhado, somente para leitura. Não se faz uma cópia do
## catálogo esportivo e nenhuma substituição altera os dados do Mundo Real.
static func _load() -> void:
	if not _book.is_empty():
		return
	_words = RegEx.create_from_string("[\\p{L}\\p{N}]+(?:['’-][\\p{L}\\p{N}]+)*")
	_book = DataDB._load(BOOK)
	if ModPacks.active():
		_book = _packed(_book)
	for name: String in _book.get("nomes", []):
		_reverse[name] = name
	_people = _book.pessoas
	for src: String in _people:
		var target := String(_people[src])
		if not _reverse.has(target):
			_reverse[target] = src
		_index(src, target)
		var last := src.rsplit(" ", true, 1)[-1]
		if last.length() >= 3 and not _last.has(last):
			_last[last] = target.rsplit(" ", true, 1)[-1]
	# Também nas equipes pequenas que só aparecem em uma ficha.
	for card: Dictionary in preload("res://scripts/systems/real_gyms.gd").directory().values():
		_book.academias[card.name] = ModPacks.gym(card.mirror)
	for src: String in _book.academias:
		_index(src, String(_book.academias[src]))
	for target: String in _book.homonimos.values():
		_reverse[target] = "Magomed Magomedov"
	# Carreiras salvas antes de uma troca na lista ainda usam o nome fictício anterior.
	var older: Dictionary = _book.get("antigos", {})
	for name: String in older:
		if not _reverse.has(name) and _reverse.has(older[name]):
			_reverse[name] = _reverse[older[name]]


## O mesmo dicionário com os nomes dos pacotes ativos no lugar dos nomes do jogo.
static func _packed(plain: Dictionary) -> Dictionary:
	var out := plain.duplicate(true)
	for src: String in out.pessoas:
		out.pessoas[src] = ModPacks.person(out.pessoas[src])
	for key: String in out.homonimos:
		out.homonimos[key] = ModPacks.person(out.homonimos[key])
	for src: String in out.academias:
		out.academias[src] = ModPacks.gym(out.academias[src])
	for name: String in out.get("antigos", {}):
		out.antigos[name] = ModPacks.person(out.antigos[name])
	var nicks := {}
	for name: String in out.apelidos:
		nicks[ModPacks.person(name)] = out.apelidos[name]
	out.apelidos = nicks
	out["nomes"] = (out.get("nomes", []) as Array).filter(func(name: String) -> bool: return ModPacks.person(name) == name)
	out.pessoas.merge(ModPacks.book().atletas)
	out.academias.merge(ModPacks.book().academias)
	return out


## Busca por sequências completas de palavras. Não percorrer 13 mil nomes a
## cada notícia nem trocar parte de outro sobrenome que tenha o mesmo início.
static func _index(src: String, target: String) -> void:
	_phrases[src.to_lower()] = target
	var start := src.get_slice(" ", 0).to_lower().trim_suffix(".")
	_width[start] = maxi(int(_width.get(start, 0)), src.count(" ") + 1)


static func athlete(full_name: String) -> String:
	_load()
	var name := full_name.strip_edges()
	if _people.has(name):
		return String(_people[name])
	if _reverse.has(name):
		return name
	return String(_phrases.get(name.to_lower(), name))


## Adversário das carreiras completas (3.67). São milhares de nomes que só aparecem numa luta: quem
## não está no dicionário recebe sempre o mesmo nome de personagem, montado com os nomes dos outros
## (o prenome vira o que já vira nos demais, e o sobrenome, um da mesma terminação).
static func rival(full_name: String) -> String:
	var known := athlete(full_name)
	var name := full_name.strip_edges()
	if Edition.store or known != name or _reverse.has(name) or name == "" or name == "Adversário não identificado":
		return known
	if _given_names.is_empty():
		var ends := {}
		for src: String in _people:
			var target := String(_people[src])
			var given := target.get_slice(" ", 0)
			var last := target.rsplit(" ", true, 1)[-1]
			_givens[src.get_slice(" ", 0).to_lower()] = given
			_plain[NameGenerator._key(src)] = true
			if not ends.has(last):
				ends[last] = true
				_surnames.append(last)
			if not ends.has("·" + given):
				ends["·" + given] = true
				_given_names.append(given)
	var words := name.split(" ", false)
	var seed_value := absi(hash([name, "rival"]))
	var first := String(_givens.get(words[0].to_lower(), _given_names[seed_value % _given_names.size()]))
	var tail := words[words.size() - 1].to_lower().right(2)
	var alias := ""
	for i in _surnames.size():
		var last := String(_surnames[(seed_value / 7 + i) % _surnames.size()])
		if i < _surnames.size() / 2 and not last.to_lower().ends_with(tail):
			continue
		alias = first + " " + last
		if not _plain.has(NameGenerator._key(alias)) and alias.to_lower() != name.to_lower() and last.to_lower() != words[words.size() - 1].to_lower():
			break
	return alias


static func original(full_name: String) -> String:
	_load()
	return String(_reverse.get(full_name.strip_edges(), full_name))


## O nome de origem deste personagem, com ou sem pacote por cima e mesmo depois de o jogador trocar o nome dele.
static func source(f: Fighter) -> String:
	var root := " ".join(f.root_name()).strip_edges()
	return original(ModPacks.person(root))


static func nickname_of(alias: String) -> String:
	_load()
	return String(_book.apelidos.get(alias, ""))


static func gym(real_name: String) -> String:
	_load()
	return String(_book.academias.get(real_name, real_name))


static func mask(text: String) -> String:
	if text.is_empty():
		return ""
	_load()
	if _reverse.has(text):
		return text
	var changed := MirrorBrands.mask(text)
	var exact := changed.to_lower()
	if _phrases.has(exact):
		return String(_phrases[exact])
	var words := _words.search_all(changed)
	var offset := 0
	var index := 0
	var parts := PackedStringArray()
	# Ao processar uma segunda vez um card já espelhado, não trocar o
	# sobrenome de uma pessoa fictícia por coincidência com outro atleta.
	var pair := (" vs" in exact or " x " in exact or " × " in exact) and changed != text
	while index < words.size():
		var part: RegExMatch = words[index]
		var token := part.get_string()
		var width := mini(int(_width.get(token.to_lower(), 0)), words.size() - index)
		var replacement := ""
		var end := part.get_end()
		while width > 0:
			end = words[index + width - 1].get_end()
			var key := exact.substr(part.get_start(), end - part.get_start())
			if _phrases.has(key):
				replacement = String(_phrases[key])
				break
			if _phrases.has(key + "."):
				replacement = String(_phrases[key + "."])
				if changed.substr(end, 1) == ".":
					end += 1
				break
			width -= 1
		if replacement == "" and pair and _last.has(token):
			replacement = String(_last[token])
		if replacement != "":
			parts.append(changed.substr(offset, part.get_start() - offset))
			parts.append(replacement)
			offset = end
		index += maxi(1, width)
	return changed if offset == 0 else "".join(parts) + changed.substr(offset)


static func activate(on: bool, building := false) -> void:
	_on = on
	_building = on and building
	if on:
		_load()


## Os dados esportivos, os IDs e o estado do gerador são os mesmos da entrada
## real. A transformação é feita uma única vez, após campeões, vínculos,
## rankings e confrontos terem sido resolvidos pelos IDs e nomes de origem.
static func finish(w: GameWorld) -> void:
	if not is_mirror(w) or not _building:
		return
	var ids := {}
	for value: Variant in w.lore.get("ids", {}).values():
		ids[int(value)] = true
	var used := {}
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f) and not ids.has(f.id):
			continue
		var source := (f.first + " " + f.last).strip_edges()
		var key := String(f.vida.get("chave_ligas", ""))
		var name := String(_book.homonimos.get(key, athlete(source)))
		disguise(f, _distinct(name, used), w.age_of(f))
	for f: Fighter in w.fighters.values():
		# Um gerado aleatório nunca deve ocupar o nome reservado de um campeão.
		if not f.vida.has("espelho"):
			avoid_namesake(f, used)
			used[f.display_name().strip_edges()] = true
		_text_fields(f.history)
		_text_fields(f.marks)
		_text_fields(f.past_teams)
	var renamed := {}
	for t: Team in w.teams.values():
		var dest := gym(t.name)
		var plain := String(ModPacks.gym_base(dest))
		if plain != dest:
			renamed[str(t.id)] = [plain, dest]
		if dest != t.name:
			t.name = dest
			t.short = WorldGenerator.short_of(dest)
			var crest := IdentityGen.crest_of(t)
			t.crest_shape = int(crest[0])
			t.crest_pattern = int(crest[1])
			t.logo_style = absi(hash(dest + "logo")) % GymLogo.STYLES.size()
	for match_row: Array in w.league_past:
		for slot in [5, 6]:
			if match_row.size() > slot and match_row[slot] != "":
				match_row[slot] = athlete(String(match_row[slot]))
	for ev: FightEvent in w.events.values():
		ev.name = mask(ev.name)
	for rows: Variant in [w.news, w.hall, w.title_history, w.awards, w.leagues, w.records, w.inbox, w.offers]:
		_text_fields(rows)
	ModPacks.seal(w, renamed)
	_building = false


## O que o personagem herda do atleta que o inspirou: o porte, o cabelo, a barba, a pele e o calção. Os traços do rosto, o
## olho e as tatuagens ficam de fora: o rosto sai do gerador e a tinta, do catálogo do jogo.
const BODY := ["wt", "ms", "bf", "tr", "cu", "fem", "sk", "er", "fis", "mc", "gris", "chest_hair",
	"hs", "hc", "bd", "bc", "hair_taper", "hair_tint", "an_volume", "an_density",
	"an_shoulders", "an_ribs", "an_lats", "an_waist", "an_hips", "an_torso", "an_neck", "an_neck_width", "an_upper", "an_lower", "an_delts",
	"an_pecs", "an_abdomen", "an_cuts", "an_veins", "an_arms", "an_legs", "an_hands", "an_feet", "an_slope", "an_forearms", "an_calves",
	"an_wrists", "an_ankles", "an_biceps", "an_triceps", "an_bicep_peak", "an_waist_height", "an_quads", "an_hamstrings", "an_calf_height",
	"kit_cut", "sh_c", "sh_t", "sh_ink", "sh_d", "sh_print", "sh_fabric", "sh_title", "sh_thread"]


## Troca a identidade do atleta pela do personagem: nome, rosto, tatuagens e apelido. O porte e a aparência geral ficam.
static func disguise(f: Fighter, name: String, age: int = 28) -> void:
	var key := RealPhotos.slug_of(f)
	f.vida["espelho"] = 1
	f.vida.erase("portrait_key")
	f.first = name.get_slice(" ", 0)
	f.last = name.substr(f.first.length() + 1)
	f.family_first = false
	ModPacks.mark(f, name)
	if Edition.faces:
		# Na loja o elenco já nasce com o nome fictício. O visual e o apelido são os dele.
		return
	# Não reutilizar recortes, retratos ou o molde de rosto da pessoa real.
	var fresh := {"semente":hash(["espelho", name])}
	for k: String in BODY:
		if f.look.has(k):
			fresh[k] = f.look[k]
	# Na loja a ficha já sai pronta com a chave do personagem (tools/edicao_loja.gd).
	var known := {}
	if not f.vida.has("chave_ligas"):
		known = RealPhotos.seen(key) if Edition.store else build_of(key, f.is_female())
	for k: String in known:
		if k in BODY and not (k in ["ms", "bf"] and int(f.look.get("fis", 0)) == 1 and f.look.has(k)):
			fresh[k] = known[k]
	if f.vida.has("real") or not known.is_empty():
		fresh[VisualIdentity.BORN] = f.face_seed
		fresh.dna = VisualIdentity.genome(int(fresh.semente))
		for axis: String in VisualIdentity.AXES:
			if axis not in RealPhotos.HEAD_AXES and f.look.get("dna") is Dictionary and f.look.dna.has(axis):
				fresh.dna[axis] = f.look.dna[axis]
	var inked := ink_level(f.look)
	if f.look.get("fis") == null and not known.is_empty():
		inked = ink_level(known if Edition.store else RealPhotos.profile(key))
	f.look = fresh
	f.look0 = {}
	VisualIdentity.sync(f)
	if not fresh.has("hs") or not fresh.has("bd"):
		var r := RandomNumberGenerator.new()
		r.seed = hash([name, "estilo"])
		FighterGenerator._grooming(f, r, String(f.look.get("cu", "en")))
		f.look.merge(fresh, true)
	if inked > 0:
		# Quem luta tatuado continua tatuado, com outras peças, de outro tatuador.
		var pieces := InkWear.outfit(hash([name, "tinta"]), inked, InkWear.land(f), f.is_female(), age)
		if not pieces.is_empty():
			f.look.tinta = pieces
	if not f.vida.has("apelido0"):
		f.nickname = _nickname(f, name)


## Porte, cabelo, barba e pele do estudo de um atleta, sem os traços do rosto.
static func build_of(key: String, female: bool) -> Dictionary:
	var out := {}
	var study := RealPhotos.profile(key)
	for k: String in study:
		if k in BODY:
			out[k] = study[k]
	# O corte, a barba e a cor do cabelo conferidos na foto oficial valem sobre o estudo.
	out.merge(HumanLikeness.catalogue(key, female, out), true)
	return out


## Quanto da pele é tatuada, de 0 (nada) a 3 (corpo fechado), sem dizer o quê nem onde.
static func ink_level(look: Dictionary) -> int:
	if not look.get("ink") is Dictionary:
		return clampi(int(look.get("tt", 0)), 0, 3)
	var n := 0
	for spot: Variant in (look.ink as Dictionary).values():
		n += int(spot is Dictionary and String(spot.get("m", "none")) != "none")
	return 0 if n == 0 else (1 if n <= 2 else (2 if n <= 5 else 3))


static func _text_fields(value: Variant) -> void:
	if value is Array:
		for item: Variant in value:
			_text_fields(item)
	elif value is Dictionary:
		for key: Variant in value:
			var item: Variant = value[key]
			if item is Dictionary or item is Array:
				_text_fields(item)
			elif item is String and key in ["name", "n", "event", "opp_name", "text", "how", "fim", "reason", "title", "body", "label"]:
				value[key] = mask(item)


## Não gastar outra retirada da sequência da simulação para resolver uma
## coincidência entre a nova safra e uma identidade reservada do arquivo.
static func avoid_namesake(f: Fighter, used: Dictionary = {}) -> void:
	var display := f.display_name().strip_edges()
	var i := 0
	while used.has(display) or _people.has(display) or _reverse.has(display):
		f.last += " " + _middle(f.id + i)
		display = f.display_name().strip_edges()
		i += 1


static func _middle(id: int) -> String:
	const SECOND := ["Lima","Rios","Neves","Vega","Melo","Lopes","Ramos","Rosa","Neri","Costa","Lira","Cruz"]
	return SECOND[absi(id) % SECOND.size()]


static func _distinct(name: String, used: Dictionary) -> String:
	var result := name
	var i := 0
	while used.has(result):
		result += " " + _middle(hash(name) + i)
		i += 1
	used[result] = true
	return result


static func _nickname(f: Fighter, name: String) -> String:
	if _book.apelidos.has(name):
		return String(_book.apelidos[name])
	if f.nickname.is_empty():
		return ""
	var lang := FighterGenerator._lang_of(String(f.look.get("cu", "en")))
	var pool: Dictionary = DataDB.mma().get("nick_f" if f.is_female() else "nicknames", {})
	var choices: Array = pool.get(lang, pool.get("en", []))
	for i in choices.size():
		var label := String(choices[(absi(hash(name)) + i) % choices.size()])
		if label.to_lower() != f.nickname.to_lower():
			return label
	return ""
