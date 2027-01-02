class_name ModPacks
extends RefCounted
## Pacotes de mods. O pacote é um .cagemod (zip) com um manifesto.json e imagens soltas: só dados,
## nunca código. Nomes, fotos, aparência, fichas, academias e ligas valem no mundo fictício, e as chaves
## são sempre os nomes fictícios do jogo: desligar o pacote devolve cada um ao que era. As criações da
## Oficina (calções, golpes, filtros, câmeras...) que vêm no pacote valem em qualquer mundo.
##
## Cada pacote pode ter partes desligadas: `fora` no estado guarda as que o jogador não quis.
##
## Os pacotes que o jogador monta no próprio jogo (`ModBuilder`) moram na mesma pasta e valem do
## mesmo jeito. A lista `meus` do estado diz quais podem ser editados aqui.
##
## Um toque em "Baixar tudo" lê o catálogo oficial e instala o que ele lista. O mesmo caminho
## serve para o link colado pelo jogador, que pode ser um pacote ou outro catálogo.

const FORMAT := "CagePulse/pacote/1"
const CATALOG_FORMAT := "CagePulse/mods/1"
const OFFICIAL := "https://raw.githubusercontent.com/fragamurilo-netizen/games-and-games/main/noite-de-luta/mods/catalogo.json"
const ROOT := "user://mods/pacotes/"
const STATE := ROOT + "estado.json"
const MANIFEST := "manifesto.json"
const MAX_FILE := 96 * 1024 * 1024
const MAX_OPEN := 256 * 1024 * 1024
const MAX_IMAGE := 6 * 1024 * 1024
const MAX_MANIFEST := 8 * 1024 * 1024
const MAX_ENTRIES := 6000
const MAX_PACKS := 60
const MAX_CREATIONS := 200
const COVER := "capa.png"
const CHUNK := 1024 * 1024
const Collections := preload("res://scripts/systems/athlete_collections.gd")
const WorldIndex := preload("res://scripts/systems/world_editor_index.gd")

static var _packs: Array = []
static var _loaded := false
## Os pacotes estão sendo lidos agora: o que se perguntar no meio não pode ficar guardado pela metade.
static var _reading := false
static var _book := {}
static var _bases := {}
static var _gym_bases := {}
static var _signs := {}
static var _sign_re: RegEx
static var _logos := {}
## Catálogos já consultados nesta sessão: endereço → linhas.
static var catalogs := {}

## Andamento do download, que continua mesmo se o jogador sair da tela.
static var busy := false
static var label := ""
static var got := 0
static var size := 0
static var error := ""
static var _stop := false


# --- Biblioteca --------------------------------------------------------------------------------

static func _state() -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
	var state := {"ordem": [], "inativos": [], "meus": [], "origens": {}, "fora": {}}
	if raw is Dictionary:
		for key: String in ["ordem", "inativos", "meus"]:
			if raw.get(key) is Array:
				state[key] = (raw[key] as Array).filter(func(id: Variant) -> bool: return Collections._id_ok(id))
		if raw.get("origens") is Dictionary:
			for id: Variant in raw.origens:
				if Collections._id_ok(id) and raw.origens[id] is String and _allowed(raw.origens[id]):
					state.origens[id] = raw.origens[id]
		if raw.get("fora") is Dictionary:
			for id: Variant in raw.fora:
				if Collections._id_ok(id) and raw.fora[id] is Array:
					state.fora[id] = PARTS.keys().filter(func(k: String) -> bool: return k in raw.fora[id])
	return state


