extends BaseScreen
## Combate: o site de MMA dentro do jogo (regras em Combate). Capa com a manchete da semana, todas
## as notícias, as matérias (com leitura), o peso por peso, as listas, as promessas, os
## aposentados e os bastidores. Os dois papéis abrem pelo Início.

const HATS := {"cinturao": "Cinturão", "resultado": "Resultado", "equipe": "Academia", "organizacao": "Liga", "aposentadoria": "Aposentadoria",
	"marco": "Marco", "olheiro": "Olheiro", "mercado": "Mercado", "rivalidade": "Rivalidade", "tv": "Contrato de TV", "premio": "Prêmios",
	"hall": "Hall da Fama", "categoria": "Categoria", "visual": "Visual", "meta": "Temporada", "apoio": "Cidade", "conquista": "Conquista",
	"noite": "A noite", "circuito": "Pelo mundo", "anuncio": "Luta marcada", "ranking": "Ranking", "baixa": "Fora da luta", "vida": "Vida", "liga": "Outras ligas", "dinheiro": "Dinheiro", "contrato": "Contrato",
	"antidoping": "Antidoping"}
const GOSSIP_HATS := {"fato": "Curiosidade", "fofoca": "Fofoca", "enquete": "Enquete"}
const TABS := [["capa", "Capa"], ["noticias", "Notícias"], ["redes", "Redes"], ["materias", "Matérias"], ["p4p", "Peso por peso"], ["ligas", "Outras ligas"],
	["listas", "Listas"], ["promessas", "Promessas"], ["aposentados", "Aposentados"], ["bastidores", "Bastidores"]]

var _tab := "capa"
var _fem := false
## Matéria aberta para leitura (vazia = as abas).
var _art: Dictionary = {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Combate"
	_tab = String(p.get("tab", "capa"))
	_art = p.get("art", {})


func refresh() -> void:
	var w := world()
	if w == null:
		return
	Combate.ensure(w)
	screen_subtitle = "Edição de %s" % GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	if not _art.is_empty():
		_reader(w, c, _art)
		return
	c.add_child(_masthead())
	c.add_child(UIKit.scroll_tabs(TABS, _tab, func(k: String):
		_tab = k
		scroll().scroll_vertical = 0
		refresh()))
	match _tab:
		"noticias":
			_news(w, c)
		"materias":
			_articles(w, c)
		"p4p":
			_p4p(w, c)
		"listas":
			_lists(w, c)
		"promessas":
			_prospects(w, c)
		"aposentados":
			_retired(w, c)
		"bastidores":
			_gossip(w, c)
		"redes":
			_social(w, c)
		"ligas":
			_leagues(w, c)
		_:
			_front(w, c)


## O logotipo do site: faixa preta com o nome em branco, pesado e comprimido, e a régua vermelha
## embaixo (cabeçalho de portal esportivo).
func _masthead() -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK if UIColors.light else Color("#000000")
	sb.set_content_margin_all(UITokens.S2)
	sb.content_margin_left = UITokens.S3
	sb.border_color = UIColors.L_RED
	sb.border_width_bottom = 6
	p.add_theme_stylebox_override(&"panel", sb)
	var h := UIKit.hbox(UITokens.S2)
	var tick := ColorRect.new()
	tick.color = UIColors.L_RED
	tick.custom_minimum_size = Vector2(14, 44)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tick)
	var logo := UIKit.label("COMBATE", "Display")
	logo.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	logo.add_theme_color_override(&"font_color", UIColors.ON_INK)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(logo)
	var ic := UIKit.icon_rect("news", 40, UIColors.ON_INK)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	p.add_child(h)
	return p


static func _open(a: Dictionary) -> void:
	UIManager.push("combate", {"art": a})


# --- Capa ------------------------------------------------------------------------------------

