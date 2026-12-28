class_name Vantagem
extends RefCounted
## Lei da vantagem do futebol: a falta não para o jogo quando a bola sobra para um companheiro de quem sofreu e o ataque
## segue. Se o adversário recupera a bola logo depois, o juiz volta à falta. O cartão, se houver, sai na primeira parada.

const PRAZO := 2.6                 # segundos para a vantagem se confirmar
const SOBRA := 7.0                 # metros até o companheiro que fica com a bola


## Falta de m em o. Devolve true quando o jogo segue.
static func segue(s: TeamSport, m: Mover, o: Mover, hard: bool, severity := 0.4) -> bool:
	if s.kind != "futebol" or s.pitch != "campo" or not s.vantagem.is_empty() or s.st != "jogo" or s.fixo > 0.0 or not Save.opt("vantagem"):
		return false
	var lado := int(o.data["s"])
	if o.p.distance_to(s.goal_of(lado)) > s.HL * 1.30:
		return false                    # no próprio campo de defesa a falta marcada vale mais
	var amigo: Mover = null
	var da := SOBRA
	for x: Mover in s.M[lado]:
		var d := x.dist(s.bp - x.v * 0.25)
		if x != o and not x.data["gk"] and not x.data.has("fora") and d < da:
			da = d
			amigo = x
	if amigo == null or da < 1.2:
		return false
	for x: Mover in s.M[1 - lado]:
		if x != m and not x.data.has("fora") and x.dist(amigo.p) < 2.6:
			return false
	if Impedimento.margem(s, amigo) > 0.0:
		return false
	# a bola escapa do pé de quem caiu e corre para o companheiro
	var r := amigo.p + amigo.v * 0.45 - s.bp
	r.y = 0.0
	s.own = null
	s.last = o
	s.lock = 0.16
	s.path_t = 0.0
	s.shot = {}
	s.pend = {}
	s.bv = r.normalized() * clampf(3.4 + r.length() * 1.15, 4.0, 10.5) + Vector3.UP * 0.3
	s.rcv = amigo
	s.vantagem = {"t": s.t + PRAZO, "s": lado, "pos": o.p, "m": m, "o": o, "hard": hard, "severity": severity}
	s.hud.pop("VANTAGEM", Hud.GOLD if lado == 0 else Hud.CORAL, Vector2(-1, -1), 0.9)
	s.hype = maxf(s.hype, 0.6)
	if not s.referee.is_empty():
		PropsLutas.ref_sign(s.referee, "lado_d" if lado == 0 else "lado_e", 1.2)
	s._stat("vantagens", lado)
	return true


## A cada quadro com a bola viva. O juiz desiste da vantagem se o outro time ficou com a bola dentro do prazo.
static func passo(s: TeamSport) -> void:
	var v: Dictionary = s.vantagem
	if v.is_empty():
		return
	if s.own != null and int(s.own.data["s"]) != int(v["s"]) or (v["m"] as Mover).data.has("fora"):
		s.vantagem = {}
		Sfx.play("apito")
		s.hud.pop("FALTA", Hud.GOLD if int(v["s"]) == 0 else Hud.CORAL)
		s._cartao(v["m"], bool(v["hard"]), float(v.get("severity", 0.4)))
		s.corte.falta = [v["m"], v["o"]]
		s._restart(int(v["s"]), v["pos"], "falta")
	elif s.t > float(v["t"]):
		s.vantagem = {}
		s.cartao.append(v)


## Bola parada durante a vantagem: se a cobrança seria do outro time, vale a falta. Devolve [lado, lugar, tipo].
static func parou(s: TeamSport, lado: int, pos: Vector3, tipo: String) -> Array:
	var v: Dictionary = s.vantagem
	s.vantagem = {}
	if not v.is_empty():
		s.cartao.append(v)
		if lado != int(v["s"]) and tipo in ["lateral", "tiro", "escanteio"] and s.shot.is_empty():
			lado = int(v["s"])
			pos = v["pos"]
			tipo = "falta"
			s.corte.falta = [v["m"], v["o"]]
			s.hud.pop("FALTA", Hud.GOLD if lado == 0 else Hud.CORAL)
	for c: Dictionary in s.cartao:
		s._cartao(c["m"], bool(c["hard"]), float(c.get("severity", 0.4)))
	s.cartao.clear()
	return [lado, pos, tipo]
