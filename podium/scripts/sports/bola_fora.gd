class_name BolaFora
extends Node3D
## A bola que saiu continua o caminho dela: passa por cima do gol, bate na placa, estufa a rede por fora, morre na
## arquibancada. A partida já segue com outra bola, como nos torneios de verdade. É só imagem: não muda a súmula.

const VIDA := 9.0
var p := Vector3.ZERO
var v := Vector3.ZERO
var giro := Vector3.ZERO
var tipo := "futebol"
var piso: Dictionary = {}
var t := 0.0
var r := 0.11
var y0 := 0.0
var campo := Vector2.ZERO          # meia largura e meio comprimento
var placa := Vector2.ZERO          # onde ficam as placas (0 = sem placas)
var gol := {}                      # gw, gh, gd, pf da rede; vazio sem gol
var agua := false
var _mesh: Node3D


static func solta(s: TeamSport, pos: Vector3, vel: Vector3, spin: Vector3) -> BolaFora:
	var b := BolaFora.new()
	b.p = pos
	b.v = vel
	b.tipo = str(s.C["bola"]) if Bola.K.has(str(s.C["bola"])) else "futebol"
	b.r = float(s.C["R"])
	b.giro = spin if s.kind == "futebol" else spin.normalized() * minf(spin.length() * 60.0, 70.0) if spin.length() > 0.01 else Vector3.UP.cross(vel) * (0.4 / b.r)
	b.agua = s.kind == "polo"
	b.y0 = s.Y_POOL - 0.06 if b.agua else 0.0
	b.campo = Vector2(s.HW, s.HL)
	b.piso = Piso.de("areia" if s.pitch == "areia" else ("grama" if s.kind in ["futebol", "lacrosse"] and s.pitch == "campo" else ("sintetico" if s.kind == "hoquei" else "madeira")), s.rain)
	if s.kind == "futebol" and s.pitch == "campo":
		b.placa = Vector2(s.HW + CampoFutebol.BORDA, s.HL + CampoFutebol.FUNDO)
	if s.has_gk and s.kind != "lacrosse":
		b.gol = {"gw": float(s.C["gw"]), "gh": float(s.C["gh"]), "gd": float(s.C["gd"]), "pf": s._rede_perfil()}
	b._mesh = s.ball.duplicate()
	b.add_child(b._mesh)
	b._mesh.transform = Transform3D(s.ball.basis, pos)
	s.add_child(b)
	return b


func step(dt: float) -> void:
	t += dt
	if t > VIDA:
		queue_free()
		return
	var n := clampi(ceili(dt * 120.0), 1, 8)
	var h := dt / n
	var from := p
	for k in n:
		_sub(h)
	if v.length_squared() > 0.01:
		_mesh.position = p
		if giro.length_squared() > 0.01:
			_mesh.basis = (Basis(giro.normalized(), giro.length() * dt) * _mesh.basis).orthonormalized()
	if t < 6.0:
		NetCloth.ball(p, (p - from) / maxf(dt, 0.0001), r, dt)


func _sub(h: float) -> void:
	var chao := y0 + _degrau(p)
	if p.y <= chao + r + 0.004 and absf(v.y) < 0.35:
		p.y = chao + r
		v.y = 0.0
		v = Bola.rola(v, piso, h) if not agua else v * exp(-1.6 * h)
		giro = Vector3.UP.cross(v) / r
		p += v * h
		return
	var antes := p
	var q := Bola.passo(tipo, p, v, giro, Vector3.ZERO, h)
	p = q[0]
	v = q[1]
	giro = q[2]
	if p.y < chao + r:
		var forte := -v.y
		p.y = chao + r
		if agua:
			v = Vector3(v.x * 0.5, forte * 0.18, v.z * 0.5)
		else:
			var b := Bola.quica(tipo, v, giro, Vector3.UP, piso)
			v = b[0]
			giro = b[1]
			if _degrau(p) > 0.0:
				# caiu entre as cadeiras: alguém agarra
				v *= 0.25
		if forte > 1.6:
			Sfx.em("quique", p, clampf(forte * 0.05, 0.12, 0.6), 1.05)
	if placa != Vector2.ZERO:
		if p.y < 0.92 + r:
			if absf(antes.x) <= placa.x - r and absf(p.x) > placa.x - r:
				_bate(Vector3(-signf(p.x), 0, 0), 0.46)
				p.x = signf(p.x) * (placa.x - r)
			if absf(antes.z) <= placa.y - r and absf(p.z) > placa.y - r:
				_bate(Vector3(0, 0, -signf(p.z)), 0.46)
				p.z = signf(p.z) * (placa.y - r)
	if not gol.is_empty() and absf(p.z) > campo.y - 0.2 and absf(p.z) < campo.y + float(gol["gd"]) + 1.2:
		_rede(h)


func _bate(n: Vector3, e: float) -> void:
	var vn := v.dot(n)
	if vn >= 0.0:
		return
	if vn < -2.0:
		Sfx.em("quique", p, clampf(-vn * 0.05, 0.15, 0.8), 0.72)
	v -= n * (vn * (1.0 + e))
	v *= 0.86


## A bola que chega por fora encosta no lado, no teto ou no fundo do gol. A rede cede um palmo e devolve quase nada.
func _rede(h: float) -> void:
	var z := signf(p.z)
	var gw := float(gol["gw"])
	var gh := float(gol["gh"])
	var gd := float(gol["gd"])
	var pf: Vector2 = gol["pf"]
	var dz := absf(p.z) - campo.y
	var planes := [
		[Vector3(signf(p.x), 0, 0), Vector3(signf(p.x) * gw, 0, 0)],
		[Vector3(0, 1, z * (1.0 - pf.y) * gh / (pf.x * gd)).normalized(), Vector3(0, y0 + gh, z * campo.y)],
		[Vector3(0, (1.0 - pf.x) * gd / (pf.y * gh - 0.03), z).normalized(), Vector3(0, y0 + 0.03, z * (campo.y + gd))],
	]
	if dz < 0.0:
		return
	var best := -INF
	var n := Vector3.ZERO
	for q: Array in planes:
		var d := (p - (q[1] as Vector3)).dot(q[0]) - r
		if d > best:
			best = d
			n = q[0]
	if best >= 0.0 or best < -0.7:
		return
	var vn := v.dot(n)
	var a := -best * 380.0
	if vn < 0.0:
		a -= 18.0 * vn
	else:
		a = a * 0.2 - 8.0 * vn
	v += n * (maxf(a, -absf(vn) / h) * h)
	v *= exp(-3.0 * h)


## Altura da arquibancada depois das placas, em degraus.
func _degrau(q: Vector3) -> float:
	if placa == Vector2.ZERO:
		return 0.0
	var fora := maxf(absf(q.x) - placa.x - 3.0, absf(q.z) - placa.y - 6.0)
	return maxf(0.0, floorf(fora / 0.8)) * 0.42 + (1.2 if fora > 0.0 else 0.0)