func _front(w: GameWorld, c: VBoxContainer) -> void:
	var ed := Combate.latest(w)
	var arts: Array = ed.get("a", [])
	if arts.is_empty():
		c.add_child(UIKit.state_block("empty", "Semana calma no mundo do MMA."))
	else:
		c.add_child(_headline(w, arts[0]))
		# Momento para mostrar: a capa da semana vira imagem (Moment).
		var share := UIKit.button("Salvar a capa", "GhostButton", func(): Moment.save(func() -> Control: return Moment.combate_cover(w), "combate"), "save")
		share.size_flags_horizontal = Control.SIZE_SHRINK_END
		c.add_child(share)
		# As outras da semana; semana com pouca matéria completa com as da edição anterior.
		var lst: Array = arts.slice(1)
		var eds := Combate.editions(w)
		if lst.size() < 4 and eds.size() >= 2:
			for a: Dictionary in (eds[eds.size() - 2] as Dictionary).get("a", []):
				if lst.size() >= 4:
					break
				lst.append(a)
		if not lst.is_empty():
			c.add_child(_top_list(w, lst))
	var news := _news_rows(w, 4)
	if not news.is_empty():
		c.add_child(UIKit.section_header("Últimas notícias", "Ver todas", func():
			_tab = "noticias"
			refresh()))
		c.add_child(UIKit.menu_group(news))
	var gs: Array = (ed.get("g", []) as Array).slice(0, 3)
	if not gs.is_empty():
		c.add_child(UIKit.section_header("Bastidores", "Ver todos", func():
			_tab = "bastidores"
			refresh()))
		c.add_child(UIKit.menu_group(gs.map(func(g: Dictionary) -> Control: return _gossip_row(w, g))))
	var top := Combate.p4p(w, false, 5)
	if not top.is_empty():
		c.add_child(UIKit.section_header("Peso por peso", "Ver lista", func():
			_tab = "p4p"
			refresh()))
		var prow: Array = []
		for i in top.size():
			prow.append(_rank_row(w, top[i], i, false))
		c.add_child(UIKit.menu_group(prow))
	columnize(c, 2, 2)


## A manchete: bloco preto de capa, com o encontro dos dois (ou o rosto), o tipo em vermelho, o
## título grande em caixa alta e a linha fina.
func _headline(w: GameWorld, a: Dictionary) -> Control:
	var p := UIKit.ink_card(func(card: VBoxContainer):
		var ids: Array = a.get("f", [])
		if ids.size() >= 2 and String(a["k"]) in ["resultado", "previa", "rivalidade", "memoria"] and w.fighter(int(ids[0])) != null and w.fighter(int(ids[1])) != null:
			card.add_child(FightKit.faceoff(w, w.fighter(int(ids[0])), w.fighter(int(ids[1])), 150, false))
		elif not ids.is_empty() and w.fighter(int(ids[0])) != null:
			var pr := FightKit.portrait(w, w.fighter(int(ids[0])), 190, FightKit.tone_of(w, w.fighter(int(ids[0]))))
			pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			card.add_child(pr)
		card.add_child(UIKit.colored(Combate.kind_name(String(a["k"])).to_upper(), Color("#FF4A4A"), "Kicker"))
		var t := UIKit.label(String(a["t"]), "Title", true)
		t.uppercase = true
		card.add_child(t)
		card.add_child(UIKit.label(String(a["l"]), "Muted", true)), UITokens.S2)
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.pressed.connect(func():
		Sfx.click()
		_open(a))
	UIKit.attach_row_overlay(p, tap)
	return p


## As outras matérias da capa: lista numerada em bloco preto, número branco em quadrado vermelho,
## o tipo em cinza e o título em caixa alta, com um fio vermelho entre uma e outra.
func _top_list(w: GameWorld, arts: Array) -> Control:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK if UIColors.light else UIColors.SURFACE
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	box.add_theme_stylebox_override(&"panel", sb)
	var v := UIKit.vbox(0)
	box.add_child(v)
	for i in arts.size():
		var a: Dictionary = arts[i]
		if i > 0:
			var line := ColorRect.new()
			line.color = UIColors.L_RED
			line.custom_minimum_size.y = 2
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(line)
		var h := UIKit.hbox(UITokens.S3)
		h.custom_minimum_size.y = 96
		var sq := PanelContainer.new()
		var sqs := StyleBoxFlat.new()
		sqs.bg_color = UIColors.L_RED
		sq.add_theme_stylebox_override(&"panel", sqs)
		sq.custom_minimum_size = Vector2(52, 60)
		sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var num := UIKit.label(str(i + 2), "Section")
		num.add_theme_color_override(&"font_color", Color.WHITE)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sq.add_child(num)
		h.add_child(sq)
		var tv := UIKit.vbox(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var k := UIKit.label(Combate.kind_name(String(a["k"])).to_upper(), "Caps")
		k.add_theme_color_override(&"font_color", Color("#B5B5B5"))
		tv.add_child(k)
		var t := UIKit.label(String(a["t"]), "H3", true)
		t.uppercase = true
		t.add_theme_color_override(&"font_color", Color.WHITE)
		t.add_theme_font_override(&"font", get_theme_font(&"font", &"Section"))
		t.add_theme_font_size_override(&"font_size", 25)
		tv.add_child(t)
		h.add_child(tv)
		var row := UIKit.tap_row(h, func(): _open(a))
		var clear := StyleBoxEmpty.new()
		clear.content_margin_top = 12
		clear.content_margin_bottom = 12
		row.add_theme_stylebox_override(&"panel", clear)
		v.add_child(row)
	return box


## Uma matéria em lista: rosto, tipo e quando, título.
static func article_row(w: GameWorld, a: Dictionary) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var ids: Array = a.get("f", [])
	if not ids.is_empty() and w.fighter(int(ids[0])) != null:
		var p := FightKit.portrait(w, w.fighter(int(ids[0])), 64)
		p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(p)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.colored("%s · %s" % [Combate.kind_name(String(a["k"])), w.weeks_from_now(int(a.get("wk", w.week)))], UIColors.ACCENT, "Caps"))
	v.add_child(UIKit.label(String(a["t"]), "H3", true))
	h.add_child(v)
	return UIKit.tap_row(h, func(): _open(a))


