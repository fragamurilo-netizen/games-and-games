extends RefCounted
## Forma do tênis no pé (veio do Podium, mesma base de corpo). O cabedal e a placa usam as mesmas
## articulações do pé, inclusive quando os dedos dobram na saída de pista.

# Mesmos índices do material reality_tenis.gdshader.
enum Style { TRAINER, FIELD, TRACK, COURT, COMBAT, ROAD, SKATE, DISTANCE, HOOPS, RIDING }
enum Part { UPPER, STUD, TONGUE, EYELET, CORD, STRAP, DIAL, BOW, TIP, EYESTAY, COUNTER, PULL }
const AROUND := 8
const ROWS := 6
const TURF := [
	Vector2(-0.17, 0.125), Vector2(0.17, 0.125), Vector2(-0.20, 0.255), Vector2(0.20, 0.255),
	Vector2(-0.26, 0.565), Vector2(0.26, 0.565), Vector2(-0.30, 0.710), Vector2(0.30, 0.710),
	Vector2(-0.22, 0.837), Vector2(0.22, 0.837), Vector2(-0.05, 0.902)]
const TRACK := [
	Vector2(-0.25, 0.605), Vector2(0.25, 0.605), Vector2(-0.30, 0.73),
	Vector2(0.30, 0.73), Vector2(-0.20, 0.845), Vector2(0.20, 0.845)]

var pos: PackedVector3Array
var nrm: PackedVector3Array
var idx: PackedInt32Array
var bone: PackedInt32Array
var weight: PackedFloat32Array
var color: PackedColorArray
var uv: PackedVector2Array
var local: PackedFloat32Array
var _bins: Array[PackedInt32Array] = []
var _lace_width := 0.00195
var _side := 1
var _unit := 1.0
var _axis := 0.0
var _width := 0.0
var _heel := 0.0
var _base := 0


static func model(kind: String) -> int:
	match kind:
		"futebol", "goleiro", "rugby", "hoquei", "beisebol", "cricket": return Style.FIELD
		"atletismo": return Style.TRACK
		"basquete": return Style.HOOPS
		"volei", "raquete", "esgrima": return Style.COURT
		"boxe", "boxe_azul", "luta", "peso": return Style.COMBAT
		"ciclismo": return Style.ROAD
		"skate": return Style.SKATE
		"fundo": return Style.DISTANCE
		"hipismo": return Style.RIDING
	return Style.TRAINER


func fit(surface: Dictionary, style: int) -> Dictionary:
	var a: Array = surface["arrays"]
	pos = a[Mesh.ARRAY_VERTEX]
	nrm = a[Mesh.ARRAY_NORMAL]
	idx = a[Mesh.ARRAY_INDEX]
	# Pesos e UV pertencem ao molde compartilhado por todo o elenco.
	bone = a[Mesh.ARRAY_BONES].duplicate()
	weight = a[Mesh.ARRAY_WEIGHTS].duplicate()
	color = a[Mesh.ARRAY_COLOR]
	uv = a[Mesh.ARRAY_TEX_UV].duplicate()
	local = a[Mesh.ARRAY_CUSTOM0]
	var count := pos.size()
	_base = idx.size()
	for sign_side: int in [-1, 1]:
		_last(count, sign_side, style)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_INDEX] = idx
	a[Mesh.ARRAY_BONES] = bone
	a[Mesh.ARRAY_WEIGHTS] = weight
	a[Mesh.ARRAY_COLOR] = color
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = local
	# O LOD de longe já contém só o calçado, sem as travas milimétricas.
	return surface


