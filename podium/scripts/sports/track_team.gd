extends "res://scripts/sports/velodromo.gd"
## Perseguição por equipes e velocidade por equipes, nas regras da UCI (parte 3, 2026).
## Perseguição (3.2.077 a 3.2.100): quatro ciclistas, tempo no terceiro, vence quem alcança o rival; classificação contra o relógio,
## primeiro turno 1º x 4º e 2º x 3º, os vencedores vão à final e os dois melhores tempos dos outros ao bronze.
## Velocidade (3.2.144 a 3.2.155): três voltas, cada um puxa uma e abre nos 15 m depois da linha; fora disso a equipe é rebaixada.
const Equipe = preload("res://scripts/sports/equipe_pista.gd")
const METROS_PERS := 2000.0        # a prova real tem 4 km: aqui o esforço de cada volta conta quase por duas
const ESCALA := 1.9
const TIRO := 4.2

var vel := false
var nk := 4
var times: Array = []              # gente de cada país, na ordem da corrida
var dotes: Array = []
var eq: Array = [null, null]       # equipes em cena: a minha e a rival
var rider: Array = [[], []]        # ciclistas desenhados de cada uma
var fase := ""                     # "q" classificação, "1" primeiro turno, "f" final, "b" bronze
var rodada := 0
var rival := -1
var job := -2                      # corpos do próximo rival em preparo
var montado := -1                  # rival que já tem corpo em cena
var rel := 0.0
var tq: Array = []
var t1: Array = []
var tf := {}
var ordem: Array = []
var finais := {}                   # "f" e "b": [i, j]
var fila_sim: Array = []           # corridas que faltam calcular fora da tela
var alcance := -1                  # quem foi alcançado (0 eu, 1 rival)
var reage := [0.0, 0.0]
var cedo := false
var pedido_abre := false
var recuo := 2.6
var ult_dif := 0.0
var tem_dif := false
var volta_txt := -1
var nota_troca := ""
var _lin := 0.0
var _u_desce := -1.0


func _casting() -> Array:
	vel = str(ev["p"].get("tipo", "")) == "vel_equipe"
	nk = 3 if vel else 4
	times.clear()
	dotes.clear()
	for i in people.size():
		var g: Array = [people[i]] + Roster.mates(people[i], nk - 1, "veloz" if vel else "fundo")
		var ks := ["aceleracao", "sprint", "resist_vel"]
		if vel:
			# larga quem arranca mais; fecha quem aguenta mais
			var melhor := []
			var resta := g.duplicate()
			for papel: Array in [["aceleracao", "sprint"], ["resist_vel", "sprint"]]:
				var q := 0
				for k in resta.size():
					if _val(i, resta[k], papel[0]) * 1.4 + _val(i, resta[k], papel[1]) > _val(i, resta[q], papel[0]) * 1.4 + _val(i, resta[q], papel[1]):
						q = k
				melhor.append(resta[q])
				resta.remove_at(q)
			g = [melhor[0], resta[0], melhor[1]]
		else:
			ks = ["potencia", "resistencia"]
			g.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _val(i, a, "potencia") > _val(i, b, "potencia"))
		times.append(g)
		var d: Array = []
		for p: Dictionary in g:
			if vel:
				d.append({"puxa": _val(i, p, "sprint"), "resiste": _val(i, p, "resist_vel"), "larga": _val(i, p, "aceleracao"),
					"roda": _val(i, p, "vacuo"), "ritmo": _val(i, p, "posicao"), "frio": _val(i, p, "frieza")})
			else:
				d.append({"puxa": _val(i, p, "potencia"), "resiste": _val(i, p, "resistencia"), "larga": _val(i, p, "sprint"),
					"roda": _val(i, p, "vacuo"), "ritmo": _val(i, p, "ritmo"), "frio": _val(i, p, "frieza")})
		dotes.append(d)
	var out: Array = []
	for p: Dictionary in times[me]:
		out.append([p, "ciclismo"])
	return out


func _val(i: int, p: Dictionary, k: String) -> float:
	return clampf(Atributos.v(p, k) + (0.0 if i == me else [-0.30, -0.06, 0.08][dif]), 0.05, 1.1)


func athlete_of(i: int) -> Athlete:
	if i == me and not ath.is_empty():
		return ath[0]
	if i == rival and montado == rival and not (rider[1] as Array).is_empty():
		return rider[1][0]["a"]
	return null


