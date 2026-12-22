extends BaseScreen
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
## Combate: o site de MMA dentro do jogo (regras em Combate). Capa com a manchete da semana, todas
## as notícias, as matérias (com leitura), o peso por peso, as listas, as promessas, os
## aposentados e os bastidores. Os dois papéis abrem pelo Início.

const Reel := preload("res://scripts/systems/fight_reel.gd")
const HATS := {"carreira": "Perfil da semana", "coletiva": "Coletiva", "perfil": "Perfil", "cinturao": "Cinturão", "resultado": "Resultado", "equipe": "Academia", "organizacao": "Liga", "aposentadoria": "Aposentadoria",
	"marco": "Marco", "olheiro": "Olheiro", "mercado": "Mercado", "rivalidade": "Rivalidade", "tv": "Contrato de TV", "premio": "Prêmios",
	"hall": "Hall da Fama", "categoria": "Categoria", "visual": "Visual", "meta": "Temporada", "apoio": "Cidade", "conquista": "Conquista",
	"noite": "A noite", "circuito": "Pelo mundo", "anuncio": "Luta marcada", "ranking": "Ranking", "baixa": "Fora da luta", "vida": "Vida", "liga": "Outras ligas", "dinheiro": "Dinheiro", "contrato": "Contrato",
	"antidoping": "Antidoping"}
const GOSSIP_HATS := {"fato": "Curiosidade", "fofoca": "Fofoca", "enquete": "Enquete"}
const TABS := [["capa", "Capa"], ["noticias", "Notícias"], ["redes", "Redes"], ["materias", "Matérias"], ["p4p", "Peso por peso"], ["ligas", "Outras ligas"],
	["listas", "Listas"], ["promessas", "Promessas"], ["aposentados", "Aposentados"], ["bastidores", "Bastidores"]]

var _tab := "capa"
var _news_mode := "todas"
var _news_count := 20
var _feed_mode := "todas"
var _feed_count := 12
var _bout_filter := -1
var _fem := false
## Matéria aberta para leitura (vazia = as abas).
var _art: Dictionary = {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Combate"
	_tab = String(p.get("tab", "capa"))
	_bout_filter = int(p.get("bout", -1))
	_feed_mode = String(p.get("mode", "todas"))
	_art = p.get("art", {})


func refresh() -> void:
	var w := world()
	if w == null:
		return
	Combate.ensure(w)
	screen_subtitle = (I18n.t("Simulação · %s") if RealWorld.is_real(w) else I18n.t("Edição de %s")) % GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	if not _art.is_empty():
		_reader(w, c, _art)
		return
	if _tab not in ["noticias", "redes"]:
		c.add_child(_masthead())
	c.add_child(UIKit.scroll_tabs(TABS, _tab, func(k: String):
		_tab = k
		_bout_filter = -1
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


## O nome do portal e o acesso à TV dividem a faixa preta.
func _masthead() -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK if UIColors.light else Color("#000000")
	sb.set_content_margin_all(UITokens.S2)
	sb.content_margin_left = UITokens.S3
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
	var watch := UIKit.button("CagePulse TV", "TextButton", func(): UIManager.push("highlights"), "play")
	watch.add_theme_color_override(&"font_color", UIColors.ON_INK)
	watch.add_theme_color_override(&"icon_normal_color", UIColors.INK_ACCENT)
	UIKit.fit_font(logo, UITokens.F_SECTION)
	h.add_child(watch)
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
	c.add_child(UIKit.section_header("Perfis", "Destaques do mundo", UIManager.push.bind("rankings", {"spotlight": true})))
	var profiles := _news_rows(w, 2, true)
	if not profiles.is_empty():
		c.add_child(UIKit.menu_group(profiles))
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
		if ids.size() >= 2 and String(a["k"]) in ["resultado", "previa", "rivalidade", "memoria", "analise"] and w.fighter(int(ids[0])) != null and w.fighter(int(ids[1])) != null:
			card.add_child(FightKit.faceoff(w, w.fighter(int(ids[0])), w.fighter(int(ids[1])), 150, false))
		elif not ids.is_empty() and w.fighter(int(ids[0])) != null:
			# 3.36: o rosto recortado num palco de capa (holofote e grade), do peito para cima e
			# encostado na beira de baixo, como a foto de capa de site de luta; sem moldura.
			var px := 250
			var stage := Control.new()
			stage.custom_minimum_size = Vector2(0, 220)
			stage.clip_contents = true
			stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Ringside.backdrop(stage, UIColors.L_RED, px)
			var bust := FightKit.cutout(w, w.fighter(int(ids[0])), px, false, 1.1)
			bust.anchor_left = 0.5
			bust.anchor_right = 0.5
			bust.anchor_top = 1.0
			bust.anchor_bottom = 1.0
			bust.offset_left = -px * 0.5
			bust.offset_right = px * 0.5
			bust.offset_top = -px + 6
			bust.offset_bottom = 6
			stage.add_child(bust)
			card.add_child(stage)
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
## o tipo em cinza e o título em caixa alta.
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
			line.color = UIColors.INK_LINE
			line.custom_minimum_size.y = 1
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
	if fs.size() >= 2 and String(a["k"]) in ["resultado", "previa", "rivalidade", "memoria", "analise"]:
		card.add_child(FightKit.faceoff(w, fs[0], fs[1], 150, false))
	elif not fs.is_empty():
		var pr := FightKit.portrait(w, fs[0], 160, FightKit.tone_of(w, fs[0]))
		pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.add_child(pr)
	card.add_child(UIKit.label(String(a["l"]), "H3", true))
	for p: String in a.get("p", []):
		if p.begins_with("\"") or p.begins_with("“"):
			card.add_child(UIKit.colored(p, UIColors.ACCENT, "", true))
		else:
			card.add_child(UIKit.label(p, "", true))
	if a.has("poll") and fs.size() >= 2:
		card.add_child(UIKit.separator())
		card.add_child(UIKit.label("Enquete do Combate", "Caps"))
		var pa := int(a["poll"])
		card.add_child(UIKit.versus_row("", "%d%%" % pa, "%d%%" % (100 - pa), float(pa), float(100 - pa)))
	c.add_child(UIKit.card_panel(card))
	_coverage(w, c, w.bout(int(a.get("bout", -1))), true)
	var rows: Array = []
	for f: Fighter in fs:
		var fid := f.id
		rows.append(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), w.rank_text(f)]))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))
	columnize(c, 1, 2)