func _last(count: int, side: int, style: int) -> void:
	var lo := Vector3.ONE * INF
	var hi := -lo
	var foot := PackedInt32Array()
	var high := 0.0
	for i in count:
		var p := pos[i]
		if p.x * side > 0.0:
			foot.append(i)
			high = maxf(high, p.y)
			if p.y < 0.08:
				lo = lo.min(p)
				hi = hi.max(p)
	if foot.is_empty() or hi.z <= lo.z:
		return
	var length := hi.z - lo.z
	var unit := length / 0.285
	var width := hi.x - lo.x
	var axis := (lo.x + hi.x) * 0.5
	var heel := INF
	var ball := INF
	for i in foot:
		if pos[i].z < lo.z + 0.28 * length:
			heel = minf(heel, pos[i].y)
		elif pos[i].z > lo.z + 0.52 * length:
			ball = minf(ball, pos[i].y)
	var field := style == Style.FIELD
	var track := style == Style.TRACK
	var padded := style == Style.HOOPS or style == Style.SKATE
	# No meião de campo a borda entra sob a malha da canela. Na
	# meia curta, manter a orla acima da pele mesmo no apoio do pé.
	var inset := 0.0045 if style in [Style.FIELD, Style.HOOPS, Style.COURT] else 0.00145
	var taper := 0.91 if field or track else (0.96 if style in [Style.ROAD, Style.DISTANCE, Style.COMBAT] else 1.0)
	for i in foot:
		var p := pos[i]
		var t := (p.z - lo.z) / length
		var blend := smoothstep(0.28, 0.50, t)
		var sole := lerpf(heel, ball, blend)
		if field or track:
			sole += 0.008 * smoothstep(0.56, 0.90, t) * unit
		var h := (p.y - sole) / unit
		var lift := (0.010 if field else (0.006 * blend if track else 0.0)) * unit
		# A placa sobe para receber as travas. A base do calcanhar e
		# o antepé continuam tocando o mesmo plano das animações.
		var support := 1.0 - smoothstep(0.014, 0.099, h)
		p.y += (lift - sole) * support
		p.y = maxf(p.y, lift)
		p.x = lerpf(p.x, axis + (p.x - axis) * taper, 1.0 - smoothstep(0.047, 0.086, h))
		if h > 0.07:
			# Acima do tornozelo, comprimir a borda contra a panturrilha.
			# A malha tem o último anel a cerca de 4 cm do penúltimo.
			var cuff := 1.0 - smoothstep(0.009, 0.045, (high - p.y) / unit)
			var radial := Vector3(nrm[i].x, 0.0, nrm[i].z).normalized()
			# A sanfona da meia aperta só acima da borda acolchoada.
			var rib := 0.0 if style == Style.COMBAT else smoothstep(0.092, 0.129, h)
			p += radial * smoothstep(0.070, 0.10, h) * (0.0025 - inset * cuff - 0.0023 * rib) * unit
		if field:
			# Biqueira baixa com espaço para o hálux do lado interno.
			# O arco medial recua. A face externa apoia as mudanças de direção.
			var x := (p.x - axis) * side / (width * taper)
			var arch := smoothstep(0.18, 0.43, t) * (1.0 - smoothstep(0.43, 0.66, t))
			var tip := smoothstep(0.68, 1.0, t)
			var medial := 1.0 - smoothstep(-0.38, -0.08, x)
			p.x += side * unit * (0.004 * arch * medial - 0.004 * tip)
			p.y += unit * (0.0035 * arch * medial - 0.007 * tip * smoothstep(0.018, 0.044, h))
			var collar := (p.y - lift) / unit - 0.086 + 0.011 * smoothstep(0.065, 0.105, t * 0.285)
			var lip := 1.0 - smoothstep(0.001, 0.010, absf(collar + 0.005))
			var ridge := 1.0 - smoothstep(0.001, 0.007, absf((p.y - lift) / unit - 0.009))
			p += Vector3(nrm[i].x, 0, nrm[i].z) * unit * (0.003 * lip * (1.0 - smoothstep(0.32, 0.44, t)) + 0.0015 * ridge)
		else:
			# A entressola abre uma plataforma lateral de apoio. Na corrida
			# longa a espuma se projeta atrás e curva na ponta para a passada.
			var wall := Vector3(nrm[i].x, 0.0, nrm[i].z)
			var edge := 1.0 - smoothstep(0.011, 0.035, h)
			var collar := (1.0 - smoothstep(0.0, 0.024, absf(h - 0.090))) * (1.0 - smoothstep(0.30, 0.43, t))
			if padded:
				# Aba lateral da entressola para aterrissagens.
				var wing := smoothstep(0.43, 0.64, t) * (1.0 - smoothstep(0.67, 0.87, t))
				p += wall * unit * ((0.005 + 0.004 * wing) * edge + 0.004 * collar)
				p.y += 0.004 * unit * smoothstep(0.026, 0.055, h) * smoothstep(0.50, 0.75, t)
			elif style == Style.DISTANCE:
				p += wall * unit * (0.005 * edge + 0.0015 * collar)
				p.z -= 0.009 * unit * edge * (1.0 - smoothstep(0.0, 0.18, t))
				p.y += 0.009 * unit * smoothstep(0.76, 1.0, t)
			elif style == Style.COURT:
				p += wall * unit * (0.004 * edge + 0.002 * collar)
			elif track or style == Style.ROAD:
				p.y -= 0.005 * unit * smoothstep(0.021, 0.045, h) * smoothstep(0.45, 0.82, t)
		pos[i] = p
		local[4 * i] = (p.y - lift) / unit
		local[4 * i + 1] = (p.x - axis) * side / (width * taper)
		local[4 * i + 2] = t
	if field or track:
		var plate := PackedInt32Array()
		for i in foot:
			if pos[i].y < 0.03 * unit:
				plate.append(i)
		for stud: Vector2 in (TURF if field else TRACK):
			var x := axis + stud.x * side * width * taper
			var z := lo.z + stud.y * length
			_stud(Vector3(x, 0, z), stud, unit, plate, field, side)
	_side = side
	_unit = unit
	_axis = axis
	_width = width * taper
	_heel = lo.z
	_lace_width = 0.0031 if padded else (0.0016 if track else 0.0021)
	_index_upper()
	if style == Style.RIDING:
		# bota de montaria: couro liso, sem cadarço. O cano é peça à parte (Gear.botas).
		return
	_counter(style)
	if style == Style.ROAD:
		_straps()
	else:
		_laces(style)


