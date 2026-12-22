class_name PracaPlan
extends RefCounted
## Desenho de cada praça do mapa gerado, só em números: caminhos, canteiros, lago, quadra, árvores,
## bancos, luzes e os pontos onde os moradores param. Coordenadas locais em metros (x ao longo da
## largura, y ao longo da fundura; +y é a frente, virada para a rua). Quem desenha é
## praca_render.gd; o mapa (StateMap), a rotina dos moradores e o começo da partida leem o mesmo
## desenho. Cinco tipos: jardim (caminhos em curva e lago), matriz (alameda de palmeiras, coreto e
## chafariz), bairro (quadra, pista de caminhada e parquinho), moderna (faixas de placas e espelho
## d'água) e largo (praça pequena de comunidade). Tudo sai da posição da praça, sem sorteio solto.

const PATH := "res://data/world/pracas.json"
const EDGE := 1.25                      # meio do passeio de fora até a divisa
const MASK := 0.5                       # grade do gramado
const FLAT := 1.1                       # desnível máximo para lago e quadra

static var cfg: Dictionary = {}
static var _cache := {}
static var _mutex := Mutex.new()

var tema := ""
var estilo: Dictionary = {}
var hw := 0.0
var hd := 0.0
var origem := Vector3.ZERO
var base := Basis.IDENTITY
var inv := Basis.IDENTITY
var semente := 0
var faixas: Array = []                  # {pts, w, piso, laço}
var discos: Array = []                  # {c, r0, r1, piso}
var manchas: Array = []                 # {poly, tipo: canteiro|quadra|parquinho|areia|placas, cor}
var agua: Array = []                    # {poly, tipo: lago|espelho}
var cercas: Array = []                  # PackedVector2Array de arbustos aparados
var objetos: Array = []                 # {id, p, yaw, vi}
var plantas: Array = []                 # {sp, p, s}
var luzes: Array = []                   # {p, yaw}
var solidos: Array = []                 # {p, r}: onde ninguém para nem passa
var pontos: Array = []                  # {p, tipo}: rodas de conversa
var pista := PackedVector2Array()       # volta da caminhada
var coreto := Vector2.INF
var fonte := Vector2.INF
var bando := {}                         # {p, eixo}: onde os pombos ciscam
var inicio := Vector2.ZERO
var plano := true
var _mask := PackedByteArray()
var _mask_w := 0
var _mask_h := 0
var _r := RandomNumberGenerator.new()


static func settings() -> Dictionary:
	if cfg.is_empty():
		cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return cfg


## a = área do WorldData ({x, z, w, d, rot, dist}); data dá o estilo do bairro e o relevo.
static func of(a: Dictionary, data: WorldData) -> PracaPlan:
	var key := Vector2i(roundi(float(a["x"]) * 10.0), roundi(float(a["z"]) * 10.0))
	_mutex.lock()
	var p: PracaPlan = _cache.get(key)
	if p == null:
		p = PracaPlan.new()
		p._make(a, data, key)
		_cache[key] = p
	_mutex.unlock()
	return p


## A mesma praça a partir da lista crua do mundo.json ({c, w, d, rot, bairro}).
static func of_meta(m: Dictionary, data: WorldData) -> PracaPlan:
	return of({"x": float(m["c"][0]), "z": float(m["c"][1]), "w": m["w"], "d": m["d"], "rot": m["rot"], "dist": m["bairro"]}, data)


func world(p: Vector2) -> Vector3:
	return origem + base * Vector3(p.x, 0, p.y)


func local(q: Vector3) -> Vector2:
	var v := inv * (q - origem)
	return Vector2(v.x, v.z)


func inside(p: Vector2, margin := 0.0) -> bool:
	return absf(p.x) <= hw - margin and absf(p.y) <= hd - margin


func _make(a: Dictionary, data: WorldData, key: Vector2i) -> void:
	settings()
	hw = float(a["w"]) * 0.5
	hd = float(a["d"]) * 0.5
	origem = Vector3(float(a["x"]), 0, float(a["z"]))
	base = Basis(Vector3.UP, float(a["rot"]))
	inv = base.inverse()
	semente = hash(key) & 0x7fffffff
	_r.seed = semente
	var style := ""
	var di := int(a.get("dist", 0))
	if di > 0 and di <= data.districts.size():
		style = String(data.districts[di - 1]["estilo"])
	var temas: Dictionary = cfg["temas"]
	var list: Array = temas.get(style, temas[""])
	tema = "largo" if hw * 2.0 < float(cfg["largo_max"]) else String(list[semente % list.size()])
	estilo = cfg["desenhos"][tema]
	plano = relief(data, Vector2.ZERO, minf(hw, hd) * 0.8) < FLAT
	inicio = Vector2(0, hd - EDGE)
	match tema:
		"jardim":
			_jardim(data)
		"matriz":
			_matriz(data)
		"bairro":
			_bairro(data)
		"moderna":
			_moderna(data)
		_:
			_largo()
	if tema != "largo":
		_corners()
	_benches()
	_beds()
	_trees()
	_lamps()
	_spots()
	for w: Dictionary in agua:
		var top := -INF
		for q: Vector2 in w["poly"]:
			var g := world(q)
			top = maxf(top, data.height(g.x, g.z))
		w["nivel"] = top + (0.20 if w["tipo"] == "lago" else 0.16)
	_stamp()


## Desnível do terreno num círculo em volta de um ponto da praça.
func relief(data: WorldData, c: Vector2, r: float) -> float:
	var lo := INF
	var hi := -INF
	for k in 9:
		var q := c if k == 8 else c + Vector2.from_angle(k * TAU / 8.0) * r
		var w := world(q)
		var h := data.height(w.x, w.z)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


