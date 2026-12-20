class_name DeskScreenFocus
extends MultiMeshInstance3D
## Uma malha para o andar inteiro, no máximo três superfícies 2D. Cada tela
## visível tem uma região própria e mostra a atividade do dono da estação.
const Document = preload("res://scripts/computer/live_document.gd")
const SCREEN = preload("res://scripts/computer/live_screen.gdshader")
const SAMPLERS := ["desktop_full", "desktop_half", "desktop_small"]
const PERIODS := [0.066, 0.17, 0.50]
const COLUMNS := [2, 4, 8]
const FULL_WIDTH := 306.0
const HALF_WIDTH := 126.0
var _tag: Label3D
var _surface := ShaderMaterial.new()
var _sheets: Array[Sheet] = []
var _elapsed := 0.0
var _last_camera := Transform3D.IDENTITY
var _last_scale := 0.0
var _last_tag := false
var _frames := {}
var _snapshots := {}


class Sheet:
	var view: SubViewport
	var cells: Array[Document] = []
	var tier: int
	var columns := 0
	var length := 0
	var age := 0.0
	var redraws := 0
	var dirty := false

	func _init(level: int) -> void:
		tier = level

	func fit(host: DeskScreenFocus, count: int) -> void:
		if count == 0:
			length = 0
			return
		if view == null:
			view = SubViewport.new()
			view.disable_3d = true
			view.gui_disable_input = true
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			host.add_child(view, false, Node.INTERNAL_MODE_BACK)
			host._surface.set_shader_parameter(SAMPLERS[tier], view.get_texture())
		# Aumenta por blocos e conserva os controles para a próxima mudança
		# de câmera. Nem a rotação nem a saída de um NPC realocam a textura.
		if cells.size() < count:
			var capacity := nearest_po2(count)
			columns = mini(COLUMNS[tier], capacity)
			var tile := Document.SIZE / (1 << tier)
			view.size = Vector2i(columns * tile.x, ceili(capacity / float(columns)) * tile.y)
			while cells.size() < capacity:
				var doc := Document.new()
				doc.size = Document.SIZE
				doc.scale = Vector2.ONE / float(1 << tier)
				doc.clip_contents = true
				doc.mouse_filter = Control.MOUSE_FILTER_IGNORE
				doc.visible = false
				view.add_child(doc)
				cells.append(doc)
			for i in cells.size():
				cells[i].position = Vector2((i%columns)*tile.x, floori(i/float(columns))*tile.y)
			dirty = true
		if length != count:
			for i in cells.size():
				cells[i].visible = i < count
			length = count
			dirty = true

	func write(i: int, row: Dictionary, portal: Dictionary, stamp: String) -> Color:
		var doc := cells[i]
		# Uma troca de dono, de app ou de fase entra imediatamente. Ao longe,
		# os passos intermediários da digitação podem esperar meio segundo.
		var changed: bool = doc.get_meta("owner", "") != row.actor or doc.frame.get("layout") != row.frame.layout
		if changed or dirty or age >= PERIODS[tier] or doc.frame.get("auxiliary") != row.frame.auxiliary:
			doc.set_meta("owner", row.actor)
			if doc.refresh(row.frame, portal, stamp):
				dirty = true
		return Color(float(tier + 1), float(i % columns), floorf(i / float(columns)), 1.0)

	func finish() -> void:
		if length == 0:
			return
		if dirty:
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			redraws += 1
		if dirty or age >= PERIODS[tier]:
			age = 0.0
		dirty = false


func _ready() -> void:
	_surface.shader = SCREEN
	_surface.set_shader_parameter("desktop_size",Vector2(Document.SIZE))
	var face := QuadMesh.new()
	face.size = Vector2.ONE
	face.material = _surface
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = face
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in SAMPLERS.size():
		_sheets.append(Sheet.new(i))
	_tag = Label3D.new()
	_tag.pixel_size = 0.00072
	_tag.font_size = 38
	_tag.outline_size = 3
	_tag.modulate = Color(0.7, 0.96, 0.92)
	_tag.shaded = false
	_tag.double_sided = false
	_tag.visible = false
	add_child(_tag)


## Um monitor na borda pode continuar parcialmente visível, mesmo com seu
## centro fora do enquadramento. O teste de plano usa as duas semiarestas.
static func _pixels(cam: Camera3D, planes: Array[Plane], a: Dictionary) -> float:
	if cam == null:
		return FULL_WIDTH
	var center: Vector3 = a.position
	var b: Basis = a.basis
	var view := cam.global_basis.z if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else cam.global_position - center
	if b.z.dot(view) <= 0.0:
		return 0.0
	var x := b.x * float(a.radii.x)
	var y := b.y * float(a.radii.y)
	for plane: Plane in planes:
		if plane.distance_to(center) > absf(plane.normal.dot(x)) + absf(plane.normal.dot(y)):
			return 0.0
	# A altura preserva o detalhe quando a tela está em ângulo oblíquo.
	var w := cam.unproject_position(center+x).distance_to(cam.unproject_position(center-x))
	var h := cam.unproject_position(center+y).distance_to(cam.unproject_position(center-y))
	return maxf(w, h * 1.78)


