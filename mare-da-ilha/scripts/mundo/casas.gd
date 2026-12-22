class_name Casas
extends RefCounted
## As construções da praia: casa térrea, sobrado e chalé de madeira, surf shop, quiosque e torre do
## salva-vidas. Frente em -Z (o mar), piso em y = 0; a fundação e a escada seguem o terreno de cada lugar.

const TROCA := 75.0                    # daqui para longe entra a versão leve
const CORES := {
	"tropical": [Color(0.93, 0.88, 0.76), Color(0.42, 0.62, 0.60), Color(0.90, 0.66, 0.36), Color(0.46, 0.60, 0.72), Color(0.86, 0.52, 0.42), Color(0.72, 0.76, 0.52)],
	"branca": [Color(0.95, 0.94, 0.91), Color(0.93, 0.91, 0.86), Color(0.90, 0.84, 0.74), Color(0.96, 0.95, 0.93)],
}
const FOLHAS := [Color(0.10, 0.26, 0.34), Color(0.16, 0.30, 0.20), Color(0.42, 0.20, 0.13), Color(0.80, 0.78, 0.72), Color(0.12, 0.34, 0.42)]
const BRANCO := Color(0.84, 0.82, 0.76)
const TABUA := Color(0.50, 0.36, 0.24)


# ------------------------------------------------------------------ modelos

