extends Sport
## Base das provas de pista: monta o velódromo, põe cada ciclista na bicicleta sobre a pista inclinada, câmera e mapa.
const Ciclo = preload("res://scripts/sports/ciclo.gd")
const Rider = preload("res://scripts/sports/rider_pose.gd")
const Miolo = preload("res://scripts/venue/props_velodromo.gd")
const VOLTA := Ciclo.VOLTA

var gr: Array = []                 # um por ciclista em cena
var miolo := {}
var state := "espera"
var fem := false
var _mapa := PackedVector2Array()


func _palco(equipes := false) -> void:
	fem = ev["sexo"] == "f"
	Venues.velodrome(self)
	if Sport.draw_anim or not Cast.stub:
		miolo = Miolo.monta(self, equipes)
	intro_len = 6.0
	hype_base = 0.3
	for i in 49:
		var o := Venues.oval_point(VOLTA * i / 48.0, Ciclo.VL, Ciclo.VR).origin
		_mapa.append(Vector2(o.x, o.z) / 47.0)


func build() -> void:
	super.build()
	cam.tele = 1.0


## Senta o atleta na bicicleta. aero: 0 mãos em cima, 1 embaixo no guidão; clip: extensor de perseguição e contrarrelógio.
func ciclista(a: Athlete, cor: Color, casco: Color, clip := false, modelo := "pista") -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	a.get_parent().remove_child(a)
	n.add_child(a)
	var b := Gear.bike(modelo, cor)
	n.add_child(b)
	if clip:
		b.add_child(Rider.extensor(modelo))
	var hel := Gear.helmet(a, "bike", casco)
	hel.name = "Capacete"
	var r := {"n": n, "a": a, "bike": b, "modelo": modelo, "c": Ciclo.new(), "ph": rng.randf(), "aero": 0.9, "clip": 1.0 if clip else 0.0,
		"stand": 0.0, "sprint": 0.0, "guid": 0.0, "tomba": 0.0, "fim_t": -1.0, "nota": 0.0, "quer": 0.0, "freia": 0.0, "alvo": 0.5}
	gr.append(r)
	return r


## Põe o ciclista no lugar e na pose do momento.
func _veste(r: Dictionary, dt: float) -> void:
	var c: Ciclo = r["c"]
	var n: Node3D = r["n"]
	var t := Venues.velo_xf(c.s, c.x)
	var fase := float(r["ph"]) + c.v * dt / c.dev
	r["ph"] = fase
	r["stand"] = move_toward(float(r["stand"]), float(r["sprint"]), dt * 2.2)
	var st := float(r["stand"])
	n.transform = Transform3D(t.basis * Basis(Vector3.BACK, Ciclo.quadro(c.s, c.v) + float(r["tomba"]) + st * 0.075 * sin(TAU * fase)) * Basis(Vector3.UP, clampf(-c.lado / maxf(c.v, 2.0), -0.30, 0.30)), t.origin)
	if not Sport.draw_anim or not n.visible:
		return
	_pose(r, dt)


func _pose(r: Dictionary, dt: float) -> void:
	var c: Ciclo = r["c"]
	var a: Athlete = r["a"]
	var st := float(r["stand"])
	var fase := float(r["ph"])
	var rig := Rider.cycle(a, fase, r["modelo"], st * 0.45, float(r["aero"]))
	var clip := float(r["clip"]) * (1.0 - smoothstep(0.05, 0.6, st))
	if clip > 0.0:
		Rider.clipe(a, rig, r["modelo"], clip)
	if float(r["fim_t"]) >= 0.0:
		r["fim_t"] = float(r["fim_t"]) + dt
		Rider.chegada(a, rig, float(r["fim_t"]), float(r["nota"]))
	if absf(float(r["guid"])) > 0.01:
		Rider.vira(rig, r["modelo"], float(r["guid"]))
	a.set_rig(rig, 0.3)
	Gear.spin(r["bike"], r["modelo"], c.s, fase)
	Gear.steer(r["bike"], r["modelo"], float(r["guid"]))


func _larga(i: int) -> void:
	if i < ath.size():
		ath[i].grip = [0.8, 0.8]


# ------------------------------------------------------------------ comandos comuns

## Quanto dá para andar de lado nesta velocidade (m/s).
static func lateral(v: float) -> float:
	return clampf(0.35 + 0.21 * v, 0.4, 3.4)


## O comando do jogador: cima pedala, solto mantém o giro, baixo segura os pedais, A é tudo.
func _comanda(r: Dictionary, cruzeiro := 3.4) -> void:
	var c: Ciclo = r["c"]
	var y := Ctl.dir.y
	r["freia"] = 0.0
	if Ctl.held("a"):
		r["quer"] = 99999.0
		r["sprint"] = 1.0
	else:
		r["sprint"] = 0.0
		if y > 0.15:
			r["quer"] = maxf(c.pede(c.v), c.cp * (0.4 + cruzeiro * y))
		elif y < -0.15:
			r["quer"] = 0.0
			r["freia"] = -y * 190.0
		else:
			r["quer"] = c.pede(c.v) if c.v > 1.5 else 0.0
	c.lado = lerpf(c.lado, Ctl.dir.x * lateral(c.v), 0.20)


## Leva a velocidade até o alvo sem gastar mais do que precisa.
func _mantem(r: Dictionary, alvo: float, pressa := 0.9) -> void:
	var c: Ciclo = r["c"]
	r["freia"] = 0.0
	r["sprint"] = 0.0
	if c.v > alvo + 0.12:
		r["quer"] = 0.0
		r["freia"] = minf(190.0, (c.v - alvo) * 120.0)
	else:
		r["quer"] = maxf(0.0, c.pede(maxf(alvo, 0.5)) + c.m * (alvo - c.v) * pressa * maxf(c.v, 1.0))


