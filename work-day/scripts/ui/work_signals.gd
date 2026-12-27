extends Control
## Marcadores de entrega na vista da direção. A fase vem do documento, o
## avanço vem dos minutos que a pessoa realmente passou trabalhando.
const UI := preload("res://scripts/ui/office_theme.gd")
const LABEL := {"queued":"Na fila", "working":"Em produção", "review":"Revisar entrega", "revise":"Correções"}
const COLOR := {"queued":UI.PAPER, "working":UI.MINT, "review":UI.GOLD, "revise":UI.RED}
var game: Node
var _sim: OfficeSim
var _next := 0.0
var _files: Array[Dictionary] = []
var _points: Array[Dictionary] = []
var _clock := 0.0
var _reviews := -1
var priority := ""


func bind(host: Node) -> void:
	game = host
	_sim = host.sim
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.hud._root.add_child(self)
	game.hud._root.move_child(self, 0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _scan() -> void:
	_files.clear()
	priority = ""
	var waiting := 0
	for row: Dictionary in game.desk_state.pc.store.data.files:
		if row.get("kind") != "delivery" or not LABEL.has(row.status) or _sim.project_by_id(row.project).is_empty():
			continue
		var owner: Employee = _sim.by_id.get(row.owner)
		if not owner or owner.gone():
			continue
		if row.status == "review":
			priority = row.project
			waiting += 1
		_files.append(row)
	if _reviews == waiting:
		return
	_reviews = waiting
	var board: Button = game.hud.board
	board.add_theme_color_override("icon_normal_color", UI.INK if waiting else UI.GOLD)
	board.add_theme_stylebox_override("normal", UI.box(UI.GOLD if waiting else UI.LINE, 2, Color.TRANSPARENT, 4, 3))
	board.tooltip_text = "Projetos   ·   P" if not waiting else "Entregas para revisar   ·   %d   /   P" % waiting


func _process(dt: float) -> void:
	if game == null:
		return
	_clock += dt
	_next -= dt
	if _next <= 0:
		_next = 0.5
		_scan()
	var hud: Hud = game.hud
	var rig: CameraRig = game.rig
	var had_points := not _points.is_empty()
	_points.clear()
	if not _files.is_empty() and rig.is_management() and game._menu == null and not game.story.active and not rig.conversation.active and not game.lift.is_offsite() and not game.lift.blocks_world() and not hud.modal_open() and not _sim.day_over and not _sim.response.serving() and _sim.boss.task.is_empty() and game._desk_overlay == null and game._chat_overlay == null and game._editor == null and not game.structure_panel.is_open():
		for row in _files:
			var worker: Worker = game.workers.get(row.owner)
			if not worker or not worker.is_visible_in_tree() or worker.emp.status != "presente" or worker.emp.talking or worker.emp.ocupado_chefe or worker.selected or worker._bubble.visible:
				continue
			var pos := worker.global_position + Vector3.UP * (worker.head_h + 0.32)
			if rig.cam.is_position_behind(pos) or not rig.interaction_visible(pos):
				continue
			var place := rig.cam.unproject_position(pos)
			if place.y < 175 or place.y > size.y - 123 or place.x < 45 or place.x > size.x - 45 or hud.over_ui(place):
				continue
			if _points.any(func(q: Dictionary) -> bool: return place.distance_squared_to(q.place) < 56*56):
				continue
			var ratio := 1.0
			if row.status == "working":
				var duration := 8.0 if row.revision > 0 else 12.0
				ratio = clampf(1.0 - (float(row.finish) - worker.emp.trabalho_min_hoje) / duration, 0, 1)
			_points.append({"place":place, "project":row.project, "status":row.status, "progress":ratio,
				"hint":"%s   /   %s   ·   %s" % [worker.emp.apelido, LABEL[row.status], row.project_name]})
	if had_points or not _points.is_empty():
		queue_redraw()


func hit(p: Vector2) -> String:
	if is_visible_in_tree():
		for pt in _points:
			if p.distance_squared_to(pt.place) <= 28 * 28:
				return pt.project
	return ""


func _draw() -> void:
	for pt: Dictionary in _points:
		var c: Vector2 = pt.place
		var ink := UI.INK
		var tint: Color = COLOR[pt.status]
		var ready: bool = pt.status == "review"
		var hover := c.distance_squared_to(get_local_mouse_position()) <= 28 * 28
		if ready:
			draw_arc(c, 24.0 + 2.0*sin(_clock*4.0), 0, TAU, 36, Color(tint, 0.48), 2.0, true)
		draw_circle(c + Vector2(0,3), 20, Color("001111aa"), true, -1, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8,14),c + Vector2(8,14),c + Vector2(0,26)]), ink)
		draw_circle(c, 20, tint if ready or hover else ink, true, -1, true)
		draw_arc(c, 19, -PI/2, -PI/2+TAU*maxf(0.04,pt.progress), 36, tint, 3, true)
		var stroke := ink if ready or hover else tint
		if pt.status == "working":
			for i in 3:
				var h := 6 + i*5
				draw_rect(Rect2(c.x - 9+i*7,c.y+7-h,4,h),stroke)
		elif ready:
			draw_polyline(PackedVector2Array([c+Vector2(-9,0),c+Vector2(-2,7),c+Vector2(10,-7)]),stroke,4,true)
		elif pt.status == "revise":
			draw_arc(c, 8, -PI/2, PI, 18, stroke, 3, true)
			draw_colored_polygon(PackedVector2Array([c+Vector2(-7,-8),c+Vector2(1,-14),c+Vector2(1,-2)]),stroke)
		else:
			draw_circle(c, 10, stroke, false, 2, true)
			draw_polyline(PackedVector2Array([c+Vector2(0,-7),c,c+Vector2(6,3)]),stroke,2,true)
		if hover:
			var w := minf(500, UI.FACE.get_string_size(pt.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+22)
			var x := clampf(c.x-w*0.5,10,size.x-w-10)
			draw_rect(Rect2(x,c.y-63,w,32),ink)
			draw_string(UI.FACE,Vector2(x+10,c.y-41),pt.hint,HORIZONTAL_ALIGNMENT_LEFT,w-20,18,tint)