# --- Notícias --------------------------------------------------------------------------------

func _news_rows(w: GameWorld, limit: int, profiles := false) -> Array:
	var rows: Array = []
	for i in range(w.news.size() - 1, -1, -1):
		if rows.size() >= limit:
			break
		var item: Dictionary = w.news[i]
		if (item.get("kind", "") == "carreira") != profiles or (profiles and w.week - int(item.week) > 12):
			continue
		rows.append(DashKit._news_row(w, item, HATS, true))
	return rows


## Notícias e posts compartilham a mesma lista de atletas acompanhados.
func _news(w: GameWorld, c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["todas", "Últimas"], ["seguindo", "Seguindo"], ["lutas", "Lutas"], ["mercado", "Mercado"]], _news_mode, func(k: String):
		_news_mode = k
		_news_count = 20
		scroll().scroll_vertical = 0
		refresh()))
	var news: Array = []
	for i in range(w.news.size() - 1, -1, -1):
		var item: Dictionary = w.news[i]
		var kind := String(item.get("kind", ""))
		if _news_mode == "seguindo" and not (item.get("fighters", []) as Array).any(func(id):
			var f := w.fighter(int(id))
			return w.is_followed(f) or w.is_user_fighter(f)):
			continue
		if _news_mode == "lutas" and kind not in ["coletiva", "cinturao", "resultado", "noite", "circuito", "anuncio", "baixa", "ranking", "rivalidade", "premio"]:
			continue
		if _news_mode == "mercado" and kind not in ["mercado", "liga", "dinheiro", "contrato", "tv", "organizacao", "equipe", "aposentadoria"]:
			continue
		news.append(item)
	if _news_mode == "todas":
		var arts := Combate.articles(w)
		for a: Dictionary in arts:
			if int(a.get("wk", -1)) < w.week - 1:
				break
			if a.has("bout"):
				c.add_child(_story_lead(w, a))
				break
	if news.is_empty():
		var msg := I18n.t("Sem notícias dos atletas que você segue ou da sua equipe.") if _news_mode == "seguindo" else I18n.t("Ainda não há notícias nesta seção.")
		c.add_child(UIKit.state_block("empty", msg))
		return
	var wk := -1
	var rows: Array = []
	for it: Dictionary in news.slice(0, _news_count):
		if int(it["week"]) != wk:
			if not rows.is_empty():
				c.add_child(UIKit.menu_group(rows))
				rows = []
			wk = int(it["week"])
			c.add_child(UIKit.section_header(GameWorld.week_short(wk)))
		rows.append(DashKit._news_row(w, it, HATS, true))
	if not rows.is_empty():
		c.add_child(UIKit.menu_group(rows))
	if news.size() > _news_count:
		c.add_child(UIKit.button(I18n.t("Notícias anteriores"), "GhostButton", func():
			_news_count += 20
			refresh()))