static func _save_state(state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var f := FileAccess.open(STATE + ".part", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	return DirAccess.rename_absolute(STATE + ".part", STATE) == OK


## As partes de um pacote que se ligam e desligam em separado.
const PARTS := {"nomes": "Nomes e apelidos", "fotos": "Fotos", "visual": "Aparência e jeito de lutar", "fichas": "Medidas e atributos",
	"academias": "Academias", "ligas": "Ligas", "criacoes": "Criações da Oficina"}


## O que o pacote traz: [[parte, quantos], ...], só as que têm alguma coisa.
static func parts_of(p: Dictionary) -> Array:
	var n := {}
	for row: Dictionary in p.atletas.values():
		for it: Array in [["nomes", ["nome", "apelido", "sem_apelido"]], ["fotos", ["foto"]], ["visual", ["modelo", "oficina"]], ["fichas", ["ficha"]]]:
			if (it[1] as Array).any(func(k: String) -> bool: return row.has(k)):
				n[it[0]] = int(n.get(it[0], 0)) + 1
	n["academias"] = p.academias.size()
	n["ligas"] = p.ligas.size()
	for rows: Dictionary in (p.get("criacoes", {}) as Dictionary).values():
		n["criacoes"] = int(n.get("criacoes", 0)) + rows.size()
	var out := []
	for part: String in PARTS:
		if int(n.get(part, 0)) > 0:
			out.append([part, int(n[part])])
	return out


## Esta parte do pacote vale agora?
static func takes(p: Dictionary, part: String) -> bool:
	return p.ativo and not part in p.get("fora", [])


static func set_part(id: String, part: String, on: bool) -> void:
	var state := _state()
	var out: Array = state.fora.get(id, [])
	out.erase(part)
	if not on and PARTS.has(part):
		out.append(part)
	state.fora[id] = out
	if out.is_empty():
		state.fora.erase(id)
	_save_state(state)
	refresh()


## Pacotes instalados, na ordem de instalação: [{id, nome, autor, licenca, revisao, resumo, ativo, dados}].
static func library() -> Array:
	if not _loaded:
		_loaded = true
		_reading = true
		_packs = []
		WorkshopImages._packed.clear()
		var state := _state()
		for id: String in state.ordem:
			var m := _manifest(FileAccess.get_file_as_bytes(ROOT + id + "/" + MANIFEST))
			if m.get("id", "") == id:
				m["ativo"] = id not in state.inativos
				m["meu"] = id in state.meus
				m["origem"] = String(state.origens.get(id, ""))
				m["fora"] = state.fora.get(id, [])
				for image: String in images_of(m):
					var file := ROOT + id + "/" + _picture_file(image)
					if FileAccess.file_exists(file):
						WorkshopImages._packed[image] = file
				_packs.append(m)
		_reading = false
		I18n._signage.clear()
	return _packs


static func active() -> bool:
	return library().any(func(p: Dictionary) -> bool: return p.ativo)


## Muda quando muda o que os pacotes ativos fazem com os nomes.
static func signature() -> String:
	var parts := PackedStringArray()
	for p: Dictionary in library():
		if p.ativo:
			parts.append("%s:%d" % [p.id, int(p.revisao)] + ("" if int(p.edicao) == 0 else ".%d" % int(p.edicao))
				+ ("" if (p.fora as Array).is_empty() else "-" + "-".join(PackedStringArray(p.fora))))
	return ",".join(parts)


static func enable(id: String, on: bool) -> void:
	var state := _state()
	state.inativos.erase(id)
	if not on:
		state.inativos.append(id)
	_save_state(state)
	refresh()


static func remove(id: String) -> void:
	if not Collections._id_ok(id):
		return
	var state := _state()
	state.ordem.erase(id)
	state.inativos.erase(id)
	state.meus.erase(id)
	state.origens.erase(id)
	state.fora.erase(id)
	_save_state(state)
	_clear(ROOT + id)
	refresh()


## O pacote de cima da lista vence quando dois mexem no mesmo nome. `by` 1 sobe, -1 desce.
static func move(id: String, by: int) -> void:
	var state := _state()
	var at: int = state.ordem.find(id)
	var to := clampi(at + by, 0, state.ordem.size() - 1)
	if at < 0 or to == at:
		return
	state.ordem.remove_at(at)
	state.ordem.insert(to, id)
	_save_state(state)
	refresh()


## Quem mais mexe nas mesmas coisas: {id do outro pacote: quantos nomes em comum}, só entre os ligados.
static func clashes(id: String) -> Dictionary:
	var out := {}
	var mine := {}
	for p: Dictionary in library():
		if p.id == id:
			mine = p
	if mine.is_empty() or not mine.ativo:
		return out
	for p: Dictionary in library():
		if p.id == id or not p.ativo:
			continue
		var n := 0
		for part: String in ["atletas", "academias", "ligas"]:
			for key: String in mine[part]:
				if p[part].has(key) and mine[part][key].keys().any(func(k: String) -> bool: return p[part][key].has(k)):
					n += 1
		if n > 0:
			out[p.id] = n
	return out


static func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + file)
	DirAccess.remove_absolute(folder)


## Uma linha do pacote mudou e a carreira aberta já recebeu a mudança: relê só o que os pacotes trocam.
static func rebook() -> void:
	_book = {}
	_bases = {}
	_gym_bases = {}


## Esquece o que foi montado com os nomes de antes.
static func refresh() -> void:
	_loaded = false
	_book = {}
	_bases = {}
	_gym_bases = {}
	_signs = {}
	_sign_re = null
	_logos = {}
	MirrorWorld.reset()
	I18n._signage.clear()
	MirrorMarks._cache.clear()
	MirrorBrands._sheets.clear()
	LeagueSheet.forget()
	OrgLook._cache.clear()
	BeltDesigns._cache.clear()
	preload("res://scripts/generation/scout_catalog.gd")._rows.clear()
	RealPhotos.forget_files()
	WorkshopImages.forget()
	Workshop.rev += 1


# --- O que os pacotes ativos trocam -------------------------------------------------------------

## {atletas, apelidos, fotos, modelos, oficina, fichas, academias, siglas, cidades, escudos, cores, ligas, logos}. O
## último pacote instalado vence.
static func book() -> Dictionary:
	if _book.is_empty():
		var out := {"atletas": {}, "apelidos": {}, "fotos": {}, "modelos": {}, "oficina": {}, "fichas": {}, "academias": {}, "siglas": {}, "cidades": {},
			"escudos": {}, "cores": {}, "ligas": {}, "logos": {}}
		for p: Dictionary in library():
			if not p.ativo:
				continue
			var folder := ROOT + String(p.id) + "/"
			var on := {}
			for part: String in PARTS:
				on[part] = takes(p, part)
			for name: String in p.atletas:
				var row: Dictionary = p.atletas[name]
				if on.nomes and row.has("nome"):
					out.atletas[name] = row.nome
				if on.nomes and (row.has("apelido") or row.has("sem_apelido")):
					out.apelidos[name] = String(row.get("apelido", ""))
				if on.fotos and row.has("foto"):
					out.fotos[name] = folder + _photo_file(row.foto)
				if on.visual and row.has("modelo"):
					out.modelos[name] = row.modelo
				if on.visual and row.has("oficina"):
					out.oficina[name] = (out.oficina.get(name, {}) as Dictionary).merged(row.oficina, true)
				if on.fichas and row.has("ficha"):
					out.fichas[name] = (out.fichas.get(name, {}) as Dictionary).merged(row.ficha, true)
			for name: String in (p.academias if on.academias else {}):
				var row: Dictionary = p.academias[name]
				if row.has("nome"):
					out.academias[name] = row.nome
				if row.has("sigla"):
					out.siglas[name] = row.sigla
				if row.has("cidade"):
					out.cidades[name] = row.cidade
				if row.has("logo"):
					out.escudos[name] = folder + _logo_file(row.logo)
				if row.has("cor1") or row.has("cor2"):
					var tint: Dictionary = out.cores.get_or_add(name, {})
					for key: String in ["cor1", "cor2"]:
						if row.has(key):
							tint[key] = row[key]
			for code: String in (p.ligas if on.ligas else {}):
				var row: Dictionary = p.ligas[code]
				var id := _league(code)
				if id == "":
					continue
				out.ligas[id] = (out.ligas.get(id, {}) as Dictionary).merged(row, true)
				if row.has("logo"):
					out.logos[id] = folder + _logo_file(row.logo)
		_book = out
		for name: String in out.atletas:
			_bases[out.atletas[name]] = name
		for name: String in out.academias:
			_gym_bases[out.academias[name]] = name
	return _book


static func person(name: String) -> String:
	return String(book().atletas.get(name, name))


## O nome fictício do jogo por trás do nome que o pacote mostra.
static func base_of(name: String) -> String:
	book()
	return String(_bases.get(name, name))


static func gym(name: String) -> String:
	return String(book().academias.get(name, name))


static func gym_base(name: String) -> String:
	book()
	return String(_gym_bases.get(name, name))


## Escudo da academia no pacote. A casa do jogador e a organização dele têm editor próprio.
static func gym_logo(t: Team) -> Texture2D:
	if t == null or t.is_user or t.kind != "academia" or book().escudos.is_empty() or not MirrorWorld.active():
		return null
	return _texture(String(book().escudos.get(gym_base(t.name), "")))


static func photo(f: Fighter) -> String:
	if f == null or not f.vida.has("espelho") or not active():
		return ""
	return String(book().fotos.get(f.vida.get("base", f.display_name().strip_edges()), ""))


static func _league(code: String) -> String:
	for id: String in MirrorBrands.BRANDS:
		if String(MirrorBrands.BRANDS[id][2]).to_upper() == code.to_upper():
			return id
	return ""


static func league(id: String) -> Dictionary:
	return book().ligas.get(id, {})


static func logo(id: String) -> Texture2D:
	return _texture(String(book().logos.get(id, "")))


static func _texture(path: String) -> Texture2D:
	if path == "":
		return null
	if not _logos.has(path):
		var img := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))
		_logos[path] = ImageTexture.create_from_image(img) if img != null else null
	return _logos[path]