func _visible_monitors(state: DeskInteractions, targets: Array, cam: Camera3D) -> Array[Dictionary]:
	var planes: Array[Plane] = []
	if cam:
		planes = cam.get_frustum()
	var seen := {}
	var screens: Array[Dictionary] = []
	for a: Dictionary in targets:
		if a.item != "" or not a.has("radii") or a.desk == DeskInteractions.OWN_DESK:
			continue
		# O segundo monitor continua auxiliar mesmo se o primeiro sair da câmera.
		var auxiliary := seen.has(a.desk)
		seen[a.desk] = true
		var pixels := _pixels(cam,planes,a)
		if pixels < 1.0:
			continue
		var key := _key(a.desk,auxiliary)
		if not _snapshots.has(key):
			_snapshots[key] = state.pc.screen_snapshot(a.desk, auxiliary)
		screens.append({"a":a,"pixels":pixels,"row":_snapshots[key],"key":key})
	return screens


func tick(dt: float, state: DeskInteractions, targets: Array, _rig: CameraRig, show_tag := true) -> void:
	var cam := get_viewport().get_camera_3d()
	var pose := cam.global_transform if cam != null else Transform3D.IDENTITY
	var zoom := (cam.size if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else cam.fov) if cam != null else 0.0
	# O movimento da câmera atualiza a geometria a cada quadro. Só uma
	# tela recém-enquadrada precisa consultar o computador antes de 66 ms.
	for sheet in _sheets:
		sheet.age += dt
	_elapsed += dt
	if _elapsed >= PERIODS[0] or not visible:
		_snapshots.clear()
		_elapsed = 0.0
	elif _last_camera == pose and zoom == _last_scale and show_tag == _last_tag:
		return
	_last_camera = pose
	_last_scale = zoom
	_last_tag = show_tag
	var monitors := _visible_monitors(state,targets,cam)
	# A prioridade muda ao girar a câmera. Conservando a ordem das mesas
	# dentro de cada faixa, isso não troca documentos nem redesenha o lote.
	var priority := monitors.duplicate()
	priority.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pixels > b.pixels)
	var counts := [0,0,0]
	_tag.visible = false
	for entry in priority:
		if not entry.row.has("frame"):
			continue
		# Se há muitas telas no mesmo plano, as maiores recebem os pixels
		# adicionais primeiro. Até a menor mantém seu documento real.
		var tier := 2
		if entry.pixels >= FULL_WIDTH and counts[0] < 4:
			tier = 0
		elif entry.pixels >= HALF_WIDTH and counts[1] < 12:
			tier = 1
		if show_tag and not _tag.visible and entry.pixels >= 165:
			var screen: Dictionary = entry.a
			var axes: Basis = screen.basis
			_tag.text = entry.row.label
			_tag.transform = Transform3D(axes,screen.position + axes.y * (screen.radii.y + 0.043) + axes.z * 0.017)
			_tag.visible = true
		entry.tier = tier
		counts[tier] += 1
	for i in _sheets.size():
		_sheets[i].fit(self,counts[i])
	if multimesh.instance_count < monitors.size():
		multimesh.instance_count = nearest_po2(monitors.size())
	multimesh.visible_instance_count = monitors.size()
	var stamp := state.pc.sim.clock_text()
	_frames.clear()
	var next_cell := [0,0,0]
	for i in monitors.size():
		var entry := monitors[i]
		var a: Dictionary = entry.a
		var b: Basis = a.basis
		var radius: Vector2 = a.radii
		var basis3 := b.scaled_local(Vector3(radius.x*2,radius.y*2,1.0))
		multimesh.set_instance_transform(i,Transform3D(basis3, a.position + b.z * 0.0013))
		var cell := Color(0,0,0,1)
		if entry.has("tier"):
			var sheet := _sheets[entry.tier]
			var index: int = next_cell[entry.tier]
			cell = sheet.write(index,entry.row,state.pc.work.portal,stamp)
			_frames[entry.key] = sheet.cells[index]
			next_cell[entry.tier] += 1
		multimesh.set_instance_custom_data(i,cell)
	for sheet in _sheets:
		sheet.finish()
	visible = true


static func _key(desk: String, auxiliary: bool) -> String:
	return desk + ("/aux" if auxiliary else "/main")


func document(desk: String, auxiliary := false) -> Document:
	return _frames.get(_key(desk,auxiliary))


func clear() -> void:
	_frames.clear()
	_snapshots.clear()
	_tag.hide()
	hide()


func _exit_tree() -> void:
	for key: String in SAMPLERS:
		_surface.set_shader_parameter(key,null)
