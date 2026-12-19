extends BaseScreen
## Arquivo de referências com fontes externas. Uma luta da carreira não
## modifica o recorte e a consulta não cria lutadores no mundo aberto.
const Book := preload("res://scripts/systems/athlete_book.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const PublicPortrait := preload("res://scripts/ui/components/public_portrait.gd")
const ACCENTS := {"UFC":Color("#ff6265"), "PFL":Color("#65b6ff"), "ONE":Color("#f6cd78")}
## Oito comparações com os desenhos revisados a partir das referências enviadas.
const STUDIO := ["rose-namajunas", "valentina-shevchenko", "alex-pereira", "charles-oliveira",
	"ilia-topuria", "islam-makhachev", "alexa-grasso", "natalia-silva"]
const STANCES := {"Orthodox":"Destra", "Southpaw":"Canhota", "Switch":"Alternada"}
const TINT := Color("#a9b4c2")
var rows: Dictionary = {}
var league := "UFC"
var query := ""
var weight := ""
var results: VBoxContainer
var hits: Array = []
var accent: Color
var detail := "profile"


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	if ACCENTS.has(p.get("league", "")):
		league = p.league
	if p.get("visual", false) and p.get("key", "") in STUDIO:
		detail = "visual"
	if p.has("rows"):
		rows = p.rows


func _catalog() -> void:
	var directory := Directory.new()
	directory.published()
	var team := {}
	var categories: Dictionary = DataDB._load(RealWorld.BUNDLED).categorias
	for div: String in categories:
		for entry: Dictionary in categories[div]:
			if entry.has("pfl"):
				team[RealPhotos.slug(entry.nome, entry.sobrenome)] = [entry, div]
	var facts := Book.published()
	for key: String in facts:
		var bio: Dictionary = facts[key]
		var row: Dictionary
		if bio.liga == "UFC":
			row = directory.rows[key]
			row.category = Matchmaker.division_short(row.div)
		else:
			var pair: Array = team.get(key, [{}, ""])
			var e: Dictionary = pair[0]
			var nation := String(e.get("pais", ""))
			row = {"key":key, "title":bio.nome, "rank":999, "entry":e, "nation":nation, "div":pair[1],
				"country":bio.get("pais", DataDB.nation_name(nation) if nation != "" else ""), "category":bio.categoria,
				"search":e.get("apelido", "")}
		row.facts = bio
		row.tags = Directory.fold(" ".join([row.title, row.country, row.category, row.search, bio.get("equipe", ""), bio.get("cidade", "")]))
		rows[key] = row


func refresh() -> void:
	var c := reset()
	if MirrorWorld.is_mirror(world()):
		c.add_child(UIKit.button("Consultar elenco da AFC", "PrimaryButton", UIManager.replace.bind("ufc_roster", {"career":true})))
		return
	if rows.is_empty():
		_catalog()
	var row: Dictionary = rows.get(params.get("key", ""), {})
	if not row.is_empty():
		league = row.facts.liga
	accent = ACCENTS[league]
	screen_title = I18n.t("Perfis reais") if row.is_empty() else row.title
	screen_subtitle = ("UFC   /   PFL   /   ONE" if row.is_empty() else league + "   /   MMA")
	UIManager.refresh_chrome()
	if row.is_empty():
		_directory(c)
	else:
		_profile(c, row)


func _select(code: String) -> void:
	league = code
	weight = ""
	query = ""
	scroll_to_top()
	refresh()


func _filter(category: String) -> void:
	weight = category
	scroll_to_top()
	refresh()


func _directory(c: VBoxContainer) -> void:
	c.add_child(UIKit.button("Editar o Mundo Real", "GhostButton", UIManager.push.bind("world_editor", {"org":league.to_lower()}), "users"))
	c.add_child(UIKit.segment([["UFC","UFC"], ["PFL","PFL"], ["ONE","ONE"]], league, _select))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Nome, país ou equipe")
	field.accessibility_name = I18n.t("Buscar atleta")
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 64
	field.text = query
	field.add_theme_font_size_override(&"font_size", 23)
	field.text_changed.connect(_search)
	field.text_submitted.connect(func(_q: String): field.release_focus())
	c.add_child(field)
	var options := [["",I18n.t("Todos")]]
	if league == "UFC":
		options.append(["studio", I18n.t("Visual")])
	var seen := {}
	for row: Dictionary in rows.values():
		if row.facts.liga == league and not seen.has(row.category):
			seen[row.category] = true
			options.append([row.category, row.category])
	c.add_child(UIKit.scroll_tabs(options, weight, _filter))
	results = UIKit.vbox(7)
	c.add_child(results)
	_search(query)


func _search(q: String) -> void:
	query = q
	var terms := Directory.fold(q)
	UIKit.clear(results)
	hits = []
	for row: Dictionary in rows.values():
		var group: bool = row.key in STUDIO if weight == "studio" else weight == "" or weight == row.category
		if row.facts.liga == league and group and (terms == "" or terms in row.tags):
			hits.append(row)
	hits.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	var heading := UIKit.hbox(10)
	heading.add_child(_logo(83, 42))
	heading.add_child(_type("%d  %s" % [hits.size(), I18n.t("atletas")], 22, Color.WHITE, true))
	heading.add_child(UIKit.button(I18n.t("Baixar fotos"), "TextButton", func(): Portrait.request_photos(get_tree()), "user"))
	results.add_child(heading)
	if hits.is_empty():
		results.add_child(UIKit.button(I18n.t("Limpar filtros"), "GhostButton", _select.bind(league)))
		return
	var page := Progressive.new()
	results.add_child(page)
	var list: Container
	if content_width() > 924:
		var grid := GridContainer.new()
		grid.columns = 2
		list = grid
	else:
		list = UIKit.vbox(6)
	page.start(scroll(), list, hits.size(), func(parent: Container, i: int):
		parent.add_child(_item(hits[i])))


func _type(txt: String, px: int, tint: Color, strong := false, fill := true) -> Label:
	var l := UIKit.label(txt)
	l.add_theme_color_override(&"font_color", tint)
	l.add_theme_font_size_override(&"font_size", px)
	if strong:
		l.add_theme_font_override(&"font", BrandLogo.font(850, 78))
		l.uppercase = true
	if fill:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.fit_font(l, 16)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _logo(w: int, h: int) -> TextureRect:
	var mark := TextureRect.new()
	mark.texture = OrgMarks.ufc(true) if league == "UFC" else OrgMarks.league_texture(league.to_lower(), true)
	mark.custom_minimum_size = Vector2(w, h)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return mark


func _record(counts: Array) -> String:
	if counts.size() < 3:
		return "—"
	var core := "%d–%d–%d" % counts.slice(0,3)
	if counts.size() >= 4 and counts[3] > 0:
		core += "   %d NC" % int(counts[3])
	return core


func _item(row: Dictionary) -> Control:
	var h := UIKit.hbox(12)
	h.add_child(PublicPortrait.make(row, 84, 1.14, int(String(row.facts.consulta).left(4))))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	v.add_child(_type(row.title, 27, Color.WHITE, true))
	v.add_child(_type(row.category + ("   /   " + row.country if row.country != "" else ""), 19, TINT))
	h.add_child(_type(_record(row.facts.get("cartel", [])), 24, accent, true, false))
	var item := UIKit.tap_row(h, _open.bind(row.key))
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.find_child("Tap", true, false).accessibility_name = row.title
	return item


func _open(key: String) -> void:
	UIManager.push("perfis_mma", {"key":key, "rows":rows, "visual":weight == "studio"})


func _backdrop(art: Control) -> void:
	var s := art.size
	var at := Vector2(s.x - 143, s.y * 0.61)
	art.draw_rect(Rect2(Vector2.ZERO, s), Color("#0f151e"))
	if league == "ONE":
		art.draw_circle(at, 208, Color("#2d2212"))
		art.draw_circle(at, 130, Color("#523e23"))
		for radius in [124, 130, 160, 208]:
			art.draw_arc(at, radius, 0, TAU, 96, Color(accent, 0.4), 1.4, true)
	elif league == "PFL":
		art.draw_rect(Rect2(Vector2.ZERO,s), Color("#091c3d"))
		for i in 8:
			Ringside.slash(art, at.x - 112 + i * 24, 0, 10, s.y, Color(accent,0.25))
		Ringside.slash(art, at.x - 112, 0, 8, s.y, Color("#e6283d"))
	else:
		Ringside.slash(art, at.x - 40, 0, 212, s.y, Color("#8e1322"))
		Ringside.slash(art, at.x - 55, 0, 4, s.y, accent)
	art.draw_rect(Rect2(0, s.y - 5, 86, 5), accent)


func _hero(row: Dictionary) -> Control:
	var bio: Dictionary = row.facts
	var stage := MarginContainer.new()
	stage.custom_minimum_size.y = 307
	var art := Control.new()
	art.clip_contents = true
	art.draw.connect(_backdrop.bind(art))
	stage.add_child(art)
	var face := PublicPortrait.make(row, 313, 1.0, int(String(bio.consulta).left(4)))
	art.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	face.offset_left = -300
	face.offset_right = 13
	face.offset_top = -310
	face.offset_bottom = 3
	var v := UIKit.vbox(1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(UIKit.margin(v, 22, 11, 239, 13))
	v.add_child(_logo(107, 49))
	var parts := String(row.title).split(" ", false, 1)
	if parts.size() > 1:
		v.add_child(_type(parts[0], 30, TINT, true))
	v.add_child(_type(parts[-1], 52, Color.WHITE, true))
	v.add_child(_type(row.category + ("   /   " + row.country if row.country != "" else ""), 21, Color.WHITE))
	if bio.has("cartel"):
		v.add_child(_type(_record(bio.cartel), 41, accent, true))
		v.add_child(_type(I18n.t("MMA no ONE") if bio.has("escopo") else I18n.t("Cartel profissional"), 19, TINT))
	else:
		v.add_child(_type(I18n.t("Cartel divergente"), 19, TINT))
	return stage


func _breakdown(title: String, labels: Array, counts: Array) -> VBoxContainer:
	var root := UIKit.vbox(6)
	var total := int(counts[0] + counts[1] + counts[2])
	var colors := [accent, Color("#e2e9ef"), Color("#6d80a0")]
	root.add_child(_type(title, 22, Color.WHITE, true))
	var track := Control.new()
	track.custom_minimum_size.y = 14
	track.draw.connect(func():
		var x := 0.0
		for i in 3:
			var length := track.size.x * float(counts[i]) / maxi(total, 1)
			if length > 0:
				track.draw_rect(Rect2(x, 0, length, track.size.y), colors[i])
			x += length)
	root.add_child(track)
	var cols := UIKit.hbox(9)
	for i in 3:
		var col := UIKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var line := UIKit.hbox(6)
		var tick := ColorRect.new()
		tick.custom_minimum_size.x = 5
		tick.color = colors[i]
		line.add_child(tick)
		line.add_child(_type(str(int(counts[i])), 29, Color.WHITE, true))
		col.add_child(line)
		col.add_child(_type(I18n.t(labels[i]), 19, TINT))
		cols.add_child(col)
	root.add_child(cols)
	return root


func _pick(tab: String) -> void:
	detail = tab
	scroll_to_top()
	refresh()


func _profile(c: VBoxContainer, row: Dictionary) -> void:
	var bio: Dictionary = row.facts
	var top := UIKit.vbox(8)
	var data := UIKit.vbox(11)
	if content_width() >= 953:
		var columns := UIKit.hbox(19)
		top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		data.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(top)
		columns.add_child(data)
		c.add_child(columns)
	else:
		c.add_child(top)
		c.add_child(data)
	var study: bool = detail == "visual" and row.key in STUDIO
	top.add_child(_portraits(row) if study else _hero(row))
	var actions := UIKit.hbox(8)
	var photo := UIKit.button(I18n.t("Foto oficial"), "GhostButton", func(): Portrait.request_photos(get_tree(), null, row.key), "user")
	photo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(photo)
	var link := UIKit.button(I18n.t("Fonte") + "  ·  " + league, "GhostButton", _official.bind(bio), "globe")
	link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(link)
	top.add_child(actions)
	if bio.has("lutas"):
		var tabs := [["profile","Ficha"],["strikes","Golpes"],["ground","Grappling"]]
		if row.key in STUDIO:
			tabs.insert(1, ["visual","Visual"])
		data.add_child(UIKit.segment(tabs, detail, _pick))
	if study:
		_poses(data, row)
	elif detail == "profile" or not bio.has("lutas"):
		_basics(data, bio)
	else:
		_combat(data, bio)
	if study:
		return
	var footer := I18n.t("Consulta em %s") % Directory.stamp(bio.consulta)
	if bio.has("lutas"):
		footer += "   /   UFCStats " + I18n.t("até %s") % Directory.stamp(bio.ate)
		data.add_child(UIKit.button("UFCStats", "TextButton", _source.bind("http://ufcstats.com/fighter-details/" + String(bio.ufcstats)), "globe"))
	if bio.has("fonte_categoria"):
		data.add_child(UIKit.button(I18n.t("Última luta de MMA"), "TextButton", _source.bind(bio.fonte_categoria), "globe"))
	if bio.has("ufc") and bio.has("fonte"):
		data.add_child(UIKit.button(I18n.t("Medidas") + "   /   Tapology", "TextButton", _source.bind(bio.fonte), "globe"))
	data.add_child(_type(footer, 18, TINT))


func _basics(c: VBoxContainer, b: Dictionary) -> void:
	var tiles := []
	for item: Array in [["idade","Idade",""],["altura","Altura"," cm"],["envergadura","Envergadura"," cm"]]:
		if b.has(item[0]):
			tiles.append(UIKit.stat_tile(str(int(b[item[0]])) + item[2], I18n.t(item[1]), Color.WHITE))
	if not tiles.is_empty():
		c.add_child(UIKit.stat_grid(tiles, content_width()))
	if b.has("vitorias") and b.cartel[0] > 0:
		c.add_child(_breakdown(I18n.t("Vitórias no ONE" if b.has("escopo") else "Vitórias na carreira"), ["KO / TKO","Decisão","Finalização"], b.vitorias))
	if b.has("cartel_liga"):
		c.add_child(UIKit.kv(I18n.t("Cartel na PFL"), _record(b.cartel_liga), accent))
	if b.has("lutas"):
		c.add_child(UIKit.kv(I18n.t("Amostra UFCStats"), _record(b.cartel_ufc), accent))
	if b.has("media"):
		c.add_child(UIKit.kv(I18n.t("Duração média"), b.media))
	if b.has("base"):
		c.add_child(UIKit.kv(I18n.t("Guarda"), I18n.t(STANCES.get(b.base, b.base))))
	if b.has("estilo"):
		c.add_child(UIKit.kv(I18n.t("Estilo"), b.estilo))
	if b.has("equipe"):
		c.add_child(UIKit.kv(I18n.t("Equipe"), b.equipe))
	if b.has("cidade"):
		c.add_child(UIKit.kv(I18n.t("Origem"), b.cidade))
	if b.has("nascimento"):
		c.add_child(UIKit.kv(I18n.t("Nascimento"), Directory.stamp(b.nascimento)))
	if b.has("peso"):
		c.add_child(UIKit.kv(I18n.t("Peso de ficha"), str(b.peso).trim_suffix(".0").replace(".", ",") + " kg"))
	if b.has("perna"):
		c.add_child(UIKit.kv(I18n.t("Alcance da perna"), "%d cm" % b.perna))
	if b.has("estreia"):
		c.add_child(UIKit.kv(I18n.t("Estreia") + "   /   " + league, Directory.stamp(b.estreia)))


func _rate(value: float) -> String:
	return ("%.2f" % value).replace(".", ",")


func _combat(c: VBoxContainer, b: Dictionary) -> void:
	var punches := detail == "strikes"
	var count: Array = b.golpes if punches else b.quedas
	var subject := I18n.t("Golpes significativos" if punches else "Quedas")
	c.add_child(_type("%s    /    %d %s" % [subject, b.lutas, I18n.t("lutas" if b.lutas != 1 else "luta")], 25, accent, true))
	c.add_child(UIKit.kv(I18n.t("Acertos / tentativas"), "%d  /  %d" % count))
	for pair: Array in [["precisao" if punches else "prec_queda", "Precisão"], ["defesa" if punches else "def_queda", "Defesa"]]:
		if b.has(pair[0]):
			c.add_child(UIKit.kv(I18n.t(pair[1]), "%d%%" % b[pair[0]]))
			c.add_child(UIKit.bar(b[pair[0]], 100, accent if pair[1] == "Precisão" else TINT))
	if punches:
		c.add_child(UIKit.kv(I18n.t("Acertos / min"), _rate(b.slpm)))
		c.add_child(UIKit.kv(I18n.t("Absorvidos / min"), _rate(b.sapm)))
		c.add_child(UIKit.kv("Knockdowns", str(int(b.kd))))
		if count[0] > 0:
			c.add_child(_breakdown(I18n.t("Acertos por alvo"), ["Cabeça","Corpo","Pernas"], b.alvo))
			c.add_child(_breakdown(I18n.t("Acertos por posição"), ["Distância","Clinch","Chão"], b.posicao))
	else:
		c.add_child(UIKit.kv(I18n.t("Quedas / 15 min"), _rate(b.td15)))
		c.add_child(UIKit.kv(I18n.t("Tentativas de finalização"), str(int(b.sub))))
		c.add_child(UIKit.kv(I18n.t("Tentativas / 15 min"), _rate(b.sub15)))
		if b.has("controle") and b.segundos > 0:
			var avg := roundi(float(b.controle) / b.lutas)
			c.add_child(UIKit.kv(I18n.t("Controle médio"), "%d:%02d" % [floori(avg / 60.0), avg % 60]))
			c.add_child(UIKit.kv(I18n.t("Tempo em controle"), "%d%%" % roundi(100.0 * b.controle / b.segundos)))
			c.add_child(UIKit.bar(b.controle, b.segundos, accent))


func _official(bio: Dictionary) -> void:
	_source("https://www.ufc.com.br/athlete/" + String(bio.ufc) if bio.has("ufc") else bio.fonte)


func _source(url: String) -> void:
	for prefix: String in ["https://www.ufc.com.br/athlete/", "http://ufcstats.com/fighter-details/", "https://www.tapology.com/fightcenter/fighters/", "https://pflmma.com/", "https://www.onefc.com/"]:
		if url.begins_with(prefix):
			OS.shell_open(url)
			return


## Um par frontal e um par de corpo inteiro. Sem foto local, oferecemos o
## botão de download sem passar o desenho pela fotografia do atleta.
func _portraits(row: Dictionary) -> Control:
	var f := PublicPortrait.model(row)
	var spec := Portraits.spec_of(null, f)
	spec["age"] = int(row.facts.idade)
	for key: String in ["photo_path", "photo", "temp"]:
		spec.erase(key)
	var pair := UIKit.hbox(6)
	var px := clampi(int((content_width() - 12.0) * (0.24 if content_width() >= 953 else 0.5)), 165, 324)
	var empty := _type(I18n.t("Sem foto salva"), 20, TINT)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var photo := Portrait.for_slug(row.key, px, 1.0, empty)
	var drawing := Portrait.new().setup(spec, px)
	drawing.cutout = true
	for item: Array in [[photo, "Foto"], [drawing, "Retrato"]]:
		var col := UIKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var face: Control = item[0]
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(face)
		col.add_child(_caption(item[1]))
		pair.add_child(col)
	return pair


func _caption(text: String) -> Label:
	var caption := _type(I18n.t(text), 20, TINT, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return caption


func _poses(c: VBoxContainer, row: Dictionary) -> void:
	# Mundo de exibição isolado. Preserva a idade publicada sem tocar no save.
	var w := GameWorld.new()
	var f := PublicPortrait.model(row)
	f.birth_year = w.year() - int(row.facts.idade)
	f.birth_month = 1
	var body := BodyView.new()
	body.set_fighter(w, f)
	body.ref_cm = f.height_cm + 6
	var stance := Stance.new()
	stance.rig = Rig2D.from_fighter(w, f, 1.0)
	var pair := UIKit.hbox(6)
	for item: Array in [[body,"Corpo"], [stance,"Guarda"]]:
		var col := UIKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var panel: Control = item[0]
		panel.custom_minimum_size.y = clampf(content_width() * 0.82, 345.0, 522.0)
		col.add_child(panel)
		col.add_child(_caption(item[1]))
		pair.add_child(col)
	c.add_child(pair)
	var bio: Dictionary = row.facts
	c.add_child(UIKit.kv(I18n.t("Altura"), "%d cm" % bio.altura))
	c.add_child(UIKit.kv(I18n.t("Envergadura"), "%d cm" % bio.envergadura))


class Stance extends Control:
	var rig: Rig2D

	func _draw() -> void:
		rig.draw(self, size.x * 0.49, size.y * 0.975, minf(size.y / 9.65, size.x / 5.9))
