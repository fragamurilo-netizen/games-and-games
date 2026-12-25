class_name HairSim
extends RefCounted
## Física do cabelo comprido: rabo de cavalo, trança e cabelo solto. Cada penteado tem uma ou três correntes de poucos
## pontos presas à cabeça; o que as move é o andar medido do corpo (inércia, ar, peso), sem ler a animação. O shader
## fios.gdshader dobra as fitas pela corrente. Os penteados e onde a corrente passa estão em HairCards.
##
## Só de perto e do nível Alta para cima. Longe, e nos níveis Baixa e Média, o cabelo segue a cabeça como peça rígida.
## Aguenta quadro alternado (o tempo é o que o atleta andou, não o do relógio), câmera lenta, replay e troca de lugar.

const STEP := 1.0 / 110.0
const GRAV := Vector3(0, -9.8, 0)
const COLS := 7                        # mapa das costas: colunas de ombro a ombro, linhas da cintura à nuca
const ROWS := 9
const T0 := 0.30
const T1 := 1.12

static var on := true
static var force := false              # testes sem tela
var force_me := false                  # foto de teste: vale a qualquer distância
static var cost_us := 0.0              # tempo do último passo de todos (para medir)
static var _list: Array[HairSim] = []
static var _back := PackedInt32Array()     # pares (casa do mapa, vértice do molde)
static var _skull := PackedInt32Array()

var who: Athlete
var mat: ShaderMaterial
var dt := 0.0                          # tempo que o corpo andou desde o último passo
var w := 0.0                           # quanto a física aparece (entra e sai aos poucos com a distância)
var tail := true
var nc := 1                            # correntes
var nn := 6                            # pontos em cada uma
var drag := 0.2
var ks := PackedFloat32Array()         # rigidez de cada ponto em relação à cabeça
var kb := 30.0                         # e em relação ao trecho anterior
var kd := 4.0                          # atrito entre um trecho e o seguinte: apaga o tremor
var cap := PackedFloat32Array()        # maior distância do repouso
var gc := PackedFloat32Array()         # parte do peso que o penteado já segura em repouso
var rest := PackedVector3Array()       # repouso, a partir do osso da cabeça
var seg := PackedVector3Array()
var ln := PackedFloat32Array()
var rad := PackedFloat32Array()        # folga até as costas
var rah := PackedFloat32Array()        # folga até a cabeça
var hc := Vector3.ZERO                 # cabeça como elipsoide, no osso
var he := Vector3.ONE
var grid := PackedFloat32Array()       # fundura das costas, no osso do peito
var gx := 0.2
var gy0 := 0.0
var gy1 := 1.0
var p := PackedVector3Array()          # posição a partir da cabeça, sem girar com ela
var v := PackedVector3Array()          # velocidade no mundo
var _x0 := PackedVector3Array()
var _o := Vector3.ZERO
var _q := Quaternion.IDENTITY
var _vh := Vector3.ZERO
var _fresh := 2                        # 2 recomeça do repouso, 1 falta medir a velocidade, 0 andando
var _rows := PackedVector4Array()


# ------------------------------------------------------------------ medidas do corpo

## Vértices das costas e do crânio, medidos uma vez num corpo de referência.
static func warm_up(P: PackedVector3Array, L: Dictionary, arm: PackedFloat32Array, head: PackedFloat32Array) -> void:
	var v_: PackedInt32Array = MhBase._parts["pele"]["v"]
	var crotch := float(L["crotch"])
	var torso := float(L["torso"])
	var hd: Vector3 = L["head"]
	for i in v_:
		var q := P[i]
		var t := (q.y - crotch) / torso
		var x := q.x / (float(L["sh_x"]) * 1.15)
		if head[i] > 0.7 and q.y > hd.y + 0.02 and absf(q.x) < 0.075:
			_skull.append(i)
		if head[i] < 0.5 and arm[i] < 0.6 and absf(x) < 1.08 and t > T0 - 0.06 and t < T1 + 0.05:
			var c := clampi(int(round((x + 1.0) * 0.5 * (COLS - 1))), 0, COLS - 1)
			var r := clampi(int(round((t - T0) / (T1 - T0) * (ROWS - 1))), 0, ROWS - 1)
			_back.append(r * COLS + c)
			_back.append(i)