## tipo 0 térrea, 1 sobrado, 2 chalé de madeira. Devolve {perto, longe, w, d, porta}.
static func modelo(tipo: int, sem: int, barro: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = sem
	var w := snappedf([r.randf_range(9.0, 12.5), r.randf_range(8.5, 11.0), r.randf_range(6.6, 8.0)][tipo], 0.1)
	var d := snappedf([r.randf_range(8.6, 10.0), r.randf_range(8.6, 9.8), r.randf_range(9.0, 10.5)][tipo], 0.1)
	var estado := r.state
	var m := {"w": w, "d": d, "tipo": tipo}
	for q: String in ["perto", "longe"]:
		r.state = estado
		var p := Obra.new()
		m["porta"] = _casa(p, tipo, w, d, barro, r, q == "perto")
		m[q] = p.malha()
	return m


static func _casa(p: Obra, tipo: int, w: float, d: float, barro: bool, r: RandomNumberGenerator, fino: bool) -> float:
	var X := Vector3.RIGHT; var Z := Vector3.BACK
	var var_z := 2.3 if tipo != 2 else 2.8                # fundura da varanda
	var andares := 2 if tipo == 1 else 1
	var ha := 2.85; var hs := ha * andares
	var esp := 0.18
	var zf := -d * 0.5 + var_z; var zb := d * 0.5
	var par := "parede" if tipo != 2 else "madeira"
	var cor: Color = Color.WHITE if tipo != 2 else [Color(0.58, 0.42, 0.28), Color(0.50, 0.52, 0.48), Color(0.62, 0.55, 0.42)][r.randi() % 3]
	var folha: Color = FOLHAS[r.randi() % FOLHAS.size()]
	var telha: Color = (Color(0.62, 0.27, 0.15) if barro else [Color(0.20, 0.30, 0.26), Color(0.44, 0.16, 0.12), Color(0.55, 0.56, 0.55)][r.randi() % 3])
	var lado := 1.0 if r.randf() < 0.5 else -1.0
	var px := lado * w * r.randf_range(0.05, 0.16)         # meio da porta
	# piso, laje e forro
	p.bloco("madeira", Vector3(0, -0.07, 0), Vector3(w + 0.1, 0.14, d + 0.1), TABUA)
	for a in range(1, andares + 1):
		p.bloco("reboco", Vector3(0, ha * a - 0.06, (zf + zb) * 0.5), Vector3(w - 0.02, 0.12, zb - zf - 0.02), Color(0.80, 0.78, 0.74))
	for a in andares:
		var y := ha * a
		# frente: porta (ou porta-balcão em cima) e janelas largas
		var vaos := []
		var pw := 0.96 if a == 0 else 1.7
		var pu := px + w * 0.5 - pw * 0.5
		vaos.append([pu, 0.0, pw, 2.16])
		var jan := []
		for s: float in [-1.0, 1.0]:
			var ini := 0.55 if s < 0.0 else pu + pw + 0.75
			var fim := pu - 0.75 if s < 0.0 else w - 0.55
			var n := maxi(int((fim - ini) / 2.7), 1 if fim - ini > 1.1 else 0)
			for k in n:
				var jw := minf(1.5, (fim - ini) / n - 0.5)
				jan.append([ini + (fim - ini) * (k + 0.5) / n - jw * 0.5, 0.86, jw, 1.28])
		p.parede(par, Vector3(-w * 0.5, y, zf), X, -Z, w, ha, esp, vaos + jan, cor)
		for j: Array in jan:
			p.janela(Vector3(-w * 0.5 + float(j[0]), y + float(j[1]), zf), X, -Z, j[2], j[3], esp, BRANCO, folha, true, r, fino)
		if a == 0:
			if fino:
				p.porta(Vector3(-w * 0.5 + pu, y, zf), X, -Z, pw, 2.16, esp, BRANCO, folha, 0.0 if r.randf() < 0.5 else r.randf_range(0.5, 1.2))
			else:
				p.bloco("tinta", Vector3(-w * 0.5 + pu + pw * 0.5, y + 1.08, zf + 0.08), Vector3(pw, 2.16, 0.05), folha)
		else:
			p.janela(Vector3(-w * 0.5 + pu, y + 0.02, zf), X, -Z, pw, 2.14, esp, BRANCO, folha, true, r, fino)
		# lados e fundo
		for s: float in [-1.0, 1.0]:
			var L := zb - zf - esp * 2.0
			var js := []
			for k in 2:
				if r.randf() < 0.85:
					js.append([L * (0.25 + 0.5 * k) - 0.55, 0.92, 1.1, 1.15])
			p.parede(par, Vector3(s * w * 0.5, y, zf + esp), Z, X * s, L, ha, esp, js, cor)
			for j: Array in js:
				p.janela(Vector3(s * w * 0.5, y + float(j[1]), zf + esp + float(j[0])), Z, X * s, j[2], j[3], esp, BRANCO, folha, r.randf() < 0.7, r, fino)
		var fu := [[w * 0.2, 1.0, 1.0, 1.0], [w * 0.68, 0.0, 0.9, 2.1]] if a == 0 else [[w * 0.3, 1.0, 1.1, 1.0]]
		p.parede(par, Vector3(-w * 0.5, y, zb), X, Z, w, ha, esp, fu, cor)
		for j: Array in fu:
			if float(j[1]) > 0.0:
				p.janela(Vector3(-w * 0.5 + float(j[0]), y + float(j[1]), zb), X, Z, j[2], j[3], esp, BRANCO, folha, false, r, fino)
			else:
				p.bloco("madeira", Vector3(-w * 0.5 + float(j[0]) + 0.45, y + 1.05, zb - 0.09), Vector3(0.9, 2.1, 0.05), folha)
		if fino:
			_sala(p, y, w, zf + esp, zb - esp, r)
	# vigas, colunas e o guarda-corpo da varanda
	var zc := -d * 0.5 + 0.14
	var nc := maxi(int(w / 3.0), 2)
	for i in nc + 1:
		var x := -w * 0.5 + 0.12 + (w - 0.24) * i / nc
		if fino:
			p.roda("madeira", Vector3(x, 0, zc), Vector3(x, hs - 0.1, zc), 0.085, 0.075, BRANCO if tipo != 2 else TABUA, 10, false)
			p.bloco("pedra", Vector3(x, 0.09, zc), Vector3(0.26, 0.18, 0.26), Color(0.7, 0.66, 0.6))
			for s: float in [-1.0, 1.0]:
				if absf(x + s * 0.5) < w * 0.5:
					p.barra("madeira", Vector3(x, hs - 0.68, zc), Vector3(x + s * 0.5, hs - 0.16, zc), 0.035, TABUA)
		else:
			p.barra("madeira", Vector3(x, 0, zc), Vector3(x, hs - 0.1, zc), 0.08, BRANCO)
	p.bloco("madeira", Vector3(0, hs - 0.09, zc), Vector3(w + 0.1, 0.18, 0.15), TABUA)
	for s: float in [-1.0, 1.0]:
		p.bloco("madeira", Vector3(s * (w * 0.5 - 0.09), hs - 0.09, (zc + zf) * 0.5), Vector3(0.15, 0.18, zf - zc), TABUA)
	if andares == 2:
		p.bloco("madeira", Vector3(0, ha - 0.07, (zc + zf) * 0.5 - 0.02), Vector3(w + 0.06, 0.14, zf - zc + 0.2), TABUA)
	for a in andares:
		if not fino or (tipo == 0 and r.randf() < 0.35):
			continue
		var gy := Vector3.UP * ha * a
		var a0 := Vector3(-w * 0.5 + 0.1, 0, zc) + gy; var b0 := Vector3(w * 0.5 - 0.1, 0, zc) + gy
		if a == 0:
			p.guarda(a0, Vector3(px - 0.75, 0, zc), BRANCO); p.guarda(Vector3(px + 0.75, 0, zc), b0, BRANCO)
		else:
			p.guarda(a0, b0, BRANCO)
		p.guarda(a0, Vector3(a0.x, a0.y, zf), BRANCO); p.guarda(b0, Vector3(b0.x, b0.y, zf), BRANCO)
	# telhado e oitões
	var beiral := 0.65
	if tipo == 2:
		var alt := w * 0.5 * r.randf_range(0.62, 0.80)
		p.telhado(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, hs, 0)), d, w, alt, beiral, telha, barro, fino)
		for q: Array in [[zf, -1.0], [zb, 1.0]]:
			_oitao(p, par, Vector3(0, hs, q[0]), X * float(q[1]) * -1.0, w, alt, cor)
		if fino:          # vidraça no alto da frente
			var g := [Vector3(-w * 0.20, hs + 0.25, zf - 0.03), Vector3(0, hs + alt * 0.72, zf - 0.03), Vector3(w * 0.20, hs + 0.25, zf - 0.03)]
			p.quad_uv("vidro", [g[2], g[1], g[0], g[0]], [Vector2.ZERO, Vector2.ONE, Vector2.ONE, Vector2.ONE], Color.WHITE)
			for i in 3:
				p.barra("madeira", g[i], g[(i + 1) % 3], 0.045, BRANCO)
			p.barra("madeira", Vector3(0, hs + 0.25, zf - 0.03), g[1], 0.03, BRANCO)
			p.barra("madeira", Vector3(-w * 0.5, hs + 0.02, -d * 0.5 - 0.5), Vector3(0, hs + alt - 0.05, -d * 0.5 - 0.5), 0.07, TABUA)
			p.barra("madeira", Vector3(w * 0.5, hs + 0.02, -d * 0.5 - 0.5), Vector3(0, hs + alt - 0.05, -d * 0.5 - 0.5), 0.07, TABUA)
	else:
		var alt := d * 0.5 * r.randf_range(0.44, 0.56)
		p.telhado(Transform3D(Basis.IDENTITY, Vector3(0, hs, 0)), w, d, alt, beiral, telha, barro, fino)
		for s: float in [-1.0, 1.0]:
			_oitao(p, par, Vector3(s * w * 0.5, hs, 0), Z * s, d, alt, cor)
			if fino:
				p.roda("pedra", Vector3(s * w * 0.5, hs + alt * 0.42, 0), Vector3(s * (w * 0.5 + 0.03), hs + alt * 0.42, 0), 0.24, 0.24, Color(0.75, 0.72, 0.66), 14)
				p.roda("vidro", Vector3(s * w * 0.5, hs + alt * 0.42, 0), Vector3(s * (w * 0.5 + 0.035), hs + alt * 0.42, 0), 0.17, 0.17, Color.WHITE, 14)
	if fino:
		_varanda(p, w, zc, zf, px, hs, ha, andares, r)
		if tipo != 2:
			var cx := -lado * w * 0.28                       # caixa-d'água azul no telhado
			var cy := hs + d * 0.5 * 0.5 * 0.55
			if barro and r.randf() < 0.6:
				p.roda("tinta", Vector3(cx, cy, d * 0.24), Vector3(cx, cy + 0.82, d * 0.24), 0.52, 0.62, Color(0.05, 0.17, 0.42), 16)
				p.roda("tinta", Vector3(cx, cy + 0.82, d * 0.24), Vector3(cx, cy + 0.98, d * 0.24), 0.66, 0.30, Color(0.06, 0.20, 0.48), 16)
				p.bloco("pedra", Vector3(cx, cy - 0.5, d * 0.24), Vector3(1.1, 1.0, 1.0), Color(0.7, 0.68, 0.64))
	return px


