class_name Duel
extends Sport
## Confrontos por eliminação direta ou em grupos seguidos de eliminatórias.
## O esporte escreve _match() para começar um confronto, _foes(p, fora) para dizer quem entra
## em cena e chama over(venceu, texto) no fim.

const NAMES := {"j":"JOGO ÚNICO", "o":"OITAVAS DE FINAL", "p":"REPESCAGEM",
	"g1":"GRUPOS · 1ª RODADA", "g2":"GRUPOS · 2ª RODADA", "g3":"GRUPOS · 3ª RODADA",
	"g4":"GRUPOS · 4ª RODADA", "g5":"GRUPOS · 5ª RODADA", "g6":"GRUPOS · 6ª RODADA",
	"g7":"GRUPOS · 7ª RODADA",
	"r1": "PRIMEIRA RODADA", "r2": "SEGUNDA RODADA", "q": "QUARTAS DE FINAL", "s": "SEMIFINAL", "f": "FINAL", "b": "DISPUTA DO BRONZE"}

var cup: Tournament
var table_since := -100.0
var home: Array[Athlete] = []
var away: Array[Athlete] = []
var stage := "s"
var foe := 1
var who := {}                      # fase -> índice em people
var pts := [0, 0]
var live := false
var log_txt: Array = []
var _job := -1
var _next_round := ""
var _last_call := -20.0
var _speaker: Athlete
var _listener: Athlete
var _talk_state := ""
var _talk_number := 0


func _bracket() -> void:
	if ev.get("amistoso", false):
		# só as duas seleções escolhidas na tela da partida
		stage = "j"
		foe = 1 if me == 0 else 0
		who = {"j": foe}
		return
	if ev.has("pools") or ev.has("chave"):
		cup = Tournament.new()
		cup.start(ev,people,me)
		stage = cup.stage
		foe = cup.opponent
		who[stage] = foe
		return
	var o: Array = []
	for i in people.size():
		if i != me:
			o.append([float(people[i]["forca"]) + rng.randfn(0, 0.12), i])
	o.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var top := [o[0][1], o[1][1]]
	if rng.randf() < 0.4:
		top.reverse()
	who = {"f": top[0], "b": top[1], "s": o[mini(2, o.size() - 1)][1], "q": o[mini(4, o.size() - 1)][1]}
	stage = "q" if int(ev["p"].get("fases", 2)) == 3 and people.size() > 4 else "s"
	foe = who[stage]


## Quem entra em cena por um competidor: [[pessoa, uniforme, fora], ...].
func _side(p: Dictionary, fora: bool) -> Array:
	var k := str(ev["kit"])
	return [[p, k + "_azul" if fora and k in ["boxe", "judogi"] else k, fora and not k in ["boxe", "judogi"] and swap_kit(p)]]


## O adversário em cena. A segunda cor dele também não pode repetir a nossa camisa: o desenho do futebol e do vôlei dá a
## ela a manga, a lateral e o calção, e Brasil e Espanha ficavam os dois de amarelo.
func _visita(p: Dictionary) -> Array:
	var out := _side(p, true)
	for c: Array in out:
		if (c[0] as Dictionary).has("spec"):
			c[0]["spec"]["evita"] = Person.col(P()["pais"], 0).to_html(false)
	return out


## O adversário usa a cor que mais se afasta da nossa camisa: titular (false) ou reserva (true).
func swap_kit(p: Dictionary) -> bool:
	var m := Person.col(P()["pais"], 0)
	var d := func(c: Color) -> float: return Vector3(c.r - m.r, c.g - m.g, c.b - m.b).length()
	return d.call(Person.col(p["pais"], 1)) > d.call(Person.col(p["pais"], 0))


func _casting() -> Array:
	if who.is_empty():
		_bracket()
	return _side(P(), false) + _visita(people[foe]) + _extra()


## Árbitro e afins, sempre no fim da lista.
func _extra() -> Array:
	return []


func _split() -> void:
	var n := _side(P(), false).size()
	var m := _side(people[foe], true).size()
	home.clear()
	away.clear()
	for i in ath.size():
		if i < n:
			home.append(ath[i])
		elif i < n + m:
			away.append(ath[i])


func build() -> void:
	super.build()


