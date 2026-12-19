extends BaseScreen
## Fotos estáticas. O conteúdo da pesquisa vive só nesta tela. Uma escolha
## explícita salva o recorte e a fonte no aparelho, sem mexer no boneco.
## 3.16: "Modelar boneco pelas fotos" busca em todas as fontes, mede o rosto
## (e o porte, nas fotos de corpo inteiro) no aparelho e, se o jogador aplicar,
## o retrato e o boneco passam a seguir as medidas (PhotoModel).
const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const Job := preload("res://scripts/generation/real_photo_request.gd")
const Study := preload("res://scripts/generation/photo_reference.gd")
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
## 3.16: "Modelar pelas fotos" busca em todas as fontes, mede o rosto e propõe o retrato.
var _model_job: Job
var _model_text := ""
var _measures: Array = []
var _bodies: Array = []
## 3.27: a melhor foto de frente (para tirar a pele do rosto) e as tatuagens achadas nas fotos
## de corpo inteiro. A foto fica só na memória desta tela.
var _best_face: Image
var _best_measure := {}
var _inks: Array = []
## 3.29: o corpo escaneado de cada foto de corpo inteiro ({atlas, bits, n}); fica o de mais peças.
var _body_scans: Array = []
var _info_job: Job
var _info_text := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Fotos online")
	show_nav = false
	intro_enabled = false
	fit_content = false
	scroll().follow_focus = true
	if MirrorWorld.is_mirror(world()):
		return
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
	_source = RealPhotos.official_source(key)
	if _source.is_empty():
		_source = "ufc"


func on_hide() -> void:
	_stop(false)
	_stop_model(false)
	_stop_info(false)


func refresh() -> void:
	var c := reset()
	if MirrorWorld.is_mirror(world()):
		c.add_child(UIKit.label("Os retratos do mundo fictício são gerados no aparelho. Edite o visual na ficha do atleta.", "Small", true))
		return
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
	# 3.45: Google Imagens com um toque. Lá, "Copiar endereço da imagem" e, ao voltar, a foto
	# copiada abre aqui sozinha (ou pelo "Colar link").
	var web_row := UIKit.hbox(UITokens.S1)
	var g := UIKit.button(I18n.t("Buscar no Google"), "GhostButton", _google, "globe")
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	web_row.add_child(g)
	var paste := UIKit.button(I18n.t("Colar link da foto"), "GhostButton", _paste.bind(false), "down")
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	web_row.add_child(paste)
	c.add_child(web_row)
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
	_job.web = true
	add_child(_job)
	_error = ""
	_loading = text
	_paint()
	return _job


var _clip_before := ""
var _watch_clip := false


func _google() -> void:
	if _field != null and _field.text != _name:
		_set_target(_field.text)
	var who := _name.strip_edges()
	if who == "":
		UIManager.toast(I18n.t("Digite o nome do atleta."), UIColors.RED)
		return
	_clip_before = DisplayServer.clipboard_get()
	_watch_clip = true
	OS.shell_open("https://www.google.com/search?tbm=isch&q=" + (who + " mma").uri_encode())
	UIManager.toast(I18n.t("Segure a foto, toque em Copiar endereço da imagem e volte ao jogo."))


func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _watch_clip and is_inside_tree():
		_paste.call_deferred(true)


