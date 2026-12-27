class_name Skatista
extends RefCounted
## Corpo de quem anda de skate: base relaxada, remada, agachada, pop, voo, giro da tábua, trilho, empinada e pouso.
## Os tempos, a altura do quadril, o giro dos ombros e o caminho das mãos e do pé da remada vieram das capturas 134_02, 134_05,
## 134_08 e 134_15 da CMU (pé direito na frente). O corpo é escrito no referencial da tábua: +Z é o bico, +X é a ponta dos pés.
## Os pés são presos à madeira pela transformação da tábua, em qualquer inclinação.

const EIXO := 0.207                 # distância do centro ao eixo da roda
## Remada: fração do ciclo, pé de trás, quadril, mão esquerda, mão direita, giro do quadril, giro dos ombros, tronco à frente.
const REMA := [
	[0.00, Vector3(-0.04, 0.20, -0.25), Vector3(-0.01, 0.92, 0.00), Vector3(0.26, 0.84, -0.14), Vector3(0.05, 0.88, 0.24), 76.0, 66.0, 11.0],
	[0.12, Vector3(0.05, 0.27, -0.22), Vector3(0.04, 0.93, 0.08), Vector3(0.27, 0.86, 0.02), Vector3(-0.11, 0.85, 0.28), 52.0, 44.0, 13.0],
	[0.24, Vector3(0.18, 0.21, 0.00), Vector3(0.06, 0.87, 0.12), Vector3(0.30, 0.79, 0.08), Vector3(-0.13, 0.76, 0.32), 37.0, 31.0, 18.0],
	[0.32, Vector3(0.21, 0.09, 0.14), Vector3(0.075, 0.80, 0.11), Vector3(0.33, 0.72, 0.17), Vector3(-0.13, 0.68, 0.31), 32.0, 27.0, 23.0],
	[0.44, Vector3(0.20, 0.11, -0.60), Vector3(0.08, 0.77, 0.05), Vector3(0.36, 0.72, 0.30), Vector3(-0.17, 0.60, 0.24), 29.0, 22.0, 27.0],
	[0.56, Vector3(0.17, 0.27, -0.76), Vector3(0.07, 0.81, 0.06), Vector3(0.40, 0.92, 0.36), Vector3(-0.17, 0.66, 0.26), 33.0, 24.0, 24.0],
	[0.72, Vector3(0.06, 0.37, -0.52), Vector3(0.05, 0.87, 0.10), Vector3(0.38, 1.01, 0.32), Vector3(-0.12, 0.78, 0.38), 46.0, 35.0, 18.0],
	[0.88, Vector3(-0.04, 0.30, -0.27), Vector3(0.02, 0.91, 0.06), Vector3(0.33, 0.95, 0.10), Vector3(-0.06, 0.88, 0.36), 66.0, 53.0, 13.0],
	[1.00, Vector3(-0.04, 0.20, -0.25), Vector3(-0.01, 0.92, 0.00), Vector3(0.26, 0.84, -0.14), Vector3(0.05, 0.88, 0.24), 76.0, 66.0, 11.0],
]
const TOCA := 0.32                  # a sola encosta no chão
const SAI := 0.44                   # a ponta do pé larga o chão