## O nome das ligas troca só na tela. O save e as regras continuam com o nome do jogo.
static func sign(text: String) -> String:
	if _reading:
		return text
	if _sign_re == null:
		_signs = {}
		for id: String in book().ligas:
			var row: Dictionary = book().ligas[id]
			var from: Array = MirrorBrands.BRANDS[id]
			if row.has("nome"):
				_signs[MirrorBrands._BROADCAST.get(id, [from[1]])[0]] = row.nome
				# A casa que se chama pela sigla (VANTA, KIBA) só ganha o nome inteiro quando a sigla não mudou também.
				if from[1] != from[2] or not row.has("sigla"):
					_signs[from[1]] = row.nome
			if row.has("sigla"):
				_signs[from[2]] = row.sigla
		if _signs.is_empty():
			_sign_re = RegEx.new()
		else:
			_sign_re = MirrorBrands._pattern(_signs)
	return text if _signs.is_empty() else MirrorBrands._apply(text, _sign_re, _signs)


# --- Carreira já começada -----------------------------------------------------------------------

## Troca os nomes de um save aberto com outros pacotes. Trabalha no dicionário do save, antes de o
## mundo ser montado, e deixa em paz quem o jogador rebatizou.
static func fit(d: Dictionary) -> void:
	if int((d.get("ev_count", {}) as Dictionary).get("_mirror", 0)) != 1:
		return
	var lore: Dictionary = d.get_or_add("lore", {})
	var before: Dictionary = lore.get("mods", {})
	if String(before.get("sig", "")) == signature():
		return
	var table := {}
	var used := {}
	for row: Dictionary in d.get("fighters", []):
		used[_full(row)] = true
	var jobs := []
	for row: Dictionary in d.get("fighters", []):
		var vida: Dictionary = row.get("vida", {})
		if not vida.has("espelho"):
			continue
		var now := _full(row)
		var base := now
		if vida.has("mod"):
			if String(vida.mod) != now:
				vida.erase("mod")
				vida.erase("base")
				continue
			base = String(vida.get("base", now))
		var next := person(base)
		if next != now and used.has(next):
			next = base if not used.has(base) or base == now else now
		used[next] = true
		if next != now:
			table[now] = next
		jobs.append([row, base, next])
	var teams: Dictionary = before.get("equipes", {})
	var kept := {}
	for row: Dictionary in d.get("teams", []):
		var now := String(row.get("name", ""))
		var pair: Array = teams.get(str(int(row.get("id", -1))), [now, now])
		var base := String(pair[0]) if String(pair[1]) == now else now
		var next := gym(base)
		if next != now:
			table[now] = next
			row["short"] = WorldGenerator.short_of(next)
		if next != base:
			kept[str(int(row.get("id", -1)))] = [base, next]
	if not table.is_empty():
		_retext(d, table)
	for job: Array in jobs:
		wear(job[0], job[1], job[2])
		_model_row(job[0], job[1])
	var signs_: Dictionary = before.get("placas", {})
	var written := {}
	for row: Dictionary in d.get("teams", []):
		var id := str(int(row.get("id", -1)))
		var base := String((kept[id] as Array)[0]) if kept.has(id) else String(row.get("name", ""))
		if signs_.has(id):
			# Como nas cores: só volta o que o pacote escreveu.
			var was: Array = signs_[id]
			for i in 2:
				if was[i * 2 + 1] != null and row.get(["short", "city"][i]) == was[i * 2 + 1]:
					row[["short", "city"][i]] = was[i * 2]
		if row.get("user", false) or not (book().siglas.has(base) or book().cidades.has(base)):
			continue
		written[id] = [row.get("short", ""), book().siglas.get(base), row.get("city", ""), book().cidades.get(base)]
		row["short"] = book().siglas.get(base, row.get("short", ""))
		row["city"] = book().cidades.get(base, row.get("city", ""))
	var tints: Dictionary = before.get("cores", {})
	var painted := {}
	for row: Dictionary in d.get("teams", []):
		var id := str(int(row.get("id", -1)))
		if tints.has(id):
			var was: Array = tints[id]
			# Só devolve a cor que o pacote pôs: a que o jogador trocou depois fica.
			if [row.get("c1"), row.get("c2")] == [was[2], was[3]]:
				row["c1"] = was[0]
				row["c2"] = was[1]
		var base := String((kept[id] as Array)[0]) if kept.has(id) else String(row.get("name", ""))
		if row.get("user", false) or not book().cores.has(base):
			continue
		var from := [row.get("c1", "b3262e"), row.get("c2", "f1f0ec")]
		var tint: Dictionary = book().cores[base]
		row["c1"] = Color(String(tint.get("cor1", from[0]))).to_html(false)
		row["c2"] = Color(String(tint.get("cor2", from[1]))).to_html(false)
		painted[id] = from + [row["c1"], row["c2"]]
	lore["mods"] = {"sig": signature(), "equipes": kept, "cores": painted, "placas": written}


static func _full(row: Dictionary) -> String:
	return (String(row.get("first", "")) + " " + String(row.get("last", ""))).strip_edges()


## Nome e apelido do pacote na ficha do save, com o que havia antes guardado ao lado.
static func wear(row: Dictionary, base: String, next: String) -> void:
	var vida: Dictionary = row.vida
	row["first"] = next.get_slice(" ", 0)
	row["last"] = next.substr(String(row.first).length() + 1)
	if next != base:
		vida["base"] = base
		vida["mod"] = next
	else:
		vida.erase("base")
		vida.erase("mod")
	var nick := String(vida.get("apelido0", row.get("nick", "")))
	if book().apelidos.has(base):
		vida["apelido0"] = nick
		row["nick"] = String(book().apelidos[base])
	elif vida.has("apelido0"):
		row["nick"] = nick
		vida.erase("apelido0")