func _nova(i: int, linha: float) -> RefCounted:
	var e := Equipe.new()
	e.monta(times[i], dotes[i], fem, vel, linha, VOLTA * 3.0 if vel else METROS_PERS, 1.0 if vel else ESCALA, rng.randi(),
		0.05 * rodada, 1.0 + 0.03 * athlete_plan(i), 1.12 if i == me else -1.0)
	return e


func _setup() -> void:
	_palco(true)
	tq.resize(people.size())
	t1.resize(people.size())
	tq.fill(999.0)
	t1.fill(999.0)
	rider[0] = _poe(ath, me)
	eq[0] = _nova(me, 0.0)
	_liga(0)
	for r: Dictionary in rider[0]:
		_veste(r, 0.0)
	Miolo.conta(miolo, 3 if vel else 8)
	if vel:
		fase = "q"
	else:
		# a classificação corre de manhã, uma equipe por vez, e define os pares
		for i in people.size():
			_corre_fora(i, tq)
		_ordena()
		var pos: int = ordem.find(me)
		rival = ordem[[3, 2, 1, 0, 7, 6, 5, 4][pos]] if ordem.size() >= 8 else ordem[ordem.size() - 1 - pos]
		fase = "1"
		_pede_corpo(rival)


## Bicicletas, capacetes e atletas de uma equipe.
func _poe(corpos: Array, i: int) -> Array:
	var out: Array = []
	var cor := Person.col(people[i]["pais"], 0)
	for k in corpos.size():
		var r := ciclista(corpos[k], cor, cor if k % 2 else Color.WHITE, not vel)
		r["i"] = i
		r["k"] = k
		r["clip"] = 0.0
		out.append(r)
	return out


func _liga(lado: int) -> void:
	for k in (rider[lado] as Array).size():
		var r: Dictionary = rider[lado][k]
		r["c"] = eq[lado].c[k]
		r["fim_t"] = -1.0
		r["nota"] = 0.0
		r["stand"] = 0.0
		r["clip"] = 0.0


func _pede_corpo(i: int) -> void:
	var sp: Array = []
	for p: Dictionary in times[i]:
		sp.append(Cast.spec_of(p, Kits.make("ciclismo", p)[0]))
	job = Cast.start(sp)


## Troca os corpos do rival quando os novos estão prontos.
func _troca_corpo() -> void:
	Cast.wait(job)
	job = -2
	for r: Dictionary in rider[1]:
		gr.erase(r)
		(r["n"] as Node3D).queue_free()
	var corpos: Array = []
	for p: Dictionary in times[rival]:
		var a := Cast.make(p, "ciclismo")
		add_child(a)
		corpos.append(a)
	rider[1] = _poe(corpos, rival)
	montado = rival


func _corre_fora(i: int, onde: Array) -> void:
	var e: RefCounted = _nova(i, 0.0)
	onde[i] = snappedf(e.corre(_reacao(i)), 0.001) + (100.0 if e.infracao else 0.0)


func _reacao(i: int) -> float:
	return clampf(0.24 - 0.13 * float(dotes[i][0]["larga"]) + absf(rng.randfn(0.0, 0.035)), 0.06, 0.5)


func _ordena() -> void:
	if OS.has_environment("DBGV"):
		for i in people.size():
			print("  %s%s forca %.2f tq %.2f dote %s" % [people[i]["pais"], "*" if i == me else "", float(people[i]["forca"]), tq[i], dotes[i].map(func(d: Dictionary) -> String: return "/".join(d.values().map(func(x: float) -> String: return "%.2f" % x)))])
	ordem = range(people.size())
	ordem.sort_custom(func(a: int, b: int) -> bool: return tq[a] < tq[b])


func _play() -> void:
	if vel:
		for i in people.size():
			if i != me:
				fila_sim.append([i, tq])
	_apronta()


# ------------------------------------------------------------------ rodadas