const SOLTO := {"hip": Vector3(-0.02, 0.93, -0.01), "rot": Vector3(2, 79, 0), "spine": Vector3(9, -10, 0), "hl": Vector3(0.26, 0.83, -0.19), "hr": Vector3(0.11, 0.88, 0.24)}
const ATENTO := {"hip": Vector3(-0.04, 0.85, -0.01), "rot": Vector3(5, 76, 0), "spine": Vector3(16, -14, 0), "hl": Vector3(0.27, 0.90, -0.44), "hr": Vector3(0.05, 1.00, 0.46)}
const FUNDO := {"hip": Vector3(-0.09, 0.61, -0.04), "rot": Vector3(12, 74, 0), "spine": Vector3(38, -14, 0), "hl": Vector3(0.20, 0.54, -0.34), "hr": Vector3(0.13, 0.49, 0.25)}
const SOBE := {"hip": Vector3(0.0, 1.00, 0.0), "rot": Vector3(0, 78, 0), "spine": Vector3(9, -14, 0), "hl": Vector3(0.33, 1.15, -0.55), "hr": Vector3(-0.08, 1.40, 0.50)}
const ENCOLHE := {"hip": Vector3(-0.07, 0.70, -0.02), "rot": Vector3(8, 76, 0), "spine": Vector3(27, -16, 0), "hl": Vector3(0.25, 1.05, -0.62), "hr": Vector3(0.02, 1.16, 0.62)}
const DESCE := {"hip": Vector3(-0.03, 0.91, -0.01), "rot": Vector3(3, 77, 0), "spine": Vector3(15, -13, 0), "hl": Vector3(0.31, 0.98, -0.60), "hr": Vector3(0.05, 1.06, 0.60)}
const POUSO := {"hip": Vector3(-0.10, 0.56, -0.03), "rot": Vector3(9, 76, 0), "spine": Vector3(35, -12, 0), "hl": Vector3(0.38, 0.66, -0.50), "hr": Vector3(0.24, 0.72, 0.54)}
const TRILHO := {"hip": Vector3(-0.05, 0.74, -0.01), "rot": Vector3(6, 74, 0), "spine": Vector3(21, -15, 0), "hl": Vector3(0.20, 1.02, -0.64), "hr": Vector3(0.05, 1.08, 0.66)}
const EMPINA := {"hip": Vector3(-0.04, 0.79, -0.15), "rot": Vector3(4, 74, 0), "spine": Vector3(15, -14, 0), "hl": Vector3(0.26, 1.10, -0.60), "hr": Vector3(0.20, 1.18, 0.54)}

var tempo := 0.0
var rema := -1.0                    # fração da remada em curso; -1 parado na base
var pouso := 0.0                    # quanto do impacto ainda está nas pernas
var peso := 0.0                     # carga sentida na curva da rampa
var olhar := -64.0
var voo := 0.6
var arma := 0.0                     # pés na posição de saltar
var _ant := ""
var _v := Vector3.ZERO
var _r := {}
var _plant := Vector3.INF
var _sole_forward := Vector3.BACK
var _sole_up := Vector3.UP
var _retiring := 0.0
var _last_push := 0.0
var _last_foot := Vector3.INF
var _last_dir := Vector3.BACK
var _last_normal := Vector3.DOWN


static func _curva(u: float) -> Array:
	var i := 0
	while i < REMA.size() - 2 and u > float(REMA[i + 1][0]):
		i += 1
	var a: Array = REMA[i]
	var b: Array = REMA[i + 1]
	var z: Array = REMA[i - 1] if i > 0 else REMA[REMA.size() - 2]
	var d: Array = REMA[i + 2] if i < REMA.size() - 2 else REMA[1]
	var t := (u - float(a[0])) / (float(b[0]) - float(a[0]))
	var out: Array = [u]
	for k in range(1, 8):
		if a[k] is Vector3:
			out.append((a[k] as Vector3).cubic_interpolate(b[k], z[k], d[k], t))
		else:
			out.append(cubic_interpolate(float(a[k]), float(b[k]), float(z[k]), float(d[k]), t))
	return out


static func _mistura(r: Dictionary, q: Dictionary, w: float) -> void:
	for k: String in q:
		r[k] = (r[k] as Vector3).lerp(q[k], w)


