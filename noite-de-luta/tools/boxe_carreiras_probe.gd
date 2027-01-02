extends SceneTree
## Joga carreiras de boxe inteiras no automático, a de boxeador e a de empresário, e confere o que não
## pode quebrar: histórias, cinturões, dinheiro, arquivo salvo e as regras do contrato.
##   godot --headless --path . --script res://tools/boxe_carreiras_probe.gd [-- --seed=7 --anos=18 --ver]
## `--real` luta com o motor de verdade (bem mais lento); sem ele, usa o resultado rápido do mundo.
const Boxer := preload("res://scripts/systems/boxing_life/boxer.gd")
const Office := preload("res://scripts/systems/boxing_life/office.gd")
const Deal := preload("res://scripts/systems/boxing_life/deal.gd")
const Quick := preload("res://scripts/systems/boxing_life/quick.gd")
const Story := preload("res://scripts/systems/boxing_life/story.gd")
const Pug := preload("res://scripts/systems/boxing_life/pug.gd")

var failures := 0
var talk := false
var real := false
var told := {}


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error("boxe-carreiras: " + detail)


func _arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _initialize() -> void:
	talk = "--ver" in OS.get_cmdline_user_args()
	real = "--real" in OS.get_cmdline_user_args()
	var seed_value := int(_arg("seed", "7"))
	var t0 := Time.get_ticks_msec()
	var base := Boxer.new()
	base.build(seed_value, "BRA")
	while base.warm(13) < 1.0:
		pass
	print("mundo: %d boxeadores em %d ms" % [base.pugs.size(), Time.get_ticks_msec() - t0])
	_world(base)
	var years := int(_arg("anos", "18"))
	var which := _arg("so", "tudo")
	if which in ["tudo", "boxeador"]:
		for setup: Array in [["projeto", "promessa", 1, true], ["ringue", "operario", 2, false], ["selecao", "fenomeno", 6, true]]:
			_boxer_life(seed_value, setup, years)
	if which in ["tudo", "empresario"]:
		for origin: String in ["ginasio", "gravata"]:
			_office_life(seed_value, origin, mini(10, years))
	_texts()
	print("boxe-carreiras: %d falhas" % failures)
	quit(1 if failures > 0 else 0)


func _world(l) -> void:
	for d in l.DIVISIONS.size():
		_check(l.rows[d].size() >= l.SLOTS[d], "categoria %d vazia" % d)
		for k in l.BODIES.size():
			var id := int(l.belts[d][k])
			_check(id == 0 or l.pugs.has(id) and int(l.pugs[id].div) == d, "cinturão %d/%d com dono fora da categoria" % [d, k])
			_check((l.tops[d][k] as Array).size() == l.TOP or l.fem(d), "ranking %d/%d com %d nomes" % [d, k, l.tops[d][k].size()])
			_check(not (l.tops[d][k] as Array).has(id), "campeão no próprio ranking")


# ---------------------------------------------------------------- luta

func _play(l, rng: RandomNumberGenerator) -> Dictionary:
	var row: Dictionary = l.pending
	_check(row.red is Dictionary and row.blue is Dictionary and not row.red.is_empty() and not row.blue.is_empty(), "luta sem os dois lutadores")
	if real:
		return l.open_match(row).run_all()
	var r := Quick.run(l.pug(row.a), l.pug(row.b), int(row.rounds), l.w.rng, 0.0)
	var d := 0.15 + rng.randf() * 0.3 + (0.25 if int(r[0]) == 1 else 0.0)
	var sheet := {"landed": 60, "body": 12, "counters": 3, "kd": 0, "pressure": 15, "thrown": 200, "power": 20, "clean": 20}
	return {"winner": r[0], "method": Quick.METHOD[r[1]], "round": r[2], "cards": [], "stats": [sheet.duplicate(), sheet.duplicate()], "damage": [d, 0.4], "stamina": [0.5, 0.5], "medical": false}


## Salva, abre e salva de novo: os dois arquivos têm de sair iguais, e o mundo aberto anda igual.
func _archive(l, make: Callable, step: int) -> void:
	var path := "user://sonda-carreira-%d.cpb" % Time.get_ticks_usec()
	_check(l.save(path), "não salvou no passo %d" % step)
	var m = make.call()
	_check(m.restore(path, false), "não abriu no passo %d" % step)
	if m.pugs.is_empty():
		return
	# O arquivo troca a ordem de chaves que não importam; comparar o conteúdo, não os bytes.
	var a := var_to_str([l.belts, l.reign, l.tops, l.balance, l.w.week, l.w.rng.state, l.bouts, l.offers, l.cards, l.diary, l.last, l._mine()])
	var b := var_to_str([m.belts, m.reign, m.tops, m.balance, m.w.week, m.w.rng.state, m.bouts, m.offers, m.cards, m.diary, m.last, m._mine()])
	_check(a == b, "arquivo mudou a carreira no passo %d" % step)
	_check(m.pugs.size() == l.pugs.size(), "arquivo perdeu gente")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))


