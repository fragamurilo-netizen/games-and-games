class_name HairSim
extends RefCounted
## Física dos cabelos curtos, dos cachos e das mechas compridas. Cada penteado tem de uma a três correntes de poucos
## pontos presas à cabeça; o que as move é o andar medido do corpo (inércia, ar, peso), sem ler a animação. O shader
## fios.gdshader dobra as fitas pela corrente. Os penteados e onde a corrente passa estão em HairCards.
##
## Na qualidade Média só as mechas longas próximas se movem. Na Baixa e ao longe, o cabelo segue a cabeça.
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
var compact := false                  # volume de cachos, coques, franjas
var _wet := 0.0
var _air_phase := 0.0
var _tuft_radius := 0.0
var _chest := Transform3D.IDENTITY     # cabeça no último quadro, em relação às costas
# Cápsulas do ombro até o cotovelo, na referência do tórax.
var _arms := PackedVector3Array()
var _previous_arms := PackedVector3Array()
var _sampled_arms := PackedVector3Array()
var _deltoid := 0.055
var _mean := PackedVector3Array()     # desvios das três mechas soltas em relação ao penteado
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
	if d.is_empty() or not on or not Gfx.at(Gfx.MEDIA) or (DisplayServer.get_name() == "headless" and not force):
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
	compact = d.get("curto", false)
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
	if not compact:
		_arms.resize(4)
		_previous_arms.resize(4)
		_sampled_arms.resize(4)
		_deltoid = clampf(gx * 0.281, 0.044, 0.076)
	gy0 = bd["y0"]
	gy1 = bd["y1"]
	hc = bd["c"]
	he = bd["e"]
	var n := rest.size()
	if compact:
		# A média de uma faixa curva pode cair dentro da cabeça.
		# Projeta a ponta para a superfície e orienta a mola pela normal.
		rest = rest.duplicate()
		for j in range(1, n, 2):
			var u := (rest[j] - hc) / he
			var normal := (u / he).normalized()
			var length := rest[j].distance_to(rest[j - 1])
			if u.length() < 1.08:
				rest[j] = hc + u.normalized() * he * 1.08
			rest[j - 1] = rest[j] - normal * length
	seg.resize(n)
	_mean.resize(nn)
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
	_tuft_radius = fat
	_air_phase = fposmod(float(who.spec.get("retrato", {}).get("fase", 0.0)), TAU)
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
	var far: float = Gfx.pick([0.0, 8.0, 15.0, 24.0, 32.0])
	var most: int = Gfx.pick([0, 3, 8, 12, 16])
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
		# Os poucos milímetros dos cortes curtos só aparecem nos closes.
		if h.compact:
			d *= 2.0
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
	# A água da chuva e do respingo vem do atleta, não do traje.
	# O mesmo teor usado no material reduz a área exposta ao vento.
	var water := maxf(float(who.kit.get("wet", 0.0)), float(who.body.get("cloth_water", 0.0)))
	_wet = clampf(maxf(water, who.suor * 0.66), 0.0, 1.0)
	var ci := Transform3D(C.basis.inverse(), C.affine_inverse() * H.origin)
	if not compact:
		# Usar o mesmo instante para ombro, cotovelo e nuca evita
		# que um braço erguido atravesse a mecha num quadro demorado.
		for side in 2:
			var shoulder := AthleteBody.Bn.OMBRO_E if side == 0 else AthleteBody.Bn.OMBRO_D
			var arm := sk.get_bone_pose(shoulder) * sk.get_bone_pose(shoulder + 1)
			_arms[side * 2] = arm.origin
			_arms[side * 2 + 1] = (arm * sk.get_bone_pose(shoulder + 2)).origin
		if _fresh == 2:
			for j in 4:
				_sampled_arms[j] = _arms[j]
	if _fresh == 2:
		var B := Basis(q)
		_q = q
		for i in n:
			p[i] = B * rest[i]
			v[i] = Vector3.ZERO
		_vh = Vector3.ZERO
		if not compact:
			for k in 14:                 # assenta com o peso antes de aparecer
				_step(1.0 / 70.0, B, ci, 7.0)
		_fresh = 1
		w = want
	else:
		var vh := go / dt
		# A esteira varia pela distância percorrida no ar. Se o atleta
		# parar no ar calmo, não fica uma oscilação de fundo.
		var speed := minf(22.0, (Cloth.wind - vh).length())
		var freq := 0.51 * speed
		if _fresh == 1:
			v.fill(vh)
			_fresh = 0
		_vh = vh
		var m := clampi(int(ceil(t / STEP)), 1, 14)
		for k in m:
			_air_phase = fposmod(_air_phase + TAU * freq * t / m, TAU)
			var f := float(k + 1) / m
			var basis := Basis(_q.slerp(q, f))
			if compact:
				_springs(t / m, basis)
			else:
				# Cabeça e ombros chegam juntos a cada subpasso. Usar as costas do
				# fim do quadro empurrava o cabelo antes de a cabeça virar.
				for j in 4:
					_sampled_arms[j] = _previous_arms[j].lerp(_arms[j], f)
				_step(t / m, basis, _chest.interpolate_with(ci, f), 1.5 + 2.5 * _wet)
		w = move_toward(w, want, t * 3.0)
		for i in n:
			if not p[i].is_finite() or p[i].length_squared() > 4.0:
				_fresh = 2
				mat.set_shader_parameter("mechas", 0)
				return
	if not compact:
		# Troca as referências sem alocar outro vetor a cada quadro.
		var tmp := _previous_arms
		_previous_arms = _arms
		_arms = tmp
	_chest = ci
	_o = H.origin
	_q = q
	dt = 0.0
	_show(X.basis.inverse(), X.basis.inverse() * (H.origin - X.origin), Basis(q))


