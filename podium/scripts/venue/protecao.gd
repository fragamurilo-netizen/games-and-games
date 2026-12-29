class_name Protecao
extends RefCounted
## Equipamento de proteção dos esportes de taco, medido no corpo de cada atleta.
##   hóquei, goleiro: capacete com grade, colar, caneleiras largas de espuma, botas de espuma sobre o tênis e placas nas mãos;
##   lacrosse masculino: capacete com grade, luvas acolchoadas e cotoveleiras (o goleiro ganha colar e caneleira);
##   lacrosse feminino: óculos de grade na linha; a goleira usa o mesmo capacete, colar e caneleira.
## O goleiro do handebol joga de calça comprida e mão nua: isso é só uniforme (Kits).

const Bn := preload("res://scripts/athlete/bones.gd")
const VOLTA := 44                          # medida do tronco: ângulos por volta e linhas de altura
const ALTO := 26
const GRAFITE := Color("#1b1e26")
const ACO := Color("#c9ced8")


## Veste uma vez só: o elenco da casa continua o mesmo entre as partidas.
static func veste(a: Athlete, kind: String, gol: bool, fem: bool) -> void:
	if a.has_meta("protecao") or kind not in ["hoquei", "lacrosse"] or (kind == "hoquei" and not gol):
		return
	a.set_meta("protecao", true)
	var c: Color = a.kit.get("top_col", Color.WHITE)
	var c2: Color = a.kit.get("top_col2", GRAFITE)
	if absf(c.get_luminance() - c2.get_luminance()) < 0.12:
		c2 = Color.WHITE if c.get_luminance() < 0.5 else GRAFITE
	if kind == "hoquei":
		capacete(a, c, c2, false)
		colar(a)
		for s in 2:
			perneira(a, s, c, c2)
			bota(a, s, c, c2)
			placa(a, s, c, c2)
		return
	if fem and not gol:
		oculos(a)
		return
	capacete(a, c, c2, true)
	for s in 2:
		luva(a, s, c, c2)
		cotoveleira(a, s, c2)
		if gol:
			caneleira(a, s, c2)
	if gol:
		colar(a)


## Bloco de espuma: seções [centro, meia largura, meia espessura] de cantos redondos (e menor = mais quadrado), fechado nas pontas.
static func _bloco(b: Build, secs: Array, e := 0.5, voltas := 20) -> void:
	var n := secs.size()
	var P: Array[PackedVector3Array] = []
	for q: Array in secs:
		var anel := PackedVector3Array()
		for i in voltas:
			var g := TAU * i / voltas
			var x := signf(cos(g)) * pow(absf(cos(g)), e) * float(q[1])
			var z := signf(sin(g)) * pow(absf(sin(g)), e) * float(q[2])
			anel.append((q[0] as Vector3) + Vector3(x, 0, z))
		P.append(anel)
	var N: Array[PackedVector3Array] = []
	for j in n:
		var nn := PackedVector3Array()
		for i in voltas:
			var du := P[j][(i + 1) % voltas] - P[j][(i + voltas - 1) % voltas]
			var dv := P[mini(j + 1, n - 1)][i] - P[maxi(j - 1, 0)][i]
			var m := du.cross(dv).normalized()
			if m.dot(P[j][i] - (secs[j][0] as Vector3)) < 0.0:
				m = -m
			nn.append(m)
		N.append(nn)
	for j in n - 1:
		for i in voltas:
			var k := (i + 1) % voltas
			b._trin(P[j][i], N[j][i], P[j][k], N[j][k], P[j + 1][k], N[j + 1][k])
			b._trin(P[j][i], N[j][i], P[j + 1][k], N[j + 1][k], P[j + 1][i], N[j + 1][i])
	for j: int in [0, n - 1]:
		var fora := ((secs[j][0] as Vector3) - (secs[1 if j == 0 else n - 2][0] as Vector3)).normalized()
		for i in voltas:
			b._trin(secs[j][0], fora, P[j][i], fora, P[j][(i + 1) % voltas], fora)


## O mesmo bloco com as bordas de cima e de baixo arredondadas.
static func _almofada(b: Build, p0: Vector3, p1: Vector3, w0: float, w1: float, d0: float, d1: float, e := 0.5) -> void:
	var secs: Array = []
	for q: Array in [[0.0, 0.72], [0.03, 0.90], [0.09, 1.0], [0.5, 1.0], [0.91, 1.0], [0.97, 0.90], [1.0, 0.72]]:
		var u := float(q[0])
		var g := float(q[1])
		secs.append([p0.lerp(p1, u), lerpf(w0, w1, u) * (0.5 + 0.5 * g), lerpf(d0, d1, u) * g])
	_bloco(b, secs, e)


## Casco com aba, protetor de orelha e nuca, grade de aço até o queixo e tira.
static func capacete(a: Athlete, c: Color, c2: Color, lacrosse: bool) -> Node3D:
	var hd: Vector3 = a.gp[Bn.CABECA]
	var top := a.height() - hd.y
	var crown: Vector3 = a.body["L"].get("copa", Vector3(0.52 * top, top * 0.52, 0.0))
	var r := crown.x
	var o := Vector3(0, float(a.body["L"]["eye_y"]) - hd.y + r * 0.42, crown.z)
	var b := Build.new()
	b.color(c, 0.24)
	var pr: Array = []
	for i in 13:
		var t := deg_to_rad(lerpf(-16, 90, i / 12.0))
		pr.append([cos(t) * r * 1.26, sin(t) * r * 1.26])
	b.at(Transform3D(Basis(Vector3.RIGHT, -0.12), o))
	b.lathe(Vector3.ZERO, pr, 36, Vector3(0.97, 0.98, 1.20))
	# faixa central e friso da borda
	b.color(c2, 0.28)
	for x: float in ([-0.16, 0.16] if lacrosse else [0.0]):
		var faixa: Array = []
		for i in 15:
			var t := deg_to_rad(lerpf(6, 174, i / 14.0))
			faixa.append(Vector3(x * r, sin(t) * r * 1.236, cos(t) * r * 1.514))
		b.tube(faixa, r * (0.055 if lacrosse else 0.10), 6)
	b.color(GRAFITE, 0.6)
	var friso: Array = []
	for i in 32:
		var g := TAU * i / 32.0
		friso.append(Vector3(cos(g) * r * 1.176, -r * 0.345, sin(g) * r * 1.455))
	b.tube(friso, 0.0036, 5, true)
	b.at(Transform3D.IDENTITY)
	_casca(b, o, r, c, 124.0, -1.05, -1.42)
	# respiros
	for s: float in [-1.0, 1.0]:
		for k in 3:
			b.ball(o + Vector3(s * 1.15, -0.52 - 0.22 * k, -0.30) * r, r * 0.085, 8, Vector3(0.45, 0.7, 1.7))
	# aba curta
	b.color(c2, 0.35)
	if lacrosse:
		b.box(o + Vector3(0, -0.10, 1.60) * r, Vector3(1.22, 0.07, 0.50) * r, Basis(Vector3.RIGHT, 0.24))
	# grade: arcos do maxilar ao maxilar e três barras em pé
	b.color(ACO if lacrosse else GRAFITE, 0.28).mat("metal_escovado" if lacrosse else "metal_pintado")
	for y: float in ([-0.30, -0.78, -1.02, -1.26, -1.50] if lacrosse else [-0.22, -0.70, -0.92, -1.14, -1.36, -1.58]):
		b.tube(_arco(o, r, y), 0.0032, 6)
	for g: float in [-0.52, -0.17, 0.17, 0.52]:
		var pe: Array = []
		for k in 7:
			pe.append(_grade(o, r, lerpf(-0.24, -1.60, k / 6.0), g))
		b.tube(pe, 0.0030, 6)
	# queixeira e tiras
	b.color(c if lacrosse else GRAFITE, 0.4)
	b.tube(_arco(o, r, -1.62).slice(3, 14), 0.0095, 8)
	for s: float in [-1.0, 1.0]:
		b.color(Color("#e9ebf0"), 0.8).mat("tecido")
		b.tube([o + Vector3(s * 1.02, -1.30, 0.30) * r, o + Vector3(s * 0.62, -1.62, 0.86) * r, o + Vector3(0, -1.72, 1.02) * r], 0.0040, 5)
		var anchor := o + Vector3(s * 1.059,-1.24,0.29)*r
		b.color(GRAFITE,0.51).mat("borracha")
		b.rbox(anchor,Vector3(0.10,0.31,0.27)*r,0.004)
		b.color(ACO,0.31).mat("metal_escovado")
		b.rivet(anchor+Vector3.RIGHT*(0.051*r*s),Vector3.RIGHT*s,0.054*r)
	return a.attach(Bn.CABECA, b.node())


