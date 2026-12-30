extends RefCounted
## Guarnições de remo e canoagem: o que muda de um barco para outro (física, casco, postos) e as posturas novas,
## remo de ponta com as duas mãos no mesmo cabo e canoa de joelhos remando de um lado só.
## Proa em +Z. No remo o atleta fica de costas para a proa (girado 180°); na canoagem, de frente.

## C arrasto (desaceleração = C v³), td puxada (s), rmin volta mínima, voga: soma à voga do plano, remos: 2 parelho, 1 de ponta.
const CLASSES := {
	"skiff": {"n": 1, "C": 0.0040, "td": 0.72, "rmin": 0.42, "voga": 0.0, "popa": 4.0},
	"duplo": {"n": 2, "C": 0.0035, "td": 0.68, "rmin": 0.39, "voga": 2.0, "popa": 5.1, "leme": 0.06, "casco": "skiff2", "postos": [0.62, -0.78]},
	"oito": {"n": 8, "C": 0.0028, "td": 0.62, "rmin": 0.35, "voga": 5.0, "popa": 8.9, "leme": 0.05, "casco": "oito", "timao": -6.72,
		"postos": [3.96, 2.58, 1.20, -0.18, -1.56, -2.94, -4.32, -5.70]},
	"k1": {"n": 1, "C": 0.0058, "tmin": 0.33, "td": 0.30, "cad": 3.5, "popa": 2.5},
	"k4": {"n": 4, "C": 0.0034, "tmin": 0.30, "td": 0.27, "cad": 3.85, "popa": 5.4, "leme": 0.055, "casco": "k4", "postos": [1.62, 0.56, -0.50, -1.56]},
	"c1": {"n": 1, "C": 0.0072, "td": 0.50, "rmin": 0.28, "voga": 0.0, "popa": 2.5, "casco": "c1"},
}
const PONTA := Vector3(0.84, 0.405, 0.35)     # forqueta do remo de ponta, no espaço do remador
const CABO := 1.06                            # dela ao fim do cabo
const PA := 2.36                              # dela ao meio da pá


## Casco com postos, forquetas e bancos. Devolve o nó e os bancos que correm no trilho.
static func barco(cl: String, c1: Color, c2: Color, cod: String, raia: int) -> Dictionary:
	var d: Dictionary = CLASSES[cl]
	var tipo: String = d["casco"]
	var n := Barcos.seco(tipo, c1, c2)
	var par := Barcos._cores(c1, c2)
	var b := Build.new()
	Barcos._aba(b, tipo)
	var bancos: Array = []
	var postos: Array = d.get("postos", [0.0])
	for k in postos.size():
		var z: float = postos[k]
		if cl == "duplo" or cl == "oito":
			_posto_remo(b, z, cl == "oito", 1.0 if k % 2 == 0 else -1.0)
			var banco := _banco()
			banco.position.z = z
			n.add_child(banco)
			bancos.append(banco)
		elif cl == "k4":
			b.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
			b.color(Color("#22252c"), 0.55).mat("plastico")
			b.rbox(Vector3(0, 0.055, -0.02), Vector3(0.28, 0.035, 0.26), 0.015)
			b.rbox(Vector3(0, 0.10, -0.14), Vector3(0.26, 0.09, 0.03), 0.012)
			# convés entre os postos: a cabine é aberta só em volta de cada um
			b.color(par[0], 0.3).mat("polido")
			if k > 0:
				b.rbox(Vector3(0, 0.262, 0.66), Vector3(0.33, 0.05, 0.20), 0.02)
			b.at(Transform3D.IDENTITY)
	var L: float = Barcos.TIPOS[tipo]["L"]
	b.color(par[1], 0.3).mat("polido")
	b.box(Vector3(0, -0.05, -L * 0.40), Vector3(0.005, 0.12, 0.16))
	if cl == "c1":
		# calço de espuma para o joelho e apoio do pé da frente
		b.color(Color("#2b6fb8"), 0.9).mat("borracha")
		b.rbox(Vector3(0, 0.085, -0.10), Vector3(0.20, 0.10, 0.26), 0.03)
		b.color(Color("#22252c"), 0.6).mat("plastico")
		b.box(Vector3(0, 0.05, 0.40), Vector3(0.24, 0.03, 0.34))
	else:
		b.color(Color("#f4f4f2"), 0.7).mat("borracha")
		b.ball(Vector3(0, Barcos.ponto(tipo, L * 0.499, 1.0).y - 0.02, L * 0.5), 0.022, 14)
	n.add_child(b.node())
	var claro := (par[0] as Color).get_luminance() > 0.55
	Barcos.pais(n, tipo, cod, -L * 0.26 if cl != "oito" else 6.4, 0.87 if cl != "k4" and cl != "c1" else 0.80, 0.085, Color("#14161d") if claro else Color.WHITE)
	Barcos.numero(n, Vector3(0, Barcos.ponto(tipo, L * 0.43, 2.0).y, L * 0.43), raia, 0.15)
	return {"node": n, "bancos": bancos}