# --- Leitura de uma matéria ---------------------------------------------------------------------

func _reader(w: GameWorld, c: VBoxContainer, a: Dictionary) -> void:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.colored("%s · %s" % [Combate.kind_name(String(a["k"])), GameWorld.week_short(int(a.get("wk", w.week)))], UIColors.ACCENT, "Caps"))
	var rt := UIKit.label(String(a["t"]), "Title", true)
	rt.uppercase = true
	card.add_child(rt)
	var ids: Array = a.get("f", [])
	var fs: Array = []
	for id: Variant in ids:
		var f := w.fighter(int(id))
		if f != null:
			fs.append(f)
	if fs.size() >= 2 and String(a["k"]) in ["resultado", "previa", "rivalidade", "memoria"]:
		card.add_child(FightKit.faceoff(w, fs[0], fs[1], 150, false))
	elif not fs.is_empty():
		var pr := FightKit.portrait(w, fs[0], 160, FightKit.tone_of(w, fs[0]))
		pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.add_child(pr)
	card.add_child(UIKit.label(String(a["l"]), "H3", true))
	for p: String in a.get("p", []):
		if p.begins_with("\""):
			card.add_child(UIKit.colored(p, UIColors.ACCENT, "", true))
		else:
			card.add_child(UIKit.label(p, "", true))
	if a.has("poll") and fs.size() >= 2:
		card.add_child(UIKit.separator())
		card.add_child(UIKit.label("Enquete do Combate", "Caps"))
		var pa := int(a["poll"])
		card.add_child(UIKit.versus_row("", "%d%%" % pa, "%d%%" % (100 - pa), float(pa), float(100 - pa)))
	c.add_child(UIKit.card_panel(card))
	var rows: Array = []
	for f: Fighter in fs:
		var fid := f.id
		rows.append(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), w.rank_text(f)]))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))
	columnize(c, 1, 2)


# --- Notícias --------------------------------------------------------------------------------

func _news_rows(w: GameWorld, limit: int) -> Array:
	var rows: Array = []
	for i in range(w.news.size() - 1, -1, -1):
		if rows.size() >= limit:
			break
		rows.append(DashKit._news_row(w, w.news[i], HATS))
	return rows


func _news(w: GameWorld, c: VBoxContainer) -> void:
	if w.news.is_empty():
		c.add_child(UIKit.state_block("empty", "Semana calma no mundo do MMA."))
		return
	var wk := -1
	var rows: Array = []
	var n := 0
	for i in range(w.news.size() - 1, -1, -1):
		var it: Dictionary = w.news[i]
		if int(it["week"]) != wk:
			if not rows.is_empty():
				c.add_child(UIKit.menu_group(rows))
				rows = []
			wk = int(it["week"])
			c.add_child(UIKit.section_header("Semana de " + GameWorld.week_short(wk)))
		rows.append(DashKit._news_row(w, it, HATS))
		n += 1
		if n >= 80:
			break
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))


# --- Matérias --------------------------------------------------------------------------------

func _articles(w: GameWorld, c: VBoxContainer) -> void:
	var lst := Combate.articles(w)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "As matérias saem toda semana."))
		return
	c.add_child(UIKit.menu_group(lst.map(func(a: Dictionary) -> Control: return article_row(w, a))))


