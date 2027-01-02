class_name AthleteEdit
extends RefCounted
## A edição rápida de um atleta: nome, apelido, foto, números e visual, cada mudança gravada na hora.
##
## No mundo fictício a mudança vale já nesta carreira e entra em "Meu pacote", que a leva às outras carreiras e às
## próximas (`AppSettings.edit_everywhere`). No Mundo real, e para quem nasceu dentro da carreira, ela fica só na
## carreira aberta. No Editor do menu (`row`) vale nas próximas. O corpo, o rosto, o calção e o jeito de lutar seguem
## o nome de origem (`Fighter.root_name`): trocar o nome não troca nada disso.

const CareerEdit := preload("res://scripts/systems/career_edit.gd")
const Index := preload("res://scripts/systems/world_editor_index.gd")
const QuickRoster := preload("res://scripts/systems/exhibition_roster.gd")
## Quantas mudanças o Desfazer guarda.
const STEPS := 30
const FIELDS := ["first", "last", "nickname", "nation", "city", "birth_year", "birth_month", "height_cm", "reach_cm", "natural_kg",
	"base", "base2", "southpaw", "potential", "popularity", "morale", "condition"]
const FULL := "Remova um pacote antes de criar outro."
const NAME_MAX := 48
const NICK_MAX := 36

var world: GameWorld
var fighter: Fighter
## A linha do atleta no Editor do menu; "" dentro de uma carreira.
var row := ""
## As mudanças que dá para desfazer, da mais antiga para a mais nova. A tela usa a mesma lista para todos por quem passa.
var trail: Array = []
## Números já trocados no atleta que ainda não foram para o pacote (a régua anda muitas vezes por segundo).
var _waiting := {}
var _tag := ""
var _tag_ms := 0


static func of(w: GameWorld, f: Fighter, line := "", steps: Array = []) -> AthleteEdit:
	var e := AthleteEdit.new()
	e.world = w
	e.fighter = f
	e.row = line
	e.trail = steps
	return e


# --- Quem ele é --------------------------------------------------------------------------------

## O nome dele no elenco do jogo, que é a chave no pacote. "" no Mundo real e para quem nasceu na carreira.
func key() -> String:
	if not MirrorWorld.is_mirror(world) or not fighter.vida.has("espelho"):
		return ""
	var root := " ".join(fighter.root_name()).strip_edges()
	var name := ModTable.find("atletas", root)
	return name if name != "" else ModTable.find("atletas", ModPacks.base_of(root))


## Este atleta existe em todas as carreiras do mundo fictício?
func travels() -> bool:
	return key() != ""


func everywhere() -> bool:
	return (row != "" or AppSettings.edit_everywhere) and travels()


## O nome que aparece agora.
func shown() -> String:
	return fighter.display_name().strip_edges()


## O nome que ele tem sem nada escrito pelo jogador.
func plain() -> String:
	var root := fighter.root_name()
	return ((root[1] + " " + root[0]) if fighter.family_first else (root[0] + " " + root[1])).strip_edges()


func plain_nick() -> String:
	if fighter.vida.has("apelido0"):
		return String(fighter.vida.apelido0)
	var was := String(fighter.vida.get("nome0", ""))
	return was.get_slice("|", 2) if was.count("|") > 1 else fighter.nickname


## Há alguma coisa escrita pelo jogador neste atleta?
func touched() -> bool:
	return shown() != plain() or fighter.nickname != plain_nick() or fighter.vida.has("ficha0") or fighter.vida.has("portrait_key") \
		or fighter.look.has("ed") or not Workshop.card_of(fighter).is_empty() or not (_line().get("linha", {}) as Dictionary).is_empty()


