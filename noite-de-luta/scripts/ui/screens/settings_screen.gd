extends BaseScreen
## Opções do jogo. Gráficos, som, controles e luta são as mesmas páginas da pausa (GameOptions); Jogo e Dados só
## existem aqui. No celular em pé: foto, abas, a lista e, no pé, a frase da linha escolhida. Deitado, no tablet e
## no computador: as páginas em letra de cartaz à esquerda, a lista no meio e a foto (ou a luta de amostra) à direita.

const VideoMotion := preload("res://scripts/ui/fight2d/video_motion.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const PAGES := [["graficos", "Gráficos"], ["som", "Som"], ["controles", "Controles"], ["luta", "Luta"], ["jogo", "Jogo"], ["dados", "Dados"]]
## Nomes de abas de versões anteriores, que outras telas ainda pedem.
const OLD := {"geral": "jogo", "tela": "graficos"}
const ART := {"graficos": "luta", "som": "noite", "controles": "boxe", "luta": "campanha", "jogo": "carreira", "dados": "torneio"}

var _tab := "graficos"
var _frame: Control
var _photo: InkPhoto
var _stage: Control
var _preview: FightPreview
var _hint: Label
## O que a página deixa parado acima da frase (o peso dos ajustes de gráficos).
var _foot := UIKit.vbox(0)
var _strip_box: VBoxContainer
var _rail: Array[PosterButton] = []
var _list: OptionList
var _shape := Vector2.ZERO
var _photo_row: OptionRow


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	_tab = String(p.get("tab", "graficos"))
	_tab = OLD.get(_tab, _tab)


func on_show() -> void:
	super.on_show()
	_first_focus.call_deferred()


func on_hide() -> void:
	# A luta de amostra não roda por trás de outra tela.
	_show_fight(false)


func refresh() -> void:
	var view := UILayout.viewport
	if _shape != view or not is_instance_valid(_frame):
		_shape = view
		_build_frame()
	var c := reset()
	c.add_theme_constant_override(&"separation", 0)
	_list = _page(_tab)
	c.add_child(_list)
	_list.hinted.connect(_told)
	_list.unfolded.connect(_reveal)
	_hint.text = ""
	UIKit.clear(_foot)
	if _list.foot != null:
		_foot.add_child(_list.foot)
	_photo_row = null if _tab != "dados" else _photo_row
	_sync_rail()
	if _preview == null:
		_photo.paste(MenuShots.photo(ART[_tab]), MenuShots.focus(ART[_tab]))


## A linha escolhida explica o ajuste no pé, e a luta de amostra se aproxima do assunto dela.
func _told(words: String) -> void:
	_hint.text = words
	if _preview != null and is_instance_valid(_list.current):
		_preview.frame(String(_list.current.get_meta(&"scene", "trocacao")))


## O assunto que abriu traz as linhas dele para a vista, sem perder a linha em que o dedo está.
func _reveal(row: OptionRow) -> void:
	if not row.opened:
		return
	await get_tree().process_frame
	if not is_instance_valid(row) or not is_inside_tree():
		return
	var seen := row.kids.filter(func(k: OptionRow) -> bool: return k.visible)
	if not seen.is_empty():
		scroll().ensure_control_visible(seen.back())
	scroll().ensure_control_visible(row)


func _wide() -> bool:
	return UILayout.viewport.x >= 1000 and UILayout.viewport.x > UILayout.viewport.y * 1.2


# --- Quadro ------------------------------------------------------------------------------------

## A rolagem da tela muda de lugar com o formato: coluna do meio na tela deitada, página inteira na em pé.
func _build_frame() -> void:
	var body := get_node(^"Body") as VBoxContainer
	var sc := scroll()
	if is_instance_valid(_frame):
		sc.get_parent().remove_child(sc)
		_foot.get_parent().remove_child(_foot)
		_frame.queue_free()
		_preview = null
	else:
		body.remove_child(sc)
	_rail.clear()
	_strip_box = null
	_hint = UIKit.label("", "Small", true)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override(&"font_color", UIColors.D_MUTED)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	_photo = InkPhoto.new()
	_stage.add_child(_photo)
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = _landscape(sc) if _wide() else _portrait(sc)
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_frame)
	body.move_child(_frame, 0)


