extends BaseScreen
## Demonstrações da TV. Cada par vive fora da carreira. Ao repetir,
## conserva o palco e volta para a guarda por uma ação de saída.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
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
var _category: Button
var _pick: Button
var _actor: Button
var _cover: Button
var _camera: Button
var _view: Button
var _speed_btn: Button
var _pause_btn: Button
var _count: Label
var _phase: Label
var _info: Label
var _bar: Control
var _freeze: Button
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
	show_top = false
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
	var column := reset()
	column.add_theme_constant_override("separation",0)
	var portrait := UILayout.viewport.x < 980 or UILayout.viewport.x < UILayout.viewport.y
	var h := UIKit.hbox(18)
	h.add_child(Kit.button(I18n.t("Voltar"),UIManager.back))
	h.add_child(Kit.fitted(I18n.t("Ensaio" if _from_tape else "Técnicas").to_upper(),38))
	if not portrait:
		h.add_child(Kit.line("CAGEPULSE  TV",19,Kit.MUTED,false,1))
	var combine := Kit.button("Combinar",_edit_chain,"",true)
	combine.name = "Combinar"
	h.add_child(combine)
	column.add_child(Kit.panel(UIKit.margin(h,20,10,20,10),Color("#0D0E11")))
	var body: BoxContainer = UIKit.vbox(0) if portrait else UIKit.hbox(0)
	column.add_child(body)
	body.size_flags_vertical = Kit.WIDE
	var left := UIKit.vbox(0)
	left.size_flags_vertical = Kit.WIDE
	left.size_flags_horizontal = Kit.WIDE
	body.add_child(left)
	_arena = PanelContainer.new()
	_arena.add_theme_stylebox_override(&"panel",Kit.surface(Kit.INK))
	_arena.size_flags_vertical = Kit.WIDE
	_arena.custom_minimum_size.y = 414 if portrait else 246
	left.add_child(_arena)
	_bar = Control.new()
	_bar.custom_minimum_size.y = 10
	_bar.draw.connect(_timeline)
	left.add_child(_bar)
	var playback := UIKit.hbox(8)
	_pause_btn = Kit.button("",_toggle,"",true)
	_pause_btn.custom_minimum_size.x = 118
	playback.add_child(_pause_btn)
	_speed_btn = Kit.button("",_faster)
	playback.add_child(_speed_btn)
	playback.add_child(Kit.button(I18n.t("Repetir"),_start_again))
	_phase = Kit.fitted("",23)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	playback.add_child(_phase)
	left.add_child(Kit.panel(UIKit.margin(playback,14,14,14,14),Kit.INK))
	var right := UIKit.vbox(10)
	var rail := Kit.panel(right,Kit.PANEL,20)
	if not portrait:
		rail.custom_minimum_size.x = clampf(UILayout.viewport.x*0.31,372,514)
	body.add_child(rail)
	var section := UIKit.hbox(12)
	section.add_child(Kit.strip(Kit.RED,6,22))
	section.add_child(Kit.fitted(I18n.t("Repertório").to_upper(),24))
	_count = Kit.line("",19,Kit.MUTED,false)
	section.add_child(_count)
	right.add_child(section)
	_category = PickSheet.button("",_pick_group)
	right.add_child(_category)
	_pick = PickSheet.button("",_pick_technique,true)
	right.add_child(_pick)
	_info = Kit.fitted("",23,Kit.WHITE)
	right.add_child(_info)
	var browse := UIKit.hbox(8)
	for d in [-1,1]:
		var btn := Kit.button(I18n.t("Anterior") if d==-1 else I18n.t("Próxima"),_step_by.bind(d))
		btn.size_flags_horizontal = Kit.WIDE
		browse.add_child(btn)
	right.add_child(browse)
	right.add_child(Kit.strip(Kit.RULE))
	_actor = Kit.button("",_switch_actor)
	right.add_child(_actor)
	_cover = Kit.button("",_switch_cover)
	right.add_child(_cover)
	var views := UIKit.hbox(8)
	_view = Kit.button("",_switch_view)
	_view.disabled = AppSettings.no_rigs
	_view.visible = not AppSettings.only_3d()
	_camera = Kit.button("",_switch_angle)
	_camera.size_flags_horizontal = Kit.WIDE
	views.add_child(_view)
	views.add_child(_camera)
	right.add_child(views)
	_freeze = Kit.button(I18n.t("Parar no contato"),_pause_on_contact,"",true)
	right.add_child(_freeze)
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


func _pick_group() -> void:
	if not _drill.is_empty():
		_single()
		_start_again()
		return
	var groups := []
	for id: String in Book.GROUPS:
		groups.append([id, I18n.t(Book.GROUPS[id])+"   ·   "+str(Book.items(id).size())])
	PickSheet.open("Técnicas",groups,_family,_change_group)


func _change_group(id: String) -> void:
	_single()
	_family = id
	_items = Book.items(id)
	_selected = 0
	_start_again()