## A raiz acompanha o couro. Só as pontas têm inércia. Alongamento e
## torção aparecem em milímetros, com atrito próprio de cada penteado.
func _springs(h: float, B: Basis) -> void:
	var drag_air := drag * (1.0 - 0.62 * _wet)
	var decay := exp(-sqrt(ks[1]) * (0.94 + 0.58 * _wet) * h)
	for c in nc:
		var o := c * 2
		var j := o + 1
		var start := B * rest[o]
		var tip := B * rest[j]
		var drive := _vh + (start - p[o]) / h
		var rel := Cloth.wind - v[j]
		var force_air := (rel * (drag_air * rel.length())).limit_length(40.0)
		# A água pesa na ponta das mechas mesmo quando o vento cessa.
		var acc := force_air + (tip - p[j]) * ks[1] + GRAV * (0.42 * _wet)
		# A mecha mais alta recebe o vento antes da mecha protegida.
		var lift := smoothstep(2.0, 10.0, rel.length()) * (1.0 - _wet * 0.68)
		acc += B.x * (sin(_air_phase + c * 1.92) * 3.8 * lift)
		var vel := (v[j] - drive) * decay + acc * h
		var next := p[j] + (vel + drive - _vh) * h
		var bend := (next - tip).limit_length(cap[j])
		var x := start + (tip + bend - start).normalized() * ln[j]
		v[j] = _vh + (x - p[j]) / h
		p[j] = x
		p[o] = start