func _story_lead(w: GameWorld, a: Dictionary) -> Control:
	var p := UIKit.ink_card(func(card: VBoxContainer):
		var k := I18n.t("Em destaque") + "   /   " + String(a.get("ev", Combate.kind_name(String(a.k))))
		card.add_child(UIKit.colored(k.to_upper(), UIColors.ON_INK, "Caps", true))
		var h := UIKit.hbox(UITokens.S2)
		var ids: Array = a.get("f", [])
		if ids.size() >= 2:
			var f := w.fighter(int(ids[0]))
			var o := w.fighter(int(ids[1]))
			if f != null and o != null:
				var faces := FightKit.faceoff(w, f, o, 80, false)
				faces.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				faces.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				h.add_child(faces)
		var headline := UIKit.label(String(a.t), "Section", true)
		headline.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(headline)
		var arrow := UIKit.icon_rect("forward", 24, UIColors.ON_INK)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(arrow)
		card.add_child(h), UITokens.S2)
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.pressed.connect(func(): _open(a))
	UIKit.attach_row_overlay(p, tap)
	return p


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

## Redes. O atleta dá acesso à ficha e a discussão abre a cobertura da luta.
func _social(w: GameWorld, c: VBoxContainer) -> void:
	if _bout_filter >= 0:
		var b := w.bout(_bout_filter)
		var a := w.fighter(b.a) if b != null else null
		var o := w.fighter(b.b) if b != null else null
		var title := I18n.t("Repercussão") if a == null or o == null else "%s vs %s" % [a.short_name(), o.short_name()]
		c.add_child(UIKit.section_header(title, I18n.t("Ver tudo"), func():
			_bout_filter = -1
			_feed_mode = "todas"
			scroll().scroll_vertical = 0
			refresh()))
	else:
		c.add_child(UIKit.segment([["todas", "Recentes"], ["alta", "Em alta"], ["seguindo", "Seguindo"]], _feed_mode, func(k: String):
			_feed_mode = k
			_feed_count = 12
			scroll().scroll_vertical = 0
			refresh()))
		_desk(w, c)
	if _bout_filter >= 0:
		_coverage(w, c, w.bout(_bout_filter), false)
	var rows := Social.timeline(w, _feed_mode, _bout_filter)
	if rows.is_empty():
		var msg := I18n.t("Siga atletas pela estrela ao lado do nome. As publicações e menções da equipe também aparecem aqui.") if _feed_mode == "seguindo" else I18n.t("Nenhuma publicação neste período.")
		c.add_child(UIKit.state_block("empty", msg))
		return
	var wk := -1
	for i in mini(_feed_count, rows.size()):
		var p: Dictionary = rows[i]
		if _feed_mode != "alta" and int(p.wk) != wk:
			wk = int(p.wk)
			c.add_child(UIKit.section_header(GameWorld.week_short(wk)))
		c.add_child(_post_row(w, p, i == 0 and _feed_mode == "alta"))
	if rows.size() > _feed_count:
		c.add_child(UIKit.button(I18n.t("Mais publicações"), "GhostButton", func():
			_feed_count += 12
			refresh()))


