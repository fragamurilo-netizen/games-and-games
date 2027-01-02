extends Control
## Retratos de estúdio: rosto, meio corpo e cinturão. O corpo é uma pessoa do
## BodyBank vista inteira e a cabeça é a mesma textura de Portraits que aparece
## na ficha. Os dois usam a mesma régua (alturas de cabeça a partir do queixo),
## então a emenda no pescoço cai sempre no mesmo lugar.
## Nenhuma escrita no lutador, nos títulos ou na sequência aleatória do mundo.

enum { FACE, HALF, BELT }
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Bank := preload("res://scripts/generation/face_bank.gd")
const Bodies := preload("res://scripts/generation/body_bank.gd")
const HeadShader := preload("res://assets/portrait/studio/cabeca_estudio.gdshader")
const BeltShader := preload("res://assets/portrait/studio/cinturao.gdshader")
## Região das tatuagens no corpo inteiro, em alturas de cabeça.
const INK_AREA := Rect2(-1.25, -0.16, 2.5, 2.49)
## Preparos prontos guardados: abrir de novo o mesmo atleta não refaz nada.
const KEEP := 3

## O que a thread de apoio prepara para um atleta.
class Session:
	var key := 0
	var task := -1
	var params: Dictionary = {}
	var images: Dictionary = {}
	var ink: Image
	var textures: Dictionary = {}
	var ink_tex: Texture2D

static var _ready_sessions: Array[Session] = []

var pose := FACE
var key := 0
var texture: Texture2D
## Quadro grande (ensaio aberto ou PNG): pede a cabeça em mais resolução.
var sharp := false
var _spec: Dictionary
var _values: Dictionary
var _waiting := false
var _session: Session
var _kit: Dictionary = {}
var _relaxed := false
var _torso: ColorRect
var _prize: ColorRect
var _belt_photo: Texture2D
var _face: TextureRect
## Cabeça desenhada (2D, ou visual personalizado no Realista) vai sobre o
## corpo desenhado do jogo, nunca sobre o corpo fotográfico.
var _body: BodyView
var _world: GameWorld
var _fighter: Fighter
## Até onde o quadro mostra o corpo desenhado, em fração da altura da
## figura: rosto e peito, até o calção, e até a coxa com o cinturão.
const DRAWN_CROP := [0.29, 0.53, 0.6]


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## A foto pessoal permanece intocada na ficha. O ensaio seleciona
## o avatar do jogo e respeita a silhueta de atletas reais sem foto.
static func generated_spec(w: GameWorld, f: Fighter) -> Dictionary:
	return Portraits.spec_of(w, f, AppSettings.portrait_style)


## Medidas do retrato e do corpo. Só leitura, serve à thread e aos testes.
static func parameters(spec: Dictionary) -> Dictionary:
	var params := Studio.recipe(spec)
	var mesh := Studio.mesh_of(params)
	Bank.anchor_head(params, mesh)
	return params


static func _prepare(s: Session, spec: Dictionary, px: int) -> void:
	s.params = parameters(spec)
	if s.params.body.is_empty():
		return
	s.images = Bodies.pages(s.params.body, px)
	s.ink = Bodies.raster(s.params.ink, s.params.body, INK_AREA, 1024 if px > 256 else 512)


func setup(w: GameWorld, f: Fighter, mode: int = FACE, preview := false, relaxed := false) -> Control:
	_release()
	_clear_layers()
	_leave()
	_relaxed = relaxed
	_spec = generated_spec(w, f)
	if _spec.get("photo_only", false):
		if _body != null:
			_body.queue_free()
			_body = null
		_values = {}
		texture = Portraits.SILHOUETTE
		queue_redraw()
		return self
	if preview:
		_spec.temp = true
	_values = {"drawn": not _spec.get("procedural", false), "fem": int(f.is_female())}
	_world = w
	_fighter = f
	_belt_photo = null
	if _values.drawn:
		_setup_drawn(w, f)
		set_pose(mode)
		return self
	if _body != null:
		_body.queue_free()
		_body = null
	_kit = Wardrobe.fight_kit(w, f)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	set_pose(mode)
	_begin()
	if is_inside_tree():
		_retry()
	return self


