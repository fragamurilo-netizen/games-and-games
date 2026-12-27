extends BaseScreen
## Tela inicial: a marca sob a luz da arena, continuar a carreira salva, começar outra, opções e
## créditos. Na primeira vez que aparece depois de o app abrir, a abertura passa por cima.

## A abertura só toca uma vez por vez que o app abre.
static var opened := false

const MenuArt := preload("res://scripts/ui/components/menu_art.gd")
const Photos := preload("res://scripts/ui/components/cover_photo.gd")
const COVERS := Photos.COVERS
var _cover := Photos.ART.size() if Photos.custom("alex-pereira") else 0
static var _poster_index := 0
var _poster_pair := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	var arena := ColorRect.new()
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.color = Color.BLACK
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ArenaArt.mount(arena, ArenaArt.Scene.ARENA, 0.62)
	ArenaArt.shade(arena, 0.24, 0.81, true)
	add_child(arena)
	move_child(arena, 0)
	max_content_width = 1620.0
	_margin_node.add_theme_constant_override(&"margin_top", UITokens.S2)
	_margin_node.add_theme_constant_override(&"margin_bottom", UITokens.S2)
	scroll().resized.connect(_fit_height)


func on_show() -> void:
	super.on_show()
	if opened:
		return
	opened = true
	if not AppSettings.intro or not Anim.on() or UIManager.main == null:
		return
	var intro := IntroOverlay.new()
	UIManager.main.modal_host.add_child(intro)
	# Os cartões do menu entram de novo quando a abertura começa a sair.
	intro.leaving.connect(func():
		intro_pending = true
		play_intro())


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	var wide := UILayout.is_landscape()
	var actions := _actions()
	if wide:
		var row := UIKit.hbox(UITokens.S5)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		actions.custom_minimum_size.x = clampf(UILayout.viewport.x * 0.405, 488, 580)
		actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_gallery())
		row.add_child(actions)
		c.add_child(row)
	else:
		c.add_child(_gallery())
		c.add_child(actions)
	_fit_height.call_deferred()


## A troca só reconstrói a arte. O foco, a posição da página, os botões e o save
## selecionado ficam intactos. A última capa é a dupla animada do próprio jogo.
func _gallery() -> Control:
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := Control.new()
	stage.custom_minimum_size.y = 288.0
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stage)
	if not AppSettings.world_real:
		var duo := _faceoff(142)
		stage.add_child(duo)
		duo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var brand := BrandLogo.new(98, 112, true)
		stage.add_child(brand)
		brand.position = Vector2(14,4)
		return v
	var bar := UIKit.hbox(4)
	var indicators := Control.new()
	indicators.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	indicators.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indicators.draw.connect(func():
		var step := minf(46.0, indicators.size.x / (COVERS.size() + 1))
		for i in COVERS.size() + 1:
			var at := indicators.size * 0.5 + Vector2(step * (i - COVERS.size() * 0.5) - step * 0.4, -2)
			indicators.draw_rect(Rect2(at, Vector2(step * 0.8, 5)), UIColors.L_RED if _cover == i else UIColors.ON_INK_MUTED.darkened(0.43)))
	for dir: int in [-1, 1]:
		var arrow := UIKit.button("", "GhostButton", func():
			_cover = posmod(_cover + dir, COVERS.size() + 1)
			_fill_cover(stage)
			indicators.queue_redraw())
		arrow.icon = UIKit.icon("back" if dir < 0 else "forward")
		arrow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.accessibility_name = I18n.t("Capa anterior") if dir < 0 else I18n.t("Próxima capa")
		arrow.custom_minimum_size = Vector2(88, 58)
		arrow.add_theme_constant_override(&"icon_max_width", 23)
		arrow.flat = true
		bar.add_child(arrow)
		if dir < 0:
			bar.add_child(indicators)
	v.add_child(bar)
	_fill_cover(stage)
	return v