## Anota na carreira nova quem nasceu com nome de pacote.
static func mark(f: Fighter, name: String) -> void:
	var base := base_of(name)
	if base != name:
		f.vida["base"] = base
		f.vida["mod"] = name
	if book().apelidos.has(base):
		f.vida["apelido0"] = f.nickname
		f.nickname = String(book().apelidos[base])


static func seal(w: GameWorld, teams: Dictionary) -> void:
	if not active():
		return
	var painted := {}
	for t: Team in w.teams.values():
		var tint: Dictionary = book().cores.get(gym_base(t.name), {})
		if tint.is_empty() or t.is_user:
			continue
		var from := [t.color1.to_html(false), t.color2.to_html(false)]
		t.color1 = Color(String(tint.get("cor1", from[0])))
		t.color2 = Color(String(tint.get("cor2", from[1])))
		painted[str(t.id)] = from + [t.color1.to_html(false), t.color2.to_html(false)]
	var written := {}
	for t: Team in w.teams.values():
		var base := gym_base(t.name)
		if t.is_user or not (book().siglas.has(base) or book().cidades.has(base)):
			continue
		written[str(t.id)] = [t.short, book().siglas.get(base), t.city, book().cidades.get(base)]
		t.short = book().siglas.get(base, t.short)
		t.city = book().cidades.get(base, t.city)
	if not (book().modelos.is_empty() and book().oficina.is_empty() and book().fichas.is_empty()):
		for f: Fighter in w.fighters.values():
			if f.vida.has("espelho"):
				var base := String(f.vida.get("base", f.display_name().strip_edges()))
				# As medidas e os atributos só entram aqui: numa carreira em andamento eles já são do atleta.
				_profile(w, f, book().fichas.get(base, {}))
				model(f, base)
				habits(f, base)
	w.lore["mods"] = {"sig": signature(), "equipes": teams, "cores": painted, "placas": written}


static func _profile(w: GameWorld, f: Fighter, row: Dictionary) -> void:
	if row.is_empty():
		return
	var touched := f.vida.has("editado")
	# Os números do jogo ficam guardados: o editor do atleta sabe voltar a eles.
	var first: Dictionary = f.vida.get_or_add("ficha0", {})
	var was: Dictionary = WorldIndex.CareerEdit.athlete_values(w, f)
	for k: String in row:
		var field := "birth_year" if k == "age" else k
		if not first.has(field) and (k == "age" or was.has(k)):
			first[field] = f.birth_year if k == "age" else was[k]
	WorldIndex.apply_to(w, f, {"edit": row})
	VisualIdentity.sync(f)
	if not touched:
		f.vida.erase("editado")


# --- Aparência ----------------------------------------------------------------------------------

## O visual do pacote (rosto, cabelo, corpo, tatuagens, roupa) no atleta, com o de antes guardado.
## Quem o jogador redesenhou depois fica como ele deixou.
static func model(f: Fighter, base: String) -> void:
	var was: Dictionary = f.vida.get("mod_look", {})
	if not was.is_empty():
		if _look_mark(f.look) != String(was.get("marca", "")):
			return
		f.look = (was.look as Dictionary).duplicate(true)
		f.look0 = (was.look0 as Dictionary).duplicate(true)
		f.vida.erase("mod_look")
	var preset: Dictionary = book().modelos.get(base, {})
	var parts: Dictionary = book().oficina.get(base, {})
	var own := not preset.is_empty() and String(preset.sexo) == f.sex
	if not (own or LOOKS.any(func(k: String) -> bool: return parts.has(k))) or int(f.look.get("ed", 0)) == 1 or not ShortsDesign.of(f.look).is_empty():
		return
	var plain := {"look": f.look.duplicate(true), "look0": f.look0.duplicate(true)}
	if own:
		RosterLook.apply({"visual": preset.visual}, f)
	for kind: String in LOOKS:
		if parts.has(kind):
			Workshop.put_on(kind, f, parts[kind])
	# Sem isto o editor da carreira trataria o visual do pacote como edição do jogador.
	f.look.erase("gente")
	plain["marca"] = _look_mark(f.look)
	f.vida["mod_look"] = plain


## As criações que moram no visual.
const LOOKS := ["rosto", "corpo", "tinta", "calcao"]


## O save arredonda e troca inteiros por decimais: a marca compara o visual já nessa forma. O que o
## próprio jogo põe no visual depois (idade da tinta, corpo, elenco de rostos) não é edição.
static func _look_mark(look: Dictionary) -> String:
	look = look.duplicate()
	for key: String in ["ink_age", "body_h", "body_kg", "gente", "studio_cast"]:
		look.erase(key)
	return JSON.stringify(JSON.parse_string(JSON.stringify(Fighter._round_map(look, 0.001))), "", true).md5_text()


## Os golpes, a guarda e a entrada que o pacote dá ao atleta. O que o jogador escreveu na ficha fica.
static func habits(f: Fighter, base: String) -> void:
	var was: Variant = f.vida.get("mod_jeito")
	if was is String:
		if _card_mark(f) != was:
			return
		Workshop.set_card(f, {})
		f.vida.erase("mod_jeito")
	var preset: Dictionary = book().modelos.get(base, {})
	var parts: Dictionary = (preset.get("oficina", {}) as Dictionary).merged(book().oficina.get(base, {}), true)
	if not Workshop.CARD.any(func(k: String) -> bool: return parts.has(k)) or not Workshop.card_of(f).is_empty():
		return
	Workshop.set_card(f, parts)
	f.vida["mod_jeito"] = _card_mark(f)


static func _card_mark(f: Fighter) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Workshop.card_of(f))), "", true).md5_text()


static func _model_row(row: Dictionary, base: String) -> void:
	var vida: Dictionary = row.vida
	if not (book().modelos.has(base) or book().oficina.has(base) or vida.has("mod_look") or vida.has("mod_jeito")):
		return
	var f := Fighter.from_dict(row.duplicate(true))
	model(f, base)
	habits(f, base)
	var after := f.to_dict()
	for key: String in ["look", "lk0"]:
		if after.has(key):
			row[key] = after[key]
		else:
			row.erase(key)
	row["vida"] = after.vida


## Troca nomes completos em qualquer texto do save (notícias, súmulas, recordes, lutas marcadas).
static func _retext(d: Dictionary, table: Dictionary) -> void:
	var heads := {}
	for name: String in table:
		var list: Array = heads.get_or_add(name.get_slice(" ", 0), [])
		list.append(name)
	for list: Array in heads.values():
		list.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	_walk(d, table, heads, RegEx.create_from_string("[\\p{L}\\p{N}]+(?:['’.-][\\p{L}\\p{N}]+)*"), {})


