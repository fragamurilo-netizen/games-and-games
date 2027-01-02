extends BaseScreen
## Demonstrações da TV. Cada par vive fora da carreira. Ao repetir,
## conserva o palco e volta para a guarda por uma ação de saída.
const TV := preload("res://scripts/ui/components/menu_tv.gd")
const Book := preload("res://scripts/ui/fight2d/technique_library.gd")
const Drill := preload("res://scripts/ui/components/strike_drill.gd")
const SPEED := [1.0,0.5,0.25]
const ANGLES := ["TV","Lateral","Aérea","Reversa"]
const PHASES := {"clinch":"Clinch","solta":"Saída","queda":"Queda","puxa_guarda":"Guarda",
	"disputa":"Controle","passa":"Passagem","raspa":"Raspagem","levanta":"Retomada",
	"fin":"Encaixe","aperta":"Pressão","escapa":"Defesa","gnp":"Golpe no chão",
	"finta":"Finta","move":"Deslocamento","estudo":"Estudo"}
var _show_index := 0
var _family := "reto"
var _items: Array
var _selected := 0
var _side := 0
var _guard := false
var _spatial := true
var _angle := 1
var _speed := 1
var _paused := false
var _wait := 0.0
var _arena: PanelContainer
var _stage: FightStage2D
var _display: Control
var _pair: GameWorld
var _groups: OptionRow
var _pick: OptionRow
var _actor: OptionRow
var _cover: OptionRow
var _camera: OptionRow
var _view: OptionRow
var _tempo: OptionRow
var _pause_btn: Button
var _phase: Label
var _info: Label
var _bar: Control
var _freeze: Button
var _combine: Button
var _solo: Button
var _armed := false
var _drill := []
var _from_tape := false
var _focus_hit := 0
var _beats := []
var _index := 0
var _position := 0.0
var _mark := -1.0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Ensaio" if p.has("practice") else "Técnicas")
	show_nav = false
	fit_content = false
	intro_enabled = false
	_show_index = clampi(int(p.get("show",0)),0,TV.SHOWS.size()-1)
	if p.has("practice") and FightEngine.STRIKES.has(p.get("strike","")):
		# Fichas copiadas no mundo de treino. O arquivo continua com a luta original.
		_pair = TV.Night.create(0,1,412)
		var bout: Bout = _pair.bouts.values()[0]
		for i in 2:
			var athlete := Fighter.from_dict(p.practice[i].to_dict().duplicate(true))
			athlete.id = bout.a if i==0 else bout.b
			athlete.team_id = -1
			_pair.fighters[athlete.id] = athlete
		bout.division = _pair.fighter(bout.a).division
		_side = int(p.attacker)
		var reply := "direto" if FightEngine.STRIKES[p.strike].zone=="legs" else "gancho_figado"
		_drill = [{"k":p.strike,"guard":true,"other":false},{"k":reply,"guard":false,"other":true}]
		_focus_hit = 1
		_from_tape = true
	else:
		_pair = TV.fighters(_show_index)
	_spatial = not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d"
	_items = Book.items(_family)
	for edge in ["top","bottom","left","right"]:
		_margin_node.add_theme_constant_override("margin_"+edge,0)
	scroll().resized.connect(_fit)
	process_priority = 2
	set_process(false)


func _fit() -> void:
	content().custom_minimum_size.y = scroll().size.y