func _fill_cover(stage: Control) -> void:
	UIKit.clear(stage)
	if _cover == COVERS.size():
		var live := _faceoff(142)
		stage.add_child(live)
		live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var pic := Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(pic)
	var athlete: Array = COVERS[_cover]
	Photos.apply_filter(pic)
	pic.draw.connect(func(): Photos.draw(pic, athlete[0], true))
	# Duas áreas de leitura fora da linha dos olhos. A foto e o letreiro
	# permanecem estáticos, inclusive com a abertura e os efeitos ligados.
	pic.draw.connect(func():
		var s := pic.size
		for top: bool in [false, true]:
			var a := 0.0 if top else s.y
			var b := s.y * (0.30 if top else 0.53)
			pic.draw_polygon(PackedVector2Array([Vector2(0, a), Vector2(s.x, a), Vector2(s.x, b), Vector2(0, b)]),
				PackedColorArray([Color(0,0,0,0.89), Color(0,0,0,0.28 if top else 0.80), Color(0,0,0,0), Color(0,0,0,0)])))
	ArenaArt.rail(pic, Color("#F21B2F"), Color("#FFFFFF"))
	var logo := BrandLogo.new(116, 118, true)
	logo.word_a.add_theme_color_override(&"font_color", UIColors.ON_INK)
	pic.add_child(logo)
	var nameplate := UIKit.vbox(0)
	var meta := UIKit.hbox(12)
	var flag := UIKit.flag(athlete[2], 35)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta.add_child(flag)
	var weight := UIKit.colored(I18n.t(athlete[3]), Color("#EEEDF1"))
	weight.add_theme_font_override(&"font", BrandLogo.font(680, 87, 2))
	weight.add_theme_font_size_override(&"font_size", 23)
	meta.add_child(weight)
	nameplate.add_child(meta)
	var caption := UIKit.colored(athlete[1], Color.WHITE)
	caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	caption.add_theme_font_override(&"font", Fonts.display())
	caption.add_theme_font_size_override(&"font_size", 66)
	nameplate.add_child(caption)
	pic.add_child(nameplate)
	var fit := func():
		var extent := logo.full_size()
		logo.size = extent
		logo.place()
		var k := minf((pic.size.x * 0.48) / extent.x, (pic.size.y * 0.16) / extent.y)
		logo.scale = Vector2.ONE * k
		var inset := minf(pic.size.x, pic.size.y) * 0.056
		logo.position = Vector2(inset, inset)
		nameplate.reset_size()
		var n := minf(minf(1.0, pic.size.x * 0.88 / nameplate.size.x), pic.size.y * 0.28 / nameplate.size.y)
		nameplate.scale = Vector2.ONE * n
		nameplate.position = Vector2(inset, pic.size.y - inset - nameplate.size.y * n)
	pic.resized.connect(fit)
	fit.call_deferred()


## O conteúdo ocupa pelo menos a altura da tela, para os botões assentarem embaixo.
func _fit_height() -> void:
	var sc := scroll()
	var c := content()
	if sc == null or c == null or _margin_node == null:
		return
	var pad := _margin_node.get_theme_constant(&"margin_top") + _margin_node.get_theme_constant(&"margin_bottom")
	c.custom_minimum_size.y = maxf(0.0, sc.size.y - pad)


