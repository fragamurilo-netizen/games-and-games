extends RefCounted
## Luta agarrada de verdade: quedas, passagens, raspagens e as posições entre elas, com os dois corpos em 3D. O arquivo
## `data/corpo3d/agarre.bin` é um grafo assado por `tools/captura/agarre.py` a partir do GrappleMap (Eelis van der
## Weegen, domínio público): cada posição é um nó e cada transição liga duas delas, a menos de giro, espelho e troca de
## atleta. Daqui saem os caminhos já emendados (`Take`), em metros, com o atleta que manda no corpo 0. Quem veste os
## caminhos nos corpos da luta é `mat_3d.gd`.
const PATH := "res://data/corpo3d/agarre.bin"
## Juntas de cada corpo, a direita antes da esquerda.
const J := 19
const TOE := 0
const HEEL := 2
const ANKLE := 4
const KNEE := 6
const HIP := 8
const SHOULDER := 10
const ELBOW := 12
const WRIST := 14
const CORE := 16
const NECK := 17
const HEAD := 18
## O mais depressa que a ponta de um braço ou de uma perna anda além do ombro ou do quadril, em m/s, e que o tronco
## tomba, em rad/s.
const LIMB_TOP := 5.2
const LEAN_TOP := 6.5
## Colunas de um nó e de uma transição no arquivo.
enum {N_LINE, N_AT, N_CLASS, N_HOLD, N_HIT}
enum {E_LINE, E_AT, E_LEN, E_FROM, E_FM, E_FW, E_TO, E_TM, E_TW, E_BOTH, E_T, E_TOLL}

static var _book := {}
static var _raw := PackedByteArray()
static var _links: Array = []
static var _lock := Mutex.new()


