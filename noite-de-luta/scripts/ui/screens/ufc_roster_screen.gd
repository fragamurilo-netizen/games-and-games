extends BaseScreen
const Routes := preload("res://scripts/ui/components/archive_routes.gd")
## O elenco do UFC numa lista só: o que mostrar, a categoria e a busca; a pessoa em linha de papel.
## A publicação pode ser consultada até no menu inicial. Nenhuma ficha publicada
## usa id da carreira. O retorno de uma ficha preserva filtros e posição de leitura.
const PublicPortrait := preload("res://scripts/ui/components/public_portrait.gd")
const PhotoCrop := preload("res://scripts/ui/components/photo_crop.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const People := preload("res://scripts/ui/components/league_people.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Fields := preload("res://scripts/ui/components/editor_ui.gd")
const SORT := [["rank", "Ranking"], ["name", "A a Z"], ["wins", "Vitórias"]]
var book := Directory.new()
var view := "all"
var event_date := ""
var catalog := Directory.new()
var div := ""
var sex := "M"
var table := "media"
var query := ""
var order := "rank"
var career := false
var field: LineEdit
var results: VBoxContainer
var hits: Array = []


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1700.0
	career = world() != null and (p.get("career", false) or (RealWorld.is_real(world()) and not p.has("key") and not p.has("date")))
	show_nav = career and not p.has("key")
	div = String(p.get("div", ""))
	if div == "p4p":
		div = ""
	event_date = p.get("date", "")
	if event_date != "":
		view = "next"
	if p.has("book"):
		catalog = p.book


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	screen_title = I18n.t("Elenco UFC")
	if not Promotions.licensed():
		UIManager.refresh_chrome()
		c.add_child(HubKit.idle(I18n.t("O UFC está desligado nas Opções"), "academia"))
		return
	if career:
		if book == catalog:
			book = Directory.new()
		book.from_world(world())
	else:
		book = catalog
		if book.rows.is_empty():
			book.published()
	if div not in book.divisions:
		div = ""
	screen_subtitle = GameWorld.week_short(world().week) if career else String(book.dates.profiles)
	if params.has("key") and book.rows.has(params.key):
		if Routes.redirect(self, Routes.published_fighter(world(), book.rows[params.key])):
			return
		var r: Dictionary = book.rows[params.key]
		screen_title = r.title
		UIManager.refresh_chrome()
		_profile(r)
		return
	UIManager.refresh_chrome()
	if view == "top" and div == "" and not book.divisions.is_empty():
		div = "M70" if "M70" in book.divisions else str(book.divisions.front())
	_select()
	var page := beside(_ahead(hits[0]) if UILayout.side_by_side() and not hits.is_empty() else null, 0.78)
	var doors := _doors()
	if not doors.is_empty():
		page.add_child(HubKit.tapes(doors))
	page.add_child(_filters())
	field = Fields.search("Nome, apelido ou país", query, _search, func(): field.release_focus())
	# A busca responde a cada letra: são poucas centenas de nomes já lidos.
	field.text_changed.connect(_search)
	page.add_child(field)
	results = UIKit.vbox(UITokens.S2)
	page.add_child(results)
	_redraw()


## Para onde se vai daqui: o mercado, o editor e, fora da carreira, as outras ligas.
func _doors() -> Array:
	var w := world()
	var out: Array = []
	if w != null and w.role == "atleta":
		return [[I18n.t("Minha categoria"), "GhostButton", UIManager.switch_area.bind("rankings")]]
	if career:
		out.append([I18n.t("Mercado do UFC") if Promotions.expanded(w) else I18n.t("Buscar talentos"), "GhostButton", UIManager.push.bind("talentos", {"div": div, "ufc": true})])
		if book.president and div != "":
			out.append([I18n.t("Gerir divisão"), "GhostButton", UIManager.push.bind("org", {"div": div})])
	else:
		out.append([I18n.t("UFC, PFL e ONE"), "GhostButton", UIManager.push.bind("perfis_mma")])
	if out.size() < 2 and not MirrorWorld.is_mirror(w):
		out.append([I18n.t("Editar elenco"), "GhostButton", UIManager.push.bind("world_editor", {"org": "ufc"})])
	return out


func _filters() -> Control:
	var v := OptionList.new()
	var views := [["all", I18n.t("Todos")], ["top", I18n.t("Top 15")], ["champs", I18n.t("Campeões")], ["p4p", I18n.t("Peso por peso")]]
	if career:
		views.append_array([["free", I18n.t("Para marcar")], ["next", I18n.t("Com luta marcada")], ["medical", I18n.t("Lesão ou suspensão")], ["followed", I18n.t("Quem eu sigo")]])
	else:
		views.append_array([["next", I18n.t("Agenda")], ["archive", I18n.t("Inativos")]])
	v.add(OptionRow.pick(I18n.t("Mostrar"), views, view, _section))
	if view == "p4p":
		v.add(OptionRow.pick(I18n.t("Divisão"), [["M", I18n.t("Masculino")], ["F", I18n.t("Feminino")]], sex, func(k: String):
			sex = k
			_change()))
	elif view != "champs":
		var items: Array = [] if view == "top" else [["", I18n.t("Todas")]]
		for weight: String in book.divisions:
			items.append([weight, Matchmaker.division_short(weight)])
		v.add(OptionRow.pick(I18n.t("Categoria"), items, div, _weight))
	if view == "top" and not career:
		v.add(OptionRow.pick(I18n.t("Ranking"), [["media", I18n.t("Mídia")], ["meta", I18n.t("Meta")]], table, func(k: String):
			table = k
			_change()))
	elif view in ["all", "medical", "free", "followed", "archive"]:
		v.add(OptionRow.pick(I18n.t("Ordem"), SORT.map(func(s: Array) -> Array: return [s[0], I18n.t(s[1])]), order, func(k: String):
			order = k
			_change()))
	return v


func _source(k: String) -> void:
	career = k == "game"
	view = "all"
	table = "media"
	_change()


func _change() -> void:
	set_meta(&"scroll_y", 0)
	refresh()


func _section(k: String) -> void:
	view = k
	if k != "next":
		event_date = ""
	if k == "p4p" and div != "":
		sex = div.left(1)
	if k == "champs" or k == "p4p":
		div = ""
	_change()


func _weight(k: String) -> void:
	div = k
	_change()


func _search(q: String) -> void:
	if q == query:
		return
	query = q
	_select()
	_redraw()


func _reset_filters() -> void:
	div = ""
	query = ""
	order = "rank"
	_section("all")


func _event_date(day: String) -> void:
	if view == "next":
		event_date = "" if day == event_date else day
		_change()
	else:
		UIManager.push("ufc_roster", {"date": day})


func _select() -> void:
	hits = book.select(view, sex if view == "p4p" else div, table, query, order, event_date)


func _redraw() -> void:
	UIKit.clear(results)
	if hits.is_empty():
		results.add_child(HubKit.idle(I18n.t("Ninguém por aqui"), "academia"))
		results.add_child(HubKit.tapes([[I18n.t("Limpar filtros"), "InkButton", _reset_filters]]))
		return
	if view == "next" and not career:
		_agenda()
		return
	var list := Progressive.new()
	results.add_child(PaperSheet.of(list))
	list.start(scroll(), UIKit.vbox(0), hits.size(), func(into: Container, i: int): into.add_child(_row(hits[i])), int(get_meta(&"scroll_y", 0)))


func _open(r: Dictionary) -> void:
	var owner := world().fighter(int(r.key)) if career else Routes.published_fighter(world(), r)
	if owner != null:
		UIManager.push("fighter", {"id": owner.id})
	else:
		UIManager.push("ufc_roster", {"key": r.key, "book": book})


func _face(r: Dictionary) -> Portrait:
	return PublicPortrait.make(r, 128, 1.0, int(book.dates.year))


func _badge(r: Dictionary) -> String:
	if r.position == 0:
		return I18n.t("Campeã") if String(r.weight).begins_with("F") else I18n.t("Campeão")
	if r.get("interim", false):
		return I18n.t("Interina") if String(r.weight).begins_with("F") else I18n.t("Interino")
	return "#%d" % r.position if r.position < 999 else ""


func _status(r: Dictionary) -> String:
	if career:
		if r.schedule != "":
			var b := world().bout(world().fighter(int(r.key)).bout_id)
			return I18n.t("Luta com %s, %s") % [world().fighter(b.other(int(r.key))).short_name(), GameWorld.fight_date_text(int(r.schedule), false)]
		if r.medical:
			return I18n.t("Departamento médico")
		return "" if r.free else I18n.t("Indisponível")
	var labels := ["Ativo", "Inativo", "Aposentado"] if not String(r.div).begins_with("F") else ["Ativa", "Inativa", "Aposentada"]
	var index := ["ativo", "inativo", "aposentado"].find(r.bio.get("status", ""))
	return I18n.t(labels[index]) if index >= 0 else ""


## Quem é, onde está na fila, o cartel e o que o prende agora.
func _row(r: Dictionary) -> Control:
	var f: Fighter = world().fighter(int(r.key)) if career else null
	var row := PaperRow.of(world(), f, _open.bind(r)) if f != null else PaperRow.known(r.title, _face(r), _open.bind(r))
	row.lead = "C" if r.position == 0 else ("I" if r.get("interim", false) else (str(r.position) if r.position < 999 else ""))
	row.side = r.record
	var weight := Matchmaker.division_short(r.weight)
	var busy := _status(r) if career or view == "archive" else ""
	var climb := String(r.movement)
	row.low = climb if view == "top" and climb != "" else (weight if busy != "" and div == "" else I18n.t(String(r.country)))
	row.under = busy if busy != "" else (weight if div == "" else I18n.t(String(r.country)))
	if row.low == row.under:
		row.low = ""
	row.loud = career and r.medical and r.schedule == ""
	row.accessibility_name = " ".join([_badge(r), r.title, row.under, r.record])
	if f != null:
		row.mine = world().is_user_fighter(f)
		row.star(Watch.marked(world(), f), func() -> bool:
			var on := Watch.follow(world(), f)
			GameManager.save_now()
			return on)
	if look != null:
		look.follow(row, str(r.key), _ahead.bind(r))
	return row


## Com a tela larga, o cartaz de quem está em foco.
func _ahead(r: Dictionary) -> Control:
	if career:
		var w := world()
		var f := w.fighter(int(r.key))
		return People.look(w, f, w.fighter(int(w.champions.get(f.division, -1))))
	return _cover(r)


# --- Uma ficha publicada, sem carreira ---------------------------------------------------

## O nome inteiro na tira e o rosto em cima dela.
func _cover(r: Dictionary) -> Control:
	var f := PublicPortrait.model(r) if not r.entry.is_empty() else null
	var v := UIKit.vbox(0)
	var face := PublicPortrait.make(r, 320, 1.0, int(book.dates.year))
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(face)
	var title := String(r.title)
	var gap := title.find(" ")
	var tag := "“%s”" % r.nickname if r.nickname != "" else (I18n.t(String(r.country)))
	v.add_child(PaperStrip.make(title.substr(gap + 1) if gap > 0 else title, [title.left(gap) if gap > 0 else "", tag],
		[String(r.record), _badge(book._line(r, r.div, r.media.get(r.div, {}))), Matchmaker.division_short(r.div)], OrgLook.of(Promotions.ident_of_name(null, "UFC 1"))))
	if f != null:
		v.accessibility_name = f.display_name()
	return v


func _profile(r: Dictionary) -> void:
	var page := beside(_cover(r), 0.9)
	var rows: Array = []
	for kind: String in ["media", "meta", "p4p"]:
		for weight: String in r[kind]:
			var pos := int(r[kind][weight].rank)
			var category := Matchmaker.division_short(weight) if kind != "p4p" else (I18n.t("Masculino") if weight == "M" else I18n.t("Feminino"))
			var tag := String({"media": I18n.t("Mídia"), "meta": I18n.t("Meta"), "p4p": I18n.t("Peso por peso")}[kind])
			rows.append(["%s, %s" % [tag, category], (I18n.t("Campeã") if weight.begins_with("F") else I18n.t("Campeão")) if pos == 0 else "#%d" % pos])
	if not rows.is_empty():
		page.add_child(PaperSheet.of(PaperTable.make(I18n.t("Rankings"), [""], rows).facts()))
	if r.schedule != "":
		page.add_child(UIKit.section_header(_fight_type(r.bio.proxima)))
		for key: String in book.upcoming[r.fight]:
			if key != r.key:
				var opponent: Dictionary = book.rows[key]
				var rival := PaperRow.known(opponent.title, _face(opponent), _open.bind(opponent))
				rival.side = opponent.record
				rival.under = Directory.stamp(r.schedule)
				page.add_child(PaperSheet.of(rival))
		page.add_child(ProgrammeLine.make(I18n.t("Ver a noite inteira"), "", _event_date.bind(r.schedule)))
	var history: Array = r.bio.get("ultimas", [])
	if not history.is_empty():
		page.add_child(UIKit.section_header("Últimos resultados"))
		var list := UIKit.vbox(0)
		for fight: Dictionary in history:
			var line := PaperRow.plain(String(fight.rival))
			line.lead = String(fight.res)
			line.under = String(fight.get("metodo", "")) + (", R%d" % int(fight.round) if fight.has("round") else "")
			line.side = Directory.stamp(fight.data)
			list.add_child(line)
		page.add_child(PaperSheet.of(list))
	var e: Dictionary = r.entry if not r.entry.is_empty() else r.bio
	var body: Array = []
	if int(e.get("idade", 0)) > 0:
		body.append([I18n.t("Idade"), Fmt.plural(int(e.idade), "ano", "anos")])
	for item: Array in [["altura", "Altura"], ["envergadura", "Envergadura"]]:
		if float(e.get(item[0], 0)) > 0:
			body.append([I18n.t(item[1]), "%d cm" % roundi(float(e[item[0]]))])
	if e.has("estilo"):
		body.append([I18n.t("Estilo"), Styles.name(e.estilo)])
	if e.has("canhoto"):
		body.append([I18n.t("Base"), I18n.t("Canhota") if e.canhoto else I18n.t("Destra")])
	if e.get("academia", "") != "":
		body.append([I18n.t("Equipe"), String(e.academia)])
	if r.country != "":
		body.append([I18n.t("País"), I18n.t(String(r.country))])
	if not body.is_empty():
		page.add_child(PaperSheet.of(PaperTable.make(I18n.t("Ficha"), [""], body).facts()))
	var lines: Array = [ProgrammeLine.make(I18n.t("Retrato e números"), "", UIManager.push.bind("perfis_mma", {"key": r.key}))]
	var shot := RealPhotos.path_for(String(r.entry.get("nome", "")), String(r.entry.get("sobrenome", ""))) if not r.entry.is_empty() else ""
	if shot != "" and FileAccess.file_exists(shot):
		lines.append(ProgrammeLine.make(I18n.t("Ajustar recorte da foto"), "", _crop_photo.bind(r, shot)))
	page.add_child(HubKit.index(lines))


func _crop_photo(r: Dictionary, path: String) -> void:
	var img := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))
	if img == null:
		UIManager.toast(I18n.t("Não há foto salva para recortar."), UIColors.RED)
		return
	PhotoCrop.present(img, I18n.t("Recortar retrato de %s") % String(r.title), func(frame: Rect2i):
		var err := RealPhotos.save_for(String(r.entry.nome), String(r.entry.sobrenome), img, frame)
		if err != "":
			UIManager.toast(err, UIColors.RED)
			return
		UIManager.close_modal()
		refresh()
	, func():
		RealPhotos._mark_manual(path, false)
		var fresh := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))
		if fresh != null:
			RealPhotos.save_for(String(r.entry.nome), String(r.entry.sobrenome), RealPhotos.normalize_square(fresh), Rect2i())
		UIManager.close_modal()
		refresh())