## Lateral e nuca do capacete numa casca só. abre: até onde ela chega para a frente, em graus a partir da nuca; nuca e orelha: onde desce.
static func _casca(b: Build, o: Vector3, r: float, c: Color, abre: float, nuca: float, orelha: float) -> void:
	b.color(c, 0.26)
	const COL := 24
	const LIN := 5
	var P: Array[PackedVector3Array] = []
	for j in LIN + 1:
		var fila := PackedVector3Array()
		var v := j / float(LIN)
		for i in COL + 1:
			var g := deg_to_rad(lerpf(-abre, abre, i / float(COL)))
			var lado := smoothstep(0.35, 1.0, absf(sin(g)) if absf(g) < PI * 0.5 else 1.0)
			var fundo := lerpf(nuca, orelha, lado)
			var y := lerpf(-0.24, fundo, v)
			var aperta := 1.0 - 0.10 * v * v
			fila.append(o + Vector3(sin(g) * 1.19 * aperta, y, -cos(g) * 1.45 * aperta) * r)
		P.append(fila)
	for j in LIN:
		for i in COL:
			var q: Array = []
			for w: Vector2i in [Vector2i(j, i), Vector2i(j, i + 1), Vector2i(j + 1, i + 1), Vector2i(j + 1, i)]:
				var p := P[w.x][w.y]
				q.append([p, Vector3(p.x, 0, p.z - o.z).normalized()])
			for f: float in [1.0, 0.94]:
				var z: Array = []
				for k in 4:
					var p: Vector3 = q[k][0]
					z.append(Vector3(p.x * f, p.y, o.z + (p.z - o.z) * f))
				var sgn := 1.0 if f == 1.0 else -1.0
				b._trin(z[0], q[0][1] * sgn, z[1], q[1][1] * sgn, z[2], q[2][1] * sgn)
				b._trin(z[0], q[0][1] * sgn, z[2], q[2][1] * sgn, z[3], q[3][1] * sgn)
	var borda: Array = []
	for j in LIN + 1:
		borda.append(P[j][0])
	for i in range(1, COL + 1):
		borda.append(P[LIN][i])
	for j in range(LIN - 1, -1, -1):
		borda.append(P[j][COL])
	b.color(GRAFITE, 0.6)
	b.tube(borda, 0.0042, 5)


## Protetor de cabeça do taekwondo: espuma inteiriça com furos no alto e nas orelhas, testa grossa e tira no queixo.
static func cabeca_tkd(a: Athlete, c: Color) -> void:
	var hd: Vector3 = a.gp[Bn.CABECA]
	var top := a.height() - hd.y
	var r := (a.body["L"].get("copa", Vector3(0.52 * top, 0, 0)) as Vector3).x
	var cz := (a.body["L"].get("copa", Vector3.ZERO) as Vector3).z
	var o := Vector3(0, float(a.body["L"]["eye_y"]) - hd.y + r * 0.46, cz)
	var b := Build.new()
	b.color(c, 0.46).mat("vinil")
	var pr: Array = []
	for i in 13:
		var t := deg_to_rad(lerpf(-14, 90, i / 12.0))
		pr.append([cos(t) * r * 1.26, sin(t) * r * 1.26])
	b.at(Transform3D(Basis(Vector3.RIGHT, -0.10), o))
	b.lathe(Vector3.ZERO, pr, 36, Vector3(0.97, 0.94, 1.20))
	b.color(Color("#f2f3f6"), 0.5).mat("vinil")
	var testa: Array = []
	for i in 21:
		var g := lerpf(-1.15, 1.15, i / 20.0)
		testa.append(Vector3(sin(g) * 1.19, -0.20, cos(g) * 1.47) * r)
	b.tube(testa, r * 0.115, 8)
	b.at(Transform3D.IDENTITY)
	_casca(b, o, r, c, 108.0, -1.16, -1.24)
	b.color(Color("#101217"), 0.9)
	for g: float in [0.0, TAU / 6.0, TAU / 3.0, PI, TAU * 2.0 / 3.0, TAU * 5.0 / 6.0]:
		var d := Vector3(sin(g) * 0.52, 0.80, cos(g) * 0.52).normalized()
		b.ball(o + d * Vector3(0.97, 0.94, 1.20) * r * 1.235, r * 0.13, 10, Vector3(1.0, 0.45, 1.0))
	for s: float in [-1.0, 1.0]:
		b.color(Color("#101217"), 0.9)
		b.ball(o + Vector3(s * 1.125, -0.62, -0.10) * r, r * 0.22, 12, Vector3(0.35, 1.0, 0.8))
		b.color(c.lightened(0.12), 0.5).mat("vinil")
		b.ring(o + Vector3(s * 1.165, -0.62, -0.10) * r, r * 0.23, r * 0.055, Vector3(1, 0, 0), 16, 6)
		b.color(Color("#e9ebf0"), 0.8).mat("tecido")
		b.tube([o + Vector3(s * 1.05, -1.16, 0.22) * r, o + Vector3(s * 0.70, -1.56, 0.66) * r, o + Vector3(0, -1.74, 0.92) * r], 0.0055, 6)
	a.attach(Bn.CABECA, b.node())


## Meia com sensor do taekwondo: cobre o peito do pé e o calcanhar e deixa os dedos livres.
static func meia_tkd(a: Athlete, s: int, c: Color) -> void:
	var osso := Bn.PE_E if s == 0 else Bn.PE_D
	var an: Vector3 = a.gp[osso]
	var dedo: Vector3 = (a.gp[Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D] as Vector3) - an
	var malha := (a.body["mesh"] as MeshInstance3D).mesh
	var frente := Vector3(dedo.x, 0, dedo.z)
	var comp := maxf(frente.length(), 0.05)
	var z := frente / comp
	var x := Vector3.UP.cross(z)
	const VOLTA := 20
	const COR := 9
	# seções ao longo do pé, do calcanhar ao começo dos dedos, medidas na pele
	var raio := PackedFloat32Array()
	raio.resize(VOLTA * COR)
	var de := -0.052
	var ate := comp * 0.86
	var eixo := func(u: float) -> Vector3: return Vector3(0, lerpf(0.052, 0.030, u) - an.y, 0) + z * lerpf(de, ate, u)
	for m in malha.get_surface_count():
		for p: Vector3 in malha.surface_get_arrays(m)[Mesh.ARRAY_VERTEX]:
			var d := p - an
			if p.y > 0.13 or absf(d.dot(x)) > 0.075:
				continue
			var u := (d.dot(z) - de) / (ate - de)
			if u < -0.10 or u > 1.1:
				continue
			var j := clampi(roundi(u * (COR - 1)), 0, COR - 1)
			var q: Vector3 = d - (eixo.call(j / float(COR - 1)) as Vector3)
			var v := Vector2(q.dot(x), q.y)
			if v.length() > 0.056:
				continue                       # barra da calça e canela ficam de fora
			var i := posmod(roundi(v.angle() / TAU * VOLTA), VOLTA)
			raio[j * VOLTA + i] = maxf(raio[j * VOLTA + i], v.length())
	for passo in 4:
		for j in COR:
			for i in VOLTA:
				var g := j * VOLTA + i
				if raio[g] <= 0.0:
					raio[g] = maxf(raio[j * VOLTA + (i + 1) % VOLTA], raio[j * VOLTA + (i + VOLTA - 1) % VOLTA])
	var b := Build.new()
	var P: Array[PackedVector3Array] = []
	for j in COR:
		var fila := PackedVector3Array()
		for i in VOLTA:
			var g := TAU * i / VOLTA
			var viz := (raio[j * VOLTA + (i + 1) % VOLTA] + raio[j * VOLTA + (i + VOLTA - 1) % VOLTA]) * 0.5
			var r := maxf(raio[j * VOLTA + i], viz) + (0.004 if sin(g) > -0.3 else 0.0025)
			var p: Vector3 = (eixo.call(j / float(COR - 1)) as Vector3) + x * cos(g) * r + Vector3.UP * sin(g) * r
			p.y = maxf(p.y, 0.002 - an.y)
			fila.append(p)
		P.append(fila)
	for j in COR - 1:
		for i in VOLTA:
			var k := (i + 1) % VOLTA
			var cima := sin(TAU * (i + 0.5) / VOLTA) > 0.35
			b.color(c if cima and j > 2 else Color("#f1f2f5"), 0.75).mat("tecido")
			var c0: Vector3 = eixo.call(j / float(COR - 1))
			var c1: Vector3 = eixo.call((j + 1) / float(COR - 1))
			b._trin(P[j][i], (P[j][i] - c0).normalized(), P[j][k], (P[j][k] - c0).normalized(), P[j + 1][k], (P[j + 1][k] - c1).normalized())
			b._trin(P[j][i], (P[j][i] - c0).normalized(), P[j + 1][k], (P[j + 1][k] - c1).normalized(), P[j + 1][i], (P[j + 1][i] - c1).normalized())
	# calcanhar fechado
	var fim: Vector3 = (eixo.call(0.0) as Vector3) - z * 0.004
	b.color(Color("#f1f2f5"), 0.75).mat("tecido")
	for i in VOLTA:
		var k := (i + 1) % VOLTA
		b._trin(fim, -z, P[0][i], (P[0][i] - fim).normalized(), P[0][k], (P[0][k] - fim).normalized())
	b.tube(Array(P[COR - 1]), 0.0022, 5, true)
	a.attach(osso, b.node())


static func taekwondo(a: Athlete, c: Color) -> void:
	cabeca_tkd(a, c)
	colete(a, c, "hogu")
	for s in 2:
		meia_tkd(a, s, c)


static func _grade(o: Vector3, r: float, y: float, g: float) -> Vector3:
	var f := pow(maxf(cos(g * PI * 0.5 / 1.08), 0.0), 0.7)
	return o + Vector3(sin(g) * 1.16, y, cos(g) * 1.44 + 0.22 * f - 0.05 * smoothstep(-1.2, -1.7, y)) * r


static func _arco(o: Vector3, r: float, y: float) -> Array:
	var out: Array = []
	for i in 17:
		out.append(_grade(o, r, y, lerpf(-1.08, 1.08, i / 16.0)))
	return out