static func _walk(v: Variant, table: Dictionary, heads: Dictionary, words: RegEx, seen: Dictionary) -> void:
	for key: Variant in (v if v is Dictionary else range((v as Array).size())):
		var item: Variant = v[key]
		if item is Dictionary or item is Array:
			_walk(item, table, heads, words, seen)
		elif item is String and (item as String).length() > 3:
			if not seen.has(item):
				seen[item] = table[item] if table.has(item) else _swap(item, table, heads, words)
			if not is_same(seen[item], item):
				v[key] = seen[item]


static func _swap(text: String, table: Dictionary, heads: Dictionary, words: RegEx) -> String:
	var out := ""
	var at := 0
	for hit: RegExMatch in words.search_all(text):
		if hit.get_start() < at or not heads.has(hit.get_string()):
			continue
		for name: String in heads[hit.get_string()]:
			var end := hit.get_start() + name.length()
			if text.substr(hit.get_start(), name.length()) == name and (end >= text.length() or not _letter(text[end])):
				out += text.substr(at, hit.get_start() - at) + String(table[name])
				at = end
				break
	return text if at == 0 else out + text.substr(at)


static func _letter(c: String) -> bool:
	return c.to_upper() != c.to_lower() or c.is_valid_int()


# --- Pacote ------------------------------------------------------------------------------------

static func _photo_file(path: String) -> String:
	return "_local_" + path.md5_text() + ".png"


static func _logo_file(path: String) -> String:
	return "logo_" + path.md5_text() + ".png"


static func _text(v: Variant, limit := 84) -> String:
	if not v is String:
		return ""
	var s: String = (v as String).strip_edges()
	return s if s.length() <= limit and Collections.Preset.Edit._text_ok(s) else ""


static func _inside(v: Variant) -> bool:
	return v is String and v != "" and v.length() < 160 and not (".." in v or ":" in v or "\\" in v or v.begins_with("/"))


