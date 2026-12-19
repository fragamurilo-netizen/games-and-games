extends BaseScreen
## A publicação pode ser consultada até no menu inicial. Nenhuma ficha publicada
## usa id da carreira. O retorno de uma ficha preserva filtros e posição de leitura.
const PublicPortrait := preload("res://scripts/ui/components/public_portrait.gd")
const PhotoCrop := preload("res://scripts/ui/components/photo_crop.gd")
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const GOLD := Color("#E7BF70")
const SORT := {"rank":"Ranking", "name":"A a Z", "wins":"Vitórias"}
var book := Directory.new()
var view := "all"
var event_date := ""
var catalog := Directory.new()
var div := ""
var sex := "M"
var table := "media"
var query := ""
var order := "rank"
var cards := false
var career := false
var field: LineEdit
var results: VBoxContainer
var hits: Array = []


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	career = MirrorWorld.is_mirror(world()) or (p.get("career", false) and world() != null)
	show_nav = career and not p.has("key")
	cards = RosterKit.cards_on()
	div = String(p.get("div",""))
	if div == "p4p":
		div = ""
	event_date = p.get("date","")
	if event_date != "":
		view = "next"
	if p.has("book"):
		catalog = p.book


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", 10)
	screen_title = I18n.t("Elenco UFC")
	if not Promotions.licensed():
		UIManager.refresh_chrome()
		c.add_child(UIKit.label(I18n.t("Ative o UFC em Opções para consultar o elenco."), "Body", true))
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
	screen_subtitle = (Promotions.top_short() + "  /  " + GameWorld.week_short(world().week)) if career else "Fichas de " + book.dates.profiles
	if params.has("key") and book.rows.has(params.key):
		screen_title = I18n.t("Perfil UFC")
		UIManager.refresh_chrome()
		_profile(c, book.rows[params.key])
		return
	UIManager.refresh_chrome()
	if not MirrorWorld.is_mirror(world()):
		c.add_child(UIKit.button("Editar o Mundo Real", "GhostButton", UIManager.push.bind("world_editor", {"org":"ufc"}), "users"))
	if params.get("career", false) and not MirrorWorld.is_mirror(world()):
		c.add_child(UIKit.segment([["game",I18n.t("Carreira")], ["real",I18n.t("UFC real")]], "game" if career else "real", _source))
	if career:
		var caption := I18n.t("Mercado do UFC") if Promotions.expanded(world()) else I18n.t("Buscar talentos")
		c.add_child(UIKit.button(caption, "GhostButton", UIManager.push.bind("talentos", {"div":div,"ufc":true}), "search"))
	else:
		c.add_child(UIKit.button(I18n.t("Perfis reais") + "    ·    UFC   /   PFL   /   ONE", "GhostButton", UIManager.push.bind("perfis_mma"), "users"))
	var pool_label := I18n.t("Contratos") if book.contracts else I18n.t("Elegíveis")
	var sections := [["all",pool_label if career else I18n.t("Ativos")], ["top",I18n.t("Top 15")], ["champs",I18n.t("Campeões")], ["p4p",I18n.t("Peso por peso")]]
	if career:
		sections.append_array([["free",I18n.t("Para marcar")], ["next",I18n.t("Agendados")], ["medical",I18n.t("Departamento médico")], ["followed",I18n.t("Seguindo")]])
	else:
		sections.append_array([["next",I18n.t("Agenda")], ["archive",I18n.t("Inativos")]])
	c.add_child(UIKit.scroll_tabs(sections, view, _section))
	results = UIKit.vbox(8)
	var filters := UIKit.vbox(10)
	if UILayout.is_landscape() and content_width() >= 925:
		var columns := UIKit.hbox(24)
		filters.custom_minimum_size.x = 418
		results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(filters)
		columns.add_child(results)
		c.add_child(columns)
	else:
		c.add_child(filters)
		c.add_child(results)
	if view == "p4p":
		filters.add_child(UIKit.segment([["M",I18n.t("Masculino")], ["F",I18n.t("Feminino")]], sex, func(k: String):
			sex = k
			_change()))
	elif view != "champs":
		var options := [] if view == "top" else [["",I18n.t("Todas")]]
		for weight: String in book.divisions:
			options.append([weight, Matchmaker.division_short(weight)])
		filters.add_child(UIKit.scroll_tabs(options, div, _weight))
	if view == "next" and not career and event_date != "":
		filters.add_child(UIKit.button(I18n.t("Ver todas as datas"), "TextButton", func():
			event_date = ""
			_change()))
	if view == "top" and not career:
		filters.add_child(UIKit.segment([["media",I18n.t("Mídia")], ["meta",I18n.t("Meta")]], table, func(k: String):
			table = k
			_change()))
	var bar := UIKit.hbox(8)
	field = LineEdit.new()
	field.placeholder_text = I18n.t("Nome, apelido ou país")
	field.accessibility_name = I18n.t("Pesquisar no elenco")
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 64
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text = query
	field.add_theme_font_size_override(&"font_size", 23)
	field.text_changed.connect(_search)
	field.text_submitted.connect(func(_q: String): field.release_focus())
	bar.add_child(field)
	if view == "all" or view in ["medical","free","followed","archive"]:
		var sort := UIKit.button(I18n.t(SORT[order]), "GhostButton", _sort_menu, "card" if cards else "list")
		sort.add_theme_font_size_override(&"font_size", 19)
		sort.custom_minimum_size = Vector2(108,64)
		sort.accessibility_name = I18n.t("Ordenar e escolher entre lista ou cards")
		sort.tooltip_text = sort.accessibility_name
		bar.add_child(sort)
	elif view == "champs":
		bar.add_child(UIKit.icon_button("list" if cards else "card", _toggle_cards, I18n.t("Alternar lista e cards")))
	bar.add_child(UIKit.icon_button("info", _about, I18n.t("Origem dos dados")))
	filters.add_child(bar)
	_redraw()