func _desk(w: GameWorld, c: VBoxContainer) -> void:
	if w.is_president():
		return
	for d: Dictionary in w.decisions:
		if d.k != "crise" or not w.is_user_fighter(w.fighter(int(d.f))):
			continue
		var id := int(d.id)
		c.add_child(UIKit.menu_group([UIKit.menu_row("bell", String(d.t), Decisions.due_text(w, d), func(): DecisionSheet.open(w, id, refresh))]))
	var roster := w.user_fighters().filter(func(f: Fighter): return f.is_pro())
	if roster.is_empty():
		return
	var ready := roster.filter(func(f: Fighter): return Social.can_publish(w, f))
	if not ready.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Assessoria"), I18n.t("Publicar pela equipe"), func():
			if ready.size() == 1:
				_compose(w, ready[0])
				return
			var v := UIKit.vbox(UITokens.S2)
			v.custom_minimum_size.x = 540
			v.add_child(UIKit.label(I18n.t("Quem vai falar?"), "Section"))
			for f: Fighter in ready:
				v.add_child(FightKit.fighter_row(w, f, func():
					UIManager.close_modal()
					_compose(w, f), I18n.t("%s seguidores") % Social.followers_text(f)))
			UIManager.show_modal(v, true)))
	elif int(w.site.get("team_post", -1)) == w.week:
		c.add_child(UIKit.colored(I18n.t("A equipe já publicou nesta semana."), UIColors.MUTED, "Small", true))
	else:
		var next := 999
		for f: Fighter in roster:
			if Decisions.find(w, "crise", f.id).is_empty():
				next = mini(next, int(f.social.get("campaign", -999)) + Social.CAMPAIGN_GAP - w.week)
		if next > 0 and next < 999:
			c.add_child(UIKit.colored(I18n.t("Próxima publicação da equipe em %s.") % GameWorld.week_short(w.week + next), UIColors.MUTED, "Small", true))


func _compose(w: GameWorld, f: Fighter) -> void:
	var options := Social.pitches(w, f)
	if options.is_empty():
		refresh()
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(I18n.t("Publicar pela equipe"), "Section"))
	v.add_child(_author(w, f, false))
	v.add_child(UIKit.label(Persona.mic_advice(f), "Body", true))
	v.add_child(UIKit.colored(I18n.t("Uma publicação por semana. Cada atleta espera quatro semanas para publicar de novo."), UIColors.MUTED, "Small", true))
	for option: Dictionary in options:
		var choice := option
		var lines := UIKit.vbox(6)
		lines.add_child(UIKit.label(String(choice.title), "H3", true))
		lines.add_child(PressKit.quote(String(choice.quote), "Body"))
		lines.add_child(UIKit.colored(String(choice.tag), UIColors.ORANGE if int(choice.fit) < 0 else UIColors.GREEN, "Small", true))
		v.add_child(UIKit.tap_row(lines, func():
			var post := Social.publish(w, f, String(choice.k), int(choice.get("target", -1)))
			UIManager.close_modal()
			if post.is_empty():
				refresh()
				return
			GameManager.save_now()
			_feed_mode = "todas"
			scroll().scroll_vertical = 0
			refresh()
			UIManager.toast(I18n.t("Publicação no ar.")), "CardFlat"))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", func(): UIManager.close_modal()))
	UIManager.show_modal(v, true)


func _author(w: GameWorld, f: Fighter, interactive: bool = true) -> Control:
	var body := UIKit.hbox(UITokens.S2)
	var pic := FightKit.portrait(w, f, 68, FightKit.tone_of(w, f))
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(pic)
	var labels := UIKit.vbox(0)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_tag := UIKit.fit_font(UIKit.label(f.display_name(), "H3"), 18)
	name_tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	labels.add_child(name_tag)
	var who := I18n.t("%s · %s seguidores") % [Social.handle(f), Social.followers_text(f)]
	labels.add_child(UIKit.colored(who, UIColors.MUTED, "Small", true))
	body.add_child(labels)
	if not interactive:
		return body
	var row := UIKit.hbox(UITokens.S2)
	var tap := UIKit.tap_row(body, func(): UIManager.push("fighter", {"id": f.id}))
	tap.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tap)
	var follows := w.is_followed(f)
	var star := UIKit.icon_button("star" if not follows else "check", func():
		w.toggle_follow(f)
		GameManager.save_now()
		refresh(), I18n.t("Deixar de seguir") if follows else I18n.t("Seguir atleta"))
	star.modulate = UIColors.GOLD if follows else UIColors.DIM
	row.add_child(star)
	return row