func _paste(auto := false) -> void:
	var text := DisplayServer.clipboard_get()
	if auto and text == _clip_before:
		return
	var url := Catalog.clip_url(text)
	if url == "":
		if not auto:
			UIManager.toast(I18n.t("Copie o endereço da imagem primeiro (segure a foto no navegador)."), UIColors.RED)
		return
	_watch_clip = false
	_stop(false)
	_error = ""
	_choice = 0
	_textures.clear()
	var page := url if url.begins_with("https://") else ""
	_items = [{"url": url, "source": "web", "kind": "portrait", "page": page, "credit": page.get_slice("/", 2) if page != "" else I18n.t("Imagem copiada"), "caption": ""}]
	if url.begins_with("data:image/"):
		var img := RealPhotos.image_from_buffer(Marshalls.base64_to_raw(url.get_slice(";base64,", 1)))
		if img == null or mini(img.get_width(), img.get_height()) < 64:
			_items.clear()
			_error = I18n.t("Imagem pequena demais. Abra a foto no Google e copie o endereço dela.")
			_paint()
			return
		_textures[0] = ImageTexture.create_from_image(img)
		_paint()
		return
	_select(0)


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
	if String(item.page) != "":
		info.add_child(UIKit.button(I18n.t("Abrir fonte"), "GhostButton", _open_source.bind(item.page), "globe"))
	if texture != null and _fighter != null and _applicable():
		# 3.16: a tatuagem que aparece nesta foto vai para o boneco (editor de tatuagem por foto).
		info.add_child(UIKit.button(I18n.t("Tatuagem desta foto"), "GhostButton", _ink_from.bind(texture), "palette"))
	if texture != null and _applicable():
		footer().add_child(UIKit.button(I18n.t("Usar como retrato"), "PrimaryButton", _preview.bind(texture, item)))


func _applicable() -> bool:
	var key := RealPhotos.slug(_name, "")
	if _fighter != null:
		return RealPhotos.eligible(_fighter, world()) and RealPhotos.slug(_fighter.first, _fighter.last) == key
	return _wanted.has(key)


func _open_source(url: String) -> void:
	if Catalog.allowed(url, false) or (url.begins_with("https://commons.wikimedia.org/wiki/File:") and Catalog._safe(url)) or Catalog.allowed_web(url):
		OS.shell_open(url)