func _source(k: String) -> void:
	career = k == "game"
	view = "all"
	table = "media"
	_change()


func _change() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _section(k: String) -> void:
	view = k
	if k != "next":
		event_date = ""
	if k == "top" and div.is_empty() and not book.divisions.is_empty():
		div = "M70" if "M70" in book.divisions else str(book.divisions.front())
	if k == "p4p" and div != "":
		sex = div.left(1)
	if k == "champs" or k == "p4p":
		div = ""
	_change()


func _weight(k: String) -> void:
	div = k
	_change()


func _search(q: String) -> void:
	query = q
	_redraw()


func _reset_filters() -> void:
	div = ""
	query = ""
	order = "rank"
	_section("all")


func _toggle_cards() -> void:
	cards = not cards
	_change()


func _sort_menu() -> void:
	var v := UIKit.vbox(10)
	v.add_child(UIKit.segment([["rows",I18n.t("Lista")],["cards",I18n.t("Cards")]], "cards" if cards else "rows", func(k: String):
		UIManager.close_modal()
		cards = k == "cards"
		_change()))
	v.add_child(UIKit.section_header(I18n.t("Ordenar por")))
	for k: String in SORT:
		v.add_child(UIKit.button(SORT[k], "PrimaryButton" if order == k else "GhostButton", func():
			UIManager.close_modal()
			order = k
			_change()))
	UIManager.show_modal(v, true)


