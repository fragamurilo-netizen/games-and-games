extends BaseScreen
## Tela inicial: a marca sob a luz da arena, continuar a carreira salva, começar outra, opções e
## créditos. Na primeira vez que aparece depois de o app abrir, a abertura passa por cima.

## A abertura só toca uma vez por vez que o app abre.
static var opened := false

var _back: BrandBackdrop
var _logo: BrandLogo
static var _poster_index := 0
var _poster_pair := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	_back = BrandBackdrop.new()
	_back.strength = 0.12
	add_child(_back)
	move_child(_back, 0)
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
	c.add_theme_constant_override(&"separation", UITokens.S4)
	var view := UILayout.viewport
	var wide := UILayout.is_landscape()
	var actions := _actions()
	if wide:
		# Deitado: a marca de um lado, os botões do outro.
		var short := UILayout.is_short()
		_logo = BrandLogo.new(120.0 if short else 176.0, 86 if short else 146, true)
		var left := UIKit.vbox(UITokens.S2 if short else UITokens.S6)
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_child(_logo)
		if view.y >= 480:
			left.add_child(_faceoff(184 if short else 260))
		actions.custom_minimum_size.x = 460.0 if short else 600.0
		actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := UIKit.hbox(UITokens.S8)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		row.add_child(actions)
		c.add_child(row)
	else:
		# Em pé: a marca em cima, os rostos no meio e os botões embaixo. Em tela curta o
		# emblema encolhe para tudo caber sem rolar.
		var tall := view.y >= 1200.0
		var big := view.x >= 900.0
		_logo = BrandLogo.new(228.0 if big else (152.0 if tall else 112.0), 193 if big else (131 if tall else 96), true)
		if not tall:
			c.add_theme_constant_override(&"separation", UITokens.S2)
		c.add_child(UIKit.gap(UITokens.S2 if tall else UITokens.S1))
		c.add_child(_logo)
		c.add_child(_faceoff(int((230 if big else (176 if tall else 148)) * 1.35)))
		c.add_child(actions)
	_logo.word_a.add_theme_color_override(&"font_color", UIColors.ON_INK)
	_logo.resized.connect(_aim, CONNECT_DEFERRED)
	_fit_height.call_deferred()
	_aim.call_deferred()


func _stretch() -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


## O conteúdo ocupa pelo menos a altura da tela, para os botões assentarem embaixo.
func _fit_height() -> void:
	var sc := scroll()
	var c := content()
	if sc == null or c == null or _margin_node == null:
		return
	var pad := _margin_node.get_theme_constant(&"margin_top") + _margin_node.get_theme_constant(&"margin_bottom")
	c.custom_minimum_size.y = maxf(0.0, sc.size.y - pad)


## A luz de fundo mira no emblema.
func _aim() -> void:
	if not is_instance_valid(_logo) or not is_instance_valid(_back) or size.x < 1.0 or size.y < 1.0:
		return
	var p := _logo.emblem.get_global_rect().get_center() - get_global_rect().position
	_back.focus = p / size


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
	art.draw.connect(func(): _poster(art))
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