## Os atletas da mesma lista, do mais bem colocado ao último: a equipe do jogador, ou a categoria dele na mesma
## organização.
static func peers(w: GameWorld, f: Fighter) -> Array[int]:
	var out: Array[int] = []
	var mine := w.is_user_fighter(f)
	var org := "" if mine else RealOrgs.roster_code(w, f)
	var list := []
	for o: Fighter in w.fighters.values():
		if o == f or (not o.retired and (w.is_user_fighter(o) if mine else (o.division == f.division and not f.retired and RealOrgs.roster_code(w, o) == org))):
			var at := w.rank_of(o)
			list.append([at if at >= 0 else 999, -o.rating, o.id])
	list.sort()
	for it: Array in list:
		out.append(int(it[2]))
	return out


## Fotos com o nome do atleta no nome do arquivo: {arquivo: atleta}. Vale o nome de agora e o do jogo.
static func by_file(w: GameWorld, files: PackedStringArray) -> Dictionary:
	var names := {}
	for f: Fighter in w.fighters.values():
		for name: String in [" ".join(f.root_name()), f.display_name()]:
			var k := RealPhotos.slug(name, "")
			if k != "" and (not names.has(k) or (names[k] as Fighter).retired):
				names[k] = f
	var out := {}
	for file in files:
		# "Nome Sobrenome (2).jpg" e "Nome_Sobrenome-1.png" também servem.
		var k := RealPhotos.slug(RegEx.create_from_string("[\\s_-]*\\(?\\d+\\)?$").sub(file.get_file().get_basename(), "").replace("_", " ").replace("-", " "), "")
		if names.has(k):
			out[file] = names[k]
	return out


# --- Nome e apelido ----------------------------------------------------------------------------

static func _tidy(text: String) -> String:
	return " ".join(text.replace("\t", " ").replace("|", " ").split(" ", false))


## Nome vazio volta ao do jogo. Devolve o motivo da recusa ou "".
func rename(name: String, nick: String) -> String:
	name = _tidy(name)
	nick = _tidy(nick)
	var before := shown()
	if name == "":
		name = plain()
	if name == before and nick == fighter.nickname:
		return ""
	var why := _refused(name, nick)
	if why != "":
		return why
	_keep("nome")
	if everywhere():
		why = _in_step(_rename_all.bind(name, nick))
		if why != "":
			trail.pop_back()
			return why
	else:
		_write_name(name, nick)
		if row != "" and Index.write_edits(row, {"first": fighter.first, "last": fighter.last, "nickname": fighter.nickname}) != OK:
			why = ModPacks.NO_ROOM
	spread(world, before, shown())
	_told()
	return why


func _refused(name: String, nick: String) -> String:
	if name.length() > NAME_MAX or nick.length() > NICK_MAX or not CareerEdit._text_ok(name) or not CareerEdit._text_ok(nick):
		return "Este texto é comprido demais ou tem um caractere que o jogo não aceita."
	var same := name.to_lower()
	if same != shown().to_lower():
		for o: Fighter in world.fighters.values():
			if o != fighter and o.display_name().strip_edges().to_lower() == same:
				return "Já existe um nome igual a este no jogo."
	return ""


func _write_name(name: String, nick: String) -> void:
	var one := name.get_slice(" ", 0)
	var rest := name.substr(one.length() + 1)
	if fighter.family_first and rest != "":
		var family := one
		one = rest
		rest = family
	var changes := {}
	for it: Array in [["first", one], ["last", rest], ["nickname", nick]]:
		if fighter.get(it[0]) != it[1]:
			changes[it[0]] = it[1]
	if not changes.is_empty():
		CareerEdit._apply_athlete(world, fighter, changes)


## O nome vai para o pacote, e a ficha recebe o que ela teria se a carreira abrisse agora.
func _rename_all(name: String, nick: String) -> String:
	var base := key()
	var own := plain_nick()
	var id := _pack("nomes")
	if id == "":
		return FULL
	var why := ModBuilder.edit(id, "atletas", base, {"nome": name, "apelido": nick if nick != own else "", "sem_apelido": nick == "" and own != ""})
	if why != "":
		return why
	_dress_name(base, own)
	return ""


