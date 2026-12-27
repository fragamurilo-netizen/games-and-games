extends BaseScreen
## Referência local para o editor Visual. Apenas os valores aceitos deixam esta tela.
const Scan := preload("res://scripts/generation/body_capture.gd")
const Sections := preload("res://scripts/generation/silhouette_sections.gd")
var _scan := {}
var _instant := false
const Source := preload("res://scripts/generation/photo_source.gd")
const Study := preload("res://scripts/generation/photo_reference.gd")
const Preview := preload("res://scripts/ui/components/fit_preview_3d.gd")
const Guides := preload("res://scripts/ui/components/photo_guides.gd")
const HEAD_HELP := [
	"Marque as laterais do rosto, sem incluir as orelhas.",
	"Marque os dois cantos da mandíbula, abaixo das orelhas.",
	"Do alto da cabeça, sem contar o cabelo, até a ponta do queixo.",
	"Centralize um ponto em cada pupila.",
	"Marque as bordas externas das narinas.",
	"Marque os dois cantos da boca em repouso.",
	"Marque a largura do rosto logo abaixo dos olhos.",
	"Do canto externo ao interno do olho à esquerda da foto.",
	"Do canto interno ao externo do olho à direita da foto.",
	"Marque a abertura entre as pálpebras sobre a pupila.",
	"Do alto do lábio superior à base do inferior, com a boca fechada.",
	"Da ponta do cabelo até a raiz, no centro da testa.",
]
const BODY_HELP := [
	"Use as bordas dos ombros, na parte mais larga.",
	"Marque a cintura sem incluir os braços.",
	"Marque as laterais dos quadris, acima das coxas.",
	"Trace a altura do alto da cabeça até o chão.",
	"Marque os lados do pescoço logo abaixo do queixo.",
	"Do lado esquerdo ao direito do tórax, sem os braços.",
	"Marque a parte mais larga de um antebraço.",
	"Marque a largura de uma coxa, sem incluir a outra perna.",
	"Marque a maior largura de uma panturrilha.",
	"Marque a parte mais estreita de um tornozelo.",
]
var _actor: Fighter
var _body := false
var _side := false
var _preview_angle := "flat"
var _study: Study
var _texture: ImageTexture
var _guides: Guides
var _index := 0
var _zoom := 1.0
var _center := Vector2.ZERO
var _power := "75"
var _comparing := false
var _hint: Label
var _sample_button: Button
var _swatch: ColorRect
var _next: Button
var _proposal := {}
var _studies: Array[Study] = []
var _history: Array[Dictionary] = []
var _styles := {}
var _single := false
var _original := false
var _aligned := true
var _quality: Label
var _undo_button: Button
var _include: Button
var _add := false
var _fine := true
var _saved := {}
var _static_only := false
var _review := false


func world() -> GameWorld:
	var desk: Variant = params.get("desk") if params != null else null
	return desk if desk is GameWorld else super.world()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Referência por foto")
	show_nav = false
	fit_content = false
	intro_enabled = false
	_actor = p.actor
	screen_subtitle = _actor.display_name()
	_body = p.get("body", false)
	_saved = Source.saved(world(), _actor, p.get("draft", false))
	_static_only = Source.static_only(world(), _actor) or _saved.get("static_only", false)
	if _static_only:
		screen_title = I18n.t("Retrato salvo")


func refresh() -> void:
	var c := reset()
	if _static_only or _review:
		_review_saved(c)
	elif not _scan.is_empty():
		_scan_preview(c)
	elif _study == null:
		_start(c)
	elif _comparing:
		_preview(c)
	else:
		_workspace(c)


func _review_saved(c: VBoxContainer) -> void:
	var img: Image
	if not _saved.is_empty() and _saved == Source.saved(world(), _actor, params.get("draft", false)):
		img = RealPhotos.gallery_image(_saved.path)
	if img == null or img.is_empty():
		c.add_child(UIKit.label(I18n.t("Nenhum retrato disponível neste aparelho para esta ficha."), "Meta", true))
	else:
		var photo := TextureRect.new()
		photo.texture = ImageTexture.create_from_image(img)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.custom_minimum_size.y = minf(content_width(), UILayout.viewport.y * 0.48)
		c.add_child(photo)
		c.add_child(UIKit.label(I18n.t("Origem") + "  •  " + String(_saved.credit), "Meta", true))
	if _static_only:
		c.add_child(UIKit.label(I18n.t("Esta ficha permite usar a foto apenas como retrato estático. O rosto e o corpo em combate ficam iguais."), "Meta", true))
		footer().add_child(UIKit.button(I18n.t("Voltar ao editor"), "PrimaryButton", func(): UIManager.back()))
	else:
		c.add_child(UIKit.button(I18n.t("Voltar às fontes"), "GhostButton", func():
			_review = false
			refresh()))
		if img != null and not img.is_empty():
			c.add_child(UIKit.label(I18n.t("Confirme que é sua foto ou de um adulto que autorizou o uso. Confira as guias e compare antes de aplicar."), "Meta", true))
			footer().add_child(UIKit.button(I18n.t("Tenho autorização • Revisar guias"), "PrimaryButton", _use_saved))