func _apronta() -> void:
	state = "apronta"
	rel = 0.0
	alcance = -1
	cedo = false
	pedido_abre = false
	tem_dif = false
	volta_txt = -1
	nota_troca = ""
	recuo = 2.6
	if rival >= 0 and montado != rival:
		_troca_corpo()
	eq[0] = _nova(me, 0.0)
	_liga(0)
	if rival >= 0:
		eq[1] = _nova(rival, VOLTA * 0.5)
		_liga(1)
		reage[1] = _reacao(rival)
	else:
		eq[1] = null
	reage[0] = -1.0
	for r: Dictionary in gr:
		_veste(r, 0.0)
	for k in (miolo["blocos"] as Array).size() if miolo.has("blocos") else 0:
		var b: Node3D = miolo["blocos"][k]
		b.transform = Venues.velo_xf(VOLTA * 0.5 * k - 0.92, 0.45)
		b.visible = k == 0 or rival >= 0
	decisivo = {"q": 0.3, "1": 0.55, "f": 1.0, "b": 0.85}[fase]
	var nome: String = {"q": "CLASSIFICAÇÃO", "1": "PRIMEIRO TURNO", "f": "FINAL", "b": "DISPUTA DO BRONZE"}[fase]
	hud.say(nome, "Sua equipe contra o relógio" if rival < 0 else "%s x %s" % [_nome(me), _nome(rival)], Hud.GOLD, 2.4)
	Miolo.conta(miolo, 3 if vel else 8)
	_cams()
	cam.cut(cam.pos, cam.at, cam.zoom)
	report.begin(self)


func _nome(i: int) -> String:
	return str(people[i].get("time", people[i]["pais"]))


func _tick(dt: float) -> void:
	rel += dt
	if not fila_sim.is_empty() and state != "prova":
		var q: Array = fila_sim.pop_front()
		_corre_fora(q[0], q[1])
	match state:
		"apronta": _contagem()
		"prova", "chegada": _corrida(dt)
		"quadro":
			for lado in 2:
				_rola(lado, dt)
			if rel > 5.0 and fila_sim.is_empty() and (job == -2 or Cast.ready(job)):
				_apronta()
				return
	for r: Dictionary in gr:
		_veste(r, dt)
	_cams()
	_ronco((eq[0].c[eq[0].ponta()] as Ciclo).v)


## Cinco segundos no relógio e o bloco abre. Quem aperta antes do bip empurra o bloco fechado.
func _contagem() -> void:
	var antes := rel - 1.0 / 60.0
	for k in 3:
		var h := TIRO - 3.0 + k
		if antes < h and rel >= h:
			Sfx.play("bipe")
			hud.pop(str(3 - k), Hud.WHITE)
	if rel < TIRO and rel > TIRO - 1.0 and Ctl.hit("a") and not cedo:
		cedo = true
		hud.pop("CEDO: O BLOCO SEGURA", Hud.CORAL)
	if rel >= TIRO:
		Sfx.play("tiro")
		state = "prova"
		rel = 0.0
		reage[0] = 0.32 if cedo else -1.0


func _corrida(dt: float) -> void:
	var e: RefCounted = eq[0]
	if e.solta <= 0.0:
		if reage[0] < 0.0 and (Ctl.hit("a") or rel > 0.9):
			reage[0] = maxf(rel, 0.03)
			note("reação %.3f" % reage[0])
			hud.pop("REAÇÃO %s" % Sport.num(reage[0], 3), Hud.TEAL if reage[0] < 0.22 else Hud.WHITE)
			gesto_em(me, "largada", 0.9)
		if reage[0] >= 0.0 and rel >= reage[0]:
			e.solta = reage[0]
	e.passo(dt, _manda(dt) if state == "prova" else e.pensa(dt))
	_ouve(e, true)
	if rival >= 0:
		var o: RefCounted = eq[1]
		if o.solta <= 0.0 and rel >= reage[1]:
			o.solta = reage[1]
		o.passo(dt, o.pensa(dt))
		_ouve(o, false)
	# o bloco se afasta da linha
	if miolo.has("blocos"):
		for k in (miolo["blocos"] as Array).size():
			var b: Node3D = miolo["blocos"][k]
			b.transform = Venues.velo_xf(VOLTA * 0.5 * k - 0.92, lerpf(0.45, -1.7, smoothstep(1.2, 3.0, rel)))
	for lado in 2:
		_postura(lado, dt)
	_marcos()
	if state == "prova":
		_fim_da_corrida()
	elif rel > 3.6:
		_proxima()


## Quem já cruzou solta as pernas.
func _rola(lado: int, dt: float) -> void:
	if eq[lado] == null or lado == 1 and montado != rival and not is_instance_valid(rider[1][0]["n"] if not (rider[1] as Array).is_empty() else null):
		return
	for b: Ciclo in eq[lado].c:
		b.lado = lerpf(b.lado, clampf((1.6 - b.x) * 0.4, -0.6, 0.6), 0.05)
		b.anda(dt, 0.0, 12.0 if b.v > 6.0 else 0.0)