# --- Peso por peso ---------------------------------------------------------------------------

func _p4p(w: GameWorld, c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["m", "Masculino"], ["f", "Feminino"]], "f" if _fem else "m", func(k: String):
		_fem = k == "f"
		refresh()))
	var lst := Combate.p4p(w, _fem)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ranking em formação."))
		return
	var rows: Array = []
	for i in lst.size():
		rows.append(_rank_row(w, lst[i], i, _fem))
	c.add_child(UIKit.menu_group(rows))


## Linha do peso por peso: posição, rosto, nome, cartel e categoria, e a seta do mês.
func _rank_row(w: GameWorld, f: Fighter, i: int, fem: bool) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var num := UIKit.colored(str(i + 1), UIColors.TEXT if i < 3 else UIColors.DIM, "Big")
	num.add_theme_font_size_override(&"font_size", 44)
	num.custom_minimum_size.x = 48
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(num)
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UIKit.kicker(Matchmaker.division_name(f.division)))
	var n := UIKit.label(f.display_name(), "Section")
	n.uppercase = true
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(n)
	v.add_child(UIKit.label(f.record_text(), "Small"))
	h.add_child(v)
	var mv := Combate.p4p_move(w, fem, f, i)
	var mt := "Novo" if mv == 99 else ("▲%d" % mv if mv > 0 else ("▼%d" % -mv if mv < 0 else "–"))
	var mc := UIColors.ACCENT if mv == 99 else (UIColors.GREEN if mv > 0 else (UIColors.RED if mv < 0 else UIColors.MUTED))
	var ml := UIKit.colored(mt, mc, "Caps")
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ml)
	# O rosto à direita, grande, como nas páginas de ranking das ligas.
	h.add_child(FightKit.portrait(w, f, 84, FightKit.tone_of(w, f)))
	var fid := f.id
	return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))


# --- Listas ----------------------------------------------------------------------------------

func _lists(w: GameWorld, c: VBoxContainer) -> void:
	for l: Dictionary in Combate.lists(w):
		var rows: Array = l["rows"]
		if rows.is_empty():
			continue
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label(String(l["t"]), "Section"))
		for i in rows.size():
			card.add_child(_list_row(w, rows[i], i))
		c.add_child(UIKit.card_panel(card))
	columnize(c, 1, 2)


func _list_row(w: GameWorld, r: Array, i: int) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	h.custom_minimum_size.y = 64
	var num := UIKit.colored(str(i + 1), UIColors.ACCENT if i == 0 else UIColors.MUTED, "H3")
	num.custom_minimum_size.x = 28
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(num)
	var f: Fighter = r[0]
	if f != null:
		h.add_child(FightKit.portrait(w, f, 48))
	elif String(r[3]) != "":
		var fl := UIKit.flag(String(r[3]), 40)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(fl)
	var n := UIKit.label(String(r[1]), "H3")
	if f != null:
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(n)
	var val := UIKit.label(String(r[2]), "Small")
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(val)
	if f == null:
		return h
	var fid := f.id
	return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))


# --- Promessas e aposentados ----------------------------------------------------------------

func _prospects(w: GameWorld, c: VBoxContainer) -> void:
	var lst := Combate.prospects(w)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhuma promessa no radar."))
		return
	var rows: Array = []
	for f: Fighter in lst:
		var fid := f.id
		var rec := f.record_text() if f.is_pro() and f.fights() > 0 else "Amador %d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]
		var stars := StarsView.new()
		stars.star_size = 18.0
		stars.stars = clampf(round((Combate.grade(f) - 50.0) / 10.0 * 2.0) / 2.0, 1.0, 5.0)
		stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rows.append(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [Fmt.plural(w.age_of(f), "ano", "anos"), rec], Color(0, 0, 0, 0), "", stars))
	c.add_child(UIKit.menu_group(rows))


func _retired(w: GameWorld, c: VBoxContainer) -> void:
	var lst := Combate.retirees(w).slice(0, 30)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém de nome pendurou as luvas ainda."))
		return
	var rows: Array = []
	for f: Fighter in lst:
		var fid := f.id
		var hall := Legacy.in_hall(w, f.id)
		rows.append(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), GameWorld.week_short(f.retired_week)], Color(0, 0, 0, 0), "", null, "Hall da Fama" if hall else "", UIColors.GOLD))
	c.add_child(UIKit.menu_group(rows))