func _dress_name(base: String, own: String) -> void:
	ModPacks.rebook()
	var next := ModPacks.person(base)
	var nicks: Dictionary = ModPacks.book().apelidos
	_write_name(next, String(nicks.get(base, own)))
	var vida := fighter.vida
	if next != base:
		vida["base"] = base
		vida["mod"] = next
	else:
		vida.erase("base")
		vida.erase("mod")
	if nicks.has(base):
		vida["apelido0"] = own
	else:
		vida.erase("apelido0")


# --- Foto --------------------------------------------------------------------------------------

func has_photo() -> bool:
	return RealPhotos.has_photo(fighter, world)


## A foto enquadrada pelo rosto, ou no quadro escolhido à mão. Devolve o motivo da recusa ou "".
func photo(img: Image, frame := Rect2i()) -> String:
	if img == null or img.is_empty():
		return "Arquivo de imagem inválido."
	_keep("foto")
	var worn := FaceDesign.touched(fighter)
	if worn:
		FaceDesign.put_on(fighter, {})
	fighter.look.erase("drawn_portrait")
	var why: String
	if everywhere():
		why = _in_step(_photo_all.bind(img, frame, worn))
	else:
		if not RealPhotos.eligible(fighter, world):
			# Um arquivo novo a cada troca: o anterior fica para o Desfazer.
			fighter.vida.erase("portrait_key")
		why = RealPhotos.save_portrait(world, fighter, img, frame)
	if why != "":
		_restore(trail.pop_back())
		return why
	_told()
	return ""


func _photo_all(img: Image, frame: Rect2i, worn: bool) -> String:
	var id := _pack("fotos")
	if id == "":
		return FULL
	var why := ModBuilder.set_portrait(id, key(), img, frame)
	if why != "":
		return why
	fighter.vida.erase("portrait_key")
	if worn:
		_look_all(id)
	ModPacks.rebook()
	return ""


## O retrato do jogo volta.
func drop_photo() -> void:
	_keep("foto")
	if everywhere():
		_in_step(func() -> String:
			var line := _line()
			if (line.get("linha", {}) as Dictionary).has("foto"):
				ModBuilder.set_image(line.id, "atletas", key(), null)
			ModPacks.rebook()
			return "")
		fighter.vida.erase("portrait_key")
	elif RealPhotos.eligible(fighter, world):
		RealPhotos.remove(fighter)
	else:
		fighter.vida.erase("portrait_key")
	_told()


# --- Números e escolhas da ficha ---------------------------------------------------------------

## `changes` usa os campos do editor da carreira. Devolve o motivo da recusa ou "".
func set_values(changes: Dictionary) -> String:
	var edit := CareerEdit.begin(world, "fighter", fighter.id)
	if edit.is_empty():
		return "Ficha indisponível."
	(edit.draft as Dictionary).merge(changes, true)
	var got := CareerEdit.preview(world, edit)
	if got.error != "" or got.changes.is_empty():
		return got.error
	_keep("ficha/" + ",".join(PackedStringArray(changes.keys())))
	_hold(got.changes, edit.original)
	CareerEdit._apply_athlete(world, fighter, got.changes)
	VisualIdentity.sync(fighter)
	_waiting.merge(got.changes, true)
	_told()
	return ""


## O valor de antes da primeira mudança, para "Voltar ao original".
func _hold(changes: Dictionary, was: Dictionary) -> void:
	var first: Dictionary = fighter.vida.get_or_add("ficha0", {})
	for k: String in changes:
		if k == "age":
			if not first.has("birth_year"):
				first["birth_year"] = fighter.birth_year
		elif not first.has(k) and Index.editable(k):
			first[k] = was[k]


