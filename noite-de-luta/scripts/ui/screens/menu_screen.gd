extends BaseScreen
## Tela inicial: a marca sob a luz da arena, continuar a carreira salva, começar outra, opções e
## créditos. Na primeira vez que aparece depois de o app abrir, a abertura passa por cima.

## A abertura só toca uma vez por vez que o app abre.
static var opened := false

const Photos := preload("res://scripts/ui/components/cover_photo.gd")
const COVERS := Photos.COVERS
var _cover := Photos.ART.size()+1 if Photos.custom("alex-pereira") else 0
static var _poster_index := 0
var _poster_pair := -1


## Capa editorial comum ao PC e ao toque. O cartaz, os modos e o rodapé
## compartilham a altura livre da área segura.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const TV := preload("res://scripts/ui/components/menu_tv.gd")
const Front := preload("res://scripts/ui/components/front_page.gd")
var _selected := 0
var _entries: Array[Button] = []
var _desktop := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	_desktop = UIManager.main != null and UIManager.main.desktop != null
	for edge in ["top", "bottom", "left", "right"]:
		_margin_node.add_theme_constant_override("margin_" + edge, 0)
	scroll().resized.connect(_fit_height)


func _new() -> void:
	var slot := GameManager.free_slot()
	if slot > 0:
		UIManager.push("new_career", {"slot": slot})
	else:
		_slots_sheet(true)


func _slot() -> Dictionary:
	if not GameManager.has_career():
		var last := AppSettings.last_slot
		if not GameManager.slot_used(last):
			for n in range(1, GameManager.SLOTS + 1):
				if GameManager.slot_used(n):
					last = n
					break
		GameManager.use_slot(last, false)
	return GameManager.save_summary() if GameManager.has_save() else {}