## Triângulo entre a parede e o telhado, com as duas faces.
static func _oitao(p: Obra, m: String, c: Vector3, u: Vector3, w: float, alt: float, cor: Color) -> void:
	var a := c - u * w * 0.5; var b := c + Vector3.UP * alt; var e := c + u * w * 0.5
	var uv := [Vector2.ZERO, Vector2(w * 0.5, alt), Vector2(w, 0), Vector2(w, 0)]
	p.quad_uv(m, [e, b, a, a], uv, cor); p.quad_uv(m, [a, b, e, e], uv, cor)


## O que se vê pela janela: divisória, sofá, mesa, quadro e luminária.
static func _sala(p: Obra, y: float, w: float, za: float, zb: float, r: RandomNumberGenerator) -> void:
	var zm := lerpf(za, zb, 0.62)
	p.bloco("reboco", Vector3(0, y + 1.36, zm), Vector3(w - 0.4, 2.7, 0.1), Color(0.60, 0.56, 0.48))
	var c := Color.from_hsv(r.randf(), 0.35, 0.40)
	var sx := r.randf_range(-0.25, 0.25) * w
	p.bloco("tinta", Vector3(sx, y + 0.24, zm - 0.55), Vector3(2.1, 0.42, 0.85), c)
	p.bloco("tinta", Vector3(sx, y + 0.56, zm - 0.20), Vector3(2.1, 0.55, 0.22), c.lightened(0.06))
	p.bloco("madeira", Vector3(sx, y + 0.36, zm - 1.6), Vector3(1.1, 0.05, 0.6), TABUA)
	p.bloco("tinta", Vector3(sx + 0.4, y + 1.65, zm - 0.07), Vector3(1.0, 0.7, 0.03), Color.from_hsv(r.randf(), 0.4, 0.6))
	p.barra("metal", Vector3(-sx, y + 2.7, (za + zm) * 0.5), Vector3(-sx, y + 2.2, (za + zm) * 0.5), 0.008, Color(0.1, 0.1, 0.1))
	p.roda("tinta", Vector3(-sx, y + 1.98, (za + zm) * 0.5), Vector3(-sx, y + 2.2, (za + zm) * 0.5), 0.22, 0.06, Color(0.9, 0.86, 0.75), 12)


## Rede, cadeiras, vaso, e pranchas encostadas.
static func _varanda(p: Obra, w: float, zc: float, zf: float, px: float, _hs: float, ha: float, andares: int, r: RandomNumberGenerator) -> void:
	var zm := (zc + zf) * 0.5 + 0.2
	var s := -signf(px) if px != 0.0 else 1.0
	# rede: catenária com franja, presa na parede e na coluna
	var x0 := s * (w * 0.5 - 0.35); var x1 := s * maxf(w * 0.5 - 3.3, 0.9)
	var cr := Color.from_hsv(r.randf(), r.randf_range(0.35, 0.7), r.randf_range(0.5, 0.85))
	var ant := []
	for k in 13:
		var t := k / 12.0
		var y := 1.62 - 1.05 * (1.0 - pow(2.0 * t - 1.0, 2.0))
		var meia := 0.52 * pow(sin(PI * clampf(t, 0.03, 0.97)), 0.5)
		var l := [Vector3(lerpf(x0, x1, t), y + meia * 0.30, zm - meia), Vector3(lerpf(x0, x1, t), y, zm), Vector3(lerpf(x0, x1, t), y + meia * 0.30, zm + meia)]
		if k > 0:
			for q in 2:
				var cc := cr if k % 3 else cr.lerp(Color(0.92, 0.9, 0.84), 0.7)
				p.quad("tinta", ant[q], l[q], l[q + 1], ant[q + 1], cc); p.quad("tinta", l[q], ant[q], ant[q + 1], l[q + 1], cc.darkened(0.12))
		ant = l
	# duas cadeiras e uma mesinha do outro lado
	var cx := -s * w * 0.32
	for k in 2:
		var c := Vector3(cx + (k * 2 - 1) * 0.62, 0, zm - 0.1)
		var cd: Color = [Color(0.86, 0.84, 0.78), Color(0.16, 0.36, 0.42)][r.randi() % 2]
		p.caixa("madeira", Transform3D(Basis(Vector3.RIGHT, 0.12), c + Vector3(0, 0.38, 0)), Vector3(0.54, 0.035, 0.52), cd)
		p.caixa("madeira", Transform3D(Basis(Vector3.RIGHT, 0.32), c + Vector3(0, 0.74, 0.33)), Vector3(0.54, 0.75, 0.03), cd)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			p.barra("madeira", c + Vector3(q.x * 0.26, 0, q.y * 0.24), c + Vector3(q.x * 0.26, 0.58, q.y * 0.24), 0.022, cd)
		for q: float in [-1.0, 1.0]:
			p.bloco("madeira", c + Vector3(q * 0.28, 0.59, 0), Vector3(0.08, 0.025, 0.6), cd)
	p.bloco("madeira", Vector3(cx, 0.44, zm - 0.15), Vector3(0.42, 0.03, 0.42), TABUA)
	p.barra("madeira", Vector3(cx, 0, zm - 0.15), Vector3(cx, 0.44, zm - 0.15), 0.035, TABUA)
	# vasos com folhagem comprida
	for k in 3:
		var v := Vector3(px + (0.95 + 0.0 * k) * (1.0 if k == 0 else -1.0), 0, zf - 0.35) if k < 2 else Vector3(-s * (w * 0.5 - 0.4), 0, zf - 0.4)
		p.roda("telha", v, v + Vector3(0, 0.36, 0), 0.13, 0.20, Color(0.66, 0.31, 0.18), 12)
		for f in 13:
			var a := TAU * f * 0.381966; var L := r.randf_range(0.5, 0.95)
			var dr := Vector3(cos(a), 0, sin(a)); var la := Vector3(-sin(a), 0, cos(a)) * 0.032
			var p0 := v + Vector3(0, 0.34, 0) + dr * 0.04; var p1 := p0 + dr * L * 0.28 + Vector3(0, L * 0.72, 0); var p2 := p1 + dr * L * 0.42 + Vector3(0, -L * 0.05, 0)
			var g := Color(0.07, 0.20, 0.05).lerp(Color(0.20, 0.34, 0.08), r.randf())
			p.quad("tinta", p0 - la, p0 + la, p1 + la, p1 - la, g); p.quad("tinta", p0 + la, p0 - la, p1 - la, p1 + la, g)
			p.quad_uv("tinta", [p1 - la, p1 + la, p2, p2], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g); p.quad_uv("tinta", [p1 + la, p1 - la, p2, p2], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g)
	# arandela
	for a in andares:
		p.bloco("metal", Vector3(px + 0.78, ha * a + 2.02, zf - 0.07), Vector3(0.10, 0.22, 0.12), Color(0.10, 0.10, 0.10))