func _fight_type(fight: Dictionary) -> String:
	if fight.titulo == "interino":
		return I18n.t("Cinturão interino")
	if fight.titulo == "linear":
		return I18n.t("Disputa de cinturão")
	return I18n.t("Luta principal") if int(fight.ordem) == 0 else I18n.t("Próxima luta")


## As lutas anunciadas pelo UFC, por data.
func _agenda() -> void:
	var fights := book.bouts(hits)
	if event_date != "":
		results.add_child(HubKit.tapes([[I18n.t("Ver todas as datas"), "GhostButton", _event_date.bind(event_date)]]))
	var nights: Array = []
	for pair: Array in fights:
		if nights.is_empty() or nights.back()[0][0].schedule != pair[0].schedule:
			nights.append([])
		nights.back().append(pair)
	var list := Progressive.new()
	results.add_child(list)
	list.start(scroll(), UIKit.vbox(UITokens.S3), nights.size(), func(into: Container, i: int): into.add_child(_night(nights[i])))


func _night(pairs: Array) -> Control:
	var first: Dictionary = pairs[0][0]
	var event := String(first.bio.proxima.evento)
	var label := event.replace("-", " ").to_upper() if event.trim_prefix("ufc-").is_valid_int() else "UFC Fight Night"
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(ProgrammeLine.make(label, Directory.stamp(first.schedule), _event_date.bind(first.schedule)))
	var rows := UIKit.vbox(0)
	for pair: Array in pairs:
		rows.add_child(Announced.new().of(self, pair))
	v.add_child(PaperSheet.of(rows))
	return v


## Uma luta anunciada: os dois nomes e o que ela vale.
class Announced extends HBoxContainer:
	func of(page: BaseScreen, pair: Array) -> Announced:
		add_theme_constant_override(&"separation", 10)
		for r: Dictionary in pair:
			var side: PaperRow = PaperRow.known(surname(String(r.title)), page._face(r), page._open.bind(r))
			var fight: Dictionary = r.bio.proxima
			side.under = page._fight_type(fight) if fight.titulo != "" or int(fight.ordem) == 0 else Matchmaker.division_short(r.div)
			side.loud = fight.titulo != ""
			side.accessibility_name = "%s, %s" % [r.title, side.under]
			side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			add_child(side)
		return self

	## "Khalil Rountree Jr." assina "Rountree Jr.".
	static func surname(title: String) -> String:
		var parts := title.split(" ", false)
		var n := 2 if parts.size() > 2 and parts[-1] in ["Jr.", "Jr", "Sr.", "II", "III", "IV"] else 1
		return " ".join(parts.slice(parts.size() - n))
