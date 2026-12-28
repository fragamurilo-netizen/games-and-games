extends VBoxContainer
## Álbum do Combate. Desenha um só palco de cada vez. A foto conserva a
## textura do SubViewport, sem ler o framebuffer para CPU nem salvar imagens.
const TV := preload("res://scripts/ui/cagepulse_tv.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const Recording := preload("res://scripts/systems/bout_recording.gd")
const Review := preload("res://scripts/ui/components/tape_review.gd")
const ACTIONS := ["golpe","gnp","clinch","queda","fin","passa","raspa","mat_return","escapa","kd","finta","levanta","segura_chute"]
const STEP := 1.0 / 30.0
const OTHER := {"gnp":"Golpe no chão", "queda":"Tentativa de queda", "fin":"Tentativa de finalização", "passa":"Passagem de guarda",
	"raspa":"Raspagem", "mat_return":"Retorno à lona", "escapa":"Escape", "kd":"Knockdown", "finta":"Finta", "levanta":"Volta em pé",
	"segura_chute":"Defesa de chute", "clinch":"Clinch"}

var _world: GameWorld
var _list: Array
var _current: Dictionary
var _pair: Array[Fighter]
var _shots: Array
var _selected := 0
var _scene: FightStage2D
var _vp: SubViewport
var _pending := false
var _focus := -1
var _mark := 0.0
var _playing := false
var _paused := false
var _next := 0
var _clock := 0.0
var _rate := 0.5

var _picture: TextureRect
var _headline: Label
var _line: Label
var _tag: Label
var _page: Label
var _clock_label: Label
var _prev: Button
var _forward: Button
var _toggle: Button
var _speed: Button
var _watch: Button
var _save: Button
var _bar: ColorRect
var _loading: Label
var _rows := {}


func setup(w: GameWorld, list: Array, gallery: bool) -> void:
	_world = w
	_list = list
	add_theme_constant_override(&"separation", UITokens.S3)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_BEGIN
	var split := BoxContainer.new()
	split.vertical = true
	split.add_theme_constant_override(&"separation", UITokens.S3)
	add_child(split)
	var page := UIKit.ink_card(_build, UITokens.S1 if gallery else UITokens.S2)
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.size_flags_vertical = SIZE_SHRINK_BEGIN
	split.add_child(page)
	if gallery:
		var box := page.get_theme_stylebox(&"panel")
		box.set_content_margin_all(12)
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		var more := UIKit.vbox(UITokens.S2)
		more.size_flags_horizontal = SIZE_EXPAND_FILL
		more.size_flags_vertical = SIZE_SHRINK_BEGIN
		more.size_flags_stretch_ratio = 0.90
		_save = UIKit.button("Salvar foto do lance", "GhostButton", _export_frame, "save")
		more.add_child(_save)
		more.add_child(UIKit.ink_card(_catalog, UITokens.S2))
		split.add_child(more)
		split.resized.connect(func():
			split.vertical = split.size.x < 830.0
			more.size_flags_stretch_ratio = 1.08 if split.size.x < 965.0 else 0.9)
	_select(0)
	visibility_changed.connect(_visibility)


func _catalog(c: VBoxContainer) -> void:
	for practice in [false, true]:
		var rows := []
		for i in _list.size():
			var entry: Dictionary = _list[i]
			if practice != (entry.bout < 0):
				continue
			var b := Bout.new()
			b.a = entry.a
			b.b = entry.b
			var info := String(entry.source)
			if not practice:
				info += "  ·  R%d" % entry.round
			var row := TV.listing(_world, b, TV.names(_world,b), info, _choose.bind(i))
			rows.append(row)
			_rows[i] = row
		if rows.is_empty():
			continue
		var title := "Treinos simulados" if practice else "Lances do arquivo"
		c.add_child(UIKit.section_header(title))
		if practice:
			c.add_child(UIKit.label("Demonstrações com atletas da carreira. Não valem para o cartel.", "Meta", true))
		else:
			c.add_child(UIKit.label("Imagens recriadas com os lances gravados na carreira.", "Meta", true))
		c.add_child(UIKit.menu_group(rows))
		if not practice:
			c.add_child(UIKit.button("Todo o acervo", "GhostButton", TV.browse, "archive"))


func _build(c: VBoxContainer) -> void:
	var title := UIKit.hbox(UITokens.S1)
	_headline = UIKit.fit_font(UIKit.label("", "Section"), UITokens.F_META)
	_headline.size_flags_horizontal = SIZE_EXPAND_FILL
	_headline.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	title.add_child(_headline)
	_clock_label = UIKit.colored("", UIColors.D_MUTED, "Caps")
	_clock_label.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_child(_clock_label)
	c.add_child(title)
	var paper := ColorRect.new()
	paper.color = UIColors.D_SURFACE
	paper.clip_contents = true
	paper.mouse_filter = MOUSE_FILTER_PASS
	paper.resized.connect(func(): paper.custom_minimum_size.y = maxf(164.0, paper.size.x * 9.0 / 16.0))
	c.add_child(paper)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	paper.add_child(_picture)
	_picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_loading = UIKit.colored("Abrindo o lance…", UIColors.D_MUTED, "Meta")
	paper.add_child(_loading)
	_loading.set_anchors_and_offsets_preset(PRESET_CENTER)
	var flag := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.025,0.025,0.038,0.87)
	box.border_width_left = 5
	box.border_color = UIColors.L_RED
	box.set_content_margin_all(UITokens.S1)
	box.content_margin_left = UITokens.S2
	box.content_margin_right = UITokens.S2
	flag.add_theme_stylebox_override(&"panel", box)
	flag.position = Vector2(UITokens.S2,UITokens.S2)
	paper.add_child(flag)
	_tag = UIKit.colored("", Color.WHITE, "Caps")
	flag.add_child(_tag)
	_bar = ColorRect.new()
	_bar.color = UIColors.L_RED
	paper.add_child(_bar)
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_top = -5.0
	var caption := UIKit.hbox(UITokens.S1)
	_line = UIKit.colored("", UIColors.D_TEXT, "H3", true)
	caption.add_child(_line)
	_page = UIKit.colored("", UIColors.D_MUTED, "Meta")
	_page.size_flags_vertical = SIZE_SHRINK_CENTER
	caption.add_child(_page)
	c.add_child(caption)
	var controls := UIKit.hbox(UITokens.S1)
	_prev = UIKit.icon_button("back", _step.bind(-1), I18n.t("Foto anterior"))
	_forward = UIKit.icon_button("forward", _step.bind(1), I18n.t("Próxima foto"))
	_toggle = UIKit.button("Assistir", "PrimaryButton", _play)
	UIKit.shrink_button(_toggle)
	_toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toggle.expand_icon = true
	_toggle.add_theme_constant_override(&"icon_max_width",36)
	for style in [&"normal",&"hover",&"pressed",&"disabled",&"hover_pressed"]:
		var face := StyleBoxFlat.new()
		face.bg_color = UIColors.L_RED
		if style == &"disabled":
			face.bg_color = UIColors.D_SURFACE_3
		elif style == &"pressed" or style == &"hover_pressed":
			face.bg_color = UIColors.L_RED_DARK
		elif style == &"hover":
			face.bg_color = UIColors.L_RED.lightened(0.08)
		face.set_content_margin_all(6)
		_toggle.add_theme_stylebox_override(style, face)
	_toggle.resized.connect(_action_label)
	_speed = UIKit.button("0,5×", "GhostButton", _change_speed)
	_speed.tooltip_text = I18n.t("Velocidade do vídeo")
	_watch = UIKit.icon_button("tela_cheia", _open, I18n.t("Abrir o lance na CagePulse TV"))
	for button: Button in [_prev, _forward, _toggle, _speed, _watch]:
		button.custom_minimum_size.y = 54
		if button.icon != null:
			button.custom_minimum_size.x = 54
		controls.add_child(button)
	c.add_child(controls)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = FOCUS_NONE
	tap.accessibility_name = I18n.t("Assistir ou pausar")
	tap.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for style in [&"normal",&"hover",&"pressed",&"disabled"]:
		tap.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	paper.add_child(tap)
	tap.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tap.pressed.connect(_play)