## Travas moldadas à placa de campo e pregos cônicos curtos na pista.
func _stud(center: Vector3, stud: Vector2, unit: float, plate: PackedInt32Array, field: bool, side: int) -> void:
	var start := pos.size()
	# Copiar os pesos do ponto de apoio mantém a raiz da trava na placa
	# mesmo ao dobrar o pé. A placa mistura canela, tornozelo e dedos.
	var nearest := -1
	var distance := INF
	for i in plate:
		var d := pos[i].distance_squared_to(center)
		if d < distance:
			distance = d
			nearest = i
	if nearest < 0:
		return
	var joint := bone.slice(nearest * 4, nearest * 4 + 4)
	var blend := weight.slice(nearest * 4, nearest * 4 + 4)
	var radius := (0.0074 if field else 0.0045) * unit
	var rise := (0.020 if field else 0.015) * unit
	# A base alargada distribui a carga na placa. As travas externas são
	# lâminas inclinadas, as internas mais redondas para facilitar o giro.
	var blade := field and stud.x > 0.0
	var rings := 4 if field else 2
	for k in rings:
		var y := float([1.0, 0.57, 0.45, 0.0][k]) if field else (1.0 if k == 0 else 0.0)
		var r := float([1.48, 1.24, 0.96, 0.77][k]) if field else (1.0 if k == 0 else 0.23)
		for j in AROUND:
			var arc := TAU * j / AROUND
			var outward := Vector3(cos(arc), 0, sin(arc))
			var radial := outward
			if blade:
				var rotation := side * (-0.32 if stud.y < 0.50 else 0.46)
				radial = Vector3(outward.x * 0.67, 0, outward.z * 1.44).rotated(Vector3.UP, rotation)
				outward = Vector3(outward.x * 1.44, 0, outward.z * 0.67).rotated(Vector3.UP, rotation)
			var v := center + radial * radius * r
			v.y = rise * y
			pos.append(v)
			nrm.append((outward + Vector3.DOWN * (0.74 if field and k < 2 else 0.22)).normalized())
			bone.append_array(joint)
			weight.append_array(blend)
			color.append(Color.WHITE)
			uv.append(Vector2.ZERO)
			local.append_array([v.y / unit, stud.x, stud.y, 1.0])
	for k in rings - 1:
		_join(start + k * AROUND, AROUND)
	for j in range(1, AROUND - 1):
		var a := start + (rings - 1) * AROUND
		idx.append_array([a, a + j + 1, a + j])


## Costura duas seções de um tubo, ou duas fileiras da língua aberta.
func _join(first: int, size: int, closed := true) -> void:
	var reverse := (pos[first + size] - pos[first]).cross(pos[first + 1] - pos[first]).dot(nrm[first]) > 0.0
	for j in (size if closed else size - 1):
		var a := first + j
		var b := first + (j + 1) % size
		if reverse:
			idx.append_array([a, b, a + size, b, b + size, a + size])
		else:
			idx.append_array([a, a + size, b, b, a + size, b + size])


