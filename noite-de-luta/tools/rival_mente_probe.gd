extends SceneTree
## O rival aprende com quem está na frente dele? Oito jogadores com um vício cada um, a mesma luta com e sem a cabeça nova.
## godot --headless --path . --script res://tools/rival_mente_probe.gd -- [--n=8] [--vicio=casulo,recua] [--sem] [--nivel=2] [--chao] [--teto]
## Cada vício tem uma resposta conhecida no MMA. Mede quanto o rival bate e apanha no primeiro minuto e do terceiro em diante.
const DT := 1.0 / 30.0
const Mind := preload("res://scripts/systems/rival_mind.gd")
## O jogador que cada linha mediu por último: golpes dele que entraram por minuto do segundo 170 em diante, e quedas.
var late := 0.0
var dropped := 0.0
var _checks := 0
var _bad := 0
const VICIOS := ["casulo", "recua", "baixo", "jabeia", "derruba", "esquiva", "contra", "canela", "varia"]


func _initialize() -> void:
	var n := 8
	var level := 2
	var which: Array = VICIOS
	var without := false
	var ground := false
	var strict := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.get_slice("=", 1))
		elif a.begins_with("--vicio="):
			which = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--nivel="):
			level = int(a.get_slice("=", 1))
		without = without or a == "--sem"
		ground = ground or a == "--chao"
		strict = strict or a == "--teto"
	if strict:
		_judge()
		quit(1 if _bad > 0 else 0)
		return
	if ground:
		for m: String in ["levantar", "raspar", "repor", "troca"]:
			print("por baixo %-9s com %s | sem %s" % [m, _under(m, n, false), _under(m, n, true)])
		quit(0)
		return
	for bot: String in which:
		print("%-9s %s" % [bot, _measure(bot, n, level, without)])
	quit(0)


## O rival por cima de quem só conhece uma saída: segundos de controle e golpes em noventa segundos de luta.
func _under(habit: String, n: int, without: bool) -> String:
	var held := 0.0
	var land := 0.0
	var ups := 0
	var tries := 0
	for k in n:
		var w := GameWorld.new()
		w.rng.seed = 300 + k
		var me := k % 2
		var e := FightEngine.new()
		e.setup(FighterGenerator.make(w, "M70", 72.0, 27), FighterGenerator.make(w, "M70", 72.0, 27), 3, false, w.rng, {"narrate": true, "adjustments": true})
		e.begin_round()
		e.play_rules = true
		e.set_control(me)
		e.mind(1 - me).off = without
		var wait := 0.0
		var j := 0
		while e.round_live and not e.finished and e.t < 150.0:
			if e.pos != "chao" or e.top == me:
				# Sempre de volta para baixo dele: só interessa o que acontece ali.
				ups += int(e.t > 1.0)
				e.pos = "chao"
				e.top = 1 - me
				e.gpos = "guarda"
				e._pilot.reset_position(e)
			wait -= DT
			var act := ""
			if wait <= 0.0:
				wait = 1.4
				j += 1
				tries += 1
				act = habit if habit != "troca" else ["levantar", "raspar", "repor", "enquadrar", "prender"][hash(j) % 5]
			e.direct_step(DT, Vector2.ZERO, act)
			held += DT
		land += e.s[1 - me].total.sig_land + e.s[1 - me].total.get("soft", 0)
	return "%.1f golpes/min, saiu %.1f vezes/min" % [land / held * 60.0, ups / held * 60.0]


