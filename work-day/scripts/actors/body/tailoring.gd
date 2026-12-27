extends RefCounted
## Acabamentos do MakeHuman. Mede a peça já vestida, para não depender de uma
## tabela de tamanhos e para manter o encaixe quando a pessoa muda no editor.

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")


static func shirt(o: MO, start: int, j: Dictionary, neck: Vector3, piece: Dictionary, style: Dictionary, tie: bool) -> void:
	if not piece.get("colarinho", false):
		return
	_collar(o, o, start, j, neck, piece, style)
	if not tie:
		buttons(o, o, start, j, neck, piece, style.col)


static func _collar(o: MO, garment: MO, start: int, j: Dictionary, neck: Vector3, piece: Dictionary, style: Dictionary) -> void:
	var h := float(j["H"])
	var polo := str(piece.get("gola", "")) == "polo"
	var col: Color = style["col"]
	var mat: int = style["mat"]
	var front := PackedInt32Array()
	for i in range(start, garment.verts.size()):
		var p := garment.verts[i]
		if absf(p.x) < h * 0.06 and p.z > neck.z and garment.norms[i].z > 0.15:
			front.append(i)
	# A dobra acompanha o pescoço. As pontas assentam no tecido à frente do peito.
	var radius := clampf(float(j["sh_x"]) * 0.38, h * 0.034, h * 0.047)
	# Folha dupla: pé da gola por dentro, vinco, folha de fora, borda virada e avesso. A ponta termina em curva e, na polo,
	# as duas abas se encontram no botão em vez de deixar o pescoço solto num vão.
	var rows: Array = []
	for n in 7:
		rows.append(PackedInt32Array())
	var thick := h * 0.0020
	var gap := 0.07 if polo else 0.20
	var slim := radius * (0.94 if polo else 1.0)
	const COLS := 44
	for k in COLS + 1:
		var angle := lerpf(gap, TAU - gap, k / float(COLS))
		var outward := Vector3(sin(angle), 0, cos(angle))
		var f := smoothstep(0.0, 1.0, outward.z)
		var y := neck.y + h * ((0.008 - f * 0.019) if polo else (0.023 - f * 0.032))
		var fold := Vector3(0, y, neck.z) + outward * slim
		# perto da abertura a borda sobe em arco: ponta arredondada, não bico de papel
		var away := minf(k, COLS - k) / float(COLS)
		var arc := sqrt(maxf(0.0, 1.0 - pow(1.0 - clampf(away / 0.034, 0.0, 1.0), 2.0)))
		var drop := lerpf(0.55, 1.0, arc)
		var tip := fold + outward * h * (0.009 + 0.009 * f) * lerpf(0.75, 1.0, arc)
		tip.y -= h * (0.023 + f * (0.012 if polo else 0.023)) * drop
		tip.x += signf(outward.x) * f * h * (0.011 if polo else 0.016)
		if f > 0.1:
			var chest := HumanBuilder._front_at(garment.verts, front, tip.y, tip.x, h)
			if chest.is_finite():
				tip.z = lerpf(tip.z, chest.z + 0.0035 * h, smoothstep(0.1, 0.7, f))
			var throat := HumanBuilder._front_at(garment.verts, front, y - 0.012 * h, fold.x, h)
			if throat.is_finite():
				fold.z = lerpf(fold.z, throat.z + 0.003 * h, f)
		var bw := [[Bn.PEITO, 0.65], [Bn.PESCOCO, 0.35]]
		var chest_bw := [[Bn.PEITO, 1.0]]
		var u := angle * radius
		# a folha arqueia sobre o vinco antes de cair no peito
		var belly := fold.lerp(tip, 0.5) + (outward + Vector3.UP * 0.6).normalized() * h * 0.0028
		var under := (outward * 0.8 + Vector3.UP * 0.6).normalized() * thick
		rows[0].append(o.add(fold - h * (outward * 0.006 + Vector3.UP * 0.024), -outward, col.darkened(0.13), mat, Vector2(u, -0.03), bw))
		rows[1].append(o.add(fold - outward * thick * 1.6 - Vector3.UP * thick * 0.6, Vector3.UP - outward * 0.8, col.darkened(0.05), mat, Vector2(u, -0.005), bw))
		rows[2].append(o.add(fold, outward + Vector3.UP, col.lightened(0.05), mat, Vector2(u, 0), bw))
		rows[3].append(o.add(belly, outward + Vector3.UP * 0.6, col.lightened(0.02), mat, Vector2(u, 0.025), [[Bn.PEITO, 0.85], [Bn.PESCOCO, 0.15]]))
		rows[4].append(o.add(tip, outward + Vector3.UP * 0.38, col, mat, Vector2(u, 0.05), chest_bw))
		rows[5].append(o.add(tip - under + Vector3.DOWN * thick * 0.4, Vector3.DOWN + outward * 0.5, col.darkened(0.10), mat, Vector2(u, 0.054), chest_bw))
		rows[6].append(o.add(fold.lerp(tip, 0.6) - under * 1.3, -outward + Vector3.DOWN, col.darkened(0.22), mat, Vector2(u, 0.03), chest_bw))
	o.grid(rows, false, false)