## Corpo, roupa e tatuagens saem prontos de uma thread.
func _begin() -> void:
	var id := hash([_spec.get("seed", 0), _spec.get("eth", 0), _spec.get("age", 0), _spec.look, _spec.get("gear"), _spec.get("trim"), _spec.get("roster", false), _relaxed])
	for s in _ready_sessions:
		if s.key == id:
			_session = s
			_compose()
			return
	_session = Session.new()
	_session.key = id
	_session.task = WorkerThreadPool.add_task(_prepare.bind(_session, _spec.duplicate(true), 256 if _relaxed else 512), false, "ensaio de estúdio")
	set_process(true)


func _process(_delta: float) -> void:
	if _session == null or _session.task < 0:
		set_process(false)
		return
	if not WorkerThreadPool.is_task_completed(_session.task):
		return
	_collect()
	_compose()


## Recolhe a tarefa e sobe as imagens. Só na thread principal.
func _collect() -> void:
	if _session == null or _session.task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_session.task)
	_session.task = -1
	for name_id: String in _session.images:
		if _session.images[name_id] != null:
			_session.textures[name_id] = ImageTexture.create_from_image(_session.images[name_id])
	if _session.ink != null:
		_session.ink_tex = ImageTexture.create_from_image(_session.ink)
	_session.images = {}
	_session.ink = null
	_ready_sessions.append(_session)
	while _ready_sessions.size() > KEEP:
		_ready_sessions.pop_front()


## Pronto para fotografar: corpo e cabeça no lugar.
func complete() -> bool:
	if _values.is_empty() or _body != null:
		return true
	return texture != null and _session != null and _session.task < 0 and (pose != BELT or _belt_photo != null or not BeltStudio.available())


## A tarefa é curta e escreve numa sessão nossa: recolher antes de largar.
func _leave() -> void:
	if _session != null and _session.task >= 0:
		WorkerThreadPool.wait_for_task_completion(_session.task)
		_session.task = -1
	_session = null


func _clear_layers() -> void:
	for layer: Control in [_torso, _prize, _face]:
		if layer != null:
			layer.queue_free()
	_torso = null
	_prize = null
	_face = null


func _setup_drawn(w: GameWorld, f: Fighter) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	if _body == null:
		_body = BodyView.new()
		_body.name = "DrawnBody"
		_body.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_body)
	_body.live = false
	if w != null:
		_body.set_fighter(w, f)
	else:
		# Prévias sem carreira (testes e folhas): o mesmo visual do atleta.
		_body.face_seed = int(f.look.get("semente", f.face_seed))
		_body.eth = int(f.look.get("base_visual", f.eth))
		_body.age = int(_spec.get("age", 28))
		_body.look = f.look
		_body.height_cm = f.height_cm
		_body.reach_cm = f.reach_cm
	_body.ref_cm = f.height_cm
	_layout_drawn()


## O corpo desenhado inteiro fica atrás do quadro, com o topo do cabelo
## logo abaixo da borda; o quadro recorta no peito, no calção ou na coxa.
func _layout_drawn() -> void:
	if _body == null or size.x < 4.0 or size.y < 4.0:
		return
	var margin := size.y * (0.085 if pose == FACE else 0.04)
	var frac: float = DRAWN_CROP[pose]
	var tall := (size.y - margin) / (frac * 0.97)
	_body.size = Vector2(size.x, tall)
	_body.position = Vector2(0.0, margin - tall * 0.015)
	_body.queue_redraw()


func set_pose(value: int) -> void:
	pose = clampi(value, FACE, BELT)
	if _values.is_empty():
		return
	if _body != null:
		_body.belt = pose == BELT
		_layout_drawn()
		queue_redraw()
		return
	_compose()


## Quadro mostrado, em alturas de cabeça a partir do queixo do atleta.
func view_rect() -> Rect2:
	var params := _session.params
	var square := Bodies.portrait_area(params.chin)
	var b: Dictionary = Bodies.bodies[params.body.id]
	var k := float(params.body.scale)
	var tall := k * float(params.body.tall)
	var rise := float(params.body.get("rise", 0.0)) * float(params.body.tall)
	var un := float(b.un)
	var waist := (float(b.cos) - float(b.queixo[1])) / un * tall - rise
	var end := (float(b.tam[1]) - 3.0 - float(b.queixo[1])) / un * tall - rise
	var left := (float(b.largura[0]) - float(b.queixo[0])) / un * k
	var right := (float(b.largura[1]) - float(b.queixo[0])) / un * k
	if params.body.mirror:
		var swap := left
		left = -right
		right = -swap
	var frame := square
	if pose == FACE:
		# A mesma proporção de crânio e busto da foto quadrada da ficha.
		frame = square
	else:
		var top := square.position.y - 0.03
		var low := waist + (0.24 if pose == HALF else 0.86)
		var spread := maxf(2.05, (right - left) * (0.86 if _relaxed else 1.03))
		frame = Rect2((left + right) * 0.5 * 0.8 - spread * 0.5, top, spread, minf(low, end) - top)
	# Uma escala isotrópica: janelas largas, altas ou de cartaz nunca
	# alteram a proporção do rosto, só mostram mais do corpo ou do fundo.
	var unit := minf(size.x / frame.size.x, size.y / frame.size.y)
	var view := Rect2(frame.position, size / unit)
	view.position.x = frame.get_center().x - view.size.x * 0.5
	if view.end.y > end:
		# O corpo não pode acabar no ar: ele encosta na borda de baixo.
		view.position.y = end - view.size.y
	return view