# ------------------------------------------------------------------ no terreno

## Assenta um modelo em (x, z): piso acima do ponto mais alto, fundação, escada, quintal. Devolve o nó.
static func assentar(cen: Cenario, m: Dictionary, x: float, z: float, giro: float, cor: Color, barra: Color, r: RandomNumberGenerator, prancha: bool) -> Node3D:
	var rel := cen.rel
	var w: float = m["w"]; var d: float = m["d"]
	var t := Transform3D(Basis(Vector3.UP, giro), Vector3(x, 0, z))
	var solo := func(q: Vector3) -> float:
		var g := t * Vector3(q.x, 0, q.z)
		return rel.pisa(g.x, g.z) if rel.tem else cen.mar.chao(g.x, g.z)
	var lo := 1e9; var hi := -1e9
	for i in 5:
		for j in 5:
			var y: float = solo.call(Vector3(w * (i - 2) * 0.25, 0, d * (j - 2) * 0.25))
			lo = minf(lo, y); hi = maxf(hi, y)
	var piso := hi + (0.95 if m["tipo"] == 2 else 0.34)
	var no := Node3D.new()
	no.position = Vector3(x, piso, z); no.rotation.y = giro
	cen.add_child(no)
	for q: String in ["perto", "longe"]:
		var mi := MeshInstance3D.new()
		mi.mesh = m[q]
		mi.set_instance_shader_parameter("cor_casa", cor)
		mi.set_instance_shader_parameter("barra", barra)
		if q == "perto":
			mi.visibility_range_end = TROCA
		else:
			mi.visibility_range_begin = TROCA
		no.add_child(mi)
	var p := Obra.new()
	var ch := func(q: Vector3) -> float: return float(solo.call(q)) - piso
	if m["tipo"] == 2:
		for i in 4:
			for j in 4:
				var q := Vector3(w * (i / 3.0 - 0.5) * 0.94, 0, d * (j / 3.0 - 0.5) * 0.94)
				var y: float = ch.call(q)
				p.roda("madeira", Vector3(q.x, y - 0.5, q.z), Vector3(q.x, -0.13, q.z), 0.12, 0.11, Color(0.36, 0.28, 0.20), 9, false)
				p.bloco("pedra", Vector3(q.x, y + 0.02, q.z), Vector3(0.42, 0.24, 0.42), Color(0.66, 0.64, 0.60))
			p.bloco("madeira", Vector3(w * (i / 3.0 - 0.5) * 0.94, -0.22, 0), Vector3(0.14, 0.2, d), TABUA)
	else:
		p.bloco("pedra", Vector3(0, (lo - piso - 0.5 - 0.13) * 0.5, 0), Vector3(w + 0.06, piso - lo + 0.5 - 0.13, d + 0.06), Color(0.58, 0.53, 0.47))
	var ponta := p.escada("madeira" if m["tipo"] == 2 else "pedra", Vector3(m["porta"], 0, -d * 0.5 - 0.03), Vector3(0, 0, -1), 1.35, ch, TABUA if m["tipo"] == 2 else Color(0.95, 0.88, 0.78))
	# caminho de pedras até a rua
	for k in 6:
		var q := Vector3(float(m["porta"]) + sin(k * 1.9) * 0.18, 0, -d * 0.5 - ponta - 0.5 - k * 0.78)
		var y: float = ch.call(q)
		p.caixa("pedra", Transform3D(Basis(Vector3.UP, k * 1.3), Vector3(q.x, y - 0.02, q.z)), Vector3(0.62 + 0.1 * sin(k * 4.0), 0.09, 0.46), Color(0.62, 0.58, 0.52))
	# varal com roupa ao lado
	if r.randf() < 0.7:
		var sx := w * 0.5 + 1.5
		var a := Vector3(sx, 0, -d * 0.1); var b := Vector3(sx, 0, d * 0.42)
		a.y = ch.call(a); b.y = ch.call(b)
		for q: Vector3 in [a, b]:
			p.roda("madeira", q - Vector3(0, 0.4, 0), q + Vector3(0, 1.95, 0), 0.045, 0.04, Color(0.42, 0.34, 0.26), 8)
			p.barra("madeira", q + Vector3(-0.35, 1.85, 0), q + Vector3(0.35, 1.85, 0), 0.025, Color(0.42, 0.34, 0.26))
		for l: float in [-0.3, 0.3]:
			p.barra("metal", a + Vector3(l, 1.87, 0), b + Vector3(l, 1.87, 0), 0.006, Color(0.8, 0.8, 0.8))
			var zz := 0.35
			while zz < a.distance_to(b) - 0.9:
				var L := r.randf_range(0.45, 0.95); var hh := r.randf_range(0.45, 0.95)
				if r.randf() < 0.75:
					var o := a.lerp(b, zz / a.distance_to(b)) + Vector3(l, 1.86, 0); var o2 := a.lerp(b, (zz + L) / a.distance_to(b)) + Vector3(l, 1.86, 0)
					var cc := Color.from_hsv(r.randf(), r.randf_range(0.05, 0.6), r.randf_range(0.45, 0.9))
					p.quad("tinta", o, o2, o2 - Vector3(0.03, hh, 0), o - Vector3(-0.03, hh, 0), cc); p.quad("tinta", o2, o, o - Vector3(-0.03, hh, 0), o2 - Vector3(0.03, hh, 0), cc.darkened(0.15))
				zz += L + r.randf_range(0.08, 0.3)
	var mb := MeshInstance3D.new()
	mb.mesh = p.malha()
	mb.visibility_range_end = 190.0
	no.add_child(mb)
	if prancha:
		for k in r.randi_range(1, 3):
			var pr := Prancha3D.new()
			no.add_child(pr)
			pr.montar(Dados.surfistas[r.randi() % Dados.surfistas.size()]["prancha"])
			encosta(pr, Vector3(float(m["porta"]) - signf(m["porta"]) * (1.5 + k * 0.55), 0.03, -d * 0.5 + (2.3 if m["tipo"] != 2 else 2.8) - 0.05), 0.16)
			for g in pr.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).visibility_range_end = 110.0
	var l := OmniLight3D.new()
	l.position = Vector3(float(m["porta"]) + 0.6, 2.1, -d * 0.5 + 1.6)
	l.light_color = Color(1.0, 0.70, 0.40); l.omni_range = 9.0; l.light_energy = 0.0
	l.distance_fade_enabled = true; l.distance_fade_begin = 90.0; l.distance_fade_length = 30.0
	l.visible = false
	no.add_child(l)
	cen.luzes.append([l, 1.5])
	cen.casas.append(no)
	no.set_meta("d", d)
	cen.solidos.append([x, z, w * 0.5 + 0.1, d * 0.5 + 0.1, giro])
	cen.livres.append([x, z, w * 0.5 + 3.0, d * 0.5 + 3.2])
	return no