## O que uma pessoa com esse vício aperta. Só enxerga o que a tela mostra: o gesto armado, a distância e o relógio.
func _play(bot: String, e: FightEngine, m: Dictionary) -> Array:
	m.wait = float(m.get("wait", 0.6)) - DT
	var p := e._pilot
	var ready := float(m.wait) <= 0.0
	if e.pos != "solto":
		if ready:
			m.wait = 1.3
			if e.pos == "chao":
				return [Vector2.ZERO, "bater" if e.top == p.side else "levantar"]
			return [Vector2.ZERO, "soltar"]
		return [Vector2.ZERO, "guarda" if e.pos == "chao" and e.top != p.side else ""]
	var armed: bool = e.STRIKES.has(p._preparing)
	# Uma pessoa leva perto de um quinto de segundo para reagir ao gesto.
	m.saw = float(m.get("saw", 0.0)) + DT if armed else 0.0
	var reacts: bool = float(m.saw) > 0.20
	var near := Vector2(0.8 if e.direct_range < 0.45 else 0.0, 0.0)
	var n := int(m.get("n", 0))
	match bot:
		"casulo":
			if armed or p._shared > 0.0:
				return [Vector2.ZERO, "guarda"]
			if ready and e.dist > 0:
				return _throw(m, ["jab", "direto"][n % 2], 0.45 if n % 2 == 0 else 2.2)
			return [near, "guarda"]
		"recua":
			if reacts or e.direct_range > 1.1:
				return [Vector2(-1.0, 0.0), ""]
			if ready and e.direct_range > -0.1:
				return _throw(m, "jab_passo", 2.4)
			return [near if ready else Vector2.ZERO, ""]
		"baixo":
			if ready and e.direct_range > 0.1:
				return _throw(m, "chute_baixo", 1.5)
			return [near, "guarda" if reacts else ""]
		"jabeia":
			if ready and e.direct_range > 0.1:
				return _throw(m, "jab", 0.95)
			return [near, "guarda" if reacts else ""]
		"derruba":
			if ready and e.dist > 0:
				return _throw(m, ["jab", "queda"][n % 2], 0.5 if n % 2 == 0 else 4.5)
			return [near, "guarda" if reacts else ""]
		"esquiva":
			if reacts and not bool(m.get("slid", false)):
				m.slid = true
				return [Vector2(0.0, 1.0), "esquiva"]
			if not armed:
				m.slid = false
			if ready and e.dist > 0:
				return _throw(m, ["direto", "gancho"][n % 2], 0.45 if n % 2 == 0 else 2.0)
			return [near, ""]
		"contra":
			if float(p._counter[p.side]) > 0.0 and ready and e.dist > 0:
				return _throw(m, ["direto", "gancho"][n % 2], 0.4)
			return [near if e.direct_range < 0.0 else Vector2.ZERO, "guarda" if reacts else ""]
		"canela":
			if armed and e.STRIKES[p._preparing].skill == "chutes" and reacts:
				return [Vector2.ZERO, "checar"]
			if ready and e.dist > 0:
				return _throw(m, ["jab", "direto", "chute_baixo"][n % 3], 0.5 if n % 3 < 2 else 2.0)
			return [near, "guarda_baixa" if reacts else ""]
		"varia":
			# O controle: muda a abertura, a defesa, o lado e o compasso. Não pode pagar o preço de quem repete.
			if reacts:
				if not m.has("pick"):
					m.pick = hash([n, int(e.t * 10.0)]) % 4
				return [[Vector2.ZERO, "guarda"], [Vector2(0.0, 1.0), ""], [Vector2(-0.8, 0.5), ""], [Vector2.ZERO, "guarda_baixa"]][m.pick]
			if not armed:
				m.erase("pick")
			if ready and e.dist > 0:
				var d := hash([n, "golpe"]) % 7
				var late: float = 0.45 if hash([n, "serie"]) % 5 < 2 else 1.1 + (hash([n, "pausa"]) % 20) * 0.1
				return _throw(m, ["jab", "direto", "gancho", "chute_baixo", "direto_corpo", "finta", "uppercut"][d], late)
			return [near, ""]
	return [Vector2.ZERO, ""]


func _throw(m: Dictionary, kind: String, wait: float) -> Array:
	m.n = int(m.get("n", 0)) + 1
	m.wait = wait
	return [Vector2.ZERO, kind]