## No dorso do pé cada ponto é medido na malha já calçada pelo atleta.
## O molde varia com tornozelo, altura e largura, até entre os dois pés.
func _surface(x: float, t: float) -> Vector4:
	var origin := Vector3(_axis + _side * _width * x, 0.16 * _unit, _heel + t * 0.285 * _unit)
	var top := -INF
	var anchor := -1
	for j in _bins[clampi(int(t * 32.0), 0, 31)]:
		var a := idx[j]
		var b := idx[j + 1]
		var c := idx[j + 2]
		var cross: Variant = Geometry3D.ray_intersects_triangle(origin, Vector3.DOWN, pos[a], pos[b], pos[c])
		if cross == null or cross.y <= top:
			continue
		top = cross.y
		var hit: Vector3 = cross
		anchor = a if pos[a].distance_squared_to(hit) < pos[b].distance_squared_to(hit) else b
		if pos[c].distance_squared_to(hit) < pos[anchor].distance_squared_to(hit):
			anchor = c
	# Se o raio passar entre as duas abas do cabedal, interpolar a
	# altura dos vértices vizinhos em vez de perder a fileira inteira.
	if anchor < 0:
		var best := INF
		var sum := 0.0
		var total := 0.0
		for j in _bins[clampi(int(t * 32.0), 0, 31)]:
			var i := idx[j]
			var v := pos[i]
			var d := Vector2(origin.x - v.x, origin.z - v.z).length_squared()
			if d < best:
				best = d
				anchor = i
			var w := 1.0 / (0.000003 + d)
			sum += v.y * w * w
			total += w * w
		top = sum / maxf(total, 1e-8)
	return Vector4(origin.x, top, origin.z, anchor)


func _point(p: Vector3, normal: Vector3, ref: int, part: int, u: float, v: float) -> void:
	pos.append(p)
	nrm.append(normal.normalized())
	for k in 4:
		bone.append(bone[4 * ref + k])
		weight.append(weight[4 * ref + k])
	color.append(Color.WHITE)
	uv.append(Vector2(u, v))
	local.append_array([p.y / _unit, u, v, float(part)])


## Cada consulta ao cabedal testa só os triângulos da sua seção do pé.
func _index_upper() -> void:
	_bins.clear()
	_bins.resize(32)
	for j in range(0, _base, 3):
		var i := idx[j]
		if pos[i].x * _side <= 0.0 or pos[i].y < 0.022 * _unit:
			continue
		var a := local[4 * i + 2]
		var b := local[4 * idx[j + 1] + 2]
		var c := local[4 * idx[j + 2] + 2]
		var lo := maxi(10, int(minf(a, minf(b, c)) * 32.0))
		var hi := mini(25, int(maxf(a, maxf(b, c)) * 32.0))
		for k in range(lo, hi + 1):
			_bins[k].append(j)


## Sapatilha de ciclismo com duas presilhas e fecho de ajuste giratório.
func _straps() -> void:
	for t: float in [0.452, 0.565, 0.674]:
		var first := pos.size()
		for j in 5:
			var v := float(j) / 4.0
			for k in 13:
				var u := float(k) / 12.0
				var hit := _surface((u - 0.5) * 0.60, t + (v - 0.5) * 0.078 + 0.035 * (u - 0.5))
				if hit.w < 0.0:
					return
				var p := Vector3(hit.x, hit.y, hit.z)
				var up := nrm[int(hit.w)].lerp(Vector3.UP, 0.30)
				p.y += (0.0038 + 0.002 * sin(PI * v)) * _unit
				_point(p, up, int(hit.w), Part.STRAP, u, v)
			if j > 0:
				_join(first + 13 * (j - 1), 13, false)
	var pin := _surface(0.207, 0.465)
	if pin.w < 0.0:
		return
	var center := Vector3(pin.x, pin.y, pin.z)
	var ref := int(pin.w)
	var axis := nrm[ref].lerp(Vector3.UP, 0.2).normalized()
	var lateral := axis.cross(Vector3.BACK).normalized()
	var base := pos.size()
	for row in 4:
		var h := float([0.001, 0.007, 0.011, 0.0115][row])
		var radius := float([0.014, 0.013, 0.0105, 0.0001][row])
		for k in 20:
			var a := TAU * k / 20.0
			var radial := lateral * cos(a) + axis.cross(lateral) * sin(a)
			var p := center + _unit * (axis * h + radial * radius)
			_point(p, axis.lerp(radial, 1.0 - smoothstep(1, 3, row)), ref, Part.DIAL, k / 20.0, row / 3.0)
		if row > 0:
			_join(base + 20 * (row - 1), 20)