## Onde a tábua está: p é o apoio das rodas e B a base do corpo.
func tabua(s: SkateRun, B: Basis) -> Transform3D:
	var bb := B
	var bp := s.p + s.desvio
	var up := B.y
	match s.mode:
		"ar":
			var t := s.mt
			var ang := 0.0
			if s.estalo:
				# estala o tail no chão, o pé da frente sobe raspando e nivela
				ang = -0.58 * smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.075, 0.27, t)) + 0.11 * sin(PI * clampf((t - 0.25) / 0.24, 0.0, 1.0))
			if s.nollie:
				ang = -ang                 # bate o bico no chão em vez do tail
			bb = bb * Basis(Vector3.RIGHT, ang)
			bp += up * EIXO * sin(absf(ang) if s.nollie == (ang > 0.0) else 0.0)
			if not s.flip.is_empty():
				var u := clampf(float(s.flip["t"]) / float(s.flip["dur"]), 0.0, 1.0)
				var e := smoothstep(0.07, 0.86, u)
				var g: Vector2 = s.flip["g"]
				# A madeira gira em torno do próprio centro de massa.
				# O ponto de referência dos eixos fica abaixo do shape.
				var center := bb.y * 0.098
				bb = bb * Basis(Vector3.UP, TAU * g.x * e) * Basis(Vector3.BACK, TAU * g.y * e)
				bp += center - bb.y * 0.098
				bp += up * 0.13 * sin(PI * u)
			if not s.grab.is_empty():
				var alc := smoothstep(0.0, 0.22, float(s.grab.t))
				var tilt := float({"Method": 0.67, "Japan": -0.47, "Crail": -0.24}.get(s.grab.nome, 0.0))
				bb = bb * Basis(Vector3.BACK, tilt * alc)
				bp += up * (0.10 + 0.14 * absf(tilt)) * alc
		"trilho":
			# o ferro encosta num ponto do shape: no meio, num eixo, no bico ou no tail. A tábua inclina em volta dele
			var ent := smoothstep(0.0, 0.12, s.mt)
			var nome := str(s.rail["nome"])
			var dz := float(s.rail["dz"])
			var inc := float(s.rail["inc"]) * ent
			bb = bb * Basis(Vector3.UP, float(s.rail["yaw"]) * ent) * Basis(Vector3.RIGHT, inc) * Basis(Vector3.BACK, float(s.rail["tomba"]) * ent - s.bal * 0.12)
			var madeira := nome in ["Boardslide", "Lipslide", "Noseslide", "Tailslide", "Disaster"]
			if absf(dz) < 0.01 and absf(inc) > 0.2:
				bp += up * EIXO * sin(absf(inc))        # só um eixo encosta
			bp -= up * (0.086 if madeira else 0.035) * ent
			bp += (B.z - bb.z) * dz * ent
			if nome == "Bluntslide":
				bp += up * 0.05 * ent
		"chao", "fim":
			if not s.man.is_empty():
				var inc := (0.25 + 0.14 * float(s.man["bal"])) * smoothstep(0.0, 0.14, float(s.man["t"]))
				var nose := bool(s.man.get("nose", false)) != s.switch
				bb = bb * Basis(Vector3.RIGHT, inc if nose else -inc)
				bp += up * sin(inc) * EIXO
	return Transform3D(bb, bp)