func _use_saved() -> void:
	if _static_only or _saved.is_empty() or _saved != Source.saved(world(), _actor, params.get("draft", false)):
		return
	_review = false
	_open(_saved.path)


func _start(c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["head", "Frente"], ["side", "Perfil"], ["body", "Corpo"]], "body" if _body else ("side" if _side else "head"), func(key: String):
		_body = key == "body"
		_side = key == "side"
		refresh()))
	if _body and Scan.eligible(world(), _actor):
		_scan_menu(c)
	var shot := _view_control({}, minf(content_width() - 12, UILayout.viewport.y * 0.42))
	c.add_child(shot)
	if _side:
		c.add_child(UIKit.label("Foto de perfil", "H3"))
		c.add_child(UIKit.label("Escolha um perfil a 90° com a orelha, o nariz e o queixo visíveis. Ajuste os seis pares de pontos. Você pode combinar com uma foto de frente.", "Meta", true))
	else:
		c.add_child(UIKit.label(I18n.t("De frente, da cabeça aos pés" if _body else "De frente, da cabeça aos ombros"), "H3", true))
		c.add_child(UIKit.label(I18n.t("Mantenha os braços afastados do tronco. Evite roupas largas." if _body else "Use luz uniforme, sem inclinar a cabeça. Deixe olhos e queixo visíveis."), "Meta", true))
	c.add_child(UIKit.label(I18n.t("Compare até quatro fotos do mesmo atleta. Só os ajustes aceitos vão para o editor. As fotos ficam no aparelho."), "Meta", true))
	if not _side and not _body and not _saved.is_empty():
		c.add_child(UIKit.button(I18n.t("Revisar retrato salvo no aparelho"), "GhostButton", func():
			_review = true
			refresh()))
	c.add_child(UIKit.label(I18n.t("Use apenas imagens próprias ou autorizadas de adultos."), "Small", true))
	footer().add_child(UIKit.button(I18n.t("Escolher fotos"), "PrimaryButton", _pick.bind(true), "user"))


func _scan_menu(c: VBoxContainer) -> void:
	c.add_child(UIKit.button(I18n.t("Medir foto no jogo"), "GhostButton", _pick.bind(false, true)))
	c.add_child(UIKit.label(I18n.t("Para a leitura direta, use uma pessoa inteira sobre fundo liso, com os pés separados. Só as larguras visíveis entram no ajuste."), "Small", true))
	c.add_child(UIKit.label(I18n.t("Escaneamento corporal"), "H3"))
	c.add_child(UIKit.label(I18n.t("O estúdio mede as articulações e a silhueta em até quatro fotos de frente. Importe o arquivo .cps.json para conferir as proporções no seu atleta."), "Meta", true))
	var buttons := UIKit.hbox(8)
	c.add_child(buttons)
	if OS.has_feature("windows"):
		var path := OS.get_executable_path().get_base_dir().path_join("Captura.html")
		if FileAccess.file_exists(path):
			var open := UIKit.button(I18n.t("Abrir estúdio"), "GhostButton", func():
				if OS.shell_open(path) != OK:
					UIManager.toast(I18n.t("Abra Captura.html no seu navegador."), UIColors.RED))
			open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buttons.add_child(open)
	var pick := UIKit.button(I18n.t("Importar medidas"), "GhostButton", _pick_scan)
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(pick)