func _postura(lado: int, dt: float) -> void:
	var e: RefCounted = eq[lado]
	if e == null:
		return
	for k in (rider[lado] as Array).size():
		var r: Dictionary = rider[lado][k]
		var b: Ciclo = r["c"]
		r["sprint"] = b.em_pe if b.v > 0.05 else 0.0
		var quer := 0.0 if vel or b.em_pe > 0.5 or b.v < 11.0 or k == e.fora or k in e.embora else 1.0
		if float(e.chega[k]) >= 0.0:
			quer = 0.0
			if float(r["fim_t"]) < 0.0:
				r["fim_t"] = 0.0
				r["nota"] = -0.3
		r["clip"] = move_toward(float(r["clip"]), quer, dt * 1.1)


# ------------------------------------------------------------------ comandos

func _manda(dt: float) -> Dictionary:
	var e: RefCounted = eq[0]
	var out := {}
	var f: Ciclo = e.c[e.ponta()]
	_lin = lerpf(_lin, Ctl.dir.x * 0.95, 0.25)
	out["lado"] = _lin
	if vel:
		out["tudo"] = Ctl.held("a")
		recuo = clampf(recuo - Ctl.dir.y * dt * 2.2, Equipe.RODA, 5.4)
		out["recuo"] = recuo
		if e.fila.size() > 1:
			var falta: float = (e.ponta() + 1) * VOLTA - e.feito(e.ponta())
			if Ctl.hit("a") and falta < 130.0 and rel > 3.0 and not e.ataque:
				out["ataca"] = true
			if Ctl.hit("b"):
				if falta < 14.0:
					pedido_abre = true
				else:
					hud.pop("AINDA NÃO: PUXE ATÉ A LINHA", Hud.CORAL)
			if pedido_abre and falta <= 0.0:
				out["abre"] = true
				pedido_abre = false
		return out
	out["tudo"] = Ctl.held("a")
	if not e.tudo:
		e.alvo = clampf(e.alvo + Ctl.dir.y * 0.55 * dt, 11.0, 20.5)
		if Ctl.hit("a"):
			if e.fora < 0:
				out["troca"] = true
			elif not e.descendo:
				out["desce"] = true
		# ninguém fica esquecido lá em cima: passando muito, desce sozinho e corre atrás
		if e.fora >= 0 and not e.descendo and (e.c[e.fila[e.fila.size() - 1]] as Ciclo).s - (e.c[e.fora] as Ciclo).s > 5.0 * ease_k():
			out["desce"] = true
		if Ctl.hit("b"):
			out["ultima"] = true
	return out


func _ouve(e: RefCounted, eu: bool) -> void:
	for a: String in e.avisos:
		if not eu:
			if a == "infracao":
				hud.pop("RIVAL ABRE FORA DA ZONA", Hud.TEAL)
			continue
		match a:
			"troca":
				Sfx.play("vento_passa", 0.5)
				nota_troca = ""
			"boa":
				hud.pop("NA RODA", Hud.TEAL)
				note("troca %d" % e.trocas.size())
			"cedo": hud.pop("DESCEU CEDO", Hud.CORAL)
			"tarde": hud.pop("ABRIU BURACO", Hud.CORAL)
			"ultima": hud.pop("ÚLTIMA PUXADA DE %s" % str(times[me][e.ponta()]["sobrenome"]).to_upper(), Hud.GOLD)
			"ataca": Sfx.play("vento_passa", 0.7)
			"encosta":
				if int(rel * 60.0) % 20 == 0:
					hud.pop("ENCOSTOU NA RODA", Hud.CORAL)
			"abre":
				var m := float(e.saidas[e.saidas.size() - 1])
				hud.pop("TROCA A %s m DA LINHA" % Sport.num(m, 1), Hud.TEAL if m < 6.0 else Hud.GOLD)
				note("troca a %.1f m" % m)
			"infracao":
				hud.pop("FORA DOS 15 METROS", Hud.CORAL)
				note("infração na troca")


# ------------------------------------------------------------------ parciais e chegada