func pose(s: SkateRun, a: Athlete, dt: float) -> void:
	tempo += dt
	var k := a.hip_h / 0.95
	var lo := clampf(s.crouch, 0.0, 1.0)
	var sp := s.v.length()
	var ar := s.mode == "ar"
	var chao := s.mode in ["chao", "fim"]
	if _ant == "ar" and chao:
		pouso = clampf(0.45 + s.rebound / 3.2 * 0.75, 0.45, 1.0)
	if ar and _ant != "ar":
		voo = 0.55
	_ant = s.mode
	if ar and s.landing > 0.0:
		voo = lerpf(voo, s.mt + s.landing, 1.0 - exp(-dt * 14.0))
	pouso = maxf(0.0, pouso - dt * (1.3 + 1.6 * (1.0 - pouso))) if chao else 0.0
	# carga da curva: no fundo da rampa o corpo pesa mais e as pernas cedem
	var g := 0.0
	if dt > 0.0 and chao:
		g = clampf(((s.v - _v) / dt + Vector3.UP * 9.8).dot(s.n) / 9.8 - 1.0, -0.8, 1.6)
	_v = s.v
	peso = lerpf(peso, g, 1.0 - exp(-dt * 7.0))
	arma = move_toward(arma, 1.0 if chao and (lo > 0.25 or s.charge > 0.05) else 0.0, dt * 6.0) if not ar else arma

	# ---- corpo
	var r := {}
	var ativo := clampf(0.20 + sp / 9.0 + absf(s.lean) * 0.5 + (0.4 if s.n.y < 0.95 else 0.0), 0.0, 1.0)
	for q: String in SOLTO:
		r[q] = (SOLTO[q] as Vector3).lerp(ATENTO[q], ativo)
	_mistura(r, FUNDO, lo * (1.0 if chao else 0.0))
	if chao:
		_mistura(r, POUSO, smoothstep(0.0, 1.0, pouso) * (1.0 - 0.6 * lo))
		var travel := -1.0 if s.switch else 1.0
		var h: Vector3 = r["hip"]
		var brake := clampf((sp - 2.3) * 0.3, 0.0, 1.0) * smoothstep(0.35, 0.95, -Ctl.dir.y)
		h.z -= travel * 0.085 * brake
		h.y -= 0.08 * brake
		var drift := s.trucks.slip * travel
		r["hl"] = (r["hl"] as Vector3) + Vector3(0.14 * brake, drift * 0.32, -brake * 0.13)
		r["hr"] = (r["hr"] as Vector3) + Vector3(-0.10 * brake, -drift * 0.32, brake * 0.13)
		r["spine"] = (r["spine"] as Vector3) + Vector3(brake * 9.0, -rad_to_deg(drift), drift * 14.0)
		h.y -= clampf(peso * 0.13, -0.05, 0.17) * (1.0 - 0.6 * lo) + s.compression * 0.55
		r["hip"] = h
		(r["spine"]) = (r["spine"] as Vector3) + Vector3(clampf(peso * 9.0, -4.0, 12.0), 0, 0)
	if ar:
		var u := clampf(s.mt / maxf(voo, 0.3), 0.0, 1.0)
		r = SOBE.duplicate()
		if not s.estalo:
			r = DESCE.duplicate()
		var enc := smoothstep(0.05, 0.20, s.mt) * (1.0 - smoothstep(0.62, 0.96, u))
		_mistura(r, DESCE, smoothstep(0.10, 0.30, s.mt))
		_mistura(r, ENCOLHE, enc * (1.0 if s.estalo or not s.flip.is_empty() else 0.55))
		if not s.flip.is_empty():
			# com a tábua girando o corpo fica mais alto, para os pés terem espaço
			(r["hip"]) = (r["hip"] as Vector3) + Vector3(0.02, 0.10 * enc, 0)
		if s.vert:
			(r["spine"]) = (r["spine"] as Vector3) + Vector3(8, 0, 0)
		# braços fecham para girar e abrem para parar
		var gira := clampf(absf(s.spin_v) / 430.0, 0.0, 1.0)
		for q: String in ["hl", "hr"]:
			var e: Vector3 = r[q]
			r[q] = Vector3(e.x + 0.08 * gira, e.y - 0.10 * gira, e.z * (1.0 - 0.34 * gira))
	elif s.mode == "trilho":
		r = TRILHO.duplicate()
		r["hl"] = (r["hl"] as Vector3) + Vector3(0.04, -0.26 * s.bal, 0)
		r["hr"] = (r["hr"] as Vector3) + Vector3(0.04, 0.26 * s.bal, 0)
		(r["rot"]) = (r["rot"] as Vector3) + Vector3(0, 0, -7.0 * s.bal)
		if absf(s.spin) > 45.0 and not s.rail.has("para"):
			# tábua atravessada: o quadril vai com ela e os ombros ficam no rumo do ferro
			(r["spine"]) = (r["spine"] as Vector3) + Vector3(0, -22.0 if s.spin >= 0.0 else 22.0, 0)
		if s.rail.has("para"):
			# parado na borda: agacha sobre o apoio e abre os braços antes de voltar
			var sobe := sin(PI * clampf(s.rail_t / 1.1, 0.0, 1.0))
			r["hip"] = (r["hip"] as Vector3) + Vector3(0, 0.12 * sobe, 0.10 * signf(float(s.rail["dz"])))
	elif not s.man.is_empty():
		var mb := float(s.man["bal"])
		var ent := smoothstep(0.0, 0.16, float(s.man["t"]))
		_mistura(r, EMPINA, ent)
		var nose := bool(s.man.get("nose", false)) != s.switch
		r["hip"] = (r["hip"] as Vector3) + Vector3(0, 0.02 * sin(tempo * 7.0), 0.30 + 0.06 * mb if nose else -0.06 * mb) * ent
		r["hl"] = (r["hl"] as Vector3) + Vector3(0.05 * sin(tempo * 5.3), -0.12 * mb, 0) * ent
		r["hr"] = (r["hr"] as Vector3) + Vector3(0.05 * sin(tempo * 6.1 + 1.0), 0.12 * mb, 0) * ent

	# ---- remada
	var before := rema
	rema = s.trucks.stroke if s.mode == "chao" and s.man.is_empty() else -1.0
	if before >= 0.0 and rema < 0.0 and _last_foot.is_finite():
		_retiring = 1.0
	_retiring = maxf(0.0, _retiring - dt * 6.2)
	var rw := 0.0
	var q: Array = []
	if rema >= 0.0:
		rw = smoothstep(0.0, 0.14, rema) * (1.0 - smoothstep(0.84, 1.0, rema))
		q = _curva(rema)
		var c := {"hip": q[2], "rot": Vector3(5, q[5], 0), "spine": Vector3(q[7], float(q[6]) - float(q[5]), 0), "hl": q[3], "hr": q[4]}
		if s.switch:
			# Depois do 180 quem empurra é a outra perna. Espelhamos
			# o tronco no eixo longitudinal e invertemos o balanço dos braços.
			c.hip.z *= -1.0
			c.rot.y = 180.0 - float(c.rot.y)
			c.spine.y *= -1.0
			c.hl = Vector3(q[4].x, q[4].y, -q[4].z)
			c.hr = Vector3(q[3].x, q[3].y, -q[3].z)
		_mistura(r, c, rw)
	s.push_weight = rw

	# ---- respiração e ajuste fino: ninguém fica imóvel sobre a tábua
	var viva := (1.0 - rw) * (1.0 if chao else 0.4)
	r["hip"] = (r["hip"] as Vector3) + Vector3(sin(tempo * 1.9) * 0.008, sin(tempo * 2.7 + 0.6) * 0.009, sin(tempo * 1.3) * 0.010) * viva
	r["hl"] = (r["hl"] as Vector3) + Vector3(sin(tempo * 2.3) * 0.02, sin(tempo * 2.9 + 1.0) * 0.022, sin(tempo * 1.7) * 0.02) * viva
	r["hr"] = (r["hr"] as Vector3) + Vector3(sin(tempo * 2.1 + 2.0) * 0.02, sin(tempo * 2.6) * 0.022, sin(tempo * 1.9 + 0.5) * 0.02) * viva
	# curva: quadril para dentro, ombros abrem para o lado e a mão de dentro desce
	r["hip"] = (r["hip"] as Vector3) + Vector3(s.lean * 0.05, -absf(s.lean) * 0.03, 0)
	(r["spine"]) = (r["spine"] as Vector3) + Vector3(0, -s.lean * 15.0 - clampf(s.spin_v * 0.055, -22.0, 22.0), s.lean * 5.0)
	r["hl"] = (r["hl"] as Vector3) + Vector3(-s.lean * 0.05, absf(s.lean) * 0.07 + s.lean * 0.10, -absf(s.lean) * 0.05)
	r["hr"] = (r["hr"] as Vector3) + Vector3(-s.lean * 0.05, absf(s.lean) * 0.07 - s.lean * 0.10, absf(s.lean) * 0.05)

	# ---- mão na tábua
	var rel := a.transform.affine_inverse() * s.board.transform * (s.board.get_node("Shape") as Node3D).transform
	a.grip = [0.22, 0.22]
	var alc := 0.0
	if not s.grab.is_empty():
		alc = smoothstep(0.0, 0.20, float(s.grab.t))
		var h: Array = SkateRun.HANDS[s.grab.nome]
		var twist := float({"Crail": -46.0, "Method": 14.0, "Japan": -30.0}.get(s.grab.nome, -20.0))
		r["hip"] = (r["hip"] as Vector3).lerp(Vector3(-0.07, 0.60, -0.02), alc)
		r["spine"] = (r["spine"] as Vector3).lerp(Vector3(47, twist, s.lean * 14.0), alc)
		var livre := "hl" if h[0] == "hr" else "hr"
		r[livre] = (r[livre] as Vector3).lerp(Vector3(-0.24, 1.32, -0.42) if livre == "hl" else Vector3(-0.10, 1.34, 0.52), alc)
		a.grip[0 if h[0] == "hl" else 1] = lerpf(0.22, 0.84, alc)

	# ---- suaviza o corpo; as mãos correm mais atrás do tronco
	if _r.is_empty() or dt <= 0.0:
		_r = r.duplicate()
	for q2: String in r:
		var taxa := 17.0 if q2 in ["hl", "hr"] else (30.0 if ar and s.mt < 0.12 else 21.0)
		# No pop a bacia acompanha a extensão das duas pernas, sem
		# arrancar o pé traseiro do tail antes da hora.
		if q2 == "hip" and ar and s.estalo:
			taxa = lerpf(9.0, taxa, smoothstep(0.0, 0.11 if s.flip.is_empty() else 0.075, s.mt))
		_r[q2] = (_r[q2] as Vector3).lerp(r[q2], 1.0 - exp(-dt * taxa))
		r[q2] = _r[q2]
	for q2: String in ["hip", "hl", "hr"]:
		r[q2] = (r[q2] as Vector3) * k
	if alc > 0.0:
		var h: Array = SkateRun.HANDS[s.grab.nome]
		r[h[0]] = (r[h[0]] as Vector3).lerp(rel * (h[1] as Vector3), alc)

	# ---- olhar: para onde vai, ou para o ponto do pouso
	var dir := a.transform.basis.inverse() * s.v
	var alvo := rad_to_deg(atan2(dir.x, dir.z)) if Vector2(dir.x, dir.z).length() > 0.3 else 0.0
	var peito := (r["rot"] as Vector3).y + (r["spine"] as Vector3).y
	var y := wrapf(alvo - peito, -180.0, 180.0)
	if absf(y) > 150.0:
		y = signf(olhar if olhar != 0.0 else -1.0) * 74.0    # de costas para o rumo: mantém o lado em que já olhava
	olhar = lerpf(olhar, clampf(y, -74.0, 74.0), 1.0 - exp(-dt * 9.0))
	var baixa := 16.0 * smoothstep(0.1, 0.35, s.mt) if ar else (6.0 if s.mode == "trilho" else 0.0)
	r["head"] = Vector3(-(r["spine"] as Vector3).x * 0.62 - 2.0 + baixa, olhar, 0)
	r["open_hands"] = lerpf(-0.30, 0.50, clampf((1.0 if ar else 0.0) + pouso + (0.6 if s.mode == "trilho" or not s.man.is_empty() else 0.0), 0.0, 1.0))
	r["hlp"] = Vector3(-0.45, -0.75, -0.55)
	r["hrp"] = Vector3(-0.55, -0.75, 0.50)

	# ---- pés
	_pes(s, a, r, rel, k, rw, q)
	s.reage_volta(a, r)
	a.set_rig(r, 0.075 if ar else 0.12)


