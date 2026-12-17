extends BaseScreen
## Perfil do lutador: retrato sob a luz do octógono, ficha (atributos em três blocos e físico),
## carreira e, se for da equipe, treino e contrato. Daqui sai o desafio e a contratação.

const AthleteBook := preload("res://scripts/systems/athlete_book.gd")
const MarketKit := preload("res://scripts/ui/components/athlete_market_kit.gd")
const ReignArt := preload("res://scripts/ui/title_art_kit.gd")
var _tab := "ficha"
var _f: Fighter
## A lista do que pesa na moral está aberta.
var _moral_open := false
var _attrs_open := false
var _skill_group := 0
## A história de vida inteira (fechada mostra só as duas primeiras frases).
var _story_open := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	_tab = String(p.get("tab", "ficha"))


func refresh() -> void:
	var w := world()
	_f = w.fighter(int(params["id"]))
	var f := _f
	screen_title = f.display_name()
	screen_subtitle = Matchmaker.division_short(f.division) + " · " + w.rank_text(f)
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(_header(w, f))
	var edit := UIKit.menu_row("palette", I18n.t("Editar lutador"), I18n.t("Só vale nesta carreira"), _open_career_editor.bind(w, f.id))
	c.add_child(UIKit.menu_group([edit]))
	if not f.retired and int(w.champions.get(f.division, -1)) == f.id:
		var standing := "Campeã de " if f.is_female() else "Campeão de "
		standing += Matchmaker.division_name(f.division)
		var record := w.league_name() + " · " + Fmt.plural(f.title_defenses, "defesa", "defesas")
		c.add_child(ReignArt.band("current", standing, record, true))
	var tabs := [["ficha", "Ficha"], ["tecnicas", I18n.t("Técnicas")], ["carreira", "Carreira"]]
	var mine := w.is_user_fighter(f)
	if mine:
		tabs.append(["treino", "Treino"])
		tabs.append(["contrato", "Contrato"])
	c.add_child(UIKit.tabs(tabs, _tab, func(k: String):
		_tab = k
		refresh()))
	match _tab:
		"ficha":
			_ficha(w, f, c)
		"tecnicas":
			c.add_child(_skills(w, f))
			c.add_child(FightKit.attr_card(f))
			columnize(c, 2, 2)
		"carreira":
			_carreira(w, f, c)
		"treino":
			_treino(w, f, c)
		"contrato":
			_contrato(w, f, c)
	_actions(w, f)
	TutorialKit.tip(self, "fighter")


func _open_career_editor(w: GameWorld, id: int) -> void:
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	if world() != w or w.fighter(id) == null:
		UIManager.toast(I18n.t("Ficha indisponível."))
		return
	# Empilha o editor de carreira existente; Voltar mantém a aba e a posição da ficha.
	UIManager.push("career_editor", {"fighter": id})


func _header(w: GameWorld, f: Fighter) -> Control:
	# Página de atleta no jeito do site de uma liga grande (desde a 1.67): faixa preta no topo, o
	# retrato à direita como a foto oficial (campeão com o cinturão no ombro), à esquerda a
	# categoria, o apelido entre aspas, o nome e o cartel; embaixo os números grandes. Tudo na
	# paleta da noite (UIKit.ink_card).
	return UIKit.ink_card(func(card: VBoxContainer): _header_body(w, f, card), UITokens.S2)


## Lado da foto de rosto no topo da ficha e o corte dela (um pouco mais fechado que nas listas, para
## a cabeça mandar no topo; os ombros continuam saindo pelos cantos de baixo).
const HERO_PX := 330
const HERO_ZOOM := 1.12


func _header_body(w: GameWorld, f: Fighter, card: VBoxContainer) -> void:
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, HERO_PX)
	stage.clip_contents = true
	# 3.26: a arte da competição dele (painel, palco, logo oficial e fachos de luz).
	CompetitionArt.backdrop(stage, w, f)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 1.71: o retrato voltou ao topo da ficha (pedido do dono). 1.75: a foto de rosto do UFC, a
	# mesma das listas (o mesmo enquadramento em todo tamanho), inteira dentro da faixa e assentada
	# no pé dela. Até a 1.74 o recorte era mais fechado, passava da borda direita e o cinturão do
	# campeão cobria o queixo; e a faixa tinha altura fixa, que cortava a última linha do texto.
	var cut := FightKit.cutout(w, f, HERO_PX, false, HERO_ZOOM)
	cut.bust = true
	# Campeão: o cinturão no ombro de fora, longe do texto.
	cut.belt_right = true
	cut.anchor_left = 1.0
	cut.anchor_right = 1.0
	cut.anchor_top = 1.0
	cut.anchor_bottom = 1.0
	cut.offset_left = -HERO_PX
	cut.offset_right = 0
	cut.offset_top = -HERO_PX
	cut.offset_bottom = 0
	stage.add_child(cut)
	var v := UIKit.vbox(2)
	v.anchor_right = 0.52
	v.offset_top = 2
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A faixa cresce com o texto (nome comprido em duas linhas, apelido, peso por peso).
	v.minimum_size_changed.connect(func() -> void:
		if is_instance_valid(stage) and is_instance_valid(v):
			stage.custom_minimum_size.y = maxf(HERO_PX, v.get_combined_minimum_size().y + 6))
	# Em cima, como as etiquetas do site: a categoria e a posição (campeão em destaque) e, se
	# estiver na lista, o peso por peso.
	var champ := w.rank_of(f) == 0
	var tag := UIKit.label(w.rank_text(f) + " · " + Matchmaker.division_short(f.division), "Eyebrow")
	tag.uppercase = true
	# Campeão no dourado do cinturão; o vermelho fica só para a ação principal da página.
	tag.add_theme_color_override(&"font_color", ChampBelt.GOLD if champ else UIColors.MUTED)
	v.add_child(UIKit.fit_font(tag, 15))
	var pfp := Rankings.p4p_rank(w, f) if f.is_pro() and not f.retired else 0
	if Bmf.holder(w) == f:
		var bm := UIKit.label("Cinturão BMF", "Eyebrow")
		bm.uppercase = true
		bm.add_theme_color_override(&"font_color", ChampBelt.GOLD)
		v.add_child(bm)
	if pfp > 0:
		var pl := UIKit.label("#%d peso por peso" % pfp, "Eyebrow")
		pl.uppercase = true
		pl.add_theme_color_override(&"font_color", UIColors.MUTED)
		v.add_child(pl)
	v.add_child(UIKit.gap(10))
	var labels: Array = []
	if f.nickname != "":
		# O apelido entre aspas, como nas páginas de atleta.
		var nick := UIKit.label("“%s”" % f.nickname, "Kicker")
		# Nome de gente não se traduz ("Cruz", "Marco", "Mercado" também são palavras do jogo).
		nick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nick.uppercase = true
		nick.add_theme_color_override(&"font_color", UIColors.MUTED)
		v.add_child(UIKit.fit_font(nick, 14))
		labels.append(nick)
	# O nome em duas linhas, como no site: o primeiro nome menor e o sobrenome em letra de cartaz.
	var first := f.first.get_slice(" ", 0) if not f.family_first else f.last
	var fl := UIKit.label(first, "H2")
	fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fl.uppercase = true
	v.add_child(UIKit.fit_font(fl, 18))
	var nm := UIKit.label(f.short_name() if not f.family_first else f.first, "Big")
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.uppercase = true
	v.add_child(UIKit.fit_font(nm, 30))
	var rec := UIKit.label(f.record_text() if f.is_pro() else FightKit.record_detail(f), "H3")
	rec.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(rec)
	v.add_child(UIKit.gap(6))
	var nat := UIKit.hbox(8)
	nat.add_child(UIKit.flag(f.nation, 30))
	var home := UIKit.label(I18n.t("%s  ·  %d anos") % [f.nation, w.age_of(f)], "Small")
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nat.add_child(home)
	v.add_child(nat)
	var t := w.team(f.team_id)
	var tl := UIKit.label(t.name if t != null else I18n.t("Sem equipe"), "Small")
	tl.add_theme_color_override(&"font_color", UIColors.MUTED)
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(tl)
	labels.append_array([fl, nm, rec, home, tl])
	stage.add_child(v)
	card.add_child(stage)
	for n: Label in labels:
		n.add_theme_color_override(&"font_outline_color", UIKit.ink_bg)
		n.add_theme_constant_override(&"outline_size", 6)
	# Como nos jogos de luta: a nota geral e as três notas de cima, grandes, antes de qualquer
	# texto (3.18). O cartel por método e a forma vêm logo embaixo.
	card.add_child(_ratings(f))
	if f.is_pro() and int(f.record["w"]) > 0:
		card.add_child(AthleteKit.counters(w, f))
	var form := _form(w, f)
	if form != null:
		card.add_child(form)
	# Como ele está agora (luta marcada, lesão, livre).
	var st := FightKit.status_text(w, f)
	var sl := UIKit.colored(String(st[0]), st[1], "Small", true)
	card.add_child(sl)
	var srow := UIKit.hbox(8)
	var following := w.is_followed(f)
	var fb := UIKit.button("Seguindo" if following else "Seguir", "TextButton", func():
		w.toggle_follow(f)
		GameManager.save_now()
		UIManager.toast(("Você segue %s. Vamos avisar sobre lutas, contratos e novas oportunidades de assinatura." % f.short_name()) if w.is_followed(f) else "Você deixou de acompanhar %s." % f.short_name())
		refresh(), "star")
	fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(fb)
	var lb := UIKit.button("Visual", "TextButton", func(): UIManager.push("look", {"id": f.id}), "palette")
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(lb)
	var pb := UIKit.button("Foto", "TextButton", func(): _photo_menu(f), "user")
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(pb)
	var btns: Array = [fb, lb, pb]
	# Ações de apoio em branco sobre o preto (o vermelho é do botão de baixo); seguindo, a estrela
	# fica dourada.
	for b: Button in btns:
		for k: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
			b.add_theme_color_override(k, UIColors.TEXT)
		for k: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_focus_color"]:
			b.add_theme_color_override(k, UIColors.TEXT)
	if following:
		fb.add_theme_color_override(&"icon_normal_color", ChampBelt.GOLD)
		fb.add_theme_color_override(&"icon_hover_color", ChampBelt.GOLD)
		fb.add_theme_color_override(&"icon_pressed_color", ChampBelt.GOLD)
	card.add_child(srow)