# ------------------------------------------------------------------ formas

static func curve(ctrl: Array, closed := false, step := 1.2) -> PackedVector2Array:
	## Curva suave (Catmull-Rom) pelos pontos dados, em passos de mais ou menos step metros.
	var out := PackedVector2Array()
	var n := ctrl.size()
	for i in (n if closed else n - 1):
		var p0: Vector2 = ctrl[posmod(i - 1, n)] if closed else ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[(i + 1) % n]
		var p3: Vector2 = ctrl[(i + 2) % n] if closed else ctrl[mini(i + 2, n - 1)]
		var m := maxi(1, ceili(p1.distance_to(p2) / step))
		for k in m:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / m))
	out.append(ctrl[0] if closed else ctrl[n - 1])
	return out


static func circle(c: Vector2, r: float, n := 40) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(i * TAU / n) * r)
	return out


static func rect(c: Vector2, w: float, d: float, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(c + (s * Vector2(w, d) * 0.5).rotated(turn))
	return out


func _border(inset: float, radius: float) -> PackedVector2Array:
	## Volta retangular de cantos redondos.
	var out := PackedVector2Array()
	var w := hw - inset
	var d := hd - inset
	radius = minf(radius, minf(w, d) * 0.6)
	var corners := [Vector2(w - radius, d - radius), Vector2(-w + radius, d - radius), Vector2(-w + radius, -d + radius), Vector2(w - radius, -d + radius)]
	for k in 4:
		for i in 7:
			out.append((corners[k] as Vector2) + Vector2.from_angle(k * PI * 0.5 + i * PI / 12.0) * radius)
	out.append(out[0])
	return out


func _strip(pts: PackedVector2Array, w: float, piso: String, closed := false) -> void:
	faixas.append({"pts": pts, "w": w, "piso": piso, "laco": closed})


func _disc(c: Vector2, r1: float, piso := "centro", r0 := 0.0) -> void:
	discos.append({"c": c, "r0": r0, "r1": r1, "piso": piso})


func _obj(id: String, p: Vector2, yaw := 0.0, solid := 0.0, vi := -1) -> void:
	objetos.append({"id": id, "p": p, "yaw": yaw, "vi": _r.randi() % 64 if vi < 0 else vi})
	if solid > 0.0:
		solidos.append({"p": p, "r": solid})


## Ângulo (rotação em Y) que vira a frente (+Z) do objeto para a direção d do plano.
static func face(d: Vector2) -> float:
	return atan2(d.x, d.y)


## Distância até a borda do piso mais próximo (negativa = em cima dele).
func paved(p: Vector2) -> float:
	var best := INF
	for f: Dictionary in faixas:
		var pts: PackedVector2Array = f["pts"]
		var half := float(f["w"]) * 0.5
		for i in pts.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_to(p) - half)
	for c: Dictionary in discos:
		var d := p.distance_to(c["c"])
		best = minf(best, maxf(d - float(c["r1"]), float(c["r0"]) - d))
	for m: Dictionary in manchas:
		if m["tipo"] != "canteiro":
			best = minf(best, _poly_gap(p, m["poly"]))
	return best


## Gramado neste ponto do mundo? Consulta em grade de meio metro (a relva pergunta milhares de
## vezes por ladrilho). Fora da praça responde que sim.
func lawn(q: Vector3) -> bool:
	var p := local(q)
	var i := floori((p.x + hw) / MASK)
	var j := floori((p.y + hd) / MASK)
	if i < 0 or j < 0 or i >= _mask_w or j >= _mask_h:
		return true
	return _mask[j * _mask_w + i] == 0


func _stamp() -> void:
	_mask_w = ceili(hw * 2.0 / MASK)
	_mask_h = ceili(hd * 2.0 / MASK)
	_mask.resize(_mask_w * _mask_h)
	if tema == "largo":
		_mask.fill(1)
		return
	for f: Dictionary in faixas:
		var pts: PackedVector2Array = f["pts"]
		var half := float(f["w"]) * 0.5 + 0.2
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			_fill(a.min(b) - Vector2(half, half), a.max(b) + Vector2(half, half), func(p: Vector2) -> bool:
				return Geometry2D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) < half * half)
	for d: Dictionary in discos:
		var c: Vector2 = d["c"]
		var r := float(d["r1"]) + 0.2
		_fill(c - Vector2(r, r), c + Vector2(r, r), func(p: Vector2) -> bool: return p.distance_squared_to(c) < r * r)
	for list: Array in [manchas, agua]:
		for m: Dictionary in list:
			var poly: PackedVector2Array = m["poly"]
			var lo := poly[0]
			var hi := poly[0]
			for q in poly:
				lo = lo.min(q)
				hi = hi.max(q)
			_fill(lo, hi, func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, poly))


func _fill(lo: Vector2, hi: Vector2, test: Callable) -> void:
	for j in range(maxi(0, floori((lo.y + hd) / MASK)), mini(_mask_h - 1, floori((hi.y + hd) / MASK)) + 1):
		for i in range(maxi(0, floori((lo.x + hw) / MASK)), mini(_mask_w - 1, floori((hi.x + hw) / MASK)) + 1):
			if _mask[j * _mask_w + i] == 0 and test.call(Vector2((i + 0.5) * MASK - hw, (j + 0.5) * MASK - hd)):
				_mask[j * _mask_w + i] = 1


static func _poly_gap(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for i in poly.size():
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]).distance_to(p))
	return -d if Geometry2D.is_point_in_polygon(p, poly) else d