func _pick_scan() -> void:
	var title := I18n.t("Importar medidas")
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(title, folder, "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_load_scan.call_deferred(paths[0]))
		if err == OK:
			return
	var picker := FileDialog.new()
	picker.title = title
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.current_dir = folder
	picker.add_filter("*.json", "CagePulse")
	picker.file_selected.connect(_load_scan)
	picker.visibility_changed.connect(func():
		if not picker.visible:
			picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.9)


func _load_scan(path: String) -> void:
	if not is_inside_tree() or UIManager.current() != self or not _body or _static_only or not Scan.eligible(world(), _actor):
		return
	var data := Scan.read(path)
	if data.is_empty():
		UIManager.toast(I18n.t("Medidas inválidas. Escolha o arquivo .cps.json salvo no estúdio."), UIColors.RED)
		return
	_show_scan(data)


func _show_scan(data: Dictionary) -> void:
	_scan = data
	_comparing = true
	_preview_angle = "front"
	refresh()
	scroll().scroll_vertical = 0


func _scan_preview(c: VBoxContainer) -> void:
	var report := Scan.fit(_scan, world(), _actor, float(_power) * 0.01)
	_proposal = report.get("changes", {})
	var cancel := UIKit.button(I18n.t("Descartar"), "GhostButton", func():
		_scan.clear()
		_comparing = false
		_preview_angle = "flat"
		_proposal = {}
		refresh())
	var actions := UIKit.hbox()
	footer().add_child(actions)
	actions.add_child(cancel)
	if report.is_empty():
		c.add_child(UIKit.label(I18n.t("Não foi possível adaptar as medidas a esta ficha."), "Meta", true))
		return
	c.add_child(UIKit.segment([["front","3D"],["angle","¾"],["side","Perfil"],["flat","2D"]], _preview_angle, func(k: String):
		_preview_angle = k
		refresh()))
	var h := clampf(minf((content_width() - 20) * 0.89, UILayout.viewport.y * 0.47), 194.0, 600.0)
	var pair := UIKit.hbox(12)
	c.add_child(pair)
	for changed in [false, true]:
		var col := UIKit.vbox(6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(col)
		var label := UIKit.colored(I18n.t("Com ajustes") if changed else I18n.t("Atual"), UIColors.D_GOLD if changed else UIColors.D_MUTED, "Caps")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)
		col.add_child(_view_control(_proposal if changed else {}, h))
	c.add_child(UIKit.setting(I18n.t("Intensidade"), UIKit.segment([["25","25%"],["50","50%"],["75","75%"],["100","100%"]], _power, func(k: String):
		_power = k
		refresh())))
	c.add_child(UIKit.colored(I18n.t("Fotos aceitas • %d     Proporções • %d") % [int(_scan.photos), _scan.measures.size()], UIColors.D_GOLD, "Meta", true))
	var parts := [I18n.t("Braço"), I18n.t("Antebraço"), I18n.t("Coxa"), I18n.t("Canela")]
	for i in parts.size():
		var item := UIKit.hbox(10)
		var part := UIKit.label(parts[i], "Meta")
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.add_child(part)
		item.add_child(UIKit.label(("%.1f → %.1f cm" % [report.start[i], report.finish[i]]).replace(".", ","), "Meta"))
		c.add_child(item)
	var detail := I18n.t("O comprimento é o do modelo. A altura e a envergadura da ficha permanecem iguais.")
	if report.limited > 0:
		detail += " " + I18n.t("Ajustes no limite anatômico • %d") % report.limited
	c.add_child(UIKit.label(detail, "Muted", true))
	_changes(c, [])
	var apply := UIKit.button(I18n.t("Aplicar"), "PrimaryButton", _accept)
	apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(apply)


func _pick(add := false, instant := false) -> void:
	_add = add
	_instant = instant
	var mode := DisplayServer.FILE_DIALOG_MODE_OPEN_FILES if add else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show("Escolher foto", "", "", false, mode,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_open_many.call_deferred(paths))
		if err == OK:
			return
	var picker := FileDialog.new()
	picker.title = I18n.t("Escolher foto")
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILES if add else FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Fotos"])
	picker.file_selected.connect(_open)
	picker.files_selected.connect(_open_many)
	picker.visibility_changed.connect(func():
		if not picker.visible:
			picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.9)


func _open_many(paths: PackedStringArray) -> void:
	for path in paths:
		if _add and _studies.size() >= Study.MAX_PHOTOS:
			UIManager.toast(I18n.t("Até quatro fotos por vez."))
			break
		_open(path)


func _open(path: String) -> void:
	if _static_only or not is_inside_tree() or UIManager.current() != self:
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 32 * 1024 * 1024:
		UIManager.toast(I18n.t("Escolha uma imagem acessível de até 32 MB."), UIColors.RED)
		return
	file.close()
	var img := RealPhotos.gallery_image(path)
	if img == null or mini(img.get_width(), img.get_height()) < 64 or not img.get_used_rect().has_area():
		UIManager.toast(I18n.t("Escolha uma foto JPG, PNG ou WebP com pelo menos 64 × 64 pixels."), UIColors.RED)
		return
	if _add and _studies.size() >= Study.MAX_PHOTOS:
		return
	var side := maxi(img.get_width(), img.get_height())
	if side > 1280:
		var width := roundi(img.get_width() * 1280.0 / side)
		var height := roundi(img.get_height() * 1280.0 / side)
		if mini(width, height) < 64:
			UIManager.toast(I18n.t("Recorte a imagem em torno do atleta."), UIColors.RED)
			return
		img.resize(width, height, Image.INTERPOLATE_BILINEAR)
	var model := Study.new(img, _body, _side)
	if _instant and _body and Scan.eligible(world(), _actor):
		_instant = false
		var section_data := Sections.capture(model._small,model.plain_background) if model.outline else {}
		if not section_data.is_empty():
			_show_scan(section_data)
			return
		UIManager.toast(I18n.t("Não consegui separar a silhueta. Confira as guias manualmente."))
	for previous in _studies:
		if previous.fingerprint == model.fingerprint:
			UIManager.toast(I18n.t("Esta foto já está na seleção."))
			return
	if _study != null:
		_remember()
	if _study == null or _add:
		_studies.append(model)
	else:
		_studies[_studies.find(_study)] = model
	_single = false
	_activate(model)


func _remember() -> void:
	var entry := {"items": _studies.duplicate(), "active": _study, "points": _study.points.duplicate(),
		"colors": _study.sampled.duplicate(), "marks": _study.confirmed.duplicate(), "excluded": _study.excluded.duplicate(),
		"zoom": _zoom, "index": _index, "center": _center, "single": _single}
	_history.append(entry)
	if _history.size() > 12:
		_history.pop_front()
	if is_instance_valid(_undo_button):
		_undo_button.disabled = false


func _undo() -> void:
	if _history.is_empty():
		return
	var entry: Dictionary = _history.pop_back()
	_studies = entry.items
	_study = entry.active
	_side = _study.profile
	_study.points = entry.points
	_study.sampled = entry.colors
	_study.confirmed = entry.marks
	_study.excluded = entry.excluded
	_zoom = entry.zoom
	_index = entry.index
	_center = entry.center
	_single = entry.single
	_texture = ImageTexture.create_from_image(_study.img)
	refresh()


func _activate(model: Study) -> void:
	_study = model
	_side = model.profile
	_texture = ImageTexture.create_from_image(model.img)
	_center = _texture.get_size() * 0.5
	_zoom = 1.0
	_index = 0
	_comparing = false
	refresh()
	scroll().scroll_vertical = 0


func _remove() -> void:
	if _studies.size() < 2:
		return
	_remember()
	var pos := _studies.find(_study)
	_studies.remove_at(pos)
	_activate(_studies[mini(pos, _studies.size() - 1)])


func _rotate() -> void:
	_remember()
	var img: Image = _study.img.duplicate()
	img.rotate_90(CLOCKWISE)
	var model := Study.new(img, _body, _study.profile)
	_studies[_studies.find(_study)] = model
	_activate(model)


func _reset_guides() -> void:
	_remember()
	_study.reset()
	_activate(_study)


func _names() -> Array:
	if _study.profile:
		return Study.Profile.LABELS
	if _body:
		return Study.BODY
	return Study.HEAD + Study.COLORS.slice(0, 2 if _actor.is_female() else 3)


func _strip(c: VBoxContainer) -> void:
	var row := UIKit.hbox(8)
	c.add_child(row)
	var compact := _studies.size() >= 3
	for model in _studies:
		var pic := Button.new()
		var side := 54 if compact else 64
		pic.custom_minimum_size = Vector2(side, side)
		pic.theme_type_variation = "ChipButton"
		pic.toggle_mode = true
		pic.button_pressed = model == _study
		var image := TextureRect.new()
		if model.thumb == null:
			var miniature: Image = model.img.duplicate()
			var factor := minf(1.0, 112.0 / maxi(miniature.get_width(), miniature.get_height()))
			miniature.resize(maxi(1, roundi(miniature.get_width() * factor)), maxi(1, roundi(miniature.get_height() * factor)), Image.INTERPOLATE_BILINEAR)
			model.thumb = ImageTexture.create_from_image(miniature)
		image.texture = model.thumb
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.position = Vector2(4, 4)
		image.size = Vector2(side - 8, side - 8)
		pic.add_child(image)
		pic.pressed.connect(_activate.bind(model))
		pic.draw.connect(func():
			var tint := UIColors.D_RED if model.problem() != "" else (UIColors.D_GOLD if model == _study else UIColors.D_LINE)
			pic.draw_rect(Rect2(Vector2.ZERO, pic.size), tint, false, 3.0))
		row.add_child(pic)
	if _studies.size() < Study.MAX_PHOTOS:
		row.add_child(UIKit.icon_button("plus", _pick.bind(true), I18n.t("Adicionar foto")))
	if _studies.size() > 1:
		row.add_child(UIKit.icon_button("minus", _remove, I18n.t("Remover foto selecionada")))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	row.add_child(UIKit.button(I18n.t("Trocar"), "TextButton", _pick))
	row.add_child(UIKit.button(I18n.t("Girar"), "TextButton", _rotate))


func _orientation(next: String) -> void:
	var profile := next == "side"
	if profile == _study.profile:
		return
	_remember()
	var model := Study.new(_study.img, false, profile)
	_studies[_studies.find(_study)] = model
	_activate(model)


func _flip_profile() -> void:
	_remember()
	for i in _study.points.size():
		_study.points[i].x = _study.img.get_width() - 1 - _study.points[i].x
	_zoom = 1.0
	_center = _texture.get_size() * 0.5
	refresh()


func _workspace(c: VBoxContainer) -> void:
	var panel := c
	var wide := content_width() > 740
	_strip(c)
	if not _body:
		var modes := UIKit.hbox(8)
		c.add_child(modes)
		var picker := UIKit.segment([["front","Frente"], ["side","Perfil"]], "side" if _study.profile else "front", _orientation)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modes.add_child(picker)
		if _study.profile:
			modes.add_child(UIKit.button("Inverter perfil", "GhostButton", _flip_profile))
	if wide:
		var row := UIKit.hbox(20)
		c.add_child(row)
		panel = UIKit.vbox(12)
		panel.custom_minimum_size.x = 356
		row.add_child(panel)
		c = UIKit.vbox(12)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
	_guides = Guides.new()
	_guides.custom_minimum_size.y = clampf(UILayout.viewport.y - (335 if wide else 654), 300, 644)
	c.add_child(_guides)
	_guides.setup(_study, _texture, _index, _zoom, _center)
	_guides.moved.connect(func():
		_zoom = _guides.zoom
		_center = _guides.center)
	_guides.edited.connect(_update_status)
	_guides.editing_started.connect(_remember)
	_quality = UIKit.label("", "Meta", true)
	panel.add_child(_quality)
	var names := _names()
	var items := []
	for i in names.size():
		items.append([str(i), I18n.t(names[i])])
	panel.add_child(UIKit.scroll_tabs(items, str(_index), _select))
	_hint = UIKit.label("", "Meta", true)
	_hint.custom_minimum_size.y = 56
	panel.add_child(_hint)
	if not _body and _index >= Study.HEAD.size():
		var row := UIKit.hbox()
		_swatch = ColorRect.new()
		_swatch.custom_minimum_size.x = 52
		row.add_child(_swatch)
		_sample_button = UIKit.button("", "GhostButton", _toggle_color)
		_sample_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_sample_button)
		panel.add_child(row)
	elif _index >= (Study.BODY_BASE if _body else Study.HEAD_BASE):
		_include = UIKit.button("", "GhostButton", _toggle_guide)
		panel.add_child(_include)
	panel.add_child(UIKit.segment([["1", "1×"], ["2", "2×"], ["4", "4×"], ["6", "6×"]], str(int(_zoom)), func(k: String):
		_guides.magnify(float(k))
		refresh()))
	var actions := UIKit.hbox()
	footer().add_child(actions)
	_undo_button = UIKit.button(I18n.t("Desfazer"), "GhostButton", _undo)
	_undo_button.disabled = _history.is_empty()
	actions.add_child(_undo_button)
	if _index < names.size() - 1:
		actions.add_child(UIKit.button(I18n.t("Próximo"), "GhostButton", func(): _select(str(_index + 1))))
	_next = UIKit.button(I18n.t("Comparar"), "PrimaryButton", _compare)
	_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_next)
	panel.add_child(UIKit.button(I18n.t("Restaurar pontos desta foto"), "TextButton", _reset_guides))
	_update_status()