func _pick_technique() -> void:
	if not _drill.is_empty():
		_edit_chain()
		return
	var entries := []
	for row: Array in _items:
		entries.append([row[0],row[1]])
	var column := UIKit.vbox(UITokens.S2)
	column.add_child(UIKit.section_header(I18n.t(Book.GROUPS[_family])))
	var grid := PickSheet.grid(entries,_items[_selected][0],func(k: String):
		UIManager.close_modal()
		_choose(k), 2 if UILayout.is_landscape() else 1)
	for option: Button in grid.get_children():
		option.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(grid)
	UIManager.show_modal(column,true)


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


func _switch_angle() -> void:
	_angle = (_angle+1)%ANGLES.size()
	(_display as FightView3D).archive_camera(_angle)
	_labels()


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


func _faster() -> void:
	_speed = (_speed+1)%SPEED.size()
	_labels()


func _toggle() -> void:
	_set_paused(not _paused)
	_labels()


func _set_paused(on: bool) -> void:
	_paused = on
	if _display is FightView3D:
		(_display as FightView3D).play_motion(not _paused)
	_display.process_mode = Node.PROCESS_MODE_DISABLED if _paused else Node.PROCESS_MODE_INHERIT


func _caption(button: Button, label: String) -> void:
	button.text = label.to_upper()
	button.accessibility_name = label


func _labels() -> void:
	_stage.time_scale = AppSettings.FIGHT_MOTION[0]*float(SPEED[_speed])
	_caption(_speed_btn,str(SPEED[_speed]).replace(".",",")+"×")
	_caption(_pause_btn,I18n.t("Retomar") if _paused else I18n.t("Pausar"))
	_caption(_category,I18n.t(Book.GROUPS[_family]))
	_caption(_pick,I18n.t(_items[_selected][1]))
	_count.text = "%02d / %02d" % [_selected+1,_items.size()]
	var fighter: Fighter = _stage._fgt[_side]
	_caption(_actor,I18n.t("Ataca")+"  ·  "+fighter.short_name())
	_actor.clip_text = true
	_caption(_cover,I18n.t("Bloqueio") if _guard else I18n.t("Golpe limpo"))
	_caption(_view,"Ver 2D" if _spatial else "Ver 3D")
	_caption(_camera,I18n.t("Câmera")+"  ·  "+I18n.t(ANGLES[_angle]))
	_camera.visible = _spatial
	_view.size_flags_horizontal = Control.SIZE_FILL if _spatial else Kit.WIDE
	_caption(_freeze, I18n.t("Cancelar pausa") if _armed else I18n.t("Parar no contato"))
	var first: Dictionary = _beats[_focus_hit]
	if not _drill.is_empty():
		_caption(_category,"Voltar ao repertório")
		_caption(_pick,String(FightEngine.STRIKE_NAMES.get(first.k,first.k)).trim_prefix("um ").trim_prefix("uma "))
		_count.text = "%02d / %02d" % [_focus_hit+1,_beats.size()]
		_caption(_actor,"Ataca  ·  "+_stage._fgt[first.side].short_name())
		_caption(_cover,"Golpe limpo" if first.hit else "Bloqueio")
		_caption(_freeze,"Cancelar pausa" if _armed else "Parar no %dº contato" % (_focus_hit+1))
	_cover.visible = first.type == "golpe"
	_freeze.visible = _cover.visible
	_mark = -1.0
	if first.type == "golpe":
		_mark = FightStage2D._contact_time(first.k)
		var lead := String(FightStage2D.CONTACT[first.k][0]).begins_with("L")
		_info.text = I18n.t(Book.ZONES[first.z]) + "   /   " + (I18n.t("Frente") if lead else I18n.t("Trás"))
		if first.k == "jab_ombro":
			_info.text = I18n.t("Ombro") + "   /   " + I18n.t("Frente")
	else:
		var last: Dictionary = _beats.back()
		_info.text = I18n.t(Book.POSITIONS.get(last.g,"Clinch" if last.pos=="clinch" else "Em pé"))
		if _family=="fin":
			_info.text += "   /   " + (I18n.t("Por cima") if last.top==_side else I18n.t("Por baixo"))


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
	_phase.text = (("%02d   /   " % _index) if _index>0 and not _drill.is_empty() else "") + I18n.t(title).to_upper()
	_bar.queue_redraw()


func _timeline() -> void:
	var area := _bar.size
	_bar.draw_rect(Rect2(Vector2.ZERO,area),Kit.RULE)
	_bar.draw_rect(Rect2(0,0,area.x*_position,area.y),Kit.RED)
	for i in range(1,_beats.size()):
		_bar.draw_rect(Rect2(area.x*i/_beats.size(),0,3,area.y),Kit.INK)
	if _mark > 0.0:
		for i in _beats.size():
			var x := area.x * (i+FightStage2D._contact_time(_beats[i].k))/_beats.size()
			_bar.draw_rect(Rect2(x-2,0,4,area.y),Kit.WHITE if i==_focus_hit else Kit.MUTED)