## Folga até água, canteiro e objeto grande (negativa = dentro).
func blocked(p: Vector2, beds := true) -> float:
	var best := INF
	for w: Dictionary in agua:
		best = minf(best, _poly_gap(p, w["poly"]))
	for s: Dictionary in solidos:
		best = minf(best, p.distance_to(s["p"]) - float(s["r"]))
	if beds:
		for m: Dictionary in manchas:
			if m["tipo"] == "canteiro":
				best = minf(best, _poly_gap(p, m["poly"]))
	return best


func _nearest_path(p: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var bd := INF
	for f: Dictionary in faixas:
		var pts: PackedVector2Array = f["pts"]
		for i in pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			if q.distance_squared_to(p) < bd:
				bd = q.distance_squared_to(p)
				best = q
	return best


# ------------------------------------------------------------------ desenhos

func _jardim(data: WorldData) -> void:
	_strip(_border(EDGE, 5.0), 2.5, "passeio", true)
	var sx := 1.0 if semente % 2 == 0 else -1.0
	# lago em forma de feijão num lado, recanto calçado no outro
	var lc := Vector2(sx * hw * 0.36, -hd * 0.12)
	var rx := minf(hw * 0.33, 12.5)
	var rz := minf(hd * 0.42, 9.5)
	var phase := _r.randf() * TAU
	var shape := func(extra: float) -> Array:
		var pts := []
		for i in 18:
			var t := i * TAU / 18.0
			var k := 1.0 + 0.13 * cos(2.0 * t + phase) + 0.09 * cos(3.0 * t - phase)
			pts.append(lc + Vector2(cos(t) * (rx * k + extra), sin(t) * (rz * k + extra)))
		return pts
	var pond := relief(data, lc, minf(rx, rz)) < FLAT
	var ring := curve(shape.call(0.0), true)
	_strip(ring, 2.4, "caminho", true)
	if pond:
		var lake := curve(shape.call(-3.4), true, 0.9)
		lake.remove_at(lake.size() - 1)
		agua.append({"poly": lake, "tipo": "lago"})
	else:
		_obj("escultura_aneis", lc, _r.randf() * TAU, 2.2)
		_disc(lc, 4.0)
	# recanto do coreto: centro de pedra com bancos em arco
	var rr := clampf(minf(hw * 0.24, hd * 0.36), 5.2, 8.5)
	var cc := Vector2(-sx * hw * 0.46, hd * 0.06)
	_disc(cc, rr)
	var near_ring: Vector2 = lc + Vector2(-sx * rx, rz * 0.1)
	_strip(curve([cc + Vector2(sx * rr * 0.6, 0), (cc + near_ring) * 0.5 + Vector2(0, hd * 0.16), near_ring]), 2.6, "caminho")
	# entradas em curva, nunca em linha reta até o centro
	_strip(curve([Vector2(-sx * hw * 0.12, hd - EDGE), Vector2(-sx * hw * 0.10, hd * 0.62), cc + Vector2(sx * rr * 0.75, rr * 0.55)]), 2.6, "caminho")
	_strip(curve([Vector2(sx * hw * 0.66, hd - EDGE), Vector2(sx * hw * 0.70, hd * 0.66), lc + Vector2(rx * 0.35 * sx, rz * 0.95)]), 2.2, "caminho")
	_strip(curve([Vector2(-sx * (hw - EDGE), -hd * 0.55), Vector2(-sx * hw * 0.74, -hd * 0.50), cc + Vector2(-sx * rr * 0.2, -rr * 0.85)]), 2.2, "caminho")
	_strip(curve([Vector2(sx * hw * 0.02, -hd + EDGE), Vector2(-sx * hw * 0.06, -hd * 0.6), Vector2(sx * hw * 0.03, -hd * 0.3), near_ring + Vector2(0, -rz * 0.2)]), 2.2, "caminho")
	if rr >= 6.4 and relief(data, cc, 4.0) < 0.7:
		coreto = cc
		_obj("coreto", cc, face(Vector2(sx * 0.5, 1.0)), 4.4)
	else:
		_seat_tree(cc, "figueira", true)
	for k in 3:
		var t := PI * 0.5 + (k - 1) * 1.15 + PI
		var q := cc + Vector2.from_angle(t) * (rr - 0.75)
		if rr >= 6.4 and _clear_of_paths(q, 1.9):
			_obj("banco_curvo", q, face(cc - q), 0.0)
	# caramanchão entre a entrada e o lago
	var pg := Vector2(sx * hw * 0.30, hd * 0.66)
	if _free(pg, 3.4):
		_obj("caramanchao", pg, 0.0, 2.6)
	inicio = Vector2(-sx * hw * 0.10, hd * 0.62)
	bando = {"p": cc + Vector2(sx * rr * 0.55, rr * 0.55), "eixo": Vector2(sx, 0.4).normalized()}


func _matriz(data: WorldData) -> void:
	_strip(_border(EDGE, 3.0), 2.5, "passeio", true)
	var aw := clampf(hw * 0.26, 5.0, 8.0)
	_strip(PackedVector2Array([Vector2(0, hd - EDGE), Vector2(0, 0), Vector2(0, -hd + EDGE)]), aw, "passeio")
	var cr := clampf(minf(hd * 0.50, (hw - aw * 0.5 - 2.5) * 0.48), 5.5, 9.5)
	var cx := (hw + aw * 0.5 - 1.5) * 0.5
	for s: float in [-1.0, 1.0]:
		_strip(PackedVector2Array([Vector2(0, 0), Vector2(s * (hw - EDGE), 0)]), 3.2, "caminho")
		_disc(Vector2(s * cx, 0), cr)
	var side := 1.0 if semente % 2 == 0 else -1.0
	var a := Vector2(side * cx, 0)
	var b := Vector2(-side * cx, 0)
	if relief(data, a, 4.0) < 0.7 and cr >= 6.0:
		coreto = a
		_obj("coreto", a, face(Vector2(-side, 0)), 4.4)
	else:
		_seat_tree(a, "figueira", true)
	if relief(data, b, 4.0) < 0.5 and cr >= 6.0:
		fonte = b
		_obj("chafariz_pedra", b, 0.0, 4.5)
	else:
		_obj("obelisco", b, 0.0, 2.4)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var q := Vector2(s * cx, 0) + Vector2(s * 0.0, t) * (cr - 0.7)
			_obj("banco_curvo", q, face(Vector2(s * cx, 0) - q), 0.0)
	# palmeiras imperiais dos dois lados da alameda, com bancos no meio de cada vão
	var n := maxi(2, int((hd * 2.0 - 6.0) / 7.5))
	for i in n + 1:
		var y := lerpf(-hd + 4.2, hd - 4.2, float(i) / n)
		for s: float in [-1.0, 1.0]:
			var q := Vector2(s * (aw * 0.5 + 1.1), y)
			if absf(y) > 2.6:
				plantas.append({"sp": estilo["palmeira"], "p": q, "s": 0.92 + 0.08 * ((i * 7 + int(s)) % 3)})
				solidos.append({"p": q, "r": 0.4})
			if i < n:
				var by := y + (hd * 2.0 - 8.4) / n * 0.5
				if absf(by) > 3.2:
					_obj(estilo["banco"], Vector2(s * (aw * 0.5 - 0.55), by), face(Vector2(-s, 0)), 0.0)
	inicio = Vector2(0, hd * 0.45)
	bando = {"p": Vector2(0, -hd * 0.42), "eixo": Vector2(0, 1)}


func _bairro(data: WorldData) -> void:
	_strip(_border(EDGE, 4.0), 2.5, "passeio", true)
	var sx := 1.0 if semente % 2 == 0 else -1.0
	# quadra poliesportiva no canto do fundo, com alambrado
	var qw := minf(24.0, hw * 1.0)
	var qd := qw * 0.56
	if qd > hd * 0.95:
		qd = hd * 0.95
		qw = qd / 0.56
	var qc := Vector2(sx * (hw - EDGE * 2.0 - 2.0 - qw * 0.5), -hd + EDGE * 2.0 + 2.0 + qd * 0.5)
	var court := qw >= 15.0 and relief(data, qc, qd * 0.6) < FLAT
	var gate := Vector2(qc.x - sx * qw * 0.28, qc.y + qd * 0.5)
	if court:
		manchas.append({"poly": rect(qc, qw, qd), "tipo": "quadra", "c": qc, "w": qw, "d": qd, "cor": semente % 3})
		_fence(qc, qw, qd, gate)
		_obj("trave_futebol", qc + Vector2(qw * 0.5 - 0.9, 0), face(Vector2(-1, 0)), 0.0)
		_obj("trave_futebol", qc - Vector2(qw * 0.5 - 0.9, 0), face(Vector2(1, 0)), 0.0)
	# roda central embaixo da árvore grande, com caminhos em curva até as esquinas
	var cc := Vector2(-sx * hw * 0.26, hd * 0.16)
	var rr := clampf(minf(hw * 0.2, hd * 0.32), 4.6, 7.0)
	_disc(cc, rr)
	_seat_tree(cc, "mangueira", true)
	var side := Vector2(-sx, 0)
	_strip(curve([Vector2(-sx * hw * 0.52, hd - EDGE), Vector2(-sx * hw * 0.44, hd * 0.64), cc + Vector2(-sx * 0.3, 1.0).normalized() * rr * 0.9]), 2.6, "caminho")
	_strip(curve([Vector2(sx * hw * 0.46, hd - EDGE), Vector2(sx * hw * 0.30, hd * 0.52), cc + Vector2(sx, 0.35).normalized() * rr * 0.9]), 2.6, "caminho")
	_strip(curve([Vector2(-sx * (hw - EDGE), -hd * 0.42), Vector2(-sx * hw * 0.66, -hd * 0.30), cc + (side + Vector2(0, -0.7)).normalized() * rr * 0.9]), 2.4, "caminho")
	if court:
		_strip(curve([cc + Vector2(sx, -0.25).normalized() * rr * 0.9, Vector2(gate.x, gate.y + 2.6), gate]), 2.4, "caminho")
	else:
		_strip(curve([cc + Vector2(sx, -0.5).normalized() * rr * 0.9, Vector2(sx * hw * 0.35, -hd * 0.25), Vector2(sx * hw * 0.5, -hd + EDGE)]), 2.4, "caminho")
	inicio = Vector2(sx * hw * 0.30, hd * 0.52)
	bando = {"p": cc + Vector2(sx * 0.8, 0.75).normalized() * (rr - 1.2), "eixo": Vector2(sx, 0.35).normalized()}


func _fence(c: Vector2, w: float, d: float, gate: Vector2) -> void:
	for side in 4:
		var along := Vector2(1, 0) if side % 2 == 0 else Vector2(0, 1)
		var span := (w if side % 2 == 0 else d) + 0.6
		var out := Vector2(0, -1 if side == 0 else 1) if side % 2 == 0 else Vector2(-1 if side == 1 else 1, 0)
		var mid := c + out * ((d if side % 2 == 0 else w) * 0.5 + 0.3)
		var n := maxi(1, roundi(span / 3.0))
		for i in n:
			var p := mid + along * ((i + 0.5) / n - 0.5) * span
			if p.distance_to(gate) < 1.7:
				continue
			objetos.append({"id": "alambrado_quadra", "p": p, "yaw": face(out), "vi": 0, "sx": span / n / 3.0})


func _moderna(data: WorldData) -> void:
	_strip(_border(EDGE, 1.5), 2.5, "passeio", true)
	var sx := 1.0 if semente % 2 == 0 else -1.0
	# esplanada em faixas inclinadas de placas claras e escuras, cortando a praça de rua a rua
	var tilt := sx * 0.42
	var dir := Vector2(0, 1).rotated(tilt)
	var nrm := dir.orthogonal()
	var inner := rect(Vector2.ZERO, hw * 2.0 - EDGE * 4.0 + 0.2, hd * 2.0 - EDGE * 4.0 + 0.2)
	var offs := [-9.0, -4.0, 1.0, 6.0, 11.0]
	var tones := [0, 1, 0, 2, 0]
	for i in 5:
		var band := rect(nrm * float(offs[i]), 5.02, hd * 4.0, tilt)
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(band, inner):
			manchas.append({"poly": piece, "tipo": "placas", "cor": tones[i]})
	# espelho d'água acompanhando a faixa, com bancos dos dois lados
	var pc := nrm * 1.0
	var plen := minf(hd * 1.05, 24.0)
	if relief(data, pc, plen * 0.4) < FLAT:
		agua.append({"poly": rect(pc, 3.4, plen, tilt), "tipo": "espelho"})
	for i in 3:
		var t := (i - 1) * plen * 0.32
		for s: float in [-1.0, 1.0]:
			_obj(estilo["banco"], pc + dir * t + nrm * s * 3.0, face(nrm * -s), 0.0)
	# duas clareiras redondas ligadas à esplanada e às ruas do lado
	for s: float in [-1.0, 1.0]:
		var c := Vector2(s * hw * 0.62, -s * sx * hd * 0.18)
		_disc(c, minf(hd * 0.36, 7.0), "caminho")
		_strip(PackedVector2Array([c, Vector2(s * (hw - EDGE), c.y)]), 3.0, "caminho")
		_strip(PackedVector2Array([c, Vector2(s * 4.0, c.y)]), 3.0, "caminho")
	var sc := Vector2(sx * hw * 0.62, -hd * 0.18)
	_obj("escultura_aneis", sc, _r.randf() * TAU, 2.3)
	_seat_tree(Vector2(-sc.x, -sc.y), "oiti", false)
	# jardineiras de granito em xadrez na esplanada
	for i in 4:
		var q := nrm * (-8.2 if i % 2 == 0 else 9.6) + dir * ((i - 1.5) * hd * 0.36)
		if inside(q, 5.0):
			_planter(q, tilt + PI * 0.5)
	inicio = nrm * 5.4 + dir * hd * 0.2
	bando = {"p": nrm * 6.0 - dir * hd * 0.35, "eixo": dir}


func _planter(p: Vector2, turn: float) -> void:
	_obj("jardineira_granito", p, -turn, 2.0)
	for k in 7:
		var q := p + Vector2((k - 3) * 0.45, 0.24 if k % 2 else -0.24).rotated(turn)
		plantas.append({"sp": estilo["baixa"] if k % 3 else (estilo["flores"] as Array)[0], "p": q, "s": 0.75, "y": 0.42})


func _largo() -> void:
	# chão todo calçado com pinturas grandes; a árvore no meio, o mural no fundo e as luzes no alto
	manchas.append({"poly": rect(Vector2.ZERO, hw * 2.0, hd * 2.0), "tipo": "bloco", "cor": 0})
	var sx := 1.0 if semente % 2 == 0 else -1.0
	var cc := Vector2(-sx * hw * 0.22, hd * 0.05)
	for k in 7:
		var c := Vector2(_r.randf_range(-0.8, 0.8) * hw, _r.randf_range(-0.7, 0.75) * hd)
		var r := minf(_r.randf_range(1.5, 3.4), minf(hw - absf(c.x), hd - absf(c.y)) - 0.2)
		if r > 0.8:
			manchas.append({"poly": circle(c, r, 36), "tipo": "tinta", "cor": k})
	_seat_tree(cc, String((estilo["arvores"] as Array)[semente % 3]), false)
	_obj("mural_comunidade", Vector2(cc.x + sx * 1.0, -hd + 0.5), 0.0, 0.0)
	_obj("varal_luzes", Vector2(cc.x + sx * hw * 0.42, hd * 0.30), sx * 0.16)
	_obj("varal_luzes", Vector2(cc.x + sx * hw * 0.42, -hd * 0.34), -sx * 0.12)
	_obj("mesa_redonda_praca", Vector2(sx * hw * 0.62, hd * 0.52), 0.3, 1.4)
	_obj("mesa_redonda_praca", Vector2(sx * hw * 0.30, hd * 0.10), 0.9, 1.4)
	_obj("cruzeiro_praca", Vector2(-sx * (hw - 1.6), -hd + 1.6), 0.0, 1.2)
	var toys := Vector2(sx * (hw - 2.6), -hd * 0.42)
	_obj("gira_gira" if hw < 12.0 else "brinquedao", toys if hw < 12.0 else toys - Vector2(sx * 0.6, 0.6), PI * 0.5 * -sx, 1.8)
	for s: float in [-1.0, 1.0]:
		_obj(estilo["banco"], Vector2(s * hw * 0.5, hd - 0.9), PI, 0.0)
	inicio = Vector2(sx * hw * 0.05, hd * 0.6)
	bando = {"p": Vector2(sx * hw * 0.1, hd * 0.62), "eixo": Vector2(1, 0)}
	pontos.append({"p": Vector2(sx * hw * 0.62, hd * 0.52), "tipo": "mesa"})


func _seat_tree(p: Vector2, sp: String, big: bool) -> void:
	_obj("gola_banco_grande" if big else "gola_banco", p, 0.0, 2.6 if big else 1.8)
	plantas.append({"sp": sp, "p": p, "s": 1.0, "y": 0.25})


# ------------------------------------------------------------------ cantos equipados

const ROOM := {"parquinho": 5.2, "academia": 3.9, "mesas": 3.4, "quiosque": 3.4}


func _clear_of_paths(p: Vector2, gap: float) -> bool:
	for f: Dictionary in faixas:
		var pts: PackedVector2Array = f["pts"]
		for i in pts.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_to(p) < float(f["w"]) * 0.5 + gap:
				return false
	return true


func _free(p: Vector2, r: float) -> bool:
	return inside(p, r + 2.6) and paved(p) > r and blocked(p) > r


## Parquinho, academia, mesas e quiosque nos maiores vãos do gramado, cada um no seu piso e ligado
## ao caminho mais próximo.
func _corners() -> void:
	var spots: Array = []
	var x := -hw + 4.0
	while x <= hw - 4.0:
		var y := -hd + 4.0
		while y <= hd - 4.0:
			var p := Vector2(x, y)
			var room := minf(minf(paved(p), blocked(p)), minf(hw - 2.6 - absf(x), hd - 2.6 - absf(y)))
			if room > 2.6:
				spots.append([room, p])
			y += 1.5
		x += 1.5
	var placed: Array = []
	for role: String in estilo["cantos"]:
		var want: float = ROOM[role]
		for shrink: float in [1.0, 0.8]:
			var r := want * shrink
			var best := Vector2.INF
			var score := INF
			for s: Array in spots:
				var p: Vector2 = s[1]
				if float(s[0]) < r + 0.4:
					continue
				var ok := true
				for q: Array in placed:
					if p.distance_to(q[0]) < r + float(q[1]) + 1.0:
						ok = false
						break
				# o menor vão que serve: deixa os grandes para quem precisa
				if ok and float(s[0]) < score:
					score = s[0]
					best = p
			if best != Vector2.INF:
				placed.append([best, r])
				_corner(role, best, r)
				break


func _corner(role: String, c: Vector2, r: float) -> void:
	var q := _nearest_path(c)
	var to := (q - c).normalized()
	_strip(PackedVector2Array([c + to * (r - 0.4), q]), 1.8, "caminho")
	var yaw := face(to)
	var side := to.orthogonal()
	var kit: Dictionary = (DB.street.get("mapa_gerado", {}) as Dictionary).get("praca", {})
	match role:
		"parquinho":
			manchas.append({"poly": _blob(c, r), "tipo": "borracha", "cor": semente % 5})
			manchas.append({"poly": _blob(c - to * r * 0.12 + side * r * 0.25, r * 0.5), "tipo": "borracha", "cor": semente % 5 + 1})
			_obj("brinquedao", c - to * r * 0.36, yaw, 2.9)
			var toys: Array = kit.get("parquinho", [])
			if not toys.is_empty():
				_obj(String(toys[0]), c + side * r * 0.58 + to * r * 0.36, yaw + PI * 0.5, 1.2)
				_obj(String(toys[1 % toys.size()]), c - side * r * 0.5 + to * r * 0.42, yaw, 1.2)
		"academia":
			_disc(c, r, "centro" if tema == "bairro" else "caminho")
			var items: Array = kit.get("academia", [])
			for k in mini(items.size(), 4):
				var d := Vector2.from_angle(k * TAU / 4.0 + PI * 0.25).rotated(-yaw)
				_obj(String(items[k]), c + d * r * 0.58, face(-d), 0.8)
		"mesas":
			_disc(c, r, "centro")
			_obj("mesa_redonda_praca", c - side * r * 0.45, yaw, 1.4)
			_obj(String(kit.get("mesas", "")), c + side * r * 0.45 + to * r * 0.3, yaw, 1.2)
			_obj(String(kit.get("mesas", "")), c + side * r * 0.45 - to * r * 0.42, yaw, 1.2)
			pontos.append({"p": c - side * r * 0.45, "tipo": "mesa"})
		"quiosque":
			_disc(c, r, "centro")
			_obj(String(kit.get("quiosque", "")), c - to * r * 0.35, yaw, 2.0)
			_obj(String(kit.get("bicicletario", "")), c + side * r * 0.62 + to * r * 0.35, yaw, 0.9)
			_obj(String(kit.get("coleta", "")), c - side * r * 0.66 + to * r * 0.35, yaw, 0.9)
			pontos.append({"p": c + to * r * 0.5, "tipo": "fila"})


func _blob(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var ph := _r.randf() * TAU
	for i in 40:
		var t := i * TAU / 40.0
		out.append(c + Vector2.from_angle(t) * r * (0.92 + 0.08 * sin(3.0 * t + ph)))
	return out


# ------------------------------------------------------------------ bancos, canteiros, árvores e luz

## Bancos ao longo dos caminhos internos, de costas para o gramado, alternando os lados.
func _benches() -> void:
	if tema == "largo":
		return
	var hand := 1.0
	for f: Dictionary in faixas:
		if f["piso"] != "caminho" or float(f["w"]) < 2.0:
			continue
		var pts: PackedVector2Array = f["pts"]
		var run := 3.5
		for i in pts.size() - 1:
			var len := pts[i].distance_to(pts[i + 1])
			while run <= len:
				var p := pts[i].lerp(pts[i + 1], run / len)
				run += 7.0
				var n := (pts[i + 1] - pts[i]).normalized().orthogonal() * hand
				var q := p + n * (float(f["w"]) * 0.5 + 0.45)
				if inside(q, 3.0) and paved(q) > 0.2 and blocked(q) > 1.2 and _apart(q, 3.0):
					_obj(String(estilo["banco"]), q, face(-n), 0.0)
					pontos.append({"p": p + n * 0.2, "tipo": "banco"})
					hand = -hand
			run -= len


func _apart(p: Vector2, gap: float) -> bool:
	for o: Dictionary in objetos:
		if p.distance_squared_to(o["p"]) < gap * gap:
			return false
	return true


## Canteiros na beira do piso: arcos em volta dos centros e faixas junto dos caminhos largos, com
## cerca de arbusto aparado do lado de fora e flores do lado de dentro.
func _beds() -> void:
	if tema == "largo":
		return
	var found: Array = []
	for d: Dictionary in discos:
		if d["piso"] != "centro" or float(d["r1"]) < 4.4:
			continue
		var c: Vector2 = d["c"]
		var r0 := float(d["r1"]) + 0.35
		var n := 48
		var ok: Array = []
		for i in n:
			var t := (i + 0.5) * TAU / n
			var good := true
			for r: float in [r0 + 0.1, r0 + 1.9]:
				var q := c + Vector2.from_angle(t) * r
				if not inside(q, 3.0) or paved(q) < 0.25 or blocked(q) < 0.5 or not _apart(q, 1.3):
					good = false
			ok.append(good)
		var first := ok.find(false)
		var a := -1
		for i in range(n + 1):
			var k := (first + i) % n if first >= 0 else i
			var good: bool = ok[k] if i < n else false
			if good and a < 0:
				a = i
			elif not good and a >= 0:
				if i - a >= 6:
					found.append([c, r0, (first if first >= 0 else 0) + a, i - a, n])
				a = -1
	var flowers: Array = estilo["flores"]
	for k in found.size():
		var b: Array = found[k]
		var c: Vector2 = b[0]
		var a0 := float(b[2]) * TAU / float(b[4])
		var span := float(b[3]) * TAU / float(b[4])
		_bed_arc(c, float(b[1]), a0 + 0.03, span - 0.06, String(flowers[k % flowers.size()]), String(flowers[(k + 1) % flowers.size()]))
	if tema == "matriz":
		_parterres(flowers)


func _bed_arc(c: Vector2, r0: float, a0: float, span: float, f0: String, f1: String) -> void:
	var n := maxi(4, int(span * r0 / 0.9))
	var poly := PackedVector2Array()
	for i in n + 1:
		poly.append(c + Vector2.from_angle(a0 + span * i / n) * (r0 + 1.75))
	for i in n + 1:
		poly.append(c + Vector2.from_angle(a0 + span * (n - i) / n) * r0)
	manchas.append({"poly": poly, "tipo": "canteiro", "cor": 0})
	var rows := [[r0 + 1.42, 0.62, String(estilo["cerca"])], [r0 + 0.86, 0.5, f1], [r0 + 0.36, 0.46, f0]]
	for row: Array in rows:
		var m := maxi(2, int(span * float(row[0]) / float(row[1])))
		for i in m:
			var t := a0 + span * (i + 0.5) / m
			plantas.append({"sp": row[2], "p": c + Vector2.from_angle(t) * float(row[0]), "s": _r.randf_range(0.85, 1.08)})


## Jardim francês da praça da matriz: quadros de buxinho com flor dentro, entre a alameda e os pátios.
func _parterres(flowers: Array) -> void:
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var c := Vector2(s * hw * 0.42, t * (hd - 5.4))
			for wide: float in [9.0, 6.0]:
				var poly := rect(c, wide, 3.6)
				var fits := true
				for q in poly:
					if paved(q) < 0.3 or blocked(q) < 0.4 or not inside(q, 2.8):
						fits = false
				if not fits:
					continue
				manchas.append({"poly": poly, "tipo": "canteiro", "cor": 0})
				var nx := int(wide / 0.6)
				for i in nx:
					for e: float in [-1.0, 1.0]:
						plantas.append({"sp": estilo["cerca"], "p": c + Vector2((i + 0.5) / nx * wide - wide * 0.5, e * 1.45), "s": 0.8})
				for i in 5:
					for e: float in [-1.0, 1.0]:
						plantas.append({"sp": estilo["cerca"], "p": c + Vector2(e * (wide * 0.5 - 0.35), (i - 2) * 0.6), "s": 0.8})
				for i in int((wide - 1.6) / 0.5):
					for j in 4:
						var p := Vector2(-(wide - 1.6) * 0.5 + (i + 0.5) * 0.5, (j - 1.5) * 0.5)
						var pick := 0 if absf(p.x) + absf(p.y) < 1.6 else 1
						plantas.append({"sp": flowers[pick % flowers.size()], "p": c + p, "s": _r.randf_range(0.85, 1.05)})
				break


## Árvores de sombra espalhadas pelo gramado com distância entre si, longe do piso e da quadra.
func _trees() -> void:
	if tema == "largo":
		return
	var shade: Array = estilo["arvores"]
	var show: Array = estilo["destaque"]
	var gap := float(estilo["espaco_arvores"])
	var spots: Array[Vector2] = []
	for p: Dictionary in plantas:
		if not (p["sp"] == estilo["cerca"] or p["sp"] == estilo["baixa"] or p["sp"] in (estilo["flores"] as Array)):
			spots.append(p["p"])
	var tries := int(hw * hd * 0.5)
	var bloom := semente % show.size()
	var count := 0
	for k in tries:
		var p := Vector2(_r.randf_range(-1, 1) * (hw - 3.2), _r.randf_range(-1, 1) * (hd - 3.2))
		if paved(p) < 0.9 or blocked(p) < 1.3 or not _apart(p, 2.0):
			continue
		var ok := true
		for q in spots:
			if q.distance_squared_to(p) < gap * gap:
				ok = false
				break
		if not ok:
			continue
		spots.append(p)
		count += 1
		var sp := String(show[bloom]) if count % 3 == 0 else String(shade[_r.randi() % shade.size()])
		if tema == "jardim" and count % 7 == 0:
			sp = String(estilo["palmeira"])
		plantas.append({"sp": sp, "p": p, "s": _r.randf_range(0.8, 1.1)})
		solidos.append({"p": p, "r": 0.5})
	# moitas soltas no pé de algumas árvores
	for q in spots.duplicate():
		if _r.randf() < 0.45:
			for i in 4:
				var m: Vector2 = q + Vector2.from_angle(i * 2.4 + q.x) * _r.randf_range(0.9, 1.5)
				if paved(m) > 0.5 and blocked(m, true) > -0.4 and inside(m, 2.8) and _apart(m, 1.0):
					plantas.append({"sp": estilo["baixa"], "p": m, "s": _r.randf_range(0.7, 1.05)})
	if not agua.is_empty() and agua[0]["tipo"] == "lago":
		_shore(agua[0]["poly"])


## Beira do lago: pedras, taboa e samambaia em grupos, com vãos para ver a água.
func _shore(poly: PackedVector2Array) -> void:
	var n := poly.size()
	for i in n:
		var g := sin(i * TAU / n * 3.0 + float(semente % 7))
		if g < 0.05:
			continue
		var out := (poly[i] - (poly[(i + n / 2) % n])).normalized()
		var p := poly[i] + out * _r.randf_range(0.35, 0.8)
		var pick := _r.randf()
		if pick < 0.28:
			plantas.append({"sp": "rocha", "p": p, "s": _r.randf_range(0.22, 0.42)})
		elif pick < 0.7:
			plantas.append({"sp": estilo["baixa"], "p": p, "s": _r.randf_range(0.8, 1.15)})
		else:
			plantas.append({"sp": "samambaia", "p": p, "s": _r.randf_range(0.6, 0.9)})
		if g > 0.6:
			plantas.append({"sp": "taboa", "p": poly[i] - out * 0.5, "s": _r.randf_range(0.55, 0.8)})


## Luz a cada doze metros na beira do piso.
func _lamps() -> void:
	var gap := 13.0 if tema != "largo" else 9.0
	var tries: Array = []
	if tema == "largo":
		tries = [Vector2(-hw + 0.8, hd - 0.8), Vector2(hw - 0.8, hd - 0.8)]
	for f: Dictionary in faixas:
		var pts: PackedVector2Array = f["pts"]
		var border: bool = f["laco"] and f["piso"] == "passeio"
		for i in range(0, pts.size() - 1):
			var m := maxi(1, int(pts[i].distance_to(pts[i + 1]) / 2.0))
			for k in m:
				var n := (pts[i + 1] - pts[i]).normalized().orthogonal()
				var p := pts[i].lerp(pts[i + 1], float(k) / m)
				if n.dot(p) > 0.0 and border:
					n = -n
				tries.append(p + n * (float(f["w"]) * 0.5 + 0.35))
	for q: Vector2 in tries:
		if tema != "largo" and (paved(q) < 0.15 or blocked(q) < 0.5):
			continue
		if not inside(q, 0.5) or not _apart(q, 1.5):
			continue
		var ok := true
		for l: Dictionary in luzes:
			if (l["p"] as Vector2).distance_squared_to(q) < gap * gap:
				ok = false
				break
		for p: Dictionary in plantas:
			if (p["p"] as Vector2).distance_squared_to(q) < 0.7:
				ok = false
				break
		if ok:
			luzes.append({"p": q, "yaw": face(_nearest_path(q) - q) if not faixas.is_empty() else PI})


func _spots() -> void:
	for f: Dictionary in faixas:
		var pts: PackedVector2Array = f["pts"]
		for i in range(2, pts.size() - 2, 7):
			if blocked(pts[i]) > 1.2 and inside(pts[i], 2.0):
				pontos.append({"p": pts[i], "tipo": "caminho"})
	for d: Dictionary in discos:
		for k in 5:
			var q: Vector2 = (d["c"] as Vector2) + Vector2.from_angle(k * TAU / 5.0 + 0.4) * float(d["r1"]) * 0.78
			if blocked(q) > 0.9:
				pontos.append({"p": q, "tipo": "centro"})
	pista = _border(EDGE, 5.0) if tema != "largo" else _border(1.6, 3.0)


# ------------------------------------------------------------------ para os moradores

## Ponto de encontro número salt (o mesmo número dá sempre o mesmo lugar).
func gather(salt: int) -> Vector3:
	if pontos.is_empty():
		return world(inicio)
	return world(pontos[posmod(hash(salt), pontos.size())]["p"])


## Leva um ponto qualquer para o lugar livre mais perto (fora da água, do canteiro e do coreto).
func settle(q: Vector3) -> Vector3:
	var p := local(q)
	if not inside(p):
		return q
	for ring in 9:
		for k in (1 if ring == 0 else 10):
			var t := p + Vector2.from_angle(k * TAU / 10.0 + ring * 0.3) * ring * 0.9
			if inside(t, 0.4) and blocked(t) > 0.45 and _off_court(t):
				var w := world(t)
				w.y = q.y
				return w
	var home := world(inicio)
	home.y = q.y
	return home


func _off_court(p: Vector2) -> bool:
	for m: Dictionary in manchas:
		if m["tipo"] == "quadra" and Geometry2D.is_point_in_polygon(p, m["poly"]):
			return false
	return true
