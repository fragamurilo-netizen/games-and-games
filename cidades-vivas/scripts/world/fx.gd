class_name Fx
extends Node3D
## Efeitos rápidos: rastro de tiro e clarão do cano.

var _items: Array = []            # [{node, t, life}]


func shot(from: Vector3, to: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	im.surface_add_vertex(from)
	im.surface_add_vertex(to)
	im.surface_end()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_items.append({"node": mi, "t": 0.0, "life": 0.08, "mat": mat})
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 4.0
	l.omni_range = 5.0
	l.position = from
	add_child(l)
	_items.append({"node": l, "t": 0.0, "life": 0.06})


func _process(delta: float) -> void:
	var keep: Array = []
	for it: Dictionary in _items:
		it["t"] = float(it["t"]) + delta
		if float(it["t"]) >= float(it["life"]):
			(it["node"] as Node).queue_free()
		else:
			if it.has("mat"):
				(it["mat"] as StandardMaterial3D).albedo_color.a = 1.0 - float(it["t"]) / float(it["life"])
			keep.append(it)
	_items = keep