func _marcos() -> void:
	var e: RefCounted = eq[0]
	var tot := 3 if vel else 8
	var v: int = clampi(tot - int(maxf(0.0, e.metros()) / VOLTA), 0, tot)
	if v != volta_txt:
		if volta_txt >= 0 and v > 0:
			Miolo.conta(miolo, v)
			if v == 1:
				Sfx.play("sino")
				cheer(0.7)
				note("última volta")
		volta_txt = v
	if rival >= 0 and eq[1] != null:
		var n: int = mini(e.parciais.size(), eq[1].parciais.size())
		if n > 0:
			var d: float = float(e.parciais[n - 1]) - float(eq[1].parciais[n - 1])
			if not tem_dif or absf(d - ult_dif) > 0.0005:
				if tem_dif and signf(d) != signf(ult_dif):
					cheer(0.75)
					hud.pop("VOCÊS PASSAM À FRENTE" if d < 0.0 else "%s PASSA À FRENTE" % _nome(rival).to_upper(), Hud.TEAL if d < 0.0 else Hud.CORAL)
				ult_dif = d
				tem_dif = true
	elif vel and e.parciais.size() > 0:
		var lider := 999.0
		for i in people.size():
			if i != me:
				lider = minf(lider, tq[i])
		ult_dif = lider


func _fim_da_corrida() -> void:
	var e: RefCounted = eq[0]
	if rival >= 0 and not vel and alcance < 0:
		var d: float = e.metros() - eq[1].metros()
		if absf(d) >= VOLTA * 0.5 - 1.0:
			alcance = 1 if d > 0.0 else 0
			hud.say("ALCANÇOU!" if alcance == 1 else "ALCANÇADOS", "A corrida acaba aqui", Hud.GOLD if alcance == 1 else Hud.CORAL, 2.4)
	var acabou: bool = e.acabou() and (rival < 0 or eq[1].acabou())
	if not acabou and alcance < 0:
		if e.acabou() and not tem_fim[0]:
			tem_fim[0] = true
			hud.pop(Sport.fmt_time(e.tempo, 3), Hud.GOLD)
		return
	# a conta do tempo de quem não chegou continua fora da tela
	for x: RefCounted in eq:
		while x != null and x.tempo < 0.0 and x.t < 300.0:
			x.passo(1.0 / 30.0, x.pensa(1.0 / 30.0))
	tem_fim[0] = false
	state = "chegada"
	rel = 0.0
	var meu: float = snappedf(e.tempo, 0.001) + (100.0 if e.infracao else 0.0)
	var onde: Array = tq if fase == "q" else t1
	var ganhei := true
	if rival >= 0:
		var dele: float = snappedf(eq[1].tempo, 0.001) + (100.0 if eq[1].infracao else 0.0)
		ganhei = meu < dele if alcance < 0 else alcance == 1
		if fase in ["f", "b"]:
			tf[fase] = [me, rival] if ganhei else [rival, me]
			tf[fase + "t"] = [meu, dele] if ganhei else [dele, meu]
		else:
			onde[rival] = dele
	if fase in ["q", "1"]:
		onde[me] = meu
	for r: Dictionary in gr:
		r["fim_t"] = 0.0
		r["nota"] = (1.0 if fase == "f" else 0.5) if (int(r["i"]) == me) == ganhei and rival >= 0 else -0.5
	note("%s: %s%s" % [fase, _txt(meu), "" if rival < 0 else (" ganhei" if ganhei else " perdi") + " de " + str(people[rival]["pais"])])
	if alcance < 0:
		var difer: String = "" if rival < 0 else "por %s s" % Sport.num(absf(e.tempo - eq[1].tempo), 3)
		if e.infracao:
			hud.say("REBAIXADOS", "O ciclista da frente abriu fora dos 15 metros", Hud.CORAL, 2.8)
		elif rival < 0:
			hud.say(Sport.fmt_time(meu, 3), "tempo da classificação", Hud.GOLD, 2.4)
		else:
			hud.say("VITÓRIA" if ganhei else "DERROTA", "%s  ·  %s" % [Sport.fmt_time(meu, 3), "rival rebaixado" if eq[1].infracao else difer], Hud.GOLD if ganhei else Hud.CORAL, 2.6)
	cheer(1.0 if ganhei and rival >= 0 else 0.6)


var tem_fim := [false]


func _txt(x: float) -> String:
	return "rebaixada" if x > 95.0 and vel else Sport.fmt_time(x, 3)