func _select(key: String) -> void:
	_index = int(key)
	_guides.select(_index)
	refresh()


func _toggle_color() -> void:
	_remember()
	var i := _index - Study.HEAD.size()
	_study.sampled[i] = not _study.sampled.get(i, false)
	_update_status()


func _toggle_guide() -> void:
	_remember()
	if _study.tracked(_index):
		_study.confirmed.erase(_index)
		_study.excluded[_index] = true
	else:
		_study.confirmed[_index] = true
	_guides.queue_redraw()
	_update_status()


func _update_status() -> void:
	var info := _study.assess()
	var warning := _study.problem()
	var status := "Boa leitura" if info.score >= 0.72 else ("Leitura regular" if info.score >= 0.46 else "Leitura baixa")
	_quality.text = "%d/%d   •   %s   •   %s" % [_studies.find(_study) + 1, _studies.size(), I18n.t(status), I18n.t(info.tip if warning.is_empty() else "Revisar pontos")]
	_quality.add_theme_color_override("font_color", UIColors.D_GOLD if info.valid else UIColors.D_RED)
	_next.disabled = warning != ""
	if not _body and _index >= Study.HEAD.size():
		var i := _index - Study.HEAD.size()
		var rgb := _study.sample(i)
		_swatch.color = rgb
		_sample_button.disabled = rgb.a < 0.72
		_sample_button.text = I18n.t("Manter cor atual" if _study.sampled.get(i, false) else "Usar cor próxima")
		_hint.text = I18n.t("Toque em uma área sem reflexos. A cor é opcional.")
		if _sample_button.disabled:
			_hint.text = I18n.t("Mova o ponto para dentro da silhueta.")
	else:
		_hint.text = I18n.t(Study.Profile.HELP[_index] if _study.profile else (BODY_HELP[_index] if _body else HEAD_HELP[_index]))
		if _index >= (Study.BODY_BASE if _body else Study.HEAD_BASE):
			_include.text = I18n.t("Retirar medida" if _study.tracked(_index) else "Incluir medida")
	if warning != "":
		_hint.text = I18n.t(warning)
	_hint.add_theme_color_override("font_color", UIColors.D_RED if warning != "" else UIColors.D_MUTED)


