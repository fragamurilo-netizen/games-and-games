extends RefCounted
## Adereços originais das pistas, gerados só para a etapa atual. Escala em metros.
## Não substituem a mobília da cidade, nem ocupam o catálogo geral de objetos.


static func create(kind: String) -> Node3D:
	var prop := Node3D.new()
	var batch := MeshBatch.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.84
	# Uma superfície para o adereço inteiro; etiqueta 3D é o único extra.
	var put := func(at: Vector3, size: Vector3, tint: String, yaw: float = 0.0) -> void:
		var color := Color.html(tint)
		var xf := Transform3D(Basis(Vector3.UP, yaw), at)
		var bevel := minf(minf(size.x, size.y), size.z) * 0.15
		if bevel >= 0.002:
			batch.rbox(xf, size, bevel, mat, color, 2)
		else:
			batch.box(xf, size, mat, color)
	match kind:
		"monitor":
			put.call(Vector3(0, 0.78, 0), Vector3(0.86, 0.035, 0.52), "#634c3e")
			put.call(Vector3(0, 1.035, 0.01), Vector3(0.51, 0.32, 0.055), "#161f23")
			put.call(Vector3(0, 1.035, 0.042), Vector3(0.46, 0.275, 0.009), "#486e70")
			put.call(Vector3(0, 0.85, 0.0), Vector3(0.12, 0.08, 0.11), "#161f23")
			put.call(Vector3(0, 0.82, 0.18), Vector3(0.32, 0.025, 0.12), "#252628")
			_tag(prop, "Peixe de sexta", Vector3(0, 1.08, 0.056), 0.0014)
			_tag(prop, "Reflexo: etiqueta BAZAR 08", Vector3(0, 1.0, 0.056), 0.0008)
		"chave":
			put.call(Vector3(0, 0.86, 0), Vector3(0.18, 0.009, 0.13), "#b78956")
			put.call(Vector3(0, 0.88, 0.02), Vector3(0.091, 0.006, 0.014), "#d1b66f")
			put.call(Vector3(-0.043, 0.88, 0.02), Vector3(0.031, 0.006, 0.032), "#d1b66f")
		"arquivo":
			put.call(Vector3(0, 0.42, 0), Vector3(0.54, 0.79, 0.42), "#4d5351")
			for y: float in [0.24, 0.64]:
				put.call(Vector3(0, y, 0.213), Vector3(0.46, 0.29, 0.016), "#6a726e")
				put.call(Vector3(0, y + 0.07, 0.23), Vector3(0.13, 0.028, 0.025), "#a5a69b")
				put.call(Vector3(-0.17, y + 0.075, 0.231), Vector3(0.04, 0.04, 0.01), "#292b2b")
		"caderno":
			put.call(Vector3(0, 0.91, 0.00), Vector3(0.25, 0.027, 0.33), "#6d5637")
			put.call(Vector3(0, 0.925, 0.0), Vector3(0.23, 0.005, 0.30), "#aaa192")
			for i in 7:
				put.call(Vector3(0, 0.929, -0.105 + 0.033 * i), Vector3(0.185, 0.003, 0.0016), "#736b58")
		"rede":
			for i in range(-4, 5):
				for s: int in [-1, 1]:
					put.call(Vector3(i * 0.079, 0.046, 0), Vector3(0.008, 0.008, 0.88), "#b08246", deg_to_rad(s * 26.0))
			put.call(Vector3(0, 0.055, 0.39), Vector3(1.01, 0.026, 0.024), "#6f4b2d")
			put.call(Vector3(0, 0.055, -0.39), Vector3(1.01, 0.026, 0.024), "#6f4b2d")
		"registro":
			put.call(Vector3(0, 0.86, 0), Vector3(0.31, 0.025, 0.37), "#654e37")
			put.call(Vector3(0, 0.875, 0), Vector3(0.27, 0.006, 0.33), "#d0c5ac")
			put.call(Vector3(0, 0.881, -0.128), Vector3(0.17, 0.012, 0.025), "#434c4d")
			for i in 8:
				put.call(Vector3(0, 0.88, -0.079 + 0.028 * i), Vector3(0.19, 0.002, 0.002), "#8e8167")
		"gravador":
			put.call(Vector3(0, 0.90, 0), Vector3(0.37, 0.05, 0.29), "#222d32")
			put.call(Vector3(0, 0.93, -0.018), Vector3(0.27, 0.007, 0.19), "#355256")
			put.call(Vector3(0.083, 0.931, 0.10), Vector3(0.052, 0.009, 0.022), "#a13c30")
			_tag(prop, "Áudio · 1104", Vector3(0, 0.95, 0.16), 0.0013)
		"conteiner":
			put.call(Vector3(0, 0.78, -0.2), Vector3(2.25, 1.55, 1.20), "#61433c")
			for i in 15:
				put.call(Vector3(-1.04 + 0.149 * i, 0.79, 0.408), Vector3(0.059, 1.49, 0.027), "#865950")
			put.call(Vector3(0.0, 0.77, 0.438), Vector3(0.031, 1.25, 0.022), "#959185")
			_tag(prop, "14", Vector3(0.71, 1.22, 0.447), 0.0047)
	if not batch.is_empty():
		var n := MeshInstance3D.new()
		n.mesh = batch.commit()
		n.name = "Malha"
		prop.add_child(n)
	return prop


static func _tag(root: Node3D, text: String, at: Vector3, scale: float) -> void:
	var tag := Label3D.new()
	tag.text = text
	tag.pixel_size = scale
	tag.font_size = 18
	tag.outline_size = 3
	root.add_child(tag)
	tag.position = at
