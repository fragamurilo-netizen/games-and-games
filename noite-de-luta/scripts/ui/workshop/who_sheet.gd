extends RefCounted
## Para onde vai uma criação da Oficina: um atleta da carreira aberta, um atleta das próximas carreiras ou um
## pacote de mods do jogador. Quem usa a criação passa a tê-la na hora.

const Index := preload("res://scripts/systems/world_editor_index.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const SHOWN := 10


static func open(kind: String, row: Dictionary) -> void:
	var w := GameManager.world
	if kind == "competicao":
		_leagues(row)
		return
	if kind == "logo":
		_logo(row)
		return
	var sex := String(FaceDesign.full(row.dados).sexo) if kind == "rosto" else ""
	var places := [["novas", "Novas carreiras"], ["pacote", "Pacote"]]
	if w != null:
		places.push_front(["carreira", "Nesta carreira"])
	var v := UIKit.vbox(UITokens.S2)
	var title := UIKit.label("", "Screen")
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = row.nome
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(title)
	var body := UIKit.vbox(UITokens.S1)
	var show := func(place: String) -> void:
		UIKit.clear(body)
		match place:
			"carreira":
				_people(body, _career(w, kind, sex), func(hit: Dictionary): _to_career(w, kind, row, hit.key))
			"novas":
				_people(body, _opening(kind, sex), func(hit: Dictionary): _to_opening(kind, row, hit))
			_:
				_packs(body, kind, row)
	v.add_child(UIKit.segment(places, places[0][0], show))
	v.add_child(body)
	show.call(places[0][0])
	UIManager.show_modal(v, true)


## O editor aberto num atleta da carreira: Aplicar já vale e vai para o save.
static func edit(kind: String, f: Fighter, w: GameWorld) -> void:
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	UIManager.push("workshop", {"kind": kind, "fighter": f, "world": w, "accept": func(data: Dictionary):
		if GameManager.world == w and w.fighter(f.id) == f:
			_wear(kind, w, f, data)})


## Escolher um atleta da carreira, para copiar o que ele usa. `done` recebe o atleta e o mundo; `but` é quem está
## sendo editado, que não aparece.
static func choose(kind: String, sex: String, done: Callable, but := -1) -> void:
	var w := GameManager.world
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Copiar de um atleta"), "Screen"))
	_people(v, _career(w, kind, sex).filter(func(hit: Dictionary) -> bool: return hit.key != but), func(hit: Dictionary):
		UIManager.close_all_modals()
		if GameManager.world == w and w.fighter(hit.key) != null:
			done.call(w.fighter(hit.key), w))
	UIManager.show_modal(v, true)


static func _wear(kind: String, w: GameWorld, f: Fighter, data: Dictionary) -> void:
	Workshop.put_on(kind, f, data)
	if kind == "rosto":
		FaceDesign.reserve(w, f)
	if w.has_meta(&"visual_index"):
		w.remove_meta(&"visual_index")
	GameManager.rev += 1
	GameManager.save_now()


# --- Logo --------------------------------------------------------------------------------------

## O logo vai para a casa da carreira aberta: a tela do logo abre com ele, e é lá que se confirma.
static func _logo(row: Dictionary) -> void:
	var w := GameManager.world
	var t := w.user_team() if w != null and w.role != "atleta" else null
	if t == null or t.is_ufc or GameManager.turning:
		UIManager.toast(I18n.t("Abra uma carreira de empresário ou de presidente para usar o logo nela."))
		return
	UIManager.push("gym_logo", {"art": LogoDesign.clean(row.dados)})


# --- Ligas ------------------------------------------------------------------------------------

## O editor aberto numa liga do mundo de agora. Aplicar já vale: na carreira aberta e nas próximas.
static func edit_league(id: String, fict := LeagueSheet.mirror()) -> void:
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	var now := LeagueSheet.taken(id, fict)
	UIManager.push("workshop", {"kind": "competicao", "house": id, "fict": fict, "data": now, "title": now.nome,
		"plain": DesignSpec.trim(LeagueSheet.fields(), LeagueSheet.described(LeagueSheet.factory(id, fict))),
		"accept": func(data: Dictionary): _to_league(id, fict, data)})


static func _to_league(id: String, fict: bool, data: Dictionary) -> bool:
	var why := LeagueSheet.put_on(id, data, fict, GameManager.world)
	GameManager.rev += 1
	if GameManager.world != null:
		GameManager.save_now()
	if why != "":
		UIManager.toast(I18n.t(why), UIColors.RED)
	return why == ""


## Escolher uma liga, para copiar dela. `done` recebe o nome e a ficha.
static func choose_league(done: Callable) -> void:
	var fict := LeagueSheet.mirror()
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Copiar de uma liga"), "Screen"))
	_people(v, _houses(fict), func(hit: Dictionary):
		UIManager.close_all_modals()
		done.call(hit.nome, LeagueSheet.taken(hit.key, fict)), "Nome da liga")
	UIManager.show_modal(v, true)


static func _leagues(row: Dictionary) -> void:
	var fict := LeagueSheet.mirror()
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(ModRow._plain(row.nome, "Screen"))
	var body := UIKit.vbox(UITokens.S1)
	var show := func(place: String) -> void:
		UIKit.clear(body)
		if place == "pacote":
			_packs(body, "competicao", row)
			return
		# A criação muda o que ela define; o resto da liga fica como está.
		_people(body, _houses(fict), func(hit: Dictionary):
			if _to_league(hit.key, fict, LeagueSheet.taken(hit.key, fict).merged(row.dados, true)):
				_told(hit.nome, row.nome), "Nome da liga")
	v.add_child(UIKit.segment([["ligas", "Ligas"], ["pacote", "Pacote"]], "ligas", show))
	v.add_child(body)
	show.call("ligas")
	UIManager.show_modal(v, true)


static func _houses(fict: bool) -> Array:
	return LeagueSheet.houses(fict).map(func(it: Array) -> Dictionary:
		return {"key": it[0], "nome": it[1], "info": "", "busca": Sections.search_key(it[1]), "peso": 0.0, "face": false,
			"marca": RealOrgs.logo(LeagueSheet.now(it[0], fict), "escuro")})


# --- Quem aparece ------------------------------------------------------------------------------

## [{key, nome, info, busca, peso, face}], do mais provável para o menos: os do jogador primeiro.
## `sex`: só atletas deste sexo.
static func _career(w: GameWorld, _kind: String, sex := "") -> Array:
	var out := []
	for f: Fighter in w.fighters.values():
		if f.retired or sex != "" and f.sex != sex:
			continue
		var t := w.team(f.team_id)
		var own := w.is_user_fighter(f) or w.is_president() and Org.eligible(w, f)
		var info := Matchmaker.division_short(f.division) + ("  ·  " + t.name if t != null else "")
		out.append({"key": f.id, "nome": f.display_name(), "info": info, "busca": Sections.search_key("%s %s %s" % [f.display_name(), f.nickname, info]),
			"peso": f.popularity + (1000.0 if own else 0.0), "face": true})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.peso > b.peso if a.peso != b.peso else a.key < b.key)
	return out