func _margins(side: int) -> void:
	# A fita passa 12 px dos lados da linha: a margem fica dentro da rolagem, que não a corta.
	_margin_node.add_theme_constant_override(&"margin_left", side)
	_margin_node.add_theme_constant_override(&"margin_right", side)
	_margin_node.add_theme_constant_override(&"margin_top", 4)
	_margin_node.add_theme_constant_override(&"margin_bottom", 18)


func _portrait(sc: ScrollContainer) -> Control:
	var view := UILayout.viewport
	var gutter := 24 if view.x < 760 else roundi(view.x * 0.06)
	var v := UIKit.vbox(0)
	_photo.torn = Vector4(0, 0, 0, 34)
	_stage.custom_minimum_size.y = roundf(view.y * (0.2 if view.y < 1150 else 0.23))
	v.add_child(_stage)
	v.add_child(UIKit.margin(_heading(44), gutter - 14, 2, gutter, 0))
	_strip_box = UIKit.vbox(0)
	v.add_child(UIKit.margin(_strip_box, gutter, 0, gutter, 6))
	_margins(gutter)
	v.add_child(sc)
	_hint.custom_minimum_size.y = 62
	v.add_child(UIKit.margin(_foot, gutter, 8, gutter, 0))
	v.add_child(UIKit.margin(_hint, gutter, 0, gutter, 8))
	return v


func _landscape(sc: ScrollContainer) -> Control:
	var view := UILayout.viewport
	var short := view.y < 620
	var gutter := roundi(view.x * 0.042)
	var h := UIKit.hbox(0)
	var rail := UIKit.vbox(0)
	rail.custom_minimum_size.x = clampf(view.x * 0.2, 230, 380)
	rail.add_child(_heading(34 if short else 44))
	rail.add_child(UIKit.gap(6 if short else 26))
	var px := clampi(floori((view.y - (96 if short else 250)) / (PAGES.size() * (PosterLabel.CAP + 0.36))), 30, 82)
	for it: Array in PAGES:
		var b := PosterButton.make(I18n.t(it[1]), px, _enter_page.bind(String(it[0])))
		b.name = "Pagina" + String(it[0]).capitalize()
		b.most = 112.0
		b.focus_entered.connect(_turn_to.bind(String(it[0]), false))
		rail.add_child(b)
		_rail.append(b)
	rail.add_child(UIKit.spacer())
	h.add_child(UIKit.margin(rail, gutter, 12 if short else 40, 0, 12))
	var mid := UIKit.vbox(0)
	mid.custom_minimum_size.x = clampf(view.x * 0.42, 500, 820)
	_margins(30 if short else 54)
	mid.add_child(UIKit.gap(12 if short else 44))
	mid.add_child(sc)
	_hint.custom_minimum_size.y = 52 if short else 74
	mid.add_child(UIKit.margin(_foot, 30 if short else 54, 8, 30, 0))
	mid.add_child(UIKit.margin(_hint, 30 if short else 54, 0, 30, 6 if short else 20))
	h.add_child(mid)
	_photo.torn = Vector4(42, 0, 0, 0)
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_stage)
	return h