static func _banco() -> Node3D:
	var a := Build.new()
	a.color(Color("#1f2128"), 0.4).mat("polido")
	for s: float in [1.0, -1.0]:
		a.ball(Vector3(0.068 * s, 0.186, 0.0), 0.075, 16, Vector3(1.0, 0.16, 1.18))
	a.rbox(Vector3(0, 0.178, 0), Vector3(0.20, 0.014, 0.12), 0.006)
	return a.node()


static func _posto_remo(b: Build, z: float, ponta: bool, lado: float) -> void:
	b.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
	b.color(Color("#c4c9d3"), 0.3).mat("metal_escovado")
	for s: float in [1.0, -1.0]:
		b.beam(Vector3(0.095 * s, 0.150, -0.46), Vector3(0.095 * s, 0.158, 0.40), 0.022, 0.012)
	b.color(Color("#23262e"), 0.5).mat("plastico")
	for q: float in [-0.44, 0.38]:
		b.box(Vector3(0, 0.140, q), Vector3(0.23, 0.014, 0.03))
	b.box(Vector3(0, 0.205, -0.735), Vector3(0.215, 0.27, 0.012), Basis(Vector3.RIGHT, -0.67))
	var lados: Array = [lado] if ponta else [1.0, -1.0]
	for s: float in lados:
		var p := (PONTA if ponta else Moves.PINO) as Vector3
		var g := Vector3(p.x * s, p.y, -p.z)
		var borda := 0.27 if ponta else 0.16
		b.color(Color("#1c1e25"), 0.3).mat("polido")
		b.tube([g + Vector3(0, -0.05, 0), Vector3(borda * s, 0.21, -0.10)], 0.014, 8)
		b.tube([g + Vector3(0, -0.05, 0), Vector3(borda * s, 0.21, -0.62)], 0.012, 8)
		b.tube([g + Vector3(0, 0.062, 0), Vector3(borda * s, 0.24, 0.16)], 0.009, 7)
		b.color(Color("#d3d7df"), 0.25).mat("cromado")
		b.cyl(g + Vector3(0, -0.07, 0), g + Vector3(0, 0.070, 0), 0.0075, 10)
		b.color(Color("#2a5fd0"), 0.5).mat("plastico")
		b.box(g + Vector3(0, -0.030, 0), Vector3(0.045, 0.012, 0.075))
		b.box(g + Vector3(0, 0, 0.036), Vector3(0.045, 0.068, 0.010))
		b.box(g + Vector3(0, 0, -0.036), Vector3(0.040, 0.068, 0.010))
	b.at(Transform3D.IDENTITY)