## Costas e cabeça de uma pessoa. gp: ossos em repouso.
static func measure(P: PackedVector3Array, L: Dictionary, gp: Array) -> Dictionary:
	var ch: Vector3 = gp[AthleteBody.Bn.PEITO]
	var hd: Vector3 = gp[AthleteBody.Bn.CABECA]
	var g := PackedFloat32Array()
	g.resize(COLS * ROWS)
	g.fill(9.0)
	for k in range(0, _back.size(), 2):
		var z := P[_back[k + 1]].z - ch.z
		if z < g[_back[k]]:
			g[_back[k]] = z
	# casas vazias: ao lado e acima do ombro não há corpo; a borda recua aos poucos para não virar degrau
	for r in ROWS:
		for c in COLS:
			var i := r * COLS + c
			if g[i] > 8.0:
				var m := 9.0
				if c > 0:
					m = minf(m, g[i - 1] + 0.05)
				if r > 0:
					m = minf(m, g[i - COLS] + 0.05)
				if c < COLS - 1 and g[i + 1] < 8.0:
					m = minf(m, g[i + 1] + 0.05)
				g[i] = m if m < 8.0 else 0.10
	var lo := Vector3(9, 99, 9)
	var hi := -lo
	for i in _skull:
		var q := P[i] - hd
		lo = lo.min(q)
		hi = hi.max(q)
	# o rosto fica de fora: o elipsoide é o crânio
	hi.z = minf(hi.z, lo.z + (hi.y - lo.y) * 1.30)
	var e := (hi - lo) * 0.5
	return {"g": g, "x": float(L["sh_x"]) * 1.15, "y0": float(L["crotch"]) + T0 * float(L["torso"]) - ch.y, "y1": float(L["crotch"]) + T1 * float(L["torso"]) - ch.y,
		"c": (hi + lo) * 0.5 - Vector3(0, e.y * 0.35, 0), "e": Vector3(e.x, e.y * 1.35, e.z)}


# ------------------------------------------------------------------ liga e desliga

## d: o que HairCards.chain() devolveu para este corpo.
static func dress(a: Athlete, d: Dictionary, m: ShaderMaterial) -> void:
	if d.is_empty() or not on or not Gfx.at(Gfx.ALTA) or (DisplayServer.get_name() == "headless" and not force):
		return
	var h := HairSim.new()
	h.who = a
	h.mat = m
	h._setup(d)
	a.hair = h
	Cloth._lock.lock()
	_list.append(h)
	Cloth._lock.unlock()
	Cloth._wake.call_deferred()


func _setup(d: Dictionary) -> void:
	tail = d["rabo"]
	nc = d["correntes"]
	nn = d["pontos"]
	drag = d["ar"]
	ks = d["rigidez"]
	kb = d.get("dobra", 0.0)
	gc = d["segura"]
	rest = d["nos"]
	var bd: Dictionary = d["corpo"]
	grid = bd["g"]
	gx = bd["x"]
	gy0 = bd["y0"]
	gy1 = bd["y1"]
	hc = bd["c"]
	he = bd["e"]
	var n := rest.size()
	seg.resize(n)
	p.resize(n)
	v.resize(n)
	_x0.resize(n)
	ln.resize(n)
	rad.resize(n)
	rah.resize(n)
	cap.resize(n)
	_rows.resize(n * 3)
	var gp: Array = who.gp
	var off: Vector3 = (gp[AthleteBody.Bn.CABECA] as Vector3) - (gp[AthleteBody.Bn.PEITO] as Vector3)
	var fat: float = d["grossura"]
	for i in n:
		if i % nn > 0:
			seg[i] = rest[i] - rest[i - 1]
			ln[i] = maxf(seg[i].length(), 0.004)
			cap[i] = cap[i - 1] + ln[i] * float(d["limite"])
		# o penteado em repouso manda: a folga nunca o empurra
		var k := float(i % nn) / (nn - 1)
		var want := fat * sin(PI * clampf(k * 0.85 + 0.1, 0.0, 1.0))
		var q := rest[i] + off
		rad[i] = clampf(_depth(q.x, q.y) - q.z, -0.02, want + 0.012)
		var s := (rest[i] - hc)
		rah[i] = clampf((s.length() * (1.0 - 1.0 / maxf((s / he).length(), 0.01))), -0.03, want)