func _heading(px: int) -> Control:
	var row := UIKit.hbox(10)
	var back := UIKit.icon_button("back", UIManager.handle_back, I18n.t("Voltar"))
	back.name = "Voltar"
	row.add_child(back)
	var t := PosterLabel.make(I18n.t("Opções"), px, UIColors.D_TEXT, 92.0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return row


func _sync_rail() -> void:
	if _strip_box != null:
		UIKit.clear(_strip_box)
		sections(PAGES, _tab, _turn_to.bind(true), _strip_box)
		return
	# Com o foco na lista, a página da vez fica marcada sem disputar o vermelho com a linha.
	var here := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var on_list := here is OptionRow and _desk()
	if here is PosterButton and here in _rail and String(PAGES[_rail.find(here)][0]) != _tab:
		_first_focus()
	for i in _rail.size():
		var b := _rail[i]
		b.chosen = String(PAGES[i][0]) == _tab
		b.tape = Color("#2B2B2D") if on_list else UIColors.L_RED
		b.queue_redraw()


# --- Trocar de página --------------------------------------------------------------------------

func _desk() -> bool:
	return not DisplayServer.is_touchscreen_available() or UIManager.main.controller.active


func _turn_to(tab: String, _from_strip := true) -> void:
	if tab == _tab:
		_sync_rail()
		return
	_tab = tab
	params["tab"] = tab
	if tab != "graficos":
		_show_fight(false)
	scroll().scroll_vertical = 0
	refresh()


## Apertar uma página da coluna entra na lista dela.
func _enter_page(tab: String) -> void:
	_turn_to(tab)
	if _desk() and _list.first() != null:
		_list.first().grab_focus()
		_sync_rail()


func _first_focus() -> void:
	if not is_visible_in_tree() or UIManager.has_modal() or not _desk():
		return
	var i := PAGES.map(func(it: Array) -> String: return it[0]).find(_tab)
	if i >= 0 and i < _rail.size():
		_rail[i].grab_focus()
	elif _list != null and _list.first() != null:
		_list.first().grab_focus()


## Voltar com o foco na lista leva à coluna das páginas; dali, sai da tela.
func editor_back() -> bool:
	var here := get_viewport().gui_get_focus_owner()
	if here is OptionRow and _list.is_ancestor_of(here) and not _rail.is_empty() and _desk():
		_first_focus()
		_sync_rail.call_deferred()
		return true
	return false


func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal() or not event is InputEventJoypadButton or not event.pressed:
		return
	if event.button_index not in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		return
	var keys := PAGES.map(func(it: Array) -> String: return it[0])
	_turn_to(keys[posmod(keys.find(_tab) + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), keys.size())])
	_first_focus()
	get_viewport().set_input_as_handled()


# --- Páginas -----------------------------------------------------------------------------------

func _page(tab: String) -> OptionList:
	match tab:
		"som":
			return GameOptions.sound()
		"controles":
			return GameOptions.controls()
		"luta":
			return GameOptions.fight()
		"jogo":
			return _game_page()
		"dados":
			return _data_page()
	var list := GameOptions.graphics()
	var live := OptionRow.toggle(I18n.t("Ver numa luta"), _preview != null, _show_fight, I18n.t("Uma luta roda na foto com os ajustes da vez e mostra os quadros por segundo."))
	list.insert(live, 1)
	return list


func _show_fight(on: bool) -> void:
	if on == (_preview != null):
		return
	if not on:
		_preview.queue_free()
		_preview = null
		if _photo != null:
			_photo.visible = true
			_photo.paste(MenuShots.photo(ART[_tab]), MenuShots.focus(ART[_tab]))
		return
	_preview = FightPreview.new()
	_preview.torn = _photo.torn
	_stage.add_child(_preview)
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_photo.visible = false