# --- Bastidores ------------------------------------------------------------------------------

func _gossip(w: GameWorld, c: VBoxContainer) -> void:
	var ed := Combate.editions(w)
	var any := false
	for i in range(ed.size() - 1, maxi(-1, ed.size() - 5), -1):
		var e: Dictionary = ed[i]
		var gs: Array = e.get("g", [])
		if gs.is_empty():
			continue
		any = true
		c.add_child(UIKit.section_header("Semana de " + GameWorld.week_short(int(e["wk"]))))
		c.add_child(UIKit.menu_group(gs.map(func(g: Dictionary) -> Control: return _gossip_row(w, g))))
	if not any:
		c.add_child(UIKit.state_block("empty", "Semana calma no mundo do MMA."))


func _gossip_row(w: GameWorld, g: Dictionary) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var ids: Array = g.get("f", [])
	for id: Variant in ids.slice(0, 2):
		var f := w.fighter(int(id))
		if f != null:
			var p := FightKit.portrait(w, f, 56)
			p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(p)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var k := String(g.get("k", "fato"))
	v.add_child(UIKit.colored(String(GOSSIP_HATS.get(k, "Curiosidade")), UIColors.GOLD if k == "fato" else (UIColors.ORANGE if k == "fofoca" else UIColors.BLUE), "Caps"))
	v.add_child(UIKit.label(String(g["t"]), "", true))
	h.add_child(v)
	var cb := Callable()
	if not ids.is_empty():
		var fid := int(ids[0])
		cb = func(): UIManager.push("fighter", {"id": fid})
	return UIKit.tap_row(h, cb)


# --- Redes (1.56.0) --------------------------------------------------------------------------

## O que os atletas postaram, das últimas semanas para trás (ver Social).
func _social(w: GameWorld, c: VBoxContainer) -> void:
	var lst: Array = Social.feed(w).duplicate()
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém postou nada que valesse a pena ainda."))
		return
	lst.reverse()
	var wk := -1
	var rows: Array = []
	for p: Dictionary in lst.slice(0, 60):
		if w.fighter(int(p["f"])) == null:
			continue
		if int(p["wk"]) != wk:
			if not rows.is_empty():
				c.add_child(UIKit.menu_group(rows))
				rows = []
			wk = int(p["wk"])
			c.add_child(UIKit.section_header("Semana de " + GameWorld.week_short(wk)))
		rows.append(_post_row(w, p))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))


func _post_row(w: GameWorld, p: Dictionary) -> PanelContainer:
	var f := w.fighter(int(p["f"]))
	var h := UIKit.hbox(UITokens.S2)
	var pr := FightKit.portrait(w, f, 56)
	pr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(pr)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIKit.hbox(6)
	var nm := UIKit.label(f.display_name(), "H3")
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var k := String(p.get("k", ""))
	var col := UIColors.BLUE
	match k:
		"provoca", "resposta":
			col = UIColors.RED
		"polemica":
			col = UIColors.ORANGE
		"vitoria":
			col = UIColors.GREEN
		"derrota":
			col = UIColors.MUTED
		"publi":
			col = UIColors.GOLD
	top.add_child(UIKit.colored(String(Social.KIND_NAMES.get(k, "Post")), col, "Caps"))
	v.add_child(top)
	var hd := UIKit.colored("%s · %s seguidores" % [Social.handle(f), Social.followers_text(f)], UIColors.MUTED, "Small")
	hd.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(hd)
	var t := UIKit.label(String(p["t"]), "", true)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(t)
	v.add_child(UIKit.colored("%s curtidas" % Fmt.thousands(int(p.get("lk", 0))), UIColors.MUTED, "Small"))
	h.add_child(v)
	var fid := f.id
	return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))


# --- Outras ligas (1.56.0) -------------------------------------------------------------------