func _proxima() -> void:
	while not fila_sim.is_empty():
		var q: Array = fila_sim.pop_front()
		_corre_fora(q[0], q[1])
	rodada += 1
	match fase:
		"q":
			_ordena()
			fase = "1"
			var pos: int = ordem.find(me)
			rival = ordem[ordem.size() - 1 - pos]
			_pede_corpo(rival)
			_quadro_de("q")
		"1":
			for i in people.size():
				if i != me and i != rival:
					_corre_fora(i, t1)
			_define_finais()
			if me in finais["f"] or me in finais["b"]:
				var velha := fase
				fase = "f" if me in finais["f"] else "b"
				var par: Array = finais[fase]
				rival = int(par[0]) if int(par[1]) == me else int(par[1])
				if rival != montado:
					_pede_corpo(rival)
				var outra := "b" if fase == "f" else "f"
				_final_fora(outra)
				_quadro_de(velha)
			else:
				_final_fora("f")
				_final_fora("b")
				_resultado()
		_:
			_resultado()


func _quadro_de(f: String) -> void:
	mostra = f
	state = "quadro"
	rel = 0.0


var mostra := ""


## Vencedores e tempos do primeiro turno decidem quem disputa ouro e bronze.
func _define_finais() -> void:
	var venc: Array = []
	var perd: Array = []
	var n := ordem.size()
	if vel:
		for k in n / 2:
			var a: int = ordem[k]
			var b: int = ordem[n - 1 - k]
			venc.append(a if t1[a] <= t1[b] else b)
			perd.append(b if t1[a] <= t1[b] else a)
		var por_tempo := func(a: int, b: int) -> bool: return t1[a] < t1[b]
		venc.sort_custom(por_tempo)
		perd.sort_custom(por_tempo)
		finais = {"f": [venc[0], venc[1]], "b": [venc[2], venc[3]], "resto": perd}
		return
	for par: Array in [[0, 3], [1, 2]]:
		var a: int = ordem[par[0]]
		var b: int = ordem[par[1]]
		var va: bool = t1[a] <= t1[b]
		if alcance >= 0 and me in [a, b]:
			va = (a == me) == (alcance == 1)
		venc.append(a if va else b)
	for i in people.size():
		if not i in venc:
			perd.append(i)
	perd.sort_custom(func(a: int, b: int) -> bool: return t1[a] < t1[b])
	finais = {"f": venc, "b": perd.slice(0, 2), "resto": perd.slice(2)}


func _final_fora(f: String) -> void:
	var tt: Array = []
	tt.resize(people.size())
	var par: Array = finais[f]
	for i: int in par:
		_corre_fora(i, tt)
	var a: int = par[0]
	var b: int = par[1]
	tf[f] = [a, b] if tt[a] <= tt[b] else [b, a]
	tf[f + "t"] = [minf(tt[a], tt[b]), maxf(tt[a], tt[b])]


func _resultado() -> void:
	state = "fim"
	var rows: Array = []
	for f: String in ["f", "b"]:
		for k in 2:
			rows.append({"p": people[tf[f][k]], "valor": float(rows.size() + 1), "txt": _txt(tf[f + "t"][k])})
	for i: int in finais["resto"]:
		rows.append({"p": people[i], "valor": float(rows.size() + 1), "txt": _txt(t1[i])})
	Sfx.stop_loops()
	finish(rows, 0.8)


# ------------------------------------------------------------------ tela