func refresh() -> void:
	UIManager.refresh_chrome()
	var column := reset()
	column.add_theme_constant_override("separation",0)
	var portrait := not UILayout.side_by_side()
	var body: BoxContainer = UIKit.vbox(0) if portrait else UIKit.hbox(0)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(body)
	var left := UIKit.vbox(0)
	left.size_flags_vertical = SIZE_EXPAND_FILL
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(left)
	_arena = PanelContainer.new()
	_arena.add_theme_stylebox_override(&"panel",StyleBoxEmpty.new())
	_arena.size_flags_vertical = SIZE_EXPAND_FILL
	_arena.custom_minimum_size.y = 380 if portrait else 200
	left.add_child(_arena)
	_bar = Control.new()
	_bar.custom_minimum_size.y = 10
	_bar.draw.connect(_timeline)
	left.add_child(_bar)
	# O nome da fase e onde o golpe chega, na mesma linha debaixo da barra.
	var said := UIKit.hbox(12)
	_info = UIKit.label("","Small")
	_info.size_flags_horizontal = SIZE_EXPAND_FILL
	said.add_child(_info)
	_phase = UIKit.label("","H3")
	said.add_child(_phase)
	left.add_child(UIKit.margin(said,20,8,20,4))
	var right := UIKit.vbox(0)
	_groups = OptionRow.pick(I18n.t("Família"),[],"",func(id: String): _change_group(id))
	_pick = OptionRow.pick(I18n.t("Golpe"),[],"",func(id: Variant): _choose_any(id))
	_actor = OptionRow.pick(I18n.t("Quem ataca"),[],0,func(_i: int): _switch_actor())
	_cover = OptionRow.pick(I18n.t("Defesa"),[[false,I18n.t("Golpe limpo")],[true,I18n.t("Bloqueio")]],false,func(_on: bool): _switch_cover())
	_tempo = OptionRow.pick(I18n.t("Velocidade"),[[0,I18n.t("Normal")],[1,I18n.t("Metade")],[2,I18n.t("Um quarto")]],_speed,func(i: int):
		_speed = i
		_labels())
	_camera = OptionRow.pick(I18n.t("Câmera"),range(ANGLES.size()).map(func(i: int) -> Array: return [i,I18n.t(ANGLES[i])]),_angle,_set_angle)
	_view = OptionRow.pick(I18n.t("Imagem"),[[false,"2D"],[true,"3D"]],_spatial,func(_on: bool): _switch_view.call_deferred())
	_view.visible = not AppSettings.only_3d() and not AppSettings.no_rigs
	for row: OptionRow in [_groups,_pick,_actor,_cover,_tempo,_camera,_view]:
		right.add_child(row)
	right.add_child(UIKit.gap(14))
	_pause_btn = UIKit.button("","InkButton",_toggle)
	_freeze = UIKit.button("","GhostButton",_pause_on_contact)
	var tapes := UIKit.hbox(UITokens.S2)
	for b: Button in [_pause_btn,_freeze]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.clip_text = true
		tapes.add_child(b)
	right.add_child(tapes)
	right.add_child(UIKit.gap(8))
	_combine = UIKit.button(I18n.t("Montar uma sequência"),"GhostButton",_edit_chain)
	_combine.name = "Combinar"
	right.add_child(_combine)
	_solo = UIKit.button(I18n.t("Voltar a um golpe só"),"GhostButton",_pick_group)
	right.add_child(_solo)
	if portrait:
		body.add_child(UIKit.margin(right,20,0,20,16))
	else:
		var side := ScrollContainer.new()
		side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		side.follow_focus = true
		side.custom_minimum_size.x = clampf(UILayout.viewport.x*0.34,372,560)
		side.size_flags_vertical = SIZE_EXPAND_FILL
		var box := UIKit.margin(right,24,14,24,16)
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		side.add_child(box)
		body.add_child(side)
	_fit()
	_mount()
	if UILayout.is_landscape():
		_pick.grab_focus.call_deferred()


func _mount() -> void:
	if is_instance_valid(_display):
		_display.process_mode = Node.PROCESS_MODE_DISABLED
	UIKit.clear(_arena)
	var bout: Bout = _pair.bouts.values()[0]
	_stage = FightStage2D.new()
	_stage.setup(_pair,_pair.fighter(bout.a),_pair.fighter(bout.b))
	_stage.set_event(_pair,_pair.event(bout.event_id))
	_stage.intro = false
	_stage.walkout = false
	_stage.archive_clip = true
	_display = _stage
	if _spatial:
		var volume := FightView3D.new()
		volume.setup(_stage,_stage._org,_stage.logo)
		volume.archive_camera(_angle)
		_display = volume
	_display.custom_minimum_size = Vector2.ZERO
	_arena.add_child(_display)
	_start_again()
	set_process(true)


func _edit_chain() -> void:
	var first := String(_beats.front().get("k","jab"))
	if not first in FightEngine.STRIKES:
		first = "jab"
	Drill.new().open(_drill,_focus_hit,first,func(rows: Array, focus: int):
		_drill = rows
		_focus_hit = focus
		_start_again())