## A base do contraforte contorna o retropé. Usar a superfície já
## ajustada evita que a peça se solte em pés finos ou largos.
func _counter(style: int) -> void:
	var band: Array[PackedInt32Array] = []
	band.resize(10)
	for j in range(0, _base, 3):
		var p := pos[idx[j]]
		if p.x * _side <= 0.0 or p.z > _heel + _unit * 0.13:
			continue
		var h1 := pos[idx[j + 1]].y
		var h2 := pos[idx[j + 2]].y
		var low := maxi(0, floori(minf(p.y, minf(h1, h2)) * 100.0 / _unit))
		var high := mini(9, floori(maxf(p.y, maxf(h1, h2)) * 100.0 / _unit))
		for row in range(low, high + 1):
			band[row].append(j)
	var light := style in [Style.FIELD, Style.TRACK, Style.ROAD]
	var anchors := PackedVector4Array()
	var start := pos.size()
	var rail := Vector3(_axis, 0.0, _heel + 0.047 * _unit)
	const STEPS := 24
	const ROWS_HEEL := 6
	for row in ROWS_HEEL:
		var v := float(row) / (ROWS_HEEL - 1)
		for i in STEPS + 1:
			var u := 2.0 * i / STEPS - 1.0
			var axis := Vector3.FORWARD.rotated(Vector3.UP, u * 2.13)
			var upper := (0.057 if light else 0.068) - 0.023 * pow(absf(u), 2.8)
			var base_height := 0.032 if style in [Style.HOOPS, Style.DISTANCE] else 0.022
			var level := lerpf(base_height - 0.006 * u * u, upper, v)
			var origin := rail + (Vector3.UP * level + axis * 0.108) * _unit
			var distance := INF
			var hit := Vector3.ZERO
			var ref := -1
			for j in band[int(level * 100.0)]:
				var a := idx[j]
				var b := idx[j+1]
				var c := idx[j+2]
				var pt: Variant = Geometry3D.ray_intersects_triangle(origin, -axis, pos[a], pos[b], pos[c])
				if pt == null or origin.distance_squared_to(pt) >= distance:
					continue
				hit = pt
				distance = origin.distance_squared_to(hit)
				ref = a if pos[a].distance_squared_to(hit) < pos[b].distance_squared_to(hit) else b
				if pos[c].distance_squared_to(hit) < pos[ref].distance_squared_to(hit):
					ref = c
			if ref < 0:
				# Sem ponto de apoio, manter apenas o painel de material.
				return
			anchors.append(Vector4(hit.x, hit.y, hit.z, ref))
	for row in ROWS_HEEL:
		var v := float(row) / (ROWS_HEEL - 1)
		for i in STEPS + 1:
			var u := 2.0 * i / STEPS - 1.0
			var axis := Vector3.FORWARD.rotated(Vector3.UP, u * 2.13)
			var anchor := anchors[row * (STEPS + 1) + i]
			var hit := Vector3(anchor.x, anchor.y, anchor.z)
			var ref := int(anchor.w)
			var lip := sin(v * PI) * (1.0 - smoothstep(0.81, 1.0, absf(u)))
			var relief := (0.0020 if light else 0.0030) * lip + 0.00071
			var norm := axis.lerp(nrm[ref], 0.42).normalized()
			_point(hit + norm * relief * _unit, norm, ref, Part.COUNTER, u, v)
	for row in ROWS_HEEL - 1:
		_join(start + row * (STEPS + 1), STEPS + 1, false)
	if not style in [Style.HOOPS, Style.DISTANCE, Style.COURT, Style.TRAINER]:
		return
	# A fita dobra para dentro no topo e volta ao calcanhar.
	var root := start + 3 * (STEPS + 1) + STEPS / 2
	var begin := pos.size()
	for i in 13:
		var t := i / 12.0
		var lift := sin(PI * t)
		var anchor := pos[root].lerp(pos[root + 2 * (STEPS + 1)], t)
		var path := anchor + Vector3(0, 0.029 * lift, -0.014 * sin(TAU*t) * lift - 0.009 * lift) * _unit
		var normal := Vector3(0, 0.009 * PI * cos(PI*t) + 0.014 * TAU * cos(TAU*t) * lift + 0.014 * PI * sin(TAU*t)*cos(PI*t), 0.029 * PI * cos(PI*t) + 0.018).normalized()
		for col in 3:
			var x := col - 1.0
			_point(path + _unit * (Vector3.RIGHT * x * 0.006 + normal * 0.00055 * (1.0 - x*x)), normal, root, Part.PULL, x, t)
		if i > 0:
			_join(begin + 3 * (i - 1), 3, false)