## Leva ao pacote (ou às próximas carreiras) os números que só estão no atleta.
func flush() -> void:
	if _waiting.is_empty():
		return
	var sheet := _waiting
	_waiting = {}
	if sheet.has("age"):
		# A ficha do pacote entra no primeiro dia de uma carreira: a idade é a que ele tem nele.
		var opening := GameWorld.date_of(0)
		sheet["age"] = fighter.age(int(opening.year), int(opening.month))
	if everywhere():
		_in_step(func() -> String:
			var id := _pack("fichas")
			if id != "":
				var have: Dictionary = (ModBuilder.get_pack(id).atletas.get(key(), {}) as Dictionary).get("ficha", {})
				ModBuilder.set_piece(id, "atletas", key(), "ficha", have.merged(ModPacks.clean_profile(sheet), true))
			return "")
	elif row != "":
		Index.write_edits(row, sheet)


# --- Visual e jeito de lutar -------------------------------------------------------------------

## Como ele está agora, para `carry` achar depois o que um editor de fora mudou.
func snap() -> Dictionary:
	return _snap("")


## Outro editor (visual, calção, golpes, carreira, atributos) mexeu no atleta: o que mudou vale como se tivesse sido
## feito aqui, com Desfazer e com o pacote. Devolve o motivo quando o nome novo não pode, ou "".
func carry(was: Dictionary) -> String:
	flush()
	var name := shown()
	var nick := fighter.nickname
	var seen := ModPacks._look_mark(fighter.look) != ModPacks._look_mark(was.look) or _card_text(fighter.vida) != _card_text(was.vida)
	var sheet := {}
	var now := CareerEdit.athlete_values(world, fighter)
	for k: String in now:
		if Index.editable(k) and not k in ["first", "last", "nickname"] and was.ficha.has(k) and now[k] != was.ficha[k]:
			sheet[k] = now[k]
	var named: bool = name != String(was.nome) or nick != String(was.campos.nickname)
	if not (seen or named or not sheet.is_empty()):
		return ""
	trail.append(was)
	_trim()
	_tag = ""
	if not sheet.is_empty():
		_hold(sheet, was.ficha)
		_waiting.merge(sheet, true)
		flush()
	if seen and everywhere():
		_in_step(func() -> String:
			var id := _pack("visual")
			if id != "":
				_look_all(id)
				ModPacks.rebook()
			return "")
	elif seen and row != "":
		Index.write_edits(row, {}, {"look": fighter.look.duplicate(true), "look0": fighter.look0.duplicate(true), "oficina": Workshop.card_of(fighter)})
	var why := ""
	if named:
		# O nome volta ao de antes e entra pelo caminho daqui: pacote, notícias e recordes.
		for k: String in ["first", "last", "nickname"]:
			fighter.set(k, was.campos[k])
		why = rename(name, nick)
		if why == "" and trail.size() > 1:
			trail.pop_back()
	_told()
	return why


static func _card_text(vida: Dictionary) -> String:
	var out := []
	for kind: String in Workshop.CARD:
		out.append(vida.get(kind, {}))
	return JSON.stringify(out, "", true)


## O visual e o jeito de lutar de agora vão para o pacote, e nesta carreira ele passa a vestir o pacote, como nas
## outras. O visual de antes fica guardado ao lado, para quem tirar o pacote.
func _look_all(id: String) -> void:
	var vida := fighter.vida
	var plain_look: Dictionary = vida.get("mod_look", {})
	if plain_look.is_empty():
		var born := fighter.look0 if not fighter.look0.is_empty() else fighter.look
		plain_look = {"look": born.duplicate(true), "look0": {}}
		for k: String in ["o", "portrait_keys", "measurements", "ed"]:
			(plain_look.look as Dictionary).erase(k)
	if not ModBuilder.take_model(id, key(), world, fighter):
		return
	plain_look["marca"] = ModPacks._look_mark(fighter.look)
	vida["mod_look"] = plain_look
	if Workshop.card_of(fighter).is_empty():
		vida.erase("mod_jeito")
	else:
		vida["mod_jeito"] = ModPacks._card_mark(fighter)


# --- Em todas as carreiras ---------------------------------------------------------------------