func _compare() -> void:
	if _study.problem() != "":
		return
	_comparing = true
	_original = true
	_aligned = true
	_preview_angle = "side" if _study.profile else "flat"
	refresh()
	scroll().scroll_vertical = 0


func _view_control(changes: Dictionary, height: float) -> Control:
	var view: Control
	if _comparing and _preview_angle != "flat":
		var preview := Preview.new()
		var angle := float({"front":0.0,"angle":PI/4,"side":PI/2}.get(_preview_angle, 0))
		if _study != null and _study.profile and _study.axis().x < 0:
			angle *= -1
		preview.setup(world(), _actor, changes, height, angle, not _body)
		if not _scan.is_empty():
			preview.custom_minimum_size.x = height * 0.49
		return preview
	if _body:
		var body := BodyView.new()
		body.live = false
		body.set_fighter(world(), _actor)
		body.look = _actor.look.merged(changes, true)
		body.look.outfit = 0
		body.ref_cm = _actor.height_cm + 4
		view = body
	else:
		var face := PortraitView.new()
		face.blank = true
		face.custom_minimum_size = Vector2(height, height)
		face.cutout = not _comparing
		face.framing = PortraitView.FRAME_FM
		var look := RealPhotos.portrait_look(_actor, world()).merged(changes, true)
		face.set_face_async(int(look.get("semente", _actor.face_seed)), int(look.get("base_visual", _actor.eth)), world().age_of(_actor), look)
		view = face
	view.custom_minimum_size = Vector2(height * 0.48 if _body else height, height)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