## CUSTOM1.r junta molde, estampa e os dois indicadores de acabamento.
## O segundo tom viaja nos 24 bits inteiros exatos de um float. Só o código
## do painel varia por ilha de UV, sem material nem chamada de desenho extra.
static func _dye(c: Color) -> float:
	return float((c.r8 << 16) | (c.g8 << 8) | c.b8)


static func finish_bottom(bottom: MO, j: Dictionary, style: Dictionary) -> void:
	if not style.pattern:
		return
	var trim := Color(8 * int(style.pattern), 0, _dye(style.col2), float(style.scale))
	for i in bottom.verts.size():
		var pt := bottom.verts[i]
		bottom.set_custom(i, Color(pt.x / 0.18, (j.waist - pt.y) / 1.7, pt.z / 1.7, 0), trim)


## Acabamento da malha vestida. Coordenadas em repouso mantêm costuras e
## pespontos presos à peça mesmo no cotovelo e na dobra da cintura.
static func finish_top(o: MO, top: MO, j: Dictionary, neck: Vector3, piece: Dictionary, lk: Dictionary, joints: Array) -> void:
	var h := float(j.H)
	var style: Dictionary = lk.top_style
	var polo := str(piece.gola) == "polo"
	var formal := str(piece.gola) in ["camisa", "v"]
	var jacket := str(piece.tecido) == "moletom"
	var long_sleeves := float(piece.manga) > 5.0
	var kind := 5 if jacket else (4 if str(piece.gola) == "v" else (3 if formal else (2 if polo else 1)))
	var has_pocket := str(piece.gola) == "camisa" or polo
	var blazer: bool = piece.gola == "lapela"
	if blazer:
		kind = 6
	var trim_code := kind + 8 * int(style.pattern) + 64 * int(long_sleeves) + 128 * int(has_pocket)
	var trim := Color(trim_code, 0, _dye(style.col2), float(style.scale))
	var tie: bool = blazer and "gravata" in lk.acc and not "gravata_borboleta" in lk.acc
	# No painel 7, o bit da manga indica a gravata da própria textura.
	var collar := Color(7 + 64 * int(tie), 0, _dye(lk.tie_col if tie else lk.shirt_col), 1.0)
	var cuff := float(j.shoulder)
	var hem := INF
	# O corte da manga curta pode ocorrer entre vértices. A distância
	# guardada pelo gerador também dá a altura exata do corte.
	for i in top.verts.size():
		var b := top.bones[i * 4]
		var y := top.verts[i].y
		if b in [Bn.BRACO_E, Bn.ANTEBRACO_E, Bn.MAO_E, Bn.BRACO_D, Bn.ANTEBRACO_D, Bn.MAO_D]:
			cuff = minf(cuff, maxf(y, y - top.uvs[i].y - 1.0))
		else:
			hem = minf(hem, y)
	var phase := float(lk.badge_code % 23) * 0.27
	var width := float(j.sh_x)
	for i in top.verts.size():
		var b := top.bones[i * 4]
		var pt := top.verts[i]
		var sleeve := b in [Bn.BRACO_E, Bn.ANTEBRACO_E, Bn.MAO_E, Bn.BRACO_D, Bn.ANTEBRACO_D, Bn.MAO_D]
		var edge := (pt.y - (cuff if sleeve else hem)) / h
		var drape := Vector3.ZERO
		if sleeve:
			var arm := Bn.BRACO_E if pt.x > 0 else Bn.BRACO_D
			var axis: Vector3 = joints[arm + 1] if long_sleeves else joints[arm]
			var end: Vector3 = joints[arm + 2] if long_sleeves else joints[arm + 1]
			var outward := pt - axis.lerp(end, clampf(inverse_lerp(axis.y, end.y, pt.y), 0.0, 1.0))
			outward.y = 0.0
			outward = outward.normalized()
			# Manga pregueada antes do punho e pequena dobra na bainha.
			var length := 0.031 if long_sleeves else 0.013
			var tuck := smoothstep(length - 0.005, length, edge) * (1.0 - smoothstep(length, length + 0.012, edge))
			var turn := 1.0 - smoothstep(length - 0.004, length + 0.002, edge)
			var pleat := sin(phase + pt.z * 47.0 + edge * 178.0) * smoothstep(length, length + 0.012, edge) * (1.0 - smoothstep(0.07, 0.115, edge))
			# As duas faces de um punho dobrado já se sobrepõem. Mantemos
			# a espessura também em corpos de braço estreito.
			drape += outward * h * (0.0015 * turn + 0.0014 * tuck + 0.0008 * pleat)
		else:
			# A folga concentra-se nas laterais e dobra sobre o cós, sem
			# deslocar o centro da peça onde ficam gravata e crachá.
			var side := smoothstep(width * 0.20, width * 0.73, absf(pt.x))
			var band := (pt.y - float(j.waist)) / h
			var fall := smoothstep(-0.04, 0.018, band) * (1.0 - smoothstep(0.04, 0.17, band))
			var fold := sin(band * 113.0 + absf(pt.x) * 25.0 + phase) * 0.0023
			var ease := float(piece.caimento) * (0.011 + 0.003 * sin(phase))
			drape = Vector3(pt.x, 0, pt.z).normalized() * h * side * fall * (fold + ease)
		top.verts[i] = pt + drape
		top.smooth[i] = 1
		var panel := Color(pt.x / width, (neck.y - pt.y) / h, pt.z / h, edge)
		var uv := top.uv2s[i]
		# Ilhas de UV da camisa e dos punhos do terno CC0. Mesmo quando
		# a gravata está desligada, a camisa tem sua própria cor.
		# A ilha do ombro passa em diagonal junto da camisa. O limite
		# acompanha a separação dos dois moldes em male_elegantsuit01.
		if blazer and uv.x > 0.328 and uv.x < 0.49 and (
				(uv.y < 0.19 and uv.x + 1.08 * uv.y < 0.569) or
				(uv.y >= 0.19 and (uv.x < 0.366 or (uv.x < 0.39 and uv.y > 0.32 and uv.y < 0.38)))):
			top.cols[i] = lk.shirt_col
			top.set_custom(i, panel, collar)
		else:
			trim.g = float(sleeve)
			top.set_custom(i, panel, trim)
	top.normals_from_tris()
	if polo:
		_collar(o, top, 0, j, neck, piece, style)
	if (formal or polo) and "gravata" not in lk.acc:
		buttons(o, top, 0, j, neck, piece, style.col)
	if blazer and not tie:
		buttons(o, top, 0, j, neck, {"botoes": 2, "inicio": 0.062, "fim": 0.102}, lk.shirt_col)
	if jacket:
		var col: Color = style.col
		# Costura da lapela e botões da peça com bolsos frontais.
		buttons(o, top, 0, j, neck, {"botoes": 4, "inicio": 0.132}, col.darkened(0.6))
	if long_sleeves and formal:
		for s: int in [-1, 1]:
			var side := Bn.ANTEBRACO_E if s > 0 else Bn.ANTEBRACO_D
			var outer := Vector3.ZERO
			for i in top.verts.size():
				var pt := top.verts[i]
				if top.bones[i * 4] != side or absf(pt.y - cuff - 0.017 * h) > 0.018 * h:
					continue
				if s * pt.x > s * outer.x:
					outer = pt
			if outer != Vector3.ZERO:
				var pos := Vector3(outer.x, cuff + 0.017 * h, outer.z)
				HumanBuilder._blob(o, pos, Vector3(0.0018, 0.0036, 0.0036) * h, lk.metal_col, Wear.M_METAL, [[side, 1.0]], 3, 8)