## Ligou "Em todas as carreiras" num atleta já mexido: o que ele tem aqui vai para o pacote.
func share() -> String:
	if not everywhere():
		return ""
	flush()
	_keep("todas")
	return _in_step(_share_all)


func _share_all() -> String:
	var name := shown()
	var nick := fighter.nickname
	if name != plain() or nick != plain_nick():
		var why := _rename_all(name, nick)
		if why != "":
			return why
	var mine := String(fighter.vida.get("portrait_key", ""))
	if mine != "":
		var file := RealPhotos.DIR.path_join("_local_" + mine + ".png")
		var img := RealPhotos.gallery_image(file)
		var id := _pack("fotos")
		if img != null and id != "":
			var full := Rect2i(Vector2i.ZERO, img.get_size()) if RealPhotos.manual_crop(file) else Rect2i()
			if ModBuilder.set_portrait(id, key(), img, full) == "":
				fighter.vida.erase("portrait_key")
	if fighter.vida.has("ficha0"):
		var now := CareerEdit.athlete_values(world, fighter)
		for k: String in fighter.vida.ficha0:
			var field := "age" if k == "birth_year" else k
			if now.has(field):
				_waiting[field] = now[field]
	if fighter.look.has("ed") or not Workshop.card_of(fighter).is_empty():
		var id := _pack("visual")
		if id != "":
			_look_all(id)
	ModPacks.rebook()
	flush()
	return ""


## Tira tudo o que o jogador escreveu neste atleta: nome, apelido, foto, números, visual e jeito de lutar.
func reset() -> void:
	flush()
	_keep("original")
	var before := shown()
	var base := key()
	var own := plain_nick()
	var vida := fighter.vida
	if not (_line().get("linha", {}) as Dictionary).is_empty():
		_in_step(func() -> String:
			ModBuilder.clear(ModBuilder.working(), "atletas", base)
			ModPacks.rebook()
			return "")
	var first: Dictionary = vida.get("ficha0", {})
	vida.erase("ficha0")
	if first.has("birth_year"):
		fighter.birth_year = int(first.birth_year)
	var old := first.duplicate()
	old.erase("birth_year")
	CareerEdit._apply_athlete(world, fighter, old)
	var look: Dictionary = (vida.get("mod_look", {}) as Dictionary).get("look", fighter.look0)
	if not look.is_empty() and (fighter.look.has("ed") or vida.has("mod_look")):
		fighter.look = look.duplicate(true)
		for k: String in ["o", "portrait_keys", "measurements"]:
			fighter.look.erase(k)
		fighter.look0 = {}
	fighter.look.erase("drawn_portrait")
	Workshop.set_card(fighter, {})
	for k: String in ["mod_look", "mod_jeito", "portrait_key"]:
		vida.erase(k)
	VisualIdentity.sync(fighter)
	if base != "":
		_dress_name(base, own)
	else:
		_write_name(plain(), own)
		if row != "":
			Index.write_edits(row, {}, {}, true)
	if shown() == plain() and fighter.nickname == own:
		vida.erase("nome0")
	spread(world, before, shown())
	_told()


# --- Desfazer ----------------------------------------------------------------------------------

## Guarda como ele está. A mesma régua arrastada conta como uma mudança só.
func _keep(tag: String) -> void:
	var now := Time.get_ticks_msec()
	if tag.begins_with("ficha/") and tag == _tag and now - _tag_ms < 1200 and not trail.is_empty() and trail[-1].quem == self:
		_tag_ms = now
		return
	flush()
	_tag = tag
	_tag_ms = now
	trail.append(_snap(tag))
	_trim()


func _trim() -> void:
	while trail.size() > STEPS:
		trail.pop_front()


