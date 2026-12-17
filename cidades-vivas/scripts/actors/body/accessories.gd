extends RefCounted
## Armações e chaveiro na mesma superfície da roupa. Os tubos têm três níveis
## de detalhe e usam só os ossos existentes: nada novo para atualizar por quadro.

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const Cage = preload("res://scripts/actors/body/body_cage.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")


## Os detalhes vêm de uma sequência separada da genética e das rotinas.
## Peças escolhidas à mão e estampas de uniforme têm prioridade.
static func dress(p: Dictionary, lk: Dictionary) -> void:
	var frame := "nenhum"
	var color := "#221f20"
	var pattern: Variant = "liso"
	if p.has("morador_id") and not p.has("semente_visual"):
		var catalog: Dictionary = DB.looks.get("detalhes", {})
		var r := RandomNumberGenerator.new()
		r.seed = Anatomy._seed_of(p) ^ 0x64b2afb7
		var age := float(p.get("idade", 30))
		var chance := (0.17 + 0.29 * smoothstep(42.0, 68.0, age)) * smoothstep(3.0, 10.0, age)
		var use_frame := r.randf() < chance
		var model := _pick(r, catalog, "armacoes", "retangular")
		frame = model if use_frame else "nenhum"
		color = _pick(r, catalog, "cores_armacao", color)
		if not p.get("uniforme", false) and r.randf() < 0.46 and p.get("blusa", "") in ["camiseta", "regata", "camisa_polo", "camisa", "blusa_social"]:
			pattern = {"tipo": _pick(r, catalog, "estampas", "liso"), "cor2": _pick(r, catalog, "acentos", "#e6e2da"), "escala": r.randf_range(0.78, 1.48)}
	lk["frame"] = p.get("oculos", frame)
	lk["frame_color"] = Color.html(str(p.get("cor_armacao", color)))
	lk["print"] = p.get("estampa_blusa", pattern)


static func _pick(r: RandomNumberGenerator, catalog: Dictionary, key: String, fallback: String) -> String:
	var values: Array = catalog.get(key, [])
	return fallback if values.is_empty() else str(values[r.randi_range(0, values.size() - 1)])


static func glasses(o: MO, head: Dictionary, lk: Dictionary) -> void:
	var model: String = lk["frame"]
	if model not in ["retangular", "redondo", "gatinho"]:
		return
	var q: Dictionary = head["q"]
	var ex: float = q["ex"]
	var ey: float = q["ey"]
	var width := ex - 0.043 * float(q["nw"])
	var depth := 0.433 + 0.5 * float(q["nbr"])
	var rise := 0.022 if model == "gatinho" else 0.0
	var height := 0.093 if model == "redondo" else 0.071
	var radius := (0.005 if model == "redondo" else 0.008) * float(q["hh"])
	var temple := Head._side_x(head["grid"], head["rows"], ey) + 0.015
	var ear := (float(q["y_br"]) + float(q["y_sn"])) * 0.5 + 0.39 * float(q["ear_h"])
	var bw := [[Bn.CABECA, 1.0]]
	var color: Color = lk["frame_color"]
	var mat := Wear.M_METAL if model == "redondo" else Wear.M_RUBBER
	var bridge := PackedVector3Array()
	for s: int in [-1, 1]:
		var rim := PackedVector3Array()
		for i in 24:
			var t := float(i) * TAU / 24
			var c := cos(t)
			var v := sin(t)
			if model != "redondo":
				c = signf(c) * pow(absf(c), 0.62)
				v = signf(v) * pow(absf(v), 0.62)
			var x := ex + c * width
			var y := ey + v * height - 0.009 + rise * maxf(c, 0.0)
			rim.append(Head.to_body(q, Vector3(s * x, y, depth - 0.045 * smoothstep(0.04, 0.26, x))))
		_tube(o, rim, true, Vector3.BACK, radius, color, mat, bw)
		bridge.append(rim[12])
		# A haste sai do aro, abre até a têmpora e se curva atrás da orelha.
		var arm := PackedVector3Array([rim[0]])
		for p: Vector3 in [Vector3(temple * 0.91, ey, depth - 0.055), Vector3(temple, ey, 0.30),
				Vector3(temple, ear, 0.04), Vector3(temple, ear, -0.065), Vector3(temple, ear - 0.055, -0.115)]:
			arm.append(Head.to_body(q, Vector3(p.x * s, p.y, p.z)))
		_tube(o, arm, false, Vector3.UP, radius, color, mat, bw)
	var span := PackedVector3Array([bridge[0]])
	for k in range(1, 4):
		var t := k * 0.25
		span.append(bridge[0].lerp(bridge[1], t) + Vector3.UP * 0.006 * sin(PI * t))
	span.append(bridge[1])
	_tube(o, span, false, Vector3.BACK, radius, color, mat, bw)