## Mede a borda superior da peça em doze direções. Inclui o lado mais
## baixo do cós para a camisa continuar por dentro quando a pessoa senta.
static func waist_height(trousers: MO, j: Dictionary) -> float:
	var edge := PackedFloat32Array()
	edge.resize(12)
	edge.fill(-INF)
	for p in trousers.verts:
		if p.y < float(j.crotch):
			continue
		var sector := floori((atan2(p.x, p.z) + PI) * 12 / TAU) % 12
		edge[sector] = maxf(edge[sector], p.y)
	var lowest := INF
	for y in edge:
		if is_finite(y):
			lowest = minf(lowest, y)
	return lowest


static func buttons(o: MO, shirt_mesh: MO, start: int, j: Dictionary, neck: Vector3, piece: Dictionary, col: Color) -> void:
	var front := PackedInt32Array()
	var h := float(j.H)
	var polo := str(piece.get("gola", "")) == "polo"
	for i in range(start, shirt_mesh.verts.size()):
		var p := shirt_mesh.verts[i]
		if absf(p.x) < h * 0.06 and p.z > neck.z and shirt_mesh.norms[i].z > 0.15:
			front.append(i)
	var count := int(piece.get("botoes", 5))
	var waist := float(j["waist"])
	var last := neck.y - 0.095 * h if polo else waist + 0.016 * h
	if piece.has("fim"):
		last = neck.y - float(piece.fim) * h
	for b in count:
		var y := lerpf(neck.y - h * float(piece.get("inicio", 0.076 if not polo else 0.05)), last, float(b) / maxi(1, count - 1))
		var point := HumanBuilder._front_at(shirt_mesh.verts, front, y, 0, h)
		if not point.is_finite():
			continue
		var blend := smoothstep(waist, float(j["chest"]), y)
		var bw := [[Bn.COLUNA, 1.0 - blend], [Bn.PEITO, blend]]
		var button := Vector3(0, y, point.z + h * 0.001)
		var rim := col.lerp(Color.IVORY, 0.18 if piece.has("inicio") else 0.61)
		HumanBuilder._blob(o, button, h * Vector3(0.0035, 0.0035, 0.0014), rim, Wear.M_RUBBER, bw, 3, 8)
		for side: int in [-1, 1]:
			HumanBuilder._box(o, button + h * Vector3(0.0009 * side, 0, 0.00134),
				h * Vector3(0.00042, 0.00048, 0.00013), col.darkened(0.56), Wear.M_CLOTH, bw)