func _step(h: float, B: Basis, ci: Transform3D, damp: float) -> void:
	var hb := B.transposed()
	var up := -(B * GRAV)
	var soft := exp(-damp * h)
	var rub := 1.0 - exp(-kd * (1.0 + _wet) * h)
	var air := drag * (1.0 - 0.56 * _wet)
	if not tail:
		# A coesão evita que as faixas soltas se abram em placas. Água
		# aproxima os fios, aumenta o atrito e reduz a área exposta ao ar.
		for i in range(1, nn):
			_mean[i] = (p[i] + p[i + nn] + p[i + nn * 2] - B * (rest[i] + rest[i + nn] + rest[i + nn * 2])) / 3.0
	for c in nc:
		var o := c * nn
		var root := B * rest[o]
		v[o] = _vh + ((root - p[o]) / h).limit_length(6.0)
		p[o] = root
		var dir := B * seg[o + 1]
		for i in range(1, nn):
			var j := o + i
			var x := p[j]
			_x0[j] = x
			var r := v[j]
			# ar: o vento e a corrida
			var rel := Cloth.wind - r
			var acc := GRAV + up * gc[i] * (1.0 - 0.24 * _wet)
			var portion := float(i) / (nn - 1)
			# O fio atravessado em relação ao vento sofre mais arrasto
			# do que o fio alinhado. A esteira leva tempo até as pontas.
			var axis := (x - p[j - 1]).normalized()
			var normal_flow := rel - axis * rel.dot(axis) * (0.68 if tail else 0.43)
			var pressure := rel.length() * air * lerpf(0.58, 1.24, portion)
			var swirl := sin(_air_phase - 3.85 * portion + 1.41 * c)
			var lateral := Vector3(rel.z, 0.0, -rel.x)
			var lift := 0.17 * portion * (1.0 - 0.74 * _wet) * smoothstep(2.0, 8.0, rel.length())
			acc += ((normal_flow + lateral * (swirl * lift)) * pressure).limit_length(55.0)
			# o rabo tenta seguir reto o trecho anterior; o cabelo solto volta ao lugar do penteado
			if tail:
				acc += (p[j - 1] + B * seg[j] - x) * ks[i] + (p[j - 1] + dir * (ln[j] / maxf(dir.length(), 0.001)) - x) * kb
				dir = x - p[j - 1]
			else:
				var deflection := x - B * rest[j]
				acc += (_mean[i] - deflection) * (54.0 + 118.0 * _wet) - deflection * ks[i]
			r = _vh + ((r - _vh) * soft + (v[j - 1] - r) * rub + acc * h).limit_length(9.0)
			p[j] = x + (r - _vh) * h
		# Duas tranças não ocupam o mesmo espaço na mudança de direção.
		# A força crescente separa as duas sem trocar a ordem das raízes.
		if tail and nc == 2:
			var other := (1 - c) * nn
			for i in range(1, nn):
				var j := o + i
				var diff := p[j] - p[other + i]
				var radius := _tuft_radius * lerpf(1.88, 0.81, float(i) / (nn - 1))
				var dist := diff.length()
				if dist < radius:
					var axis := diff / dist if dist > 0.0001 else B.x * (-1.0 if c == 0 else 1.0)
					p[j] += axis * minf(1.3 * h, 0.56 * (radius - dist))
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
			var local := ci * x
			var contact := Vector3.ZERO
			if absf(local.x) > gx * 0.33:
				contact = _arm_push(local, minf(0.018, maxf(0.0, rad[j])))
				if contact != Vector3.ZERO:
					x += ci.basis.transposed() * contact.limit_length(2.40 * h)
			var s := hb * x
			if tail:
				# numa freada o rabo bate na cabeça, mas não passa por cima dela até o rosto
				var top := rest[o].z + 0.12 * ln[j] * i
				if s.z > top:
					s.z = top
					x = B * s
			# crânio
			s -= hc
			var ee := he + Vector3.ONE * rah[j]
			var u := (s / ee).length()
			if u < 1.0 and u > 0.01:
				x = B * (hc + s / u)
			# nuca, trapézio e costas, no osso do peito
			var y := ci * x
			var z := _depth(y.x, y.y) - rad[j]
			if y.z > z and y.z < z + 0.16:
				x -= ci.basis.transposed().z * (y.z - z)
			var d := x - p[j - 1]
			# Uma trança não se dobra sobre si mesma numa freada. Limita
			# somente a dobra aguda, mantendo livre o arco da raiz.
			if tail and i > 1:
				var prev := (p[j - 1] - p[j - 2]) / ln[j - 1]
				var along := d.dot(prev)
				var limit := 0.50 if kb >= 100.0 else 0.12
				if along < limit * ln[j]:
					d += prev * (limit * ln[j] - along)
			p[j] = p[j - 1] + d * (ln[j] / maxf(d.length(), 1e-5))
			# Durante o contato, o atrito dissipa parte da velocidade
			# tangencial em vez de quicar de volta contra o pescoço.
			var vel := (p[j] - _x0[j]) / h
			if y.z > z and y.z < z + 0.16:
				var normal := ci.basis.transposed().z
				var speed_in := vel.dot(normal)
				vel -= normal * maxf(0.0, speed_in)
				vel *= exp(-h * (3.4 + 5.2 * _wet))
			if contact != Vector3.ZERO:
				var away := ci.basis.transposed() * contact.normalized()
				vel -= away * minf(0.0, vel.dot(away))
				vel *= exp(-h * (3.0 + 5.7 * _wet))
			v[j] = _vh + vel