func _cams() -> void:
	var e: RefCounted = eq[0]
	var f: Ciclo = e.c[e.ponta()]
	var u: Ciclo = e.c[e.fila[e.fila.size() - 1]]
	if state == "apronta" or state == "prova" and rel < 1.4:
		var g := clampf(rel / TIRO, 0.0, 1.0) if state == "apronta" else 1.0
		var plano := Venues.velo_xf(-1.6, 1.2)
		var b := Transform3D(Basis(Vector3.UP, atan2(plano.basis.z.x, plano.basis.z.z)), plano.origin)
		cam.to(b * Vector3(lerpf(4.6, 3.2, g), lerpf(1.9, 1.45, g), lerpf(6.2, 5.2, g)), b * Vector3(-0.8, 0.85, -0.6), 44, 3.0)
		return
	if state in ["chegada", "quadro", "fim"]:
		_de_dentro(f.s - 2.0, f.x, 10.0, 2.0, 40.0)
		return
	var tras := minf(f.s - u.s, 12.0)
	var vira := float(e.fora >= 0)
	_persegue(f.s - tras, 1.3 + 0.6 * vira, 7.2 + 1.0 * vira, 3.5 + 0.4 * vira, tras * 0.5 + 2.5, 45.0, 6.0)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var e: RefCounted = eq[0]
	if state == "quadro":
		_quadro(h)
		return
	var tot := 3 if vel else 8
	var relogio := Sport.fmt_time(maxf(0.0, e.tempo if e.acabou() else e.t), 1 if not e.acabou() else 3)
	var faltam := "%d volta%s" % [maxi(volta_txt, 0), "" if volta_txt == 1 else "s"]
	if rival >= 0:
		var d := ("−" if ult_dif < 0.0 else "+") + Sport.num(absf(ult_dif), 3)
		var o := ("+" if ult_dif < 0.0 else "−") + Sport.num(absf(ult_dif), 3)
		h.score(people[me], people[rival], d if tem_dif else "0,0", o if tem_dif else "0,0", relogio if state != "apronta" else "0:00,0",
			{"1": "Primeiro turno", "f": "Final", "b": "Disputa do bronze"}[fase] + ("  ·  " + faltam if state == "prova" else ""))
		if state in ["prova", "chegada"]:
			var o0: RefCounted = eq[1]
			_desenha_mapa(h, Vector2(h.W - 170, 196), 118.0, [[o0.c[o0.ponta()].s, Person.col(people[rival]["pais"], 0), 8.0], [e.c[e.ponta()].s, Hud.GOLD, 9.0]], VOLTA * 0.5)
	else:
		h.clock(relogio, faltam)
	if state == "apronta":
		h.hint("{a} no sinal e segure para arrancar", h.H - 46, 24)
		return
	if state != "prova":
		return
	_painel(h, e)
	if vel:
		_dicas_vel(h, e)
	else:
		_dicas_pers(h, e, tot)


func _painel(h: Hud, e: RefCounted) -> void:
	var w := 250.0
	var n: int = nk
	var tot := w * n + 210.0
	var x := h.W * 0.5 - tot * 0.5
	var y := h.H - 142.0
	h.slab(Rect2(x - 18, y - 40, tot + 36, 88), Color(Hud.NAVY, 0.84), 20)
	var lista: Array = e.fila.duplicate()
	if e.fora >= 0:
		lista.append(e.fora)
	for q: int in e.embora:
		lista.append(q)
	for j in lista.size():
		var k: int = lista[j]
		var b: Ciclo = e.c[k]
		var px := h.glide("eq%d" % k, x + j * w, 7.0)
		var na_ponta: bool = j == 0
		var saiu: bool = k in e.embora
		h.text(Vector2(px, y - 16), str(times[me][k]["sobrenome"]), 21, Hud.GOLD if na_ponta else (Hud.DIM if saiu else Hud.WHITE), "texto_forte", -1, 0, w - 30)
		h.bar(Rect2(px, y + 8, w - 34, 16), 0.0 if saiu else b.folego(), Hud.TEAL if b.folego() > 0.30 else Hud.CORAL)
		h.text(Vector2(px, y + 38), "na ponta" if na_ponta else ("saiu" if saiu else (("abriu" if vel or k == e.ultima else "voltando") if k == e.fora else "na roda  −%d%%" % roundi(b.abrigo * 100.0))), 16, Hud.DIM.lightened(0.3), "texto", -1)
	var f: Ciclo = e.c[e.ponta()]
	h.text(Vector2(x + w * n + 74, y - 2), "%d" % int(f.v * 3.6), 44, Hud.WHITE, "numero")
	h.text(Vector2(x + w * n + 122, y + 6), "km/h", 18, Hud.DIM.lightened(0.3), "texto_forte", -1)
	if not vel:
		h.text(Vector2(x + w * n + 100, y + 32), "ritmo %s s" % Sport.num(VOLTA / e.alvo, 1), 20, Hud.GOLD, "texto_forte")
	else:
		h.text(Vector2(x + w * n + 100, y + 32), "roda a %s m" % Sport.num(recuo - Ciclo.BICI + 0.02, 1), 19, Hud.GOLD, "texto_forte")


func _dicas_pers(h: Hud, e: RefCounted, _tot: int) -> void:
	if e.tudo:
		h.hint("segure {a} até o ritmo", h.H - 46, 23)
		return
	if e.fora >= 0 and not e.descendo and e.ultima != e.fora:
		var u: Ciclo = e.c[e.fila[e.fila.size() - 1]]
		var d: float = u.s - (e.c[e.fora] as Ciclo).s
		var alvo := clampf(1.0 - (1.55 - d) / 7.0, 0.0, 1.3)
		_anel(h, alvo, d > 0.8 and d < 2.5, "a", "DESCE NA RODA")
	elif e.fora < 0:
		var q := fposmod((e.c[e.ponta()] as Ciclo).s, VOLTA * 0.5)
		if q < 45.0 and e.puxada > 60.0:
			h.text(Vector2(h.W * 0.5, h.H - 208), "CURVA: BOA HORA DE TROCAR", 25, Hud.TEAL, "destaque", 0, 6)
	h.hint("{up}{down} ritmo   ·   {left}{right} linha   ·   {a} troca a ponta" + ("   ·   {b} última puxada" if e.ultima == -1 and e.fila.size() == 4 else ""), h.H - 46, 23)