func _layer(order: int) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(r)
	move_child(r, order)
	return r


func _compose() -> void:
	if _session == null or _session.task >= 0 or _session.params.is_empty() or _session.params.body.is_empty() or size.x < 4.0 or size.y < 4.0:
		return
	if texture == Portraits.SILHOUETTE or (texture != null and texture.has_meta(&"photograph")):
		return
	var params := _session.params
	var view := view_rect()
	var unit := size.x / view.size.x
	var b: Dictionary = Bodies.bodies[params.body.id]
	if _torso == null:
		_torso = _layer(0)
	_torso.size = size
	var m := Bodies.material(params.body, view, params.neck, params, _session.textures, _session.ink_tex, INK_AREA)
	if not _kit.is_empty():
		var art := preload("res://scripts/ui/fight2d/kit_print.gd").get_pattern(_kit.pattern, _kit.width)
		m.set_shader_parameter(&"has_print", art != null)
		m.set_shader_parameter(&"print_map", art)
		m.set_shader_parameter(&"thread", _rgb(_kit.thread))
	_torso.material = m
	# O corpo só aparece com a cabeça: nada de vulto sem rosto na tela.
	_torso.visible = texture != null
	if pose == BELT:
		if _prize == null:
			_prize = _layer(1)
		_place_belt(b, view, unit)
	if _prize != null:
		_prize.visible = pose == BELT and texture != null and _belt_photo != null
	if texture == null:
		return
	if _face == null:
		_face = TextureRect.new()
		_face.mouse_filter = MOUSE_FILTER_IGNORE
		_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_face.texture_filter = TEXTURE_FILTER_LINEAR
		var fade := ShaderMaterial.new()
		fade.shader = HeadShader
		_face.material = fade
		add_child(_face)
	var area := Bodies.portrait_area(params.chin)
	_face.texture = texture
	_face.position = (area.position - view.position) * unit
	_face.size = area.size * unit
	(_face.material as ShaderMaterial).set_shader_parameter(&"chin", (-area.position.y) / area.size.y)
	(_face.material as ShaderMaterial).set_shader_parameter(&"neck", minf(params.neck, 0.98 * params.jaw.x) / area.size.x if params.has("pessoa") else 0.0)


## O cinturão abraça a cintura: a chapa fica de frente e as pontas somem atrás
## do tronco, com o braço por cima quando ele passa na frente.
func _place_belt(b: Dictionary, view: Rect2, unit: float) -> void:
	var body: Dictionary = _session.params.body
	var k := float(body.scale)
	var tall := k * float(body.tall)
	var un := float(b.un)
	var side := -1.0 if body.mirror else 1.0
	var left := (float(b.cintura[0]) - float(b.queixo[0])) / un
	var right := (float(b.cintura[1]) - float(b.queixo[0])) / un
	var center := (left + right) * 0.5 * side * k
	var half := (right - left) * 0.5 * k * float(body.waist)
	var waist := (float(b.cos) - float(b.queixo[1])) / un * tall - float(body.get("rise", 0.0)) * float(body.tall)
	if _belt_photo == null:
		var held := BeltDesigns.held(_world, _fighter)
		_belt_photo = BeltStudio.photo(held.get("look", OrgLook.top(_world)), {"shot": "cintura_meio", "px": 1100, "kind": held.get("kind", ""), "info": held.get("info", {})})
	_prize.visible = _belt_photo != null
	if _belt_photo == null:
		if BeltStudio.available():
			BeltStudio.wait(self, _compose)
		return
	# A placa e o couro passam um dedo além da cintura.
	var wide := half * 2.1 / BeltStudio.WAIST_SPAN
	var high := wide * float(_belt_photo.get_height()) / float(_belt_photo.get_width())
	_prize.size = Vector2(wide, high) * unit
	_prize.position = (Vector2(center - wide * 0.5, waist - high * 0.52) - view.position) * unit
	var m := ShaderMaterial.new()
	m.shader = BeltShader
	m.set_shader_parameter(&"belt", _belt_photo)
	_prize.material = m