## Lê o manifesto e joga fora tudo o que não conhece. Vazio quando não dá para usar.
static func _manifest(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_MANIFEST:
		return {}
	var raw: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not raw is Dictionary or raw.get("formato") != FORMAT or not Collections._id_ok(raw.get("id")) or not Collections._revision(raw.get("revisao")):
		return {}
	var out := {"formato": FORMAT, "id": raw.id, "revisao": int(raw.revisao), "nome": _text(raw.get("nome")), "autor": _text(raw.get("autor")),
		"edicao": maxi(0, int(raw.get("edicao", 0))) if typeof(raw.get("edicao", 0)) in [TYPE_INT, TYPE_FLOAT] else 0,
		"licenca": _text(raw.get("licenca")), "resumo": _text(raw.get("resumo", ""), 200), "atletas": {}, "academias": {}, "ligas": {},
		"criacoes": _creations(raw.get("criacoes"))}
	if out.nome == "" or out.autor == "":
		return {}
	if _inside(raw.get("capa")):
		out["capa"] = raw.capa
	for part: String in ["atletas", "academias", "ligas"]:
		if not raw.get(part, {}) is Dictionary:
			return {}
	for part: String in ["atletas", "academias", "ligas"]:
		for key: Variant in raw.get(part, {}):
			var row := clean(part, raw[part][key])
			if _text(key) != "" and not row.is_empty():
				out[part][key] = row
	return out


## As criações da Oficina que vêm no pacote: {tipo: {id: {nome, dados}}}.
static func _creations(raw: Variant) -> Dictionary:
	var out := {}
	var n := 0
	if not raw is Dictionary:
		return out
	for kind: String in Workshop.KINDS:
		if not raw.get(kind) is Dictionary:
			continue
		for id: Variant in raw[kind]:
			var row: Variant = raw[kind][id]
			if n >= MAX_CREATIONS or not Collections._id_ok(id) or not row is Dictionary or not row.get("dados") is Dictionary:
				continue
			var title := _text(row.get("nome"), 40)
			if title != "":
				(out.get_or_add(kind, {}) as Dictionary)[id] = {"nome": title, "dados": Workshop.clean(kind, row.dados)}
				n += 1
	return out


## Os resumos das imagens que as criações do pacote usam.
static func images_of(p: Dictionary) -> Array:
	var out := []
	for kind: String in (p.get("criacoes", {}) as Dictionary):
		for row: Dictionary in p.criacoes[kind].values():
			out.append_array(Workshop.images_in(kind, row.dados))
	for row: Dictionary in p.atletas.values():
		if (row.get("oficina", {}) as Dictionary).has("calcao"):
			out.append_array(Workshop.images_in("calcao", row.oficina.calcao))
		if row.has("modelo") and (row.modelo.visual as Dictionary).has("calcao"):
			out.append_array(Workshop.images_in("calcao", row.modelo.visual.calcao))
	for row: Dictionary in p.ligas.values():
		if row.has("ficha"):
			out.append_array(Workshop.images_in("competicao", row.ficha))
	for part: String in ["academias", "ligas"]:
		for row: Dictionary in p[part].values():
			if row.has("desenho"):
				out.append_array(Workshop.images_in("logo", row.desenho))
	return out


static func _picture_file(image: String) -> String:
	return "img_" + image + ".webp"


const TEXTS := {"atletas": {"nome": 48, "apelido": 48}, "academias": {"nome": 60, "sigla": 4, "cidade": 50},
	"ligas": {"nome": 60, "sigla": 12, "lema": 60, "canal": 40}}
const IMAGES := {"atletas": "foto", "academias": "logo", "ligas": "logo"}
const COLORS := {"atletas": [], "academias": ["cor1", "cor2"], "ligas": ["cor", "painel"]}


## Uma linha do manifesto só com os campos conhecidos e dentro das regras. Texto solto é o nome.
static func clean(part: String, v: Variant) -> Dictionary:
	var src: Dictionary = {"nome": v} if v is String else (v if v is Dictionary else {})
	var row := {}
	for key: String in TEXTS[part]:
		var s := _text(src.get(key), int(TEXTS[part][key]))
		if s != "":
			row[key] = s
	var image: String = IMAGES[part]
	if _inside(src.get(image)):
		row[image] = src[image]
		# O escudo feito na Oficina leva o desenho, para abrir de novo no editor.
		var art := LogoDesign.clean(src.get("desenho")) if part != "atletas" and src.get("desenho") is Dictionary else {}
		if not art.is_empty():
			row["desenho"] = art
	for key: String in COLORS[part]:
		if src.get(key) is String and Color.html_is_valid(src[key]):
			row[key] = "#" + Color(String(src[key])).to_html(false)
	if part == "atletas" and src.get("sem_apelido") is bool and src.sem_apelido and not row.has("apelido"):
		row["sem_apelido"] = true
	if part == "atletas" and src.get("modelo") is Dictionary:
		var preset := Collections.Preset.decode(JSON.stringify(src.modelo))
		if not preset.is_empty():
			row["modelo"] = preset
	if part == "atletas":
		var worn := Workshop.clean_parts(src.get("oficina"))
		if not worn.is_empty():
			row["oficina"] = worn
		var sheet := clean_profile(src.get("ficha"))
		if not sheet.is_empty():
			row["ficha"] = sheet
	if part == "ligas" and src.get("ficha") is Dictionary:
		var style := Workshop.clean("competicao", src.ficha)
		if not style.is_empty():
			row["ficha"] = style
	return row


## Medidas, estilo, país e atributos que o pacote dá ao atleta. O nome e o apelido têm campo próprio.
static func clean_profile(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for key: Variant in raw:
			if key is String and not key in ["first", "last", "nickname"] and WorldIndex.editable(key) and WorldIndex._scalar(raw[key]):
				var v: Variant = Collections.Preset.Edit._parse(key, raw[key], null)
				if v != null:
					out[key] = v
	return out


## Tamanhos declarados no índice do zip, para não abrir um arquivo que cresce sem limite.
static func _zip_ok(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 22 or f.get_length() > MAX_FILE:
		return false
	var tail := mini(int(f.get_length()), 65557)
	f.seek(f.get_length() - tail)
	var b := f.get_buffer(tail)
	var at := tail - 22
	while at >= 0 and b.decode_u32(at) != 0x06054b50:
		at -= 1
	if at < 0:
		return false
	var count := b.decode_u16(at + 10)
	var length := b.decode_u32(at + 12)
	if count == 0 or count > MAX_ENTRIES or length > 4 * 1024 * 1024 or b.decode_u32(at + 16) + length > f.get_length():
		return false
	f.seek(b.decode_u32(at + 16))
	b = f.get_buffer(length)
	at = 0
	var total := 0
	for i in count:
		if at + 46 > b.size() or b.decode_u32(at) != 0x02014b50:
			return false
		var open := b.decode_u32(at + 24)
		total += open
		if open > MAX_MANIFEST or total > MAX_OPEN:
			return false
		at += 46 + b.decode_u16(at + 28) + b.decode_u16(at + 30) + b.decode_u16(at + 32)
	return true


static func _image(bytes: PackedByteArray, side: int) -> Image:
	if bytes.is_empty() or bytes.size() > MAX_IMAGE:
		return null
	var img := RealPhotos.image_from_buffer(bytes)
	if img == null or img.get_width() > 4096 or img.get_height() > 4096:
		return null
	var big := maxi(img.get_width(), img.get_height())
	if big > side:
		img.resize(maxi(1, img.get_width() * side / big), maxi(1, img.get_height() * side / big), Image.INTERPOLATE_LANCZOS)
	return img


const NOT_PACK := "O arquivo não é um pacote do CagePulse ou veio incompleto."
const NO_ROOM := "Não foi possível gravar. Confira o espaço livre."


## O que o último pacote instalado sem manifesto não encontrou no jogo, para mostrar ao jogador.
static var leftovers: Array = []
## O id do último pacote instalado.
static var last := ""


## Tem o manifesto de um pacote nosso? Serve para achar o arquivo certo entre outros.
static func is_pack(path: String) -> bool:
	if not _zip_ok(path):
		return false
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return false
	var found := false
	for file: String in zip.get_files():
		if file.get_file() == MANIFEST and not file.begins_with("__MACOSX"):
			found = not _manifest(zip.read_file(file)).is_empty()
			if found:
				break
	zip.close()
	return found


## Abre o arquivo e lê o que ele traz: {erro, zip, raiz, dados, sobras}. Com `erro` vazio, o zip fica aberto.
static func _look_inside(path: String, title := "") -> Dictionary:
	if not _zip_ok(path):
		return {"erro": NOT_PACK}
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return {"erro": NOT_PACK}
	var root := ""
	for file: String in zip.get_files():
		if file.get_file() == MANIFEST and not file.begins_with("__MACOSX") and (root == "" or file.length() < root.length()):
			root = file
	var m := {}
	var lost := []
	if root != "":
		m = _manifest(zip.read_file(root))
		root = root.trim_suffix(MANIFEST)
	else:
		var found: Dictionary = ModTable.loose(zip, title if title != "" else path.get_file())
		if not found.is_empty():
			m = _manifest(JSON.stringify(found.manifesto).to_utf8_buffer())
			lost = found.sobras
	if m.is_empty():
		zip.close()
		return {"erro": "O pacote não traz um manifesto válido."}
	return {"erro": "", "zip": zip, "raiz": root, "dados": m, "sobras": lost}


## O que o jogador vê antes de instalar: {erro, raiz, dados, capa, sobras, tamanho}.
static func peek(path: String, title := "") -> Dictionary:
	var seen := _look_inside(path, title)
	if seen.erro != "":
		return seen
	var zip: ZIPReader = seen.zip
	var m: Dictionary = seen.dados
	var front: Image = null
	if m.has("capa") and zip.file_exists(seen.raiz + String(m.capa)):
		front = _image(zip.read_file(seen.raiz + String(m.capa)), 960)
	zip.close()
	return {"erro": "", "raiz": seen.raiz, "dados": m, "capa": front, "sobras": seen.sobras, "tamanho": FileAccess.open(path, FileAccess.READ).get_length()}


## Instala um .cagemod ou um .zip comum. O manifesto pode estar dentro de uma pasta, e um zip sem
## manifesto vale se trouxer planilhas ou imagens com o nome dos atletas (`ModTable.loose`).
## Devolve o motivo quando não dá, ou "" quando deu certo. O pacote antigo só sai depois que o novo
## está inteiro na pasta. `origin` é o endereço de onde veio, para procurar atualização depois. `stamp`
## troca a identidade do pacote (`id`, `edicao`), que é como o mod.io guarda de qual mod e arquivo ele saiu, e
## diz as partes que o jogador não quis (`fora`).
static func install(path: String, origin := "", title := "", stamp := {}) -> String:
	leftovers = []
	if path.begins_with("content://"):
		# O seletor do Android devolve um endereço, não um arquivo: a leitura do zip pede uma cópia.
		var src := FileAccess.open(path, FileAccess.READ)
		if src == null or src.get_length() > MAX_FILE:
			return NOT_PACK
		DirAccess.make_dir_recursive_absolute(ROOT)
		var copy := ROOT + "abrindo.part"
		var f := FileAccess.open(copy, FileAccess.WRITE)
		if f == null or not f.store_buffer(src.get_buffer(src.get_length())):
			return NO_ROOM
		f.close()
		var fail := install(copy, origin, path.uri_decode().get_file(), stamp)
		DirAccess.remove_absolute(copy)
		return fail
	var seen := _look_inside(path, title)
	if seen.erro != "":
		return seen.erro
	var zip: ZIPReader = seen.zip
	var root: String = seen.raiz
	var m: Dictionary = seen.dados
	leftovers = seen.sobras
	for key: String in ["id", "edicao"]:
		if stamp.has(key):
			m[key] = stamp[key]
	var state := _state()
	if m.id in state.meus:
		zip.close()
		return "Este pacote já está em Criar, onde você edita."
	if m.id not in state.ordem and state.ordem.size() >= MAX_PACKS:
		zip.close()
		return "Remova um pacote antes de instalar outro."
	var fresh := ROOT + String(m.id) + ".novo"
	_clear(fresh)
	var ok := DirAccess.make_dir_recursive_absolute(fresh) == OK
	for part: String in IMAGES:
		var key: String = IMAGES[part]
		for row: Dictionary in m[part].values():
			if not ok or not row.has(key):
				continue
			var img := _image(zip.read_file(root + row[key]), 640) if zip.file_exists(root + row[key]) else null
			if img == null:
				row.erase(key)
			else:
				ok = img.save_png(fresh + "/" + _file_of(part, row[key])) == OK
	for image: String in images_of(m):
		var inner := root + "imagens/" + image + ".webp"
		var bytes := zip.read_file(inner) if ok and zip.file_exists(inner) else PackedByteArray()
		if bytes.size() <= WorkshopImages.MAX_BYTES and _image(bytes, WorkshopImages.SIDE) != null:
			ok = WorkshopImages.store(fresh + "/" + _picture_file(image), bytes)
	if m.has("capa"):
		var front := _image(zip.read_file(root + String(m.capa)), 1280) if ok and zip.file_exists(root + String(m.capa)) else null
		if front == null:
			m.erase("capa")
		else:
			ok = front.save_png(fresh + "/" + COVER) == OK
	zip.close()
	if ok:
		ok = _write_manifest(fresh, m)
	if ok:
		_clear(ROOT + String(m.id))
		ok = DirAccess.rename_absolute(fresh, ROOT + String(m.id)) == OK
	if not ok:
		_clear(fresh)
		return NO_ROOM
	if m.id not in state.ordem:
		# Entra por cima dos outros, mas embaixo do que o próprio jogador montou.
		var at: int = state.ordem.size()
		while at > 0 and state.ordem[at - 1] in state.meus:
			at -= 1
		state.ordem.insert(at, m.id)
	state.inativos.erase(m.id)
	if origin != "":
		state.origens[m.id] = origin
	if stamp.has("fora"):
		state.fora[m.id] = stamp.fora
	_save_state(state)
	refresh()
	last = m.id
	return ""


static func _file_of(part: String, path: String) -> String:
	return _photo_file(path) if part == "atletas" else _logo_file(path)


static func _write_manifest(folder: String, m: Dictionary) -> bool:
	var plain := m.duplicate()
	for key: String in ["ativo", "meu", "origem", "fora"]:
		plain.erase(key)
	var f := FileAccess.open(folder + "/" + MANIFEST + ".part", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(plain)):
		return false
	f.close()
	return DirAccess.rename_absolute(folder + "/" + MANIFEST + ".part", folder + "/" + MANIFEST) == OK


# --- Download ----------------------------------------------------------------------------------

## Aceita também o link da página de compartilhamento do GitHub, do Google Drive e do Dropbox.
static func direct(link: String) -> String:
	var url := link.strip_edges()
	if url != "" and not "://" in url:
		url = "https://" + url
	if url.begins_with("https://github.com/") and "/blob/" in url:
		return url.replace("https://github.com/", "https://raw.githubusercontent.com/").replace("/blob/", "/")
	if url.begins_with("https://drive.google.com/file/d/"):
		return "https://drive.google.com/uc?export=download&id=" + url.get_slice("/file/d/", 1).get_slice("/", 0).get_slice("?", 0)
	if url.begins_with("https://www.dropbox.com/"):
		return url.replace("dl=0", "dl=1") if "dl=0" in url else url + ("&dl=1" if "?" in url else "?dl=1")
	return url


static func _allowed(url: String) -> bool:
	return url.length() < 600 and (url.begins_with("https://") or url.begins_with("http://127.0.0.1:"))


static func cancel() -> void:
	_stop = true


## Baixa e instala o que o endereço oferece. `only` limita aos ids da lista (vazia = tudo).
## Devolve "" ou o motivo da falha.
static func download(tree: SceneTree, link := OFFICIAL, only: Array = []) -> String:
	if busy:
		return "Já existe um download em andamento."
	_begin()
	error = await _download(tree, direct(link), only)
	busy = false
	return error


static func _begin() -> void:
	busy = true
	_stop = false
	got = 0
	size = 0
	label = ""


## Lê a lista de um catálogo sem instalar nada. O resultado fica em `catalogs`.
static func browse(tree: SceneTree, link := OFFICIAL) -> String:
	if busy:
		return "Já existe um download em andamento."
	_begin()
	error = await _browse(tree, direct(link))
	busy = false
	return error


static func _browse(tree: SceneTree, url: String) -> String:
	if not _allowed(url):
		return "Use um link que comece com https://."
	var first := await _fetch(tree, url, MAX_MANIFEST)
	if first[1] != "":
		return first[1]
	var rows := _catalog(FileAccess.get_file_as_bytes(first[0]), url)
	DirAccess.remove_absolute(first[0])
	if rows.is_empty():
		return "O link não traz nenhum pacote do CagePulse."
	catalogs[url] = rows
	return ""


## Procura versão nova de tudo o que veio da internet. Só mexe no que já está instalado.
static func update_all(tree: SceneTree) -> String:
	var by_link := {}
	for p: Dictionary in library():
		if p.origem != "" and not p.meu:
			(by_link.get_or_add(p.origem, []) as Array).append(p.id)
	for url: String in by_link:
		var fail := await download(tree, url, by_link[url])
		if fail != "":
			return fail
	return ""


static func installed(id: String) -> Dictionary:
	for p: Dictionary in library():
		if p.id == id:
			return p
	return {}


static func _download(tree: SceneTree, url: String, only: Array) -> String:
	if not _allowed(url):
		return "Use um link que comece com https://."
	if ModioHub.is_page(url):
		return await ModioHub.by_link(tree, url)
	var first := await _fetch(tree, url, MAX_FILE)
	if first[1] != "":
		return first[1]
	var path: String = first[0]
	var head := FileAccess.open(path, FileAccess.READ).get_buffer(1)
	if head.is_empty() or head[0] != 0x7B:
		var fail := install(path, url, url.get_slice("?", 0).get_file().uri_decode())
		DirAccess.remove_absolute(path)
		return fail if fail == "" or head.is_empty() or head[0] != 0x3C else "O link abre uma página, não um pacote. Peça o link direto do arquivo."
	var rows := _catalog(FileAccess.get_file_as_bytes(path), url)
	DirAccess.remove_absolute(path)
	if rows.is_empty():
		return "O link não traz nenhum pacote do CagePulse."
	catalogs[url] = rows
	size = 0
	got = 0
	if not only.is_empty():
		rows = rows.filter(func(row: Dictionary) -> bool: return row.id in only)
	for row: Dictionary in rows:
		size += int(row.tamanho)
	var before := 0
	for row: Dictionary in rows:
		label = row.nome
		var have := installed(row.id)
		if have.is_empty() or (int(have.revisao) < int(row.revisao) and not have.meu):
			var file := await _fetch(tree, row.arquivo, int(row.tamanho), row.sha256, before)
			if file[1] != "":
				return file[1]
			var fail := install(file[0], url)
			DirAccess.remove_absolute(file[0])
			if fail != "":
				return fail
		elif not have.ativo and only.is_empty():
			enable(row.id, true)
		before += int(row.tamanho)
		got = before
	return ""


static func _catalog(bytes: PackedByteArray, url: String) -> Array:
	var raw: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	var out := []
	if not raw is Dictionary or raw.get("formato") != CATALOG_FORMAT or not raw.get("pacotes") is Array:
		return out
	for row: Variant in raw.pacotes:
		if not row is Dictionary or not Collections._id_ok(row.get("id")) or not Collections._revision(row.get("revisao")) or out.size() >= MAX_PACKS:
			continue
		var file := String(row.get("arquivo", ""))
		if not "://" in file and _inside(file):
			file = url.get_slice("?", 0).get_base_dir() + "/" + file
		var sha := String(row.get("sha256", "")).to_lower()
		var bytes_in := int(row.get("tamanho", 0))
		if _allowed(file) and sha.length() == 64 and sha.is_valid_hex_number() and bytes_in > 0 and bytes_in <= MAX_FILE:
			out.append({"id": row.id, "nome": _text(row.get("nome")), "revisao": int(row.revisao), "arquivo": file, "sha256": sha, "tamanho": bytes_in,
				"autor": _text(row.get("autor")), "resumo": _text(row.get("resumo"), 200)})
	return out


## Quem baixa, já na árvore. Quem pede solta com queue_free.
static func client(tree: SceneTree, url: String, limit: int) -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	http.max_redirects = 6
	http.use_threads = true
	http.body_size_limit = limit
	var proxy := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/")
	if url.begins_with("https://") and proxy.count(":") == 1 and proxy.get_slice(":", 1).is_valid_int() and not "@" in proxy:
		http.set_https_proxy(proxy.get_slice(":", 0), int(proxy.get_slice(":", 1)))
	tree.root.add_child(http)
	return http


## Baixa em partes de 1 MB e guarda o que já veio: se a conexão cair, a próxima tentativa continua dali.
## `key` é o nome do que está vindo quando o endereço muda a cada vez (link assinado).
static func _fetch(tree: SceneTree, url: String, limit: int, sha := "", before := 0, key := "") -> Array:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var path := ROOT + "baixando_" + (key if key != "" else url + sha).md5_text() + ".part"
	var http := client(tree, url, limit + 4096)
	var fail := ""
	var tries := 0
	while fail == "":
		if _stop:
			fail = "Download interrompido. O que já veio fica guardado."
			break
		var have := 0
		if FileAccess.file_exists(path):
			have = FileAccess.open(path, FileAccess.READ).get_length()
		got = before + have
		if sha != "" and have >= limit:
			break
		var reply: Array = []
		if http.request(url, ["Range: bytes=%d-%d" % [have, have + CHUNK - 1], "User-Agent: CagePulse", "Accept-Encoding: identity"]) == OK:
			reply = await http.request_completed
		var code := int(reply[1]) if not reply.is_empty() and int(reply[0]) == HTTPRequest.RESULT_SUCCESS else 0
		if code == 416 and have > 0:
			break
		if code == 404 or code == 403 or code == 410:
			fail = "O pacote não está neste endereço."
			break
		if code != 200 and code != 206:
			tries += 1
			if tries > 2:
				fail = "A conexão caiu. Toque de novo para continuar de onde parou."
			else:
				await tree.create_timer(0.6 * tries).timeout
			continue
		tries = 0
		var body: PackedByteArray = reply[3]
		var f := FileAccess.open(path, FileAccess.READ_WRITE if code == 206 and have > 0 else FileAccess.WRITE)
		if f == null or have + body.size() > limit + 4096:
			fail = NO_ROOM if f == null else "O pacote é grande demais."
			break
		if code == 206:
			f.seek_end()
		var stored := f.store_buffer(body)
		f.close()
		if not stored:
			fail = NO_ROOM
			break
		got = before + (have if code == 206 else 0) + body.size()
		var total := -1
		for line: String in reply[2]:
			if line.to_lower().begins_with("content-range:") and "/" in line:
				total = int(line.get_slice("/", 1))
		if sha == "" and total > 0:
			size = total
		if code == 200 or body.is_empty() or (total > 0 and have + body.size() >= total) or (total < 0 and body.size() < CHUNK):
			break
	http.queue_free()
	if fail == "" and not FileAccess.file_exists(path):
		fail = "A conexão caiu. Toque de novo para continuar de onde parou."
	if fail == "" and sha != "" and FileAccess.get_sha256(path) != sha:
		DirAccess.remove_absolute(path)
		fail = "O pacote chegou com defeito. Toque de novo para baixar outra vez."
	return [path, fail]