## Remo de ponta. `bordo` +1: remo do lado esquerdo do remador. Os ombros acompanham o cabo no ataque.
static func ponta(a: Athlete, ph: float, bordo: float, pa_y := -0.02, vira := 0.0) -> Dictionary:
	var r := Moves.remo(a, ph, pa_y, vira)
	var hs := a.hip_h / 0.95
	var drive: float = r["drive"]
	var arms := clampf(drive * 2.6 - 1.6, 0, 1)
	var hz: float = (r["hip"] as Vector3).z
	var back := clampf(drive * 1.7 - 0.55, 0, 1)
	var maos := hz + lerpf(lerpf(0.70, 0.42, back), 0.09, arms) * hs
	var g := asin(clampf((maos - PONTA.z) / CABO, -0.62, 0.62))
	var inc := asin(clampf((PONTA.y - pa_y) / PA, -0.5, 0.5))
	var fim := Vector3(bordo * (PONTA.x - CABO * cos(g) * cos(inc)), PONTA.y + CABO * sin(inc), PONTA.z + CABO * sin(g))
	var eixo := (Vector3(bordo * PONTA.x, PONTA.y, PONTA.z) - fim).normalized()
	var fora := fim + eixo * 0.05                # mão de fora na ponta do cabo
	var dentro := fim + eixo * 0.36              # mão de dentro perto da forqueta
	r["hl" if bordo > 0.0 else "hr"] = dentro + Vector3(0, 0.012, 0)
	r["hr" if bordo > 0.0 else "hl"] = fora + Vector3(0, 0.012, 0)
	var gira := bordo * lerpf(20.0, -6.0, drive)
	r["spine"] = (r["spine"] as Vector3) + Vector3(0, gira, -bordo * lerpf(5.0, 0.0, drive))
	r["head"] = (r["head"] as Vector3) + Vector3(0, -gira * 0.7, 0)
	r["giro_p"] = g
	r["inc_p"] = inc
	return r


## Transformação do remo de ponta no espaço do remador girado (barco), a partir do rig de `ponta`. lado do barco = -bordo.
static func remo_ponta(r: Dictionary, bordo: float) -> Transform3D:
	var sg := -bordo
	var g: float = r["giro_p"]
	var b := Basis(Vector3.UP, (0.0 if sg > 0.0 else PI) - g * sg) * Basis(Vector3.BACK, -float(r["inc_p"])) * Basis(Vector3.RIGHT, float(r["vira"]) * 1.45 * sg)
	return Transform3D(b * Basis.from_scale(Vector3(1.29, 1.1, 1.1)), Vector3(PONTA.x * sg, PONTA.y, -PONTA.z))


## Timoneiro: sentado baixo na popa, de frente para a proa, mãos nas cordas do leme, corpo indo com a remada.
static func timoneiro(a: Athlete, ph: float, grita := 0.0) -> Dictionary:
	var k := a.hip_h / 0.95
	var v := sin(TAU * ph)
	return {"hip": Vector3(0, 0.20 * k, -0.05), "rot": Vector3(-12 + 4.0 * v, 0, 0), "spine": Vector3(18 - 3.0 * v + 6.0 * grita, 0, 0), "head": Vector3(-8 - 6.0 * grita, 0, 0),
		"hl": Vector3(0.20, 0.36, 0.30) * k, "hr": Vector3(-0.20, 0.36, 0.30) * k, "fl": Vector3(0.09, 0.16, 0.62) * k, "fr": Vector3(-0.09, 0.16, 0.62) * k,
		"flp": Vector3(0.35, 1, 0), "frp": Vector3(-0.35, 1, 0), "flf": Vector3(0, 0.6, 0.8), "frf": Vector3(0, 0.6, 0.8)}