## As ligas rivais do UFC: marca, ficha, campeões e, na VFL, como anda a temporada (ver Leagues).
func _leagues(w: GameWorld, c: VBoxContainer) -> void:
	if int(w.leagues.get("v", 0)) < Leagues.VERSION:
		c.add_child(UIKit.state_block("empty", "As outras ligas aparecem na próxima semana."))
		if RealWorld.is_real(w):
			_real_orgs(c)
		return
	for o: String in Leagues.KINDS:
		var od := Leagues.spec(w, o)
		var card := UIKit.card("Card", UITokens.S1)
		var h := UIKit.hbox(UITokens.S2)
		var ident := Promotions.ident_of_name(w, Leagues.short_of(o) + " 1")
		h.add_child(OrgBadge.make(ident, 56))
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := UIKit.label(Leagues.name_of(o), "H3", true)
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tv.add_child(nm)
		tv.add_child(UIKit.label("Desde %d · %s · %s" % [int(od["desde"]), String(od["sede"]), String(od["lema"])], "Small", true))
		h.add_child(tv)
		card.add_child(h)
		var ros := Leagues.roster(w, o)
		card.add_child(UIKit.kv("Elenco", Fmt.plural(ros.size(), "atleta", "atletas")))
		var next := _next_league_event(w, o)
		if next != null:
			var line := Leagues.event_line(w, next)
			card.add_child(UIKit.kv("Próxima noite", "%s · %s%s" % [next.name, GameWorld.week_short(next.week), (" · " + line) if line != "" else ""]))
		c.add_child(UIKit.card_panel(card))
		var rows: Array = []
		for div: String in od["divs"]:
			var ch := Leagues.champion(w, o, div)
			if ch == null:
				continue
			var cid := ch.id
			var label := ("Campeã" if ch.is_female() else "Campeão") + (" da temporada" if o == "vfl" else "")
			rows.append(FightKit.fighter_row(w, ch, func(): UIManager.push("fighter", {"id": cid}), "%s · %s · %s" % [Matchmaker.division_name(div), label, ch.record_text()]))
		if not rows.is_empty():
			c.add_child(UIKit.section_header("Campeões da %s" % Leagues.short_of(o)))
			c.add_child(UIKit.menu_group(rows))
		if o == "vfl":
			_vfl_season(w, c)
	if RealWorld.is_real(w):
		_real_orgs(c)


## Mundo real: as organizações que fizeram a história do MMA fora do UFC (History, "outras").
func _real_orgs(c: VBoxContainer) -> void:
	var lst: Array = History.doc().get("outras", [])
	if lst.is_empty():
		return
	c.add_child(UIKit.section_header("Na história"))
	for it: Dictionary in lst:
		var card := UIKit.card("Card", UITokens.S1)
		var nm := UIKit.label(String(it.get("nome", "")), "H3", true)
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(nm)
		var ate: Variant = it.get("ate")
		var span := "Desde %d" % int(it.get("de", 0)) if ate == null else "%d a %d" % [int(it.get("de", 0)), int(ate)]
		card.add_child(UIKit.colored("%s · %s" % [span, String(it.get("pais", ""))], UIColors.MUTED, "Small"))
		var tx := UIKit.label(String(it.get("texto", "")), "", true)
		tx.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(tx)
		for ln: Variant in it.get("campeoes", []):
			var l := UIKit.label(String(ln), "Small", true)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			card.add_child(l)
		c.add_child(UIKit.card_panel(card))


func _next_league_event(w: GameWorld, o: String) -> FightEvent:
	var best: FightEvent = null
	for e: FightEvent in w.events.values():
		if e.kind == o and e.week >= w.week and not e.done and (best == null or e.week < best.week):
			best = e
	return best


func _vfl_season(w: GameWorld, c: VBoxContainer) -> void:
	var s := Leagues.season(w)
	var b: Dictionary = s.get("b", {})
	if b.is_empty():
		return
	c.add_child(UIKit.section_header("Temporada %d da %s" % [int(s.get("y", w.year())), Leagues.short_of("vfl")]))
	var rows: Array = []
	for div: String in b:
		var br: Dictionary = b[div]
		var alive := Leagues._alive(br)
		var st := "Final" if br.has("f") else ("Semifinais" if br.has("sf") else ("Quartas" if br.has("qf") else "Classificados"))
		var ch := w.fighter(int(br.get("ch", -1)))
		var names: Array = []
		if ch != null:
			names.append(ch.short_name())
			st = "Campeão" if not ch.is_female() else "Campeã"
		else:
			for fid: Variant in alive.slice(0, 8):
				var x := w.fighter(int(fid))
				if x != null:
					names.append(x.short_name())
		var v := UIKit.vbox(2)
		v.add_child(UIKit.colored("%s · %s" % [Matchmaker.division_name(div), st], UIColors.ACCENT, "Caps"))
		var nl := UIKit.label(", ".join(names), "", true)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(nl)
		rows.append(UIKit.tap_row(v, Callable()))
	c.add_child(UIKit.menu_group(rows))