## Devolve o deslocamento mínimo para fora do braço mais próximo.
## O volume se estreita depois do deltoide até alcançar o cotovelo.
func _arm_push(point: Vector3, extra: float) -> Vector3:
	var side := 0 if point.x > 0.0 else 2
	var start := _sampled_arms[side]
	var axis := _sampled_arms[side + 1] - start
	var u := clampf(axis.dot(point - start) / maxf(axis.length_squared(), 1e-6), 0.0, 1.0)
	var diff := point - (start + axis * u)
	var radius := _deltoid * (1.0 - 0.32 * smoothstep(0.1, 1.0, u)) + extra
	var d2 := diff.length_squared()
	if d2 >= radius * radius:
		return Vector3.ZERO
	if d2 < 1e-9:
		return Vector3.FORWARD * radius
	return diff * (radius / sqrt(d2) - 1.0)


func _depth(x: float, y: float) -> float:
	return back_depth(x, y, gx, gy0, gy1, grid)


## O volume usado pela malha em repouso também orienta as colisões em movimento.
static func back_depth(x: float, y: float, width: float, bottom: float, top: float, samples: PackedFloat32Array) -> float:
	var f := clampf((x / width + 1.0) * 0.5, 0.0, 0.9999) * (COLS - 1)
	var g := (y - bottom) / (top - bottom)
	var r := clampf(g, 0.0, 0.9999) * (ROWS - 1)
	var c0 := int(f)
	var r0 := int(r)
	var i := r0 * COLS + c0
	f -= c0
	return lerpf(lerpf(samples[i], samples[i + 1], f), lerpf(samples[i + COLS], samples[i + COLS + 1], f), r - r0) + maxf(g - 1.0, 0.0) * 0.5


## Leva a corrente para o shader: para cada ponto, o movimento do repouso até onde ele está, no espaço do esqueleto.
func _show(xi: Basis, ho: Vector3, B: Basis) -> void:
	var HB := xi * B
	for c in nc:
		for i in nn:
			var j := c * nn + i
			var r := HB * rest[j]
			var x := r.lerp(xi * p[j], w)
			var R := Basis.IDENTITY
			# A torção movimenta também a direção do brilho. Nas mechas
			# soltas usa só uma parte do giro para não abrir fendas entre elas.
			if i > 0:
				var a := HB * (rest[mini(j + 1, c * nn + nn - 1)] - rest[j - 1])
				var b := xi * (p[mini(j + 1, c * nn + nn - 1)] - p[j - 1])
				if a.length_squared() > 1e-8 and b.length_squared() > 1e-8:
					var rotation := Quaternion(a.normalized(), b.normalized())
					var influence := 1.0 if tail else (0.32 if compact else 0.20)
					if not tail:
						influence = minf(influence, 0.115 / maxf(0.001, rotation.get_angle()))
					R = Basis(Quaternion.IDENTITY.slerp(rotation, w * influence))
			var o := ho + x - R * (ho + r)
			_rows[j * 3] = Vector4(R.x.x, R.y.x, R.z.x, o.x)
			_rows[j * 3 + 1] = Vector4(R.x.y, R.y.y, R.z.y, o.y)
			_rows[j * 3 + 2] = Vector4(R.x.z, R.y.z, R.z.z, o.z)
	mat.set_shader_parameter("mecha", _rows)
	mat.set_shader_parameter("mechas", nc)
	mat.set_shader_parameter("nos", nn)