## Óculos de grade do lacrosse feminino.
static func oculos(a: Athlete) -> void:
	var hd: Vector3 = a.gp[Bn.CABECA]
	var ol: Vector3 = (a.gp[Bn.OLHO_E] as Vector3) - hd
	var k := absf(ol.x) / 0.032
	var b := Build.new()
	b.color(ACO, 0.3).mat("metal_escovado")
	for y: float in [-0.020, -0.004, 0.012, 0.027]:
		var arco: Array = []
		for i in 13:
			var g := lerpf(-1.15, 1.15, i / 12.0)
			arco.append(Vector3(sin(g) * 0.074 * k, ol.y + y * k, ol.z - 0.040 * k + cos(g) * 0.072 * k))
		b.tube(arco, 0.0016 if absf(y - 0.004) < 0.012 else 0.0026, 5)
	for g: float in [-1.12, -0.72, -0.36, 0.0, 0.36, 0.72, 1.12]:
		var q := Vector3(sin(g) * 0.074 * k, ol.y, ol.z - 0.040 * k + cos(g) * 0.072 * k)
		b.tube([q + Vector3(0, -0.020 * k, 0), q + Vector3(0, 0.027 * k, 0)], 0.0017, 5)
	for s: float in [-1.0, 1.0]:
		var w := maxf(0.079 * k, float((a.body["L"].get("copa", Vector3(0.079 * k, 0, 0)) as Vector3).x) * 1.04)
		b.color(GRAFITE,0.74).mat("tecido")
		b.tube([Vector3(s * 0.068 * k, ol.y + 0.004, ol.z - 0.010 * k), Vector3(s * w, ol.y + 0.010, ol.z - 0.075 * k), Vector3(s * w * 0.86, ol.y + 0.016, ol.z - 0.150 * k)], 0.0050, 6)
		var joint := Vector3(s*0.067*k,ol.y+0.005,ol.z-0.008*k)
		b.color("#353d48",0.58).mat("espuma")
		b.rbox(joint,Vector3(0.010,0.036,0.016)*k,0.004)
		b.color(ACO,0.25).mat("metal_escovado")
		b.rivet(joint+Vector3.RIGHT*s*0.005*k,Vector3.RIGHT*s,0.0032*k)
	a.attach(Bn.CABECA, b.node())


## Fita acolchoada por uma sequência de pontos, deitada sobre o corpo (centro: ponto de onde ela se afasta).
static func _fita(b: Build, pts: Array, meia: float, grossa: float, centro: Vector3) -> void:
	const V := 12
	var P: Array[PackedVector3Array] = []
	var N: Array[PackedVector3Array] = []
	for j in pts.size():
		var p: Vector3 = pts[j]
		var t := ((pts[mini(j + 1, pts.size() - 1)] as Vector3) - (pts[maxi(j - 1, 0)] as Vector3)).normalized()
		var fora := (p - Vector3(p.x, centro.y, centro.z)).slide(t).normalized()
		var x := t.cross(fora).normalized()
		var anel := PackedVector3Array()
		var nn := PackedVector3Array()
		for i in V:
			var g := TAU * i / V
			var cx := signf(cos(g)) * pow(absf(cos(g)), 0.45)
			var cy := signf(sin(g)) * pow(absf(sin(g)), 0.6)
			anel.append(p + x * cx * meia + fora * cy * grossa)
			nn.append((x * cos(g) * 0.5 + fora * sin(g)).normalized())
		P.append(anel)
		N.append(nn)
	for j in P.size() - 1:
		for i in V:
			var k := (i + 1) % V
			b._trin(P[j][i], N[j][i], P[j][k], N[j][k], P[j + 1][k], N[j + 1][k])
			b._trin(P[j][i], N[j][i], P[j + 1][k], N[j + 1][k], P[j + 1][i], N[j + 1][i])


## Receptor do beisebol e do softbol: máscara inteiriça, peitoral, joelheira e caneleira. Devolve as peças, para tirar na rebatida.
static func receptor(a: Athlete, c: Color) -> Array:
	var c2: Color = Color("#eceef2") if c.get_luminance() < 0.6 else GRAFITE
	var out: Array = [capacete(a, c, c2, false), colete(a, c, "receptor")]
	for s in 2:
		var osso := Bn.CANELA_E if s == 0 else Bn.CANELA_D
		var d: Vector3 = (a.gp[Bn.PE_E if s == 0 else Bn.PE_D] as Vector3) - (a.gp[osso] as Vector3)
		var k := a.height() / 1.78
		var b := Build.new()
		b.color(c, 0.33)
		# três conchas no joelho, placa da canela com nervura e lingueta do peito do pé
		for h in 3:
			_almofada(b, Vector3(0, 0.085 - 0.052 * h, 0.050 + 0.008 * h) * k, Vector3(0, 0.030 - 0.052 * h, 0.066 + 0.004 * h) * k, (0.056 + 0.004 * h) * k, (0.060 + 0.003 * h) * k, 0.016, 0.018, 0.75)
		_almofada(b, Vector3(0, -0.075, 0.056) * k, d * 0.88 + Vector3(0, 0, 0.052) * k, 0.064 * k, 0.045 * k, 0.017, 0.016, 0.72)
		b.color(c2, 0.4)
		_almofada(b, Vector3(0, -0.090, 0.070) * k, d * 0.84 + Vector3(0, 0, 0.066) * k, 0.012 * k, 0.010 * k, 0.010, 0.009, 0.8)
		b.color(c, 0.33)
		_almofada(b, d * 0.90 + Vector3(0, 0, 0.060) * k, d * 1.0 + Vector3(0, 0, 0.098) * k, 0.044 * k, 0.040 * k, 0.012, 0.012, 0.75)
		b.color(GRAFITE, 0.8).mat("tecido")
		for h: float in [0.10, 0.40, 0.72]:
			b.ring(d * h + Vector3(0, 0, -0.006), (0.084 - 0.020 * h) * k, 0.0060, Vector3.UP, 18, 5)
		out.append(a.attach(osso, b.node()))
	return out


## Caneleira do rebatedor de críquete: sete gomos em pé, três rolos no joelho, asa por cima da coxa e tiras. Devolve as peças.
static func perneiras_criquete(a: Athlete, c: Color) -> Array:
	var out: Array = []
	for s in 2:
		var osso := Bn.CANELA_E if s == 0 else Bn.CANELA_D
		var d: Vector3 = (a.gp[Bn.PE_E if s == 0 else Bn.PE_D] as Vector3) - (a.gp[osso] as Vector3)
		var k := a.height() / 1.78
		var fora := 1.0 if s == 0 else -1.0
		var b := Build.new()
		b.color(c, 0.72).mat("vinil")
		for i in 7:
			var g := (i - 3) * 0.36 + fora * 0.10
			var base := Vector3(sin(g) * 0.092, 0, cos(g) * 0.092 - 0.020) * k
			_almofada(b, base + Vector3(0, -0.075 * k, 0.004), base * 0.92 + d * (0.965 if absi(i - 3) < 3 else 0.90), 0.0185 * k, 0.0165 * k, 0.0185 * k, 0.0165 * k, 0.85)
		for h in 3:
			var rolo: Array = []
			for i in 9:
				var g := lerpf(-1.12, 1.12, i / 8.0) + fora * 0.10
				rolo.append(Vector3(sin(g) * 0.100, 0.052 - 0.047 * h, cos(g) * 0.100 - 0.016 + 0.006 * h) * k)
			b.tube(rolo, 0.0255 * k, 9)
		var asa: Array = []
		for i in 7:
			var g := (i - 3) * 0.33 + fora * 0.16
			var alto := 0.215 + 0.030 * cos((i - 3) * 0.5) + (0.014 * fora * signf(i - 3.0) if i != 3 else 0.0)
			var p := Vector3(sin(g) * 0.102, 0, cos(g) * 0.090 - 0.010) * k
			_almofada(b, p + Vector3(0, alto * k, 0.020), p + Vector3(0, 0.066 * k, 0.0), 0.0195 * k, 0.0195 * k, 0.0125 * k, 0.0150 * k, 0.85)
			asa.append(p + Vector3(0, (alto - 0.004) * k, 0.021))
		b.color(c.darkened(0.10), 0.72).mat("vinil")
		b.tube(asa, 0.0085, 6)
		b.color(GRAFITE, 0.8).mat("tecido")
		for h: float in [-0.10, 0.28, 0.78]:
			var tira: Array = []
			for i in 11:
				var g := lerpf(-0.35, PI + 0.35, i / 10.0)
				tira.append(d * h + Vector3(cos(g) * 0.088, 0, -0.006 - sin(g) * (0.092 if h > 0.0 else 0.104)) * k)
			b.tube(tira, 0.0070, 6)
		out.append(a.attach(osso, b.node()))
	return out