func _measure(bot: String, n: int, level: int, without: bool) -> String:
	# Por terço: minutos, golpes do rival que entram, soltos, e os do jogador que entram.
	var part := [[0.0, 0, 0, 0], [0.0, 0, 0, 0], [0.0, 0, 0, 0]]
	var zones := {"head": 0, "body": 0, "legs": 0}
	var out := [0, 0]
	var harm := [0.0, 0.0]
	var shots := 0
	var feints := 0
	var downs := [0, 0]
	var ideas := {}
	for k in n:
		var w := GameWorld.new()
		w.rng.seed = 700 + k
		var me := k % 2
		var pair := [FighterGenerator.make(w, "M70", 72.0, 27), FighterGenerator.make(w, "M70", 72.0, 27)]
		var e := FightEngine.new()
		e.setup(pair[0], pair[1], 3, false, w.rng, {"narrate": true, "adjustments": true})
		e.set_level(level)
		e.begin_round()
		e.play_rules = true
		e.set_control(me)
		e.mind(1 - me).off = without
		var mind := {}
		var old := [0, 0, 0]
		while e.round_live and not e.finished and e.t < 298.0:
			var cmd := _play(bot, e, mind)
			var armed: String = e._pilot._preparing
			e.direct_step(DT, cmd[0], cmd[1])
			if e.pos == "solto" and e._pilot._preparing != armed:
				shots += int(e._pilot._preparing in ["queda", "clinch"])
				feints += int(e._pilot._preparing in ["finta", "finta_queda"])
			var a: Dictionary = e.s[1 - me].total
			var b: Dictionary = e.s[me].total
			var now := [int(a.sig_land), int(a.sig_att), int(b.sig_land)]
			ideas[e.mind(1 - me).idea] = float(ideas.get(e.mind(1 - me).idea, 0.0)) + DT
			var third := 0 if e.t < 75.0 else (1 if e.t < 170.0 else 2)
			part[third][0] += DT / 60.0
			for c in 3:
				part[third][c + 1] += now[c] - old[c]
			old = now
		for b: Dictionary in e.beats:
			if String(b.type) == "golpe" and int(b.side) != me and zones.has(b.get("z", "")):
				zones[b.z] += 1
		downs[0] += int(e.s[me].total.td)
		downs[1] += int(e.s[me].total.td_att)
		if e.finished:
			out[int(int(e.result.get("winner", -1)) != me)] += 1
		harm[0] += float(e.s[1 - me].head) + float(e.s[1 - me].body) + float(e.s[1 - me].legs)
		harm[1] += float(e.s[me].head) + float(e.s[me].body) + float(e.s[me].legs)
	late = part[2][3] / maxf(0.01, part[2][0])
	dropped = float(downs[0]) / maxi(1, downs[1])
	var text := ""
	var held := 0.0
	var top := ""
	for k: String in ideas:
		held += ideas[k]
		if not k.is_empty() and (top.is_empty() or ideas[k] > ideas[top]):
			top = k
	for p: Array in part:
		var mins := maxf(0.01, float(p[0]))
		text += "%4.1f/%4.1f (%2d%%) x %4.1f | " % [p[1] / mins, p[2] / mins, 100.0 * p[1] / maxi(1, p[2]), p[3] / mins]
	var all: float = maxf(1.0, zones.head + zones.body + zones.legs)
	return "%scabeça %2d corpo %2d perna %2d | quedas %.1f fintas %.1f | dano levado %.2f feito %.2f | para o jogador %d, para o rival %d | caiu %d de %d | projeto %s %d%%" % [text,
		100 * zones.head / all, 100 * zones.body / all, 100 * zones.legs / all, float(shots) / n, float(feints) / n, harm[0] / n, harm[1] / n, out[0], out[1],
		downs[0], downs[1], top, 100.0 * ideas.get(top, 0.0) / maxf(held, 0.01)]


func _ok(fine: bool, what: String) -> void:
	_checks += 1
	if not fine:
		_bad += 1
		push_error(what)


func _fight() -> FightEngine:
	var w := GameWorld.new()
	w.rng.seed = 51
	var e := FightEngine.new()
	e.setup(FighterGenerator.make(w, "M70", 74.0, 27), FighterGenerator.make(w, "M70", 74.0, 27), 3, false, w.rng, {"narrate": true, "adjustments": true})
	e.begin_round()
	e.play_rules = true
	e.set_control(0)
	return e


## O rival mostra `n` mãos e quem joga responde sempre igual.
func _teach(e: FightEngine, guard: String, n: int, kind := "jab") -> void:
	for k in n:
		e.t += 2.0
		e.mind(1).watched(e, 1, kind, guard, false)
	e.mind(1)._settle()