## O referencial da régua também orienta a imagem à esquerda. Só o controle
## da prévia gira e muda de escala. A textura e as medidas ficam intactas.
func _aligned_photo(h: float) -> Control:
	var frame := Control.new()
	frame.clip_contents = true
	frame.custom_minimum_size = Vector2(h * 0.46 if _body else h, h)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var photo := TextureRect.new()
	photo.texture = _texture
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.size = _texture.get_size()
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	var axis := _study.axis()
	if axis.x < 0:
		axis = -axis
	var down := Vector2(-axis.y, axis.x)
	var top := 6 if _body else (2 if _study.profile else 4)
	var height := absf((_study.points[top + 1] - _study.points[top]).dot(down))
	var center := _study.points[top].lerp(_study.points[top + 1], 0.5)
	if _study.profile:
		center += axis * (_study._mid(0) - center).dot(axis)
	var flat := _preview_angle == "flat"
	var cover := 0.94 if _body else (0.74 if flat else 0.56)
	var y := 0.50 if _body else (0.48 if flat else 0.41)
	photo.scale = Vector2.ONE * (cover * h / maxf(height, 1.0))
	photo.rotation = -axis.angle()
	photo.position = Vector2(frame.custom_minimum_size.x * 0.5, y * h) - (center * photo.scale).rotated(photo.rotation)
	return frame