func _about() -> void:
	if career:
		var rule := I18n.t("A lista acompanha os contratos com o UFC na sua carreira.") if book.contracts else I18n.t("O presidente pode escalar campeões e atletas elegíveis da divisão.")
		UIManager.info(I18n.t("Elenco da carreira"), rule + " " + I18n.t("As posições seguem o ranking da simulação. A aba Para marcar inclui quem estará livre nas próximas nove semanas. Lesões e suspensões aparecem no departamento médico."))
		return
	var v := UIKit.vbox(14)
	v.add_child(UIKit.section_header(I18n.t("UFC real")))
	v.add_child(UIKit.label(I18n.t("%d fichas consultadas em %s. Este recorte inclui atletas da base do jogo e nomes dos próximos cards. Pode faltar gente. Novos contratos e mudanças posteriores não entram automaticamente.") % [book.rows.size(), book.dates.profiles], "Body", true))
	v.add_child(UIKit.label(I18n.t("Ativos segue a categoria do perfil do UFC. O Top 15 segue cada lista publicada, inclusive empates e atletas em outra categoria."), "Small", true))
	v.add_child(UIKit.kv(I18n.t("Voto da mídia"), book.dates.media))
	v.add_child(UIKit.kv(I18n.t("Ranking Meta"), book.dates.meta))
	v.add_child(UIKit.label(I18n.t("O UFC informa o cartel. Os quadradinhos mostram as últimas lutas, com a mais recente à direita: V verde é vitória, D vermelho é derrota e E cinza é empate. País, apelido e estilo usam a base do jogo. Os retratos são ilustrados ou fotos salvas no aparelho."), "Small", true))
	v.add_child(UIKit.button(I18n.t("Rankings em UFC.com.br"), "GhostButton", _link.bind("rankings")))
	v.add_child(UIKit.button(I18n.t("Fechar"), "TextButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _link(path: String) -> void:
	if OS.shell_open("https://www.ufc.com.br/" + path) != OK:
		UIManager.toast(I18n.t("Não foi possível abrir o site do UFC."))


func _redraw() -> void:
	UIKit.clear(results)
	hits = book.select(view, sex if view == "p4p" else div, table, query, order, event_date)
	if hits.is_empty():
		results.add_child(UIKit.state_block("empty", I18n.t("Nenhum atleta"), I18n.t("Altere a busca ou a categoria."), I18n.t("Limpar filtros"), _reset_filters))
		return
	if view == "next" and not career:
		_agenda()
		return
	var summary := UIKit.hbox(8)
	var tag := {"all":"Atletas", "top":Matchmaker.division_short(div), "champs":"Cinturões", "p4p":I18n.t("Peso por peso"),
		"archive":"Inativos e aposentados", "next":"Com luta marcada", "free":I18n.t("Para marcar"), "followed":"Equipe e seguidos", "medical":"Lesão ou suspensão"}
	var title := "%d  /  %s" % [hits.size(), I18n.t(tag[view])]
	if view == "top":
		title = "%s   /   %s" % [tag[view], Fmt.kg(float(DataDB.division(div).get("limit_kg",0)))]
	summary.add_child(_text(title, 21, UIColors.D_TEXT, true))
	if not career and view in ["top", "champs", "p4p"]:
		summary.add_child(_text(book.dates[table if view == "top" else "media"], 19, UIColors.D_MUTED, false))
	elif career and book.president and div != "":
		summary.add_child(UIKit.button(I18n.t("Gerir divisão"), "TextButton", UIManager.push.bind("org", {"div":div})))
	elif query != "" or div != "":
		summary.add_child(UIKit.button(I18n.t("Limpar"), "TextButton", _reset_filters))
	else:
		summary.add_child(_text("V   –   D   –   E", 18, UIColors.D_MUTED, false))
	results.add_child(summary)
	var lead: Dictionary = hits[0]
	var feature: bool = view in ["top", "p4p", "champs"] or (view == "all" and order == "rank" and lead.position == 0)
	if feature:
		var hero := UIKit.ink_link(func(v: VBoxContainer): _hero(v, lead), _open.bind(lead), 0)
		var tap := hero.find_children("*", "Button", true, false)
		if not tap.is_empty():
			tap[0].accessibility_name = " ".join([_badge(lead), lead.title, lead.record])
		results.add_child(hero)
	var offset := 1 if feature else 0
	if offset < hits.size():
		var page := Progressive.new()
		results.add_child(page)
		var grid := cards and view in ["all","free","followed","archive","medical","champs"]
		var list: Container = RosterKit.grid([]) if grid else UIKit.vbox(5)
		if grid and UILayout.is_landscape():
			(list as GridContainer).columns = 2
		page.start(scroll(), list, hits.size() - offset, func(container: Container, i: int):
			var hit: Dictionary = hits[i + offset]
			container.add_child(_tile(hit) if grid else _row(hit)))


func _open(r: Dictionary) -> void:
	if career:
		UIManager.push("fighter", {"id":int(r.key)})
	else:
		UIManager.push("ufc_roster", {"key":r.key, "book":book})


func _text(txt: String, px: int, tint: Color, expand: bool, heavy: bool = false) -> Label:
	var l := UIKit.label(txt)
	if heavy:
		l.add_theme_font_override(&"font", BrandLogo.font(870, 76))
		l.uppercase = true
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", tint)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.fit_font(l, 17)
	return l


func _portrait(r: Dictionary, px: int, zoom: float) -> Control:
	if career:
		return FightKit.cutout(world(), world().fighter(int(r.key)), px, false, zoom)
	return PublicPortrait.make(r, px, zoom, int(book.dates.year))


func _badge(r: Dictionary) -> String:
	if r.position == 0:
		return I18n.t("Campeã") if String(r.weight).begins_with("F") else I18n.t("Campeão")
	if r.get("interim",false):
		return I18n.t("Interina") if String(r.weight).begins_with("F") else I18n.t("Interino")
	return "#%d" % r.position if r.position < 999 else ""


## Palco do campeão (3.43): a placa entra sem bordas. Ocupa a direita do cartão inteira,
## cortada no centro sem esticar, e some em degradê contínuo para o preto à esquerda,
## em cima, embaixo e na borda direita. Um halo suave fica atrás da cabeça.
static var _fades := {}


static func _fade(vertical: bool, stops: PackedFloat32Array, alphas: PackedFloat32Array) -> GradientTexture2D:
	var key := "%s%s%s" % [vertical, stops, alphas]
	if _fades.has(key):
		return _fades[key]
	var g := Gradient.new()
	var colors := PackedColorArray()
	for a in alphas:
		colors.append(Color(0, 0, 0, a))
	g.offsets = stops
	g.colors = colors
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 1 if vertical else 256
	t.height = 256 if vertical else 1
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	_fades[key] = t
	return t


static func _stage_plate(art: Control, plate: Texture2D) -> void:
	var w := art.size.x
	var h := art.size.y
	var x0 := w * 0.34
	var dst := Rect2(x0, 0, w - x0, h)
	var tex := plate.get_size()
	var scale := maxf(dst.size.x / tex.x, dst.size.y / tex.y)
	var src_size := dst.size / scale
	var src := Rect2((tex - src_size) * Vector2(0.5, 0.42), src_size)
	art.draw_texture_rect_region(plate, dst, src, Color(0.86, 0.84, 0.8))
	# Luz quente atrás da cabeça, sem bordas.
	var glow := Vector2(w - h * 0.42, h * 0.38)
	for i in 6:
		var t := float(i) / 5.0
		art.draw_circle(glow, h * (0.18 + t * 0.42), Color(1.0, 0.86, 0.55, 0.05 * (1.0 - t)))
	var steps := PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	art.draw_texture_rect(_fade(false, steps, PackedFloat32Array([1.0, 0.82, 0.32, 0.0])), Rect2(x0, 0, dst.size.x * 0.62, h), false)
	art.draw_texture_rect(_fade(false, PackedFloat32Array([0.0, 1.0]), PackedFloat32Array([0.0, 0.7])), Rect2(w - 26, 0, 26, h), false)
	art.draw_texture_rect(_fade(true, PackedFloat32Array([0.0, 1.0]), PackedFloat32Array([0.75, 0.0])), Rect2(x0, 0, dst.size.x, h * 0.24), false)
	art.draw_texture_rect(_fade(true, PackedFloat32Array([0.0, 1.0]), PackedFloat32Array([0.0, 0.85])), Rect2(x0, h * 0.7, dst.size.x, h * 0.3 + 1), false)


func _hero(v: VBoxContainer, r: Dictionary) -> void:
	var accent := GOLD if r.rank == 0 else UIColors.D_ACCENT
	var stage := MarginContainer.new()
	stage.custom_minimum_size.y = 209
	var art := Control.new()
	art.clip_contents = true
	var plate := UfcArt.gold() if r.rank == 0 else UfcArt.red()
	if plate != null:
		art.draw.connect(func(): _stage_plate(art, plate))
	else:
		Ringside.backdrop(art, accent, 244)
	var face := _portrait(r, 238, 1.1)
	face.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	face.offset_left = -224
	face.offset_right = 14
	face.offset_top = -219
	face.offset_bottom = 19
	art.add_child(face)
	stage.add_child(art)
	var lines := UIKit.vbox(0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var brand := UIKit.hbox(12)
	var logo := TextureRect.new()
	logo.texture = OrgMarks.ufc(true)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(76,32)
	brand.add_child(logo)
	var label := _badge(r)
	if view == "p4p":
		label += "  P4P"
	if label == "":
		label = _status(r)
	brand.add_child(_text(label, 23, accent, true, true))
	lines.add_child(brand)
	var title := String(r.title)
	var gap := title.rfind(" ")
	if gap > 0:
		lines.add_child(_text(title.left(gap), 29, UIColors.D_TEXT, true, true))
	lines.add_child(_text(title.substr(gap + 1), 53, Color.WHITE, true, true))
	lines.add_child(_text(Matchmaker.division_title(r.weight), 21, accent, true))
	var bottom := UIKit.hbox(12)
	if r.nation != "":
		bottom.add_child(UIKit.flag(r.nation,32))
	bottom.add_child(_text(r.record if r.record != "" else I18n.t("Cartel em revisão"), 24, Color.WHITE, true, true))
	lines.add_child(bottom)
	stage.add_child(UIKit.margin(lines,0,2,202,4))
	v.add_child(stage)


func _status(r: Dictionary) -> String:
	if career:
		if r.schedule != "":
			return GameWorld.fight_date_text(int(r.schedule),false)
		if r.medical:
			return I18n.t("Depto. médico")
		return I18n.t("Livre para marcar") if r.free else I18n.t("Indisponível")
	var labels := ["Ativo","Inativo","Aposentado"] if not String(r.div).begins_with("F") else ["Ativa","Inativa","Aposentada"]
	var index := ["ativo","inativo","aposentado"].find(r.bio.get("status",""))
	return I18n.t(labels[index]) if index >= 0 else I18n.t("Sem confirmação")


func _row(r: Dictionary) -> Control:
	var h := UIKit.hbox(12)
	var champ: bool = r.position == 0
	var badge := _badge(r)
	var left := UIKit.vbox(0)
	left.custom_minimum_size.x = 54
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var numeral := _text("C" if champ else (badge if badge != "" else "–"), 29, GOLD if champ else UIColors.D_MUTED, true, true)
	numeral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(numeral)
	if r.movement != "":
		var trend := _text(r.movement, 17, UIColors.D_RED if String(r.movement).begins_with("-") else UIColors.D_GREEN, false, true)
		trend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(trend)
	h.add_child(left)
	h.add_child(_portrait(r,82,1.14))
	var lines := UIKit.vbox(1)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(_text(r.title, 29, Color.WHITE, true, true))
	var detail := UIKit.hbox(8)
	if r.nation != "":
		detail.add_child(UIKit.flag(r.nation,26))
	var support := Matchmaker.division_short(r.weight)
	if view == "archive" or career:
		support += "  ·  " + _status(r)
	elif view == "top":
		support = r.country if r.country != "" else support
	detail.add_child(_text(support, 19, UIColors.D_MUTED, true))
	lines.add_child(detail)
	h.add_child(lines)
	var record := UIKit.vbox(4)
	record.alignment = BoxContainer.ALIGNMENT_CENTER
	record.add_child(_text(r.record if r.record != "" else "—", 24, GOLD if champ else UIColors.D_TEXT, false, true))
	if not career and not r.bio.get("ultimas",[]).is_empty():
		var form := UIKit.hbox(4)
		form.alignment = BoxContainer.ALIGNMENT_END
		var last: Array = r.bio.ultimas.duplicate()
		last.reverse()
		for fight: Dictionary in last:
			form.add_child(AthleteKit.result_square(String(fight.res), 22))
		record.add_child(form)
	h.add_child(record)
	var row := UIKit.tap_row(h, _open.bind(r))
	row.find_child("Tap", true, false).accessibility_name = " ".join([badge, r.title, support, r.record])
	return row


func _result_color(result: String) -> Color:
	return {"V":UIColors.D_GREEN, "D":UIColors.D_RED, "E":GOLD}.get(result, UIColors.D_DIM)


func _profile(c: VBoxContainer, r: Dictionary) -> void:
	var line := book._line(r,r.div,r.media.get(r.div,{}))
	c.add_child(UIKit.ink_card(func(v: VBoxContainer): _hero(v,line), 0))
	c.add_child(UIKit.button(I18n.t("Retrato e estatísticas"), "GhostButton", UIManager.push.bind("perfis_mma", {"key":r.key}), "user"))
	var shot := RealPhotos.path_for(String(r.entry.get("nome", "")), String(r.entry.get("sobrenome", ""))) if not r.entry.is_empty() else ""
	if shot != "" and FileAccess.file_exists(shot):
		c.add_child(UIKit.button(I18n.t("Ajustar recorte"), "GhostButton", _crop_photo.bind(r, shot), "user"))
	if r.nickname != "":
		c.add_child(_text("“%s”" % r.nickname, 26, GOLD, true))
	if r.entry.is_empty():
		c.add_child(UIKit.label(I18n.t("Somente no catálogo do UFC real."), "Small", true))
	if r.bio.has("cartel_divergente"):
		c.add_child(UIKit.label(I18n.t("O cartel e os resultados publicados divergem."), "Small", true))
	if r.country != "":
		c.add_child(UIKit.kv(I18n.t("País"),r.country))
	if r.record != "":
		c.add_child(UIKit.kv(I18n.t("Cartel informado pelo UFC"),r.record))
	for kind: String in ["media","meta","p4p"]:
		for weight: String in r[kind]:
			var pos := int(r[kind][weight].rank)
			var category := Matchmaker.division_short(weight) if kind != "p4p" else (I18n.t("Masculino") if weight == "M" else I18n.t("Feminino"))
			var tag := String({"media":I18n.t("Mídia"),"meta":I18n.t("Meta"),"p4p":"P4P"}[kind])
			var placing := (I18n.t("Campeã") if weight.begins_with("F") else I18n.t("Campeão")) if pos == 0 else "#%d" % pos
			c.add_child(UIKit.kv("%s  ·  %s" % [tag,category],placing, GOLD if pos == 0 else UIColors.D_TEXT))
	if r.schedule != "":
		c.add_child(UIKit.section_header(_fight_type(r.bio.proxima)))
		var pair: Array = book.upcoming[r.fight]
		var event_link := _link.bind("event/" + String(r.bio.proxima.evento))
		c.add_child(UIKit.menu_row("glove", r.bio.proxima.luta, Directory.stamp(r.schedule), event_link))
		for key: String in pair:
			if key != r.key:
				var opponent: Dictionary = book.rows[key]
				c.add_child(UIKit.button("Ver " + String(opponent.title), "GhostButton", _peer.bind(opponent)))
	var history: Array = r.bio.get("ultimas",[])
	if not history.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Últimos resultados")))
		for fight: Dictionary in history:
			var h := UIKit.hbox(14)
			h.add_child(UIKit.pill(String(fight.res),_result_color(fight.res),22))
			var details := UIKit.vbox(0)
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			details.add_child(_text(fight.rival, 26, Color.WHITE, true, true))
			var method := String(fight.get("metodo",""))
			if fight.has("round"):
				method += "  ·  R%d" % int(fight.round)
			if method != "":
				details.add_child(UIKit.label(method, "Small", true))
			h.add_child(details)
			h.add_child(_text(Directory.stamp(fight.data),19,UIColors.D_MUTED,false))
			c.add_child(UIKit.margin(h,6,5,6,5))
	var e: Dictionary = r.entry if not r.entry.is_empty() else r.bio
	if e.has("altura") or e.has("envergadura") or e.has("estilo") or e.has("idade"):
		c.add_child(UIKit.section_header(I18n.t("Dados do jogo") if not r.entry.is_empty() else I18n.t("Ficha do UFC")))
	if e.has("idade") and int(e.idade) > 0:
		c.add_child(UIKit.kv("Idade na publicação","%d anos" % int(e.idade)))
	for item: Array in [["altura","Altura"],["envergadura","Envergadura"]]:
		if float(e.get(item[0],0)) > 0:
			c.add_child(UIKit.kv(item[1], "%d cm" % roundi(float(e[item[0]]))))
	if e.has("estilo"):
		c.add_child(UIKit.kv(I18n.t("Estilo"),Styles.name(e.estilo)))
	if e.has("canhoto"):
		c.add_child(UIKit.kv(I18n.t("Base"),"Canhota" if e.canhoto else "Destra"))
	if e.get("academia","") != "":
		c.add_child(UIKit.kv(I18n.t("Equipe"), e.academia))
	if r.bio.has("ufc"):
		c.add_child(UIKit.button(I18n.t("Ficha em UFC.com.br"), "GhostButton", _link.bind("athlete/" + String(r.bio.ufc))))
	c.add_child(UIKit.button(I18n.t("Sobre os dados"), "TextButton", _about))


func _peer(r: Dictionary) -> void:
	UIManager.replace("ufc_roster", {"key":r.key, "book":book})


func _tile(r: Dictionary) -> Control:
	var lines := UIKit.vbox(3)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header := UIKit.hbox(6)
	if r.nation != "":
		header.add_child(UIKit.flag(r.nation,29))
	header.add_child(_text(_badge(r),22,GOLD if r.rank == 0 else UIColors.D_MUTED,true,true))
	header.add_child(_text(r.record,23,Color.WHITE,false,true))
	lines.add_child(header)
	var face := _portrait(r,154,1.08)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lines.add_child(face)
	var name_line := _text(r.title,29,Color.WHITE,true,true)
	name_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(name_line)
	var note := Matchmaker.division_short(r.div)
	if view == "next":
		note = r.country
	if career or view == "archive":
		note += "  ·  " + _status(r)
	var sub := _text(note,19,UIColors.D_MUTED,true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(sub)
	var card := UIKit.tap_row(lines,_open.bind(r),"Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.find_child("Tap",true,false).accessibility_name = " ".join([r.title,note,r.record])
	return card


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


func _agenda() -> void:
	var fights := book.bouts(hits)
	var count := Fmt.plural(fights.size(),"luta anunciada","lutas anunciadas")
	results.add_child(UIKit.section_header(count))
	var page := Progressive.new()
	results.add_child(page)
	page.start(scroll(),UIKit.vbox(12),fights.size(),func(list: Container, i: int):
		var pair: Array = fights[i]
		var a: Dictionary = pair[0]
		if i == 0 or fights[i-1][0].schedule != a.schedule:
			var event := String(a.bio.proxima.evento)
			var label := event.replace("-", " ").to_upper() if event.trim_prefix("ufc-").is_valid_int() else "Fight Night"
			list.add_child(UIKit.button("%s   /   %s" % [label,Directory.stamp(a.schedule)], "InkButton",_link.bind("event/" + event)))
		var group := UIKit.vbox(2)
		var fight: Dictionary = a.bio.proxima
		var note := Matchmaker.division_title(a.div)
		if fight.titulo != "" or int(fight.ordem) == 0:
			note = _fight_type(fight) + "  ·  " + note
		var top := _text(note,21,GOLD if fight.titulo != "" else UIColors.D_MUTED,true,true)
		top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(top)
		var sides := UIKit.hbox(8)
		for j in pair.size():
			if j > 0:
				sides.add_child(_text("VS",25,UIColors.D_ACCENT,false,true))
			sides.add_child(_tile(pair[j]))
		group.add_child(sides)
		list.add_child(group))