func _pes(s: SkateRun, a: Athlete, r: Dictionary, rel: Transform3D, k: float, rw: float, q: Array) -> void:
	var ar := s.mode == "ar"
	var u := clampf(float(s.flip["t"]) / float(s.flip["dur"]), 0.0, 1.0) if not s.flip.is_empty() else 0.0
	var g: Vector2 = s.flip["g"] if not s.flip.is_empty() else Vector2.ZERO
	# Com uma volta completa no eixo vertical, o pé traseiro precisa
	# soltar o tail cedo para liberar a varredura lateral do shape.
	var rear_release := maxf(u, float(s.flip.get("t", 0.0)) / 0.48) if absf(g.x) >= 1.0 else u
	if u > 0.5 and absf(fposmod(g.x, 1.0) - 0.5) < 0.1:
		rel.basis *= Basis(Vector3.UP, PI)     # meia volta: o bico virou tail, o pé pisa no lado que chegou
	# antes do salto o pé de trás vai para o tail e o da frente recua; no pop ele raspa até o bico
	var raspa := smoothstep(0.02, 0.17, s.mt) if ar else 0.0
	var arr := arma * (1.0 - raspa)
	var zf := lerpf(0.215, 0.127, arr)
	if ar and s.estalo:
		zf += 0.05 * sin(PI * clampf(s.mt / 0.34, 0.0, 1.0))
	var zt := lerpf(-0.250, -0.330, arma if not ar else arma * (1.0 - smoothstep(0.25, 0.45, s.mt)))
	var frente := Vector3(0.90, 0, 0.44 + 0.12 * arr)
	var back := Vector3(1, 0, 0.05)
	# Se o salto interrompe a remada, o pé de apoio e os dois joelhos
	# ainda precisam girar de volta com a perna que retorna à madeira.
	var pivot := rw if rw > 0.0 else _last_push * smoothstep(0.0, 1.0, _retiring)
	if s.switch:
		back = back.lerp(Vector3(0.24, 0, -1.0), pivot)
	else:
		frente = frente.lerp(Vector3(0.24, 0, 1.0), pivot)
	for i in 2:
		var pe := "fl" if i == 0 else "fr"
		var tornozelo: Vector3 = a.gp[Athlete.Bn.PE_E if i == 0 else Athlete.Bn.PE_D]
		var z := zt if i == 0 else zf
		var sobra := maxf(absf(z) - 0.239, 0.0) / 0.167
		var rumo := (back if i == 0 else frente).normalized()
		# a pega do tail e do nose sobe: a sola acompanha
		var incl := Basis(Vector3.RIGHT, sobra * 0.42 * (1.0 if i == 0 else -1.0))
		var ponto := Vector3(0, 0.113 + sobra * sobra * 0.055, z) + incl.y * tornozelo.y - rumo * 0.048 * k
		var preso := rel * ponto
		var fv := rel.basis * incl * rumo
		var nv := -(rel.basis * incl).y
		var solto := smoothstep(0.02, 0.16 if i == 0 else 0.20, rear_release if i == 0 else u) * (1.0 - smoothstep(0.80, 0.95, u))
		if solto > 0.0:
			var center := rel * (Vector3.UP * 0.098)
			var base := center + Vector3(-rumo.x * 0.048 * k, 0.015 + tornozelo.y, z - rumo.z * 0.048 * k)
			if i == 1:
				# chute: o pé sai pela quina do bico, passa por fora e volta por cima da tábua
				var lado := 0.0 if g.y == 0.0 else -signf(g.y)
				var ch := sin(PI * clampf(u / 0.52, 0.0, 1.0))
				base += Vector3(0.24 * lado * ch, 0.10 + 0.07 * ch, 0.05 + 0.15 * ch)
			else:
				base += Vector3(-0.05 * signf(g.y), 0.15, -0.03)
			preso = preso.lerp(base, solto)
			fv = fv.lerp(rumo + Vector3(0, -0.22, 0), solto)
			nv = nv.lerp(Vector3.DOWN, solto)
		r[pe] = preso
		r[pe + "f"] = fv.normalized()
		r[pe + "n"] = nv.normalized()
	r["frp"] = Vector3(0.95, 0.2, 0.42)
	r["flp"] = Vector3(1.0, 0.2, -0.10)
	if s.mode == "ar" or s.crouch > 0.5:
		r["frp"] = Vector3(0.95, 0.2, 0.36)
	var rear := "fr" if s.switch else "fl"
	var front := "fl" if s.switch else "fr"
	var dir := -1.0 if s.switch else 1.0
	r[rear + "p"] = (r[rear + "p"] as Vector3).lerp(Vector3(0.25, 0.2, dir), pivot)
	r[front + "p"] = (r[front + "p"] as Vector3).lerp(Vector3(0.20, 0.2, dir), pivot)
	if rw > 0.0:
		var c: Vector3 = q[1]
		var foot := Athlete.Bn.PE_D if s.switch else Athlete.Bn.PE_E
		var tz := a.gp[foot].y as float
		var u2 := float(q[0])
		var touch := smoothstep(TOCA - 0.055, TOCA, u2) * (1.0 - smoothstep(SAI, SAI + 0.11, u2))
		var ponta := -0.56 * smoothstep(SAI, SAI + 0.10, u2) * (1.0 - smoothstep(0.66, 0.92, u2)) + 0.16 * smoothstep(0.18, 0.28, u2) * (1.0 - smoothstep(TOCA - 0.03, TOCA, u2))
		c.z *= dir
		var fv := Vector3(0.10, ponta, dir).normalized()
		var nv := Vector3(0, -1, ponta * dir).normalized()
		if u2 < TOCA:
			_plant = Vector3.INF
			c.y = lerpf(c.y, tz + 0.004, touch)
		elif touch > 0.0:
			# Um ponto do solo, em coordenadas da pista. A sola não viaja
			# com o centro da tábua durante o impulso, nem em uma curva.
			if not _plant.is_finite():
				_plant = s.p + s.board.basis * Vector3(0.21, 0, 0.14 * dir)
				_plant.y = s.H(_plant.x, _plant.z)
				_sole_up = s.pista.normal(_plant.x, _plant.z)
				_sole_forward = (s.board.basis.z * dir).slide(_sole_up).normalized()
			var ankle := _plant + _sole_up * (tz + 0.004) - _sole_forward * (0.048 * k)
			var local := a.transform.affine_inverse()
			var locked := local * ankle
			# A recuperação começa no fim da passada, sem esticar a perna
			# até um ponto que ficou para trás em alta velocidade.
			if u2 > SAI:
				locked.z = clampf(locked.z, -0.61, 0.61)
				locked.y += smoothstep(SAI, SAI + 0.11, u2) * 0.16
			c = c.lerp(locked, touch)
			fv = fv.lerp(local.basis * _sole_forward, touch).normalized()
			nv = nv.lerp(local.basis * (-_sole_up), touch).normalized()
		r[rear] = (r[rear] as Vector3).lerp(c, rw)
		r[rear + "f"] = (r[rear + "f"] as Vector3).lerp(fv, rw).normalized()
		r[rear + "n"] = (r[rear + "n"] as Vector3).lerp(nv, rw).normalized()
		_last_push = rw
		_last_foot = r[rear]
		_last_dir = r[rear + "f"]
		_last_normal = r[rear + "n"]
	elif _retiring > 0.0:
		var w := smoothstep(0.0, 1.0, _retiring)
		r[rear] = (r[rear] as Vector3).lerp(_last_foot, w) + Vector3.UP * (0.073 * sin(w * PI))
		r[rear + "f"] = (r[rear + "f"] as Vector3).lerp(_last_dir, w).normalized()
		r[rear + "n"] = (r[rear + "n"] as Vector3).lerp(_last_normal, w).normalized()
	else:
		_plant = Vector3.INF