## Prancha em pé, rabeta no chão, encostada numa parede cuja face olha para -Z.
static func encosta(pr: Prancha3D, pe: Vector3, inclina := 0.12) -> void:
	var c := float(pr.ficha.get("comprimento", 1.83))
	var bico := Vector3(0, cos(inclina), sin(inclina)); var deck := Vector3(0, sin(inclina), -cos(inclina))
	pr.transform = Transform3D(Basis(deck.cross(bico), deck, bico), pe - Vector3(0, 0, sin(inclina) * c + 0.06) + bico * c * 0.5)


# ------------------------------------------------------------------ loja, quiosque e torre

static func loja(cen: Cenario, o: Vector3, barro: bool) -> void:
	cen.livres.append([o.x, o.z, 9.5, 8.0])
	cen.solidos.append([o.x, o.z + 0.4, 5.6, 3.4, 0.0])
	var r := RandomNumberGenerator.new(); r.seed = 5
	var p := Obra.new()
	var X := Vector3.RIGHT; var Z := Vector3.BACK
	var cor := Color(0.20, 0.42, 0.44); var cla := Color(0.86, 0.83, 0.74)
	var w := 10.0; var zf := -1.8; var zb := 3.2; var alt := 3.05; var piso := 0.32
	# base que desce até a areia, deck e piso
	p.bloco("pedra", Vector3(0, -0.75, 0.7), Vector3(w + 0.1, 1.9, zb - zf + 0.1), Color(0.60, 0.55, 0.48))
	p.bloco("madeira", Vector3(0, piso - 0.07, (zf - 4.9) * 0.5), Vector3(w + 1.0, 0.14, 4.9 + zf), TABUA)
	for i in 5:
		for z: float in [-4.7, -3.3]:
			p.roda("madeira", Vector3(-5.2 + i * 2.6, -1.2, z), Vector3(-5.2 + i * 2.6, piso - 0.1, z), 0.09, 0.09, TABUA, 8, false)
	p.bloco("madeira", Vector3(0, piso - 0.02, 0.7), Vector3(w - 0.1, 0.06, zb - zf - 0.1), Color(0.58, 0.44, 0.30))
	var b := Vector3(0, piso, 0)
	# frente toda aberta no meio, vitrines dos lados
	p.parede("madeira", b + Vector3(-w * 0.5, 0, zf), X, -Z, w, alt, 0.16, [[0.55, 0.55, 1.75, 1.75], [3.0, 0.0, 4.0, 2.5], [7.7, 0.55, 1.75, 1.75]], cor)
	for x: float in [0.55, 7.7]:
		p.janela(b + Vector3(-w * 0.5 + x, 0.55, zf), X, -Z, 1.75, 1.75, 0.16, cla, cla, false, r, true)
	for s: float in [-1.0, 1.0]:
		p.parede("madeira", b + Vector3(s * w * 0.5, 0, zf + 0.16), Z, X * s, zb - zf - 0.32, alt, 0.16, [[1.6, 1.0, 1.4, 1.0]], cor)
		p.janela(b + Vector3(s * w * 0.5, 1.0, zf + 1.76), Z, X * s, 1.4, 1.0, 0.16, cla, cla, false, r, true)
		# portas de correr abertas
		p.caixa("madeira", Transform3D(Basis.IDENTITY, b + Vector3(s * 3.0, 1.2, zf - 0.06)), Vector3(1.0, 2.35, 0.05), cla)
		p.barra("madeira", b + Vector3(s * 2.55, 0.1, zf - 0.1), b + Vector3(s * 3.45, 2.3, zf - 0.1), 0.03, cor)
	p.parede("madeira", b + Vector3(-w * 0.5, 0, zb), X, Z, w, alt, 0.16, [], cor)
	p.barra("metal", b + Vector3(-3.6, 2.52, zf - 0.1), b + Vector3(3.6, 2.52, zf - 0.1), 0.022, Color(0.12, 0.12, 0.12))
	p.bloco("madeira", b + Vector3(0, alt - 0.03, 0.7), Vector3(w - 0.1, 0.05, zb - zf - 0.1), Color(0.62, 0.50, 0.36))
	p.bloco("reboco", b + Vector3(0, 1.5, zb - 0.19), Vector3(w - 0.34, 2.96, 0.04), Color(0.88, 0.85, 0.77))
	# telhado cobre o deck
	var telha := Color(0.62, 0.28, 0.16) if barro else Color(0.42, 0.44, 0.43)
	p.telhado(Transform3D(Basis.IDENTITY, b + Vector3(0, alt, -0.75)), w + 0.6, 8.0, 1.95, 0.5, telha, barro, true)
	for s: float in [-1.0, 1.0]:
		_oitao(p, "madeira", b + Vector3(s * (w * 0.5 - 0.01), alt, -0.75), Z * s, 8.0, 1.95, cor)
		p.bloco("madeira", b + Vector3(s * (w * 0.5 + 0.1), alt - 0.09, -3.2), Vector3(0.14, 0.18, 3.0), TABUA)
	p.bloco("madeira", b + Vector3(0, alt - 0.09, -4.6), Vector3(w + 0.5, 0.18, 0.15), TABUA)
	for i in 5:
		var x := -5.0 + i * 2.5
		p.roda("madeira", b + Vector3(x, 0, -4.6), b + Vector3(x, alt - 0.15, -4.6), 0.085, 0.075, cla, 10, false)
		for s: float in [-1.0, 1.0]:
			if absf(x + s * 0.55) < 5.2:
				p.barra("madeira", b + Vector3(x, alt - 0.75, -4.6), b + Vector3(x + s * 0.55, alt - 0.16, -4.6), 0.035, TABUA)
	for q: Array in [[-5.0, -1.4], [1.4, 5.0]]:
		p.guarda(b + Vector3(q[0], 0, -4.6), b + Vector3(q[1], 0, -4.6), cla, 0.8)
	var ch := func(q: Vector3) -> float: return (cen.mar.chao(o.x + q.x, o.z + q.z) - o.y)
	p.escada("madeira", b + Vector3(0, 0, -4.92), Vector3(0, 0, -1), 2.6, ch, TABUA, false)
	# balcão, araras com camisetas, prateleira e parafinas
	p.bloco("madeira", b + Vector3(2.9, 0.5, 1.5), Vector3(2.4, 1.0, 0.6), Color(0.50, 0.33, 0.20))
	p.bloco("madeira", b + Vector3(2.9, 1.03, 1.5), Vector3(2.6, 0.06, 0.75), Color(0.70, 0.55, 0.38))
	p.bloco("tinta", b + Vector3(3.4, 1.2, 1.5), Vector3(0.36, 0.28, 0.3), Color(0.10, 0.10, 0.11))
	for k in 8:
		p.roda("tinta", b + Vector3(2.0 + 0.12 * k, 1.06, 1.35 + 0.1 * (k % 2)), b + Vector3(2.0 + 0.12 * k, 1.10, 1.35 + 0.1 * (k % 2)), 0.045, 0.045, Color.from_hsv(k * 0.13, 0.45, 0.9), 10)
	for a in 2:
		var c := b + Vector3(-3.0 + a * 2.2, 0, 0.1 + a * 0.5)
		p.barra("metal", c + Vector3(-0.75, 1.45, 0), c + Vector3(0.75, 1.45, 0), 0.016, Color(0.7, 0.7, 0.7))
		for s: float in [-0.75, 0.75]:
			p.barra("metal", c + Vector3(s, 0, 0), c + Vector3(s, 1.45, 0), 0.016, Color(0.7, 0.7, 0.7))
			p.barra("metal", c + Vector3(s, 0.02, -0.3), c + Vector3(s, 0.02, 0.3), 0.016, Color(0.7, 0.7, 0.7))
		for k in 15:
			var x := -0.68 + k * 0.097
			var cc := Color.from_hsv(r.randf(), r.randf_range(0.1, 0.75), r.randf_range(0.25, 0.9))
			p.caixa("tinta", Transform3D(Basis(Vector3.UP, r.randf_range(-0.12, 0.12)), c + Vector3(x, 1.10, 0)), Vector3(0.035, 0.62, 0.40), cc)
			p.caixa("tinta", Transform3D(Basis(Vector3.UP, r.randf_range(-0.1, 0.1)), c + Vector3(x, 1.27, 0)), Vector3(0.03, 0.2, 0.60), cc)
	for k in 3:
		p.bloco("madeira", b + Vector3(3.1, 1.5 + k * 0.45, zb - 0.38), Vector3(3.0, 0.035, 0.32), Color(0.62, 0.46, 0.30))
		for q in 7:
			p.bloco("tinta", b + Vector3(1.8 + q * 0.42, 1.62 + k * 0.45, zb - 0.38), Vector3(0.28, 0.20, 0.24), Color.from_hsv(r.randf(), 0.4, r.randf_range(0.4, 0.9)))
	# placa
	p.bloco("madeira", b + Vector3(0, alt + 0.42, -4.95), Vector3(5.6, 0.86, 0.07), Color(0.13, 0.085, 0.055))
	for s: float in [-1.0, 1.0]:
		p.bloco("madeira", b + Vector3(0, alt + 0.42 + s * 0.43, -4.97), Vector3(5.7, 0.06, 0.11), cla)
		p.bloco("madeira", b + Vector3(s * 2.82, alt + 0.42, -4.97), Vector3(0.06, 0.9, 0.11), cla)
	var mi := MeshInstance3D.new(); mi.mesh = p.malha(); mi.position = o
	cen.add_child(mi)
	var l := Label3D.new()
	l.text = "SURF SHOP"
	l.font = Tema.fonte("tit"); l.font_size = 150; l.pixel_size = 0.0044; l.outline_size = 0
	l.modulate = Color(0.96, 0.93, 0.86); l.shaded = true
	l.position = o + b + Vector3(0, alt + 0.42, -5.0); l.rotation.y = PI
	cen.add_child(l)
	# pranchas no fundo da loja e no deck
	var k := 0
	for f: Dictionary in Dados.surfistas:
		if k >= 11:
			break
		var pr := Prancha3D.new()
		cen.add_child(pr)
		pr.montar(f["prancha"])
		encosta(pr, o + b + (Vector3(-4.4 + k * 0.72, 0.02, zb - 0.22) if k < 8 else Vector3([-4.45, -3.95, 4.3][k - 8], 0.02, zf - 0.02)), 0.10)
		for g in pr.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 90.0
		k += 1
	for x: float in [-2.6, 2.6]:
		_luz(cen, o + b + Vector3(x, 2.6, -1.0 + x * 0.5), 2.2, 9.0)