## Um caminho pronto: poses dos dois corpos (38 pontos) e o instante de cada uma.
class Take extends RefCounted:
	var name := ""
	var frames: Array[PackedVector3Array] = []
	var times := PackedFloat32Array()
	## Quando as costas de quem cai encostam na lona e quando quem ataca fecha a primeira pegada, em segundos.
	var mat := 0.0
	var grab := 0.0
	## As linhas da fonte por onde ele passa, para conferir de onde veio cada movimento (0 é passagem direta).
	var via := PackedInt32Array()
	## O nó em que o caminho termina, e se ele está espelhado e com os atletas trocados.
	var node := -1
	var mirror := 0
	var swap := 0

	## Em cada pose, o mais depressa que o caminho pode andar sem um braço, uma perna ou o tronco chicotear.
	var _calm := PackedFloat32Array()

	func length() -> float:
		return times[times.size() - 1] if not times.is_empty() else 0.0

	## O ritmo neste instante para quem quer andar a `rate`: onde um membro já anda no limite de um corpo, o caminho espera por ele.
	func pace(t: float, rate: float) -> float:
		if _calm.size() != times.size():
			_gauge()
		if times.size() < 2:
			return rate
		var k := clampi(times.bsearch(clampf(t, 0.0, length()), false) - 1, 0, times.size() - 2)
		var u := clampf((t - times[k]) / maxf(times[k + 1] - times[k], 0.0001), 0.0, 1.0)
		return minf(rate, lerpf(_calm[k], _calm[k + 1], u))

	## Quanto tempo leva de um instante a outro do caminho nesse ritmo.
	func secs(from: float, to: float, rate: float) -> float:
		var t := from
		var out := 0.0
		while t < to - 0.0001 and out < 9.0:
			var v := maxf(0.1, pace(t, rate) if t >= 0.0 else rate)
			var step := minf(0.02, (to - t) / v)
			t += step * v
			out += step
		return out

	func _gauge() -> void:
		var top := PackedFloat32Array()
		for k in times.size() - 1:
			var h := maxf(times[k + 1] - times[k], 0.0001)
			var most := 0.0
			for who in 2:
				var o := who * J
				for s in 2:
					for limb: Vector2i in [Vector2i(WRIST + s, SHOULDER + s), Vector2i(ANKLE + s, HIP + s)]:
						var walk := (frames[k + 1][o + limb.x] - frames[k + 1][o + limb.y]) - (frames[k][o + limb.x] - frames[k][o + limb.y])
						most = maxf(most, walk.length() / h / LIMB_TOP)
				var a := frames[k][o + NECK] - frames[k][o + HIP].lerp(frames[k][o + HIP + 1], 0.5)
				var b := frames[k + 1][o + NECK] - frames[k + 1][o + HIP].lerp(frames[k + 1][o + HIP + 1], 0.5)
				most = maxf(most, a.angle_to(b) / h / LEAN_TOP)
			top.append(1.0 / maxf(most, 0.01))
		_calm.resize(times.size())
		for k in times.size():
			_calm[k] = minf(top[maxi(k - 1, 0)], top[mini(k, top.size() - 1)]) if not top.is_empty() else 1.0

	## A pose no instante `t`, por uma curva que passa por todas as gravadas sem quina.
	func at(t: float) -> PackedVector3Array:
		var n := times.size()
		if n == 1 or t <= 0.0:
			return frames[0].duplicate()
		if t >= times[n - 1]:
			return frames[n - 1].duplicate()
		var k := clampi(times.bsearch(t, false) - 1, 0, n - 2)
		var h := maxf(times[k + 1] - times[k], 0.0001)
		var u := (t - times[k]) / h
		var a := frames[k]
		var b := frames[k + 1]
		var before := frames[maxi(k - 1, 0)]
		var after := frames[mini(k + 2, n - 1)]
		var ka := h / maxf(times[k + 1] - times[maxi(k - 1, 0)], 0.0001)
		var kb := h / maxf(times[mini(k + 2, n - 1)] - times[k], 0.0001)
		var u2 := u * u
		var u3 := u2 * u
		# Nas pontas do caminho o corpo arranca e para com calma.
		var h0 := 2.0 * u3 - 3.0 * u2 + 1.0
		var h1 := (u3 - 2.0 * u2 + u) * ka if k > 0 else 0.0
		var h2 := 3.0 * u2 - 2.0 * u3
		var h3 := (u3 - u2) * kb if k + 2 < n else 0.0
		var out := PackedVector3Array()
		out.resize(a.size())
		for j in a.size():
			out[j] = a[j] * h0 + (b[j] - before[j]) * h1 + b[j] * h2 + (after[j] - a[j]) * h3
		return out


static func ready() -> bool:
	return not book().is_empty()


## Abre o arquivo uma vez. Pode ser chamado de uma thread enquanto a luta carrega.
static func book() -> Dictionary:
	_lock.lock()
	if _book.is_empty() and FileAccess.file_exists(PATH):
		var all := FileAccess.get_file_as_bytes(PATH).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		if all.size() > 8 and all.slice(0, 4).get_string_from_ascii() == "NLG2":
			var size := all.decode_u32(4)
			var head: Variant = JSON.parse_string(all.slice(8, 8 + size).get_string_from_utf8())
			if head is Dictionary:
				var start := 8 + size
				start += posmod(-start, 4)
				_raw = all.slice(start)
				_link(head)
				_book = head
	_lock.unlock()
	return _book


## De cada nó, as transições que saem dele: [transição, sentido].
static func _link(head: Dictionary) -> void:
	var nodes: Array = head.nos
	_links = []
	for n in nodes.size():
		_links.append([])
	var edges: Array = head.arestas
	for e in edges.size():
		var edge: Array = edges[e]
		if int(edge[E_FROM]) < 0 or int(edge[E_TO]) < 0:
			continue
		(_links[int(edge[E_FROM])] as Array).append([e, 1])
		if int(edge[E_BOTH]) == 1:
			(_links[int(edge[E_TO])] as Array).append([e, -1])