func _preview(texture: ImageTexture, item: Dictionary) -> void:
	if not _applicable():
		return
	var image := texture.get_image() if texture != null else null
	if image == null or image.is_empty():
		UIManager.toast(I18n.t("Foto indisponível. Tente outra imagem."), UIColors.RED)
		return
	var first := _fighter.first if _fighter != null else String(_wanted[RealPhotos.slug(_name, "")][0])
	var last := _fighter.last if _fighter != null else String(_wanted[RealPhotos.slug(_name, "")][1])
	var box := UIKit.vbox(UITokens.S2)
	box.custom_minimum_size.x = minf(480.0, content_width() * 0.83)
	box.add_child(UIKit.fit_font(UIKit.label(_name, "Section"), UITokens.F_META))
	var frame := PhotoCrop.Frame.new(image)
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
	slider.value = minf(image.get_width(), image.get_height()) / frame.side
	slider.accessibility_name = I18n.t("Zoom do retrato")
	slider.value_changed.connect(frame.zoom_to)
	controls.add_child(slider)
	controls.add_child(UIKit.label(I18n.t("Arraste para enquadrar o rosto."), "Small", true))
	var replace := FileAccess.file_exists(RealPhotos.path_for(first, last))
	controls.add_child(UIKit.button(I18n.t("Substituir retrato") if replace else I18n.t("Salvar retrato"), "PrimaryButton", func():
		var err := RealPhotos.save_for(first, last, image, frame.frame(), item)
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
	if _fighter != null and _applicable() and PhotoModel.ready():
		var key := RealPhotos.slug(_fighter.first, _fighter.last)
		var stored := PhotoModel.stored(key)
		if is_instance_valid(_model_job):
			_batch.add_child(UIKit.menu_row("close", I18n.t("Parar modelagem"), _model_text, _stop_model))
		else:
			var sub := I18n.t("Escaneado com %d fotos") % int(stored.fotos) if stored.has("fotos") else I18n.t("Rosto, cabelo, barba, corpo e tatuagens")
			_batch.add_child(UIKit.menu_row("palette", I18n.t("Escanear atleta pelas fotos"), sub, _model_from_photos))
			if not stored.is_empty():
				_batch.add_child(UIKit.menu_row("close", I18n.t("Desfazer escaneamento"), "", _undo_model))
	if _fighter != null and _applicable():
		if is_instance_valid(_info_job):
			_batch.add_child(UIKit.menu_row("close", I18n.t("Parar busca de dados"), _info_text, _stop_info))
		else:
			_batch.add_child(UIKit.menu_row("search", I18n.t("Buscar dados do lutador"), I18n.t("Apelido, altura, envergadura, idade e base"), _find_info))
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
			PhotoProgress.open(RealPhotoFetcher.start(get_tree()))
		_show_batch())


func _update_batch(_done: int, _total: int, _ok: int) -> void:
	_show_batch()


func _finish_batch(ok: int, total: int, missing: Array) -> void:
	_last_result = I18n.t("%d de %d salvas") % [ok, total]
	if not missing.is_empty():
		_last_result += I18n.t(" · %d sem foto") % missing.size()
	_show_batch()


# --- Modelar pelas fotos (3.16) ---------------------------------------------------------------

func _stop_model(show := true) -> void:
	var old := _model_job
	_model_job = null
	if is_instance_valid(old):
		old.cancel()
		old.queue_free()
	if show and is_inside_tree():
		_show_batch()


## Busca em todas as fontes, baixa as fotos de rosto e corpo e mede cada uma no aparelho.
func _model_from_photos() -> void:
	if _fighter == null or is_instance_valid(_model_job):
		return
	var client := Job.new()
	add_child(client)
	_model_job = client
	_measures.clear()
	_bodies.clear()
	_inks.clear()
	_body_scans.clear()
	_best_face = null
	_best_measure = {}
	var first := _fighter.first
	var last := _fighter.last
	var hint := _hint
	# O retrato já salvo no aparelho também conta.
	var local := RealPhotos.path_of(_fighter)
	if FileAccess.file_exists(local):
		var saved := Image.load_from_file(local)
		await _measure_photo(saved, {"source": "local", "kind": "portrait", "credit": I18n.t("Retrato salvo")})
	var items := []
	for source: String in Catalog.ALL_SOURCES:
		if client != _model_job:
			return
		# A busca da web pode trazer outra pessoa: não entra na medida do rosto.
		if source == "web":
			continue
		_model_text = I18n.t("Procurando em %s…") % _source_name(source)
		_show_batch()
		client.offline = false
		var rows: Array = await client.search(source, first, last, hint if source == "ufc" else "")
		if client != _model_job:
			return
		for row: Dictionary in rows:
			if row.kind in ["portrait", "body", "archive"] and items.size() < 20:
				items.append(row)
	for i in items.size():
		if client != _model_job:
			return
		_model_text = I18n.t("Medindo foto %d de %d") % [i + 1, items.size()]
		_show_batch()
		client.offline = false
		var img := await client.photo(items[i].url)
		if client != _model_job:
			return
		await _measure_photo(img, items[i])
	if client != _model_job:
		return
	_model_job = null
	client.queue_free()
	_model_text = ""
	_show_batch()
	await _offer_model()


func _measure_photo(img: Image, item: Dictionary) -> void:
	if img == null or not PhotoModel.ready():
		return
	# A medida leva um instante: fora da linha da tela, para a interface não travar.
	var m := {}
	var bodies := []
	var full := String(item.get("kind", "")) == "body"
	var inks := []
	var scans := []
	var seed_value := _fighter.face_seed
	var age := world().age_of(_fighter) if world() != null else 28
	var female := _fighter.is_female()
	var task := WorkerThreadPool.add_task(func():
		m.merge(PhotoModel.measure(img))
		if not m.is_empty() and not full:
			m["degraus"] = FaceScan.blockiness(img, m.rect)
		# Corpo inteiro recortado (UFC, PFL, ESPN): as guias de corpo do editor medem o porte
		# e, desde a 3.27, as tatuagens saem sozinhas da mesma foto (InkScan).
		if full:
			var study := Study.new(img, true)
			if study.assess().valid:
				bodies.append(study)
			var ink := InkScan.ink_from(img, seed_value, age, female)
			if not ink.is_empty():
				inks.append(ink)
			# 3.29: a pele do corpo (tronco, braços e pernas que a pose deixa ver).
			var body := BodyScan.build(img)
			if body.get("atlas") != null:
				body["n"] = BodyScan.count_parts(int(body.bits))
				scans.append(body))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if not is_inside_tree():
		return
	_bodies.append_array(bodies)
	_inks.append_array(inks)
	_body_scans.append_array(scans)
	if m.is_empty():
		return
	m["item"] = item
	if not full and FaceScan.photo_score(m) > 0.0 and (_best_face == null or FaceScan.photo_score(m) > FaceScan.photo_score(_best_measure)):
		_best_face = img
		_best_measure = m
	# Miniatura recortada no rosto, para mostrar quais fotos entraram.
	var r: Rect2 = m.rect
	var side := r.size.x * 1.7
	var crop := Rect2i(Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if crop.has_area():
		var thumb := img.get_region(crop)
		thumb.resize(120, 120, Image.INTERPOLATE_BILINEAR)
		m["thumb"] = ImageTexture.create_from_image(thumb)
	_measures.append(m)


static func _source_name(source: String) -> String:
	for g: Array in Catalog.GROUPS:
		if g[0] == source:
			return g[1]
	return source


func _offer_model() -> void:
	if _fighter == null or not is_inside_tree():
		return
	var result := PhotoModel.model_for(_fighter, _measures, world(), _best_measure)
	if result.is_empty():
		UIManager.toast(I18n.t("Nenhuma foto com o rosto de frente. Tente de novo mais tarde ou use o editor de referência."), UIColors.RED)
		return
	var model: Dictionary = result.model
	if not _bodies.is_empty():
		var physique: Dictionary = Study.combine(_bodies, _fighter, 0.75, world()).changes
		for k: String in physique:
			if k.begins_with("an_"):
				model[k] = physique[k]
	model = PhotoModel.for_fighter(_fighter, model)
	var age := world().age_of(_fighter)
	var key := RealPhotos.slug(_fighter.first, _fighter.last)
	# 3.27: tatuagens da foto de corpo inteiro (a que achou mais peças), só onde ainda não há.
	var new_ink := 0
	if not _inks.is_empty():
		var most: Dictionary = _inks[0]
		for ink: Dictionary in _inks:
			if ink.size() > most.size():
				most = ink
		var had := InkStudio.clean(PhotoModel.base_look(_fighter, world()).get("ink", {}))
		var merged := InkScan.merged(had, most)
		new_ink = merged.size() - had.size()
		if new_ink > 0:
			model["ink"] = merged
	# 3.27: o rosto escaneado. A pele da melhor foto vai para o rosto do jogo e o formato segue
	# os pontos dela. Primeiro uma prévia; só fica de vez ao aplicar.
	var skin: Image = null
	var scanned_hair: Image = null
	# 3.29: o corpo da foto de corpo inteiro que mostrou mais peças (tronco pesa mais).
	var scanned_body: Image = null
	var body_bits := 0
	for b: Dictionary in _body_scans:
		if scanned_body == null or int(b.n) > BodyScan.count_parts(body_bits):
			scanned_body = b.atlas
			body_bits = int(b.bits)
	if scanned_body != null:
		model["scanb"] = "%s:%d" % [FaceScan.store(key + "~previa~corpo", scanned_body), body_bits]
	if _best_face != null and not _best_measure.is_empty():
		_model_text = I18n.t("Escaneando o rosto…")
		var shaped := PhotoModel.look_with(_fighter, world(), model)
		var beard := 0.0
		if result.combined.has("camadas") and (result.combined.camadas as Dictionary).has("barba") and not _fighter.is_female():
			beard = clampf(PhotoLayers._beard_amount(result.combined.camadas.barba).x * 1.6, 0.0, 1.0)
		var got: Dictionary = await FaceScan.scan(self, _fighter.face_seed, _fighter.eth, age, shaped, _best_face, _best_measure.points, beard)
		if not is_inside_tree() or _fighter == null:
			return
		if not got.is_empty():
			skin = got.pele
			if not (got.geo as Dictionary).is_empty():
				model["geo"] = got.geo
			model["scan"] = FaceScan.store(key + "~previa", skin)
			# 3.28: o cabelo da mesma foto, recortado fio a fio, no lugar do corte desenhado.
			if got.has("cabelo"):
				scanned_hair = got.cabelo
				model["scanh"] = FaceScan.store(key + "~previa~cabelo", scanned_hair)
	var box := UIKit.vbox(UITokens.S2)
	box.custom_minimum_size.x = minf(560.0, content_width() * 0.9)
	box.add_child(UIKit.fit_font(UIKit.label(_fighter.display_name(), "Section"), UITokens.F_META))
	var faces := UIKit.hbox(UITokens.S2)
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	for pair: Array in [[I18n.t("Antes"), PhotoModel.base_look(_fighter, world())], [I18n.t("Escaneado"), PhotoModel.look_with(_fighter, world(), model)]]:
		var col := UIKit.vbox(UITokens.S1)
		var view := PortraitView.new()
		view.stage = false
		view.custom_minimum_size = Vector2(200, 200)
		view.set_face(_fighter.face_seed, _fighter.eth, age, pair[1])
		col.add_child(view)
		var caption := UIKit.label(pair[0], "Caps")
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(caption)
		faces.add_child(col)
	box.add_child(faces)
	if scanned_body != null:
		# 3.29: o corpo antes e depois, embaixo dos rostos.
		var bodies := UIKit.hbox(UITokens.S2)
		bodies.alignment = BoxContainer.ALIGNMENT_CENTER
		for look: Dictionary in [PhotoModel.base_look(_fighter, world()), PhotoModel.look_with(_fighter, world(), model)]:
			var body := BodyView.new()
			body.set_fighter(world(), _fighter)
			body.look = look
			body.ref_cm = _fighter.height_cm + 4
			body.custom_minimum_size = Vector2(200, 240)
			body.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bodies.add_child(body)
		box.add_child(bodies)
	var used := UIKit.hbox(UITokens.S1)
	var shown := _measures.duplicate()
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.quality) > float(b.quality))
	for m: Dictionary in shown.slice(0, 6):
		if not m.has("thumb"):
			continue
		var t := TextureRect.new()
		t.texture = m.thumb
		t.custom_minimum_size = Vector2(64, 64)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.modulate.a = 1.0 if float(m.quality) >= PhotoModel.MIN_QUALITY else 0.35
		t.tooltip_text = "%s · %d%%" % [_source_name(String(m.item.get("source", ""))), roundi(float(m.quality) * 100.0)]
		used.add_child(t)
	var rail := ScrollContainer.new()
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.custom_minimum_size.y = 72
	rail.add_child(used)
	box.add_child(rail)
	var parts := [I18n.t("%d fotos") % int(result.combined.count)]
	if skin != null:
		parts.append(I18n.t("rosto escaneado"))
	if scanned_hair != null:
		parts.append(I18n.t("cabelo da foto"))
	if scanned_body != null:
		parts.append(I18n.t("corpo da foto"))
	if model.has("hs") or model.has("bd"):
		parts.append(I18n.t("cabelo e barba"))
	if new_ink > 0:
		parts.append(I18n.t("%d tatuagens") % new_ink)
	box.add_child(UIKit.label("  ·  ".join(parts), "Meta", true))
	box.add_child(UIKit.button(I18n.t("Aplicar no retrato e no boneco"), "PrimaryButton", func():
		var kept := PhotoModel.stored(key)
		if kept.has("ink") and not model.has("ink"):
			model["ink"] = kept.ink
		if skin != null:
			model["scan"] = FaceScan.store(key, skin)
		else:
			model.erase("scan")
			FaceScan.erase(key)
		if scanned_hair != null:
			model["scanh"] = FaceScan.store(key + "~cabelo", scanned_hair)
			# O escaneamento novo vale sobre o penteado escolhido antes no editor.
			if _fighter != null and RealPhotos.slug(_fighter.first, _fighter.last) == key:
				RealPhotos.forget_hair_choice(_fighter)
		else:
			model.erase("scanh")
			FaceScan.erase(key + "~cabelo")
		if scanned_body != null:
			model["scanb"] = "%s:%d" % [FaceScan.store(key + "~corpo", scanned_body), body_bits]
		else:
			model.erase("scanb")
			FaceScan.erase(key + "~corpo")
		_erase_previews(key)
		PhotoModel.store(key, model)
		UIManager.close_modal()
		UIManager.toast(I18n.t("Atleta escaneado pelas fotos."), UIColors.GREEN)
		_show_batch()))
	box.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", func():
		_erase_previews(key)
		UIManager.close_modal()))
	UIManager.show_modal(box)