## Só duas seleções estão em cena. A posição no quadro de competidores
## não é um índice da escalação (o primeiro pode ser o goleiro).
func athlete_of(i: int) -> Athlete:
	if i<0 or i>=people.size() or i not in [me,foe]:
		return null
	var side := home if i==me else away
	for actor: Athlete in side:
		if is_instance_valid(actor) and is_same(actor.info,people[i]):
			return actor
	return null if side.is_empty() else side[0]


## O índice do lado na quadra é diferente do índice na chave.
func side_plan(side: int) -> float:
	return game_plan if side == 0 else athlete_plan(foe)


func foe_p() -> Dictionary:
	return people[foe]


func _play() -> void:
	_open()


func _open() -> void:
	if pitch_contact != null:
		pitch_contact.new_match(self)
	report.begin(self)
	pts = [0, 0]
	hud.say(NAMES[stage], "%s x %s" % [name_of(P()), name_of(foe_p())], Hud.GOLD, 1.7)
	live = true
	_match()


func name_of(p: Dictionary) -> String:
	return str(p.get("time", p.get("sobrenome", "")))


func _match() -> void:
	pass


## Fim do confronto.
func over(win: bool, txt := "") -> void:
	if not live:
		return
	report.close(self, win, txt)
	live = false
	var score := _match_score()
	var tied: bool = cup != null and cup.can_draw() and score[0] == score[1]
	log_txt.append([stage, win, txt])
	if not tied:
		_acknowledge(home, away, win)
		_acknowledge(away, home, not win)
		if win:
			cheer(1.0)
		else:
			Sfx.aww(0.9)
	var nx := ""
	var pause := 3.2
	if cup != null:
		cup.submit(score[0],score[1],win)
		nx = cup.stage
		if stage.begins_with("g"):
			table_since = t
			pause = 5.4
			if not nx.begins_with("g"):
				txt += "   ·   " + ("Classificação garantida" if nx != "" else "Fim da campanha")
		elif not win and nx == "p":
			txt += "   ·   Volta pela repescagem"
		if nx != "":
			who[nx] = cup.opponent
	else:
		match stage:
			"q": nx = "s" if win else ""
			"s": nx = "f" if win else "b"
	hud.say("EMPATE" if tied else ("VITÓRIA" if win else "DERROTA"), txt, Hud.WHITE if tied else (Hud.GOLD if win else Hud.CORAL), 2.8)
	if nx == "":
		after(pause - 0.2, _close)
		return
	_prepare_round(nx, pause)


## A classificatória da escalada também prepara o rival por este caminho.
## O placar mantém quem acabou de jogar até a troca de fase e de uniforme.
func _prepare_round(nx: String, pause: float) -> void:
	_next_round = nx
	var sp: Array = []
	for c: Array in _visita(people[who[nx]]):
		sp.append(Cast.spec_of(c[0], Kits.make(c[1], c[0], c[2])[0]))
	_job = Cast.start(sp)
	after(pause, func() -> void: cine.next_match(_swap))


func _match_score() -> Array:
	return pts


## Duas falas breves na pausa. As escolhas dependem do lance e da
## distância, sem consumir números aleatórios da partida.
func exchange(lead: Mover, team: Array, state: String, phrases: Array) -> void:
	if not draw_anim or lead == null or not live or t - _last_call < 6.5:
		return
	if lead.k >= 0.0 or not lead.a.is_visible_in_tree():
		return
	var first := lead.a
	var other: Athlete
	var distance := 9.5 * 9.5
	for mate: Mover in team:
		if mate == lead or mate.k >= 0.0 or mate.air() or not mate.a.is_visible_in_tree():
			continue
		var d := mate.p.distance_squared_to(lead.p)
		if d > 0.09 and d < distance:
			distance = d
			other = mate.a
	if other == null:
		return
	_last_call = t
	_speaker = first
	_listener = other
	_talk_state = state
	_talk_number += 1
	var pair: Array = phrases[(_talk_number + int(first.info.get("num", 0))) % phrases.size()]
	var serial := _talk_number
	first.glance_at(other, 1.40)
	other.glance_at(first, 1.23)
	_line(first, pair[0])
	after(0.80, func() -> void:
		if serial == _talk_number and chatting():
			other.face.blink()
			_line(other, pair[1]))