## O couro segue a própria calça no shader, sem atravessá-la ao sentar.
static func buckle_on(o: MO, start: int, y: float, h: float, metal: Color) -> void:
	var front := PackedInt32Array()
	for i in range(start, o.verts.size()):
		if o.norms[i].z > 0.25:
			front.append(i)
	var point := HumanBuilder._front_at(o.verts, front, y, 0.0, h)
	if not point.is_finite():
		return
	var buckle := point + Vector3.BACK * h * 0.003
	var bw := [[Bn.RAIZ, 0.65], [Bn.COLUNA, 0.35]]
	var size := Vector3(0.016, 0.011, 0.002) * h
	for s: int in [-1, 1]:
		HumanBuilder._blob(o, buckle + Vector3.UP * s * size.y, Vector3(size.x, size.z, size.z), metal, Wear.M_METAL, bw, 3, 8)
		HumanBuilder._blob(o, buckle + Vector3.RIGHT * s * size.x, Vector3(size.z, size.y, size.z), metal, Wear.M_METAL, bw, 3, 8)


## Fecha o cós entre a borda da peça e a camisa. Cada extremidade herda
## os pesos exatos da calça para o acabamento acompanhar o quadril.
static func waistband(o: MO, trousers: MO, waist: float, h: float, lk: Dictionary) -> void:
	if not is_finite(waist):
		return
	var edges := {}
	var canonical := {}
	for t in range(0, trousers.idx.size(), 3):
		for n in 3:
			var a := trousers.idx[t + n]
			var b := trousers.idx[t + (n + 1) % 3]
			var pa := trousers.verts[a]
			var pb := trousers.verts[b]
			if minf(pa.y, pb.y) < waist - 0.025:
				continue
			# Costuras de UV duplicam vértices, mas não abrem a malha.
			a = canonical.get_or_add(pa, a)
			b = canonical.get_or_add(pb, b)
			var edge := Vector2i(mini(a, b), maxi(a, b))
			edges[edge] = int(edges.get(edge, 0)) + 1
	var start := o.verts.size()
	var belt := bool(lk.cinto)
	var mat := Wear.M_LEATHER if belt else int(lk.bottom_mat)
	var col := Color("39271d") if belt else (lk.bottom_style.col as Color).darkened(0.12)
	var rows := {}
	var front := -INF
	for edge: Vector2i in edges:
		if edges[edge] != 1:
			continue
		for i: int in [edge.x, edge.y]:
			if rows.has(i):
				continue
			var weights := []
			for k in 4:
				var w := trousers.weights[i * 4 + k]
				if w > 0.0:
					weights.append([trousers.bones[i * 4 + k], w])
			var p := trousers.verts[i]
			var side := Vector3(p.x, 0.0, p.z)
			var outward := side.normalized()
			var u := atan2(p.x, p.z) * 0.13
			var lip := p + outward * 0.003 + Vector3.UP * 0.002
			var height := h * (0.019 if belt else 0.012)
			var low := lip - Vector3.UP * height + outward * 0.006
			var lining := p - side * 0.42 - Vector3.UP * 0.009
			if absf(p.x) < 0.03 and p.z > 0:
				front = maxf(front, lip.y - height * 0.5)
			rows[i] = [
				o.add(low, outward, col, mat, Vector2(u, 0), weights),
				o.add(lip, outward + Vector3.UP, col, mat, Vector2(u, height), weights),
				o.add(lining, Vector3.UP, col.darkened(0.4), mat, Vector2(u, height + 0.044), weights)]
		var a: Array = rows[edge.x]
		var b: Array = rows[edge.y]
		for k in 2:
			o.tri(a[k], b[k], a[k + 1])
			o.tri(b[k], a[k + 1], b[k + 1])
	if belt and is_finite(front):
		buckle_on(o, start, front, h, lk.metal_col)
