class_name Steps
extends RefCounted
## Busca de movimento para quem corre em campo e quadra: em vez de repetir um ciclo, procura no acervo gravado
## (assets/animacoes/passos.*, gerado por tools/content/gerar_passos.py) o trecho em que o corpo real fez o que o jogo
## pede agora: arrancar, frear, virar, andar de lado, recuar. Compara por onde o corpo passa no próximo meio segundo,
## para onde ele olha e como os pés estão. Todo trecho vale também espelhado (índices de `count` em diante).

const FPS := 30.0
const CELL := 0.42                 # lado da célula (alturas de quadril) do ponto em que o corpo estará em 1/3 s
const PER_CELL := 90               # candidatos por célula: o resto é parecido demais
const TAIL := 5                    # quadros finais de cada tomada em que não se entra
## Pesos: caminho, frente, lugar dos pés, embalo dos pés.
const W_PATH := 1.15
const W_FACE := 1.0
const W_FEET := 0.62
const W_VEL := 0.42

static var count := 0
static var _q: Array[Quaternion] = []
static var _hip := PackedVector3Array()
static var stat := PackedVector4Array()          # velocidade local (x, z), apoio esquerdo, apoio direito
static var _end := PackedInt32Array()            # último quadro da tomada de cada quadro
static var _f0 := PackedVector4Array()           # caminho em 1/6 e 1/3 s
static var _f1 := PackedVector4Array()           # caminho em 1/2 s e frente
static var _f2 := PackedVector4Array()           # pés
static var _f3 := PackedVector4Array()           # embalo dos pés
static var _s0 := Vector4.ONE
static var _s1 := Vector4.ONE
static var _cells: Dictionary = {}


static func load_all() -> void:
	if count > 0:
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animacoes/passos.json"))
	var raw := FileAccess.get_file_as_bytes("res://assets/animacoes/passos.bin").to_float32_array()
	var n := int(d["quadros"])
	_q.resize(n * 21)
	for i in n * 21:
		_q[i] = Quaternion(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3]).normalized()
	var o := n * 84
	_hip.resize(n)
	for i in n:
		_hip[i] = Vector3(raw[o + i * 3], raw[o + i * 3 + 1], raw[o + i * 3 + 2])
	o += n * 3
	var sd: Array = d["desvio"]
	# desvio comum a cada grupo, para frente e lado pesarem igual
	var sp := (float(sd[1]) + float(sd[3]) + float(sd[5])) / 3.0
	var sf := (float(sd[9]) + float(sd[11])) * 0.5
	var sv := (float(sd[13]) + float(sd[15])) * 0.5
	var k := W_PATH / sp
	_s0 = Vector4(k * 1.6, k * 1.6, k * 1.15, k * 1.15)
	_s1 = Vector4(k * 1.0, k * 1.0, W_FACE / 0.35, W_FACE / 0.35)
	var s2 := Vector4.ONE * (W_FEET / sf)
	var s3 := Vector4.ONE * (W_VEL / sv)
	_f0.resize(n * 2)
	_f1.resize(n * 2)
	_f2.resize(n * 2)
	_f3.resize(n * 2)
	for i in n:
		var a := o + i * 16
		var v := raw.slice(a, a + 16)
		_f0[i] = Vector4(v[0], v[1], v[2], v[3]) * _s0
		_f1[i] = Vector4(v[4], v[5], v[6], v[7]) * _s1
		_f2[i] = Vector4(v[8], v[9], v[10], v[11]) * s2
		_f3[i] = Vector4(v[12], v[13], v[14], v[15]) * s3
		_f0[n + i] = Vector4(-v[0], v[1], -v[2], v[3]) * _s0
		_f1[n + i] = Vector4(-v[4], v[5], -v[6], v[7]) * _s1
		_f2[n + i] = Vector4(-v[10], v[11], -v[8], v[9]) * s2
		_f3[n + i] = Vector4(-v[14], v[15], -v[12], v[13]) * s3
	o += n * 16
	stat.resize(n * 2)
	for i in n:
		stat[i] = Vector4(raw[o + i * 4], raw[o + i * 4 + 1], raw[o + i * 4 + 2], raw[o + i * 4 + 3])
		stat[n + i] = Vector4(-stat[i].x, stat[i].y, stat[i].w, stat[i].z)
	_end.resize(n)
	var all := {}
	for t: Dictionary in d["tomadas"]:
		var a := int(t["inicio"])
		var m := int(t["quadros"])
		for i in m:
			_end[a + i] = a + m - 1
			if i < m - TAIL:
				for j: int in [a + i, n + a + i]:
					var c := _cell(_f0[j].z / _s0.z, _f0[j].w / _s0.w)
					if not all.has(c):
						all[c] = PackedInt32Array()
					var L: PackedInt32Array = all[c]
					L.append(j)
					all[c] = L
	for c: Vector2i in all:
		var L: PackedInt32Array = all[c]
		var out := PackedInt32Array()
		var st := maxf(1.0, float(L.size()) / PER_CELL)
		var x := 0.0
		while x < L.size():
			out.append(L[int(x)])
			x += st
		_cells[c] = out
	count = n


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## Quadros que faltam até o fim da tomada.
static func left(f: float) -> float:
	var i := int(f)
	return float(_end[i] - i) if i < _end.size() else 0.0