static func _luz(cen: Cenario, p: Vector3, forca: float, alc: float) -> void:
	var l := OmniLight3D.new()
	l.position = p; l.light_color = Color(1.0, 0.72, 0.42); l.omni_range = alc; l.light_energy = 0.0; l.visible = false
	l.distance_fade_enabled = true; l.distance_fade_begin = 90.0; l.distance_fade_length = 30.0
	cen.add_child(l)
	cen.luzes.append([l, forca])


static func quiosque(cen: Cenario, o: Vector3) -> void:
	cen.livres.append([o.x, o.z, 6.0, 5.5])
	cen.solidos.append([o.x, o.z, 3.1, 2.4, 0.0])
	var p := Obra.new()
	var X := Vector3.RIGHT; var Z := Vector3.BACK
	var am := Color(0.88, 0.66, 0.30); var az := Color(0.10, 0.36, 0.42); var cla := Color(0.86, 0.83, 0.74)
	p.bloco("madeira", Vector3(0, 0.18, 0), Vector3(6.6, 0.14, 5.2), TABUA)
	for x: float in [-3.1, -1.0, 1.0, 3.1]:
		for z: float in [-2.4, 0.0, 2.4]:
			p.roda("madeira", Vector3(x, -1.2, z), Vector3(x, 0.12, z), 0.09, 0.09, TABUA, 8, false)
	var y := 0.25
	# balcão em L de tábua com tampo grosso
	p.bloco("madeira", Vector3(0, y + 0.52, -1.35), Vector3(4.5, 1.04, 0.12), az)
	p.bloco("madeira", Vector3(0, y + 1.08, -1.42), Vector3(4.8, 0.07, 0.62), Color(0.62, 0.45, 0.29))
	for s: float in [-1.0, 1.0]:
		p.bloco("madeira", Vector3(s * 2.2, y + 0.52, -0.55), Vector3(0.12, 1.04, 1.5), az)
		p.bloco("madeira", Vector3(s * 2.2, y + 1.08, -0.55), Vector3(0.4, 0.07, 1.6), Color(0.62, 0.45, 0.29))
	p.parede("reboco", Vector3(-2.3, y, 1.75), X, Z, 4.6, 2.6, 0.14, [[2.9, 0.0, 0.9, 2.05]], am)
	for k in 2:
		p.bloco("madeira", Vector3(-0.7, y + 1.35 + k * 0.5, 1.45), Vector3(2.6, 0.035, 0.3), Color(0.55, 0.40, 0.26))
		for q in 9:
			p.roda("vidro" if q % 3 == 0 else "tinta", Vector3(-1.8 + q * 0.27, y + 1.37 + k * 0.5, 1.45), Vector3(-1.8 + q * 0.27, y + 1.62 + k * 0.5, 1.45), 0.04, 0.022, Color.from_hsv(fmod(q * 0.21 + k * 0.4, 1.0), 0.6, 0.6), 8)
	p.bloco("tinta", Vector3(-1.75, y + 0.95, 1.30), Vector3(0.75, 1.9, 0.65), Color(0.80, 0.10, 0.08))
	p.bloco("vidro", Vector3(-1.75, y + 1.1, 0.96), Vector3(0.6, 1.4, 0.03), Color.WHITE)
	p.bloco("metal", Vector3(-0.6, y + 0.45, 1.35), Vector3(1.2, 0.9, 0.55), Color(0.7, 0.7, 0.7))
	# cocos, chapa e guardanapo
	for q in 9:
		var c := Vector3(1.0 + (q % 4) * 0.21 + (q / 4) * 0.1, y + 1.20 + (q / 4) * 0.16, -1.38 + (q % 2) * 0.12)
		p.roda("tinta", c - Vector3(0, 0.09, 0), c, 0.06, 0.105, Color(0.16, 0.30, 0.07), 10, false); p.roda("tinta", c, c + Vector3(0, 0.09, 0), 0.105, 0.05, Color(0.18, 0.33, 0.08), 10)
	# esteios e palha em quatro camadas
	for a in 6:
		var g := TAU * (a + 0.5) / 6.0
		var e := Vector3(cos(g) * 3.0, 0, sin(g) * 2.45)
		p.roda("madeira", e + Vector3(0, y, 0), e + Vector3(0, 2.85, 0), 0.10, 0.085, Color(0.46, 0.34, 0.24), 9, false)
		p.barra("madeira", e + Vector3(0, 2.8, 0), Vector3(0, 4.7, 0), 0.055, Color(0.46, 0.34, 0.24))
	for a in 6:
		var g0 := TAU * (a + 0.5) / 6.0; var g1 := TAU * (a + 1.5) / 6.0
		p.barra("madeira", Vector3(cos(g0) * 3.0, 2.78, sin(g0) * 2.45), Vector3(cos(g1) * 3.0, 2.78, sin(g1) * 2.45), 0.06, Color(0.46, 0.34, 0.24))
	var N := 28
	for camada in 5:
		var t0 := camada / 5.0; var t1 := t0 + 0.30
		for k in N:
			var a0 := TAU * k / N; var a1 := TAU * (k + 1) / N
			var f := func(a: float, t: float, sob: float) -> Vector3: return Vector3(cos(a) * 4.1 * t, 4.95 - 2.35 * pow(t, 0.92) + sob, sin(a) * 3.5 * t)
			var tb := minf(t1, 1.08)
			var q := [f.call(a0, maxf(t0, 0.02), 0.02 * camada), f.call(a1, maxf(t0, 0.02), 0.02 * camada), f.call(a1, tb, 0.10), f.call(a0, tb, 0.10)]
			var L: float = (q[0] as Vector3).distance_to(q[3])
			var u0 := a0 * 3.8 + camada * 1.7; var u1 := a1 * 3.8 + camada * 1.7
			var uv := [Vector2(u0, L), Vector2(u1, L), Vector2(u1, 0), Vector2(u0, 0)]
			var cor := Color(0.58, 0.46, 0.27).lerp(Color(0.42, 0.35, 0.24), fmod(k * 0.37 + camada * 0.21, 1.0))
			p.quad_uv("palha", q, uv, cor)
			p.quad_uv("palha", [q[1], q[0], q[3], q[2]], [uv[1], uv[0], uv[3], uv[2]], cor.darkened(0.45))
	# bancos altos, cardápio e varal de lâmpadas
	for i in 4:
		var x := -1.7 + i * 1.15
		p.roda("madeira", Vector3(x, y + 0.70, -2.15), Vector3(x, y + 0.75, -2.15), 0.18, 0.18, Color(0.66, 0.48, 0.30), 14)
		for q in 3:
			var g := TAU * q / 3.0
			p.barra("madeira", Vector3(x + cos(g) * 0.20, y, -2.15 + sin(g) * 0.20), Vector3(x + cos(g) * 0.09, y + 0.7, -2.15 + sin(g) * 0.09), 0.02, Color(0.45, 0.32, 0.2))
	p.caixa("madeira", Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-2.9, y + 0.55, -2.35)), Vector3(0.7, 1.1, 0.04), Color(0.50, 0.36, 0.24))
	p.caixa("tinta", Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-2.9, y + 0.57, -2.38)), Vector3(0.6, 0.95, 0.03), Color(0.03, 0.05, 0.045))
	for l in 6:
		p.caixa("tinta", Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-2.93 + 0.03 * (l % 2), y + 0.92 - l * 0.13, -2.45 + l * 0.026)), Vector3(0.44 - 0.07 * (l % 3), 0.028, 0.012), cla)
	for i in 14:
		var g := PI + PI * (i + 0.5) / 14.0
		p.roda("tinta", Vector3(cos(g) * 3.4, 2.52, sin(g) * 2.9), Vector3(cos(g) * 3.4, 2.62, sin(g) * 2.9), 0.03, 0.012, Color(0.98, 0.85, 0.55), 6)
	var ch := func(q: Vector3) -> float: return (cen.mar.chao(o.x + q.x, o.z + q.z) - o.y)
	p.escada("madeira", Vector3(0, y, -2.62), Vector3(0, 0, -1), 2.4, ch, TABUA, false)
	var mi := MeshInstance3D.new(); mi.mesh = p.malha(); mi.position = o
	cen.add_child(mi)
	_luz(cen, o + Vector3(0, 2.6, -0.6), 2.4, 9.0)