static func _drop(a: Athlete) -> void:
	Cloth._lock.lock()
	_list = _list.filter(func(h: HairSim) -> bool: return h.who != a)
	Cloth._lock.unlock()


# ------------------------------------------------------------------ passo

static func tick() -> void:
	if _list.is_empty():
		return
	var us := Time.get_ticks_usec()
	var far: float = Gfx.pick([0.0, 0.0, 15.0, 24.0, 32.0])
	var most: int = Gfx.pick([0, 0, 6, 10, 14])
	# os mais perto primeiro, quando há gente demais
	var near: Array = []
	Cloth._lock.lock()
	var all := _list.duplicate()
	Cloth._lock.unlock()
	for h: HairSim in all:
		var a := h.who
		if not is_instance_valid(a) or not a.is_inside_tree() or (h.dt <= 0.0 and h._fresh != 2):
			continue                     # parado no tempo: fica como está
		var d := a._cam_dist() if a.is_visible_in_tree() else 1e9
		if force or h.force_me:
			d = 1.0
		if d < far:
			near.append([d, h])
		elif h.w > 0.0:
			h._out(minf(h.dt, 0.1) * 4.0)
	if near.size() > most:
		near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for i in near.size():
		var h: HairSim = near[i][1]
		if i < most:
			h._advance(smoothstep(far, far * 0.8, near[i][0]))
		elif h.w > 0.0:
			h._out(minf(h.dt, 0.1) * 4.0)
	cost_us = Time.get_ticks_usec() - us


## Sai de cena sem estalo: a forma volta aos poucos para a rígida.
func _out(k: float) -> void:
	if k <= 0.0:
		return
	w = maxf(w - k, 0.0)
	if w <= 0.0:
		mat.set_shader_parameter("mechas", 0)
		_fresh = 2
		dt = 0.0
	else:
		_advance(w)


func _advance(want: float) -> void:
	if dt <= 0.0 and _fresh != 2:
		return
	var sk := who.sk
	var X := sk.global_transform
	var C := X
	for b in 3:
		C = C * sk.get_bone_pose(b)
	var H := C * sk.get_bone_pose(3) * sk.get_bone_pose(4)
	var q := H.basis.get_rotation_quaternion()
	var t := minf(dt, 0.12)
	var go := H.origin - _o
	if _fresh == 0 and ((go - _vh * dt).length() > 0.5 or q.angle_to(_q) > 0.9 + 14.0 * dt):
		_fresh = 2                       # corte, volta do replay, troca de lugar: começa de novo no lugar certo
	var n := p.size()
	if _fresh == 2:
		var B := Basis(q)
		_q = q
		for i in n:
			p[i] = B * rest[i]
			v[i] = Vector3.ZERO
		_vh = Vector3.ZERO
		var ci := C.affine_inverse()
		for k in 14:                     # assenta com o peso antes de aparecer
			_step(1.0 / 70.0, B, H, C, ci, 7.0)
		_fresh = 1
		w = want
	else:
		var vh := go / dt
		if _fresh == 1:
			v.fill(vh)
			_fresh = 0
		_vh = vh
		var m := clampi(int(ceil(t / STEP)), 1, 10)
		var ci := C.affine_inverse()
		for k in m:
			_step(t / m, Basis(_q.slerp(q, float(k + 1) / m)), H, C, ci, 1.2)
		w = move_toward(w, want, t * 3.0)
		for i in n:
			if not p[i].is_finite() or p[i].length_squared() > 4.0:
				_fresh = 2
				mat.set_shader_parameter("mechas", 0)
				return
	_o = H.origin
	_q = q
	dt = 0.0
	_show(X.basis.inverse(), X.basis.inverse() * (H.origin - X.origin), Basis(q))