func _single() -> void:
	_drill = []
	_focus_hit = 0


## Larga a sequência montada e volta ao repertório.
func _pick_group() -> void:
	if not _drill.is_empty():
		_single()
		_start_again()


func _change_group(id: String) -> void:
	_single()
	_family = id
	_items = Book.items(id)
	_selected = 0
	_start_again()


## A linha do golpe: no repertório escolhe a técnica; numa sequência, o contato em foco.
func _choose_any(id: Variant) -> void:
	if _drill.is_empty():
		_choose(String(id))
	else:
		_focus_hit = int(id)
		_start_again()


func _choose(id: String) -> void:
	for i in _items.size():
		if _items[i][0] == id:
			_selected = i
			_start_again()
			return


func _step_by(amount: int) -> void:
	if _drill.is_empty():
		_selected = posmod(_selected+amount,_items.size())
	else:
		_focus_hit = posmod(_focus_hit+amount,_drill.size())
	_start_again()


func _switch_view() -> void:
	var rearm := _armed or (_paused and _mark>0.0 and _index==_focus_hit+1 and is_equal_approx(float(_stage._act.get("p",-1.0)),_mark))
	_spatial = not _spatial
	_mount()
	if rearm:
		_armed = true
		_labels()


func _set_angle(i: int) -> void:
	_angle = i
	(_display as FightView3D).archive_camera(_angle)


func _switch_actor() -> void:
	_side = 1 - _side
	_start_again()


func _switch_cover() -> void:
	if _drill.is_empty():
		_guard = not _guard
	else:
		_drill[_focus_hit].guard = not _drill[_focus_hit].guard
	_start_again()


func _pause_on_contact() -> void:
	if _armed:
		_armed = false
	else:
		_start_again()
		_armed = true
	_labels()


func _toggle() -> void:
	_set_paused(not _paused)
	_labels()


func _set_paused(on: bool) -> void:
	_paused = on
	if _display is FightView3D:
		(_display as FightView3D).play_motion(not _paused)
	_display.process_mode = Node.PROCESS_MODE_DISABLED if _paused else Node.PROCESS_MODE_INHERIT


func _show(row: OptionRow, options: Array, now: Variant) -> void:
	row.values = options
	row.set_value(now)


func _labels() -> void:
	_stage.time_scale = AppSettings.FIGHT_MOTION[0]*float(SPEED[_speed])
	var solo := _drill.is_empty()
	var first: Dictionary = _beats[_focus_hit]
	_pause_btn.text = (I18n.t("Retomar") if _paused else I18n.t("Pausar")).to_upper()
	_freeze.text = (I18n.t("Cancelar") if _armed else I18n.t("Parar no contato")).to_upper()
	_tempo.set_value(_speed)
	_camera.set_value(_angle)
	_camera.visible = _spatial
	_view.set_value(_spatial)
	_groups.visible = solo
	_solo.visible = not solo
	_combine.text = (I18n.t("Montar uma sequência") if solo else I18n.t("Mudar a sequência")).to_upper()
	_pick.title = I18n.t("Golpe") if solo else I18n.t("Em foco")
	var both := []
	for i in 2:
		both.append([i,_stage._fgt[i].short_name()])
	if solo:
		var families := []
		for id: String in Book.GROUPS:
			families.append([id,I18n.t(Book.GROUPS[id])])
		_show(_groups,families,_family)
		_show(_pick,_items.map(func(row: Array) -> Array: return [String(row[0]),I18n.t(row[1])]),String(_items[_selected][0]))
		_show(_actor,both,_side)
		_cover.set_value(_guard)
	else:
		var hits := []
		for i in _beats.size():
			hits.append([i,"%d. %s" % [i+1,String(FightEngine.STRIKE_NAMES.get(_beats[i].k,_beats[i].k)).trim_prefix("um ").trim_prefix("uma ").capitalize()]])
		_show(_pick,hits,_focus_hit)
		_show(_actor,both,int(first.side))
		_cover.set_value(not first.hit)
	_cover.visible = first.type == "golpe"
	_freeze.visible = _cover.visible
	_mark = -1.0
	if first.type == "golpe":
		_mark = FightStage2D._contact_time(first.k)
		var lead := String(FightStage2D.CONTACT[first.k][0]).begins_with("L")
		_info.text = I18n.t(Book.ZONES[first.z]) + ", " + (I18n.t("mão ou perna da frente") if lead else I18n.t("mão ou perna de trás"))
		if first.k == "jab_ombro":
			_info.text = I18n.t("Com o ombro da frente")
	else:
		var last: Dictionary = _beats.back()
		_info.text = I18n.t(Book.POSITIONS.get(last.g,"Clinch" if last.pos=="clinch" else "Em pé"))
		if _family=="fin":
			_info.text += ", " + (I18n.t("por cima") if last.top==_side else I18n.t("por baixo"))