func _snap(tag: String) -> Dictionary:
	var s := {"quem": self, "nome": shown(), "campos": {}, "ficha": CareerEdit.athlete_values(world, fighter), "traits": fighter.traits.duplicate()}
	for k: String in FIELDS:
		s.campos[k] = fighter.get(k)
	for k: String in ["vida", "look", "look0", "attrs"]:
		s[k] = (fighter.get(k) as Dictionary).duplicate(true)
	s["linha"] = _line()
	if tag == "foto" and key() == "" and RealPhotos.eligible(fighter, world):
		s["arquivos"] = _files(RealPhotos.path_of(fighter))
	if row != "" and key() == "":
		s["pessoal"] = ((Index.read_personal(Index.overlay_for(row)).rows as Dictionary).get(row, {}) as Dictionary).duplicate(true)
	return s


## A linha dele no pacote do jogador. Sem pacote ainda, o Desfazer apaga a linha que nascer.
func _line() -> Dictionary:
	if key() == "":
		return {}
	var id := ModBuilder.last if not ModBuilder.get_pack(ModBuilder.last).is_empty() and ModBuilder.get_pack(ModBuilder.last).ativo else ""
	if id == "":
		for p: Dictionary in ModBuilder.mine():
			if p.ativo:
				id = p.id
	return ModBuilder.line(id, "atletas", key()) if id != "" else {"id": "", "parte": "atletas", "nome": key(), "linha": {}, "arquivos": {}}


const PHOTO_PARTS := ["", ".std", ".crop", ".credit", ".bust.webp", ".pose.webp"]


static func _files(path: String) -> Dictionary:
	var out := {}
	for part: String in PHOTO_PARTS:
		out[path + part] = FileAccess.get_file_as_bytes(path + part) if FileAccess.file_exists(path + part) else null
	return out


## Desfaz a última mudança da lista. Devolve a edição do atleta que voltou, ou null.
static func undo(steps: Array) -> AthleteEdit:
	if steps.is_empty():
		return null
	var was: Dictionary = steps.pop_back()
	var who: AthleteEdit = was.quem
	who._waiting = {}
	var before := who.shown()
	who._restore(was)
	spread(who.world, before, who.shown())
	who._told()
	return who


func _restore(was: Dictionary) -> void:
	_tag = ""
	for k: String in FIELDS:
		fighter.set(k, was.campos[k])
	for k: String in ["vida", "look", "look0", "attrs"]:
		var d: Dictionary = fighter.get(k)
		d.clear()
		d.merge(was[k])
	fighter.traits = was.traits
	if was.has("arquivos"):
		for file: String in was.arquivos:
			if was.arquivos[file] == null:
				if FileAccess.file_exists(file):
					DirAccess.remove_absolute(file)
			else:
				var f := FileAccess.open(file, FileAccess.WRITE)
				if f != null:
					f.store_buffer(was.arquivos[file])
		RealPhotos._changed(RealPhotos.path_of(fighter))
	if was.has("pessoal"):
		Index.write_entry(row, {"alias": "", "note": ""}.merged(was.pessoal, true), Index.overlay_for(row))
	var line: Dictionary = was.linha
	if not line.is_empty():
		_in_step(func() -> String:
			if line.id == "":
				line.id = ModBuilder.working()
			ModBuilder.put_line(line)
			ModPacks.rebook()
			return "")


# --- Pacote e carreira em dia ------------------------------------------------------------------

static func _pack(part: String) -> String:
	var id := ModBuilder.working()
	if id != "" and not ModPacks.takes(ModPacks.installed(id), part):
		ModPacks.set_part(id, part, true)
	return id


## Mexe no pacote sem a carreira achar que ele mudou por fora: ela já recebe a mesma mudança aqui.
func _in_step(work: Callable) -> String:
	return in_step(world, work)


static func in_step(world: GameWorld, work: Callable) -> String:
	var mods: Dictionary = world.lore.get("mods", {})
	var level := String(mods.get("sig", "")) == ModPacks.signature()
	var out: String = work.call()
	if level and ModPacks.signature() != String(mods.get("sig", "")):
		world.lore["mods"] = {"equipes": {}, "cores": {}, "placas": {}}.merged(mods, true)
		world.lore.mods["sig"] = ModPacks.signature()
	return out