func _read(text: String, where: String) -> void:
	_check(text.strip_edges() != "", "texto vazio em " + where)
	for bad: String in ["{", "}", "<", ">", "%s", "%d", "null", "  "]:
		_check(not text.contains(bad), "sobrou %s em %s: %s" % [bad, where, text])


# ---------------------------------------------------------------- boxeador

func _boxer_life(seed_value: int, setup: Array, years: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + hash(setup[0])
	var l := Boxer.new()
	l.build(seed_value, "BRA")
	for i in 2 * 52:
		l.tick()
	l.w.week = l.w.week
	l.begin({"first": "Zé", "last": "Teste", "nation": "BRA", "city": "Santos", "div": setup[2], "origin": setup[0], "talent": setup[1], "amateur": setup[3], "hero": {}})
	var start: int = l.w.week
	var guard := 0
	var count := {}
	var slow := 0
	while l.phase != "fim" and l.w.week - start < years * 52 and guard < 20000:
		guard += 1
		var s: Dictionary = l.stop()
		count[s.kind] = int(count.get(s.kind, 0)) + 1
		if guard % 150 == 0:
			_archive(l, func(): return Boxer.new(), guard)
		match String(s.kind):
			"evento": _story_boxer(l, rng)
			"torneio":
				l.cup_bout()
				l.finish(_play(l, rng), [])
			"depois_torneio":
				var deals: Array = l.pro_offers()
				var old: float = l.me().age(l.w.week)
				if old >= 19.5 and (not deals.is_empty() and int(deals[0].bonus) > 3000 or old > 21.0):
					l.turn_pro(deals[0] if not deals.is_empty() else {})
				else:
					l._next_cup()
			"empresario":
				var names: Array = l.agent_offers()
				l.hire_agent(names[rng.randi_range(0, names.size() - 1)])
			"luta":
				var b: Dictionary = l.bout_of(l.player)
				l.stage(b)
				l.finish(_play(l, rng), [])
				_slip(l, b)
			"ano": l.open_year()
			"propostas": _choose(l, rng)
			"livre", "camp":
				var t := Time.get_ticks_usec()
				l.advance(true)
				slow = maxi(slow, Time.get_ticks_usec() - t)
				if l.phase != "fim" and (l.me().age(l.w.week) > 37.5 or l.me().age(l.w.week) > 34.0 and l.me().streak <= -3):
					l.retire_me("idade")
			_: _check(false, "parada sem resposta: " + String(s.kind))
	_check(guard < 20000, "carreira de boxeador travou em " + str(l.stop()))
	_archive(l, func(): return Boxer.new(), -1)
	var p: Pug = l.me()
	print("boxeador %s/%s: %s, %d nocautes, %d coroas, caixa %d, legado %d, sonhos %d, semana mais lenta %.1f ms %s" % [setup[0], setup[1], p.record(), p.rec[Pug.KW], p.crowned, l.balance,
		l.legacy_score(), l.dreams.size(), slow / 1000.0, str(count)])
	_check(p.fights() > 12, "carreira curta demais: " + p.record())


func _slip(l, b: Dictionary) -> void:
	var slip: Dictionary = l.last.slip
	var total := 0
	for line: Array in slip.lines:
		total += int(line[1])
	_check(total == int(slip.net), "contracheque não fecha")
	_check(int(slip.gross) >= int(b.purse) * 0.79, "bolsa sumiu")
	if talk:
		print("  %.1f anos, %s, %s, bolsa %d, sobra %d" % [l.me().age(l.w.week), b.kind, ["empate", "vitória", "derrota"][int(l.last.side) + 1 if int(l.last.side) >= 0 else 0], int(b.purse), int(slip.net)])


func _story_boxer(l, rng: RandomNumberGenerator) -> void:
	var e: Dictionary = l.event()
	var sc: Dictionary = l.scene()
	told[e.id] = true
	_read(sc.title, e.id)
	_read(sc.text, e.id)
	var ways: Array = range((e.opts as Array).size())
	RngUtil.shuffle(rng, ways)
	var done := false
	for i: int in ways:
		_read(sc.opts[i].t, e.id)
		if done or not sc.opts[i].on:
			continue
		var r: Dictionary = l.answer(i)
		_check(not r.is_empty(), "resposta recusada em " + String(e.id))
		_read(r.out, e.id)
		done = true
	_check(done, "história sem saída: " + String(e.id))
	if not done:
		l.story.pop_front()


func _choose(l, rng: RandomNumberGenerator) -> void:
	var p: Pug = l.me()
	var best := {}
	var score := -99.0
	for o: Dictionary in l.offers:
		_check(int(o.purse) >= 200 and int(o.a) == p.id and l.pug(int(o.b)) != null, "proposta quebrada")
		var risk := Deal.risk(l, p, o, 0.9)
		var v: float = {"mundial": 9.0, "unificacao": 8.0, "obrigatoria": 10.0, "eliminatoria": 7.0, "cinturao": 6.0, "rival": 7.0, "defesa": 5.0, "revanche": 4.0, "teste": 3.0,
			"casa": 3.5 if p.fights() < 8 else 2.0, "estrada": 2.0}[o.kind] - maxi(0, risk - 1) * 1.5 + rng.randf()
		if v > score:
			score = v
			best = o
	if rng.randf() < 0.4:
		Deal.ask(l, p, best, "bolsa", l.skill_nego())
	if int(best.patience) > 0:
		_check(l.accept(best), "proposta aberta não fechou")
	else:
		l.offers.erase(best)


# ---------------------------------------------------------------- empresário

func _office_life(seed_value: int, origin: String, years: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 17 + hash(origin)
	var l := Office.new()
	l.build(seed_value, "BRA")
	for i in 3 * 52:
		l.tick()
	l.begin({"first": "Ana", "last": "Chefe", "nation": "BRA", "city": "Santos", "origin": origin, "fem": true})
	var start: int = l.w.week
	var guard := 0
	var count := {}
	while l.w.week - start < years * 52 and guard < 60000:
		guard += 1
		var s: Dictionary = l.stop()
		count[s.kind] = int(count.get(s.kind, 0)) + 1
		if guard % 300 == 0:
			_archive(l, func(): return Office.new(), guard)
		match String(s.kind):
			"luta":
				l.stage(s.deal)
				l.finish(_play(l, rng), [])
				_slip(l, s.deal)
			"evento": _story_office(l, s, rng)
			"assedio": count[l.answer_poach(s, ["conversar", "cobrir", "vender"][rng.randi_range(0, 2)] if l.balance > int(s.bonus) else "conversar")] = 1
			"renovacao":
				var a: Dictionary = l.asks(int(s.id))
				var got := "nao"
				for step in 3:
					got = l.renew(int(s.id), {"cut": 0.24 - step * 0.02, "years": 3, "bonus": mini(int(a.bonus), maxi(0, l.balance / 4)), "allow": int(a.allow), "promise": ""})
					if got in ["sim", "fora"]:
						break
				_check(got in ["sim", "fora"] or l.balance < 0, "renovação sem fim: " + got)
				l.let_run(int(s.id))
				count["renova_" + got] = int(count.get("renova_" + got, 0)) + 1
			"ano", "noite": l.desk.erase(s)
			"mesa": _desk_week(l, rng)
			_: _check(false, "parada sem resposta: " + String(s.kind))
	_check(guard < 60000, "carreira de empresário travou em " + str(l.stop()))
	_archive(l, func(): return Office.new(), -1)
	_check(l.stable.size() <= l.slots(), "gente demais na equipe")
	for id: int in l.stable:
		_check(l.pug(id) != null and l.pug(id).agent == l.MINE and not l.card(id).is_empty(), "boxeador da equipe sem ficha")
	print("empresário %s: caixa %d, nome %.0f, equipe %d, sala %d, metas %d, campeões %d, legado %d %s" % [origin, l.balance, l.rep, l.stable.size(), l.room, l.goals.size(), l.champions(), l.legacy_score(), str(count)])


func _story_office(l, s: Dictionary, rng: RandomNumberGenerator) -> void:
	var e: Dictionary = l.event(s)
	var sc: Dictionary = l.scene(s)
	told[e.id] = true
	_read(sc.title, e.id)
	_read(sc.text, e.id)
	var ways: Array = range((e.opts as Array).size())
	RngUtil.shuffle(rng, ways)
	var done := false
	for i: int in ways:
		_read(sc.opts[i].t, e.id)
		if done or not sc.opts[i].on:
			continue
		var r: Dictionary = l.answer(s, i)
		_check(not r.is_empty(), "resposta recusada em " + String(e.id))
		_read(r.out, e.id)
		done = true
	_check(done, "história sem saída: " + String(e.id))
	if not done:
		l.desk.erase(s)


func _desk_week(l, rng: RandomNumberGenerator) -> void:
	for o: Dictionary in l.offers.duplicate():
		if not l.offers.has(o):
			continue
		var p: Pug = l.pug(int(o.a))
		var r := Deal.risk(l, p, o, l.eye())
		if r <= 2 or o.kind in ["mundial", "eliminatoria"]:
			if rng.randf() < 0.5:
				Deal.ask(l, p, o, "bolsa", l.skill_nego())
			if int(o.patience) > 0:
				l.accept(o)
		elif rng.randf() < 0.5:
			l.refuse(o)
	var guard := 0
	while l.time_left > 0 and guard < 30:
		guard += 1
		if l.stable.size() < l.slots() and l.balance > 1500:
			var good := {}
			for e: Dictionary in l.board:
				var sight: Dictionary = l.scope(int(e.id))
				if (sight.top[0] + sight.top[1]) / 2.0 > 62.0 and (good.is_empty() or sight.top[0] > l.scope(int(good.id)).top[0]):
					good = e
			if not good.is_empty():
				var a: Dictionary = l.asks(int(good.id))
				l.propose(int(good.id), {"cut": maxf(0.15, float(a.cut) - 0.03), "bonus": mini(int(a.bonus), l.balance / 3), "allow": int(a.allow) if l.balance > 6000 else 0, "years": 4, "promise": "ativo"})
				continue
			if l.scout("amador" if l.balance > 3000 else "academia").is_empty():
				break
			continue
		var idle := 0
		for id: int in l.stable:
			if l.bout_of(id).is_empty() and l.pug(id).ready <= l.w.week + 5 and not l.offers.any(func(o: Dictionary) -> bool: return int(o.a) == id):
				idle = id
				break
		if idle != 0:
			if l.pitch(idle, "casa" if l.pug(idle).fights() < 12 else "teste").is_empty() and guard > 6:
				break
		elif l.stable.is_empty() or l.talk(int(l.stable[rng.randi_range(0, l.stable.size() - 1)]), "ouvir").is_empty():
			break
	if l.room < 3 and l.balance > int(l.ROOMS[l.room + 1][3]) * 2.2:
		l.move_room()
	if l.room > 0 and l.staff.size() < l.room and l.balance > 20000 * l.room:
		l.hire(["olheiro", "casamenteiro", "advogado", "assessor", "medico"][l.staff.size()])
	if l.room > 0 and l.show.is_empty() and rng.randf() < 0.03:
		var ready: Array = l.stable.filter(func(id: int) -> bool: return l.bout_of(id).is_empty() and l.pug(id).ready <= l.w.week + 5)
		if ready.size() >= 2:
			l.plan_show(mini(1, l.room), ready.slice(0, 4))
	l.advance()


# ---------------------------------------------------------------- textos

## Toda história, nas três línguas, com nomes de teste: nada de chave solta nem frase sem tradução.
func _texts() -> void:
	var before := I18n.lang
	var words := {}
	for key: String in ["treinador", "empresario", "chefe", "promotora", "familia", "Familia", "amigo", "par", "novo", "rival", "ultimo", "proximo", "cidade", "eu", "boxeador"]:
		words[key] = "Nome"
	for lang: String in ["pt", "en", "es"]:
		I18n.apply(lang)
		for role: String in ["boxeador", "empresario"]:
			for e: Dictionary in Story.book(role):
				for sex: bool in [false, true]:
					var s := {}
					for letter: String in ["e", "r", "u", "x", "m", "c", "p", "b"]:
						s[letter] = sex
					var list: Array = [e.title, e.text]
					for o: Dictionary in e.opts:
						list.append(o.t)
						for branch: Dictionary in [o, o.get("ok", {}), o.get("bad", {})]:
							if String(branch.get("out", "")) != "":
								list.append(branch.out)
					for t: String in list:
						_read(Story.say(t, words, s), "%s/%s" % [lang, e.id])
	I18n.apply(before)
	print("histórias lidas nas três línguas; contadas no automático: %d" % told.size())