## Canoa: um joelho no calço (o do lado do remo), o outro pé à frente. ph 0 entrada, 0.45 saída, até 1 a volta por cima.
## lado +1 rema à esquerda. j 0..1: virada em J no fim, a pá segura o rumo. Devolve o rig e o remo em pad_t (mão de cima) e pad_b (pá).
static func canoa(a: Athlete, ph: float, lado: float, j := 0.0) -> Dictionary:
	var k := a.hip_h / 0.95
	var puxa := smoothstep(0.0, 1.0, clampf(ph / 0.45, 0, 1))
	var volta := smoothstep(0.0, 1.0, clampf((ph - 0.52) / 0.48, 0, 1))
	var d := puxa if ph < 0.52 else 1.0 - volta
	var fora := 0.0 if ph < 0.45 else sin(PI * clampf((ph - 0.45) / 0.55, 0.0, 1.0))
	var la := Vector3(lado, 1, 1)
	var pa := Vector3(0.33 + 0.16 * fora + 0.05 * j, lerpf(-0.36, -0.30, d) + 0.62 * fora, lerpf(1.18, -0.02, d)) * la
	var alto := Vector3(lerpf(0.10, 0.20, d), lerpf(1.36, 1.20, d) * k + 0.10 * fora, lerpf(0.72, 0.36, d) * k) * la
	var eixo := (pa - alto).normalized()
	var baixo := alto + eixo * 0.70 * k
	var cima := "hr" if lado > 0.0 else "hl"
	var baix := "hl" if lado > 0.0 else "hr"
	var r := {"hip": Vector3(0.03 * lado, 0.60 * k, lerpf(0.04, -0.03, d) * k), "rot": Vector3(lerpf(30, 8, d), -10.0 * lado * (1.0 - d), 0), "spine": Vector3(lerpf(26, 10, d), -30.0 * lado * lerpf(1.0, -0.35, d), -6.0 * lado),
		"head": Vector3(lerpf(-34, -12, d), 24.0 * lado * lerpf(1.0, -0.3, d), 0)}
	r[cima] = alto
	r[baix] = baixo
	r[cima + "p"] = Vector3(-0.8 * lado, 0.2, -0.3)
	r[baix + "p"] = Vector3(0.8 * lado, -0.2, -0.5)
	var jo := "fl" if lado > 0.0 else "fr"          # joelho no chão: lado do remo
	var pe := "fr" if lado > 0.0 else "fl"
	r[jo] = Vector3(0.075 * lado, 0.17, -0.40 * k)
	r[jo + "p"] = Vector3(0.10 * lado, -1.0, 0.55)
	r[jo + "f"] = Vector3(0, -0.85, -0.5)
	r[pe] = Vector3(-0.09 * lado, 0.155, 0.43 * k)
	r[pe + "p"] = Vector3(-0.25 * lado, 0.6, 1.0)
	r[pe + "f"] = Vector3(0, -0.05, 1)
	r["pad_t"] = alto
	r["pad_b"] = pa
	return r