static func _manager() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"/root/GameManager") if tree != null else null


## A carreira tem o que salvar e as telas guardadas mostram o atleta novo quando voltarem.
func _told() -> void:
	if world.has_meta(&"visual_index"):
		world.remove_meta(&"visual_index")
	if row != "":
		WorldEditorBase.revision += 1
	var gm := _manager()
	if gm != null and gm.get("world") == world:
		gm.call(&"save_now")


## A tela fechou: o que foi montado com os nomes de antes (listas, recordes, luta rápida) é refeito no próximo uso.
func close() -> void:
	flush()
	if ModBuilder.apply():
		QuickRoster.release()
		if WorldEditorBase.world() != null and WorldEditorBase.world() != world:
			WorldEditorBase.invalidate()


# --- O nome antigo nos textos ------------------------------------------------------------------

## Campos que guardam o nome de um atleta ou a aparência dele, e não um texto sobre ele.
const OWN := {"first": 1, "last": 1, "nick": 1, "base": 1, "mod": 1, "nome0": 1, "apelido0": 1, "ficha0": 1, "mods": 1, "renomes": 1,
	"look": 1, "look0": 1, "lk0": 1, "mod_look": 1, "attrs": 1}
const PERSON := ["vida", "marks", "mood_log", "promise", "plan", "camp", "alog", "promo", "rivals_past", "past_teams", "league", "earn",
	"social", "contract", "inj_log", "ko_log", "sequelae"]
const PLACES := ["news", "hall", "title_history", "awards", "leagues", "records", "inbox", "offers", "lore", "league_past", "season",
	"scouting", "rivalries", "cont_belts", "interim", "bmf", "belt_wait", "tv", "tv_offers", "goals", "support", "life", "feats", "gala",
	"scenario", "rival", "reality", "assist", "biz", "site", "decisions", "incidents", "staff_market", "athlete", "followed", "swap"]


## Notícias, históricos, recordes e mensagens guardam o nome por escrito. Uma volta pela carreira troca todos, um
## pedaço por quadro. O que faltar quando o jogo fechar termina na abertura (`settle`).
static func spread(w: GameWorld, old: String, fresh: String) -> void:
	if old == fresh or old == "":
		return
	var table: Dictionary = w.lore.get_or_add("renomes", {})
	for name: String in table.keys():
		if table[name] == old:
			table[name] = fresh
	table[old] = fresh
	table.erase(fresh)
	_round(w)


static var _rounds := {}


static func _open(w: GameWorld) -> bool:
	var gm := _manager()
	return (gm != null and gm.get("world") == w) or WorldEditorBase.world() == w


static func _round(w: GameWorld) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var id := w.get_instance_id()
	if tree == null or _rounds.has(id) or not _open(w):
		return
	_rounds[id] = true
	while _open(w) and not (w.lore.get("renomes", {}) as Dictionary).is_empty():
		var sweep := Sweep.over(w)
		while _open(w):
			await tree.process_frame
			var gm := _manager()
			if gm != null and gm.get("turning"):
				continue
			if sweep.step(Time.get_ticks_usec() + 2500):
				_clear(w, sweep.table)
				break
	_rounds.erase(id)


## Sai da lista o que a volta já trocou. Quem mudou de nome no meio dela fica para a próxima.
static func _clear(w: GameWorld, table: Dictionary) -> void:
	var left: Dictionary = w.lore.get("renomes", {})
	for name: String in table:
		if left.get(name) == table[name]:
			left.erase(name)
	if left.is_empty():
		w.lore.erase("renomes")
	var gm := _manager()
	if gm != null and gm.get("world") == w:
		gm.call(&"save_now")


## A volta inteira de uma vez (testes, e antes de gravar um arquivo de carreira para fora).
static func finish(w: GameWorld) -> void:
	if (w.lore.get("renomes", {}) as Dictionary).is_empty():
		return
	var sweep := Sweep.over(w)
	sweep.step(-1)
	_clear(w, sweep.table)