## Torre: plataforma a 2,31 m, cabine com janelas, escada inclinada que chega ao piso, telhado de quatro águas.
static func torre(cen: Cenario, o: Vector3) -> void:
	cen.solidos.append([o.x, o.z, 1.6, 1.6, 0.0])
	var p := Obra.new()
	var X := Vector3.RIGHT; var Z := Vector3.BACK
	var cla := Color(0.86, 0.84, 0.78); var am := Color(0.86, 0.58, 0.10); var ve := Color(0.72, 0.10, 0.07)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			p.barra("madeira", Vector3(sx * 1.45, -1.0, sz * 1.45), Vector3(sx * 1.25, 2.2, sz * 1.25), 0.085, cla)
	for s: float in [-1.0, 1.0]:
		p.barra("madeira", Vector3(-1.38, 0.3, s * 1.38), Vector3(1.27, 1.95, s * 1.28), 0.04, cla)
		p.barra("madeira", Vector3(1.38, 0.3, s * 1.38), Vector3(-1.27, 1.95, s * 1.28), 0.04, cla)
		p.barra("madeira", Vector3(s * 1.38, 0.3, 1.38), Vector3(s * 1.28, 1.95, -1.27), 0.04, cla)
		p.bloco("madeira", Vector3(s * 1.25, 2.13, 0), Vector3(0.12, 0.16, 3.1), TABUA)
	p.bloco("madeira", Vector3(0, 2.25, 0), Vector3(3.2, 0.12, 3.2), Color(0.66, 0.56, 0.44))
	var b := Vector3(0, 2.31, 0)
	# cabine no fundo; o vigia fica na frente
	var w := 2.1; var zf := -0.25; var zb := 1.35; var alt := 2.05
	p.parede("madeira", b + Vector3(-w * 0.5, 0, zf), X, -Z, w, alt, 0.08, [[0.15, 0.0, 0.72, 1.85], [1.05, 0.85, 0.9, 0.8]], am)
	p.janela(b + Vector3(-w * 0.5 + 1.05, 0.85, zf), X, -Z, 0.9, 0.8, 0.08, cla, cla, false, _rng(3), true)
	for s: float in [-1.0, 1.0]:
		p.parede("madeira", b + Vector3(s * w * 0.5, 0, zf + 0.08), Z, X * s, zb - zf - 0.16, alt, 0.08, [[0.25, 0.85, 0.95, 0.8]], am)
		p.janela(b + Vector3(s * w * 0.5, 0.85, zf + 0.33), Z, X * s, 0.95, 0.8, 0.08, cla, cla, false, _rng(4), true)
	p.parede("madeira", b + Vector3(-w * 0.5, 0, zb), X, Z, w, alt, 0.08, [], am)
	for q: Array in [[Vector3(0, 0.42, zf - 0.012), Vector3(w, 0.22, 0.02)], [Vector3(0, 0.42, zb + 0.012), Vector3(w, 0.22, 0.02)], [Vector3(-w * 0.5 - 0.012, 0.42, 0.55), Vector3(0.02, 0.22, zb - zf)], [Vector3(w * 0.5 + 0.012, 0.42, 0.55), Vector3(0.02, 0.22, zb - zf)]]:
		if (q[1] as Vector3).x < 1.0 or float((q[0] as Vector3).z) > 0.0:
			p.bloco("tinta", b + (q[0] as Vector3), q[1], ve)
	# quatro águas com beiral que cobre a plataforma
	var c := b + Vector3(0, alt + 0.85, 0.35)
	for k in 4:
		var n := Basis(Vector3.UP, k * PI * 0.5) * Vector3(0, 0, -1); var u := n.cross(Vector3.UP)
		var m := b + Vector3(0, alt - 0.05, 0.35) + n * 1.75
		var e0 := m - u * 1.75; var e1 := m + u * 1.75
		p.quad_uv("madeira", [e1, e0, c, c], [Vector2(3.5, 0), Vector2.ZERO, Vector2(1.75, 1.95), Vector2(1.75, 1.95)], cla)
		p.quad_uv("madeira", [e0, e1, c, c], [Vector2.ZERO, Vector2(3.5, 0), Vector2(1.75, 1.95), Vector2(1.75, 1.95)], Color(0.45, 0.36, 0.26))
		p.barra("madeira", e0, e1, 0.05, ve)
	for s: float in [-1.0, 1.0]:
		p.guarda(b + Vector3(s * 1.5, 0, -1.5), b + Vector3(s * 1.5, 0, 1.5), cla, 0.9)
		p.barra("madeira", b + Vector3(s * 1.5, 0, -1.5), b + Vector3(s * 1.5, alt, -1.38), 0.05, cla)
	p.guarda(b + Vector3(-0.45, 0, -1.5), b + Vector3(1.5, 0, -1.5), cla, 0.9)
	# escada encostada na frente, à esquerda da grade
	var y0 := cen.mar.chao(o.x - 0.98, o.z - 2.75) - o.y
	var pe := Vector3(-0.98, y0 - 0.15, -2.75); var to := b + Vector3(-0.98, 0.0, -1.55)
	for s: float in [-0.36, 0.36]:
		p.barra("madeira", pe + X * s, to + X * s + (to - pe).normalized() * 0.95, 0.04, cla)
	var nd := 9
	for i in nd:
		var q := pe.lerp(to, (i + 0.9) / nd)
		p.bloco("madeira", q, Vector3(0.72, 0.045, 0.17), Color(0.66, 0.56, 0.44))
	# boia, prancha de resgate e bandeira
	p.barra("metal", b + Vector3(1.42, 0, 1.42), b + Vector3(1.42, 3.9, 1.42), 0.022, Color(0.9, 0.9, 0.9))
	p.quad("pano", b + Vector3(1.46, 3.85, 1.42), b + Vector3(2.46, 3.8, 1.42), b + Vector3(2.46, 3.15, 1.42), b + Vector3(1.46, 3.15, 1.42), Color("#d62828"), Vector2(0.4, 0.4))
	for k in 16:
		var g0 := TAU * k / 16.0; var g1 := TAU * (k + 1) / 16.0
		p.roda("tinta", b + Vector3(0.85 + cos(g0) * 0.26, 0.47 + sin(g0) * 0.26, -1.56), b + Vector3(0.85 + cos(g1) * 0.26, 0.47 + sin(g1) * 0.26, -1.56), 0.055, 0.055, ve if k % 4 < 2 else cla, 8, false)
	var mi := MeshInstance3D.new(); mi.mesh = p.malha(); mi.position = o
	cen.add_child(mi)


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = s
	return r