func _preview(c: VBoxContainer) -> void:
	var set_used := [_study] if _single else _studies
	var result := Study.combine(set_used, _actor, float(_power) / 100.0, world(), _styles, _fine)
	_proposal = result.changes
	var options := [["current", "Atual"], ["source", "Foto alinhada"], ["whole", "Inteira"]]
	c.add_child(UIKit.segment(options, ("source" if _aligned else "whole") if _original else "current", func(k: String):
		_original = k != "current"
		_aligned = k == "source"
		refresh()))
	c.add_child(UIKit.segment([["flat","2D"],["front","3D"],["angle","¾"],["side","Perfil"]], _preview_angle, func(k: String):
		_preview_angle = k
		refresh()))
	var width := (content_width() - 22.0) * 0.5
	var h := minf(width * (1.94 if _body and _preview_angle == "flat" else 1.0), maxf(225, UILayout.viewport.y - 655))
	var pair := UIKit.hbox(12)
	c.add_child(pair)
	for changed in [false, true]:
		var col := UIKit.vbox(10)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(col)
		var source := "Foto %d" % (_studies.find(_study) + 1) if _original else "Atual"
		var title := UIKit.colored(I18n.t("Com ajustes" if changed else source), UIColors.D_GOLD if changed else UIColors.D_MUTED, "Caps")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
		if not changed and _original and _aligned:
			col.add_child(_aligned_photo(h))
		elif not changed and _original:
			var photo := TextureRect.new()
			photo.texture = _texture
			photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			photo.custom_minimum_size.y = h
			col.add_child(photo)
		else:
			col.add_child(_view_control(_proposal if changed else {}, h))
	if _studies.size() > 1:
		c.add_child(UIKit.segment([["all", "Combinar fotos"], ["one", "Só esta foto"]], "one" if _single else "all", func(k: String):
			_single = k == "one"
			refresh()))
	var note := "1 foto  •  %d medidas" % result.axes if set_used.size() == 1 else "%d de %d fotos  •  %d medidas" % [result.count, set_used.size(), result.axes]
	if not result.disagree.is_empty():
		note += "  •  %d a revisar" % result.disagree.size()
	c.add_child(UIKit.colored(note, UIColors.D_GOLD, "Meta", true))
	var report: Dictionary = result.calibration
	var available := _body or set_used.any(func(model: Study) -> bool: return model.profile or not model.auto.is_empty())
	if available:
		c.add_child(UIKit.segment([["guides","Guias"],["fine","Ajuste fino"]], "fine" if _fine else "guides", func(k: String):
			_fine = k == "fine"
			refresh()))
		if _fine:
			var lines := PackedStringArray()
			if report.get("body", 0) > 0:
				lines.append("%d larguras • Diferença média para as guias %.1f%% → %.1f%%" % [report.body, 100.0 * report.before, 100.0 * report.after])
			if report.get("front", 0) > 0:
				lines.append("%d proporções faciais" % report.front)
			if report.get("profile", 0) > 0:
				lines.append("Projeções de perfil ajustadas • %d" % report.profile)
			elif _study.profile:
				lines.append("Marque o nariz e o queixo para ajustar a projeção de perfil.")
			if lines.is_empty():
				lines.append("As guias já dão o ajuste disponível para esta referência.")
			c.add_child(UIKit.label("  •  ".join(lines), "Meta", true))
	c.add_child(UIKit.segment([["25", "25%"], ["50", "50%"], ["75", "75%"], ["100", "100%"]], _power, func(p: String):
		_power = p
		refresh()))
	if not _body and not result.styles.is_empty():
		c.add_child(UIKit.label(I18n.t("Sugestões de estilo"), "H3"))
		var suggestions := HFlowContainer.new()
		suggestions.add_theme_constant_override("h_separation", 8)
		c.add_child(suggestions)
		var catalogs := {"fs": FaceGen.FACE_SHAPES, "hs": FaceGen.HAIR_STYLES, "bd": FaceGen.BEARDS}
		for key: String in result.styles:
			var name_style: String = catalogs[key][result.styles[key]]
			suggestions.add_child(UIKit.chip(I18n.t(name_style), _styles.get(key, false), null, _toggle_style.bind(key)))
	var detail := "Altura, peso e alcance ficam iguais." if _body else "Toque para testar cada sugestão."
	if result.styles.is_empty() and not _body:
		detail = "Os controles ajustam a forma do rosto. Confira o resultado de frente e de perfil."
	if result.count != set_used.size():
		detail = "Fotos com pontos inválidos ou repetidas ficaram de fora."
	if not _body and RealPhotos.show_photo(_actor, world()):
		detail += " A ficha passa a usar o desenho. Sua foto salva continua disponível."
	c.add_child(UIKit.label(I18n.t(detail), "Meta", true))
	_changes(c, result.disagree)
	var actions := UIKit.hbox()
	footer().add_child(actions)
	actions.add_child(UIKit.button(I18n.t("Rever pontos"), "GhostButton", func():
		_comparing = false
		refresh()))
	var apply := UIKit.button(I18n.t("Aplicar"), "PrimaryButton", _accept)
	apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(apply)