## Canoa de slalom: os dois joelhos no fundo, sentado nos calcanhares, saia fechada na cintura. cruza 0..1: a pá passa
## por cima do convés e entra do outro lado sem trocar as mãos. lado +1 rema à esquerda.
static func canoa_slalom(a: Athlete, ph: float, lado: float, amp := 1.0, cruza := 0.0) -> Dictionary:
	var k := a.hip_h / 0.95
	var puxa := smoothstep(0.0, 1.0, clampf(ph / 0.45, 0, 1))
	var volta := smoothstep(0.0, 1.0, clampf((ph - 0.52) / 0.48, 0, 1))
	var d := puxa if ph < 0.52 else 1.0 - volta
	var fora := 0.0 if ph < 0.45 else sin(PI * clampf((ph - 0.45) / 0.55, 0.0, 1.0))
	var pa := Vector3(lerpf(0.52 + 0.14 * fora, -0.50, cruza) * lado, lerpf(-0.34, -0.26, d) + 0.55 * fora + 0.05 * cruza, lerpf(lerpf(0.55, 1.05, amp), 0.05 + 0.35 * cruza, d))
	var alto := Vector3(lerpf(lerpf(0.16, 0.24, d), 0.10, cruza) * lado, lerpf(1.10, 0.98, d) * k + 0.08 * fora, lerpf(0.50, 0.30, d) * k)
	var eixo := (pa - alto).normalized()
	var baixo := alto + eixo * 0.60 * k
	var cima := "hr" if lado > 0.0 else "hl"
	var baix := "hl" if lado > 0.0 else "hr"
	var gira := lerpf(-24.0 * lerpf(1.0, -0.4, d) * amp, 34.0, cruza) * lado
	var r := {"hip": Vector3(0, 0.33 * k, -0.06), "rot": Vector3(lerpf(20, 8, d), 0, 0), "spine": Vector3(lerpf(18, 6, d) * amp, gira, -7.0 * lado * (1.0 - 2.0 * cruza)), "head": Vector3(lerpf(-24, -10, d), -gira * 0.7, 0)}
	r[cima] = alto
	r[baix] = baixo
	r[cima + "p"] = Vector3(-0.8 * lado, 0.1, -0.4)
	r[baix + "p"] = Vector3(0.7 * lado, -0.4, -0.5)
	for sg: float in [1.0, -1.0]:
		var l := "fl" if sg > 0.0 else "fr"
		r[l] = Vector3(0.10 * sg, 0.12, -0.34 * k)
		r[l + "p"] = Vector3(0.45 * sg, -0.6, 1.0)
		r[l + "f"] = Vector3(0, -0.9, -0.4)
	r["pad_t"] = alto
	r["pad_b"] = pa
	return r


## Remo da canoa: origem na mão de cima, pá em -Y, punho em T.
static func pagaia() -> Node3D:
	var b := Build.new()
	b.color(Color("#16181e"), 0.3).mat("polido")
	b.tube([Vector3(0, 0, 0), Vector3(0, -1.18, 0)], 0.0145, 10)
	b.color(Color("#2a2d36"), 0.8).mat("borracha")
	b.cyl(Vector3(-0.055, 0.012, 0), Vector3(0.055, 0.012, 0), 0.016, 10)
	b.color(Color("#e9ebef"), 0.3).mat("polido")
	b.rbox(Vector3(0, -1.40, 0), Vector3(0.215, 0.50, 0.014), 0.006)
	b.color(Color("#17191f"), 0.4).mat("polido")
	b.rbox(Vector3(0, -1.16, 0), Vector3(0.06, 0.10, 0.018), 0.006)
	return b.node()


## O mesmo, preso às palmas de verdade: o corpo chega à pose com um atraso, e o remo tem de ir com as mãos. cima: 0 esquerda, 1 direita.
static func pagaia_nas_maos(a: Athlete, no: Node3D, cima: int) -> Transform3D:
	var inv := no.global_transform.affine_inverse()
	var t := inv * a.palm(cima)
	var y := (t - inv * a.palm(1 - cima)).normalized()
	var x := Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), t)


static func lugar_pagaia(r: Dictionary) -> Transform3D:
	var t: Vector3 = r["pad_t"]
	var y := (t - (r["pad_b"] as Vector3)).normalized()
	var x := Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), t)


## Repete o corpo de um remador noutro posto usando o mesmo esqueleto: a guarnição rival rema junta de graça.
static func clona(a: Athlete, onde: Node3D, t: Transform3D) -> void:
	var mi: MeshInstance3D = a.body["mesh"]
	var c := MeshInstance3D.new()
	c.mesh = mi.mesh
	c.skin = mi.skin
	c.cast_shadow = mi.cast_shadow
	c.layers = mi.layers
	c.material_override = mi.material_override
	c.extra_cull_margin = 2.0
	onde.add_child(c)
	for k in mi.mesh.get_surface_count():
		c.set_surface_override_material(k, mi.get_surface_override_material(k))
	c.transform = t
	c.skeleton = c.get_path_to(a.sk)
