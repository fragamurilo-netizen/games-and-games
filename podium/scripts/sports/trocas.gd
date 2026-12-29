class_name Trocas
extends RefCounted
## Elenco durante a partida: fôlego de cada atleta, mudança de formação e de posição e substituições. Quem sai deixa o campo
## andando até o banco e quem entra vem correndo da lateral, sempre com a bola parada.

const LIMITE := 5                  # futebol; nos outros esportes a troca é livre, como na regra
var s: TeamSport
var elenco := [[], []]             # quem está em campo, na ordem das vagas, e depois o banco
var fila: Array = []               # trocas pedidas: {s, i, p, job}
var feitas := [0, 0]
var saindo: Array = []             # [Mover, destino, tempo]
var _proxima := 0.58               # fração do jogo em que o banco rival olha o cansaço
var _confere := 0.0


func _init(jogo: TeamSport) -> void:
	s = jogo


func limitado() -> bool:
	return s.kind == "futebol" and s.pitch == "campo"


func livres(lado: int) -> int:
	var n: int = feitas[lado]
	for q: Dictionary in fila:
		n += int(q["s"] == lado)
	return maxi(0, LIMITE - n) if limitado() else 99


## Todos do lado: titulares na ordem em que estão em campo, reservas e quem já saiu no fim.
func lista(lado: int) -> Array:
	if elenco[lado].is_empty() and Escalacao.chave(s.ev) != "":
		var p: Dictionary = s.P() if lado == 0 else s.foe_p()
		var todos := Escalacao.elenco(s.ev, p)
		var n: int = Escalacao.medidas(s.ev)[0]
		var o: Array = p.get("escala", {}).get("o", [])
		if o.size() != todos.size():
			o = range(todos.size())
		elenco[lado] = o.slice(n).map(func(i: Variant) -> Dictionary: return todos[int(i)])
	var campo: Array = []
	campo.resize(s.M[lado].size())
	for m: Mover in s.M[lado]:
		campo[int(m.data["i"])] = m.a.info
	for q: Dictionary in fila:
		if q["s"] == lado:
			campo[q["i"]] = q["p"]
	return campo + elenco[lado].filter(func(p: Dictionary) -> bool: return not campo.any(func(x: Dictionary) -> bool: return is_same(x, p)))


func _de(p: Dictionary) -> Mover:
	for m: Mover in s.all:
		if is_same(m.a.info, p):
			return m
	return null


func folego(p: Dictionary) -> float:
	var m := _de(p)
	return float(m.data.get("gas", 1.0)) if m != null else float(p.get("gas", 1.0))


## Cansa conforme a corrida, na escala da partida: quem corre o jogo todo chega ao fim com um terço do fôlego.
func cansa(m: Mover, dt: float) -> void:
	if not m.data.has("ritmo"):
		m.data["ritmo"] = m.pace
	var top := float(s.C["sprint"])
	var v := clampf(m.v.length() / top, 0.0, 1.0)
	var res := Atributos.v(m.a.info, "resistencia") if m.a.info.has("atr") else 0.6
	var g := float(m.data.get("gas", 1.0))
	g -= dt / maxf(s.T_reg, 1.0) * (0.10 + 1.9 * v * v) * (1.35 - 0.7 * res) if s.st == "jogo" else -0.05 * dt / maxf(s.T_reg, 1.0)
	m.data["gas"] = clampf(g, 0.05, 1.0)
	m.pace = float(m.data["ritmo"]) * lerpf(0.90, 1.0, smoothstep(0.05, 0.62, float(m.data["gas"])))


## Pedido da tela de escalação: a e b são posições em lista(0), a < b. Devolve o motivo quando não dá.
## A tela e o pedido de troca consultam as mesmas restrições. Os
## índices da escalação são os da vaga, mesmo depois de inverter lados.
func status(side: int, slot: int) -> String:
	for m: Mover in s.M[side]:
		if int(m.data.i) == slot and m.data.has("fora"):
			return "Expulsão"
	for q: Dictionary in fila:
		if int(q.s) == side and int(q.i) == slot:
			return "Na próxima parada"
	return ""