func _toggle_style(key: String) -> void:
	_styles[key] = not _styles.get(key, false)
	refresh()


## Mais perto do desenho atual ou da referência. Mostra variações relativas na
## escala do editor, sem inventar medidas em centímetros a partir da foto.
func _changes(c: VBoxContainer, conflicts: Array) -> void:
	var current := _actor.look if _body else RealPhotos.portrait_look(_actor, world())
	var dna := VisualIdentity.resolve(int(current.get("semente", _actor.face_seed)), current)
	var delta := {}
	var captions := {
		"width": "Largura do rosto", "length": "Altura do rosto", "jaw": "Mandíbula",
		"chin": "Queixo", "spacing": "Distância entre olhos", "nose": "Largura do nariz",
		"tip": "Ponta do nariz", "orbit": "Órbita", "ears": "Orelhas", "bridge": "Ponte nasal", "mouth": "Boca", "shoulders": "Ombros",
		"waist": "Cintura", "hips": "Quadris", "neck_width": "Pescoço",
		"torso": "Tronco", "waist_height": "Altura da cintura", "lats": "Dorsais",
		"cheek": "Maçãs", "eyes": "Largura dos olhos", "slant": "Inclinação", "lid": "Pálpebras",
		"lips": "Lábios", "volume": "Volume do cabelo", "ribs": "Tórax", "forearms": "Antebraços",
		"arms":"Proporção dos braços", "legs":"Proporção das pernas", "wrists":"Punhos", "upper":"Braços",
		"lower": "Pernas", "quads": "Coxas", "calves": "Panturrilhas", "ankles": "Tornozelos",
	}
	if not conflicts.is_empty():
		var labels := PackedStringArray()
		for key: String in conflicts:
			labels.append(I18n.t(captions.get(key, key)))
		c.add_child(UIKit.colored(I18n.t("Confira nas fotos") + "  •  " + ", ".join(labels), UIColors.D_GOLD, "Meta", true))
	for axis: String in captions:
		if _proposal.has("an_" + axis):
			delta[axis] = float(_proposal["an_" + axis]) - float(dna[axis])
	var ranked := delta.keys()
	ranked.sort_custom(func(a: String, b: String) -> bool: return absf(delta[a]) > absf(delta[b]))
	for axis: String in ranked.slice(0, 3):
		if absf(delta[axis]) < 0.025:
			continue
		var r := UIKit.hbox(12)
		var name_l := UIKit.fit_font(UIKit.label(I18n.t(captions[axis]), "Meta"), 16)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(name_l)
		var line := Control.new()
		line.custom_minimum_size = Vector2(minf(content_width() * 0.41, 320), 26)
		var a := float(dna[axis])
		var b := float(_proposal["an_" + axis])
		line.draw.connect(func():
			var y := line.size.y * 0.5
			var width := line.size.x - 16
			var x0 := Vector2(8 + width * (a + 1.0) * 0.5, y)
			var x1 := Vector2(8 + width * (b + 1.0) * 0.5, y)
			line.draw_line(Vector2(8, y), Vector2(8 + width, y), UIColors.D_LINE, 4)
			line.draw_line(x0, x1, UIColors.D_GOLD_DARK, 4)
			line.draw_circle(x0, 5, UIColors.D_MUTED, true, -1, true)
			line.draw_circle(x1, 6, UIColors.D_GOLD, true, -1, true))
		r.add_child(line)
		c.add_child(r)


func _accept() -> void:
	if _static_only or UIManager.current() != self or _proposal.is_empty():
		return
	var cb: Callable = params.accept
	if not _body and RealPhotos.show_photo(_actor, world()):
		_proposal.drawn_portrait = 1
	UIManager.back()
	cb.call(_proposal, _body)
