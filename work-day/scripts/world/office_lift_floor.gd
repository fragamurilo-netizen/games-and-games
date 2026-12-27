class_name OfficeLiftFloor
extends Node3D
## Andar visitável: geometria e planta próprias, mas sem um segundo OfficeSim da empresa.

var layout: OfficeLayout
var gate := Vector3.ZERO
var facing := Vector3.BACK


func build(parking: bool) -> void:
	var size_ := Vector2i(24, 17) if parking else Vector2i(16, 12)
	var room := "P" if parking else "R"
	var rows: Array = []
	for j in size_.y:
		rows.append(room.repeat(size_.x))
	var room_name := "Estacionamento" if parking else "Recepção do prédio"
	var floor_material := "concreto" if parking else "marmore_travertino"
	var room_ := {"nome": room_name, "piso": floor_material, "parede": "concreto" if parking else "parede_clara"}
	var furniture: Array = []
	if not parking:
		furniture = [{"m": "balcao_recepcao", "p": [11.4, 3.1], "id": "recepcao_predio", "r": 0}, {"m": "planta_alta", "p": [1.2, 8.2]}, {"m": "planta_alta", "p": [14.7, 8.0]}]
	layout = OfficeLayout.new()
	layout.build({"planta": rows, "salas": {room: room_}, "pe_direito": 3.15, "sem_janela": [room] if parking else [], "moveis": furniture})
	gate = Vector3(3.55 if parking else 3.20, 0.0, 2.12)
	var geometry := OfficeBuilder.new()
	geometry.name = "Geometria"
	add_child(geometry)
	geometry.layout = layout
	geometry.ctx = {"identity": {}, "altura": layout.height, "empresa_nome": room_name, "andar": 1}
	geometry._floors()
	geometry._walls()
	geometry._furniture()
	var mb := MeshBatch.new()
	var metal := Mats.surface("metal_preto")
	var signs := Mats.surface({"p":"liso", "a":"#efb23c", "e":0.24, "ec":"#d8a342"})
	# Pé direito aberto na câmera gerencial; o volume real é delimitado por paredes de perímetro.
	for i in range(2, size_.x, 5):
		mb.box(Transform3D(Basis.IDENTITY, Vector3(i, layout.height - 0.08, size_.y / 2.0)), Vector3(3.35, 0.10, 0.34), metal)
		var light := OmniLight3D.new()
		light.position = Vector3(i, layout.height - 0.36, size_.y / 2.0)
		light.light_color = Color(0.88, 0.93, 1.0) if parking else Color(1.0, 0.94, 0.85)
		light.light_energy = 1.15
		light.omni_range = 10.2
		add_child(light)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(i, layout.height - 0.135, size_.y / 2.0)), Vector3(3.1, 0.018, 0.20), Mats.surface({"p":"liso","a":"#f6f6ee","e":1.3,"ec":"#e9ecf6"}))
	var direction_mark := "P  •  ESTACIONAMENTO" if parking else "1  •  RECEPÇÃO"
	_sign(direction_mark, Vector3(size_.x * 0.53, 2.28, 0.10))
	_sign("ELEVADOR", gate + Vector3(0.0, 2.44, 0.08))
	if parking:
		var stripe := Mats.surface({"p":"liso","a":"#d6d7d1","r":0.70})
		for side_z: float in [4.5, 15.25]:
			for x in range(7, 23, 3):
				mb.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.016, side_z)), Vector3(0.047, 0.015, 3.15), stripe)
				mb.box(Transform3D(Basis.IDENTITY, Vector3(x + 1.45, 0.016, side_z + 1.53)), Vector3(2.90, 0.015, 0.047), stripe)
		for i in 7:
			mb.box(Transform3D(Basis.IDENTITY, Vector3(3.5 + i * 2.65, 0.018, 9.62)), Vector3(1.15, 0.022, 0.08), signs)
		for i in [6, 13, 20]:
			for z: float in [5.9, 13.8]:
				var p := Vector3(i, 0.0, z)
				mb.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.5), Vector3(0.48, 3.0, 0.48), metal)
				mb.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.83), Vector3(0.50, 0.25, 0.50), signs)
				layout._block_rect(Transform3D(Basis.IDENTITY, p), Rect2(-0.24, -0.24, 0.48, 0.48))
		_sign("FAIXA DE PEDESTRES", Vector3(1.1, 1.9, 9.10))
	else:
		var wood := Mats.surface("nogueira_movel")
		for x: float in [4.9, 7.1, 9.3]:
			var p := Vector3(x, 0.0, 10.0)
			mb.rbox(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.46), Vector3(1.60, 0.16, 0.68), 0.06, wood)
			for off: float in [-0.63, 0.63]:
				mb.box(Transform3D(Basis.IDENTITY, p + Vector3(off, 0.19, 0)), Vector3(0.065, 0.38, 0.60), metal)
			layout._block_rect(Transform3D(Basis.IDENTITY, p), Rect2(-0.80, -0.34, 1.60, 0.68))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	add_child(mi)


func _sign(title: String, p: Vector3) -> void:
	var n := Label3D.new()
	n.text = title
	n.position = p
	n.font_size = 32
	n.pixel_size = 0.007
	n.outline_size = 6
	n.modulate = Color(0.91, 0.86, 0.67)
	add_child(n)