func _vai_para(r: Dictionary, x: float, k := 1.6) -> void:
	var c: Ciclo = r["c"]
	var mx := lateral(c.v)
	c.lado = lerpf(c.lado, clampf((x - c.x) * k, -mx, mx), 0.16)


## Ninguém sai da pista nem entra na faixa azul.
func _borda(c: Ciclo) -> void:
	if c.x < 0.15:
		c.x = 0.15
		c.lado = maxf(c.lado, 0.0)
	elif c.x > 6.7:
		c.x = 6.7
		c.lado = minf(c.lado, 0.0)


# ------------------------------------------------------------------ câmera e tela

## Atrás do ciclista, acompanhando a curva por dentro: a pista sobe atrás dele e uma câmera reta entraria na madeira.
func _persegue(s: float, x: float, dist := 8.0, alto := 2.7, frente := 7.0, z := 46.0, k := 6.0) -> void:
	var o := Venues.velo_xf(s - dist, clampf(x * 0.7, 0.3, 4.0)).origin
	var a := Venues.velo_xf(s + frente, x * 0.85 + 0.2).origin
	cam.to(o + Vector3(0, alto, 0), a + Vector3(0, 0.55, 0), z, k)


## Câmera do miolo, que gira com quem passa.
func _de_dentro(s: float, x: float, dist := 10.0, alto := 2.0, z := 36.0) -> void:
	var t := Venues.velo_xf(s, x)
	var centro := Vector3(-t.origin.x, 0, -t.origin.z).normalized()
	cam.to(t.origin + centro * dist + Vector3(0, alto - t.origin.y * 0.5, 0), t.origin + Vector3(0, 0.8, 0), z, 5.0)


func _intro_cam(u: float) -> void:
	if gr.is_empty():
		cam.to(Vector3(4, 5, 14), Vector3(0, 1, 28), 44, 3.0)
		return
	var c: Ciclo = gr[0]["c"]
	var t := Venues.velo_xf(c.s, 1.2)
	var plano := Transform3D(Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)), t.origin)
	cam.to(plano * Vector3(lerpf(7.5, 4.6, u), lerpf(3.4, 1.7, u), lerpf(10.0, 5.6, u)), plano * Vector3(0, 0.9, -0.4), 42, 3.0)


## A pista vista de cima com um ponto por ciclista: [[s, cor, raio], ...].
func _desenha_mapa(h: Hud, c: Vector2, raio: float, pontos: Array, marca := -1.0) -> void:
	var l := PackedVector2Array()
	for p in _mapa:
		l.append(c + p * raio)
	h.draw_polyline(l, Color(Hud.NAVY, 0.80), 17.0, true)
	h.draw_polyline(l, Color(Hud.WHITE, 0.30), 2.0, true)
	for q: Array in ([[0.0, Hud.WHITE]] if marca < 0.0 else [[0.0, Hud.WHITE], [marca, Hud.GOLD]]):
		var t := Venues.oval_point(q[0], Ciclo.VL, Ciclo.VR)
		var o := Vector2(t.origin.x, t.origin.z) / 47.0 * raio
		var d := Vector2(t.basis.x.x, t.basis.x.z) * 9.0
		h.draw_line(c + o - d, c + o + d, q[1], 3.0, true)
	for q: Array in pontos:
		var o := Venues.oval_point(q[0], Ciclo.VL, Ciclo.VR).origin
		h.draw_circle(c + Vector2(o.x, o.z) / 47.0 * raio, float(q[2]) + 2.0, Hud.NAVY, true, -1, true)
		h.draw_circle(c + Vector2(o.x, o.z) / 47.0 * raio, q[2], q[1], true, -1, true)


## Só cabem n linhas no quadro: quem joga aparece sempre, com a colocação certa.
static func _recorta(rows: Array, n: int) -> Array:
	for k in rows.size():
		if not (rows[k] as Dictionary).has("pos"):
			rows[k]["pos"] = k + 1
	for k in range(n, rows.size()):
		if bool(rows[k]["p"].get("eu", false)):
			return rows.slice(0, n - 1) + [rows[k]]
	return rows.slice(0, n)


## No meio do pelotão: a seta dourada em cima de quem você conduz.
func _seta(h: Hud) -> void:
	var n: Node3D = gr[me]["n"]
	var p := n.global_position + n.global_transform.basis.y * 1.95
	if cam.is_position_behind(p):
		return
	var q := cam.unproject_position(p) * (Vector2(h.W, h.H) / h.get_viewport_rect().size)
	if q.y > h.H - 190.0:
		return
	var y := q.y + 3.0 * sin(t * 4.0)
	h.draw_colored_polygon(PackedVector2Array([Vector2(q.x - 14, y - 17), Vector2(q.x + 14, y - 17), Vector2(q.x, y + 3)]), Hud.NAVY)
	h.draw_colored_polygon(PackedVector2Array([Vector2(q.x - 9.5, y - 14.5), Vector2(q.x + 9.5, y - 14.5), Vector2(q.x, y - 0.5)]), Hud.GOLD)


func _ronco(v: float) -> void:
	Sfx.loop("roda", clampf(0.05 + 0.022 * v, 0.0, 0.5) if v > 0.5 else 0.0, 0.6 + 0.03 * v)