func _start_again() -> void:
	_armed = false
	if _paused:
		_set_paused(false)
	# Recomeçar o treino não pode resolver em silêncio os golpes restantes.
	_stage._queue.clear()
	if _stage._act.get("type","") in ["golpe","gnp"]:
		_stage._act = {}
	_stage.skip()
	_beats = Book.sequence(_family,_items[_selected][0],_side,_guard) if _drill.is_empty() else Drill.beats(_drill,_side)
	_index = 0
	_position = 0.0
	_wait = 0.35
	_labels()
	_return_to_base()


func _send(beat: Dictionary) -> void:
	var copy := beat.duplicate(true)
	# Cada repetição começa com pernas e tronco descansados.
	copy.body = [0.,0.]
	copy.legs = [0.,0.]
	_stage.add_beat(copy)


func _return_to_base() -> void:
	if _stage.st.pos == "solto":
		return
	var exit := "solta" if _stage.st.pos=="clinch" else "levanta"
	_stage.add_beat(Book._event(exit,_side))


func _process(delta: float) -> void:
	if _paused or not is_visible_in_tree():
		return
	if _stage.idle():
		_wait -= delta
		if _wait <= 0.0:
			if _index == _beats.size():
				_index = 0
				_position = 0.0
				_wait = 0.36
				_return_to_base()
			elif not _drill.is_empty():
				# A fila completa permite que o palco encadeie o retorno e a defesa.
				for beat: Dictionary in _beats:
					_send(beat)
				_index = 1
				_wait = 0.75
			else:
				_send(_beats[_index])
				_index += 1
				_wait = 0.75 if _index == _beats.size() else 0.08
	var action := _stage._act
	var title := "Guarda" if _index == 0 else "Recuperação"
	if not action.is_empty():
		if not _drill.is_empty():
			_index = int(action.b.get("drill_step",_index))
		var p := float(action.p)
		if _index > 0:
			_position = (float(_index-1)+p)/_beats.size()
		if action.type=="golpe":
			# O palco emite o instante exato entre quadros a 30 ou 60 Hz.
			# A prioridade da tela deixa a malha terminar esse quadro antes da pausa.
			var mark := FightStage2D._contact_time(action.b.k)
			if _armed and _index==_focus_hit+1 and is_equal_approx(p,_mark):
				_armed = false
				_toggle()
			title = "Preparação" if p < mark-0.08 else ("Contato" if p<=mark+0.075 else "Retorno")
		else:
			title = PHASES.get(action.type,title)
	elif _index > 0:
		_position = float(_index)/_beats.size()
	_phase.text = (("%d. " % _index) if _index>0 and not _drill.is_empty() else "") + I18n.t(title)
	_bar.queue_redraw()


func _timeline() -> void:
	var area := _bar.size
	_bar.draw_rect(Rect2(Vector2.ZERO,area),UIColors.LINE)
	_bar.draw_rect(Rect2(0,0,area.x*_position,area.y),UIColors.L_RED)
	for i in range(1,_beats.size()):
		_bar.draw_rect(Rect2(area.x*i/_beats.size(),0,3,area.y),UIColors.BG)
	if _mark > 0.0:
		for i in _beats.size():
			var x := area.x * (i+FightStage2D._contact_time(_beats[i].k))/_beats.size()
			_bar.draw_rect(Rect2(x-2,0,4,area.y),UIColors.TEXT if i==_focus_hit else UIColors.DIM)