func _game_page() -> OptionList:
	var list := OptionList.new()
	var w := world()
	list.add(OptionRow.go(I18n.t("Idioma"), _languages, "", I18n.lang_name(I18n.lang)))
	if w == null and not Edition.store:
		list.add(OptionRow.pick(I18n.t("Mundo"), [["real", I18n.t("Real")], ["ficticio", I18n.t("Fictício")]], "real" if AppSettings.world_real else "ficticio", _pick_world,
			I18n.t("Vale para o Editor e para novas carreiras. As carreiras salvas mantêm o próprio mundo.")))
	list.add(OptionRow.go(I18n.t("Editor"), UIManager.push.bind("career_editor" if w != null else "world_editor"),
		I18n.t("Atletas, equipes e valores") if w != null else I18n.t("Atletas, organizações e academias")))
	list.head(I18n.t("Aparência"))
	var looks: Array = [["escuro", I18n.t("Escuro")], ["claro", I18n.t("Claro")]]
	if DisplayServer.is_dark_mode_supported():
		looks.append(["auto", I18n.t("Do sistema") if AppSettings.only_3d() else I18n.t("Do celular")])
	list.add(OptionRow.pick(I18n.t("Telas da carreira"), looks, AppSettings.appearance, _pick_look, I18n.t("O fundo das telas de trabalho. Menus e lutas ficam sempre no escuro.")))
	if not AppSettings.only_3d():
		list.add(OptionRow.pick(I18n.t("Retratos"), [["realista", I18n.t("Realista")], ["2d", "2D"]], AppSettings.portrait_style, func(mode: String):
			AppSettings.portrait_style = mode
			AppSettings.save_settings()
			# Telas guardadas recriam os retratos na próxima exibição.
			GameManager.rev += 1, I18n.t("As fotos salvas aparecem no estilo realista.")))
	list.add(OptionRow.pick(I18n.t("Arte dos cartazes"), [["leve", I18n.t("Leve")], ["3d", I18n.t("Boneco 3D")], ["sem", I18n.t("Sem arte")]], AppSettings.poster_art, func(k: String):
		AppSettings.poster_art = k
		AppSettings.save_settings(), I18n.t("Leve usa a foto ou o retrato do atleta. O boneco 3D pesa mais no celular.")))
	list.add(OptionRow.go(I18n.t("Foto do menu"), _cover_sheet, I18n.t("Uma foto sua na tela inicial, impressa como as do jogo."),
		I18n.t("A sua") if preload("res://scripts/ui/components/cover_photo.gd").custom(MenuShots.OWN) else I18n.t("Do jogo")))
	list.add(OptionRow.toggle(I18n.t("Menos animação"), AppSettings.reduce_motion, func(on: bool):
		AppSettings.reduce_motion = on
		AppSettings.save_settings(), I18n.t("Encurta as transições entre as telas e pula a abertura do jogo.")))
	list.head(I18n.t("Ferramentas"))
	list.add(OptionRow.toggle(I18n.t("Painel de medição"), AppSettings.perf_panel, func(on: bool):
		AppSettings.perf_panel = on
		AppSettings.save_settings()
		PerfPanel.sync(self), I18n.t("Quadros por segundo, memória e demora das telas, no alto. Toque nele para copiar.")))
	list.add(OptionRow.go(I18n.t("Laboratório"), UIManager.push.bind("laboratorio"), I18n.t("A luta 3D com câmera, luz e atletas livres, e a medição completa do aparelho.")))
	list.add(OptionRow.go(I18n.t("Captura de movimento"), _motion_sheet, I18n.t("Golpes tirados de um vídeo de treino seu.")))
	list.add(OptionRow.go(I18n.t("Créditos e licenças"), UIManager.push.bind("credits"), "", GameManager.app_version()))
	return list


func _pick_look(k: String) -> void:
	var was := AppSettings.dark_ui()
	AppSettings.appearance = k
	AppSettings.save_settings()
	if AppSettings.dark_ui() != was:
		UIManager.restyle.call_deferred()


func _languages() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Idioma"), "Screen"))
	var items: Array = []
	for code: String in I18n.LANGS:
		items.append([code, I18n.lang_name(code)])
	var grid := PickSheet.grid(items, I18n.lang, func(code: String):
		UIManager.close_modal()
		_set_lang(code))
	# Cada idioma aparece escrito nele mesmo, nunca traduzido.
	for b: Node in grid.get_children():
		(b as Control).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(grid)
	UIManager.show_modal(v, true)


func _cover_sheet() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Foto do menu"), "Screen"))
	v.add_child(preload("res://scripts/ui/components/cover_library.gd").new())
	var layer := UIManager.show_modal(v, true)
	layer.tree_exited.connect(func():
		if is_inside_tree():
			refresh.call_deferred(), CONNECT_ONE_SHOT)


func _pick_world(mode: String) -> void:
	if AppSettings.world_real == (mode == "real"):
		return
	AppSettings.world_real = mode == "real"
	AppSettings.save_settings()
	WorldEditorBase.invalidate()
	GameManager.rev += 1
	refresh.call_deferred()


