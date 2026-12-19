class_name DeskScreenFocus
extends Node3D
## Uma legenda 3D móvel e três materiais compartilhados; nunca há um SubViewport por mesa.

var _tag: Label3D
var _elapsed := 0.0
var _signature := ""


func _ready() -> void:
	_tag = Label3D.new()
	_tag.text = ""
	_tag.pixel_size = 0.0016
	_tag.font_size = 38
	_tag.outline_size = 3
	_tag.modulate = Color(0.7, 0.96, 0.92)
	_tag.shaded = false
	_tag.double_sided = false
	_tag.visible = false
	add_child(_tag)


func tick(dt: float, state: DeskInteractions, targets: Array, rig: CameraRig) -> void:
	_elapsed += dt
	if _elapsed < 0.25:
		return
	_elapsed = 0
	var selected: Dictionary = {}
	var distance := INF
	var player: Vector3 = state.pc.sim.boss["pos"]
	if not state.pc.sim.boss.get("offsite", false):
		for a: Dictionary in targets:
			if a["item"] != "" or not state.has_desk(a["desk"]) or not state.near(a["desk"]):
				continue
			if not rig.interaction_visible(a["position"]):
				continue
			var dst := player.distance_squared_to(a["position"])
			if dst < distance:
				selected = a
				distance = dst
	if selected.is_empty():
		clear()
		return
	var row := state.pc.screen_snapshot(selected["desk"])
	var status := int(row.get("state", 0))
	var place: Vector3 = selected["position"]
	var label := str(row.get("label", ""))
	var current := "%s/%s/%d/%s" % [row.get("actor", ""), str(place), status, label]
	if current == _signature:
		return
	_signature = current
	var local_basis: Basis = selected["basis"]
	var radii: Vector2 = selected["radii"]
	Mats.set_office_display_focus(place, local_basis, radii, status)
	_tag.text = label
	_tag.transform = Transform3D(local_basis, place + local_basis.y * (radii.y + 0.043) + local_basis.z * 0.017)
	_tag.visible = status != 0


func clear() -> void:
	if _signature == "":
		return
	_signature = ""
	Mats.set_office_display_focus(Vector3.ZERO, Basis.IDENTITY, Vector2.ZERO, 0)
	_tag.visible = false


func _exit_tree() -> void:
	Mats.set_office_display_focus(Vector3.ZERO, Basis.IDENTITY, Vector2.ZERO, 0)