## O elenco de fábrica do mundo escolhido em Opções, sem montar o mundo: só nomes.
static func _opening(_kind: String, sex := "") -> Array:
	var mirror := not AppSettings.world_real
	var out := []
	for row: Dictionary in Index.opening(mirror, Index.read_personal(Index.MIRROR_FILE if mirror else Index.OVERLAY).rows).values():
		var weight := DataDB.division(row.division)
		if sex != "" and weight.get("sex", sex) != sex:
			continue
		var orgs := PackedStringArray()
		for code: String in row.orgs:
			orgs.append(I18n.t(Index.title_for(code, mirror)))
		var short := Matchmaker.division_short(row.division) if not weight.is_empty() else ""
		out.append({"key": row.id, "nome": row.name, "info": "  ·  ".join(PackedStringArray([short] if short != "" else []) + orgs),
			"busca": Sections.search_key(" ".join([row.name, " ".join(row.aliases), " ".join(orgs), short])), "peso": 0.0, "face": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.nome).naturalnocasecmp_to(b.nome) < 0)
	return out


## A busca e a lista. Sem nada escrito aparecem os primeiros.
static func _people(box: VBoxContainer, all: Array, done: Callable, hint := "Nome, equipe ou categoria") -> void:
	var list := UIKit.vbox(6)
	var fill := func(text: String) -> void:
		UIKit.clear(list)
		var words := Sections.search_key(text.strip_edges()).split(" ", false)
		var n := 0
		for hit: Dictionary in all:
			if not Desk.matches(hit.busca, words):
				continue
			n += 1
			if n > SHOWN:
				break
			list.add_child(_row(hit, done))
		if n == 0:
			list.add_child(UIKit.label(I18n.t("Nenhum resultado."), "Muted"))
	box.add_child(Desk.search(hint, "", fill, func(): pass))
	box.add_child(list)
	fill.call("")