func _set_lang(code: String) -> void:
	if code == I18n.lang:
		return
	AppSettings.lang = code
	AppSettings.save_settings()
	I18n.apply(code)
	# Telas guardadas têm datas e números montados no idioma antigo: o carimbo novo as remonta.
	GameManager.rev += 1
	UIManager.refresh_chrome()
	refresh.call_deferred()


# --- Dados -------------------------------------------------------------------------------------

func _data_page() -> OptionList:
	var list := OptionList.new()
	var w := world()
	if w != null:
		list.add(OptionRow.go(I18n.t("Sair para o menu"), func(): SessionHook.open(world(), func(): UIManager.goto("menu")), I18n.t("O progresso é salvo sozinho.")))
		list.add(OptionRow.go(I18n.t("Exportar carreira"), _export, I18n.t("Guarda uma cópia da carreira num arquivo fora do jogo.")))
	else:
		_saved_career(list)
	if FullCareer.enforced():
		list.add(OptionRow.go(I18n.t("Carreira Completa"), UIManager.push.bind("full_career"), I18n.t("O primeiro ano de cada carreira é grátis."), I18n.t("Liberada") if FullCareer.unlocked() else ""))
	list.add(OptionRow.go(I18n.t("Mods"), UIManager.push.bind("mods"), I18n.t("Baixar pacotes de nomes e imagens")))
	if (w == null and AppSettings.world_real) or (RealWorld.is_real(w) and not MirrorWorld.is_mirror(w)):
		_real_world(list)
	return list


## No menu: trazer, levar e apagar a carreira salva e, se o jogo foi atualizado, voltar à cópia de antes.
func _saved_career(list: OptionList) -> void:
	if GameManager.has_save():
		list.add(OptionRow.go(I18n.t("Exportar carreira"), _export, I18n.t("Guarda uma cópia da carreira num arquivo fora do jogo.")))
	list.add(OptionRow.go(I18n.t("Importar carreira"), _import, I18n.t("Traz a carreira de um arquivo exportado para um espaço livre.")))
	if GameManager.has_backup():
		var meta := GameManager.save_summary(GameManager.backup_path())
		var what := "%s, semana de %s" % [String(meta.get("team", "")), String(meta.get("date", ""))] if not meta.is_empty() else "Guardada quando o jogo foi atualizado"
		list.add(OptionRow.go(I18n.t("Voltar à cópia de antes da atualização"), func():
			UIManager.confirm("Voltar à cópia guardada?", "A carreira salva hoje será trocada pela cópia de quando o jogo foi atualizado (%s). O que foi jogado depois se perde." % what, "Voltar à cópia", func():
				if GameManager.restore_backup():
					UIManager.toast("Cópia restaurada. Use Continuar no menu.", UIColors.GREEN)
				else:
					UIManager.toast("Não foi possível restaurar a cópia.", UIColors.RED)
				refresh()), what))
	if GameManager.has_save():
		var meta := GameManager.save_summary()
		var what := "%s, semana de %s" % [String(meta.get("team", "")), String(meta.get("date", ""))] if not meta.is_empty() else "A carreira salva neste aparelho"
		list.add(OptionRow.go(I18n.t("Apagar a carreira salva"), func():
			UIManager.confirm("Apagar a carreira?", "%s será apagada deste aparelho. Não dá para desfazer." % what, "Apagar", func():
				GameManager.delete_save()
				UIManager.toast("Carreira apagada.")
				refresh()), what))