## As notas do atleta no jeito da tela de escolha dos jogos de luta: a geral num bloco cheio na cor
## da escala e as três de cima (em pé, agarrada, físico) em número grande com a barra fina.
const RATING_NAMES := ["Em pé", "Agarrada", "Físico"]


func _ratings(f: Fighter) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	var lvl := f.level()
	var ovr := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.attr_color(lvl)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	ovr.add_theme_stylebox_override(&"panel", sb)
	var ov := UIKit.vbox(0)
	var on := UIKit.label(str(lvl), "Big")
	on.add_theme_font_override(&"font", DataTable.tabular_font())
	on.add_theme_color_override(&"font_color", OrgLook.ink_on(sb.bg_color))
	on.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(on)
	var og := UIKit.label("Geral", "Caps")
	og.uppercase = true
	og.add_theme_color_override(&"font_color", OrgLook.ink_on(sb.bg_color))
	og.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(og)
	ovr.add_child(ov)
	row.add_child(ovr)
	for i in Fighter.GROUPS.size():
		var val := f.avg((Fighter.GROUPS[i] as Array)[1])
		var col := UIKit.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap := UIKit.label(RATING_NAMES[i], "Caps")
		cap.uppercase = true
		cap.add_theme_color_override(&"font_color", UIColors.MUTED)
		col.add_child(cap)
		var num := UIKit.label(str(roundi(val)), "H2")
		num.add_theme_font_override(&"font", DataTable.tabular_font())
		num.add_theme_color_override(&"font_color", FightKit.level_color(val))
		col.add_child(num)
		col.add_child(UIKit.bar(val, 100.0, UIColors.attr_color(val), 6))
		row.add_child(col)
	return row