func _enter_tree() -> void:
	add_to_group(&"ensaio")
	_retry()
	if _body != null:
		_layout_drawn.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if _body != null:
			_layout_drawn()
		else:
			_compose()
	elif what == NOTIFICATION_PREDELETE:
		_leave()


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if _waiting:
		Portraits.release(key, self)
	_waiting = false
	texture = null


func _retry() -> void:
	if _spec.is_empty() or not is_inside_tree() or _body != null:
		return
	key = Portraits.want(_spec, 440 if sharp else 220, self)
	texture = Portraits.texture(key)
	_waiting = texture == null
	_compose()
	queue_redraw()


func _on_texture(tex: Texture2D) -> void:
	texture = tex
	_waiting = false
	_compose()
	queue_redraw()


func _draw() -> void:
	if _body == null and texture == Portraits.SILHOUETTE and size.x >= 4.0 and size.y >= 4.0:
		var square := Vector2.ONE * minf(size.x, size.y)
		draw_texture_rect(texture, Rect2((size - square) * 0.5, square), false)


## Atalho na prévia do editor. O botão recebe callback para
## resolver o rascunho no instante do toque, inclusive durante a comparação.
static func mount(host: Control, cb: Callable, margin := 8) -> void:
	var b := UIKit.button(I18n.t("3 poses"), "GhostButton", cb, "swap")
	b.name = "StudioPoses"
	b.accessibility_name = I18n.t("Abrir os três retratos de estúdio")
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override(&"font_size", 18)
	b.add_theme_constant_override(&"icon_max_width", 19)
	b.expand_icon = true
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(130, 52)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("111319cc") if state == "normal" else Color("9e1829")
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color.WHITE)
		b.add_theme_color_override("icon_normal_color" if state == "normal" else "icon_" + state + "_color", Color.WHITE)
	host.add_child(b)
	b.z_index = 1
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# O tema final só é herdado ao entrar na árvore. Usar margens explícitas
	# evita medir o ícone na escala de outro monitor e cortar o alvo de toque.
	b.offset_right = -margin
	b.offset_bottom = -margin
	b.offset_left = -margin - b.custom_minimum_size.x
	b.offset_top = -margin - b.custom_minimum_size.y


static func _background(host: Control) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture_filter = TEXTURE_FILTER_LINEAR
	image.mouse_filter = MOUSE_FILTER_IGNORE
	host.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return image


static func _light(bg: TextureRect, index: int) -> void:
	var kind := "dourado" if index == BELT else "vermelho"
	bg.texture = load("res://assets/ui/profile/ficha-%s.jpg" % kind)
	bg.modulate = Color("796f80") if index == FACE else Color("bdb9bd")


## O PNG é feito em um quadro fora da tela, com o mesmo material da foto
## selecionada. Não captura a interface, barras, notificações ou dados da carreira.
func capture() -> Image:
	if _body != null:
		return await _capture_drawn()
	if not complete() or texture == null or texture == Portraits.SILHOUETTE or texture.has_meta(&"photograph") or not is_inside_tree():
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	_light(_background(vp_as_stage(vp)), pose)
	var picture = new()
	picture.size = vp.size
	picture._values = _values
	picture._spec = _spec
	picture._kit = _kit
	picture._session = _session
	picture._belt_photo = _belt_photo
	picture.clip_contents = true
	picture.pose = pose
	picture.texture = texture
	vp.add_child(picture)
	picture.texture = texture
	picture._compose()
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


static func vp_as_stage(vp: SubViewport) -> Control:
	var canvas := Control.new()
	canvas.size = vp.size
	vp.add_child(canvas)
	return canvas


static func write_png(path: String, img: Image) -> bool:
	if img == null or img.is_empty() or path.is_empty():
		return false
	# O seletor nativo do Android pode devolver um URI sem extensão.
	if not path.begins_with("content://") and path.get_extension().to_lower() != "png":
		if not path.get_extension().is_empty() or FileAccess.file_exists(path + ".png"):
			return false
		path += ".png"
	var data := img.save_png_to_buffer()
	if data.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_buffer(data)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok


