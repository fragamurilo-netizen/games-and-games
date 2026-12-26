extends RefCounted
## Forma do calçado no pé do atleta. O cabedal e a placa usam as mesmas
## articulações do pé, inclusive quando os dedos dobram na saída de pista.

# Mesmos índices do material shoe.gdshader.
enum Style { TRAINER, FIELD, TRACK, COURT, COMBAT, ROAD }
const AROUND := 8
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


static func model(kind: String) -> int:
	match kind:
		"futebol", "goleiro", "rugby", "hoquei", "beisebol", "cricket": return Style.FIELD
		"atletismo": return Style.TRACK
		"basquete", "volei", "raquete", "esgrima": return Style.COURT
		"boxe", "boxe_azul", "luta", "peso": return Style.COMBAT
		"ciclismo": return Style.ROAD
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
	for i in count:
		var p := pos[i]
		if p.x * side > 0.0:
			foot.append(i)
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
	var taper := 0.91 if field or track else (0.96 if style == Style.ROAD else 1.0)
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
			p += Vector3(nrm[i].x, 0, nrm[i].z) * smoothstep(0.070, 0.10, h) * 0.0025 * unit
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
			_stud(Vector3(x, 0, z), stud, unit, plate, field)


## Travas moldadas à placa de campo e pregos cônicos curtos na pista.
func _stud(center: Vector3, stud: Vector2, unit: float, plate: PackedInt32Array, field: bool) -> void:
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
	for k in 2:
		for j in AROUND:
			var arc := TAU * j / AROUND
			var outward := Vector3(cos(arc), 0, sin(arc))
			var v := center + outward * radius * (1.0 if k == 0 else (0.64 if field else 0.23))
			v.y = rise if k == 0 else 0.0
			pos.append(v)
			nrm.append((outward + Vector3.DOWN * (0.18 if k == 0 else 0.50)).normalized())
			bone.append_array(joint)
			weight.append_array(blend)
			color.append(Color.WHITE)
			uv.append(Vector2.ZERO)
			local.append_array([v.y / unit, stud.x, stud.y, 1.0])
	for j in AROUND:
		var a := start + j
		var b := start + (j + 1) % AROUND
		idx.append_array([a, a + AROUND, b, b, a + AROUND, b + AROUND])
	for j in range(1, AROUND - 1):
		var a := start + AROUND
		idx.append_array([a, a + j + 1, a + j])