static func _frame(n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(J * 2)
	var k := 1.0 / float(_book.escala)
	var at := n * J * 2 * 6
	for j in J * 2:
		out[j] = Vector3(_raw.decode_s16(at), _raw.decode_s16(at + 2), _raw.decode_s16(at + 4)) * k
		at += 6
	return out


## Espelha (direita e esquerda trocam) e troca os dois atletas de lugar.
static func turned(p: PackedVector3Array, mirror: int, swap: int) -> PackedVector3Array:
	if mirror == 0 and swap == 0:
		return p
	var out := PackedVector3Array()
	out.resize(p.size())
	for j in J * 2:
		var who := j / J
		var m := j % J
		if mirror == 1 and m < CORE:
			m ^= 1
		var v := p[(who if swap == 0 else 1 - who) * J + m]
		if mirror == 1:
			v.x = -v.x
		out[j] = v
	return out


## Giro em Y e deslocamento que levam a pose `a` para cima da `b`.
static func fit(a: PackedVector3Array, b: PackedVector3Array) -> Transform3D:
	var ca := Vector3.ZERO
	var cb := Vector3.ZERO
	for j in a.size():
		ca += a[j]
		cb += b[j]
	ca /= a.size()
	cb /= b.size()
	var sn := 0.0
	var cs := 0.0
	for j in a.size():
		var p := a[j] - ca
		var q := b[j] - cb
		sn += p.z * q.x - p.x * q.z
		cs += p.x * q.x + p.z * q.z
	var spin := Basis(Vector3.UP, atan2(sn, cs))
	return Transform3D(spin, cb - spin * ca)


## Emenda transições. Cada passo é [transição, sentido, espelho, troca] em relação à fonte.
static func chain(steps: Array, pace := 1.0) -> Take:
	var out := Take.new()
	var edges: Array = _book.arestas
	var clock := 0.0
	for n in steps.size():
		var step: Array = steps[n]
		var edge: Array = edges[int(step[0])]
		var size := int(edge[E_LEN])
		var back := int(step[1]) < 0
		var times: Array = edge[E_T]
		var place := Transform3D.IDENTITY
		var rest := PackedVector3Array()
		for k in size:
			var p := turned(_frame(int(edge[E_AT]) + (size - 1 - k if back else k)), int(step[2]), int(step[3]))
			if k == 0 and n > 0:
				var last := out.frames[out.frames.size() - 1]
				place = fit(p, last)
				rest.resize(p.size())
				for j in p.size():
					rest[j] = last[j] - place * p[j]
				continue
			if n > 0:
				var left := maxf(0.0, 1.0 - float(k) / 2.0)
				for j in p.size():
					p[j] = place * p[j] + rest[j] * left
			if k > 0:
				var now := size - 1 - k if back else k
				var was := now + 1 if back else now - 1
				clock += absf(float(times[now]) - float(times[was])) / pace
			out.frames.append(p)
			out.times.append(clock)
		var to := [int(edge[E_FROM]), int(edge[E_FM]), int(edge[E_FW])] if back else [int(edge[E_TO]), int(edge[E_TM]), int(edge[E_TW])]
		out.node = to[0]
		out.via.append(int(edge[E_LINE]))
		out.mirror = int(step[2]) ^ int(to[1])
		out.swap = int(step[3]) ^ int(to[2])
	return out


## Põe o caminho em cima da pose `start`, com a diferença sumindo nas duas primeiras poses.
static func onto(take: Take, start: PackedVector3Array) -> void:
	var place := fit(take.frames[0], start)
	var rest_of := PackedVector3Array()
	rest_of.resize(start.size())
	for n in take.frames.size():
		var p := take.frames[n]
		var left := maxf(0.0, 1.0 - float(n) / 2.0)
		for j in p.size():
			p[j] = place * p[j]
			if n == 0:
				rest_of[j] = start[j] - p[j]
			p[j] += rest_of[j] * left
		take.frames[n] = p


## Da pose `from` direto para a mais parecida entre as posições `nodes` (com os atletas trocados ou não), sem passar por
## transição nenhuma. Serve quando o grafo não liga as duas ou quando a dupla chega de outra fonte.
static func hop(from: PackedVector3Array, nodes: PackedInt32Array, swap: int, speed := 1.5) -> Take:
	var best := INF
	var out := Take.new()
	var goal := PackedVector3Array()
	for node in nodes:
		for mirror in 2:
			var p := rest(node, mirror, swap)
			var place := fit(p, from)
			var off := 0.0
			for j in p.size():
				p[j] = place * p[j]
				off += p[j].distance_to(from[j])
			if off < best:
				best = off
				goal = p
				out.node = node
				out.mirror = mirror
	if goal.is_empty():
		return null
	out.swap = swap
	var far := 0.0
	for j in goal.size():
		far = maxf(far, goal[j].distance_to(from[j]))
	out.frames = [from.duplicate(), goal]
	out.times = PackedFloat32Array([0.0, clampf(far / speed, 0.3, 1.0)])
	return out


## Emenda `next` no fim de `take`.
static func join(take: Take, next: Take) -> void:
	onto(next, take.frames[take.frames.size() - 1])
	var clock := take.length()
	for n in range(1, next.frames.size()):
		take.frames.append(next.frames[n])
		take.times.append(clock + next.times[n])
	take.via.append_array(next.via)
	take.node = next.node
	take.mirror = next.mirror
	take.swap = next.swap


## Troca os atletas ou espelha o caminho inteiro.
static func flip(take: Take, mirror: int, swap: int) -> void:
	for n in take.frames.size():
		take.frames[n] = turned(take.frames[n], mirror, swap)
	take.mirror ^= mirror
	take.swap ^= swap


## Põe a origem embaixo do quadril do atleta `who` na primeira pose, com a frente da dupla (do 0 para o 1) em +X.
static func settle(take: Take, who: int) -> void:
	var p := take.frames[0]
	var a := (p[HIP] + p[HIP + 1]) * 0.5
	var b := (p[J + HIP] + p[J + HIP + 1]) * 0.5
	var way := b - a
	if Vector2(way.x, way.z).length() < 0.2:
		way = Vector3.UP.cross(p[HIP] - p[HIP + 1])
	var root := b if who == 1 else a
	var spin := Basis(Vector3.UP, atan2(way.z, way.x))
	var place := Transform3D(spin, -(spin * (root * Vector3(1, 0, 1))))
	for n in take.frames.size():
		var f := take.frames[n]
		for j in f.size():
			f[j] = place * f[j]
		take.frames[n] = f


## As quedas que servem para a técnica `td`.
static func throws(td: String) -> Array:
	var out := []
	for spec: Dictionary in book().get("clipes", []):
		if td in (spec.golpes as Array):
			out.append(spec)
	return out


static func named(name: String) -> Dictionary:
	for spec: Dictionary in book().get("clipes", []):
		if String(spec.nome) == name:
			return spec
	return {}


## A queda `spec` pronta, com quem ataca no corpo 0, andando `pace` vezes mais depressa que o natural.
static func throw_of(spec: Dictionary, mirror: bool, pace := 1.0) -> Take:
	var take := chain(spec.passos, pace)
	take.name = spec.nome
	flip(take, 1 if mirror else 0, int(spec.troca))
	settle(take, 1)
	take.mat = take.times[clampi(int(spec.chao), 0, take.times.size() - 1)]
	take.grab = take.times[clampi(int(spec.pega), 0, take.times.size() - 1)]
	return take


## A pose de descanso de um nó, com o atleta de cima no corpo 0.
static func rest(node: int, mirror := 0, swap := 0) -> PackedVector3Array:
	return turned(_frame(int((_book.nos as Array)[node][N_AT])), mirror, swap)


static func spot(node: int) -> Array:
	return (_book.nos as Array)[node]


## As finalizações encaixadas da cena `key`: [nó, qual corpo da fonte é quem está por cima na luta].
static func locks(key: String) -> Array:
	return (book().get("pegas", {}) as Dictionary).get(key, [])


## Serve para bater de cima.
static func strikes(node: int) -> bool:
	return node >= 0 and int((_book.nos as Array)[node][N_HIT]) == 1


## Nós de uma classe e variação do motor ("guarda", "borboleta").
static func nodes_of(g: String, hold := "") -> PackedInt32Array:
	var out := PackedInt32Array()
	var list: Array = book().get("nos", [])
	for n in list.size():
		if String(list[n][N_CLASS]) == g and String(list[n][N_HOLD]) == hold:
			out.append(n)
	return out


## O caminho mais curto do nó `from` (com os atletas trocados ou não) até um nó aceito por `goal`
## (nó, troca) -> custo extra, ou negativo quando não serve. `luck` varia o caminho. Vazio quando não há.
static func route(from: int, swap: int, goal: Callable, luck := 0.0, far := 4.0) -> Array:
	if not ready() or from < 0:
		return []
	var nodes: Array = _book.nos
	var edges: Array = _book.arestas
	var start := from * 2 + swap
	var cost := {start: 0.0}
	var came := {}
	var open := [[0.0, start]]
	var done := {}
	var best := INF
	var found := -1
	while not open.is_empty():
		var low := 0
		for n in range(1, open.size()):
			if float(open[n][0]) < float(open[low][0]):
				low = n
		var top: Array = open[low]
		open.remove_at(low)
		var at := int(top[1])
		if done.has(at):
			continue
		done[at] = true
		if float(top[0]) >= best:
			break
		if at != start:
			var extra: float = goal.call(at / 2, at % 2)
			if extra >= 0.0 and float(top[0]) + extra < best:
				best = float(top[0]) + extra
				found = at
		for link: Array in _links[at / 2]:
			var edge: Array = edges[int(link[0])]
			var ahead := int(link[1]) > 0
			var to := int(edge[E_TO] if ahead else edge[E_FROM])
			var turn := int(edge[E_FW]) ^ int(edge[E_TW])
			var next := to * 2 + ((at % 2) ^ turn)
			var times: Array = edge[E_T]
			var step := 0.25 + float(times[times.size() - 1]) + luck * fposmod(sin(float(int(link[0]) * 7 + next) * 12.9898) * 43758.5453, 1.0)
			# Movimento gravado vale mais que passagem direta, um caminho em que ninguém cruza vale mais que um apertado, e por dentro
			# de uma finalização só passa quem vai para ela.
			step += float(edge[E_TOLL])
			step += 1.5 if String(nodes[to][N_CLASS]) == "pega" else (0.1 if String(nodes[to][N_HOLD]) == "-" else 0.0)
			var total := float(top[0]) + step
			if total <= far and (not cost.has(next) or total < float(cost[next])):
				cost[next] = total
				came[next] = [at, link]
				open.append([total, next])
	var out := []
	while found >= 0 and came.has(found):
		out.push_front(came[found][1])
		found = int(came[found][0])
	return out


## O caminho de `route` pronto para tocar a partir de um nó com este espelho e esta troca.
static func walk(path: Array, mirror: int, swap: int, pace := 1.0) -> Take:
	var edges: Array = _book.arestas
	var steps := []
	for link: Array in path:
		var edge: Array = edges[int(link[0])]
		var ahead := int(link[1]) > 0
		var m := mirror ^ int(edge[E_FM] if ahead else edge[E_TM])
		var w := swap ^ int(edge[E_FW] if ahead else edge[E_TW])
		steps.append([link[0], link[1], m, w])
		mirror = m ^ int(edge[E_TM] if ahead else edge[E_FM])
		swap = w ^ int(edge[E_TW] if ahead else edge[E_FW])
	return chain(steps, pace)