func _capture_drawn() -> Image:
	if not is_inside_tree() or _fighter == null:
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_light(_background(vp_as_stage(vp)), pose)
	var picture = new()
	picture.size = vp.size
	vp.add_child(picture)
	picture.setup(_world, _fighter, pose)
	# Sem a thread: a cabeça sai pronta no primeiro desenho do quadro.
	picture._body.live = true
	picture._layout_drawn()
	for i in 3:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


func _save(label: String, button: Button) -> void:
	if not complete():
		UIManager.toast(I18n.t("Aguarde o retrato ficar pronto."))
		return
	button.disabled = true
	var suffix: String = ["rosto", "meio-corpo", "cinturao"][pose]
	var image := await capture()
	if not is_instance_valid(button) or not is_inside_tree():
		return
	button.disabled = false
	if image == null:
		UIManager.toast(I18n.t("Não foi possível preparar o retrato."), UIColors.RED)
		return
	choose_png(self, image, label, suffix)


static func choose_png(host: Node, image: Image, label: String, suffix: String) -> void:
	var picker := FileDialog.new()
	picker.title = I18n.t("Salvar retrato")
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.use_native_dialog = DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
	picker.add_filter("*.png", "PNG")
	host.add_child(picker)
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if DirAccess.dir_exists_absolute(pictures):
		picker.current_dir = pictures
	picker.current_file = "CagePulse-%s-%s.png" % [label.validate_filename().replace(" ", "-").left(44), suffix]
	picker.file_selected.connect(func(path: String):
		var ok := write_png(path, image)
		UIManager.toast(I18n.t("Imagem salva.") if ok else I18n.t("Não foi possível salvar a imagem."), UIColors.GREEN if ok else UIColors.RED)
		picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_ratio(0.84)


static func open(w: GameWorld, f: Fighter, mode: int = HALF, preview := false) -> void:
	if f == null or UIManager.has_modal() or RealPhotos.needs_silhouette(f, w):
		return
	var viewport := UIManager.get_viewport().get_visible_rect().size
	var wide := viewport.x > viewport.y and viewport.x > 615.0
	var panel := BoxContainer.new()
	panel.vertical = not wide
	panel.name = "StudioSession"
	panel.set_meta(&"pc_wide", true)
	panel.add_theme_constant_override("separation", 14 if wide else 8)
	var box: BoxContainer = UIKit.vbox(8) if wide else panel
	var title := UIKit.label(f.display_name(), "H2", true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(title)
	var stage := Control.new()
	stage.clip_contents = true
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = clampf(viewport.y - (192 if wide else 365), 175.0, 780.0)
	panel.add_child(stage)
	if wide:
		box.custom_minimum_size.x = 258 if UIManager.main.get("desktop") != null else 224
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(box)
	var bg := _background(stage)
	var pic = new()
	pic.name = "StudioPose"
	pic.sharp = true
	pic.setup(w, f, mode, preview)
	stage.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var choose := func(value: String):
		var index := int(value)
		pic.set_pose(index)
		_light(bg, index)
	_light(bg, mode)
	var choices := UIKit.segment([["1", "Meio corpo"], ["0", "Rosto"], ["2", "Cinturão"]], str(mode), choose)
	if wide:
		var row := choices.get_child(0)
		var vertical := UIKit.vbox(5)
		choices.add_child(vertical)
		for button: Button in row.get_children():
			button.reparent(vertical, false)
		row.free()
	choices.name = "StudioFrames"
	box.add_child(choices)
	var caption := UIKit.label(I18n.t("Ensaio de estúdio"), "Small")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	var actions: BoxContainer = UIKit.vbox(8) if wide else UIKit.hbox(8)
	var save := UIKit.button(I18n.t("Salvar PNG"), "InkButton")
	save.name = "StudioSave"
	save.pressed.connect(pic._save.bind(f.display_name(), save))
	var close := UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal)
	close.name = "StudioClose"
	for action: Button in [save, close]:
		action.custom_minimum_size.y = 54
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.add_theme_font_size_override(&"font_size", 22)
		actions.add_child(action)
	box.add_child(actions)
	UIManager.show_modal(panel)
	for button: Button in choices.find_children("*", "Button", true, false):
		if button.button_pressed:
			button.grab_focus.call_deferred()