static func _erase_previews(key: String) -> void:
	for suffix: String in ["~previa", "~previa~cabelo", "~previa~corpo"]:
		FaceScan.erase(key + suffix)


static func _changed_axes(model: Dictionary) -> int:
	var n := 0
	for k: String in model:
		if k.begins_with("an_") or k in ["sk", "hc", "bd", "ey"]:
			n += 1
	return n


func _undo_model() -> void:
	if _fighter == null:
		return
	var key := RealPhotos.slug(_fighter.first, _fighter.last)
	PhotoModel.store(key, {})
	FaceScan.erase(key)
	FaceScan.erase(key + "~cabelo")
	FaceScan.erase(key + "~corpo")
	UIManager.toast(I18n.t("Escaneamento removido."))
	_show_batch()


func _ink_from(texture: ImageTexture) -> void:
	if _fighter == null:
		return
	var key := RealPhotos.slug(_fighter.first, _fighter.last)
	var current: Dictionary = RealPhotos.model_look(_fighter, world()).get("ink", {})
	UIManager.push("ink_reference", {"actor": _fighter, "image": texture.get_image(), "base_ink": current,
		"accept": func(ink: Dictionary, _zone: String, _side: float):
			var entry := PhotoModel.stored(key).duplicate()
			entry["ink"] = ink
			PhotoModel.store(key, entry)
			UIManager.toast(I18n.t("Tatuagem aplicada no boneco."), UIColors.GREEN)})