## As últimas cinco lutas em quadradinhos (V verde, D vermelho, E cinza), da mais nova à esquerda.
func _form(w: GameWorld, f: Fighter) -> Control:
	var res := AthleteKit.recent_results(w, f)
	if res.is_empty():
		return null
	var row := UIKit.hbox(6)
	var cap := UIKit.label("Forma", "Caps")
	cap.uppercase = true
	cap.add_theme_color_override(&"font_color", UIColors.MUTED)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.custom_minimum_size.x = 74
	row.add_child(cap)
	for r in res:
		var box := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = UIColors.L_GREEN if r == "V" else (UIColors.L_LOSS if r == "D" else UIColors.L_DIM)
		box.add_theme_stylebox_override(&"panel", st)
		box.custom_minimum_size = Vector2(34, 34)
		var l := UIKit.label(r if r in ["V", "D", "E"] else "–", "Caps")
		l.add_theme_color_override(&"font_color", Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(l)
		row.add_child(box)
	return row


## Foto de verdade do lutador do Mundo real (1.80): do site do UFC, da galeria ou o desenho de volta.
func _use_drawing(f: Fighter, drawing: bool) -> void:
	if drawing:
		f.look["drawn_portrait"] = 1
	else:
		f.look.erase("drawn_portrait")
	GameManager.save_now()
	if is_inside_tree():
		refresh()


func _photo_menu(f: Fighter) -> void:
	var has := RealPhotos.has_photo(f, world())
	var source := RealPhotos.official_source(RealPhotos.slug(f.first, f.last)).to_upper()
	var caption := I18n.t("Atualizar foto") if has else I18n.t("Baixar foto")
	if source != "":
		caption += " · " + source
	var opts: Array = [
		{"text": caption, "style": "PrimaryButton", "cb": func(): Portrait.request_photos(get_tree(), f)},
		{"text": "Buscar fotos online", "style": "GhostButton", "cb": func(): UIManager.push("photo_gallery", {"id": f.id})},
		{"text": "Escolher na galeria", "style": "GhostButton", "cb": func(): _photo_pick(f)},
		{"text": I18n.t("Ajustar desenho por foto"), "style": "GhostButton", "cb": func():
			UIManager.push("look", {"id": f.id, "reference": true})},
	]
	if not RealPhotos.eligible(f, world()):
		opts = opts.slice(2)
	if has:
		var drawn := int(f.look.get("drawn_portrait", 0)) == 1
		opts.append({"text": "Usar foto salva" if drawn else "Usar retrato desenhado", "style": "GhostButton", "cb": func():
			_use_drawing(f, not drawn)})
		opts.append({"text": "Apagar foto do aparelho", "style": "GhostButton", "cb": func():
			RealPhotos.remove(f)
			_use_drawing(f, false)})
	opts.append({"text": "Cancelar", "style": "GhostButton"})
	UIManager.dialog(I18n.t("Foto de %s") % f.short_name(), "", opts)


func _photo_pick(f: Fighter) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(I18n.t("Foto de %s") % f.short_name(), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_photo_done.call_deferred(f, paths[0]))
		if err == OK:
			return
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Fotos"])
	picker.file_selected.connect(func(path: String): _photo_done(f, path))
	picker.visibility_changed.connect(func():
		if not picker.visible:
			picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.9)


## Recorte local da galeria. O arquivo original só existe na memória
## enquanto esta janela está aberta. A miniatura acompanha o arraste.
class PhotoFrame:
	extends Control
	var texture: ImageTexture
	var center: Vector2
	var side: float
	var dragging := false

	func _init(img: Image) -> void:
		texture = ImageTexture.create_from_image(img)
		var initial := RealPhotos.framing(img)
		center = initial.get_center()
		side = initial.size.x
		custom_minimum_size = Vector2(272, 340)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func frame() -> Rect2i:
		var span := roundi(side)
		var edge := texture.get_size() - Vector2.ONE * side
		var origin := (center - Vector2.ONE * side * 0.5).clamp(Vector2.ZERO, edge)
		return Rect2i(Vector2i(origin), Vector2i(span, span))

	func zoom_to(value: float) -> void:
		side = maxf(1.0, roundf(minf(texture.get_width(), texture.get_height()) / value))
		center = frame().get_center()
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			accept_event()
		elif event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			center -= event.relative * side / minf(size.x, size.y)
			var margin := Vector2.ONE * side * 0.5
			center = center.clamp(margin, texture.get_size() - margin)
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var length := minf(size.x, size.y)
		var box := Rect2((size - Vector2.ONE * length) * 0.5, Vector2.ONE * length)
		draw_rect(box, UIColors.INK)
		draw_texture_rect_region(texture, box, Rect2(frame()))
		draw_rect(box, UIColors.ON_INK_MUTED, false, 2.0)


func _photo_done(f: Fighter, path: String) -> void:
	if not is_inside_tree():
		return
	var img := RealPhotos.gallery_image(path)
	if img == null:
		UIManager.toast(I18n.t("Escolha uma imagem JPG, PNG ou WebP."), UIColors.RED)
		return
	var content := UIKit.vbox(UITokens.S2)
	content.custom_minimum_size.x = 480
	content.add_child(UIKit.label(I18n.t("Foto de %s") % f.short_name(), "Section", true))
	var preview := PhotoFrame.new(img)
	content.add_child(preview)
	content.add_child(UIKit.label(I18n.t("Arraste a foto e ajuste o zoom."), "Small", true))
	var slider := HSlider.new()
	slider.min_value = 1.0
	slider.max_value = 5.0
	slider.step = 0.01
	slider.custom_minimum_size.y = 54
	slider.value = minf(img.get_width(), img.get_height()) / preview.side
	slider.value_changed.connect(preview.zoom_to)
	content.add_child(slider)
	content.add_child(UIKit.button(I18n.t("Salvar retrato"), "PrimaryButton", func():
		var err := RealPhotos.save_portrait(world(), f, img, preview.frame())
		if err != "":
			UIManager.toast(err, UIColors.RED)
			return
		UIManager.close_modal()
		_use_drawing(f, false)))
	content.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", func(): UIManager.close_modal()))
	UIManager.show_modal(content)


func _ficha(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	# 1.75: a ficha na ordem em que se procura, sem repetir nada. Primeiro como ele luta (os três
	# blocos de atributos e o estilo no mesmo cartão: o estilo aparecia em três lugares, um deles no
	# pé da página) e o atleta (o corpo e os dados do site numa grade). Depois como ele está agora
	# (saúde, moral, plano, potencial, rivais e cinturão) e, por último, quem ele é (história,
	# noite de luta com as marcas dele, reputação, redes e dinheiro).
	var cards: Array = [MarketKit.card(w, f, false), _fight_card(f), _athlete_card(w, f)]
	if WeightPlan.can_talk(w, f):
		cards.insert(1, UIKit.button("Conversar sobre categoria e título", "GhostButton", _talk_weight.bind(w, f), "users"))
	if w.plays_ufc() and Promotions.expanded(w) and not f.retired and f.is_pro() and Promotions.has_division(w, f.division):
		cards.push_front(UIKit.menu_row("users", I18n.t("Contrato com o UFC"), I18n.t("Ver situação e decisões"), UIManager.push.bind("talentos", {"id":f.id})))
	if not f.retired:
		var comeback := DivisionDesk.return_card(w, f)
		if comeback != null:
			cards.push_front(comeback)
		var hc := CareerKit.health_card(w, f)
		if hc != null:
			cards.append(hc)
		cards.append(_moral_card(w, f))
		if w.is_user_fighter(f):
			cards.append(_plan_card(w, f))
		cards.append(_potential_card(w, f))
		var road := _ufc_road_card(w, f)
		if road != null:
			cards.append(road)
		var rv := _rivals_card(w, f)
		if rv != null:
			cards.append(rv)
		var pc := CareerKit.promo_card(w, f)
		if pc != null:
			cards.append(pc)
	cards.append(_story_card(w, f))
	cards.append(_night_card(f))
	cards.append(CareerKit.repute_card(w, f))
	var sm := CareerKit.social_money_card(w, f)
	if sm != null:
		cards.append(sm)
	for x: Control in cards:
		c.add_child(x)
	columnize(c, 2, 2)


## 3.31: quem está fora do UFC vê o degrau em que está e o que falta para o contrato (UfcPath).
func _ufc_road_card(w: GameWorld, f: Fighter) -> Control:
	if not Promotions.ready(w) or not f.is_pro() or Promotions.on_roster(w, f) or Rival.signed(f) or Leagues.signed(f) or not Promotions.has_division(w, f.division):
		return null
	var st := UfcPath.status(w, f)
	if st.stage == "dentro":
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Rumo ao UFC", "Section"))
	card.add_child(UIKit.colored(String(st.label), UfcPath.stage_color(String(st.stage)), "H3", true))
	for m: String in st.missing:
		card.add_child(UIKit.label("Falta: " + m, "Small", true))
	for r: String in st.route:
		card.add_child(UIKit.label(r, "Small", true))
	return UIKit.card_panel(card)


## O atleta: de frente na balança e de lado na guarda da escola dele, vivo (balança, respira,
## pisca), e embaixo os dados da ficha do site em grade (rótulo pequeno em cima, valor embaixo).
func _athlete_card(w: GameWorld, f: Fighter) -> Control:
	var body := UIKit.card("Card", UITokens.S1)
	body.add_child(UIKit.label("Físico", "Section"))
	var captions := UIKit.hbox(0)
	for text: String in [I18n.t("Pesagem"), I18n.t("Guarda")]:
		var caption := UIKit.colored(text, UIColors.MUTED, "Caps")
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.size_flags_stretch_ratio = 0.84 if captions.get_child_count() == 0 else 1.16
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		captions.add_child(caption)
	body.add_child(captions)
	var fig := UIKit.hbox(0)
	var front := FightKit.body(w, f, 374)
	front.size_flags_stretch_ratio = 0.84
	front.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	front.custom_minimum_size.x = 0
	fig.add_child(front)
	var guard := FighterStage.of(w, [f])
	# Nos menus, sem o cone do refletor: o boneco fica sobre o papel, como o recorte do site.
	guard.cone = false
	guard.custom_minimum_size = Vector2(0, 374)
	guard.size_flags_stretch_ratio = 1.16
	guard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guard.need_w = 4.9
	guard.floor_ratio = 0.964
	fig.add_child(guard)
	body.add_child(fig)
	var limit := float(DataDB.division(f.division).get("limit_kg", 70.0))
	var cut := WeightPlan.cut(f, limit)
	# As medidas em três colunas de número grande, como a ficha de pesagem dos jogos de luta.
	var facts := GridContainer.new()
	facts.columns = 3
	facts.add_theme_constant_override(&"h_separation", UITokens.S2)
	facts.add_theme_constant_override(&"v_separation", UITokens.S2)
	facts.add_child(_fact("Altura", Fmt.height(f.height_cm)))
	facts.add_child(_fact("Envergadura", "%d cm" % f.reach_cm))
	facts.add_child(_fact("Peso", Fmt.kg(WeightPlan.walk_kg(f))))
	facts.add_child(_fact("Base", f.stance_name()))
	facts.add_child(_fact("Corte", "%d%%" % int(round(cut * 100.0)), UIColors.ORANGE if cut > 0.11 else Color(0, 0, 0, 0)))
	facts.add_child(_fact("Forma física", "%d%%" % int(f.condition), UIColors.GREEN if f.condition >= 90.0 else (UIColors.ORANGE if f.condition >= 70.0 else UIColors.RED)))
	body.add_child(facts)
	return UIKit.card_panel(body)


## Um dado da ficha como no site de atleta: o rótulo pequeno em cima e o valor embaixo. Em grade
## de duas colunas: no lugar das linhas "chave · valor", que quebravam valores compridos à direita.
func _fact(key: String, value: String, color: Color = Color(0, 0, 0, 0)) -> Control:
	var b := UIKit.vbox(0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(UIKit.label(key, "Caps"))
	var v := UIKit.label(value, "H3", true)
	if color.a > 0.0:
		v.add_theme_color_override(&"font_color", UIColors.ink(color))
	b.add_child(v)
	return b


## Quem ele é: a terra, a escola, o dom raro, o temperamento e a história de vida em poucas frases.
func _story_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Quem é", "Section"))
	if not RealWorld.is_real_fighter(f) and not History.is_legend(w,f):
		card.add_child(UIKit.kv(I18n.t("Formação"), FighterGenerator.formation(f)))
	var chips := UIKit.flow(6)
	# Nome da história feita à mão: lenda aposentada ou ex-campeão que ainda luta.
	if History.is_legend(w, f) and (f.retired or f.titles_won > 0):
		chips.add_child(UIKit.pill("Lenda da liga" if f.retired else ("Ex-campeã" if f.is_female() else "Ex-campeão"), UIColors.GOLD, 16))
	var g := Bio.gift(f)
	if not g.is_empty():
		chips.add_child(UIKit.pill("★ " + I18n.t(String(g.get("name", ""))), UIColors.GOLD, 16))
	var her := Bio.heritage(f)
	if her != "":
		chips.add_child(UIKit.pill("Família %s" % her, UIColors.MUTED, 16))
	for t: String in f.traits:
		chips.add_child(UIKit.pill(Persona.name_of(t), UIColors.ORANGE, 16))
	card.add_child(chips)
	var lines: Array = Bio.lines(w, f)
	for i in lines.size():
		if i >= 2 and not _story_open:
			break
		card.add_child(UIKit.label(String(lines[i]), "", true))
	if lines.size() > 2:
		var more := UIKit.button("Menos" if _story_open else "Mais", "TextButton", func():
			_story_open = not _story_open
			refresh())
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		card.add_child(more)
	return UIKit.card_panel(card)


## Como ele luta (1.75, um cartão só): o estilo de jogo em uma frase, os três blocos de atributos,
## o que tem de melhor e de pior e a escola de onde veio. Os dezoito atributos e os detalhes da
## escola (marcas, quedas, finalizações) ficam a um toque.
func _fight_card(f: Fighter) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Como luta", "Section"))
	var arch := Archetype.of(f)
	card.add_child(UIKit.label(Archetype.name_of(arch), "H2"))
	var keys: Array = Fighter.ATTR_NAMES.keys().filter(func(k: String) -> bool: return f.attrs.has(k))
	keys.sort_custom(func(a: String, b: String) -> bool: return f.a(a) > f.a(b))
	var best := UIKit.flow(6)
	for k: String in keys.slice(0, 3):
		best.add_child(UIKit.pill("%s %d" % [String(FightKit.ATTR_SHORT.get(k, Fighter.ATTR_NAMES.get(k, k))), int(f.a(k))], UIColors.GREEN, 16))
	for k: String in keys.slice(maxi(3, keys.size() - 2)):
		best.add_child(UIKit.pill("%s %d" % [String(FightKit.ATTR_SHORT.get(k, Fighter.ATTR_NAMES.get(k, k))), int(f.a(k))], UIColors.RED, 16))
	card.add_child(best)
	# O ponto fraco e a escola, no jeito da grade do Físico (rótulo pequeno em cima, valor embaixo).
	# O "Melhor em" saiu na 3.18: as três notas verdes já dizem.
	var sw: Array = Archetype.strengths(f)
	var duo := GridContainer.new()
	duo.columns = 2
	duo.add_theme_constant_override(&"h_separation", UITokens.S3)
	duo.add_child(_fact("Ponto fraco", String(sw[1])))
	duo.add_child(_fact("Arte de base", Styles.describe(f)))
	card.add_child(duo)
	var sig := _signature_strikes(f)
	if not sig.is_empty():
		var cap := UIKit.label("Golpes marcantes", "Caps")
		card.add_child(cap)
		var chips := UIKit.flow(6)
		for name: String in sig:
			chips.add_child(UIKit.pill(name, UIColors.TEXT, 16))
		card.add_child(chips)
	if _attrs_open:
		# A escola por dentro: de onde vem, as marcas, as quedas e finalizações que ele mais usa.
		card.add_child(UIKit.label(String(Styles.base(f.base).get("desc", "")), "Small", true))
		for t: Array in Styles.trait_list(f):
			card.add_child(UIKit.kv(String(t[0]), String(t[1])))
		var p := Archetype.profile(f)
		var fav := func(d: Dictionary, n: int, info: Callable) -> String:
			var ks := d.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return float(d[x]) > float(d[y]))
			var names: Array = []
			for k: String in ks.slice(0, n):
				names.append(String(info.call(k).get("name", k)))
			return ", ".join(names)
		card.add_child(UIKit.kv("Quedas", fav.call(p["td"], 2, Styles.takedown)))
		card.add_child(UIKit.kv("Finalizações", fav.call(p["subs"], 3, Styles.sub)))
	var more := UIKit.button("Fechar" if _attrs_open else "Todos os atributos", "TextButton", func():
		_attrs_open = not _attrs_open
		refresh())
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.add_child(more)
	box.add_child(UIKit.card_panel(card))
	if _attrs_open:
		box.add_child(FightKit.attr_card(f))
	return box


## Os golpes que são a cara dele: os do repertório real (até três) ou o golpe da casa.
func _signature_strikes(f: Fighter) -> Array:
	var gol: Array = RealRep.of(f).get("gol", [])
	if gol.is_empty():
		gol = [Signature.ensure(f)]
	return gol.slice(0, 3).map(func(k: String) -> String: return I18n.t(String(Signature.NAMES.get(k, k))))


## Rivais (quem tem história com ele e por quê) e, para quem está perto do cinturão, o que a
## liga sinalizou: a vez na fila, o interino, a unificação.
func _rivals_card(w: GameWorld, f: Fighter) -> Control:
	var rivals := Rivalry.of(w, f)
	var notes: Array = []
	if w.is_interim(f):
		notes.append("%s interin%s: a próxima luta é a unificação contra o campeão." % ["Campeã" if f.is_female() else "Campeão", "a" if f.is_female() else "o"])
	elif w.rank_of(f) == 0:
		var out := Titles.champion_out(w, f.division)
		var it := Titles.interim_of(w, f.division)
		if it != null:
			notes.append("Há campeão interino na categoria (%s): a próxima defesa é a unificação." % it.display_name())
		elif out != "":
			notes.append("Fora de combate: a liga pode criar um cinturão interino.")
	elif Matchmaker.shot_promised(w, f):
		var champ := w.fighter(int(w.champions.get(f.division, -1)))
		notes.append("A liga sinalizou a próxima disputa de cinturão para %s, contra %s. Vale esperar a proposta em vez de aceitar outra luta." % [f.short_name(), champ.display_name() if champ != null else "o campeão"])
	if rivals.is_empty() and notes.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Rivais e cinturão" if not notes.is_empty() else "Rivais", "Section"))
	for n: String in notes:
		card.add_child(UIKit.colored(n, UIColors.GOLD, "Small", true))
	for it2: Array in rivals.slice(0, 3):
		var o: Fighter = it2[0]
		var e: Dictionary = it2[1]
		var heat := float(e.get("heat", 0.0))
		var oid := o.id
		var h2h := Rivalry.h2h_text(f, o.id)
		var line := "%s · %s" % [Rivalry.label(heat), String(e.get("why", "eles têm história"))]
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, o, func(): UIManager.push("rivalidade", {"a": fid, "b": oid}), line, UIColors.ORANGE if heat >= Rivalry.NAMED else Color(0, 0, 0, 0), h2h))
	return UIKit.card_panel(card)