func reason(a: int, b: int, roster: Array) -> String:
	var n: int = s.M[0].size()
	if a < 0 or b >= roster.size() or b <= a:
		return "Selecione dois atletas diferentes"
	if a >= n:
		return "Os dois estão no banco"
	for slot: int in [a, b]:
		if slot < n:
			var state := status(0, slot)
			if state == "Expulsão":
				return "A vaga de quem foi expulso fica vazia"
			if state != "":
				return "Já há uma troca pendente nesta vaga"
	if b < n:
		if s.has_gk and a == 0:
			return "O goleiro só troca com o goleiro reserva"
		return ""
	var entra: Dictionary = roster[b]
	if entra.get("saiu", false) and limitado():
		return "%s já saiu desta partida" % entra["sobrenome"]
	if s.has_gk and (a == 0) != (str(entra.get("funcao", "")) == "goleiro"):
		return "O goleiro só troca com o goleiro reserva" if a == 0 else "O goleiro reserva só entra no gol"
	if livres(0) <= 0:
		return "As %d substituições já foram usadas" % LIMITE
	if _de(entra) != null:
		return "Essa troca já está pedida"
	return ""


func pede(a: int, b: int) -> String:
	var roster := lista(0)
	var error := reason(a, b, roster)
	if error != "":
		return error
	if b < s.M[0].size():
		_posicao(a, b)
	else:
		_poe_na_fila(0, a, roster[b])
	return ""


func _poe_na_fila(lado: int, i: int, p: Dictionary) -> void:
	fila = fila.filter(func(q: Dictionary) -> bool: return q["s"] != lado or q["i"] != i)
	var kit := _kit(lado, i)
	(p["spec"] as Dictionary)["modalidade"] = s.pitch
	(p["spec"] as Dictionary)["goleiro"] = i == 0 and s.has_gk
	if lado == 1:
		# Mesma restrição de contraste dos titulares em Duel._visita.
		p.spec["evita"] = Kits.cores(s.P())[0].to_html(false)
	fila.append({"s": lado, "i": i, "p": p, "kit": kit, "job": Cast.start([Cast.spec_of(p, Kits.make(kit[0], p, kit[1])[0])])})


func _kit(lado: int, i: int) -> Array:
	var gk: bool = i == 0 and s.has_gk and s.kind != "polo" and s.pitch != "areia"
	return ["goleiro" if gk else str(s.C["kit"]), lado == 1 and s.swap_kit(s.foe_p())]


func _posicao(a: int, b: int) -> void:
	var x: Mover
	var y: Mover
	for m: Mover in s.M[0]:
		if int(m.data["i"]) == a:
			x = m
		elif int(m.data["i"]) == b:
			y = m
	if x == null or y == null:
		return
	for k: String in ["i", "base"]:
		var t: Variant = x.data[k]
		x.data[k] = y.data[k]
		y.data[k] = t
	_refresh_shape(0)


func forma(lado: int, f: String) -> void:
	var pos := Escalacao.desenho(s.ev, f)
	for m: Mover in s.M[lado]:
		if int(m.data["i"]) < pos.size():
			m.data["base"] = pos[int(m.data["i"])]
	var p: Dictionary = s.P() if lado == 0 else s.foe_p()
	if not p.has("escala"):
		p["escala"] = {"o": []}
	p["escala"]["f"] = f
	_refresh_shape(lado)


func _refresh_shape(side: int) -> void:
	if limitado() and not s.tat.plans.is_empty():
		s.tat.plans[side].lines.reset()
		s.pairs_t = 0.0


## Bola parada: hora de a mesa autorizar a troca.
func _parou() -> bool:
	return s.st in ["parada", "intervalo", "gol"] and s.pend.is_empty()