## As duas vistas de reforço ficam costuradas sobre o cabedal. Cada
## fileira acompanha o peito do pé real, inclusive em pés mais estreitos.
func _eyestay(sign_side: int, style: int) -> void:
	var padded := style in [Style.HOOPS, Style.COMBAT, Style.SKATE]
	var first := pos.size()
	for j in 13:
		var v := j / 12.0
		var scallop := 0.5 - 0.5 * cos(TAU * j * 0.5)
		var edge := 0.116 if padded else (0.068 if style == Style.TRACK else 0.084)
		var radius := edge * (0.74 + 0.26 * scallop)
		for k in 5:
			var u := k / 4.0
			var x := (0.18 + (2.0 * u - 1.0) * radius) * sign_side
			var hit := _surface(x, 0.410 + 0.264 * v)
			if hit.w < 0.0:
				return
			var ref := int(hit.w)
			var up := nrm[ref].lerp(Vector3.UP, 0.29).normalized()
			var lip := 0.00024 + 0.00082 * sin(u * PI)
			var p := Vector3(hit.x, hit.y, hit.z) + up * _unit * lip
			_point(p, up, ref, Part.EYESTAY, u, v)
		if j > 0:
			_join(first + (j - 1) * 5, 5, false)


func _laces(style: int) -> void:
	_eyestay(-1, style)
	_eyestay(1, style)
	var rows: Array[PackedVector4Array] = []
	# Aba acolchoada que acompanha a curvatura entre os ilhoses.
	for j in ROWS + 2:
		var line := PackedVector4Array()
		for k in 7:
			var x := (k - 3) / 3.0
			var t := 0.432 + float(j - 1) * 0.044
			if j == 0:
				t += 0.018 + 0.009 * x * x
			var hit := _surface(x * 0.18, t)
			if hit.w < 0.0:
				return
			line.append(hit)
		rows.append(line)
	var start := pos.size()
	for j in rows.size():
		for k in 7:
			var sample: Vector4 = rows[j][k]
			var p := Vector3(sample.x, sample.y, sample.z)
			var x := (k - 3) / 3.0
			p.y += _unit * (0.0022 * (1.0 - x * x) - (0.003 if j == rows.size() - 1 else 0.0))
			_point(p, nrm[int(sample.w)].lerp(Vector3.UP, 0.38), int(sample.w), Part.TONGUE, x, float(j) / (rows.size() - 1))
		if j > 0:
			_join(start + 7 * (j - 1), 7, false)
	for j in range(1, ROWS + 1):
		_eyelet(rows[j][0])
		_eyelet(rows[j][6])
		if j != ROWS:
			_cord(rows[j], rows[j + 1], false)
			_cord(rows[j], rows[j + 1], true)
	_cord(rows[ROWS], rows[ROWS], false)
	_knot(rows[1][3])


func _eyelet(hit: Vector4) -> void:
	var center := Vector3(hit.x, hit.y, hit.z)
	var ref := int(hit.w)
	var up := nrm[ref].lerp(Vector3.UP, 0.26).normalized()
	var tangent := up.cross(Vector3.BACK).normalized()
	var start := pos.size()
	for i in 3:
		var u := float(i) * 0.5
		var radius := (0.0048 - 0.0035 * u) * _unit
		for k in AROUND:
			var t := TAU * k / AROUND
			var out := tangent * cos(t) + up.cross(tangent) * sin(t)
			var p := center + out * radius + up * _unit * (0.00252 if i == 1 else 0.00081)
			_point(p, up + out * (1.0 - 2.0 * u), ref, Part.EYELET, u, float(k) / AROUND)
		if i > 0:
			_join(start + (i - 1) * AROUND, AROUND)


