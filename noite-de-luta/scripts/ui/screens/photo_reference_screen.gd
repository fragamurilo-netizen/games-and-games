extends BaseScreen
## Referência local para o editor Visual. Apenas os valores aceitos deixam esta tela.
const Study := preload("res://scripts/generation/photo_reference.gd")
const Guides := preload("res://scripts/ui/components/photo_guides.gd")
const HEAD_HELP := [
	"Marque as laterais do rosto, sem incluir as orelhas.",
	"Marque os dois cantos da mandíbula, abaixo das orelhas.",
	"Do alto da cabeça, sem contar o cabelo, até a ponta do queixo.",
	"Centralize um ponto em cada pupila.",
	"Marque as bordas externas das narinas.",
	"Marque os dois cantos da boca em repouso.",
]
const BODY_HELP := [
	"Use as bordas dos ombros, na parte mais larga.",
	"Marque a cintura sem incluir os braços.",
	"Marque as laterais dos quadris, acima das coxas.",
	"Trace a altura do alto da cabeça até o chão.",
	"Marque os lados do pescoço logo abaixo do queixo.",
]
var _actor: Fighter
var _body := false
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


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Referência por foto")
	show_nav = false
	fit_content = false
	intro_enabled = false
	_actor = p.actor
	screen_subtitle = _actor.display_name()
	_body = p.get("body", false)


func refresh() -> void:
	var c := reset()
	if _study == null:
		_start(c)
	elif _comparing:
		_preview(c)
	else:
		_workspace(c)


func _start(c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["head", "Rosto"], ["body", "Corpo"]], "body" if _body else "head", func(key: String):
		_body = key == "body"
		refresh()))
	var shot := _view_control({}, minf(content_width() - 12, UILayout.viewport.y * 0.42))
	c.add_child(shot)
	c.add_child(UIKit.label(I18n.t("De frente, da cabeça aos pés" if _body else "De frente, da cabeça aos ombros"), "H3", true))
	c.add_child(UIKit.label(I18n.t("Mantenha os braços afastados do tronco. Evite roupas largas." if _body else "Use luz uniforme, sem inclinar a cabeça. Deixe olhos e queixo visíveis."), "Meta", true))
	c.add_child(UIKit.label(I18n.t("Ajuste os pontos e compare. A imagem fica neste aparelho e o jogo salva apenas os ajustes que você aceitar."), "Meta", true))
	footer().add_child(UIKit.button(I18n.t("Escolher foto"), "PrimaryButton", _pick, "user"))


func _pick() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show("Escolher foto", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_open.call_deferred(paths[0]))
		if err == OK:
			return
	var picker := FileDialog.new()
	picker.title = I18n.t("Escolher foto")
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Fotos"])
	picker.file_selected.connect(_open)
	picker.visibility_changed.connect(func():
		if not picker.visible:
			picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.9)


func _open(path: String) -> void:
	if not is_inside_tree() or UIManager.current() != self:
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
	_study = Study.new(img, _body)
	_texture = ImageTexture.create_from_image(img)
	_reset_guides()


func _rotate() -> void:
	var img := _study.img
	img.rotate_90(CLOCKWISE)
	_study = Study.new(img, _body)
	_texture = ImageTexture.create_from_image(img)
	_reset_guides()


func _reset_guides() -> void:
	_study.reset()
	_center = _texture.get_size() * 0.5
	_zoom = 1.0
	_index = 0
	_comparing = false
	refresh()
	scroll().scroll_vertical = 0


func _names() -> Array:
	if _body:
		return Study.BODY
	return Study.HEAD + Study.COLORS.slice(0, 2 if _actor.is_female() else 3)


func _workspace(c: VBoxContainer) -> void:
	var panel := c
	var wide := content_width() > 740
	if wide:
		var row := UIKit.hbox(20)
		c.add_child(row)
		panel = UIKit.vbox(12)
		panel.custom_minimum_size.x = 328
		row.add_child(panel)
		c = UIKit.vbox(12)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
	var heading := "Contorno sugerido" if _study.outline else "Guias iniciais"
	if _study.plain_background:
		heading = "Fundo uniforme"
	var bar := UIKit.section_header(I18n.t(heading), I18n.t("Trocar foto"), _pick)
	bar.add_child(UIKit.button(I18n.t("Girar"), "TextButton", _rotate))
	c.add_child(bar)
	_guides = Guides.new()
	_guides.custom_minimum_size.y = clampf(UILayout.viewport.y - (325 if wide else 575), 304, 668)
	c.add_child(_guides)
	_guides.setup(_study, _texture, _index, _zoom, _center)
	_guides.moved.connect(func():
		_zoom = _guides.zoom
		_center = _guides.center)
	_guides.edited.connect(_update_status)
	var names := _names()
	var items := []
	for i in names.size():
		items.append([str(i), I18n.t(names[i])])
	panel.add_child(UIKit.scroll_tabs(items, str(_index), _select))
	_hint = UIKit.label("", "Meta", true)
	_hint.custom_minimum_size.y = 56
	panel.add_child(_hint)
	if _index >= Study.HEAD.size():
		var row := UIKit.hbox()
		_swatch = ColorRect.new()
		_swatch.custom_minimum_size.x = 52
		row.add_child(_swatch)
		_sample_button = UIKit.button("", "GhostButton", _toggle_color)
		_sample_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_sample_button)
		panel.add_child(row)
	panel.add_child(UIKit.segment([["1", "1×"], ["2", "2×"], ["4", "4×"]], str(int(_zoom)), func(k: String):
		_guides.magnify(float(k))
		refresh()))
	var actions := UIKit.hbox()
	footer().add_child(actions)
	actions.add_child(UIKit.button(I18n.t("Reiniciar"), "GhostButton", _reset_guides))
	if _index < names.size() - 1:
		actions.add_child(UIKit.button(I18n.t("Próximo"), "GhostButton", func(): _select(str(_index + 1))))
	_next = UIKit.button(I18n.t("Comparar"), "PrimaryButton", _compare)
	_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_next)
	_update_status()