func _post_row(w: GameWorld, p: Dictionary, featured: bool = false) -> PanelContainer:
	var fill := func(card: VBoxContainer):
		var f := w.fighter(int(p.f))
		var other := w.fighter(int(p.get("o", -1)))
		var kind := String(p.get("k", ""))
		var accent := UIColors.ACCENT
		if kind in ["provoca", "resposta", "desafio", "polemica"]:
			accent = UIColors.RED
		elif kind in ["vitoria", "equipe"]:
			accent = UIColors.GREEN
		elif kind in ["coletiva", "pesagem", "entrevista", "promessa"]:
			accent = UIColors.GOLD
		var tag := I18n.t(String(Social.KIND_NAMES.get(kind, "Post"))).to_upper()
		var b := w.bout(int(p.get("b", -1)))
		if b != null and _bout_filter < 0 and w.event(b.event_id) != null and _feed_mode != "alta":
			tag += "   /   " + w.event(b.event_id).name.to_upper()
		if _feed_mode == "alta":
			tag += "   /   " + GameWorld.week_short(int(p.wk)).to_upper()
		if featured:
			tag = I18n.t("EM ALTA") + "   /   " + tag
		card.add_child(UIKit.colored(tag, accent, "Caps", true))
		card.add_child(_author(w, f))
		var t := UIKit.label(String(p.t), "H3" if featured else "Body", true)
		t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(t)
		if other != null and p.has("reply"):
			var inset := UIKit.hbox(12)
			var bar := ColorRect.new()
			bar.color = UIColors.RED
			bar.custom_minimum_size.x = 4
			inset.add_child(bar)
			var reply := UIKit.vbox(4)
			reply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			reply.add_child(_author(w, other))
			reply.add_child(UIKit.label(String(p.reply), "Body", true))
			inset.add_child(reply)
			card.add_child(inset)
		elif other != null and not String(p.t).contains(Social.handle(other)) and not String(p.t).contains(other.short_name()):
			var mention := UIKit.button(Social.handle(other), "TextButton", func(): UIManager.push("fighter", {"id": other.id}))
			mention.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			mention.custom_minimum_size.y = 46
			card.add_child(mention)
		var reactions := UIKit.hbox(8)
		var heart := UIKit.icon_rect("heart", 22, UIColors.RED)
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reactions.add_child(heart)
		var count := Fmt.plural(int(p.get("lk", 0)), I18n.t("curtida"), I18n.t("curtidas"))
		if int(p.get("gain", 0)) > 0:
			count += I18n.t(" · +%s seguidores") % Fmt.thousands(int(p.gain))
		var likes := UIKit.colored(count, UIColors.MUTED, "Small", true)
		likes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reactions.add_child(likes)
		if b != null and _bout_filter < 0:
			reactions.add_child(UIKit.button(I18n.t("Ver cobertura"), "TextButton", func(): UIManager.push("combate", {"tab": "redes", "bout": b.id})))
		card.add_child(reactions)
	if featured:
		return UIKit.ink_card(fill, 10)
	var card := UIKit.card("Card", 10)
	fill.call(card)
	return UIKit.card_panel(card)


func _coverage(w: GameWorld, c: VBoxContainer, b: Bout, reader: bool) -> void:
	if b == null:
		return
	if Reel.playable(w, b):
		c.add_child(UIKit.button("CagePulse TV", "InkButton", func(): UIManager.push("replay", {"bout": b.id}), "play"))
	elif w.event(b.event_id) != null:
		c.add_child(UIKit.button(I18n.t("Ver o card"), "GhostButton", func(): UIManager.push("event", {"id": b.event_id})))
	if reader:
		if not Social.timeline(w, "todas", b.id).is_empty():
			c.add_child(UIKit.menu_group([UIKit.menu_row("chat", I18n.t("Reações à luta"), I18n.t("Acompanhar a conversa nas redes"), func(): UIManager.push("combate", {"tab": "redes", "bout": b.id}))]))
		return
	for a: Dictionary in Combate.articles(w):
		if int(a.get("bout", -1)) == b.id:
			c.add_child(article_row(w, a))
			break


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
	var lst := History.organizations(world())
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
		for champion: Array in it.get("titulares", []):
			var context := "%s · %s" % [it.nome, champion[1]]
			card.add_child(UIKit.menu_row("user", champion[0], champion[1], ArchiveRoutes.named.bind(champion[0], context)))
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