## Estrutura da arena ao fundo, com refletores e o lado oposto da grade.
static func _poster(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	if minf(w, h) < 1.0:
		return
	var ink := Color("#08090D")
	c.draw_rect(Rect2(0, 0, w, h), ink)
	for i in 2:
		var accent := Color("#E82839") if i == 0 else Color("#699CEC")
		var corner := Color("#8F101D") if i == 0 else Color("#204274")
		var sx := 1.0 if i == 0 else -1.0
		var edge := w * i
		var mid := w * 0.5
		var bay := PackedVector2Array([Vector2(edge, 0), Vector2(mid + 0.084 * w, 0),
			Vector2(mid - 0.084 * w, h), Vector2(edge, h)])
		c.draw_polygon(bay, PackedColorArray([corner.darkened(0.33), ink, corner.darkened(0.58), ink]))
		# Feixes que atravessam a névoa atrás de cada canto.
		var y := h * 0.048
		for n in 4:
			var x := edge + sx * w * (0.042 + 0.049 * n)
			var p := Vector2(x, y + h * (0.035 - 0.012 * n))
			var d := Vector2(sx * w * 0.22, h * 0.58)
			c.draw_polygon(PackedVector2Array([p, p + d + Vector2(w * 0.22, 0), p + d - Vector2(w * 0.22, 0)]),
				PackedColorArray([Color(accent.lightened(0.66), 0.14), Color(accent, 0.0), Color(accent, 0.0)]))
			for j in range(7, 0, -1):
				c.draw_circle(p, w * 0.009 * j, Color(1, 0.96, 0.87, 0.068 / j))
			c.draw_circle(p, w * 0.006, Color("#FFFAE8"), true, -1, true)
		c.draw_rect(Rect2(i * w * 0.51, 0.0, w * 0.49, maxf(2.0, w * 0.006)), accent)
	# O emblema fica no vão acima da guarda. Em telas baixas os refletores o substituem.
	var crest := minf(w * 0.235, h - w * 0.86)
	if crest >= w * 0.12:
		var plaque := Rect2((w - crest) * 0.5, (h - w * 0.81 - crest) * 0.5, crest, crest)
		c.draw_texture_rect(BrandLogo.EMBLEM, plaque, false, Color(1, 1, 1, 0.58))
	# A malha fica atrás dos atletas. O tamanho da célula acompanha a largura do cartaz.
	var top := h * 0.48
	var base := h * 0.90
	var step := w / 21.0
	var drift := (base - top) * 0.72
	var wire := Color(0.74, 0.85, 0.98, 0.10)
	for i in range(-24, 46):
		var x := i * step
		for side in [-1.0, 1.0]:
			c.draw_line(Vector2(x, top), Vector2(x + drift * side, base), wire, 1.1, true)
	for x in [0.05, 0.30, 0.70, 0.95]:
		c.draw_rect(Rect2(x * w - 5, top - 4, 10, base - top + 4), Color("#090A10"))
		c.draw_rect(Rect2(x * w - 5, top - 4, 1, base - top + 4), wire)
	c.draw_rect(Rect2(0, top - 8, w, 10), Color("#090A10"))
	c.draw_rect(Rect2(0, top - 9, w, 1.5), wire)
	# Luzes em três distâncias e reflexão no piso.
	for n in 106:
		var x := w * fposmod(0.61803 * n, 1.0)
		var y := h * (0.845 + 0.048 * sin(n * 5.11))
		c.draw_circle(Vector2(x, y), w * (0.0016 + (n % 5) * 0.0008), Color(1.0, 0.84, 0.62, 0.07 + 0.07 * (n % 4)))
	c.draw_rect(Rect2(0, h * 0.898, w, h * 0.102), ink)
	for i in 2:
		var col := Color("#C92B37") if i == 0 else Color("#376EAE")
		c.draw_rect(Rect2(w * 0.5 * i, h * 0.906, w * 0.5, 2), col)
	c.draw_polygon(PackedVector2Array([Vector2(0,h*0.93),Vector2(w,h*0.93),Vector2(w,h),Vector2(0,h)]),
		PackedColorArray([Color("#37373A"),Color("#37373A"),ink,ink]))
	c.draw_rect(Rect2(0, h - 4, w * 0.5, 4), UIColors.CORNER_RED)
	c.draw_rect(Rect2(w * 0.5, h - 4, w * 0.5, 4), UIColors.CORNER_BLUE)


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
			var pres := String(meta.get("role", "")) == "presidente"
			var role := I18n.t("Presidente") if pres else I18n.t("Empresário")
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
	var sports := UIKit.hbox(10)
	var mma := UIKit.button("Carreira MMA", "GhostButton" if GameManager.has_save() else "PrimaryButton", func():
		var free := GameManager.free_slot()
		if free > 0:
			UIManager.push("new_career", {"slot": free})
		else:
			_slots_sheet(true))
	mma.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sports.add_child(mma)
	var boxing := UIKit.button("Boxe", "GhostButton", func(): UIManager.push("boxing"), "glove")
	boxing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boxing.alignment = HORIZONTAL_ALIGNMENT_CENTER
	sports.add_child(boxing)
	box.add_child(sports)
	var row := UIKit.hbox(UITokens.S2)
	var shortcuts := [["Opções", "settings", "gear"], ["Créditos", "credits", "info"]]
	if Promotions.licensed():
		shortcuts.push_front(["Mundo Real", "world_editor", "users"])
	for item: Array in shortcuts:
		var b := UIKit.button(I18n.t(String(item[0])), "GhostButton", func(): UIManager.push(String(item[1])), String(item[2]))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if shortcuts.size() > 2:
			b.add_theme_font_size_override(&"font_size", 22)
			b.icon = null
			UIKit.shrink_button(b)
		row.add_child(b)
	box.add_child(row)
	var ver := UIKit.label(I18n.t("Versão %s") % GameManager.app_version(), "Meta")
	ver.add_theme_color_override(&"font_color", UIColors.ON_INK_MUTED)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ver)
	return box


## Abre a carreira de um espaço e vai para o Início.
func _open_slot(n: int) -> void:
	GameManager.use_slot(n)
	# Carreira longa leva um instante para abrir em celular fraco: o aviso aparece antes.
	await UIManager.busy("Abrindo a carreira…")
	if GameManager.load_save():
		await UIManager.screens_ready()
		UIManager.goto("hub")
		UIManager.busy_done()
	else:
		UIManager.busy_done()
		UIManager.toast("Não foi possível abrir o save.", UIColors.RED)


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
		var role := "Presidente" if String(meta.get("role", "")) == "presidente" else "Empresário"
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
