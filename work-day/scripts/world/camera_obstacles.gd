extends RefCounted
## A estrutura é agrupada em lotes sem corpos físicos. Os volumes de uso dos
## móveis dão a altura e a largura, inclusive em plantas giradas. Calculado
## uma vez por andar. As folgas são para o plano próximo da Camera3D.


static func append(layout: OfficeLayout, out: Array[AABB], pillars: Array[AABB], padding: float) -> void:
	for f: Dictionary in layout.furniture:
		var xf: Transform3D = f.xf
		var spec: Dictionary = DB.objects.get(f.recipe, {})
		var dims: Array = spec.get("caixa", [0.7, 1.0, 0.7])
		var w := float(dims[0])
		var h := float(dims[1])
		var d := float(dims[2])
		var y := float(spec.get("altura", 0.5 * h))
		match f.forma:
			"coluna":
				# A receita descreve o miolo, sem o ripado.
				var pillar := xf * AABB(Vector3(-0.285, 0, -0.285), Vector3(0.57, layout.height, 0.57))
				pillars.append(pillar)
				out.append(pillar.grow(padding))
				continue
			"estacao", "baia", "mesa_diretor":
				# Entre o teclado e a pessoa há espaço livre acima do tampo.
				var back := AABB(Vector3(-w * 0.5, 0.75, -0.45), Vector3(w, h - 0.75, 0.30))
				out.append((xf * back).grow(padding))
				h = 0.76
				if f.forma == "baia":
					for side: float in [-1, 1]:
						var panel := AABB(Vector3(side * 0.595 - 0.0175, 0.75, -0.43), Vector3(0.035, 0.5, 0.74))
						out.append((xf * panel).grow(padding))
			"tv_parede", "quadro_parede", "logo_parede", "quadro_branco", "luminaria_pendente":
				if f.forma == "luminaria_pendente":
					y = layout.height - 0.75
				var box := AABB(Vector3(-w * 0.5, y - h * 0.5, -0.03), Vector3(w, h, d))
				out.append((xf * box).grow(padding))
				continue
			_:
				h = minf(layout.height, y + 0.5 * h)
		for rec: Array in f.def.get("bloqueia", []):
			var box := AABB(Vector3(rec[0], 0.0, rec[1]), Vector3(rec[2] - rec[0], h, rec[3] - rec[1]))
			out.append((xf * box).grow(padding))
	# Os painéis do salão avançam um pouco mais que a parede de vidro.
	if layout.data.has("identidade"):
		var spec: Dictionary = DB._read("office_identity.json", {}).get(layout.data.identidade, {})
		for piece: Array in spec.get("partitions", []):
			var first := Vector3(piece[1] - piece[3] * 0.5, 0, piece[2])
			var faces_south := layout.room_at(first) == "O"
			var deep: bool = piece[0] in ["garden", "library"]
			var depth := 0.245 if deep else 0.18
			first.z -= 0.0 if faces_south else depth
			first.y = 1.05 if piece[0] in ["voice", "prints"] else 0.0
			out.append(AABB(first, Vector3(piece[3], 1.05 if deep else 2.54 - first.y, depth)).grow(padding))
