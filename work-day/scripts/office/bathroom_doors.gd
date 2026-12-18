class_name BathroomDoors
extends Node3D
## Folhas articuladas; autorização/ocupação vêm da mesma reserva usada pela simulação.
## Ator só fecha enquanto ocupa a cabine. Não guarda imagem, posição persistida nem estado íntimo.

const OPEN := -PI * 0.48
const SPEED := 4.6
var hinges: Dictionary = {}
var _sim: OfficeSim
var _panel_mesh: BoxMesh
var _handle_mesh: BoxMesh


func build(l: OfficeLayout) -> void:
	_panel_mesh = BoxMesh.new()
	_panel_mesh.size = Vector3(1.22, 1.78, 0.038)
	_panel_mesh.material = Mats.painted(Color(0.86, 0.85, 0.81), 0.48)
	_handle_mesh = BoxMesh.new()
	_handle_mesh.size = Vector3(0.1, 0.025, 0.026)
	_handle_mesh.material = Mats.painted(Color(0.36, 0.39, 0.42), 0.31, 0.62)
	for slot: Dictionary in l.slots_by_tag("banheiro"):
		var f: Dictionary = l.furniture[slot["furn"]]
		var holder := Node3D.new()
		holder.name = "Cabine%d" % slot["i"]
		holder.transform = f["xf"] * Transform3D(Basis.IDENTITY, Vector3(-0.617, 0.0, 0.56))
		add_child(holder)
		var hinge := Node3D.new()
		holder.add_child(hinge)
		hinge.rotation.y = OPEN
		var panel := MeshInstance3D.new()
		panel.mesh = _panel_mesh
		panel.position = Vector3(0.61, 1.09, 0)
		hinge.add_child(panel)
		for side: float in [-1.0, 1.0]:
			var handle := MeshInstance3D.new()
			handle.mesh = _handle_mesh
			handle.position = Vector3(1.085, 1.05, side * 0.035)
			hinge.add_child(handle)
		hinges[slot["i"]] = hinge


func bind(sim: OfficeSim) -> void:
	_sim = sim


func _process(delta: float) -> void:
	if _sim == null:
		return
	for i: int in hinges:
		var h: Node3D = hinges[i]
		var angle := 0.0 if _sim.fixture_door_closed(i) else OPEN
		h.rotation.y = move_toward(h.rotation.y, angle, SPEED * delta)