func chatting() -> bool:
	return live and t - _last_call < 1.54 and str(get("st")) == _talk_state and is_instance_valid(_speaker) and is_instance_valid(_listener)


func _line(a: Athlete, words: String) -> void:
	a.face.say(words)
	if hud != null:
		hud.court_line = "%s  ·  %s" % [a.info.get("nome", ""), words]
		hud.court_time = 0.80


## Nos duelos, um cumprimento ao adversário. Em equipe, procura o
## companheiro mais próximo. Só depois do apito, sem consumir sorteios.
func _acknowledge(side: Array[Athlete], rivals: Array[Athlete], won: bool) -> void:
	for a in side:
		if a.mode == 4 or not a.is_visible_in_tree():
			continue
		var partner: Athlete
		var distance := INF
		for other in (side if side.size() > 1 else rivals):
			if other == a or not other.is_visible_in_tree():
				continue
			var d := a.global_position.distance_squared_to(other.global_position)
			if d < distance:
				partner = other
				distance = d
		if partner != null:
			a.glance_at(partner, 1.22 if won else 0.79)
		if not a.face.reacting():
			var reserved: bool = a.info.get("traco", "") in ["frio", "timido"]
			a.feel("feliz" if won else "frustrado", 0.48 if reserved else 0.80, 1.48)


func _swap() -> void:
	Cast.wait(_job)
	stage = _next_round
	_next_round = ""
	foe = who[stage]
	var n := home.size()
	for a in away:
		ath.erase(a)
		a.queue_free()
	var i := n
	for c: Array in _visita(foe_p()):
		var a := Cast.make(c[0], c[1], c[2])
		add_child(a)
		ath.insert(i, a)
		i += 1
	_split()
	_swapped()
	cine.troca()
	_open()


## Os adversários mudaram: prender equipamentos de novo.
func _swapped() -> void:
	pass


func _close() -> void:
	if cup != null:
		_places(cup.ranked)
		return
	var order: Array = []
	var win: bool = log_txt[-1][1]
	if stage == "j":
		finish([[me, "Vitória"], [foe, "Derrota"]].map(func(x: Array) -> Dictionary:
			return {"p": people[x[0]], "valor": 1.0, "txt": x[1]}) if win else [[foe, "Vitória"], [me, "Derrota"]].map(func(x: Array) -> Dictionary:
			return {"p": people[x[0]], "valor": 1.0, "txt": x[1]}), 0.6)
		return
	var a: int = who["f"]
	var b: int = who["b"]
	var s: int = who["s"]
	match stage:
		"f":
			order = [me, a] if win else [a, me]
			order += [b, s] if float(people[b]["forca"]) + rng.randf() * 0.2 > float(people[s]["forca"]) else [s, b]
		"b":
			order = [s, a] if rng.randf() < 0.5 else [a, s]
			order += [me, b] if win else [b, me]
		"q":
			order = [a, b, s, who["q"]]
			order.append(me)
	var rest: Array = []
	for i in people.size():
		if not i in order:
			rest.append(i)
	rest.sort_custom(func(x: int, y: int) -> bool: return float(people[x]["forca"]) > float(people[y]["forca"]))
	order += rest
	_places(order)


func _places(order: Array) -> void:
	var rows: Array = []
	if cup != null and cup.bronzes == 2 and order[3] == me:
		# os dois bronzes valem o mesmo: o do jogador aparece primeiro e vai ao pódio
		order[3] = order[2]
		order[2] = me
	for k in order.size():
		rows.append({"p": people[order[k]], "valor": float(k + 1), "txt": ["Ouro", "Prata", "Bronze"][k] if k < 3 else ("Bronze" if k == 3 and cup != null and cup.bronzes == 2 else "%dº" % (k + 1))})
	finish(rows, 0.6)


## Nível do adversário (0..1) já com a dificuldade.
func lv() -> float:
	return clampf(power(foe) + {"r1": -0.16, "r2": -0.13, "q": -0.10, "s": -0.03, "f": 0.05, "b": 0.0, "j": 0.02}.get(stage,-0.08), 0.1, 1.1)