## Só a exportação solicitada lê a imagem da GPU. A identificação fica
## dentro do cartaz, inclusive quando a foto vem de um treino simulado.
func _export_frame() -> void:
	if _pending or _vp == null:
		return
	if _playing:
		_play()
	var image := _vp.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var texture := ImageTexture.create_from_image(image)
	var slug := "combate-%s-%s-%d" % [_pair[0].short_name(),_pair[1].short_name(),_selected+1]
	Moment.save(_poster.bind(texture), slug)


func _poster(texture: Texture2D) -> Control:
	var c := UIKit.vbox(UITokens.S2)
	var top := UIKit.hbox(UITokens.S2)
	var brand := UIKit.colored("COMBATE", UIColors.INK_ACCENT, "Big")
	brand.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(brand)
	var origin := UIKit.label(_tag.text, "Section")
	origin.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(origin)
	c.add_child(top)
	var photo := TextureRect.new()
	photo.texture = texture
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.custom_minimum_size.y = 315
	c.add_child(photo)
	var title := UIKit.label(_line.text, "Section", true)
	title.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	c.add_child(title)
	var source := _current.source as String
	if _current.bout >= 0:
		source += "  ·  " + _clock_label.text
	c.add_child(UIKit.label(source, "Meta", true))
	c.add_child(UIKit.separator())
	var pairing := UIKit.hbox(UITokens.S2)
	pairing.add_child(FightKit.portrait(_world, _pair[0], 132, UIColors.CORNER_RED))
	var names := UIKit.vbox(UITokens.S1)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.size_flags_vertical = SIZE_SHRINK_CENTER
	for side in 2:
		if side == 1:
			names.add_child(UIKit.separator())
		var who := UIKit.fit_font(UIKit.label(_pair[side].display_name(),"H3"), UITokens.F_META)
		who.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		names.add_child(who)
	pairing.add_child(names)
	pairing.add_child(FightKit.portrait(_world, _pair[1], 132, UIColors.CORNER_BLUE))
	c.add_child(pairing)
	return c