## Carreira fechada no meio da volta: termina no dicionário do save, antes de o mundo ser montado.
static func settle(d: Dictionary) -> void:
	var lore: Dictionary = d.get("lore", {})
	if (lore.get("renomes", {}) as Dictionary).is_empty():
		return
	var sweep := Sweep.new()
	sweep.load_names(lore.renomes)
	lore.erase("renomes")
	sweep.stack.append(d)
	sweep.step(-1)


class Sweep:
	extends RefCounted
	var table := {}
	var stack: Array = []
	var _people: Array = []
	var _at := 0
	var _heads := {}
	var _words: RegEx
	var _few: Array = []
	var _seen := {}

	static func over(w: GameWorld) -> Sweep:
		var s := Sweep.new()
		s.load_names(w.lore.renomes)
		for place: String in PLACES:
			s._add(w.get(place))
		for t: Team in w.teams.values():
			for k: String in ["staff", "ledger", "cash_log", "rep_log"]:
				s._add(t.get(k))
		for ev: FightEvent in w.events.values():
			ev.name = s.fix(ev.name)
			s._add(ev.report)
		for b: Bout in w.bouts.values():
			for k: String in ["result", "_res_pack", "press", "promo", "log"]:
				s._add(b.get(k))
		s._people = w.fighters.values()
		return s

	func load_names(names: Dictionary) -> void:
		table = names.duplicate()
		_few = []
		for name: String in table:
			# Nome de uma palavra só se confunde com o texto em volta: vale apenas onde está sozinho.
			if " " in name:
				_few.append(name)
				(_heads.get_or_add(name.get_slice(" ", 0), []) as Array).append(name)
		for list: Array in _heads.values():
			list.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		_words = RegEx.create_from_string("[\\p{L}\\p{N}]+(?:['’.-][\\p{L}\\p{N}]+)*")

	func _add(v: Variant) -> void:
		if (v is Dictionary or v is Array) and not v.is_empty() and not v.is_read_only():
			stack.append(v)

	## Anda até `until` (microssegundos do relógio; negativo = até o fim). Devolve se terminou.
	func step(until: int) -> bool:
		var n := 0
		while true:
			while not stack.is_empty():
				_open(stack.pop_back())
				n += 1
				if until >= 0 and n & 15 == 0 and Time.get_ticks_usec() > until:
					return false
			if _at >= _people.size():
				return true
			_person(_people[_at])
			_at += 1
		return true

	func _person(f: Fighter) -> void:
		var hit := false
		for h: Dictionary in f.history:
			var foe: Variant = h.get("opp_name")
			if foe is String and table.has(foe):
				h["opp_name"] = table[foe]
				hit = true
		if hit:
			f._hist_pack.clear()
		for k: String in PERSON:
			_add(f.get(k))

	func _open(v: Variant) -> void:
		if v is Dictionary:
			for k: Variant in v:
				var x: Variant = v[k]
				if x is String:
					if x.length() > 3 and not OWN.has(k):
						var now := fix(x)
						if not is_same(now, x):
							v[k] = now
				elif (x is Dictionary or x is Array) and not OWN.has(k):
					_add(x)
		else:
			for i: int in (v as Array).size():
				var x: Variant = v[i]
				if x is String:
					if x.length() > 3:
						var now := fix(x)
						if not is_same(now, x):
							v[i] = now
				elif x is Dictionary or x is Array:
					_add(x)

	func fix(text: String) -> String:
		if table.has(text):
			return table[text]
		if _few.is_empty():
			return text
		if _few.size() < 5:
			if not _few.any(func(name: String) -> bool: return name in text):
				return text
			return ModPacks._swap(text, table, _heads, _words)
		if not _seen.has(text):
			if _seen.size() > 20000:
				_seen.clear()
			_seen[text] = ModPacks._swap(text, table, _heads, _words)
		return _seen[text]