## Modelo da ficha 01 de Maré Alta. O anel fica preso no cós; a ponta acompanha
## parte da passada da coxa direita. Sem passador, a chave fica guardada.
static func opener(o: MO, j: Dictionary, pos: PackedVector3Array, normals: PackedVector3Array, bottom: Dictionary) -> void:
	if not bottom.get("bolsos", false):
		return
	var waist := roundf((float(bottom.get("cos", 1.85)) - 0.25) * 4.0) / 4.0
	var ring := Cage.row(Cage.FAM_T, 0, waist)
	if ring.is_empty():
		return
	var fam: PackedFloat32Array = Cage.topo()["fam"]
	var best := ring[0]
	for i in ring:
		if absf(fam[i * 9 + 2] + 0.89) < absf(fam[best * 9 + 2] + 0.89):
			best = i
	var center := pos[best] + Vector3(normals[best].x, 0.0, normals[best].z).normalized() * 0.012 * float(j["H"])
	var brass := Color.html("#c39a5b")
	var steel := Color.html("#b5b4aa")
	var root := [[Bn.RAIZ, 0.85], [Bn.COLUNA, 0.15]]
	var loose := [[Bn.RAIZ, 0.75], [Bn.COXA_D, 0.25]]
	# Anel comum, cabeça da chave e corpo vazado do abridor.
	_loop(o, center, Vector2(0.012, 0.013), steel, root)
	var key := center + Vector3(0.009, -0.017, 0.003)
	_loop(o, key, Vector2(0.008, 0.009), brass, loose)
	Wear._box(o, key + Vector3(0, -0.023, 0), Vector3(0.003, 0.016, 0.0016), brass, Wear.M_METAL, loose)
	for k in 3:
		Wear._box(o, key + Vector3(0.004, -0.025 - k * 0.005, 0), Vector3(0.002, 0.0015, 0.0015), brass, Wear.M_METAL, loose)
	var cap := center + Vector3(-0.009, -0.059, 0)
	Wear._box(o, cap + Vector3(0, 0.031, 0), Vector3(0.005, 0.02, 0.002), steel, Wear.M_METAL, loose)
	_loop(o, cap, Vector2(0.012, 0.014), steel, loose)
	Wear._box(o, cap + Vector3(0, -0.01, 0), Vector3(0.009, 0.003, 0.002), steel, Wear.M_METAL, loose)


static func _loop(o: MO, center: Vector3, size: Vector2, color: Color, bw: Array) -> void:
	var pts := PackedVector3Array()
	for i in 16:
		var t := i * TAU / 16.0
		pts.append(center + Vector3(cos(t) * size.x, sin(t) * size.y, 0))
	_tube(o, pts, true, Vector3.BACK, 0.0018, color, Wear.M_METAL, bw)


static func _tube(o: MO, path: PackedVector3Array, close: bool, axis: Vector3, radius: float, color: Color, mat: int, bw: Array) -> void:
	var rows: Array = []
	var n := path.size()
	for i in n:
		var a := (i + n - 1) % n if close else maxi(i - 1, 0)
		var b := (i + 1) % n if close else mini(i + 1, n - 1)
		var t := (path[b] - path[a]).normalized()
		var u := t.cross(axis).normalized()
		var v := t.cross(u)
		var row := PackedInt32Array()
		# Divisível por 4: a grade passa de 12 a 6 e 3 lados nos LODs.
		for k in 12:
			var angle := k * TAU / 12.0
			var normal := u * cos(angle) + v * sin(angle)
			var p := path[i] + radius * normal
			row.append(o.add(p, normal, color, mat, Vector2(p.x, p.y), bw))
		rows.append(row)
	if close:
		rows.append(rows[0])
	o.grid_fast(rows, true)