func _choose(i: int) -> void:
	_select(i)
	var parent := get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent != null:
		parent.ensure_control_visible(_headline)


func _select(i: int) -> void:
	for j in _rows:
		var row: PanelContainer = _rows[j]
		var box := StyleBoxFlat.new()
		box.bg_color = UIColors.D_SURFACE_2 if j == i else Color.TRANSPARENT
		box.set_content_margin_all(UITokens.S1)
		box.content_margin_left = UITokens.S2
		if j == i:
			box.border_width_left = 5
			box.border_color = UIColors.L_RED
		row.add_theme_stylebox_override(&"panel", box)
	_discard()
	_current = _list[i]
	_shots.clear()
	_focus = -1
	_pair.clear()
	var b := _world.bout(_current.bout)
	_watch.visible = b != null
	if b != null:
		_pair = Recording.fighters(_world, b)
	else:
		_pair = [_world.fighter(_current.a),_world.fighter(_current.b)]
	# Isola os dois modelos e os caches visuais de atletas da carreira.
	for side in 2:
		if _pair[side] == _world.fighter(_pair[side].id):
			_pair[side] = Fighter.from_dict(_pair[side].to_dict().duplicate(true))
	_headline.text = "%s  ×  %s" % [_pair[0].short_name(), _pair[1].short_name()]
	_headline.tooltip_text = _current.source
	_tag.text = I18n.t("Arquivo") if b != null else I18n.t("Treino simulado")
	_clock_label.text = "R%d" % _current.round if b != null else _current.source
	_line.text = _current.source if b != null else I18n.t("Demonstração técnica")
	_page.text = ""
	_pending = true
	_playing = false
	_paused = false
	_loading.text = I18n.t("Abrindo o lance…")
	_loading.visible = true
	_controls()
	set_process(true)