# --- Dados do lutador na internet (3.27) ------------------------------------------------------

func _stop_info(show := true) -> void:
	var old := _info_job
	_info_job = null
	if is_instance_valid(old):
		old.cancel()
		old.queue_free()
	if show and is_inside_tree():
		_show_batch()


## Busca a ficha do atleta (ESPN) e mostra o que muda na ficha do jogo antes de aplicar.
func _find_info() -> void:
	if _fighter == null or is_instance_valid(_info_job):
		return
	var client := Job.new()
	add_child(client)
	_info_job = client
	_info_text = I18n.t("Procurando na ESPN…")
	_show_batch()
	var data: Dictionary = await client.info(_fighter.first, _fighter.last)
	if client != _info_job:
		return
	_info_job = null
	client.queue_free()
	if not is_inside_tree():
		return
	_show_batch()
	if data.is_empty():
		UIManager.toast(I18n.t("Nenhuma ficha achada na internet para este atleta."), UIColors.RED)
		return
	_offer_info(data)


func _offer_info(data: Dictionary) -> void:
	var f := _fighter
	var w := world()
	var changes := FighterInfo.changes(f, data, w)
	var box := UIKit.vbox(UITokens.S2)
	box.custom_minimum_size.x = minf(560.0, content_width() * 0.9)
	box.add_child(UIKit.fit_font(UIKit.label(f.display_name(), "Section"), UITokens.F_META))
	for row: Array in FighterInfo.rows(f, data, w):
		var line := UIKit.hbox(UITokens.S2)
		var label := UIKit.label(row[0], "Caps")
		label.custom_minimum_size.x = 130
		line.add_child(label)
		var value := UIKit.label(row[1], "Body" if not row[2] else "Section")
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(value)
		box.add_child(line)
	if changes.is_empty():
		box.add_child(UIKit.label(I18n.t("A ficha do jogo já está igual."), "Meta", true))
		box.add_child(UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal))
	else:
		box.add_child(UIKit.button(I18n.t("Aplicar na ficha"), "PrimaryButton", func():
			FighterInfo.apply(f, changes)
			UIManager.close_modal()
			UIManager.toast(I18n.t("Ficha atualizada pela internet."), UIColors.GREEN)
			_show_batch()))
		box.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
	if String(data.get("pagina", "")) != "":
		box.add_child(UIKit.button(I18n.t("Abrir a ficha na ESPN"), "GhostButton", func(): OS.shell_open(String(data.pagina))))
	UIManager.show_modal(box)