## O elenco do Mundo real: exportar para editar fora do jogo, importar o editado ou voltar ao do jogo.
func _real_world(list: OptionList) -> void:
	var own := RealWorld.has_user_file()
	var what := I18n.t("%d lutadores, %s.") % [RealWorld.count(), I18n.t("arquivo importado") if own else I18n.t("o do jogo")]
	if RealWorld.is_real(world()):
		what += I18n.t(" Inclui os visuais editados nesta carreira.")
	list.head(I18n.t("Elenco e fotos"))
	_photo_row = list.add(OptionRow.go(I18n.t("Baixar fotos"), _photos, I18n.t("Do UFC, da PFL e da Wikipédia. Busca só as que faltam e guarda neste aparelho."), ""))
	_sync_photos()
	if RealPhotoFetcher.running():
		_watch_photos(RealPhotoFetcher.current)
	list.add(OptionRow.go(I18n.t("Buscar fotos online"), UIManager.push.bind("photo_gallery"), I18n.t("Nome ou elenco importado")))
	list.add(OptionRow.toggle(I18n.t("Tirar o fundo das fotos"), AppSettings.photo_cutout, func(on: bool):
		AppSettings.photo_cutout = on
		AppSettings.save_settings()))
	if RealPhotos.count() > 0 and not RealPhotoFetcher.running():
		list.add(OptionRow.go(I18n.t("Apagar as fotos"), func():
			UIManager.confirm("Apagar as fotos?", "As fotos baixadas saem do aparelho.", "Apagar", func():
				RealPhotos.remove_all()
				UIManager.toast("Fotos apagadas.")
				refresh()), I18n.t("Os retratos voltam a ser desenhados.")))
	list.add(OptionRow.go(I18n.t("Exportar elenco"), _real_export, what))
	list.add(OptionRow.go(I18n.t("Importar elenco"), _real_import, I18n.t("Vale para as próximas carreiras de mundo real.")))
	if own:
		list.add(OptionRow.go(I18n.t("Voltar ao elenco do jogo"), func():
			RealWorld.reset_file()
			WorldEditorBase.invalidate()
			GameManager.rev += 1
			UIManager.toast("Elenco do jogo de volta.")
			refresh(), I18n.t("Apaga o arquivo importado.")))


## Fotos de verdade (1.80): baixa no aparelho e mostra o andamento. Tocar de novo para.
func _photos() -> void:
	if RealPhotoFetcher.running():
		RealPhotoFetcher.current.cancel()
		UIManager.toast("Parando depois das fotos que já estão a caminho.")
		return
	var f := RealPhotoFetcher.start(get_tree())
	if f.total == 0:
		UIManager.toast("Todas as fotos já estão no aparelho.", UIColors.GREEN)
		return
	PhotoProgress.open(f)
	refresh()


func _sync_photos() -> void:
	if not is_instance_valid(_photo_row):
		return
	var run := RealPhotoFetcher.running()
	_photo_row.title = I18n.t("Parar as fotos") if run else I18n.t("Baixar fotos")
	_photo_row.values = [[0, I18n.t("%d de %d") % [RealPhotoFetcher.current.done, RealPhotoFetcher.current.total] if run else I18n.t("%d no aparelho") % RealPhotos.count()]]
	_photo_row.set_value(0)


func _watch_photos(f: RealPhotoFetcher) -> void:
	if not f.progress.is_connected(_on_photo_progress):
		f.progress.connect(_on_photo_progress)
		f.finished.connect(_on_photos_done)


func _on_photo_progress(_done: int, _total: int, _ok: int) -> void:
	_sync_photos()


func _on_photos_done(ok: int, total: int, missing: Array) -> void:
	var msg := I18n.t("Fotos: %d de %d.") % [ok, total]
	if not missing.is_empty():
		msg += " " + I18n.t("Sem foto: %s.") % ", ".join(missing.slice(0, 6)) + ("…" if missing.size() > 6 else "")
	UIManager.toast(msg, UIColors.GREEN if ok > 0 else UIColors.RED)
	if is_inside_tree():
		refresh.call_deferred()


# --- Captura de movimento ----------------------------------------------------------------------

