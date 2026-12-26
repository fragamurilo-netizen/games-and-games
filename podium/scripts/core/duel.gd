class_name Duel
extends Sport
## Confrontos: o jogador entra na semifinal (ou nas quartas) e disputa o ouro ou o bronze.
## O esporte escreve _match() para começar um confronto, _foes(p, fora) para dizer quem entra
## em cena e chama over(venceu, texto) no fim.

const NAMES := {"q": "QUARTAS DE FINAL", "s": "SEMIFINAL", "f": "FINAL", "b": "DISPUTA DO BRONZE"}

var home: Array[Athlete] = []
var away: Array[Athlete] = []
var stage := "s"
var foe := 1
var who := {}                      # fase -> índice em people
var pts := [0, 0]
var live := false
var log_txt: Array = []
var _job := -1
var _last_call := -20.0
var _speaker: Athlete
var _listener: Athlete
var _talk_state := ""
var _talk_number := 0


func _bracket() -> void:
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


## O adversário usa a cor que mais se afasta da nossa camisa: titular (false) ou reserva (true).
func swap_kit(p: Dictionary) -> bool:
	var m := Person.col(P()["pais"], 0)
	var d := func(c: Color) -> float: return Vector3(c.r - m.r, c.g - m.g, c.b - m.b).length()
	return d.call(Person.col(p["pais"], 1)) > d.call(Person.col(p["pais"], 0))


func _casting() -> Array:
	if who.is_empty():
		_bracket()
	return _side(P(), false) + _side(people[foe], true) + _extra()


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


func foe_p() -> Dictionary:
	return people[foe]


func _play() -> void:
	_open()


func _open() -> void:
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
	_acknowledge(home, away, win)
	_acknowledge(away, home, not win)
	log_txt.append([stage, win, txt])
	hud.say("VITÓRIA" if win else "DERROTA", txt, Hud.GOLD if win else Hud.CORAL, 2.8)
	if win:
		cheer(1.0)
	else:
		Sfx.aww(0.9)
	var nx := ""
	match stage:
		"q": nx = "s" if win else ""
		"s": nx = "f" if win else "b"
	if nx == "":
		after(3.0, _close)
		return
	stage = nx
	foe = who[nx]
	var sp: Array = []
	for c: Array in _side(foe_p(), true):
		sp.append(Cast.spec_of(c[0], Kits.make(c[1], c[0], c[2])[0]))
	_job = Cast.start(sp)
	after(3.2, _swap)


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
	var n := home.size()
	for a in away:
		ath.erase(a)
		a.queue_free()
	var i := n
	for c: Array in _side(foe_p(), true):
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
	var order: Array = []
	var win: bool = log_txt[-1][1]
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
	var rows: Array = []
	for k in order.size():
		rows.append({"p": people[order[k]], "valor": float(k + 1), "txt": ["Ouro", "Prata", "Bronze"][k] if k < 3 else "%dº" % (k + 1)})
	finish(rows, 0.6)


## Nível do adversário (0..1) já com a dificuldade.
func lv() -> float:
	return clampf(power(foe) + {"q": -0.10, "s": -0.03, "f": 0.05, "b": 0.0}[stage], 0.1, 1.1)