func _step(h: float, B: Basis, H: Transform3D, C: Transform3D, ci: Transform3D, damp: float) -> void:
	var hb := H.basis.inverse()
	var up := -(B * GRAV)
	var soft := exp(-damp * h)
	var rub := 1.0 - exp(-kd * h)
	for c in nc:
		var o := c * nn
		p[o] = B * rest[o]
		v[o] = _vh
		var dir := B * seg[o + 1]
		for i in range(1, nn):
			var j := o + i
			var x := p[j]
			_x0[j] = x
			var r := v[j]
			# ar: o vento e a corrida
			var rel := Cloth.wind - r
			var acc := GRAV + up * gc[i] + (rel * (rel.length() * drag)).limit_length(55.0)
			# o rabo tenta seguir reto o trecho anterior; o cabelo solto volta ao lugar do penteado
			if tail:
				acc += (p[j - 1] + B * seg[j] - x) * ks[i] + (p[j - 1] + dir * (ln[j] / maxf(dir.length(), 0.001)) - x) * kb
				dir = x - p[j - 1]
			else:
				acc += (B * rest[j] - x) * ks[i]
			r = _vh + ((r - _vh) * soft + (v[j - 1] - r) * rub + acc * h).limit_length(9.0)
			p[j] = x + (r - _vh) * h
		# fios não esticam; duas passadas repartem o puxão, a última prende da raiz para a ponta
		for z in 2:
			for i in range(1, nn):
				var j := o + i
				var d := p[j] - p[j - 1]
				var l := maxf(d.length(), 1e-5)
				var e := d * ((l - ln[j]) / l)
				if i == 1:
					p[j] -= e
				else:
					p[j] -= e * 0.5
					p[j - 1] += e * 0.5
		for i in range(1, nn):
			var j := o + i
			var x := p[j]
			if not tail:
				var g := B * rest[j]
				x = g + (x - g).limit_length(cap[j])
			var s := hb * x
			if tail:
				# numa freada o rabo bate na cabeça, mas não passa por cima dela até o rosto
				var top := rest[o].z + 0.12 * ln[j] * i
				if s.z > top:
					s.z = top
					x = H.basis * s
			# crânio
			s -= hc
			var ee := he + Vector3.ONE * rah[j]
			var u := (s / ee).length()
			if u < 1.0 and u > 0.01:
				x = H.basis * (hc + s / u)
			# nuca, trapézio e costas, no osso do peito
			var y := ci * (x + H.origin)
			var z := _depth(y.x, y.y) - rad[j]
			if y.z > z and y.z < z + 0.16:
				x -= C.basis.z * (y.z - z)
			var d := x - p[j - 1]
			p[j] = p[j - 1] + d * (ln[j] / maxf(d.length(), 1e-5))
			v[j] = _vh + (p[j] - _x0[j]) / h


func _depth(x: float, y: float) -> float:
	var f := clampf((x / gx + 1.0) * 0.5, 0.0, 0.9999) * (COLS - 1)
	var g := (y - gy0) / (gy1 - gy0)
	var r := clampf(g, 0.0, 0.9999) * (ROWS - 1)
	var c0 := int(f)
	var r0 := int(r)
	var i := r0 * COLS + c0
	f -= c0
	return lerpf(lerpf(grid[i], grid[i + 1], f), lerpf(grid[i + COLS], grid[i + COLS + 1], f), r - r0) + maxf(g - 1.0, 0.0) * 0.5


## Leva a corrente para o shader: para cada ponto, o movimento do repouso até onde ele está, no espaço do esqueleto.
func _show(xi: Basis, ho: Vector3, B: Basis) -> void:
	var HB := xi * B
	for c in nc:
		for i in nn:
			var j := c * nn + i
			var r := HB * rest[j]
			var x := r.lerp(xi * p[j], w)
			var R := Basis.IDENTITY
			if tail and i > 0:
				var a := HB * (rest[mini(j + 1, c * nn + nn - 1)] - rest[j - 1])
				var b := xi * (p[mini(j + 1, c * nn + nn - 1)] - p[j - 1])
				if a.length_squared() > 1e-8 and b.length_squared() > 1e-8:
					R = Basis(Quaternion.IDENTITY.slerp(Quaternion(a.normalized(), b.normalized()), w))
			var o := ho + x - R * (ho + r)
			_rows[j * 3] = Vector4(R.x.x, R.y.x, R.z.x, o.x)
			_rows[j * 3 + 1] = Vector4(R.x.y, R.y.y, R.z.y, o.y)
			_rows[j * 3 + 2] = Vector4(R.x.z, R.y.z, R.z.z, o.z)
	mat.set_shader_parameter("mecha", _rows)
	mat.set_shader_parameter("mechas", nc)
	mat.set_shader_parameter("nos", nn)