## Tiro esportivo: abafador nos dois ouvidos e, na mira de pistola e carabina, a armação com íris no olho direito, tapa-olho no
## esquerdo e abas laterais. No prato, óculos de lente larga e boné.
static func tiro(a: Athlete, prato: bool, c: Color) -> void:
	if a.has_meta("protecao"):
		return
	a.set_meta("protecao", true)
	var hd: Vector3 = a.gp[Bn.CABECA]
	var top := a.height() - hd.y
	var copa: Vector3 = a.body["L"].get("copa", Vector3(0.50 * top, top * 0.52, -0.02))
	var r := maxf(copa.x, 0.074 * a.height() / 1.78)
	var ol: Vector3 = (a.gp[Bn.OLHO_E] as Vector3) - hd
	var k := absf(ol.x) / 0.032
	var orelha := Vector3(r * 1.03, ol.y - 0.012 * k, ol.z - 0.088 * k)
	var b := Build.new()
	var arco: Array = []
	for i in 15:
		var g := PI * i / 14.0
		var sobe := (0.030 if prato else 0.012) * sin(g)          # com boné, a haste passa por cima da copa
		arco.append(Vector3(cos(g) * (orelha.x + 0.010 + sobe * 0.7 * sin(g)), orelha.y + 0.020 + sin(g) * (top - orelha.y - 0.020) + sobe, orelha.z + 0.004 * sin(g)))
	b.color(GRAFITE,0.56).mat("borracha")
	b.tube(arco, 0.0055, 7)
	# A almofada da haste envolve o topo. Duas bordas de tecido
	# sobre a espuma evitam que a faixa pareça um tubo.
	var padded := arco.slice(4,11)
	b.color("#252735",0.69).mat("couro")
	_fita(b,padded,0.016*k,0.006*k,orelha)
	for side: float in [-1.0,1.0]:
		var edge: Array = []
		for j: Vector3 in padded:
			edge.append(j + Vector3(0,0.001,side*0.015)*k)
		b.color(c.darkened(0.27),0.73).mat("tecido")
		b.tube(edge,0.0013*k,5)
	for s: float in [-1.0, 1.0]:
		var cup := Vector3(s * (orelha.x + 0.014), orelha.y, orelha.z)
		b.color(c, 0.40).mat("plastico")
		b.ball(cup, 0.034 * k, 18, Vector3(0.58, 1.12, 0.92))
		b.color(GRAFITE, 0.80).mat("espuma")
		b.ring(Vector3(s * (orelha.x + 0.002), orelha.y, orelha.z), 0.027 * k, 0.0095, Vector3(1, 0, 0), 20, 8)
		b.color("#343b43",0.45).mat("borracha")
		b.ball(cup+Vector3.RIGHT*s*0.015*k,0.023*k,16,Vector3(0.29,1.20,0.88))
		b.color(c.lightened(0.23),0.34).mat("metal_pintado")
		b.ring(cup + Vector3.RIGHT*s*0.019*k,0.013*k,0.0015*k,Vector3.RIGHT,16,5)
		for t: float in [-1.0,1.0]:
			var hinge := cup+Vector3(s*0.010,0.007,t*0.026)*k
			b.color(ACO,0.34).mat("metal_escovado")
			b.tube([cup+Vector3(-s*0.004,0.044,0)*k,cup+Vector3(s*0.011,0.036,t*0.023)*k,hinge],0.0018*k,5)
			b.color(GRAFITE,0.52).mat("plastico")
			b.rivet(hinge,Vector3.RIGHT*s,0.0052*k)
			if Stage.quality > 0:
				b.color(ACO,0.34).mat("cromado")
				b.rivet(hinge + Vector3.RIGHT*s*0.0034*k, Vector3.RIGHT*s,0.0023*k)
	if prato:
		a.attach(Bn.CABECA, b.node())
		Gear.glasses(a, GRAFITE, Color("#b85a14"))
		Gear.helmet(a, "bone", c)
		return
	var z := ol.z + 0.021 * k
	b.color(ACO, 0.3).mat("metal_escovado")
	var alto := ol.y + 0.024 * k
	b.tube([Vector3(-0.060 * k, alto, z - 0.012 * k), Vector3(-0.034 * k, alto + 0.001, z), Vector3(0, alto - 0.002, z + 0.005 * k), Vector3(0.034 * k, alto + 0.001, z), Vector3(0.060 * k, alto, z - 0.012 * k)], 0.0016, 5)
	for s: float in [-1.0, 1.0]:
		b.tube([Vector3(s * 0.060 * k, alto, z - 0.012 * k), Vector3(s * maxf(0.076 * k, r * 0.98), alto - 0.006 * k, ol.z - 0.040 * k), Vector3(s * r * 1.02, alto - 0.014 * k, ol.z - 0.080 * k)], 0.0014, 5)
		b.tube([Vector3(s * 0.007 * k, alto - 0.001, z + 0.004 * k), Vector3(s * 0.0085 * k, ol.y + 0.002, z - 0.002)], 0.0012, 4)
	# olho direito (lado -x): anel da íris e haste
	var d := Vector3(-ol.x, ol.y, z + 0.004)
	b.tube([d + Vector3(0, 0.021 * k, 0), Vector3(d.x, alto, z)], 0.0016, 5)
	b.color(GRAFITE, 0.45)
	b.ring(d, 0.0165 * k, 0.0030, Vector3(0, 0, 1), 22, 6)
	b.ring(d + Vector3(0, 0, 0.003), 0.0095 * k, 0.0062, Vector3(0, 0, 1), 20, 5)
	b.box(Vector3(-0.057 * k, ol.y + 0.002, z - 0.016 * k), Vector3(0.0016, 0.034, 0.040) * k, Basis(Vector3.UP, 0.22))
	b.color(Color("#e8eaee"), 0.6).mat("plastico")
	b.rbox(Vector3(ol.x, ol.y, z + 0.002), Vector3(0.036, 0.040, 0.0016) * k, 0.00065)
	b.color(c,0.33).mat("metal_pintado")
	b.rbox(Vector3(ol.x, alto-0.002, z + 0.002),Vector3(0.012,0.009,0.005)*k,0.0015)
	b.ring(d+Vector3(0,0,0.0029),0.0168*k,0.00095,Vector3.BACK,24,5)
	b.color(ACO,0.26).mat("metal_escovado")
	b.rivet(Vector3(ol.x,alto-0.002,z+0.0046),Vector3.BACK,0.0022*k)
	a.attach(Bn.CABECA, b.node())


## Colar de espuma do goleiro, apoiado na base do pescoço.
static func colar(a: Athlete) -> void:
	var pe: Vector3 = a.gp[Bn.PESCOCO]
	var hd: Vector3 = a.gp[Bn.CABECA]
	var k := a.height() / 1.78
	var b := Build.new()
	b.color(GRAFITE, 0.75).mat("tecido")
	var m := (hd - pe) * 0.30
	for y: float in [0.0, 0.026]:
		var anel: Array = []
		for i in 20:
			var g := TAU * i / 20.0
			anel.append(m + Vector3(cos(g) * 0.079, y - 0.018 * maxf(sin(g), 0.0), sin(g) * 0.082 + 0.006) * k)
		b.tube(anel, 0.0165 * k, 8, true)
	a.attach(Bn.PESCOCO, b.node())


## Caneleira do goleiro de hóquei: espuma larga do peito do pé até acima do joelho, em três blocos, com abas que abraçam a perna.
static func perneira(a: Athlete, s: int, c: Color, c2: Color) -> void:
	var osso := Bn.CANELA_E if s == 0 else Bn.CANELA_D
	var kn: Vector3 = a.gp[osso]
	var d: Vector3 = (a.gp[Bn.PE_E if s == 0 else Bn.PE_D] as Vector3) - kn
	var fora := (1.0 if s == 0 else -1.0) * 0.012
	var k := a.height() / 1.78
	var f := Vector3(fora, 0, 0.069 * k)
	var alto := Vector3(0, 0.115 * k, 0.012)
	var b := Build.new()
	b.color(c, 0.62).mat("vinil")
	_almofada(b, f + alto, f + d * 0.16, 0.118 * k, 0.122 * k, 0.040, 0.050, 0.42)
	_almofada(b, f + d * 0.40, f + d * 0.985, 0.120 * k, 0.106 * k, 0.050, 0.052, 0.42)
	b.color(c2, 0.62).mat("vinil")
	_almofada(b, f + d * 0.165, f + d * 0.395, 0.122 * k, 0.120 * k, 0.053, 0.053, 0.42)
	# abas laterais e rolos da frente
	b.color(c, 0.62).mat("vinil")
	for lado: float in [-1.0, 1.0]:
		var x := Vector3(lado * 0.098 * k, 0, -0.050 * k)
		_almofada(b, f + x + alto * 0.5, f + x + d * 0.92, 0.022 * k, 0.020 * k, 0.050 * k, 0.046 * k, 0.6)
		b.color(c2, 0.62).mat("vinil")
		var rolo := Vector3(lado * 0.084 * k, 0, 0.040)
		_almofada(b, f + rolo + alto * 0.85, f + rolo + d * 0.95, 0.017, 0.015, 0.019, 0.019, 0.8)
		b.color(c, 0.62).mat("vinil")
	# tiras de trás com fivela
	b.color(GRAFITE, 0.8).mat("tecido")
	for h: float in [0.20, 0.50, 0.80]:
		var tira: Array = []
		for i in 9:
			var g := lerpf(-0.15, PI + 0.15, i / 8.0)
			tira.append(d * h + Vector3(cos(g) * 0.094 * k + fora, 0, 0.012 - sin(g) * 0.092 * k))
		b.tube(tira, 0.0075, 6)
	b.color(ACO, 0.35).mat("metal_escovado")
	for h: float in [0.20, 0.50, 0.80]:
		b.box(d * h + Vector3(signf(fora) * 0.090 * k, 0, -0.030 * k), Vector3(0.006, 0.022, 0.026))
	a.attach(osso, b.node())


