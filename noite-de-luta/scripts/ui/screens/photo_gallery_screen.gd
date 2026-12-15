extends BaseScreen
## Fotos estáticas. O conteúdo da pesquisa vive só nesta tela. Uma escolha
## explícita salva o recorte e a fonte no aparelho, sem mexer no boneco.
const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const Job := preload("res://scripts/generation/real_photo_request.gd")
const KINDS := {"portrait":"Retrato", "body":"Corpo inteiro", "event":"Eventos", "archive":"Arquivo"}
const SYMBOLS := {"portrait":"user", "body":"shirt", "event":"news", "archive":"archive"}
var _fighter: Fighter
var _wanted := {}
var _name := ""
var _hint := ""
var _source := "ufc"
var _field: LineEdit
var _panels: VBoxContainer
var _matches: VBoxContainer
var _batch: VBoxContainer
var _auto := true
var _job: Job
var _items := []
var _choice := 0
var _error := ""
var _loading := ""
var _textures := {}
var _last_result := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Fotos online")
	show_nav = false
	intro_enabled = false
	fit_content = false
	scroll().follow_focus = true
	if world() != null and p.has("id"):
		_fighter = world().fighter(int(p.id))
	for row: Array in RealPhotos.wanted():
		_wanted[RealPhotos.slug(row[0], row[1])] = row
	_name = String(p.get("name", "")).strip_edges().left(96)
	if _fighter != null:
		_name = (_fighter.first + " " + _fighter.last).strip_edges()
		screen_subtitle = _fighter.display_name()
	_set_target(_name)


func _set_target(input: String) -> void:
	_name = input.strip_edges().left(96)
	var key := RealPhotos.slug(_name, "")
	_hint = String(_wanted[key][2]) if _wanted.has(key) else ""
	_source = "pfl" if RealPhotos.official_url(key).begins_with(RealPhotos.PFL_HEADSHOTS) else "ufc"


func on_hide() -> void:
	_stop(false)


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	var row := UIKit.hbox(UITokens.S1)
	_field = LineEdit.new()
	_field.placeholder_text = I18n.t("Nome do atleta")
	_field.accessibility_name = _field.placeholder_text
	_field.max_length = 96
	_field.clear_button_enabled = true
	_field.select_all_on_focus = true
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size.y = 68
	_field.text = _name
	_field.text_submitted.connect(_submit)
	_field.text_changed.connect(_suggest)
	row.add_child(_field)
	row.add_child(UIKit.icon_button("search", func(): _submit(_field.text), I18n.t("Buscar por nome")))
	c.add_child(row)
	_matches = UIKit.vbox(UITokens.S1)
	c.add_child(_matches)
	c.add_child(UIKit.segment(Catalog.GROUPS, _source, _switch))
	_panels = UIKit.vbox(UITokens.S2)
	c.add_child(_panels)
	_batch = UIKit.vbox(UITokens.S1)
	c.add_child(_batch)
	_show_batch()
	if _auto:
		_auto = false
		if _name != "":
			_find()
			return
	_paint()


func _suggest(value: String) -> void:
	UIKit.clear(_matches)
	var q := RealPhotos.slug(value, "")
	if q.length() < 2:
		return
	for key: String in _wanted:
		if not q in key:
			continue
		var row: Array = _wanted[key]
		var title := ("%s %s" % [row[0], row[1]]).strip_edges()
		_matches.add_child(UIKit.menu_row("user", title, "", _submit.bind(title)))
		if _matches.get_child_count() == 4:
			break


func _submit(value: String) -> void:
	_field.release_focus()
	if RealPhotos.slug(value, "") != RealPhotos.slug(_name, ""):
		_set_target(value)
	else:
		_name = value.strip_edges()
	refresh()
	_find()


func _switch(source: String) -> void:
	if _field.text != _name:
		_set_target(_field.text)
	_source = source
	_show_batch()
	_field.release_focus()
	UIKit.clear(_matches)
	_find()


func _stop(show := true) -> void:
	var old := _job
	_job = null
	_loading = ""
	if is_instance_valid(old):
		old.cancel()
		old.queue_free()
	if show:
		_error = I18n.t("Busca interrompida")
		_paint()


func _begin(text: String) -> Job:
	_stop(false)
	_job = Job.new()
	add_child(_job)
	_error = ""
	_loading = text
	_paint()
	return _job


func _find() -> void:
	_stop(false)
	_choice = 0
	_items.clear()
	_textures.clear()
	_error = ""
	if RealPhotos.slug(_name, "").length() < 2:
		_error = I18n.t("Digite o nome do atleta.")
		_paint()
		return
	var client := _begin(I18n.t("Procurando fotos…"))
	var rows := await client.search(_source, _name, "", _hint)
	if client != _job:
		return
	_items = rows
	if rows.is_empty():
		_error = I18n.t("Fonte indisponível. Tente de novo ou escolha outra.") if client.offline else I18n.t("Nenhuma foto nesta fonte. Tente outra.")
		_stop(false)
		_paint()
		return
	_select(0)