func _motion_sheet() -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Captura de movimento"), "Screen"))
	v.add_child(UIKit.label(I18n.t("Use um vídeo de treino autorizado no Captura.html para criar um arquivo .cpm.json. Os movimentos valem para adultos fictícios em 2D e 3D."), "Small", true))
	if OS.has_feature("windows"):
		var html := OS.get_executable_path().get_base_dir().path_join("Captura.html")
		if FileAccess.file_exists(html):
			v.add_child(UIKit.button(I18n.t("Abrir estúdio de captura"), "GhostButton", func():
				if OS.shell_open(html) != OK:
					UIManager.toast(I18n.t("Abra Captura.html no seu navegador."), UIColors.RED)))
	v.add_child(UIKit.button(I18n.t("Importar captura"), "PrimaryButton", _import_motion))
	var clips := VideoMotion.library()
	if not clips.is_empty():
		v.add_child(OptionRow.toggle(I18n.t("Usar movimentos importados"), VideoMotion.enabled(), func(on: bool):
			if not VideoMotion.toggle(on):
				UIManager.toast(I18n.t("Não foi possível salvar a escolha."), UIColors.RED)))
		if AppSettings.reduce_motion:
			v.add_child(UIKit.label(I18n.t("As capturas ficam pausadas com a redução de movimento."), "Small", true))
		for key: String in VideoMotion.NAMES:
			if clips.has(key):
				var d: Dictionary = clips[key]
				v.add_child(UIKit.label("%s, %.2f s, %d/%d" % [I18n.t(VideoMotion.NAMES[key]), d.duration, d.measured, d.poses.size()], "Muted", true))
				v.add_child(UIKit.button(I18n.t("Remover captura"), "GhostButton", _remove_motion.bind(key)))
	UIManager.show_modal(v, true)


func _remove_motion(key: String) -> void:
	UIManager.confirm(I18n.t("Remover captura?"), I18n.t("O golpe %s voltará ao movimento original. O arquivo que você importou ficará intacto.") % I18n.t(VideoMotion.NAMES[key]), I18n.t("Remover"), func():
		if not VideoMotion.remove(key):
			UIManager.toast(I18n.t("Não foi possível remover a captura."), UIColors.RED)
		refresh())


func _import_motion() -> void:
	var title := I18n.t("Importar captura")
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if _native_dialog():
		var err := DisplayServer.file_dialog_show(title, folder, "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_check_motion.call_deferred(paths[0]))
		if err == OK:
			return
	var dialog := FileDialog.new()
	dialog.title = title
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.current_dir = folder
	dialog.add_filter("*.json", "CagePulse")
	dialog.file_selected.connect(_check_motion)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.9)


func _check_motion(path: String) -> void:
	var d := VideoMotion.read(path)
	if d.is_empty():
		UIManager.toast(I18n.t("Captura inválida. Selecione o .cpm.json salvo pelo estúdio."), UIColors.RED)
		return
	var title := I18n.t("Substituir captura?") if VideoMotion.library().has(d.technique) else I18n.t("Usar esta captura?")
	var body := "%s  ·  %.2f s\n" % [I18n.t(VideoMotion.NAMES[d.technique]), d.duration]
	body += I18n.t("%d de %d poses medidas. Contato em %.2f s.") % [d.measured, d.frames.size(), d.duration * d.contact]
	body += "\n" + I18n.t("Apenas os movimentos ficam no aparelho. A captura não altera o resultado das lutas.")
	UIManager.confirm(title, body, I18n.t("Importar"), _save_motion.bind(d))


func _save_motion(d: Dictionary) -> void:
	if not VideoMotion.install(d):
		UIManager.toast(I18n.t("Não foi possível gravar a captura."), UIColors.RED)
		return
	UIManager.toast(I18n.t("Captura importada."), UIColors.GREEN)
	refresh()


# --- Exportar e importar ---------------------------------------------------------------------

## Nome sugerido para o arquivo: noite-de-luta-<academia>-<data>.ndl
static func _export_name() -> String:
	var meta := GameManager.save_summary()
	var team := String(meta.get("team", "carreira")).to_lower().validate_filename().replace(" ", "-")
	var d := Time.get_date_dict_from_system()
	return "noite-de-luta-%s-%04d%02d%02d.ndl" % [team, int(d["year"]), int(d["month"]), int(d["day"])]