## Dois lutadores frente a frente sob o refletor, na guarda de cada um, vivos: a cara do jogo
## antes de qualquer menu. Ocupa o espaço que sobra entre a marca e os botões.
func _faceoff(px: int) -> Control:
	var w := GameWorld.new()
	# A dupla só muda ao voltar ao menu. Redimensionar ou girar não
	# troca a arte nem mexe nos sorteios da carreira.
	if _poster_pair < 0:
		_poster_pair = _poster_index
		_poster_index = (_poster_index + 1) % 4
	var div: String = ["M77", "F57", "M93", "F61"][_poster_pair]
	w.rng.seed = 90210 + 157 * _poster_pair
	var fa := FighterGenerator.make(w, div, 78.0, 27, false, "BRA")
	var fb := FighterGenerator.make(w, div, 78.0, 29, false, "USA")
	var sides := [fa.last.to_upper(), fb.last.to_upper()]
	fa.base = "muay_thai"
	fb.base = "boxe"
	var st := FighterStage.of(w, [fa, fb])
	var kits := [[Color("#B3262E"), Color("#F1F0EC")], [Color("#1F3A6E"), Color("#F1F0EC")]]
	for i in 2:
		var r: Rig2D = st.rigs[i]
		r.shorts = kits[i][0]
		r.trim = kits[i][1]
		r.corner = kits[i][0]
		r.sheen = 0.5
	st.gap = 4.10
	st.floor_ratio = 0.965
	st.need_w = 8.12
	st.cone = false
	var art := Control.new()
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ArenaArt.mount(art, ArenaArt.Scene.DUEL)
	art.custom_minimum_size.y = px
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.add_child(st)
	st.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# O placar é independente do palco. As duas fichas cabem mesmo com carreira salva.
	var holder := UIKit.vbox(0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var strip := UIKit.hbox(UITokens.S2)
	for i in 2:
		var title := UIKit.vbox(0)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var heading := UIKit.fit_font(UIKit.label(sides[i], "Screen"), UITokens.F_BODY_SMALL)
		heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var style := UIKit.kicker(I18n.t("Muay Thai" if i == 0 else "Boxe"), UIColors.ON_INK_MUTED)
		var fg := UIKit.flag("BRA" if i == 0 else "USA", 38)
		fg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title.add_child(heading)
		title.add_child(style)
		if i == 0:
			strip.add_child(fg)
			strip.add_child(title)
		else:
			strip.add_child(UIKit.colored("VS", UIColors.INK_ACCENT, "Section"))
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			style.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			strip.add_child(title)
			strip.add_child(fg)
	holder.add_child(art)
	holder.add_child(UIKit.margin(strip, UITokens.S2, UITokens.S1, UITokens.S2, 0))
	return holder


func _actions() -> VBoxContainer:
	var box := UIKit.vbox(UITokens.S2)
	# O "Continuar" abre o espaço jogado por último; se ele estiver vazio, o primeiro ocupado.
	if not GameManager.has_career():
		var last := AppSettings.last_slot
		if not GameManager.slot_used(last):
			for n in range(1, GameManager.SLOTS + 1):
				if GameManager.slot_used(n):
					last = n
					break
		GameManager.use_slot(last, false)
	var used := 0
	for n in range(1, GameManager.SLOTS + 1):
		if GameManager.slot_used(n):
			used += 1
	if GameManager.has_save():
		var meta := GameManager.save_summary()
		if not meta.is_empty():
			var summary := UIKit.hbox(UITokens.S2)
			var name_tag := String(meta.get("team", ""))
			var role := _save_role(meta)
			var slot := UIKit.vbox(0)
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.add_child(UIKit.kicker("%02d   /   %s" % [GameManager.slot, role], UIColors.ON_INK_MUTED))
			var name_label := UIKit.fit_font(UIKit.label(name_tag, "Section"), UITokens.F_BODY_SMALL)
			name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			slot.add_child(name_label)
			summary.add_child(slot)
			var details := UIKit.vbox(0)
			var date := UIKit.colored(GameWorld.week_short(int(meta.get("week", 0))), UIColors.ON_INK_MUTED, "Meta")
			date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			details.add_child(date)
			var budget := UIKit.label(Fmt.money(float(meta.get("balance", 0.0))), "Section")
			budget.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			details.add_child(budget)
			summary.add_child(details)
			var saved := UIKit.tap_row(summary, _slots_sheet, "Card")
			saved.find_child("Tap", true, false).accessibility_name = I18n.t("Carreiras")
			box.add_child(saved)
		box.add_child(UIKit.button("Continuar", "PrimaryButton", func(): _open_slot(GameManager.slot)))
	if used >= 2:
		box.add_child(UIKit.button("Carreiras (%d de %d)" % [used, GameManager.SLOTS], "GhostButton", _slots_sheet))
	var has_save := GameManager.has_save()
	var sports := UIKit.hbox(10)
	var mma := UIKit.button("Carreira MMA", "GhostButton" if has_save else "PrimaryButton", func():
		var free := GameManager.free_slot()
		if free > 0:
			UIManager.push("new_career", {"slot": free})
		else:
			_slots_sheet(true))
	mma.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if has_save:
		sports.add_child(mma)
	else:
		mma.custom_minimum_size.y = 90
		mma.add_theme_font_size_override(&"font_size", 36)
		mma.icon = UIKit.icon("forward")
		mma.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mma.add_theme_constant_override(&"icon_max_width", 25)
		box.add_child(mma)
	var fights := UIKit.hbox(UITokens.S2)
	for entry: Array in [["Luta rápida", "quick_fight"], ["Noite de lutas", "fight_night"]]:
		var btn := UIKit.button(I18n.t(entry[0]), "InkButton", UIManager.push.bind(entry[1]))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override(&"font_size", 26)
		UIKit.shrink_button(btn)
		var tint := FightHud.corner_color(fights.get_child_count())
		btn.draw.connect(func(): btn.draw_rect(Rect2(0, btn.size.y - 4, btn.size.x, 4), tint))
		fights.add_child(btn)
	box.add_child(fights)
	var boxing := UIKit.button("Boxe", "GhostButton", func(): UIManager.push("boxing"), "glove")
	boxing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sports.add_child(boxing)
	if not has_save and Promotions.licensed():
		var roster := UIKit.button(I18n.t("Editor"), "GhostButton", UIManager.push.bind("world_editor"), "users")
		roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sports.add_child(roster)
	box.add_child(sports)
	if has_save or Promotions.licensed():
		box.add_child(UIKit.button("Pesquisar lutadores", "GhostButton", _search_athletes, "search"))
	var row := UIKit.hbox(UITokens.S2)
	var shortcuts := [["Opções", "settings", "gear"], ["Créditos", "credits", "info"]]
	if has_save and Promotions.licensed():
		shortcuts.push_front(["Editor", "world_editor", "users"])
	for item: Array in shortcuts:
		var b := UIKit.button(I18n.t(String(item[0])), "GhostButton", func(): UIManager.push(String(item[1])), String(item[2]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if shortcuts.size() > 2:
			b.add_theme_font_size_override(&"font_size", 22)
			b.icon = null
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			UIKit.shrink_button(b)
		row.add_child(b)
	box.add_child(row)
	for action: Node in box.get_children():
		if action is Button:
			_action_style(action)
		elif action is HBoxContainer:
			for btn: Node in action.get_children():
				if btn is Button:
					_action_style(btn)
	var ver := UIKit.label(I18n.t("Versão %s") % GameManager.app_version(), "Meta")
	ver.add_theme_color_override(&"font_color", UIColors.ON_INK_MUTED)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ver)
	return box


## Os comandos usam a mesma faixa inclinada e a mesma família de
## títulos do PC. A área de toque continua retangular em toda a linha.
func _action_style(b: Button) -> void:
	var primary := b.theme_type_variation == &"PrimaryButton"
	b.add_theme_font_override(&"font", BrandLogo.font(850 if primary else 730, 76))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if primary or b.icon != null else HORIZONTAL_ALIGNMENT_CENTER
	if primary:
		b.add_theme_font_size_override(&"font_size", 40)
		b.icon = UIKit.icon("forward")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_theme_constant_override(&"icon_max_width", 27)
		b.draw.connect(func():
			var x := b.size.x
			var h := b.size.y
			b.draw_colored_polygon(PackedVector2Array([Vector2(x-11,0),Vector2(x,0),Vector2(x-22,h),Vector2(x-33,h)]),Color("#ED0B31")))
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.content_margin_left = 42 if primary else 18
		style.content_margin_right = 67 if primary else 12
		style.bg_color = Color("#D6092B") if primary else Color("#14161BEF")
		if state != "normal":
			style.bg_color = style.bg_color.lightened(0.12) if state == "hover" else style.bg_color.darkened(0.22)
		if primary:
			style.skew = Vector2(0.25, 0.0)
			style.expand_margin_left = -10
			style.expand_margin_right = -31
		b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", Color.WHITE)


## Abre a carreira de um espaço e vai para o Início.
func _search_athletes() -> void:
	if GameManager.has_save():
		_open_slot(GameManager.slot, true)
	else:
		UIManager.push("world_editor", {"search": true})


func _open_slot(n: int, search := false) -> void:
	GameManager.use_slot(n)
	# Carreira longa leva um instante para abrir em celular fraco: o aviso aparece antes.
	await UIManager.busy("Abrindo a carreira…")
	if GameManager.load_save():
		await UIManager.screens_ready()
		UIManager.goto("hub")
		UIManager.busy_done()
		if search:
			UIManager.push("secoes", {"athletes": true})
	else:
		UIManager.busy_done()
		UIManager.toast("Não foi possível abrir o save.", UIColors.RED)


static func _save_role(meta: Dictionary) -> String:
	match String(meta.get("role", "")):
		"atleta": return I18n.t("Atleta")
		"presidente": return I18n.t("Presidente")
	return I18n.t("Empresário")


## Os três espaços de carreira: tocar num ocupado abre a carreira; num vazio, começa uma nova ali.
## Com `replace` (os três ocupados e o jogador quer outra), tocar num ocupado começa a nova no lugar
## dele, depois de confirmar.
func _slots_sheet(replace: bool = false) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("Onde fica a nova carreira?" if replace else "Carreiras", "Section"))
	if replace:
		v.add_child(UIKit.label("Os três espaços estão ocupados. A nova entra no lugar da que você escolher.", "Small", true))
	var rows: Array = []
	for n in range(1, GameManager.SLOTS + 1):
		var meta := GameManager.slot_summary(n)
		var k := n
		if meta.is_empty():
			rows.append(UIKit.menu_row("plus", "Espaço %d livre" % n, "Começar uma carreira aqui", func():
				UIManager.close_modal()
				UIManager.push("new_career", {"slot": k})))
			continue
		var role := _save_role(meta)
		var sub := "%s · %s" % [role, GameWorld.week_short(int(meta.get("week", 0)))]
		var team := String(meta.get("team", ""))
		if replace:
			rows.append(UIKit.menu_row("close", team, sub, func():
				UIManager.close_modal()
				UIManager.confirm("Começar no lugar de %s?" % team, "%s será apagada quando a nova carreira começar. Não dá para desfazer." % team, "Começar nova", func(): UIManager.push("new_career", {"slot": k}))))
		else:
			rows.append(UIKit.menu_row("play", team, sub, func():
				UIManager.close_modal()
				_open_slot(k)))
	v.add_child(UIKit.menu_group(rows))
	UIManager.show_modal(v, true)