func _select(idx: int) -> void:
	if idx < 0 or idx >= _items.size():
		return
	_stop(false)
	_choice = idx
	_error = ""
	if _textures.has(idx):
		_paint()
		return
	var client := _begin(I18n.t("Carregando foto…"))
	var img := await client.photo(_items[idx].url)
	if client != _job:
		return
	_stop(false)
	if img != null:
		if _textures.size() >= 3:
			_textures.erase(_textures.keys()[0])
		_textures[idx] = ImageTexture.create_from_image(img)
	else:
		_error = I18n.t("Foto indisponível. Tente outra imagem.")
	_paint()


func _paint() -> void:
	UIKit.clear(_panels)
	UIKit.clear(footer())
	hide_footer()
	if _items.is_empty():
		if _loading != "" or _error != "":
			_status(_panels)
		else:
			_panels.add_child(UIKit.section_header(I18n.t("Elenco importado") if RealWorld.has_user_file() else I18n.t("Mundo real")))
			for key: String in _wanted.keys().slice(0, 5):
				var row: Array = _wanted[key]
				var name_t := ("%s %s" % [row[0], row[1]]).strip_edges()
				_panels.add_child(UIKit.menu_row("user", name_t, "", _submit.bind(name_t)))
		return
	var item: Dictionary = _items[_choice]
	var split := UILayout.is_landscape() or content_width() > 1100.0
	var info := UIKit.vbox(UITokens.S1)
	var viewer := UIKit.vbox(UITokens.S1)
	if split:
		var columns := UIKit.hbox(UITokens.S3)
		viewer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(viewer)
		columns.add_child(info)
		_panels.add_child(columns)
	else:
		_panels.add_child(viewer)
		_panels.add_child(info)
	var head := UIKit.hbox(UITokens.S2)
	var title := UIKit.fit_font(UIKit.label(_name, "Section"), UITokens.F_SMALL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(title)
	head.add_child(UIKit.label("%02d / %02d" % [_choice + 1, _items.size()], "Caps"))
	viewer.add_child(head)
	var height := clampf(UILayout.viewport.y - (398.0 if split else 780.0), 190.0 if split else 300.0, 760.0)
	var image_box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK_2
	image_box.add_theme_stylebox_override(&"panel", sb)
	image_box.custom_minimum_size.y = height
	viewer.add_child(image_box)
	var texture: ImageTexture = _textures.get(_choice)
	if texture != null:
		var full := TextureRect.new()
		full.texture = texture
		full.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		full.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		full.accessibility_name = "%s · %s" % [_name, I18n.t(KINDS[item.kind])]
		image_box.add_child(full)
	else:
		var center := CenterContainer.new()
		var feedback := UIKit.vbox(UITokens.S2)
		feedback.custom_minimum_size.x = minf(380.0, content_width() * (0.4 if split else 0.8))
		_status(feedback)
		center.add_child(feedback)
		image_box.add_child(center)
	var controls := UIKit.hbox(UITokens.S2)
	var back := UIKit.icon_button("back", _select.bind(_choice - 1), I18n.t("Foto anterior"))
	back.disabled = _choice == 0
	controls.add_child(back)
	var kind := UIKit.fit_font(UIKit.label(I18n.t(KINDS[item.kind]), "H3"), UITokens.F_META)
	kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kind.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(kind)
	var next := UIKit.icon_button("forward", _select.bind(_choice + 1), I18n.t("Próxima foto"))
	next.disabled = _choice + 1 == _items.size()
	controls.add_child(next)
	info.add_child(controls)
	var strip := UIKit.hbox(UITokens.S1)
	for i in _items.size():
		var button := UIKit.button("", "InkButton" if i == _choice else "GhostButton", _select.bind(i))
		button.custom_minimum_size = Vector2(78, 82)
		button.accessibility_name = "%s · %d" % [I18n.t(KINDS[_items[i].kind]), i + 1]
		button.tooltip_text = button.accessibility_name
		if _textures.has(i):
			var thumb := TextureRect.new()
			thumb.texture = _textures[i]
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(thumb)
			thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		else:
			button.icon = UIKit.icon(SYMBOLS[_items[i].kind])
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_constant_override(&"icon_max_width", 31)
		strip.add_child(button)
	var rail := ScrollContainer.new()
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.follow_focus = true
	rail.add_child(strip)
	info.add_child(rail)
	rail.ensure_control_visible.call_deferred(strip.get_child(_choice))
	if item.caption != "":
		info.add_child(UIKit.label(item.caption, "Small", true))
	info.add_child(UIKit.label(item.credit, "Meta", true))
	info.add_child(UIKit.button(I18n.t("Abrir fonte"), "GhostButton", _open_source.bind(item.page), "globe"))
	if texture != null and _applicable():
		footer().add_child(UIKit.button(I18n.t("Usar como retrato"), "PrimaryButton", _preview.bind(texture, item)))


func _applicable() -> bool:
	var key := RealPhotos.slug(_name, "")
	if _fighter != null:
		return RealPhotos.eligible(_fighter, world()) and RealPhotos.slug(_fighter.first, _fighter.last) == key
	return _wanted.has(key)


func _open_source(url: String) -> void:
	if Catalog.allowed(url, false) or (url.begins_with("https://commons.wikimedia.org/wiki/File:") and Catalog._safe(url)):
		OS.shell_open(url)


func _preview(texture: ImageTexture, item: Dictionary) -> void:
	if not _applicable():
		return
	var first := _fighter.first if _fighter != null else String(_wanted[RealPhotos.slug(_name, "")][0])
	var last := _fighter.last if _fighter != null else String(_wanted[RealPhotos.slug(_name, "")][1])
	var box := UIKit.vbox(UITokens.S2)
	box.custom_minimum_size.x = minf(480.0, content_width() * 0.83)
	box.add_child(UIKit.fit_font(UIKit.label(_name, "Section"), UITokens.F_META))
	var frame = load("res://scripts/ui/screens/fighter_screen.gd").PhotoFrame.new(texture.get_image())
	var controls := box
	if UILayout.is_landscape():
		var columns := UIKit.hbox(UITokens.S2)
		frame.custom_minimum_size = Vector2(264, 264)
		controls = UIKit.vbox(UITokens.S1)
		controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.alignment = BoxContainer.ALIGNMENT_CENTER
		columns.add_child(frame)
		columns.add_child(controls)
		box.add_child(columns)
	else:
		box.add_child(frame)
	var slider := HSlider.new()
	slider.min_value = 1.0
	slider.max_value = 8.0
	slider.step = 0.01
	slider.custom_minimum_size.y = 58
	slider.value = minf(texture.get_width(), texture.get_height()) / frame.side
	slider.accessibility_name = I18n.t("Zoom do retrato")
	slider.value_changed.connect(frame.zoom_to)
	controls.add_child(slider)
	controls.add_child(UIKit.label(I18n.t("Arraste para enquadrar o rosto."), "Small", true))
	var replace := FileAccess.file_exists(RealPhotos.path_for(first, last))
	controls.add_child(UIKit.button(I18n.t("Substituir retrato") if replace else I18n.t("Salvar retrato"), "PrimaryButton", func():
		var err := RealPhotos.save_for(first, last, texture.get_image(), frame.frame(), item)
		if err != "":
			UIManager.toast(err, UIColors.RED)
			return
		if _fighter != null and _fighter.look.erase("drawn_portrait"):
			GameManager.save_now()
		UIManager.close_modal()
		UIManager.toast(I18n.t("Retrato salvo no aparelho."), UIColors.GREEN)
		_show_batch()
		if _fighter != null:
			UIManager.back()))
	controls.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(box)


func _status(c: VBoxContainer) -> void:
	var text := _error if _loading == "" else _loading
	c.add_child(UIKit.label(text, "Small", true))
	if _loading != "":
		c.add_child(UIKit.button(I18n.t("Cancelar busca"), "GhostButton", _stop))
	else:
		c.add_child(UIKit.button(I18n.t("Tentar novamente"), "GhostButton", _find if _items.is_empty() else _select.bind(_choice)))


func _show_batch() -> void:
	UIKit.clear(_batch)
	if RealPhotoFetcher.running():
		var job := RealPhotoFetcher.current
		if not job.progress.is_connected(_update_batch):
			job.progress.connect(_update_batch)
			job.finished.connect(_finish_batch)
		_batch.add_child(UIKit.bar(job.done, maxi(job.total, 1), UIColors.ACCENT))
		_batch.add_child(UIKit.menu_row("close", I18n.t("Parar lote"), I18n.t("%d de %d  ·  %d salvas") % [job.done, job.total, job.ok], job.cancel))
	else:
		var text := I18n.t("Elenco importado e lendas") if RealWorld.has_user_file() else I18n.t("Mundo real")
		_batch.add_child(UIKit.menu_row("down", I18n.t("Baixar fotos que faltam"), _last_result if _last_result != "" else text, _start_batch))
	if _applicable():
		var saved := RealPhotos.credit_for(_name, "")
		if not saved.is_empty():
			_batch.add_child(UIKit.menu_row("globe", I18n.t("Fonte do retrato salvo"), saved.credit, _open_source.bind(saved.page)))


func _start_batch() -> void:
	var count := 0
	for row: Array in _wanted.values():
		if not FileAccess.file_exists(RealPhotos.path_for(row[0], row[1])):
			count += 1
	if count == 0:
		UIManager.toast(I18n.t("Todas as fotos já estão no aparelho."))
		return
	UIManager.confirm(I18n.t("Baixar %d retratos?") % count, I18n.t("A busca usa internet e continua ao sair da tela. Fotos salvas são mantidas."), I18n.t("Baixar"), func():
		if not RealPhotoFetcher.running():
			RealPhotoFetcher.start(get_tree())
		_show_batch())


func _update_batch(_done: int, _total: int, _ok: int) -> void:
	_show_batch()


func _finish_batch(ok: int, total: int, missing: Array) -> void:
	_last_result = I18n.t("%d de %d salvas") % [ok, total]
	if not missing.is_empty():
		_last_result += I18n.t(" · %d sem foto") % missing.size()
	_show_batch()