## Moral: o humor de hoje, o que pesa, o que mexeu nas últimas semanas e, na equipe do jogador,
## a conversa.
func _moral_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var mine := w.is_user_fighter(f)
	var col: Color = [UIColors.RED, UIColors.ORANGE, UIColors.MUTED, UIColors.GREEN, UIColors.GREEN][Morale.tone(f) + 2]
	var head := UIKit.hbox(8)
	var t := UIKit.label("Moral", "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var tr := Morale.trend(w, f)
	# A tendência vai numa seta ao lado do humor; a frase do efeito só quando ele pesa na luta.
	head.add_child(UIKit.pill(Morale.label(f) + (" ▲" if tr > 0 else (" ▼" if tr < 0 else "")), col, 20))
	card.add_child(head)
	card.add_child(UIKit.bar(f.morale, 100.0, col, 10))
	if Morale.tone(f) != 0:
		card.add_child(UIKit.label(Morale.effect_text(f), "Small", true))
	if mine:
		if not f.promise.is_empty():
			card.add_child(UIKit.label("Promessa em aberto: luta marcada em até %s." % Fmt.plural(maxi(0, int(f.promise.get("until", w.week)) - w.week), "semana", "semanas"), "Small", true))
		if w.week < f.push_until:
			card.add_child(UIKit.label("Cobrança em curso: treina mais forte por %s." % Fmt.plural(f.push_until - w.week, "semana", "semanas"), "Small", true))
	# O porquê fica a um toque: a lista inteira aberta empurrava o resto da ficha para baixo.
	var fs := Morale.factors(w, f)
	var has_detail := not fs.is_empty() or not f.mood_log.is_empty()
	var foot := UIKit.hbox(8)
	if has_detail:
		var more := UIKit.button("Fechar" if _moral_open else "O que pesa", "TextButton", func():
			_moral_open = not _moral_open
			refresh())
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		foot.add_child(more)
	foot.add_child(UIKit.spacer())
	if mine:
		var wait := Morale.talk_wait(w, f)
		if wait > 0:
			var wl := UIKit.label("Nova conversa em %s" % Fmt.plural(wait, "semana", "semanas"), "Muted")
			wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			foot.add_child(wl)
		else:
			var talk := UIKit.button("Conversar", "GhostButton", func(): TalkSheet.open(w, f, func(): refresh()), "chat")
			talk.size_flags_horizontal = Control.SIZE_SHRINK_END
			foot.add_child(talk)
	if foot.get_child_count() > 1:
		card.add_child(foot)
	else:
		foot.free()
	if _moral_open and has_detail:
		if not fs.is_empty():
			card.add_child(UIKit.label("O que pesa", "Caps"))
			for it: Array in fs:
				var v := int(round(float(it[1])))
				if v != 0:
					card.add_child(UIKit.kv(String(it[0]), Fmt.signed(v), UIColors.GREEN if v > 0 else UIColors.RED))
		if not f.mood_log.is_empty():
			card.add_child(UIKit.label("Últimas semanas", "Caps"))
			for i in range(f.mood_log.size() - 1, maxi(-1, f.mood_log.size() - 4), -1):
				var e: Array = f.mood_log[i]
				card.add_child(UIKit.kv("%s, %s" % [String(e[2]), w.weeks_from_now(int(e[0]))], Fmt.signed(int(e[1])), UIColors.GREEN if int(e[1]) > 0 else UIColors.RED))
	return UIKit.card_panel(card)


## Plano de carreira (CareerPlan): a meta de doze meses, onde ele está e quanto falta; sem plano
## (ou com o último terminado), o botão para combinar.
func _plan_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	var t := UIKit.label("Plano de carreira", "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var p := f.plan
	if CareerPlan.active(f):
		var ok := CareerPlan.on_track(w, f)
		head.add_child(UIKit.pill("Em dia" if ok else "Atrasado", UIColors.GREEN if ok else UIColors.ORANGE, 20))
		card.add_child(head)
		card.add_child(UIKit.label(CareerPlan.title(w, String(p["g"])), "H3", true))
		card.add_child(UIKit.bar(CareerPlan.progress(w, f), 1.0, UIColors.GREEN if ok else UIColors.ORANGE, 8))
		card.add_child(UIKit.kv("Agora", CareerPlan.status_text(w, f)))
		card.add_child(UIKit.kv("Prazo", "%s (%s)" % [Fmt.plural(CareerPlan.weeks_left(w, f), "semana", "semanas"), GameWorld.week_short(int(p["e"]))]))
		return UIKit.card_panel(card)
	if p.has("res"):
		var won := String(p["res"]) == "ok"
		head.add_child(UIKit.pill("Cumpriu" if won else "Não saiu", UIColors.GREEN if won else UIColors.RED, 20))
		card.add_child(head)
		card.add_child(UIKit.label(CareerPlan.title(w, String(p["g"])), "Small", true))
	else:
		card.add_child(head)
		card.add_child(UIKit.label("Uma meta para os próximos doze meses.", "Small", true))
	var b := UIKit.button("Combinar o próximo plano" if p.has("res") else "Combinar um plano", "GhostButton", func(): PlanSheet.open(w, f, func(): refresh()), "star")
	card.add_child(b)
	return UIKit.card_panel(card)


## Potencial: a faixa de estrelas que a equipe enxerga, o relatório em frases e o olheiro.
func _potential_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var mine := w.is_user_fighter(f)
	var est := Scouting.estimate(w, f)
	var head := UIKit.hbox(8)
	var t := UIKit.label("Potencial", "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if not bool(est.get("none", false)):
		var stv := StarsView.new()
		stv.star_size = 22
		stv.stars = StarsView.from_value(float(est["lo"]))
		var up := StarsView.from_value(float(est["hi"]))
		stv.upper_stars = up if up > stv.stars else -1.0
		stv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(stv)
	card.add_child(head)
	if bool(est.get("none", false)):
		card.add_child(UIKit.label("Teto desconhecido", "Muted"))
		if not w.is_president():
			card.add_child(UIKit.button("Contratar um olheiro", "GhostButton", func(): UIManager.switch_area("market"), "search"))
		return UIKit.card_panel(card)
	var k := float(est["known"])
	var kr := UIKit.hbox(8)
	var kl := UIKit.label("O quanto %s conhece" % ("a casa" if mine else "o olheiro"), "Muted")
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kr.add_child(kl)
	kr.add_child(UIKit.label(Fmt.percent(k)))
	card.add_child(kr)
	card.add_child(UIKit.bar(k * 100.0, 100.0, UIColors.GOLD, 6))
	for line: String in Scouting.report_lines(w, f):
		card.add_child(UIKit.label(line, "Small", true))
	if mine:
		return UIKit.card_panel(card)
	var job := Scouting.job_of(w, f)
	if not job.is_empty():
		card.add_child(UIKit.colored("Olheiro observando: relatório em %s." % Fmt.plural(int(job["left"]), "semana", "semanas"), UIColors.GOLD, "Small", true))
		card.add_child(UIKit.bar(float(int(job["total"]) - int(job["left"])), float(job["total"]), UIColors.GOLD, 6))
		return UIKit.card_panel(card)
	var why := Scouting.block_reason(w, f)
	if why == "":
		card.add_child(UIKit.label("A viagem do olheiro custa %s e o relatório chega em %s." % [Fmt.money(Scouting.cost_for(w, f)), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")], "Muted", true))
		card.add_child(UIKit.button("Mandar observar", "GhostButton", func():
			var err := Scouting.assign(w, f)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				UIManager.toast("O olheiro viaja para ver %s. O relatório chega em %s." % [f.short_name(), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")], UIColors.GREEN)
				GameManager.save_now()
			UIManager.refresh_chrome()
			refresh(), "search"))
	elif not f.retired:
		card.add_child(UIKit.label(why, "Muted", true))
	return UIKit.card_panel(card)


## Noite de luta (1.73): a música de entrada, o jeito de atravessar a arena, o gesto no canto, o
## jeito no microfone e a frase de sempre (Signature.night, o mesmo que o palco faz na luta).
func _night_card(f: Fighter) -> Control:
	var n := Signature.night(f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Noite de luta", "Section"))
	var song := UIKit.kv("Música de entrada", "“%s”, de %s (%s)" % [String(n["song"]), String(n["artist"]), String(n["genre"])])
	card.add_child(song)
	var ph := UIKit.label("“%s”" % String(n["phrase"]), "H3", true)
	ph.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	card.add_child(ph)
	# As marcas dele no octógono: o jeito na encarada e a comemoração (o golpe da casa está nos
	# golpes marcantes do cartão "Como luta", 3.18).
	for r: Control in CareerKit.signature_rows(f):
		card.add_child(r)
	return UIKit.card_panel(card)


func _carreira(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var r := f.record
	var sum := UIKit.card("Card", UITokens.S1)
	sum.add_child(UIKit.label("Cartel profissional", "Section"))
	var g := UIKit.hbox(0)
	g.add_child(UIKit.stat_tile(str(int(r["w"])), "Vitórias", UIColors.GREEN))
	g.add_child(UIKit.stat_tile(str(int(r["l"])), "Derrotas", UIColors.RED))
	g.add_child(UIKit.stat_tile(str(int(r["d"])), "Empates"))
	sum.add_child(g)
	var activity := FightJourney.recent(f, w.week + 1)
	if activity.count > 0:
		var duration := I18n.t("%s min") % str(activity.minutes).replace(".", ",")
		sum.add_child(UIKit.kv(I18n.t("Últimas 26 semanas"), Fmt.plural(activity.count, "luta", "lutas") + " · " + duration))
	if f.last_fight_week > -900 and w.week - f.last_fight_week >= 35 and not f.retired:
		sum.add_child(UIKit.colored(I18n.t("%d semanas sem lutar. Pode levar um round para recuperar o ritmo.") % (w.week - f.last_fight_week), UIColors.ORANGE, "Small", true))
	if not RealWorld.is_real_fighter(f):
		sum.add_child(UIKit.kv(I18n.t("Vitórias no 1º round"), str(AthleteKit.first_round_wins(w, f))))
		sum.add_child(UIKit.kv("Cartel amador", "%d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]))
	# 3.31: cada cinturão com a categoria, o que ele tem hoje primeiro (ver BeltBook).
	for it: Dictionary in BeltBook.summary(w, f):
		var bl := UIKit.vbox(0)
		bl.add_child(UIKit.colored(String(it["text"]), ChampBelt.GOLD if bool(it["gold"]) else UIColors.TEXT, "H3", true))
		bl.add_child(UIKit.label(String(it["detail"]), "Small", true))
		sum.add_child(bl)
	for mv: String in WeightPlan.moves_lines(w, f):
		sum.add_child(UIKit.label(mv, "Small", true))
	for hn: String in Legacy.honors(w, f):
		var hl := UIKit.colored(hn, UIColors.GOLD, "Small", true)
		sum.add_child(UIKit.tap_row(hl, func(): UIManager.push("legacy", {"tab": "hall" if hn.begins_with("Hall") else "premios"})))
	c.add_child(UIKit.card_panel(sum))
	# A história e as lutas primeiro; as curvas e as médias ficam depois, para quem quiser.
	var tl := _timeline_card(w, f)
	if tl != null:
		c.add_child(tl)
	var bonds := _bonds_card(w, f)
	if bonds != null:
		c.add_child(bonds)
	c.add_child(_fights_block(w, f))
	if f.is_pro():
		c.add_child(AthleteKit.stats_card(w, f))
	c.add_child(_evolution_card(w, f))
	for x: Control in [CareerKit.scores_card(f), CareerKit.attr_log_card(w, f), CareerKit.past_rivals_card(w, f), CareerKit.teams_card(w, f)]:
		if x != null:
			c.add_child(x)
	if f.is_pro():
		c.add_child(_marks_card(w, f))
	# Tablet e celular deitado: os cartões da carreira em duas colunas, como na ficha.
	columnize(c, 2, 2)


## Os laços: equipe e treinador, família no MMA, companheiros e conterrâneos. Cada nome abre a ficha.
func _bonds_card(w: GameWorld, f: Fighter) -> Control:
	var rows: Array = []
	var t := w.team(f.team_id)
	if t != null and not f.retired:
		var coach := Vida.head_coach(w, t)
		var th := UIKit.hbox(UITokens.S2)
		var tb := TeamBadge.new()
		tb.team = t
		tb.custom_minimum_size = Vector2(56, 56)
		th.add_child(tb)
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.add_child(UIKit.label(t.name, "H3", true))
		if coach != "":
			tv.add_child(UIKit.label("Treinador: %s" % coach, "Small", true))
		th.add_child(tv)
		rows.append(th)
	if f.retired and Vida.path_name(f) != "":
		rows.append(UIKit.label("Hoje: %s" % Vida.path_name(f).to_lower() + ((" (%s)" % String(f.vida["gym"])) if String(f.vida.get("path", "")) == "academia" and f.vida.has("gym") else ""), "H3", true))
	var people: Array = []
	for s: Fighter in Vida.siblings(w, f):
		people.append([s, "Irmã" if s.is_female() else "Irmão"])
	for o: Fighter in Vida.teammates(w, f).slice(0, 3):
		if not Vida.are_siblings(f, o):
			people.append([o, "Equipe"])
	for o: Fighter in Vida.countrymen(w, f, 2):
		people.append([o, Bio.region(f) if Bio.region(f) != "" else "Conterrâneo"])
	if rows.is_empty() and people.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Laços", "Section"))
	for r: Control in rows:
		card.add_child(r)
	c_people(w, card, people)
	return UIKit.card_panel(card)


func c_people(w: GameWorld, card: Control, people: Array) -> void:
	for it: Array in people:
		var o: Fighter = it[0]
		var oid := o.id
		card.add_child(FightKit.fighter_row(w, o, func(): UIManager.push("fighter", {"id": oid}), "%s · %s" % [String(it[1]), o.record_text()]))


## A carreira em marcos: a estreia, a primeira derrota, o cinturão, a maior vitória.
func _timeline_card(w: GameWorld, f: Fighter) -> Control:
	var items := Bio.timeline(w, f)
	if items.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("A história até aqui", "Section"))
	for it: Dictionary in items:
		var row := UIKit.hbox(10)
		var yr := UIKit.label(str(int(it["year"])), "Caps")
		yr.custom_minimum_size.x = 48
		row.add_child(yr)
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(3, 0)
		var tone := String(it.get("tone", ""))
		mark.color = UIColors.GOLD if tone == "gold" else (UIColors.RED if tone == "bad" else (UIColors.GREEN if tone == "good" else UIColors.MUTED))
		row.add_child(mark)
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UIKit.label(String(it["title"]), "H3", true))
		tv.add_child(UIKit.label(String(it["text"]), "Small", true))
		row.add_child(tv)
		card.add_child(row)
	return UIKit.card_panel(card)


var _all_fights := false


## As lutas dele, da mais nova para a mais antiga: as do jogo e, depois, as de antes (PastFights).
func _fights_block(w: GameWorld, f: Fighter) -> Control:
	var box := UIKit.vbox(0)
	var past := PastFights.of(w, f)
	var all: Array = []
	for i in range(f.history.size() - 1, -1, -1):
		all.append(f.history[i])
	for i in range(past.size() - 1, -1, -1):
		all.append(past[i])
	box.add_child(UIKit.section_header("Lutas (%d)" % all.size() if not all.is_empty() else "Lutas"))
	if all.is_empty():
		box.add_child(UIKit.label("Ainda não lutou como profissional.", "Muted", true))
		return box
	if not f.history.is_empty():
		for item: Dictionary in f.history:
			var recorded := w.bout(int(item.get("bout", -1)))
			if recorded != null and not recorded.reel.is_empty():
				var channel := UIKit.button("CagePulse TV  ·  " + f.short_name(), "InkButton", func():
					UIManager.push("highlights", {"athlete": f.id}))
				UIKit.shrink_button(channel)
				box.add_child(channel)
				box.add_child(UIKit.gap(UITokens.S2))
				break
		var last := RosterKit.last_fight_card(w, f, f.history.back())
		if last != null:
			box.add_child(last)
			box.add_child(UIKit.gap(UITokens.S2))
	var shown := all.size() if _all_fights else mini(all.size(), 8)
	for i in shown:
		box.add_child(_fight_row(w, all[i]))
		var b := w.bout(int(all[i].get("bout", -1)))
		if b != null and (b.result.has("damage") or not b.reel.is_empty()):
			var actions := HFlowContainer.new()
			if not b.reel.is_empty():
				actions.add_child(UIKit.button("CagePulse TV", "TextButton", func(): UIManager.push("replay", {"bout": b.id}), "play"))
			if b.result.has("damage"):
				actions.add_child(UIKit.button(I18n.t("Mapa de danos"), "TextButton", func(): DamageMap.show_report(w, b, b.result["damage"])))
			box.add_child(actions)
	if all.size() > shown:
		box.add_child(UIKit.button("Ver as %d lutas" % all.size(), "TextButton", func():
			_all_fights = true
			refresh()))
	return box


func _fight_row(w: GameWorld, hst: Dictionary) -> Control:
	# Linha do histórico: a etiqueta do resultado e a data, o adversário, o evento e, numa linha
	# só, round · tempo · método (3.18: a faixa de três colunas dobrava a altura da lista).
	var v := UIKit.vbox(6)
	var res := String(hst["res"])
	var top := UIKit.hbox(UITokens.S2)
	top.add_child(AthleteKit.result_tag(res))
	# 3.31: a etiqueta diz qual cinturão (categoria, interino, BMF): a disputa numa categoria
	# vizinha não se confunde com as defesas na dele.
	var belt := BeltBook.tag(w, hst)
	if belt != "":
		top.add_child(UIKit.kicker(belt, UIColors.ACCENT))
	var when := UIKit.label(GameWorld.fight_date_text(int(hst["week"]), true).trim_prefix("sáb, "), "Small")
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(when)
	v.add_child(top)
	var who := String(hst["opp_name"])
	if hst.has("opp_rec"):
		who += " (%s)" % String(hst["opp_rec"])
	var t := UIKit.label(who, "H3")
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var ev := String(hst.get("event", ""))
	if ev != "":
		# O evento com a marca da organização na frente (UFC, circuito ou promoção do país).
		var eh := UIKit.hbox(UITokens.S1)
		var ident := Promotions.ident_of_name(w, ev)
		if not ident.is_empty():
			eh.add_child(OrgBadge.make(ident, 22.0))
		var el := UIKit.label(ev, "Small")
		el.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eh.add_child(el)
		v.add_child(eh)
	var how := UIKit.label(AthleteKit.rtm_line(hst), "Small", true)
	how.add_theme_color_override(&"font_color", UIColors.TEXT)
	v.add_child(how)
	# Os números dele naquela luta.
	var nums := CareerStats.bout_line(hst)
	if nums != "":
		v.add_child(UIKit.label(nums, "Caps", true))
	var oid := int(hst["opp"])
	if oid < 0 or w.fighter(oid) == null:
		var pc := PanelContainer.new()
		pc.theme_type_variation = "RowPanel"
		pc.add_child(v)
		return pc
	return UIKit.tap_row(v, func(): UIManager.push("fighter", {"id": oid}))


## Evolução: o nível pela idade, com as lutas do jogo, o auge e o teto que o olheiro enxerga, e
## o que subiu e caiu nos últimos meses.
func _evolution_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Evolução", "Section"))
	var pts := CareerStats.curve_points(w, f)
	var est := Scouting.estimate(w, f)
	var pk := Scouting.peak_guess(w, f)
	var age := w.age_of(f)
	var band := Vector2(-1.0, -1.0)
	if not f.retired and not bool(est.get("none", false)) and age <= (pk if pk > 0 else 29):
		band = Vector2(float(est["lo"]), float(est["hi"]))
	var chart := EvolutionChart.new()
	chart.setup(pts, CareerStats.fight_points(w, f), band, float(pk) if pk > 0 else 0.0)
	card.add_child(chart)
	if not f.history.is_empty():
		card.add_child(EvolutionChart.legend())
	# O melhor momento e o de hoje.
	var best := 0.0
	var best_age := 0.0
	for p: Array in pts:
		if float(p[1]) > best:
			best = float(p[1])
			best_age = float(p[0])
	if best > float(f.level()) + 0.5:
		card.add_child(UIKit.kv("Melhor fase", "nível %d, aos %d anos" % [int(best), int(best_age)]))
	var tr := CareerStats.trend(f)
	if not tr.is_empty():
		var months := maxi(1, int(round(float(CareerStats.trend_weeks(w, f)) / 4.35)))
		card.add_child(UIKit.label("Nos últimos %s" % Fmt.plural(months, "mês", "meses"), "Caps"))
		var keys := tr.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(tr[a]) > int(tr[b]))
		# Os que mais subiram e os que mais caíram (a lista inteira vira parede de texto).
		var ups: Array = keys.filter(func(k: String) -> bool: return int(tr[k]) > 0).slice(0, 5)
		var downs: Array = keys.filter(func(k: String) -> bool: return int(tr[k]) < 0)
		downs = downs.slice(maxi(0, downs.size() - 4))
		var fl := UIKit.flow(8)
		for k: String in ups + downs:
			var d := int(tr[k])
			fl.add_child(UIKit.pill("%s %s" % [String(Fighter.ATTR_NAMES.get(k, k)), Fmt.signed(d)], UIColors.GREEN if d > 0 else UIColors.RED, 19))
		card.add_child(fl)
		var rest := keys.size() - ups.size() - downs.size()
		if rest > 0:
			card.add_child(UIKit.label("e mais %s com mudança menor." % Fmt.plural(rest, "atributo", "atributos"), "Muted"))
	elif w.is_user_fighter(f) or w.is_followed(f):
		card.add_child(UIKit.label("Sem mudança nos últimos três meses.", "Muted", true))
	return UIKit.card_panel(card)


## Números da carreira, no padrão das estatísticas do MMA, ao lado da média da categoria.
## Marcos: os que chegaram no jogo (com data), o que ele já trazia e os próximos ao alcance.
func _marks_card(w: GameWorld, f: Fighter) -> Control:
	CareerStats.ensure_marks(w, f)
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Marcos da carreira", "Section"))
	var dated: Array = f.marks.filter(func(m: Array) -> bool: return int(m[1]) >= 0)
	dated.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	for m: Array in dated.slice(0, 8):
		var row := UIKit.hbox(8)
		row.custom_minimum_size.y = 44
		row.add_child(UIKit.icon_rect("medal", 22, UIColors.GOLD))
		var nm := UIKit.label(CareerStats.mark_name(String(m[0])), "", true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var d := GameWorld.date_of(int(m[1]), 5)
		row.add_child(UIKit.label(Fmt.month_year(int(d["month"]), int(d["year"])), "Caps"))
		card.add_child(row)
	if dated.size() > 8:
		card.add_child(UIKit.label("e mais %d." % (dated.size() - 8), "Muted"))
	var past := CareerStats.past_summary(f)
	if not past.is_empty():
		card.add_child(UIKit.label("Antes do jogo", "Caps"))
		card.add_child(UIKit.label(" · ".join(past), "Small", true))
	if dated.is_empty() and past.is_empty():
		card.add_child(UIKit.label("Os marcos aparecem aqui conforme a carreira anda.", "Muted", true))
	if f.retired:
		return UIKit.card_panel(card)
	var nxt := CareerStats.next_marks(f)
	if not nxt.is_empty():
		card.add_child(UIKit.label("A seguir", "Caps"))
		for it: Array in nxt:
			card.add_child(UIKit.kv(String(it[0]), "%d de %d" % [int(it[1]), int(it[2])]))
			card.add_child(UIKit.bar(float(it[1]), float(it[2]), UIColors.GOLD, 6))
	return UIKit.card_panel(card)


func _treino(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	if not Camp.contact_ok(f):
		var note := I18n.t("Treino leve, sem contato, durante a suspensão médica.") if f.injury.is_empty() else I18n.t("Treino interrompido durante a recuperação da lesão.")
		c.add_child(UIKit.colored(note + " " + I18n.t("As escolhas de intensidade e sparring valem após a liberação."), UIColors.ORANGE, "Small", true))
	if Camp.bout_of(w, f) != null:
		c.add_child(_camp_card(w, f))
	else:
		c.add_child(UIKit.label("Sem luta marcada.", "Small", true))
	c.add_child(UIKit.section_header("Foco do treino"))
	var items: Array = []
	for k: String in Development.FOCUS:
		var fo: Dictionary = Development.FOCUS[k]
		items.append([k, String(fo["name"]), String(fo["help"])])
	c.add_child(UIKit.option_grid(items, String(f.training.get("focus", "equilibrado")), func(k: String):
		f.training["focus"] = k
		Tutorial.mark(world(), "treino")
		refresh(), 2, true, true))
	c.add_child(UIKit.section_header("Intensidade"))
	c.add_child(UIKit.segment([["0", I18n.tc("treino", "Leve")], ["1", "Normal"], ["2", I18n.tc("treino", "Pesado")]], str(int(f.training.get("intensity", 1))), func(k: String):
		f.training["intensity"] = int(k)
		Tutorial.mark(world(), "treino")
		refresh()))
	var txt: String = ["Evolui devagar, quase sem risco de lesão. Bom na semana antes da luta.", "O ritmo de sempre.", "Evolui mais rápido, mas a condição física cai e o risco de lesão sobe."][int(f.training.get("intensity", 1))]
	if Camp.contact_ok(f):
		c.add_child(UIKit.label(txt, "Small", true))
	# Peso, dieta e a categoria: quanto ele corta e o que isso cobra.
	c.add_child(CareerKit.diet_card(w, f, refresh))
	var t := w.user_team()
	var staff := UIKit.card("Card", UITokens.S1)
	staff.add_child(UIKit.label("Quem treina", "Section"))
	for role: String in ["striking", "wrestling", "jiujitsu", "fisico"]:
		var s := t.staff_of(role)
		staff.add_child(UIKit.kv(StaffMarket.role_name(role), String(s["name"]) + " (%d)" % int(s["quality"]) if not s.is_empty() else "ninguém", UIColors.TEXT if not s.is_empty() else UIColors.ORANGE))
	var mk := Morale.train_k(w, f)
	staff.add_child(UIKit.kv("Moral no treino", "%s (%s%d%%)" % [Morale.label(f).to_lower(), "+" if mk >= 1.0 else "", int(round((mk - 1.0) * 100.0))], UIColors.GREEN if mk >= 1.03 else (UIColors.RED if mk <= 0.97 else UIColors.TEXT)))
	c.add_child(UIKit.card_panel(staff))
	# O que a casa enxerga do futuro dele (pela faixa do potencial, não pelo número escondido).
	var est := Scouting.estimate(w, f)
	var gap := float(est.get("mid", f.level())) - float(f.level())
	var age := w.age_of(f)
	var pk := Scouting.peak_guess(w, f)
	var outlook := "Ainda tem bastante para crescer." if gap > 8 and age < 28 else ("Perto do auge: treino mantém mais do que melhora." if age >= 29 else "Cresce aos poucos.")
	if pk > 0 and age > pk + 1:
		outlook = "Passou do auge: velocidade, fôlego e queixo começam a cair."
	c.add_child(UIKit.label(outlook, "Muted", true))


## Camp: as semanas antes da luta marcada. Foco, onde treinar, sparring e o que isso rende na noite.
func _camp_card(w: GameWorld, f: Fighter) -> Control:
	var b := Camp.bout_of(w, f)
	var o := w.fighter(b.other(f.id))
	var ev := w.event(b.event_id)
	var cp := Camp.ensure(w, f)
	var team := w.user_team()
	var card := UIKit.card("CardHighlight", UITokens.S2)
	card.add_child(UIKit.label("Camp para a luta", "Section"))
	card.add_child(UIKit.label("Contra %s · %s · %s" % [o.display_name(), ev.name if ev != null else "", w.weeks_from_now(b.week)], "Small", true))
	var pts := float(cp.get("pts", 0.0))
	var left := Camp.weeks_left(w, f)
	var gain := Camp.week_gain(w, f, team)
	var proj := minf(100.0, pts + gain * left)
	var wait := Camp.starts_in(w, f)
	if wait > 0:
		card.add_child(UIKit.label("O camp começa em %s." % Fmt.plural(wait, "semana", "semanas"), "Small", true))
	card.add_child(_camp_timeline(left))
	card.add_child(UIKit.kv("Forma até aqui", "%d%%" % int(round(pts))))
	card.add_child(UIKit.bar(pts, 100.0, UIColors.GOLD, 10))
	if left > 0:
		card.add_child(UIKit.kv("Na noite da luta", "%d%% · %s" % [int(round(proj)), Camp.label(proj)], UIColors.GREEN if proj >= 65.0 else (UIColors.ORANGE if proj < 45.0 else UIColors.TEXT)))
	else:
		card.add_child(UIKit.label("Semana da luta.", "Small", true))
	card.add_child(UIKit.label("Foco", "Caps"))
	var items: Array = []
	for k: String in Camp.FOCUS_ORDER:
		items.append([k, String(Camp.FOCUS[k]["name"]), String(Camp.FOCUS[k]["help"])])
	card.add_child(UIKit.option_grid(items, String(cp.get("focus", "plano")), func(k: String):
		cp["focus"] = k
		refresh(), 1, true, true))
	card.add_child(UIKit.label("Onde", "Caps"))
	var pitems: Array = []
	for k: String in Camp.PLACE_ORDER:
		var pd: Dictionary = Camp.PLACES[k]
		var sub := String(pd["help"])
		if k != "casa":
			var teach: PackedStringArray = []
			for a: String in (pd["bonus"] as Dictionary):
				teach.append(String(Fighter.ATTR_NAMES.get(a, a)).to_lower().replace("qi de luta", "QI de luta"))
			sub = "%s · %s/sem · técnicos %d · ensina %s" % [String(pd["where"]).get_slice(",", 1).strip_edges(), Fmt.money(Camp.away_cost(w, f, k)), int(pd["q"]), ", ".join(teach)]
		else:
			sub = "Técnicos da casa, nível %d. De graça." % int(round(Morale.gym_quality(w, team)))
		pitems.append([k, String(pd["name"]), sub])
	card.add_child(UIKit.option_grid(pitems, Camp.place_of(cp), func(k: String):
		cp["place"] = k
		refresh(), 1))
	var sug := Camp.suggest_place(f, o, String(cp.get("focus", "plano")))
	if Camp.place_of(cp) != sug and sug != "casa":
		card.add_child(UIKit.colored("Para este foco e este adversário, o técnico indica: %s." % Camp.place_name(sug), UIColors.ACCENT, "Small", true))
	if ev != null:
		var route := FightJourney.forecast(w, f, b)
		var details := FightJourney.summary(route)
		if details != "" or route.can_adapt:
			card.add_child(UIKit.label(I18n.t("Viagem para %s") % ev.city, "Caps"))
			if details != "":
				card.add_child(UIKit.label(details, "Small", true))
			if route.can_adapt and left > 0:
				card.add_child(UIKit.segment([["0", I18n.t("Na semana")], ["1", I18n.t("7 dias antes")]], "1" if route.early else "0", func(k: String):
					cp["early"] = k == "1"
					refresh()))
				card.add_child(UIKit.label(I18n.t("Chegar antes reduz o desgaste. A hospedagem custa %s na última semana de camp.") % Fmt.money(FightJourney.price(w, f)), "Meta", true))
	# Parceiro de sparring da casa (de graça).
	var opts := Camp.partner_options(w, f, o)
	if not opts.is_empty():
		card.add_child(UIKit.label("Parceiro da casa", "Caps"))
		var pseg: Array = [["-1", "Ninguém"]]
		for m: Fighter in opts.slice(0, 3):
			pseg.append([str(m.id), m.short_name()])
		var cur_p := Camp.partner(w, f)
		card.add_child(UIKit.segment(pseg, str(cur_p.id) if cur_p != null else "-1", func(k: String):
			cp["partner"] = int(k)
			refresh()))
		if cur_p != null:
			var fit := Camp.partner_fit(cur_p, o)
			card.add_child(UIKit.label("%s: forma %+d%% por semana%s." % [cur_p.short_name(), int(round((fit - 1.0) * 100.0)), ", luta parecido com %s" % o.short_name() if fit >= 1.12 else ""], "Small", true))
	card.add_child(UIKit.label("Sparring", "Caps"))
	if not Camp.contact_ok(f):
		card.add_child(UIKit.label(I18n.t("Pausado sem cobrança até a liberação."), "Small", true))
	else:
		card.add_child(UIKit.segment([["0", "Só os da casa"], ["1", "Contratado · %s/sem" % Fmt.money(Camp.spar_cost(w, f))]], "1" if bool(cp.get("spar", false)) else "0", func(k: String):
			cp["spar"] = k == "1"
			refresh()))
		card.add_child(UIKit.label("Imitam %s: forma 20%% mais rápida, pequeno risco de lesão." % o.short_name(), "Small", true))
	card.add_child(UIKit.label("Polimento", "Caps"))
	card.add_child(UIKit.segment([["1", "Treino leve no fim"], ["0", "Manter o ritmo"]], "1" if bool(cp.get("taper", true)) else "0", func(k: String):
		cp["taper"] = k == "1"
		refresh()))
	# O que isso rende na noite.
	var focus := String(cp.get("focus", "plano"))
	var at_proj: Dictionary = (cp.get("at", {}) as Dictionary).duplicate()
	var pl_now := Camp.place_of(cp)
	at_proj[pl_now] = int(at_proj.get(pl_now, 0)) + left
	var lines := Camp.gain_lines(Camp.mods_for(proj if left > 0 else pts, focus, f, o, b, Camp.has_sparring(f), Facilities.video_k(team), at_proj))
	if focus == "peso":
		lines.insert(0, "corte de peso %d%% mais leve" % int(round(clampf((proj if left > 0 else pts) / 100.0, 0.0, 1.0) * 80.0)))
	card.add_child(UIKit.label("O que rende na noite", "Caps"))
	card.add_child(UIKit.label(", ".join(lines) + "." if not lines.is_empty() else "Quase nada: o camp está curto demais.", "", true))
	var remaining := Camp.remaining_cost(w, f)
	if remaining > 0.0:
		card.add_child(UIKit.kv(I18n.t("Previsão até a luta"), Fmt.money(remaining), UIColors.ORANGE if remaining > team.balance else UIColors.TEXT))
	if float(cp.get("cost", 0.0)) > 0.0:
		card.add_child(UIKit.kv("Gasto até aqui", Fmt.money(float(cp["cost"]))))
	var lg: Array = cp.get("log", [])
	if not lg.is_empty():
		card.add_child(UIKit.label("Diário do camp", "Caps"))
		var recent := lg.slice(maxi(0, lg.size() - 3))
		recent.reverse()
		for e: Array in recent:
			card.add_child(UIKit.kv("%s · %s" % [String(e[3]), Camp.place_name(String(e[2]))], "+%d de forma" % int(round(float(e[1])))))
	card.add_child(UIKit.label("Condição física hoje: %d%%." % int(f.condition), "Small", true))
	return UIKit.card_panel(card)


## As oito semanas do camp em três fases (base, específico, polimento), com a semana de hoje.
func _camp_timeline(left: int) -> Control:
	var h := UIKit.hbox(3)
	var now := Camp.WEEKS - left
	for i in Camp.WEEKS:
		var wl := Camp.WEEKS - i
		var ph := Camp.phase(wl)
		var col: Color = {"Base": UIColors.BLUE, "Específico": UIColors.ACCENT, "Polimento": UIColors.GREEN}.get(ph, UIColors.LINE)
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(0, 10)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.color = col if i < now else Color(col, 0.25)
		r.tooltip_text = I18n.t(ph)
		h.add_child(r)
	var v := UIKit.vbox(2)
	v.add_child(h)
	v.add_child(UIKit.label("Fase: %s · base, específico e polimento" % Camp.phase(left).to_lower(), "Small", true))
	return v


func _contrato(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Contrato", "Section"))
	var cut := float(f.contract.get("cut", 0.2))
	card.add_child(UIKit.kv("Fatia das bolsas para a equipe", "%d%%" % int(round(cut * 100.0))))
	var left := int(f.contract.get("fights", 0))
	card.add_child(UIKit.kv("Lutas restantes", str(maxi(0, left)), UIColors.RED if left <= 0 else UIColors.TEXT))
	c.add_child(UIKit.card_panel(card))
	if left <= 1:
		c.add_child(UIKit.label("Contrato no fim: pode sair a qualquer semana.", "Small", true))
		c.add_child(UIKit.button("Renovar por 5 lutas (20%)", "GhostButton", func():
			var r := Signing.renew(w, f, 0.2, 5)
			UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
			if not bool(r["ok"]):
				UIManager.back()
			else:
				refresh()))
	c.add_child(UIKit.button("Rescindir contrato", "DangerButton", func():
		var snapshot := Signing.exit_snapshot(w, f)
		if snapshot.is_empty():
			refresh()
			return
		UIManager.confirm("Rescindir com %s?" % f.display_name(), Signing.exit_text(snapshot), "Rescindir agora", func():
			var result := Signing.terminate_user(w, f, snapshot)
			UIManager.toast(String(result.text), UIColors.GREEN if bool(result.ok) else UIColors.RED)
			if bool(result.ok):
				Inbox.scan(w)
				GameManager.save_now()
				# A ficha continua acessível, mas o atleta já não é da equipe.
				_tab = "ficha"
			refresh())))


func _actions(w: GameWorld, f: Fighter) -> void:
	var foot := footer()
	if w.is_president():
		_president_actions(w, f, foot)
		return
	if w.is_user_fighter(f):
		var offers := w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id)
		if not offers.is_empty():
			var lot := OfferRead.siblings(w, offers[0])
			if lot.size() >= 2:
				var sid := OfferRead.set_of(offers[0])
				foot.add_child(UIKit.button("Comparar caminhos (%d)" % lot.size(), "PrimaryButton", func(): UIManager.push("offer_set", {"set": sid})))
			else:
				foot.add_child(UIKit.button("Ver proposta (%d)" % offers.size(), "PrimaryButton", func(): UIManager.push("offer", {"id": int(offers[0]["id"])})))
		elif f.bout_id < 0 and f.is_pro():
			foot.add_child(UIKit.button("Desafiar alguém", "PrimaryButton", func(): UIManager.push("rankings", {"challenger": f.id, "div": f.division})))
		else:
			hide_footer()
		return
	if Signing.block_reason(w, f).is_empty():
		foot.add_child(UIKit.button("Fazer proposta", "PrimaryButton", func(): ContractSheet.open(w, f, func(): refresh())))
		return
	var mine := w.user_fighters().filter(func(m: Fighter) -> bool: return m.division == f.division)
	if not mine.is_empty() and not f.retired:
		foot.add_child(UIKit.button("Desafiar", "PrimaryButton", func(): UIManager.push("challenge", {"target": f.id})))
	else:
		hide_footer()



## Presidente: marcar luta para este lutador na próxima noite da liga em que ele pode lutar, ou
## ver o card em que ele já está.
func _president_actions(w: GameWorld, f: Fighter, foot: VBoxContainer) -> void:
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var ev := w.event(b.event_id)
		if ev != null and ev.tier == 2:
			foot.add_child(UIKit.button("Ver o card da %s" % ev.name, "GhostButton", func(): UIManager.push("org_event", {"id": ev.id})))
		else:
			foot.add_child(UIKit.button("Ver o card da %s" % (ev.name if ev != null else "noite"), "GhostButton", func(): UIManager.push("event", {"id": b.event_id})))
		return
	if not Org.eligible(w, f) or not f.injury.is_empty() or f.retired:
		hide_footer()
		return
	var target: FightEvent = null
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.week - w.week >= 2 and Org.event_bouts(w, ev).size() < ev.slots and Matchmaker.ready_to_book(w, f, ev.week - w.week) and f.suspension <= ev.week - w.week:
			target = ev
			break
	if target == null:
		hide_footer()
		return
	var tid := target.id
	foot.add_child(UIKit.button("Marcar luta na %s" % target.name, "PrimaryButton", func(): UIManager.push("book", {"event": tid, "a": f.id})))


## Nota em repouso e referência da categoria no momento da consulta.
func _skills(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(I18n.t("Técnicas de luta"), "Section"))
	card.add_child(UIKit.segment([["0", "Em pé"], ["1", "Clinch e quedas"], ["2", "Chão"]], str(_skill_group), func(k: String):
		_skill_group = int(k)
		refresh()))
	if _skill_group == 0:
		var names: Dictionary = Styles.profile(f).names
		for school in [f.base, f.base2]:
			if school == "":
				continue
			var replies: Array = Styles.base(school).get("answers", [])
			if replies.size() != 3:
				continue
			var sequence: Array[String] = []
			for i in 3:
				var code: String = replies[i]
				var move: String = names.get(code, String(FightEngine.STRIKE_NAMES.get(code, "um golpe")).split(" ", true, 1)[1])
				sequence.append(I18n.t(["Longa", "Média", "Curta"][i]) + " · " + I18n.t(move))
			card.add_child(_fact(I18n.t("Contragolpes") + " · " + I18n.t(Styles.base(school).name), "\n".join(sequence)))
	var rivals: Array[Fighter] = []
	for id: int in (w.rankings.get(f.division, []) as Array).slice(0, 15):
		var rival := w.fighter(id)
		if rival != null and rival != f:
			rivals.append(rival)
	for id: String in FightSkills.GROUPS[_skill_group][1]:
		var score := FightSkills.rating(f, id)
		var average := 0.0
		for other: Fighter in rivals:
			average += FightSkills.rating(other, id) / rivals.size()
		var line := UIKit.hbox(10)
		var title := UIKit.label(I18n.t(FightSkills.NAMES[id]), "H3", true)
		line.add_child(title)
		if not rivals.is_empty():
			var delta := roundi(score) - roundi(average)
			line.add_child(UIKit.colored(Fmt.signed(delta), UIColors.GREEN if delta > 0 else (UIColors.RED if delta < 0 else UIColors.MUTED), "Caps"))
		var value := UIKit.label(str(roundi(score)), "Section")
		value.custom_minimum_size.x = 46
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		var item := UIKit.vbox(3)
		item.add_child(line)
		var bar := UIKit.bar(score, 100.0, UIColors.TEXT, 9)
		if not rivals.is_empty():
			var mark := ColorRect.new()
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.color = UIColors.ACCENT
			mark.anchor_left = average / 100.0
			mark.anchor_right = mark.anchor_left
			mark.anchor_bottom = 1.0
			mark.offset_left = -2
			mark.offset_right = 2
			mark.offset_top = -3
			mark.offset_bottom = 3
			bar.add_child(mark)
		item.add_child(bar)
		var sources: PackedStringArray = []
		for key: String in FightSkills.KEYS[id]:
			sources.append("%s %d" % [I18n.t(Fighter.ATTR_NAMES[key]), roundi(f.a(key))])
		item.add_child(UIKit.colored("  ·  ".join(sources), UIColors.MUTED, "Small", true))
		card.add_child(item)
	return UIKit.card_panel(card)


func _talk_weight(w: GameWorld, f: Fighter) -> void:
	var opts := []
	for step: int in [1, -1]:
		var target := WeightPlan.neighbor(f, step)
		if target == "" or (w.plays_ufc() and not Promotions.has_division(w, target)):
			continue
		var label := ("Subir para os %s" if step > 0 else "Descer para os %s") % Matchmaker.division_name(target, true)
		if f.division == "F66" and target == "F61" and w.plays_ufc():
			label = "Descer ao galo para tentar entrar no UFC"
		opts.append({"text":label, "style":"GhostButton", "cb":_weight_offer.bind(w, f, target)})
	if int(w.champions.get(f.division, -1)) == f.id and WeightPlan.neighbor(f, 1) != "":
		opts.push_front({"text":"Disputar o cinturão de cima", "style":"PrimaryButton", "cb":_title_offer.bind(w, f)})
	opts.append({"text":"Cancelar", "style":"GhostButton"})
	UIManager.dialog(f.short_name(), "Que mudança você tem em mente?", opts)


func _weight_offer(w: GameWorld, f: Fighter, target: String) -> void:
	var why := WeightPlan.talk_block(w, f, target)
	var cut := WeightPlan.cut_for(f, target)
	var text := "Corte previsto de %.1f%% · %s. " % [cut * 100, WeightPlan.cut_label(cut)]
	if why != "":
		UIManager.dialog(f.short_name(), text + why, [{"text":"Voltar", "style":"GhostButton"}])
		return
	if not WeightPlan.size_mods(f, WeightPlan.limit_of(target)).is_empty():
		text += "Vou enfrentar gente maior e perder força. Mesmo assim, aceito testar os %s." % Matchmaker.division_name(target, true)
	elif target == WeightPlan.neighbor(f, 1):
		text += "Com menos peso para cortar, aceito subir para os %s." % Matchmaker.division_name(target, true)
	else:
		text += "Vou precisar ajustar a preparação. Aceito descer para os %s." % Matchmaker.division_name(target, true)
	if int(w.champions.get(f.division, -1)) == f.id:
		text += " Com a troca definitiva, meu cinturão fica vago."
	if w.plays_ufc() and not Promotions.on_roster(w, f):
		text += " A troca não garante contrato. Confira os requisitos na ficha depois da mudança."
	UIManager.confirm(f.short_name(), text, "Confirmar mudança", func():
		UIManager.toast(WeightPlan.talk(w, f, target))
		GameManager.save_now()
		refresh())


func _title_offer(w: GameWorld, f: Fighter) -> void:
	var plan := Superfight.proposal(w, f)
	if plan.reason != "":
		UIManager.dialog(f.short_name(), plan.reason, [{"text":"Voltar", "style":"GhostButton"}])
		return
	var ev: FightEvent = plan.event
	var other: Fighter = plan.opponent
	var text := "Quero enfrentar %s pelo título dos %s sem deixar meu cinturão. %s · %s · 5 rounds." % [other.display_name(), Matchmaker.division_name(other.division, true), ev.name, GameWorld.fight_date_text(ev.week)]
	UIManager.confirm(f.short_name(), text, "Marcar superluta", func():
		UIManager.toast(Superfight.accept(w, f, ev.id, other.id))
		GameManager.save_now()
		refresh())