func passo(dt: float) -> void:
	for q: Array in saindo.duplicate():
		var m: Mover = q[0]
		q[2] = float(q[2]) + dt
		m.go(q[1], 2.6)
		m.face = q[1]
		m.step(dt, true)
		if m.at_goal(0.5) or float(q[2]) > 22.0:
			saindo.erase(q)
			s.ath.erase(m.a)
			m.a.queue_free()
	if not s.draw_anim:
		return
	_confere -= dt
	if _confere <= 0.0:
		_confere = 1.0
		_banco_rival()
	if fila.is_empty() or not _parou():
		return
	for q: Dictionary in fila.duplicate():
		if Cast.ready(q["job"]):
			fila.erase(q)
			_faz(q)


func _faz(q: Dictionary) -> void:
	var lado: int = q["s"]
	var m: Mover
	for x: Mover in s.M[lado]:
		if int(x.data["i"]) == int(q["i"]):
			m = x
	if m != null and m.data.has("fora"):
		Cast.wait(q["job"])
		if lado == 0:
			s.hud.pop("Troca cancelada após expulsão", Hud.CORAL)
		return
	if m == null or s.kick.get("m") == m or m.busy():
		fila.append(q)               # cobra a falta primeiro, sai depois
		return
	Cast.wait(q["job"])
	var velho := m.a
	var novo := Cast.make(q["p"], q["kit"][0], q["kit"][1])
	s.add_child(novo)
	var time: Array[Athlete] = s.home if lado == 0 else s.away
	time[time.find(velho)] = novo
	s.ath[s.ath.find(velho)] = novo
	s.ath.append(velho)
	# quem sai vira figurante e anda até o banco
	var fora := Vector3(-s.HW - 2.6, 0, (-1.0 if lado == 0 else 1.0) * minf(9.0, s.HL * 0.4))
	var sai := Mover.new(velho, m.p, m.yaw)
	sai.v = m.v
	saindo.append([sai, fora, 0.0])
	velho.info["gas"] = m.data.get("gas", 1.0)
	velho.info["saiu"] = true
	velho.emote("aplauso", 1.0)
	m.release()
	m.troca_corpo(novo, Vector3(-s.HW - 0.5, 0, fora.z * 0.4))
	# A advertência é do jogador, não do lugar dele em campo.
	m.data.erase("amarelo")
	m.data.erase("infractions")
	m.data["gas"] = float(q["p"].get("gas", 1.0))
	if limitado():
		for key: String in ["bote", "bote_t", "rompe", "rompe_x", "des", "desvio", "infiltra", "solta"]:
			m.data.erase(key)
		m.data.run = 0.0
		_refresh_shape(lado)
	m.a.grip = velho.grip
	if bool(m.data["gk"]) and s.C["modo"] == "pe":
		Gear.keeper_gloves(novo)
	Protecao.veste(novo, s.kind, bool(m.data["gk"]), str(s.P().get("sexo", "m")) == "f")
	for l: Array in elenco:
		for i in l.size():
			if is_same(l[i], q["p"]):
				l[i] = velho.info
	feitas[lado] += 1
	s.hud.pop("SAI %s   ·   ENTRA %s" % [str(velho.info["sobrenome"]).to_upper(), str(q["p"]["sobrenome"]).to_upper()], Hud.TEAL if lado == 0 else Hud.GOLD, Vector2(s.hud.W * 0.5, s.hud.H * 0.24), 0.9)
	Sfx.play("ui_ok", 0.6)


## O técnico rival também mexe: do segundo tempo em diante, troca o mais cansado por alguém da mesma função.
func _banco_rival() -> void:
	if s.st == "pen" or not s.live or s.tm / maxf(s.T_reg, 1.0) < _proxima or livres(1) <= 0 or not limitado():
		return
	_proxima += 0.13
	var l := lista(1)
	var n: int = s.M[1].size()
	var pior: Mover
	for m: Mover in s.M[1]:
		if not m.data["gk"] and status(1, int(m.data.i)).is_empty() and (pior == null or float(m.data.get("gas", 1.0)) < float(pior.data.get("gas", 1.0))):
			pior = m
	if pior == null:
		return
	for i in range(n, l.size()):
		var r: Dictionary = l[i]
		if not r.get("saiu", false) and str(r.get("funcao", "")) == str(pior.a.info.get("funcao", "atacante")):
			_poe_na_fila(1, int(pior.data["i"]), r)
			return