## Pasta usada quando o aparelho não tem seletor de arquivos nativo.
static func _fallback_dir() -> String:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if dir == "":
		dir = OS.get_user_data_dir()
	return dir.path_join("NoiteDeLuta")


static func _native_dialog() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


func _export() -> void:
	var file := _export_name()
	if _native_dialog():
		DisplayServer.file_dialog_show(I18n.t("Exportar carreira"), _fallback_dir(), file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_export_done(GameManager.export_to(paths[0])))
		return
	DirAccess.make_dir_recursive_absolute(_fallback_dir())
	var path := _fallback_dir().path_join(file)
	_export_done(GameManager.export_to(path), path)


func _export_done(ok: bool, where: String = "") -> void:
	if ok:
		UIManager.toast(I18n.t("Carreira exportada.") + ("" if where == "" else " " + where), UIColors.GREEN)
	else:
		UIManager.toast("Não foi possível exportar a carreira.", UIColors.RED)


func _import() -> void:
	if _native_dialog():
		# Sem filtro: no Android um filtro de extensão desconhecida deixa os arquivos apagados.
		DisplayServer.file_dialog_show(I18n.t("Importar carreira"), _fallback_dir(), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_import_confirm.call_deferred(paths[0]))
		return
	# Sem seletor: o arquivo exportado mais novo da pasta do jogo.
	var dir := _fallback_dir()
	var newest := ""
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".ndl") and (newest == "" or FileAccess.get_modified_time(dir.path_join(f)) > FileAccess.get_modified_time(dir.path_join(newest))):
			newest = f
	if newest == "":
		UIManager.toast("Nenhuma carreira exportada encontrada.", UIColors.RED)
		return
	_import_confirm(dir.path_join(newest))


func _import_confirm(path: String) -> void:
	# Com espaço livre, a importada entra nele e nada é trocado.
	var free := GameManager.free_slot()
	var body := ("A carreira do arquivo entra no espaço %d, que está livre." % free) if free > 0 else "A carreira salva neste aparelho vira a cópia de segurança e a do arquivo entra no lugar."
	UIManager.confirm("Importar esta carreira?", body, "Importar", func():
		if free > 0:
			GameManager.use_slot(free)
		var err := GameManager.import_from(path)
		if err == "":
			UIManager.toast("Carreira importada. Use Continuar no menu.", UIColors.GREEN)
		else:
			UIManager.toast(err, UIColors.RED)
		refresh())


# --- Elenco do mundo real ----------------------------------------------------------------------

func _real_export() -> void:
	var file := "noite-de-luta-mundo-real.json"
	if _native_dialog():
		DisplayServer.file_dialog_show(I18n.t("Exportar elenco"), _fallback_dir(), file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_real_export_done(RealWorld.export_file(paths[0], world())))
		return
	DirAccess.make_dir_recursive_absolute(_fallback_dir())
	var path := _fallback_dir().path_join(file)
	_real_export_done(RealWorld.export_file(path, world()), path)


func _real_export_done(ok: bool, where: String = "") -> void:
	if ok:
		UIManager.toast(I18n.t("Elenco exportado.") + ("" if where == "" else " " + where), UIColors.GREEN)
	else:
		UIManager.toast("Não foi possível exportar o elenco.", UIColors.RED)


func _real_import() -> void:
	if _native_dialog():
		DisplayServer.file_dialog_show(I18n.t("Importar elenco"), _fallback_dir(), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_real_import_done.call_deferred(paths[0]))
		return
	var path := _fallback_dir().path_join("noite-de-luta-mundo-real.json")
	if not FileAccess.file_exists(path):
		UIManager.toast("Nenhum elenco encontrado na pasta do jogo.", UIColors.RED)
		return
	_real_import_done(path)


func _real_import_done(path: String) -> void:
	var err := RealWorld.import_file(path)
	if err == "":
		WorldEditorBase.invalidate()
		GameManager.rev += 1
		UIManager.toast(I18n.t("Elenco importado: %d lutadores.") % RealWorld.count(), UIColors.GREEN)
	else:
		UIManager.toast(err, UIColors.RED)
	refresh()