## O treino é gerado sob demanda numa instância independente. Nada passa
## por settle, pelo sorteio da carreira ou pela gravação de resultados.
func _drill() -> Array:
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["combate",_world.seed,_world.week,_current.a,_current.b])
	e.setup(_pair[0], _pair[1], 1, false, rng, {"adjustments":true, "narrate":true, "timeline":false,
		"ko":DataDB.division(_pair[0].division).get("ko",1.0)})
	e.begin_round()
	var first := 0
	var chosen := -1
	var score := -1.0
	for tick in 24:
		var active := e.step_round()
		for i in range(first,e.beats.size()):
			var beat: Dictionary = e.beats[i]
			if beat.type not in ACTIONS or beat.type == "kd":
				continue
			var value := _interest(beat) + (0.9 if beat.side == 0 else 0.0)
			if i > 0 and float(beat.t) - float(e.beats[i-1].t) < 5.0:
				value += 0.9
			if value > score:
				score = value
				chosen = i
		first = e.beats.size()
		if not active or (chosen >= 4 and score >= 3.9):
			break
	if chosen < 0:
		return []
	# Uma troca inteira, inclusive a resposta, sem o resultado do round.
	var start := maxi(0, chosen-4)
	var seq := []
	for j in range(start, mini(e.beats.size(),chosen+2)):
		if e.beats[j].type in ACTIONS:
			seq.append(e.beats[j])
	return seq


static func _interest(beat: Dictionary) -> float:
	if beat.type == "kd":
		return 7.5
	if beat.type in ["golpe","gnp"]:
		return (2.0 if beat.get("hit",false) else 0.5) + float(beat.get("dmg",0.0))
	if beat.type in ["queda","mat_return","raspa","fin"]:
		return 2.8 if beat.get("ok",beat.get("lock",false)) else 1.1
	return 0.7


func _prepare() -> void:
	_pending = false
	var b := _world.bout(_current.bout)
	var seq := Reel.unpack(b.reel[_current.clip]) if b != null else _drill()
	var best := -1.0
	var step := int(_current.get("step", -1))
	for i in seq.size():
		var beat: Dictionary = seq[i]
		if beat.type not in ACTIONS or int(beat.side) not in [0,1]:
			continue
		var value := _interest(beat)
		if i == step or (step < 0 and value >= best):
			best = value
			_selected = _shots.size()
		_shots.append(beat)
	if _shots.is_empty():
		_loading.text = I18n.t("Nenhum lance disponível")
		set_process(false)
	else:
		_freeze(_selected)
	_controls()


func _discard() -> void:
	_picture.texture = null
	if is_instance_valid(_vp):
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_vp.queue_free()
	_vp = null
	_scene = null


func _start() -> void:
	_discard()
	_vp = SubViewport.new()
	_vp.size = Vector2i(704,396) if OS.has_feature("mobile") else Vector2i(960,540)
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_scene = FightStage2D.new()
	_scene.setup(_world, _pair[0], _pair[1])
	if _current.bout >= 0:
		var b := _world.bout(_current.bout)
		_scene.set_weigh(b.weigh)
		_scene.set_event(_world,_world.event(b.event_id))
	else:
		_scene.production = 2
	_scene.archive_clip = true
	_scene.press_preview = true
	_scene.intro = false
	_scene.walkout = false
	_scene.time_scale = 1.0
	_scene.custom_minimum_size = Vector2.ZERO
	_scene.size = Vector2(_vp.size)
	_vp.add_child(_scene)
	_scene.set_process(false)
	_picture.texture = _vp.get_texture()
	_next = 0
	_clock = 0.0
	_loading.visible = _focus >= 0
	_picture.visible = _focus < 0