func _dicas_vel(h: Hud, e: RefCounted) -> void:
	var falta: float = (e.ponta() + 1) * VOLTA - e.feito(e.ponta())
	if e.fila.size() > 1:
		if falta < 46.0:
			_anel(h, 1.0 - falta / 46.0 if falta > 0.0 else 1.0, falta <= 0.0 or pedido_abre, "b", "ABRE DEPOIS DA LINHA" if falta > 0.0 else "ABRE!")
		elif falta < 125.0 and not e.ataque:
			h.text(Vector2(h.W * 0.5, h.H - 208), "{0} m para a linha".format([int(falta)]), 25, Hud.GOLD, "destaque", 0, 6)
		h.hint(("solte {a} para sentar   ·   " if e.ponta() == 0 and rel < 11.0 else "{a} o de trás embala   ·   ") + "{up}{down} distância da roda   ·   {b} abre na linha   ·   {left}{right} linha", h.H - 46, 23)
	else:
		h.hint("{left}{right} segure a linha preta até a chegada", h.H - 46, 23)


## O anel fica ao lado dos ciclistas, para não cobrir a fila.
func _anel(h: Hud, u: float, ok: bool, b: String, txt: String) -> void:
	var c := Vector2(h.W * 0.80, h.H - 410.0)
	h.ring(u, ok, b, "", c)
	h.text(c + Vector2(0, 162), txt, 25, Hud.TEAL if ok else Hud.WHITE, "destaque", 0, 6)


func _quadro(h: Hud) -> void:
	var onde: Array = tq if mostra == "q" else t1
	var l: Array = range(people.size())
	l.sort_custom(func(a: int, b: int) -> bool: return onde[a] < onde[b])
	var rows: Array = []
	for i: int in l:
		rows.append({"p": people[i], "txt": _txt(onde[i])})
	h.board("Classificação" if mostra == "q" else "Primeiro turno", rows, 48.0, 48.0, 8, 440.0)
	h.name_card(people[rival], {"1": "Primeiro turno", "f": "Final", "b": "Disputa do bronze"}[fase], "Próximo adversário")
	h.clock(_txt(onde[me]), "recorde mundial " + str(ev["p"].get("rm_txt", "")))


# ------------------------------------------------------------------ robô

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var e: RefCounted = eq[0]
	if e == null or state != "prova":
		return
	if e.solta <= 0.0:
		Ctl.bot_btn["a"] = rel > 0.10 + 0.10 * (1.0 - float(dotes[me][0]["larga"]))
		return
	# a mesma cabeça do rival, traduzida em botões
	var alvo: float = e.alvo
	var c: Dictionary = e.pensa(1.0 / 60.0)
	var quer: float = e.alvo
	e.alvo = alvo
	Ctl.bot_dir.x = clampf(float(c.get("lado", 0.0)) / 0.95, -1.0, 1.0)
	if vel:
		if e.ponta() == 0 and bool(c.get("tudo", false)):
			Ctl.bot_btn["a"] = true
		elif bool(c.get("ataca", false)) and not e.ataque:
			Ctl.bot_btn["a"] = not Ctl.held("a")
		Ctl.bot_btn["b"] = bool(c.get("abre", false)) and not Ctl.held("b")
		if e.fila.size() > 1:
			Ctl.bot_dir.y = clampf((recuo - float(c.get("recuo", 2.6))) * 2.0, -1.0, 1.0)
		return
	if e.tudo:
		Ctl.bot_btn["a"] = true
		return
	Ctl.bot_dir.y = clampf((quer - alvo) * 120.0, -1.0, 1.0) if absf(quer - alvo) > 0.0005 else 0.0
	Ctl.bot_btn["a"] = (bool(c.get("troca", false)) or bool(c.get("desce", false))) and not Ctl.held("a")
	Ctl.bot_btn["b"] = bool(c.get("ultima", false)) and not Ctl.held("b")