static func _row(hit: Dictionary, done: Callable) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	if hit.face:
		h.add_child(FightKit.portrait(GameManager.world, GameManager.world.fighter(hit.key), 62))
	if hit.get("marca") != null:
		var mark := TextureRect.new()
		mark.texture = hit.marca
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.custom_minimum_size = Vector2(96, 52)
		h.add_child(mark)
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(ModRow._plain(hit.nome, "H3"))
	if hit.info != "":
		v.add_child(ModRow._plain(hit.info, "Meta"))
	h.add_child(v)
	var out := UIKit.tap_row(h, done.bind(hit))
	(out.find_child("Tap", true, false) as Button).accessibility_name = hit.nome
	out.custom_minimum_size.y = 64
	return out


# --- Aplicar -----------------------------------------------------------------------------------

static func _told(who: String, title: String) -> void:
	UIManager.close_all_modals()
	Sfx.play("select", -6.0)
	UIManager.toast(I18n.t("%s agora usa %s.") % [who, title], UIColors.GREEN)


static func _to_career(w: GameWorld, kind: String, row: Dictionary, id: int) -> void:
	var f := w.fighter(id)
	if f == null or GameManager.world != w:
		return
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	var wear := func():
		_wear(kind, w, f, row.dados)
		_told(f.short_name(), row.nome)
	# Trocar o que o próprio jogador já tinha feito nele pede um sim.
	if Workshop.has_own(kind, f):
		UIManager.confirm(I18n.t("Trocar em %s?") % f.short_name(), I18n.t("Ele já tem uma criação deste tipo. A de agora some se você não guardou na Oficina."), I18n.t("Trocar"), wear)
	else:
		wear.call()


static func _to_opening(kind: String, row: Dictionary, hit: Dictionary) -> void:
	var id := String(hit.key)
	var entry: Dictionary = Index.read_personal(Index.overlay_for(id)).rows.get(id, {})
	var parts: Dictionary = (entry.get("oficina", {}) as Dictionary).duplicate(true)
	parts[kind] = Workshop.clean(kind, row.dados)
	if Index.write_edits(id, {}, {"oficina": parts}) != OK:
		UIManager.toast(I18n.t("Não foi possível salvar as alterações."), UIColors.RED)
		return
	WorldEditorBase.invalidate()
	_told(hit.nome, row.nome)


static func _packs(box: VBoxContainer, kind: String, row: Dictionary) -> void:
	var own := ModBuilder.mine()
	var list := []
	for p: Dictionary in own:
		list.append(UIKit.menu_row("archive", p.nome, ModRow.counts(p), _to_pack.bind(p.id, kind, row)))
	if not list.is_empty():
		box.add_child(UIKit.menu_group(list))
	box.add_child(UIKit.button(I18n.t("Criar pacote"), "PrimaryButton" if own.is_empty() else "GhostButton", func():
		_to_pack(ModBuilder.current() if own.is_empty() else ModBuilder.create(I18n.t("Meu pacote") + " %d" % (own.size() + 1), own[-1].autor), kind, row), "plus"))


static func _to_pack(id: String, kind: String, row: Dictionary) -> void:
	if id == "" or ModBuilder.add_creation(id, kind, row.nome, row.dados) == "":
		UIManager.toast(I18n.t("Não foi possível pôr no pacote."), UIColors.RED)
		return
	ModPacks.refresh()
	UIManager.close_all_modals()
	Sfx.play("select", -6.0)
	UIManager.toast(I18n.t("%s está no pacote %s.") % [row.nome, ModPacks.installed(id).nome], UIColors.GREEN)