## Melhor quadro para o que se pede. p1, p2, p3: onde o corpo estará em 1/6, 1/3 e 1/2 s (x, z em alturas de quadril,
## espaço do atleta); turn: quanto a frente gira em 1/3 s (rad); cur: quadro tocado agora (-1 = nenhum).
## Devolve cur quando nada é claramente melhor que seguir em frente.
static func search(p1: Vector2, p2: Vector2, p3: Vector2, turn: float, cur: int, stay := 0.82) -> int:
	var a := Vector4(p1.x, p1.y, p2.x, p2.y) * _s0
	var b := Vector4(p3.x, p3.y, sin(turn), 1.0 - cos(turn)) * _s1
	var best := INF
	var bi := cur
	var feet := cur >= 0
	var c := Vector4.ZERO
	var d := Vector4.ZERO
	if feet:
		c = _f2[cur]
		d = _f3[cur]
		if left(cur % count) > 3:
			best = (_f0[cur].distance_squared_to(a) + _f1[cur].distance_squared_to(b)) * stay * stay
	var x0 := floori(p2.x / CELL - 0.5)
	var z0 := floori(p2.y / CELL - 0.5)
	for r in 6:
		# as quatro células em volta do ponto; se não houver nada gravado ali, olha mais para dentro
		var any := false
		for cx in 2:
			for cz in 2:
				var L: PackedInt32Array = _cells.get(Vector2i(x0 + cx, z0 + cz), PackedInt32Array())
				if L.is_empty():
					continue
				any = true
				for j in L:
					var e := _f0[j].distance_squared_to(a)
					if e < best:
						e += _f1[j].distance_squared_to(b)
						if feet and e < best:
							e += _f2[j].distance_squared_to(c) + _f3[j].distance_squared_to(d)
						if e < best:
							best = e
							bi = j
		if any and bi != cur or feet and best < INF:
			break
		x0 -= signi(x0) if x0 != 0 else 0
		z0 -= signi(z0) if z0 != 0 else 0
	return bi


static func sample(f: float, p: Pose, mirror: bool) -> void:
	var i0 := int(f)
	var u := f - float(i0)
	var i1 := mini(i0 + 1, _end[i0])
	var a := i0 * 21
	var b := i1 * 21
	var bones := Clips.bones
	if not mirror:
		for k in 21:
			p.q[bones[k]] = _q[a + k].slerp(_q[b + k], u)
		p.hip = _hip[i0].lerp(_hip[i1], u)
	else:
		for k in 21:
			var q := _q[a + k].slerp(_q[b + k], u)
			p.q[Pose.MIRROR[bones[k]]] = Quaternion(q.x, -q.y, -q.z, q.w)
		var h := _hip[i0].lerp(_hip[i1], u)
		p.hip = Vector3(-h.x, h.y, h.z)