## Cadarço achatado, seis lados. Um ramo passa por cima do outro
## na interseção e as pontas entram nos ilhoses.
func _cord(from: PackedVector4Array, to: PackedVector4Array, over: bool) -> void:
	var path := PackedVector3Array()
	var refs := PackedInt32Array()
	for i in 7:
		var a := from[i]
		var b := to[i]
		var u := float(i) / 6.0
		var sample := a.lerp(b, 1.0 - u if over else u)
		var h := sin(u * PI)
		var p := Vector3(sample.x, sample.y, sample.z)
		p.y += (0.0010 + h * (0.0064 if over else 0.0038)) * _unit
		path.append(p)
		refs.append(int(from[i].w) if (i < 3) != over else int(to[i].w))
	_strand(path, refs)


## Nó duplo baixo, rente à língua. Os dois ramos de cada alça se prendem no mesmo nó.
func _knot(pin: Vector4) -> void:
	for side: int in [-1, 1]:
		var path := PackedVector3Array()
		var refs := PackedInt32Array()
		for i in 21:
			var t := TAU * i / 20.0
			var x := (1.0 - cos(t)) * 0.146 * side
			var z := 0.437 + 0.031 * sin(t) + x * 0.039
			var sample := _surface(x, z)
			if sample.w < 0.0:
				return
			var h := 0.010 + 0.0012 * side + 0.003 * sin(t) - absf(x) * 0.004
			path.append(Vector3(sample.x, sample.y + h * _unit, sample.z))
			refs.append(int(sample.w))
		var group := (0 if _side == 1 else 4) + (1 if side == 1 else 0)
		_strand(path, refs, Vector3.UP, group)
		# Ponteiras assimétricas soltas sobre o cabedal, sem vínculo
		# com o cruzamento abaixo. O nó continua preso à língua.
		path.clear()
		refs.clear()
		for i in 13:
			var u := i / 12.0
			var x := side * (0.290 * u + 0.041 * sin(u * PI * 1.8))
			var z := 0.437 + u * (0.148 + 0.012 * side)
			var sample := _surface(x, z)
			if sample.w < 0.0:
				return
			var h := 0.010 + 0.003 * sin(PI * u) - 0.003 * u
			path.append(Vector3(sample.x, sample.y + h * _unit, sample.z))
			refs.append(int(sample.w))
		_strand(path, refs, Vector3.UP, group + 2)
	var knot := Vector3(pin.x, pin.y + 0.010 * _unit, pin.z + 0.0014 * _unit)
	var loop := PackedVector3Array()
	var pins := PackedInt32Array()
	for i in 11:
		var arc := TAU * i / 10.0
		loop.append(knot + Vector3(0.0, cos(arc), sin(arc)) * 0.0039 * _unit)
		pins.append(int(pin.w))
	_strand(loop, pins, Vector3.RIGHT)


func _strand(path: PackedVector3Array, refs: PackedInt32Array, axis := Vector3.UP, group := -1) -> void:
	var start := pos.size()
	var tip := group >= 0 and group % 4 >= 2
	var part := Part.TIP if tip else (Part.BOW if group >= 0 else Part.CORD)
	if group >= 0:
		# Os ramos soltos passam sobre o relevo dos ilhoses. Suavizar
		# os desníveis da língua sem deslocar o nó ou as ponteiras.
		for pass_i in 3:
			var prev := path[0]
			for i in range(1, path.size() - 1):
				var p := path[i]
				path[i].y = 0.50 * p.y + 0.25 * (prev.y + path[i + 1].y)
				prev = p
	for i in path.size():
		var u := float(i) / (path.size() - 1)
		var welt := smoothstep(0.72, 0.83, u) if tip else 0.0
		var width := lerpf(_lace_width, 0.00136, welt)
		var along := (path[mini(path.size() - 1, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var across := along.cross(axis).normalized()
		var up := across.cross(along)
		var ref := refs[i]
		for j in 6:
			var arc := TAU * j / 6.0
			var p := path[i] + (across * cos(arc) * width + up * sin(arc) * (0.0012 + 0.00016 * welt)) * _unit
			_point(p, across * cos(arc) + up * 1.4 * sin(arc), ref, part, u, j / 6.0)
			if group >= 0:
				local[local.size() - 3] = float(group)
		if i > 0:
			_join(start + 6 * (i - 1), 6)
	if tip:
		var cap := pos.size() - 6
		for j in range(1, 5):
			idx.append_array([cap, cap + j + 1, cap + j])