func _select(key: String) -> void:
	_index = int(key)
	_guides.select(_index)
	refresh()


func _toggle_color() -> void:
	var i := _index - Study.HEAD.size()
	_study.sampled[i] = not _study.sampled.get(i, false)
	_update_status()


func _update_status() -> void:
	var warning := _study.problem()
	_next.disabled = warning != ""
	if _index >= Study.HEAD.size():
		var i := _index - Study.HEAD.size()
		var rgb := _study.sample(i)
		_swatch.color = rgb
		_sample_button.disabled = rgb.a < 0.72
		_sample_button.text = I18n.t("Manter cor atual" if _study.sampled.get(i, false) else "Usar cor próxima")
		_hint.text = I18n.t("Toque em uma área sem reflexos. A cor é opcional.")
		if _sample_button.disabled:
			_hint.text = I18n.t("Mova o ponto para dentro da silhueta.")
	else:
		_hint.text = I18n.t(BODY_HELP[_index] if _body else HEAD_HELP[_index])
	if warning != "":
		_hint.text = I18n.t(warning)
	_hint.add_theme_color_override("font_color", UIColors.D_RED if warning != "" else UIColors.D_MUTED)


func _compare() -> void:
	if _study.problem() != "":
		return
	_comparing = true
	refresh()
	scroll().scroll_vertical = 0


func _view_control(changes: Dictionary, height: float) -> Control:
	var view: Control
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
		face.set_face_async(_actor.face_seed, _actor.eth, world().age_of(_actor), RealPhotos.portrait_look(_actor, world()).merged(changes, true))
		view = face
	view.custom_minimum_size = Vector2(height * 0.48 if _body else height, height)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


func _preview(c: VBoxContainer) -> void:
	_proposal = _study.propose(_actor, float(_power) / 100.0, world())
	var width := (content_width() - 22.0) * 0.5
	var h := minf(width * (1.94 if _body else 1.0), maxf(225, UILayout.viewport.y - 528))
	var pair := UIKit.hbox(12)
	c.add_child(pair)
	for changed in [false, true]:
		var col := UIKit.vbox(10)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(col)
		var title := UIKit.colored(I18n.t("Com ajustes" if changed else "Atual"), UIColors.D_GOLD if changed else UIColors.D_MUTED, "Caps")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
		col.add_child(_view_control(_proposal if changed else {}, h))
	c.add_child(UIKit.label(I18n.t("Influência das proporções"), "H3"))
	c.add_child(UIKit.segment([["25", "25%"], ["50", "50%"], ["75", "75%"], ["100", "100%"]], _power, func(p: String):
		_power = p
		refresh()))
	var detail := "7 ajustes de porte. Altura, peso e alcance ficam iguais." if _body else "8 ajustes faciais. As cores selecionadas usam a paleta do jogo."
	if not _body and RealPhotos.show_photo(_actor, world()):
		detail += " A ficha passa a usar o desenho. Sua foto salva continua disponível."
	c.add_child(UIKit.label(I18n.t(detail), "Meta", true))
	_changes(c)
	var actions := UIKit.hbox()
	footer().add_child(actions)
	actions.add_child(UIKit.button(I18n.t("Rever pontos"), "GhostButton", func():
		_comparing = false
		refresh()))
	var apply := UIKit.button(I18n.t("Aplicar"), "PrimaryButton", _accept)
	apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(apply)


## Mais perto do desenho atual ou da referência. Mostra variações relativas na
## escala do editor, sem inventar medidas em centímetros a partir da foto.
func _changes(c: VBoxContainer) -> void:
	var current := _actor.look if _body else RealPhotos.portrait_look(_actor, world())
	var dna := VisualIdentity.resolve(_actor.face_seed, current)
	var delta := {}
	var captions := {
		"width": "Largura do rosto", "length": "Altura do rosto", "jaw": "Mandíbula",
		"chin": "Queixo", "spacing": "Distância entre olhos", "nose": "Largura do nariz",
		"bridge": "Ponte nasal", "mouth": "Boca", "shoulders": "Ombros",
		"waist": "Cintura", "hips": "Quadris", "neck_width": "Pescoço",
		"torso": "Tronco", "waist_height": "Altura da cintura", "lats": "Dorsais",
	}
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
	if UIManager.current() != self or _proposal.is_empty():
		return
	var cb: Callable = params.accept
	if not _body and RealPhotos.show_photo(_actor, world()):
		_proposal.drawn_portrait = 1
	UIManager.back()
	cb.call(_proposal, _body)