func _describe(index: int) -> void:
	_selected = index
	var beat: Dictionary = _shots[index]
	var actor: Fighter = _pair[beat.side]
	var name_of_action := String(OTHER.get(beat.type, Review.action(beat)))
	if beat.type == "golpe":
		name_of_action = name_of_action.trim_prefix("O ").trim_prefix("A ").to_lower()
		name_of_action = name_of_action.left(1).to_upper() + name_of_action.substr(1)
	if beat.type == "queda" and beat.get("ok",false):
		name_of_action = "Queda"
	if beat.type == "finta" and beat.get("measure",false):
		name_of_action = "Medição da distância"
	var action := I18n.t(name_of_action)
	var defense := String(beat.get("def",""))
	if beat.type in ["golpe","gnp"] and not beat.get("hit", false):
		var reply := I18n.t(String(Review.RESULTS.get(defense, "Sem acerto")))
		action += "  ·  " + reply
	_line.text = "%s  /  %s" % [actor.short_name(), action]
	_page.text = "%02d / %02d" % [index+1,_shots.size()]
	if _current.bout >= 0:
		_clock_label.text = Review.clock(beat)


func _advance() -> void:
	if _scene.idle() and _next < _shots.size():
		_scene.add_beat(_shots[_next].duplicate(true))
		if _focus < 0:
			_describe(_next)
		_next += 1
	_scene._process(STEP)
	var phase := float(_scene._act.get("p",1.0))
	_bar.anchor_right = (float(_selected)+phase) / float(_shots.size())


func _freeze(index: int) -> void:
	_playing = false
	_paused = false
	_focus = index
	_pending = true
	_describe(index)
	_start()
	# Aplica só o estado dos golpes anteriores (posição, dano, base,
	# cansaço). Um knockdown já ocorrido não deve ser exibido de novo.
	for i in index:
		_scene.add_beat(_shots[i].duplicate(true))
	if index > 0:
		_scene.skip()
	_next = index
	var shot: Dictionary = _shots[index]
	_mark = 0.68 if shot.type == "queda" else 0.54
	if shot.type in ["golpe","gnp"]:
		_mark = FightStage2D._contact_time(String(shot.get("k","")))
	_controls()
	set_process(true)


## Percorre o gesto até o contato no mesmo passo usado na reprodução.
## Divide a busca entre quadros, sem desenhar poses intermediárias.
func _expose() -> void:
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 6000:
		_advance()
		if _next == _focus + 1 and float(_scene._act.get("p",1.0)) >= _mark:
			_focus = -1
			_pending = false
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_picture.visible = true
			_loading.visible = false
			_controls()
			set_process(false)
			break


func _step(direction: int) -> void:
	if not _shots.is_empty() and not _pending:
		_freeze(posmod(_selected + direction, _shots.size()))


func _change_speed() -> void:
	_rate = 1.0 if _rate == 0.5 else 0.5
	_speed.text = "1×" if _rate == 1.0 else "0,5×"


func _open() -> void:
	if _current.bout >= 0:
		if _playing:
			_play()
		UIManager.push("replay",{"bout":_current.bout,"clip":_current.clip})


func _play() -> void:
	if _pending or _shots.is_empty():
		return
	if not _playing and not _paused:
		_start()
		_advance()
	_playing = not _playing
	_paused = not _playing
	set_process(_playing)
	_controls()


func _visibility() -> void:
	if not is_visible_in_tree() and _playing:
		_play()


func _controls() -> void:
	_prev.disabled = _pending or _shots.size() < 2
	_forward.disabled = _prev.disabled
	_toggle.disabled = _pending or _shots.is_empty()
	if _save != null:
		_save.disabled = _toggle.disabled
	_action_label()
	_bar.visible = _playing or _paused


func _action_label() -> void:
	var title := I18n.t("Pausar" if _playing else ("Seguir" if _paused else "Assistir"))
	var compact := _toggle.size.x < 133
	_toggle.accessibility_name = title
	_toggle.tooltip_text = title
	_toggle.icon = UIKit.icon("pause" if _playing else "play") if compact else null
	_toggle.text = "" if compact else title.to_upper()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _picture.get_global_rect().intersects(get_viewport_rect()):
		if _playing:
			_play()
		return
	if _pending:
		if _focus < 0:
			_prepare()
		else:
			_expose()
		return
	if _playing:
		_clock += minf(0.1, delta) * _rate
		if _clock >= STEP:
			while _clock >= STEP:
				_clock -= STEP
				_advance()
				if _next >= _shots.size() and _scene.idle():
					_playing = false
					set_process(false)
					_controls()
					break
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
