class_name DeskScreenFocus
extends MultiMeshInstance3D
## Um lote para todos os monitores. Só a estação autorizada mais próxima
## recebe uma superfície 2D, redesenhada apenas quando muda a simulação.
const Document = preload("res://scripts/computer/live_document.gd")
const SCREEN = preload("res://scripts/computer/live_screen.gdshader")
var _tag: Label3D
var _elapsed := 0.0
var _signature := ""
var _surface := ShaderMaterial.new()
var _view: SubViewport
var _document: Document


func _ready() -> void:
	_surface.shader = SCREEN
	var face := QuadMesh.new()
	face.size = Vector2.ONE
	face.material = _surface
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = face
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tag = Label3D.new()
	_tag.text = ""
	_tag.pixel_size = 0.00084
	_tag.font_size = 38
	_tag.outline_size = 3
	_tag.modulate = Color(0.7, 0.96, 0.92)
	_tag.shaded = false
	_tag.double_sided = false
	_tag.visible = false
	add_child(_tag)


func _show_detail(state: DeskInteractions, row: Dictionary) -> void:
	if _view == null:
		_view = SubViewport.new()
		_view.size = Document.SIZE
		_view.disable_3d = true
		_view.gui_disable_input = true
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view, false, Node.INTERNAL_MODE_BACK)
		_document = Document.new()
		_document.size = Document.SIZE
		_view.add_child(_document)
		_surface.set_shader_parameter("detail", _view.get_texture())
	if _document.refresh(row.frame, state.pc.work.portal, state.pc.sim.clock_text()):
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func tick(dt: float, state: DeskInteractions, targets: Array, rig: CameraRig) -> void:
	_elapsed += dt
	if _elapsed < 0.083:
		return
	_elapsed = 0
	var selected: Dictionary = {}
	var distance := INF
	var player: Vector3 = state.pc.sim.boss.pos
	var monitors: Array[Dictionary] = []
	for a: Dictionary in targets:
		if a.item != "" or not a.has("radii"):
			continue
		if a.desk != DeskInteractions.OWN_DESK:
			monitors.append(a)
		if not state.has_desk(a.desk) or not state.near(a.desk) or not rig.interaction_visible(a.position):
			continue
		var dst := player.distance_squared_to(a.position)
		if dst < distance:
			selected = a
			distance = dst
	var row := {} if selected.is_empty() else state.pc.screen_snapshot(selected.desk)
	var detailed := row.has("frame")
	if detailed:
		_show_detail(state,row)
	_surface.set_shader_parameter("authorized", detailed)
	if multimesh.instance_count != monitors.size():
		multimesh.instance_count = monitors.size()
	var frames := {}
	for i in monitors.size():
		var a := monitors[i]
		if not frames.has(a.desk):
			frames[a.desk] = state.pc.work.screen_frame(state.owner(a.desk))
		var f: Dictionary = frames[a.desk]
		var radius: Vector2 = a.radii
		var b: Basis = a.basis
		var basis3 := b.scaled_local(Vector3(radius.x*2,radius.y*2,1.0))
		var transform3 := Transform3D(basis3, a.position + b.z * 0.0013)
		multimesh.set_instance_transform(i,transform3)
		var focus := 0.0
		if a == selected:
			focus = 2.0 if detailed else 1.0
		multimesh.set_instance_custom_data(i,Color(float(f.mode),float(f.get("clock",0.0)),float(f.get("progress",0.0)),focus))
	visible = true
	if selected.is_empty():
		_forget()
		return
	var status := int(row.get("state", 0))
	var place: Vector3 = selected.position
	var label := str(row.get("label", ""))
	var current := "%s/%s/%d/%s" % [row.get("actor", ""), str(place), status, label]
	if current == _signature:
		return
	_signature = current
	var b: Basis = selected.basis
	var radii: Vector2 = selected.radii
	Mats.set_office_display_focus(place, b, radii, status)
	_tag.text = label
	_tag.transform = Transform3D(b, place + b.y * (radii.y + 0.043) + b.z * 0.017)
	_tag.visible = status != 0


func _forget() -> void:
	if _signature == "":
		return
	_signature = ""
	Mats.set_office_display_focus(Vector3.ZERO, Basis.IDENTITY, Vector2.ZERO, 0)
	_tag.visible = false


func clear() -> void:
	_forget()
	_surface.set_shader_parameter("authorized", false)
	hide()


func _exit_tree() -> void:
	_surface.set_shader_parameter("detail", null)
	Mats.set_office_display_focus(Vector3.ZERO, Basis.IDENTITY, Vector2.ZERO, 0)