## Bota de espuma por cima do tênis: cobre o bico e o peito do pé e deixa a sola livre.
static func bota(a: Athlete, s: int, c: Color, c2: Color) -> void:
	var osso := Bn.PE_E if s == 0 else Bn.PE_D
	var an: Vector3 = a.gp[osso]
	var dedo: Vector3 = (a.gp[Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D] as Vector3) - an
	var frente := Vector3(dedo.x, 0, dedo.z)
	var comp := frente.length()
	var z := frente / maxf(comp, 0.01)
	var k := a.height() / 1.78
	var b := Build.new()
	# eixo do bloco ao longo do pé: a seção fica em pé, entre a sola e o peito
	b.at(Transform3D(Basis(z.cross(Vector3.UP) * -1.0, z, Vector3.UP), Vector3(0, -an.y, 0)))
	b.color(c, 0.62).mat("vinil")
	_bloco(b, [[Vector3(0, -0.010, 0.066), 0.052 * k, 0.050], [Vector3(0, 0.012, 0.067), 0.059 * k, 0.056], [Vector3(0, comp * 0.55, 0.062), 0.064 * k, 0.051],
		[Vector3(0, comp * 1.05, 0.053), 0.067 * k, 0.042], [Vector3(0, comp + 0.066, 0.047), 0.063 * k, 0.037], [Vector3(0, comp + 0.090, 0.044), 0.052 * k, 0.030]], 0.5)
	b.color(c2, 0.62).mat("vinil")
	_bloco(b, [[Vector3(0, comp * 0.62, 0.066), 0.066 * k, 0.050], [Vector3(0, comp * 0.70, 0.066), 0.069 * k, 0.053], [Vector3(0, comp * 0.92, 0.060), 0.070 * k, 0.047], [Vector3(0, comp * 1.0, 0.058), 0.067 * k, 0.043]], 0.5)
	b.color(GRAFITE, 0.8).mat("tecido")
	b.tube([Vector3(-0.056 * k, 0.010, 0.012), Vector3(-0.050 * k, 0.012, 0.004), Vector3(0.050 * k, 0.012, 0.004), Vector3(0.056 * k, 0.010, 0.012)], 0.0050, 5)
	a.attach(osso, b.node())


## Máscara de esgrima medida na cabeça: concha de tela de aço da orelha ao queixo, debrum branco, encosto elástico na nuca e babado
## que cobre a garganta. No florete a parte de baixo do babado é elétrica (cinza); no sabre a tela inteira é condutora (clara).
static func mascara_esgrima(a: Athlete, arma := "espada") -> Node3D:
	var hd: Vector3 = a.gp[Bn.CABECA]
	var top := a.height() - hd.y
	var crown: Vector3 = a.body["L"].get("copa", Vector3(0.52 * top, top * 0.52, 0.0))
	var r := crown.x
	var olho: Vector3 = ((a.gp[Bn.OLHO_E] as Vector3) + (a.gp[Bn.OLHO_D] as Vector3)) * 0.5 - hd
	var alto := crown.y + r * 1.34
	var baixo := olho.y - r * 1.72
	var c := Vector3(0, (alto + baixo) * 0.5, crown.z + r * 0.16)
	var e := Vector3(r * 1.27, (alto - baixo) * 0.5, olho.z + r * 0.72 - c.z)
	var ponto := func(g: float, v: float, k := 1.0) -> Vector3:
		# g: ângulo a partir da frente; v: -1 queixo, 1 alto da testa
		var w := pow(maxf(0.0, 1.0 - pow(absf(v), 2.7)), 1.0 / 2.7)
		var fundo := e.z if cos(g) > 0.0 else r * 1.34
		var rosto := 1.0 - 0.13 * smoothstep(-0.1, -1.0, v)           # afina para o queixo
		return c + Vector3(sin(g) * e.x * w * rosto, v * e.y, cos(g) * fundo * w) * Vector3(k, 1.0, k)
	var b := Build.new()
	var ng := 28
	var nv := 18
	var beira := func(v: float) -> float: return deg_to_rad(lerpf(99.0, 112.0, smoothstep(-0.2, 0.9, v)))
	b.color(Color("#7d838d") if arma == "sabre" else Color("#30333a"), 0.42).mat("metal_pintado")
	for j in nv:
		var v0 := lerpf(-0.985, 0.985, j / float(nv))
		var v1 := lerpf(-0.985, 0.985, (j + 1) / float(nv))
		for i in ng:
			var u0 := lerpf(-1.0, 1.0, i / float(ng))
			var u1 := lerpf(-1.0, 1.0, (i + 1) / float(ng))
			var p := [ponto.call(u0 * beira.call(v0), v0), ponto.call(u1 * beira.call(v0), v0), ponto.call(u1 * beira.call(v1), v1), ponto.call(u0 * beira.call(v1), v1)]
			b.quad(p[0], p[1], p[2], p[3])
			b.quad(p[3], p[2], p[1], p[0])
	# arames: em pé e deitados, com o reforço no meio do rosto
	if Stage.quality > 0:
		b.color(Color("#d4d7dc") if arma == "sabre" else Color("#666c77"), 0.36).mat("metal_escovado")
		for i in 15:
			var u := lerpf(-0.96, 0.96, i / 14.0)
			var fio: Array = []
			for j in 13:
				var v := lerpf(-0.93, 0.93, j / 12.0)
				fio.append(ponto.call(u * beira.call(v), v, 1.006))
			b.tube(fio, 0.0010 if i != 7 else 0.0019, 4)
		for j in 13:
			var v := lerpf(-0.90, 0.90, j / 12.0)
			var fio: Array = []
			for i in 17:
				fio.append(ponto.call(lerpf(-1.0, 1.0, i / 16.0) * beira.call(v), v, 1.006))
			b.tube(fio, 0.0010, 4)
	# debrum branco em volta da concha
	b.color(Color("#eff1f5"), 0.72).mat("vinil")
	for s: float in [-1.0, 1.0]:
		var borda: Array = []
		for j in 17:
			var v := lerpf(-0.97, 0.97, j / 16.0)
			borda.append(ponto.call(s * float(beira.call(v)), v, 1.01))
		b.tube(borda, r * 0.085, 8)
	# encosto da nuca: fita elástica de orelha a orelha e a lingueta que desce do alto
	b.color(Color("#1f232c"), 0.8).mat("tecido")
	for v: float in [0.10, 0.18]:
		var fita: Array = []
		for i in 13:
			var g := lerpf(float(beira.call(v)), TAU - float(beira.call(v)), i / 12.0)
			fita.append(ponto.call(g, v, 1.02))
		b.tube(fita, r * 0.060, 6)
	b.color(Color("#eff1f5"), 0.72).mat("vinil")
	var lingua: Array = []
	for i in 9:
		var t := deg_to_rad(lerpf(80.0, 176.0, i / 8.0))
		lingua.append(Vector3(0, crown.y + r * 0.10 + sin(t) * r * 1.22, crown.z + cos(t) * r * 1.26))
	_fita(b, lingua, r * 0.24, r * 0.060, Vector3(0, crown.y, crown.z))
	# babado: acompanha a curva do queixo e cai na frente do pescoço
	var barra := Color("#9aa0ab") if arma != "espada" else Color("#eff1f5")
	for faixa in 2:
		b.color(Color("#eff1f5") if faixa == 0 else barra, 0.78).mat("tecido")
		for i in 14:
			var g0 := lerpf(-1.55, 1.55, i / 14.0)
			var g1 := lerpf(-1.55, 1.55, (i + 1) / 14.0)
			var q: Array = []
			for gg: Array in [[g0, float(faixa)], [g1, float(faixa)], [g1, faixa + 1.0], [g0, faixa + 1.0]]:
				var g: float = gg[0]
				var h: float = gg[1] * 0.5
				var comprido := r * (0.70 + 0.75 * maxf(0.0, cos(g)))
				q.append(Vector3(sin(g) * r * lerpf(1.03, 0.98, h), baixo + r * 0.30 * (1.0 - 0.55 * cos(g)) - comprido * h, c.z + cos(g) * lerpf(e.z * 0.78, r * 0.72, h) - r * 0.02))
			b.quad(q[0], q[1], q[2], q[3])
			b.quad(q[3], q[2], q[1], q[0])
	return a.attach(Bn.CABECA, b.node())


## Eixos da mão: x do mínimo ao indicador, y do pulso aos dedos, z para fora do dorso.
static func _mao(a: Athlete, s: int) -> Transform3D:
	var side := 1 if s == 0 else -1
	var hand := Bn.MAO_E if s == 0 else Bn.MAO_D
	var pulso: Vector3 = a.gp[hand]
	var along := ((a.gp[Bn.finger(side, 2, 0)] as Vector3) - pulso).normalized()
	var larg: Vector3 = a.gp[Bn.finger(side, 1, 0)] - a.gp[Bn.finger(side, 4, 0)]
	var back := larg.cross(along).normalized() * side
	return Transform3D(Basis(along.cross(back), along, back), Vector3.ZERO)


## Placas do goleiro de hóquei: a esquerda é um retângulo de espuma na palma, a direita protege os nós dos dedos e deixa o taco livre.
static func placa(a: Athlete, s: int, c: Color, c2: Color) -> void:
	var k := a.height() / 1.78
	var b := Build.new()
	b.at(_mao(a, s))
	b.color(c, 0.62).mat("vinil")
	if s == 0:
		_almofada(b, Vector3(0, -0.045, -0.052) * k, Vector3(0, 0.075, -0.052) * k, 0.104 * k, 0.108 * k, 0.030, 0.030, 0.36)
		_almofada(b, Vector3(0, 0.145, -0.052) * k, Vector3(0, 0.262, -0.048) * k, 0.108 * k, 0.100 * k, 0.030, 0.026, 0.36)
		b.color(c2, 0.62).mat("vinil")
		_almofada(b, Vector3(0, 0.074, -0.052) * k, Vector3(0, 0.146, -0.052) * k, 0.110 * k, 0.110 * k, 0.032, 0.032, 0.36)
	else:
		_almofada(b, Vector3(0.004, -0.030, 0.040) * k, Vector3(0.004, 0.118, 0.046) * k, 0.074 * k, 0.080 * k, 0.024, 0.026, 0.42)
		b.color(c2, 0.62).mat("vinil")
		_almofada(b, Vector3(0.004, 0.030, 0.043) * k, Vector3(0.004, 0.066, 0.045) * k, 0.079 * k, 0.081 * k, 0.026, 0.028, 0.42)
	# punho e tira
	b.color(GRAFITE, 0.8).mat("tecido")
	b.cyl(Vector3(0, -0.052, 0) * k, Vector3(0, 0.004, 0) * k, 0.036 * k, 16)
	b.tube([Vector3(-0.056, 0.062, -0.026 if s == 0 else 0.022) * k, Vector3(-0.050, 0.064, 0.020 if s == 0 else -0.018) * k, Vector3(0, 0.066, 0.027 if s == 0 else -0.026) * k,
		Vector3(0.050, 0.064, 0.020 if s == 0 else -0.018) * k, Vector3(0.056, 0.062, -0.026 if s == 0 else 0.022) * k], 0.0065, 6)
	a.attach(Bn.MAO_E if s == 0 else Bn.MAO_D, b.node())