func refresh() -> void:
	if params.get("tv",false):
		_program()
		return
	var root := reset()
	root.add_theme_constant_override(&"separation", 0)
	_entries.clear()
	var save := _slot()
	var vertical := UILayout.viewport.x < 1000 or UILayout.viewport.x < UILayout.viewport.y
	var gutter := 24 if vertical else roundi(UILayout.viewport.x * 0.047)
	var small := UILayout.viewport.y < 790 and not vertical
	var short := small and UILayout.viewport.y < 687
	root.add_child(_masthead(gutter, vertical or UILayout.viewport.x < 1410, save))
	var hero := Control.new()
	hero.clip_contents = true
	hero.custom_minimum_size.y = 322 if vertical else 248
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(hero)
	var art := Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(art)
	var info := UIKit.vbox(0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var meta := UIKit.hbox(13)
	var flash := Kit.strip(Kit.RED, 38, 5)
	flash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta.add_child(flash)
	meta.add_child(Kit.line(I18n.t("Exibição" if save.is_empty() else "Carreira").to_upper(), 20, Color.WHITE, false, 3))
	info.add_child(meta)
	var title := I18n.t("Luta rápida") if save.is_empty() else String(save.get("team", I18n.t("Carreira MMA")))
	var desc := I18n.t("Escolha os atletas, as regras e o seu córner.") if save.is_empty() else _save_role(save) + "    /    " + GameWorld.week_short(int(save.get("week", 0)))
	var big := Front.headline(title, 77 if vertical else (78 if short else (95 if small else 118)))
	info.add_child(big)
	if not short:
		info.add_child(Kit.fitted(desc, 24 if vertical else 25, Color("#D2D4DB"), false))
	info.add_child(UIKit.gap(12 if short else (20 if small or vertical else 30)))
	var launch := Front.launch(I18n.t("Jogar agora" if save.is_empty() else "Continuar"),
		UIManager.push.bind("quick_fight") if save.is_empty() else _open_slot.bind(GameManager.slot))
	launch.accessibility_name = I18n.t("Luta rápida" if save.is_empty() else "Continuar")
	launch.name = "PCDefault"
	launch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	info.add_child(launch)
	_track(launch)
	hero.add_child(info)
	var move := func():
		var width := minf(720, hero.size.x * 0.43) if not vertical else hero.size.x - 2 * gutter
		info.size = Vector2(width, info.get_combined_minimum_size().y)
		info.position = Vector2(gutter, maxf(6, hero.size.y - info.size.y - 22 if vertical else (hero.size.y - info.size.y) * 0.5))
	hero.resized.connect(move)
	info.minimum_size_changed.connect(move)
	move.call_deferred()
	var nav := UIKit.hbox(8)
	var meter := Control.new()
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.custom_minimum_size = Vector2(112, 40)
	var count := COVERS.size()+1 if AppSettings.world_real else 2
	_cover = posmod(_cover, count)
	meter.draw.connect(func():
		var k := 112.0 / count
		for i in count:
			meter.draw_rect(Rect2(i*k, meter.size.y*0.5, k-3, 4), Kit.RED if i==_cover else Color("#FFFFFF78")))
	for d: int in [-1,1]:
		var btn := Front.arrow(d,func():
			_cover = posmod(_cover + d, count)
			_poster(art, vertical)
			meter.queue_redraw())
		nav.add_child(btn)
		if d < 0:
			nav.add_child(meter)
	hero.add_child(nav)
	var align_nav := func():
		nav.reset_size()
		nav.position = Vector2(hero.size.x - gutter - nav.size.x, hero.size.y - nav.size.y - (28 if vertical else 30))
	hero.resized.connect(align_nav)
	align_nav.call_deferred()
	_poster(art, vertical)
	var modes: BoxContainer = UIKit.vbox(9) if vertical else UIKit.hbox(12)
	var items := [[5,"Modo Competição",UIManager.push.bind("cup")], [1,"Modo Noite",UIManager.push.bind("fight_night")], [6,"Arcade",UIManager.push.bind("arcade")],
		[0,"Carreira MMA" if save.is_empty() else "Nova carreira",_new], [2,"Boxe",UIManager.push.bind("boxing")]]
	if save.is_empty():
		items.push_front(items.pop_at(3))
	else:
		items.push_front([3,"Luta rápida",UIManager.push.bind("quick_fight")])
	items.insert(1, [7,"Campanha",UIManager.push.bind("campaign")])
	for n in 2:
		var extra: Dictionary = ModeCards.cards()[n]
		items.insert(2 + n, [8 + n, extra.title, extra.open])
	var height := 116 if short else clampi(roundi(UILayout.viewport.y * 0.224), 118, 272)
	if vertical:
		height = clampi(roundi(UILayout.viewport.y * 0.34 / ceili(items.size() * 0.5)), 82, 154)
	var line: BoxContainer = null
	for i in items.size():
		var card := Front.mode(items[i][0],I18n.t(items[i][1]),items[i][2],height,vertical)
		_track(card)
		if not vertical:
			modes.add_child(card)
			continue
		# Em pé, dois modos por linha. Com número ímpar, o primeiro ocupa a linha inteira.
		if line == null or (i + items.size() % 2) % 2 == 0:
			line = UIKit.hbox(9)
			modes.add_child(line)
		line.add_child(card)
	var section := UIKit.vbox(7 if short else 12)
	var strip := UIKit.hbox(18)
	strip.add_child(Kit.line(I18n.t("Modos de jogo").to_upper(),22,Kit.WHITE,false,2))
	var rule := Kit.strip(Color("#34373D"))
	rule.size_flags_horizontal = Kit.WIDE
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.add_child(rule)
	section.add_child(strip)
	section.add_child(modes)
	root.add_child(Kit.panel(UIKit.margin(section, gutter, 9 if short else 14, gutter, 13 if short else 18), Color("#101115")))
	root.add_child(_footline(gutter, vertical))
	if _desktop:
		_selected = clampi(_selected, 0, _entries.size()-1)
		_entries[0].focus_neighbor_bottom = _entries[0].get_path_to(_entries[1])
		for i in range(1, _entries.size()):
			_entries[i].focus_neighbor_top = _entries[i].get_path_to(_entries[0])
		_focus_item.call_deferred()
	_fit_height.call_deferred()


func _track(b: Button) -> void:
	var idx := _entries.size()
	_entries.append(b)
	b.focus_entered.connect(func(): _selected = idx)


func _focus_item() -> void:
	if is_visible_in_tree() and not UIManager.has_modal() and _selected < _entries.size():
		_entries[_selected].grab_focus()


func _masthead(gutter: int, mobile: bool, save: Dictionary) -> Control:
	var row := UIKit.hbox(12 if mobile else 20)
	row.custom_minimum_size.y = 84
	row.add_child(Kit.emblem(48))
	row.add_child(Kit.wordmark(37 if mobile else 39))
	var pages := UIKit.hbox(10)
	var tv := bool(params.get("tv",false))
	for key: String in ["Jogar","CagePulse TV","Carreiras"]:
		var active := (key == "CagePulse TV" and tv) or (key == "Jogar" and not tv)
		var go := UIManager.back if tv else UIManager.push.bind("menu",{"tv":true})
		if key == "Carreiras":
			go = _new if save.is_empty() else _slots_sheet
		var item := Kit.text_button(I18n.t(key),go,"",24 if mobile else 22)
		item.name = "VerTV" if key == "CagePulse TV" else key
		item.size_flags_horizontal = Kit.WIDE
		if active:
			item.disabled = true
			item.focus_mode = Control.FOCUS_NONE
			item.add_theme_stylebox_override("disabled",Kit.surface(Color.TRANSPARENT,8))
			item.draw.connect(func(): item.draw_rect(Rect2(8,item.size.y-4,item.size.x-16,4),Kit.RED))
		if mobile:
			item.clip_text = true
			item.custom_minimum_size.y = 60
		pages.add_child(item)
	if not mobile:
		row.add_child(UIKit.gap(10))
		row.add_child(pages)
	row.add_child(UIKit.spacer())
	if not save.is_empty() and mobile:
		row.add_child(Front.link(I18n.t("Carreiras salvas"), _slots_sheet, "clock", true))
	if Promotions.licensed():
		row.add_child(Front.link(I18n.t("Editor"), UIManager.push.bind("world_editor"), "users", mobile))
	if not save.is_empty() or Promotions.licensed():
		row.add_child(Front.link(I18n.t("Pesquisar lutadores"), _search_athletes, "search", mobile))
	row.add_child(Front.link(I18n.t("Mods"), UIManager.push.bind("mods"), "down", mobile))
	row.add_child(Front.link(I18n.t("Opções"), UIManager.push.bind("settings"), "gear", mobile))
	var header := UIKit.vbox(0)
	header.add_child(row)
	if mobile:
		header.add_child(Kit.strip(Kit.RULE))
		header.add_child(pages)
	return Kit.panel(UIKit.margin(header, gutter,0,gutter,0), Color("#0C0D10"))


func _program() -> void:
	var root := reset()
	_entries.clear()
	root.add_theme_constant_override("separation",0)
	var save := _slot()
	var vertical := UILayout.viewport.x < 1000 or UILayout.viewport.x < UILayout.viewport.y
	var gutter := 24 if vertical else roundi(UILayout.viewport.x * 0.047)
	root.add_child(_masthead(gutter,vertical or UILayout.viewport.x < 1400,save))
	var station := TV.new().setup(vertical,int(params.get("program",0)),func(i: int): params["program"] = i)
	var margin := UIKit.margin(station,gutter,12,gutter,18)
	margin.size_flags_vertical = Kit.WIDE
	var broadcast := Kit.panel(margin,Kit.INK)
	broadcast.size_flags_vertical = Kit.WIDE
	root.add_child(broadcast)
	root.add_child(_footline(gutter,vertical))
	if _desktop:
		var play := station.find_child("PCDefault",true,false) as Button
		play.grab_focus.call_deferred()
	_fit_height.call_deferred()


func _footline(gutter: int, mobile: bool) -> Control:
	var row := UIKit.hbox(12)
	if _desktop and not mobile:
		row.add_child(Kit.shortcut("F1", I18n.t("Controles"), UIManager.main.desktop.help))
		row.add_child(Kit.shortcut("F11", I18n.t("Tela cheia"), UIManager.main.desktop.toggle_fullscreen))
	row.add_child(Front.link(I18n.t("Créditos"), UIManager.push.bind("credits"), ""))
	if _desktop:
		row.add_child(Front.link(I18n.t("Sair"), _exit_game, ""))
	row.add_child(UIKit.spacer())
	row.add_child(Kit.line("CAGEPULSE    /    " + GameManager.app_version(), 17, Kit.MUTED, false, 1))
	return Kit.panel(UIKit.margin(row,gutter,3,gutter,3), Color("#090A0C"))


func _exit_game() -> void:
	GameManager.flush()
	get_tree().quit()


func _poster(art: Control, vertical: bool) -> void:
	UIKit.clear(art)
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.add_child(layer)
	if _cover == 0:
		Front.cover(layer,vertical)
	elif not AppSettings.world_real:
		var duo := _faceoff(142)
		layer.add_child(duo)
		duo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		duo.anchor_left = 0.0 if vertical else 0.40
		duo.anchor_bottom = 0.59 if vertical else 1.0
	else:
		var athlete: Array = COVERS[_cover-1]
		Photos.apply_filter(layer)
		layer.draw.connect(func(): Photos.draw(layer, athlete[0], vertical))
		var label := Kit.fitted(athlete[1], 26, Color.WHITE)
		layer.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		label.offset_right = -32
		label.offset_top = 16
		label.offset_bottom = 56
		label.add_theme_constant_override(&"outline_size", 5)
	if vertical:
		Kit.gradient(art, Color("#08090D00"), Color("#08090DFD"), false)
	else:
		ArenaArt.shade(layer,0.33,0.0)


func on_show() -> void:
	# As lutas fora da carreira trocam os nomes das ligas pelos do mundo escolhido em Opções.
	if GameManager.world != null:
		RealWorld.sync(GameManager.world)
	if _desktop:
		refresh()
		return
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
	# Com os bonecos desligados, a mesma dupla usa os recortes de retrato.
	for i in st.rigs.size():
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


func _search_athletes() -> void:
	if GameManager.has_save():
		_open_slot(GameManager.slot, true)
	else:
		UIManager.push("world_editor", {"search": true})


func _open_slot(n: int, search := false) -> void:
	var before := GameManager.slot
	# O espaço só vira o "Continuar" depois de a carreira abrir de verdade.
	GameManager.use_slot(n, false)
	# Carreira longa leva um instante para abrir em celular fraco: o aviso aparece antes.
	await UIManager.busy(I18n.t("Abrindo a carreira…"), "", "abrir")
	if await GameManager.load_save_async():
		GameManager.use_slot(n)
		await UIManager.screens_ready()
		UIManager.goto("hub")
		UIManager.busy_done()
		if search:
			UIManager.push("secoes", {"athletes": true})
	else:
		GameManager.use_slot(before, false)
		UIManager.busy_done()
		UIManager.toast(I18n.t("Não foi possível abrir esta carreira. O arquivo dela continua guardado."), UIColors.RED)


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