func _judge() -> void:
	# Todo golpe escrito nas tabelas existe, e no boxe só saem mãos.
	for reply: String in Mind.ANSWERS:
		_ok(reply in Mind.REPLIES, "Resposta desconhecida " + reply)
		for o: Dictionary in Mind.ANSWERS[reply]:
			_known(o.s)
	for b: Dictionary in Mind.BAITS:
		_known(b.show)
		_known(b.pay)
		for reply: String in b.to:
			_ok(reply in Mind.REPLIES, "Isca espera algo desconhecido: " + reply)
	for what: String in Mind.MEETS:
		_known((Mind.MEETS[what] as Dictionary).keys())
	# Uma vez não é vício. Oito são, e a resposta é a certa.
	for pair: Array in [["guarda", "cobre"], ["esquiva", "esquiva"], ["guarda_baixa", "embaixo"], ["checar", "checa"]]:
		var e := _fight()
		_teach(e, pair[0], 1)
		_ok(e.mind(1).tends(pair[1]) < 0.1, "Concluiu cedo demais: " + pair[1])
		_teach(e, pair[0], 8)
		e.mind(1)._review(e, 1)
		_ok(e.mind(1).idea == pair[1], "Não explora %s, foi para '%s'" % [pair[1], e.mind(1).idea])
	# O que aprendeu sobrevive à queda, ao clinch e ao intervalo, e enfraquece com o tempo.
	var e := _fight()
	_teach(e, "guarda", 8)
	var before := e.mind(1).tends("cobre")
	e._pilot.reset_position(e)
	_ok(is_equal_approx(e.mind(1).tends("cobre"), before), "Esqueceu tudo na mudança de posição")
	e.round_no += 1
	e.mind(1).advance(e, 1, DT)
	var after := e.mind(1).tends("cobre")
	_ok(after > 0.2 and after < before, "Intervalo: %.2f virou %.2f" % [before, after])
	# A abertura repetida é esperada, a variada não.
	var same := _fight()
	var mixed := _fight()
	for k in 8:
		for duel: FightEngine in [same, mixed]:
			duel.t += 2.0
			duel.mind(1).saw(duel, 1, "jab" if duel == same else ["jab", "direto", "gancho", "chute_baixo"][k % 4], false)
			duel.t += 1.3
	_ok(same.mind(1).braced(same, 1, "jab") > 0.03, "Não espera o jab repetido")
	_ok(same.mind(1).braced(same, 1, "gancho") == 0.0, "Espera um golpe que nunca viu")
	_ok(mixed.mind(1).braced(mixed, 1, "jab") < 0.005, "Quem varia foi lido")
	_ok(same.mind(1).obvious() == "jab" and mixed.mind(1).obvious().is_empty(), "Aviso do canto")
	# A fita passa de uma luta para a outra, mais fraca, e atravessa o save.
	var tape: Dictionary = JSON.parse_string(JSON.stringify(same.mind(1).tape()))
	var other := Mind.new()
	same.f[0].vida["fita"] = tape
	other.study(same.f[0], 1.0)
	_ok(float(other.opens.get("jab", 0.0)) > 1.0 and float(other.opens.jab) < float(same.mind(1).opens.jab), "Fita das lutas passadas")
	# O treino e a luta assistida não passam por aqui.
	var still := FightEngine.new()
	var w := GameWorld.new()
	w.rng.seed = 9
	still.setup(FighterGenerator.make(w, "M70", 70.0), FighterGenerator.make(w, "M70", 70.0), 3, false, w.rng)
	still.run_all()
	_ok(still.minds == [null, null], "A luta simulada criou uma cabeça")
	# Na luta inteira: repetir custa, variar não.
	var on := 0.0
	var without := 0.0
	for bot: String in ["baixo", "jabeia"]:
		_measure(bot, 6, 2, false)
		on += late
		_measure(bot, 6, 2, true)
		without += late
	print("Repetindo o mesmo golpe, no fim do round entram %.1f por minuto (sem a leitura %.1f)" % [on / 2.0, without / 2.0])
	_ok(on < without * 0.82, "Repetir não custa nada")
	print("Cabeça do rival · %d verificações · %d falhas" % [_checks, _bad])


func _known(moves: Array) -> void:
	for kind: String in moves:
		_ok(FightEngine.STRIKES.has(kind) or kind in ["queda", "clinch", "finta", "finta_queda"], "Golpe desconhecido " + kind)