## Luva de lacrosse: rolos de espuma no dorso, um gomo em cada dedo e punho aberto.
static func luva(a: Athlete, s: int, c: Color, c2: Color) -> void:
	var side := 1 if s == 0 else -1
	var hand := Bn.MAO_E if s == 0 else Bn.MAO_D
	var eixos := _mao(a, s)
	var k := a.height() / 1.78
	var b := Build.new()
	b.at(eixos)
	b.color(c, 0.5).mat("vinil")
	for j in 3:
		var y := 0.018 + 0.030 * j
		var w := 0.040 + 0.003 * j
		b.tube([Vector3(-w, y, 0.006) * k, Vector3(-w * 0.6, y + 0.003, 0.021) * k, Vector3(0, y + 0.005, 0.026) * k, Vector3(w * 0.6, y + 0.003, 0.021) * k, Vector3(w, y, 0.006) * k], 0.0145 * k, 8)
	b.color(GRAFITE, 0.75).mat("tecido")
	b.ball(Vector3(0, 0.045, 0.002) * k, 0.046 * k, 14, Vector3(0.98, 1.15, 0.45))
	b.color(c2, 0.5).mat("vinil")
	_almofada(b, Vector3(0, -0.062, 0.006) * k, Vector3(0, 0.004, 0.006) * k, 0.047 * k, 0.041 * k, 0.040 * k, 0.034 * k, 0.8)
	a.attach(hand, b.node())
	for digit in 5:
		for seg in 2:
			var osso := Bn.finger(side, digit, seg)
			var eixo: Vector3 = (a.gp[osso + 1] as Vector3) - (a.gp[osso] as Vector3)
			var r := (0.0145 if digit == 0 else 0.0125) * k
			var g := Build.new()
			g.color(GRAFITE, 0.75).mat("tecido")
			g.tube([Vector3.ZERO, eixo], [r * 0.92, r * 0.86], 8)
			g.color(c, 0.5).mat("vinil")
			var dorso := eixos.basis.z * r * 0.62
			g.ball(eixo * 0.5 + dorso, r * 1.05, 10, Vector3(0.95, 0.95, 0.95))
			a.attach(osso, g.node(null, false))


## Cotoveleira do lacrosse, no antebraço, com a cúpula no cotovelo.
static func cotoveleira(a: Athlete, s: int, c: Color) -> void:
	var osso := Bn.ANTEBRACO_E if s == 0 else Bn.ANTEBRACO_D
	var d: Vector3 = (a.gp[Bn.MAO_E if s == 0 else Bn.MAO_D] as Vector3) - (a.gp[osso] as Vector3)
	var k := a.height() / 1.78
	var dir := d.normalized()
	var b := Build.new()
	b.color(GRAFITE, 0.75).mat("tecido")
	b.tube([dir * -0.045 * k, dir * 0.02 * k, dir * 0.085 * k, dir * 0.135 * k], [0.052 * k, 0.055 * k, 0.050 * k, 0.043 * k], 16)
	b.color(c, 0.4)
	var fora := Vector3(d.x, 0, 0).normalized().slide(dir).normalized()
	var tras := (Vector3(0, 0, -1).slide(dir) + fora * 0.6).normalized()
	b.ball(tras * 0.030 * k, 0.040 * k, 14, Vector3(0.95, 1.15, 0.95))
	b.ball(dir * 0.080 * k + tras * 0.028 * k, 0.034 * k, 12, Vector3(0.9, 1.4, 0.8))
	a.attach(osso, b.node())


## Caneleira curta do goleiro de lacrosse, com joelheira.
static func caneleira(a: Athlete, s: int, c: Color) -> void:
	var osso := Bn.CANELA_E if s == 0 else Bn.CANELA_D
	var d: Vector3 = (a.gp[Bn.PE_E if s == 0 else Bn.PE_D] as Vector3) - (a.gp[osso] as Vector3)
	var k := a.height() / 1.78
	var b := Build.new()
	b.color(c, 0.35)
	_almofada(b, Vector3(0, -0.055, 0.052) * k, d * 0.80 + Vector3(0, 0, 0.050) * k, 0.052 * k, 0.040 * k, 0.020, 0.018, 0.75)
	b.ball(Vector3(0, 0.0, 0.052) * k, 0.052 * k, 14, Vector3(1.0, 1.05, 0.55))
	b.color(GRAFITE, 0.8).mat("tecido")
	for h: float in [0.22, 0.62]:
		b.ring(d * h + Vector3(0, 0, -0.004), (0.066 - 0.014 * h) * k, 0.0055, Vector3.UP, 16, 5)
	a.attach(osso, b.node())


## Mede o tronco já com o uniforme, entre as alturas y0 e y1: raio convexo por ângulo, peso de raiz, coluna e peito por linha e o
## lombo dos ombros por onde passam as alças.
static func _mede(a: Athlete, y0: float, y1: float, cz: float) -> Dictionary:
	var k := a.height() / 1.78
	var raio := PackedFloat32Array()
	raio.resize(VOLTA * (ALTO + 1))
	var peso := PackedVector3Array()           # raiz, coluna e peito, por linha
	peso.resize(ALTO + 1)
	var ombro: Array = [PackedFloat32Array(), PackedFloat32Array()]
	for q: PackedFloat32Array in ombro:
		q.resize(13)
	ombro = [ombro[0].duplicate(), ombro[1].duplicate()]
	var yc := y1 - 0.05 * k
	var malha := (a.body["mesh"] as MeshInstance3D).mesh
	for m in malha.get_surface_count():
		var ar := malha.surface_get_arrays(m)
		var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		if ar[Mesh.ARRAY_BONES] == null or V.is_empty():
			continue
		var B: PackedInt32Array = ar[Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
		var n := B.size() / V.size()
		for i in V.size():
			var p := V[i]
			if p.y < y0 - 0.02 or p.y > y1 + 0.12:
				continue
			var w := Vector3.ZERO
			for j in n:
				var o := B[i * n + j]
				if o < 3:
					w[o] += W[i * n + j]
			if w.x + w.y + w.z < 0.55:
				continue
			var d := Vector2(p.x, p.z - cz)
			if p.y <= y1 + 0.01:
				var j := clampi(roundi((p.y - y0) / (y1 - y0) * ALTO), 0, ALTO)
				var g := j * VOLTA + posmod(roundi(d.angle() / TAU * VOLTA), VOLTA)
				raio[g] = maxf(raio[g], d.length())
				peso[j] += w
			# lombo do ombro, por onde passa a alça
			if p.y > yc and absf(absf(p.x) - 0.088 * k) < 0.026 * k:
				var f := atan2(p.y - yc, p.z - cz)
				var h := clampi(roundi(f / PI * 12.0), 0, 12)
				var s := 0 if p.x > 0.0 else 1
				ombro[s][h] = maxf(ombro[s][h], Vector2(p.z - cz, p.y - yc).length())
	for passo in 6:
		for j in ALTO + 1:
			for i in VOLTA:
				var g := j * VOLTA + i
				if raio[g] <= 0.0:
					raio[g] = maxf(raio[mini(j + 1, ALTO) * VOLTA + i], maxf(raio[maxi(j - 1, 0) * VOLTA + i], maxf(raio[j * VOLTA + (i + 1) % VOLTA], raio[j * VOLTA + (i + VOLTA - 1) % VOLTA])))
	# espuma não entra nas reentrâncias: cada anel fica convexo e uma linha segue a outra
	for passo in 5:
		var novo := raio.duplicate()
		for j in ALTO + 1:
			for i in VOLTA:
				var g := j * VOLTA + i
				for s: int in [1, 2, 4]:
					var r1 := raio[j * VOLTA + (i + s) % VOLTA]
					var r2 := raio[j * VOLTA + (i + VOLTA - s) % VOLTA]
					novo[g] = maxf(novo[g], 2.0 * r1 * r2 * cos(TAU * s / VOLTA) / maxf(r1 + r2, 0.01))
				novo[g] = maxf(novo[g], (raio[mini(j + 1, ALTO) * VOLTA + i] + raio[maxi(j - 1, 0) * VOLTA + i]) * 0.5)
		raio = novo
	for j in ALTO + 1:
		var w := peso[j]
		peso[j] = w / maxf(w.x + w.y + w.z, 0.001) if w != Vector3.ZERO else (peso[j - 1] if j > 0 else Vector3(0, 1, 0))
	for passo in 3:
		var liso := peso.duplicate()
		for j in range(1, ALTO):
			liso[j] = (peso[j - 1] + peso[j] * 2.0 + peso[j + 1]) * 0.25
		peso = liso
	return {"raio": raio, "peso": peso, "ombro": ombro, "yc": yc}


## Colete vestido por cima do uniforme: medido no tronco já com o pano, convexo como espuma e preso à coluna e ao peito, para dobrar
## junto com o corpo. tipo: "hogu" (taekwondo), "flutua" (canoagem e vela) ou "receptor" (só a frente, com tiras cruzadas atrás).
static func colete(a: Athlete, c: Color, tipo := "flutua") -> MeshInstance3D:
	var L: Dictionary = a.body["L"]
	var k := a.height() / 1.78
	var base := float(L["crotch"])
	var tronco := float(L["torso"])
	var t0: float = {"hogu": 0.275, "receptor": 0.10}.get(tipo, 0.20)
	var t1: float = {"hogu": 0.80, "receptor": 0.88}.get(tipo, 0.82)
	var lado: float = {"hogu": 0.60, "receptor": 0.58}.get(tipo, 0.56)      # altura da cava
	var y0 := base + t0 * tronco
	var y1 := base + t1 * tronco
	var cz := ((a.gp[Bn.RAIZ] as Vector3).z + (a.gp[Bn.PEITO] as Vector3).z) * 0.5
	var med := _mede(a, y0, y1, cz)
	var raio: PackedFloat32Array = med["raio"]
	var peso: PackedVector3Array = med["peso"]
	var ombro: Array = med["ombro"]
	var yc: float = med["yc"]
	var b := Build.new()
	var escuro := c.darkened(0.45)
	var claro := Color("#f2f3f6")
	var frente := tipo == "receptor"
	# topo de cada ângulo: alto no peito e nas costas, cavado debaixo do braço
	var topo := PackedFloat32Array()
	var esp := PackedFloat32Array()
	for i in VOLTA:
		var g := TAU * i / VOLTA
		var cv := smoothstep(0.52, 0.90, absf(cos(g)))
		topo.append(lerpf(1.0 if sin(g) > 0.0 else 0.94, (lado - t0) / (t1 - t0), cv))
		match tipo:
			"hogu": esp.append(0.021)
			"receptor": esp.append(lerpf(0.030, 0.012, cv))
			_: esp.append(lerpf(0.034, 0.013, smoothstep(0.62, 0.86, absf(cos(g)))))
	var P: Array[PackedVector3Array] = []
	var linhas := ALTO + 3
	for j in linhas:
		var fila := PackedVector3Array()
		var u := clampf((j - 1) / float(ALTO), 0.0, 1.0)
		for i in VOLTA:
			var g := TAU * i / VOLTA
			var v := u * topo[i]
			var fj := v * ALTO
			var j0 := mini(int(fj), ALTO - 1)
			var r := lerpf(raio[j0 * VOLTA + i], raio[(j0 + 1) * VOLTA + i], fj - j0) + 0.005
			var e := esp[i]
			if j == 0 or j == linhas - 1:
				e = 0.0
			elif j == 1 or j == linhas - 2:
				e *= 0.72
			# costuras que dividem a espuma
			for cs: float in ([0.34, 0.66] if tipo == "hogu" else ([0.22, 0.44, 0.66, 0.86] if frente else [0.36, 0.72])):
				e -= esp[i] * 0.42 * exp(-pow((u - cs) / 0.022, 2.0))
			if frente:
				e -= esp[i] * 0.40 * exp(-pow((absf(cos(g)) - 0.36) / 0.05, 2.0))
			fila.append(Vector3(cos(g) * (r + e), lerpf(y0, y1, v), cz + sin(g) * (r + e)))
		P.append(fila)
	var N: Array[PackedVector3Array] = []
	for j in linhas:
		var nn := PackedVector3Array()
		for i in VOLTA:
			var du := P[j][(i + 1) % VOLTA] - P[j][(i + VOLTA - 1) % VOLTA]
			var dv := P[mini(j + 1, linhas - 1)][i] - P[maxi(j - 1, 0)][i]
			var m := dv.cross(du).normalized()
			var fora := Vector3(P[j][i].x, 0, P[j][i].z - cz)
			nn.append(-m if m.dot(fora) < 0.0 and j > 0 and j < linhas - 1 else m)
		N.append(nn)
	for j in linhas - 1:
		var u := (j - 0.5) / float(ALTO)
		for i in VOLTA:
			var g := TAU * (i + 0.5) / VOLTA
			if frente and sin(g) < -0.05:
				continue
			var cor := c
			match tipo:
				"hogu":
					if absf(cos(g)) > 0.86 or j <= 1 or j >= linhas - 3:
						cor = claro
				"receptor":
					cor = escuro if absf(cos(g)) > 0.80 or u < 0.20 else c
				_:
					if absf(cos(g)) > 0.80:
						cor = Color("#1d222d")
					elif u > 0.76 and u < 0.86:
						cor = Color("#dfe3e8")
			b.color(cor, 0.62 if tipo != "flutua" else 0.8).mat("vinil" if tipo != "flutua" else "tecido")
			var k1 := (i + 1) % VOLTA
			b._trin(P[j][i], N[j][i], P[j][k1], N[j][k1], P[j + 1][k1], N[j + 1][k1])
			b._trin(P[j][i], N[j][i], P[j + 1][k1], N[j + 1][k1], P[j + 1][i], N[j + 1][i])
	# alças por cima dos ombros
	for s in 2:
		var x := (0.088 if s == 0 else -0.088) * k
		var pts: Array = []
		for h in range(1, 12):
			var r: float = ombro[s][h]
			if r <= 0.0:
				r = maxf(ombro[s][h - 1], ombro[s][h + 1])
			if r > 0.0:
				var f := PI * h / 12.0
				pts.append(Vector3(x, yc + sin(f) * (r + 0.010), cz + cos(f) * (r + 0.010)))
		if pts.size() >= 3:
			# a fita nasce dentro da placa da frente e morre nas costas (no receptor ela cruza até o meio das costas)
			var pf := P[linhas - 3][posmod(roundi(atan2(1.0, x / 0.13) / TAU * VOLTA), VOLTA)]
			pts.push_front(Vector3(x, pf.y - 0.012, pf.z - 0.012))
			if frente:
				var fim: Vector3 = pts[-1]
				var jm := roundi(0.62 * ALTO)
				var costa := raio[jm * VOLTA + VOLTA * 3 / 4] + 0.008
				pts.append(Vector3(x * 0.72, lerpf(fim.y, lerpf(y0, y1, 0.62), 0.5), lerpf(fim.z, cz - costa, 0.6)))
				pts.append(Vector3(x * 0.28, lerpf(y0, y1, 0.62), cz - costa))
			else:
				var pt := P[linhas - 3][posmod(-roundi(atan2(1.0, x / 0.13) / TAU * VOLTA), VOLTA)]
				pts.append(Vector3(x, pt.y - 0.012, pt.z + 0.012))
			b.color(c if tipo != "flutua" else Color("#1d222d"), 0.7).mat("vinil" if tipo == "hogu" else "tecido")
			_fita(b, pts, 0.030 * k if not frente else 0.021 * k, 0.0085, Vector3(0, yc, cz))
	var anel := func(u: float, sobra: float, de: float, ate: float) -> Array:
		var out: Array = []
		for i in VOLTA + 1:
			var g := TAU * i / VOLTA - PI * 0.5
			var gg := wrapf(g, -PI, PI)
			if gg < de or gg > ate:
				continue
			var j := clampi(roundi(u * ALTO), 0, ALTO)
			var ii := posmod(roundi(g / TAU * VOLTA), VOLTA)
			var r := raio[j * VOLTA + ii] + sobra + (esp[ii] if not frente else 0.0)
			out.append(Vector3(cos(g) * r, lerpf(y0, y1, u), cz + sin(g) * r))
		return out
	if tipo == "hogu":
		# amarração cruzada nas costas
		b.color(claro, 0.8).mat("tecido")
		var costas: int = VOLTA * 3 / 4
		for h in 5:
			var j := 5 + h * 4
			var p0 := P[j][costas]
			var p1 := P[j + 4][costas]
			for s: float in [-1.0, 1.0]:
				b.tube([p0 + Vector3(s * 0.050, 0, -0.003), (p0 + p1) * 0.5 + Vector3(0, 0, -0.006), p1 + Vector3(-s * 0.050, 0, -0.003)], 0.0032, 5)
	elif tipo == "flutua":
		# zíper, cintos com fivela e puxador
		b.color(Color("#15181f"), 0.5).mat("borracha")
		var ziper: Array = []
		for j in range(1, linhas - 1):
			ziper.append(P[j][VOLTA / 4] + Vector3(0, 0, 0.001))
		b.tube(ziper, 0.0042, 5)
		for u: float in [0.16, 0.54]:
			b.color(Color("#15181f"), 0.8).mat("tecido")
			for dy: float in [-0.007, 0.007]:
				var cinto: Array = anel.call(u, 0.002, -PI, PI)
				b.tube(cinto.map(func(q: Vector3) -> Vector3: return q + Vector3(0, dy, 0)), 0.0065, 6, true)
			b.color(Color("#2b303c"), 0.35)
			var fv := P[1 + roundi(u * ALTO)][VOLTA / 4]
			b.rbox(Vector3(0.0, fv.y, fv.z + 0.010), Vector3(0.046, 0.030, 0.014), 0.004)
	else:
		b.color(Color("#15181f"), 0.8).mat("tecido")
		for u: float in [0.16, 0.56]:
			b.tube(anel.call(u, 0.006, -PI, 0.0), 0.0075, 6)
			var meia: Array = []
			for i in range(VOLTA / 2 + 1, VOLTA):
				var g := TAU * i / VOLTA
				var r := raio[clampi(roundi(u * ALTO), 0, ALTO) * VOLTA + i] + 0.008
				meia.append(Vector3(cos(g) * r, lerpf(y0, y1, u), cz + sin(g) * r))
			b.tube(meia, 0.0085, 6)
	return _pele(a, b, _pesos(peso, y0, y1))


static func _pesos(peso: PackedVector3Array, y0: float, y1: float) -> Callable:
	return func(p: Vector3) -> Vector3:
		var f := clampf((p.y - y0) / (y1 - y0), 0.0, 1.0) * ALTO
		var j0 := mini(int(f), ALTO - 1)
		return peso[j0].lerp(peso[j0 + 1], f - j0)


## Arqueiro destro: protetor de peito em tela do lado do arco, braçadeira no antebraço esquerdo, dedeira de couro na mão da corda e
## aljava com flechas no quadril.
static func arqueiro(a: Athlete, c: Color) -> void:
	if a.has_meta("protecao"):
		return
	a.set_meta("protecao", true)
	var L: Dictionary = a.body["L"]
	var k := a.height() / 1.78
	var y0 := float(L["crotch"]) + 0.20 * float(L["torso"])
	var y1 := float(L["crotch"]) + 0.88 * float(L["torso"])
	var cz := ((a.gp[Bn.RAIZ] as Vector3).z + (a.gp[Bn.PEITO] as Vector3).z) * 0.5
	var med := _mede(a, y0, y1, cz)
	var raio: PackedFloat32Array = med["raio"]
	var ponto := func(g: float, u: float, fora: float) -> Vector3:
		var fj := clampf(u, 0.0, 1.0) * ALTO
		var j0 := mini(int(fj), ALTO - 1)
		var fi := fposmod(g / TAU * VOLTA, VOLTA)
		var i0 := int(fi) % VOLTA
		var i1 := (i0 + 1) % VOLTA
		var r := lerpf(lerpf(raio[j0 * VOLTA + i0], raio[j0 * VOLTA + i1], fi - floorf(fi)), lerpf(raio[(j0 + 1) * VOLTA + i0], raio[(j0 + 1) * VOLTA + i1], fi - floorf(fi)), fj - j0) + fora
		return Vector3(cos(g) * r, lerpf(y0, y1, u), cz + sin(g) * r)
	var b := Build.new()
	# painel triangular: do meio do peito até debaixo do braço do arco
	b.color(c, 0.75).mat("tela")
	const NU := 12
	const NG := 12
	var P: Array = []
	for j in NU + 1:
		var u := lerpf(0.50, 0.94, j / float(NU))
		var f := j / float(NU)
		var g0 := lerpf(0.62, 0.30, smoothstep(0.0, 0.5, f)) if f < 0.5 else lerpf(0.30, 0.92, smoothstep(0.5, 1.0, f))
		var g1 := lerpf(1.10, 1.84, smoothstep(0.0, 0.55, f)) if f < 0.55 else lerpf(1.84, 1.20, smoothstep(0.55, 1.0, f))
		var fila: Array = []
		for i in NG + 1:
			fila.append(ponto.call(lerpf(g0, g1, i / float(NG)), u, 0.0065))
		P.append(fila)
	for j in NU:
		for i in NG:
			var q: Array = [P[j][i], P[j][i + 1], P[j + 1][i + 1], P[j + 1][i]]
			var n := ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5 - Vector3(0, ((q[0] as Vector3).y + (q[2] as Vector3).y) * 0.5, cz)
			n = n.normalized()
			b._trin(q[0], n, q[1], n, q[2], n)
			b._trin(q[0], n, q[2], n, q[3], n)
	var borda: Array = []
	for i in NG + 1:
		borda.append(P[0][i])
	for j in range(1, NU + 1):
		borda.append(P[j][NG])
	for i in range(NG - 1, -1, -1):
		borda.append(P[NU][i])
	for j in range(NU - 1, 0, -1):
		borda.append(P[j][0])
	b.color(GRAFITE, 0.7).mat("tecido")
	b.tube(borda, 0.0030, 6, true)
	# tira: do canto de cima passa pelo ombro direito, e de baixo do braço dá a volta nas costas
	var volta: Array = []
	for i in 19:
		volta.append(ponto.call(lerpf(0.45, 0.45 - PI - 0.95, i / 18.0), lerpf(0.66, 0.72, i / 18.0), 0.0055))
	b.tube(volta, 0.0052, 6)
	var ombro: PackedFloat32Array = med["ombro"][1]
	var alca: Array = [ponto.call(1.35, 0.90, 0.0065)]
	for h in range(2, 11):
		var r := maxf(ombro[h], maxf(ombro[h - 1], ombro[h + 1]))
		if r > 0.0:
			var f := PI * h / 12.0
			alca.append(Vector3(-0.088 * k, float(med["yc"]) + sin(f) * (r - 0.012 * k), cz + cos(f) * (r - 0.004)))
	alca.append(ponto.call(-PI * 0.62, 0.70, 0.0055))
	b.tube(alca, 0.0052, 6)
	# cinto e aljava no quadril direito
	var cinto: Array = []
	for i in VOLTA:
		cinto.append(ponto.call(TAU * i / VOLTA, 0.05, 0.004))
	for dy: float in [-0.010, 0.0, 0.010]:
		b.tube(cinto.map(func(q: Vector3) -> Vector3: return q + Vector3(0, dy, 0)), 0.0060, 6, true)
	_pele(a, b, _pesos(med["peso"], y0, y1))
	b = Build.new()
	var boca: Vector3 = (ponto.call(PI - 0.18, 0.05, 0.046) as Vector3) - (a.gp[Bn.RAIZ] as Vector3)
	var eixo := Vector3(-0.10, -1.0, -0.30).normalized()
	b.color(c.darkened(0.25), 0.55).mat("couro")
	b.tube([boca, boca + eixo * 0.20 * k, boca + eixo * 0.42 * k], [0.044, 0.041, 0.034], 16)
	b.color(GRAFITE, 0.6).mat("couro")
	b.ring(boca, 0.0445, 0.0045, eixo, 20, 6)
	b.ring(boca + eixo * 0.30 * k, 0.0400, 0.0040, eixo, 20, 6)
	var lado := eixo.cross(Vector3.FORWARD).normalized()
	var fr := eixo.cross(lado).normalized()
	for i in 5:
		var p := boca + (lado * cos(i * 1.26) + fr * sin(i * 1.26)) * 0.022
		b.color(Color("#20242c"), 0.4)
		b.cyl(p, p - eixo * 0.30 * k, 0.0026, 7)
		b.color([Color("#ffd23d"), Color("#ff5a4e"), Color("#17c3b2")][i % 3], 0.6)
		for w in 3:
			var d := (lado * cos(w * 2.094 + i) + fr * sin(w * 2.094 + i)) * 0.0085
			b.box(p - eixo * 0.262 * k + d, Vector3(0.0012, 0.045, 0.011), Basis(Quaternion(Vector3.UP, -eixo)) * Basis(Vector3.UP, -(w * 2.094 + i)))
		b.color(Color("#f2f3f6"), 0.4)
		b.cyl(p - eixo * 0.30 * k, p - eixo * 0.312 * k, 0.0034, 7)
	a.attach(Bn.RAIZ, b.node())
	# braçadeira por dentro do antebraço do arco
	var an: Vector3 = (a.gp[Bn.MAO_E] as Vector3) - (a.gp[Bn.ANTEBRACO_E] as Vector3)
	var dir := an.normalized()
	b = Build.new()
	var dentro := Vector3(0, 0, 1).slide(dir).normalized()
	b.at(Transform3D(Basis(dir.cross(dentro), -dir, dentro), Vector3.ZERO))
	b.color(c, 0.42).mat("vinil")
	_almofada(b, Vector3(0, -0.055 * k, 0.040 * k), Vector3(0, -0.200 * k, 0.031 * k), 0.026 * k, 0.021 * k, 0.0060, 0.0055, 0.6)
	b.color(GRAFITE, 0.8).mat("tecido")
	for h: float in [0.075, 0.175]:
		b.ring(Vector3(0, -h * k, 0), (0.0430 - 0.065 * h) * k, 0.0040, Vector3.UP, 18, 5)
	a.attach(Bn.ANTEBRACO_E, b.node())
	# dedeira na mão da corda
	b = Build.new()
	b.at(_mao(a, 1))
	b.color(Color("#7a4a26"), 0.7).mat("couro")
	_almofada(b, Vector3(0.012, 0.070, -0.015) * k, Vector3(0.010, 0.138, -0.013) * k, 0.030 * k, 0.026 * k, 0.0045, 0.0040, 0.5)
	b.color(ACO, 0.3).mat("metal_escovado")
	b.box(Vector3(0.012, 0.062, -0.021) * k, Vector3(0.050, 0.014, 0.004) * k)
	a.attach(Bn.MAO_D, b.node())


## Peça de vestir: a malha do Build ganha os pesos de raiz, coluna e peito e dobra com o esqueleto.
static func _pele(a: Athlete, b: Build, pesos: Callable) -> MeshInstance3D:
	var m := b.mesh()
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var ar := m.surface_get_arrays(s)
		var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var B := PackedInt32Array()
		var W := PackedFloat32Array()
		B.resize(V.size() * 4)
		W.resize(V.size() * 4)
		for i in V.size():
			var w: Vector3 = pesos.call(V[i])
			for j in 3:
				B[i * 4 + j] = j
				W[i * 4 + j] = w[j]
		ar[Mesh.ARRAY_BONES] = B
		ar[Mesh.ARRAY_WEIGHTS] = W
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		out.surface_set_material(s, m.surface_get_material(s))
	var mi := MeshInstance3D.new()
	mi.mesh = out
	mi.material_override = b.material()
	a.sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = a.sk.create_skin_from_rest_transforms()
	return mi
