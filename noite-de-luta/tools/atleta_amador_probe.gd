extends SceneTree
## Uma carreira amadora inteira sem tela: inscrição em tudo o que dá, campeonatos no automático, assinatura como
## profissional e a turma chegando atrás. As mensagens são respondidas no caminho e, com --vida, mostradas no fim.
## godot --headless --path . --script res://tools/atleta_amador_probe.gd -- --semente=3 --semanas=110 [--log] [--vida] [--origem=bairro]
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Novice := preload("res://scripts/systems/athlete_amateur_stories.gd")

var _bad: Array = []
var _args := {}
var _dice := RandomNumberGenerator.new()
var _told := {}


func _init() -> void:
	call_deferred("_go")


func _need(ok: bool, what: String) -> void:
	if not ok and not _bad.has(what):
		_bad.append(what)
		print("FALHOU: ", what)


## Responde tudo o que chegou, às vezes puxa assunto, e confere se sobrou marca no texto.
func _life(w: GameWorld, f: Fighter) -> void:
	for p: Dictionary in Story.inbox(w):
		for k in 4:
			var opts := Story.options(w, f, p)
			var open := range(opts.size()).filter(func(n: int) -> bool: return String(opts[n].off) == "")
			if open.is_empty():
				break
			Story.answer(w, f, p, open[_dice.randi() % open.size()])
		if _dice.randf() < 0.25:
			var tops := Story.topics(w, f, p)
			if not tops.is_empty() and String(tops[0].k) != "fim":
				Story.talk(w, f, p, String(tops[_dice.randi() % mini(2, tops.size())].k))
	for p: Dictionary in People.all(w):
		for row: Dictionary in (p.get("chat", []) as Array).slice(-3):
			var t := Story.words(f, p, row)
			_need(not t.contains("#") and not t.contains("{") and not t.contains("[") and t != "", "marca sobrando: " + t)
	for id: String in Story.finished(w):
		if Novice.STORIES.has(id):
			_told[id] = true


func _go() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	var seed_v := int(_args.get("semente", "3"))
	var weeks := int(_args.get("semanas", "110"))
	var loud := _args.has("log")
	var w := WorldGenerator.generate(seed_v)
	var div := String(_args.get("cat", "M70"))
	var f := FighterGenerator.make(w, div, 40.0, 18, true, "BRA")
	f.potential = float(_args.get("teto", "84"))
	f.natural_kg = WeightPlan.limit_of(div) * 1.05
	_dice.seed = seed_v * 977
	if _args.has("origem"):
		f.vida["origem"] = String(_args.origem)
	w.fighters[f.id] = f
	_need(Mode.begin(w, f), "começou a carreira")
	_need(Am.on(w), "entrou no circuito")
	_need(w.offers.filter(func(o: Dictionary) -> bool: return int(o.fighter) == f.id).is_empty(), "sem proposta de profissional no amador")
	var pool: Array = Am.state(w).pool
	print("nível ", f.level(), " teto ", f.potential, " | rivais: ", pool.map(func(p: Dictionary) -> String: return "%s %s %d (%s)" % [p.reg, Am.live(p).short_name(), Am.live(p).level(), Am.record_text(Am.live(p))]))
	for ev: Dictionary in Am.calendar(w, f, w.week, w.week + 52):
		print("  ", GameWorld.fight_date_text(int(ev.week)), " ", Am.title(ev), " · ", ev.city, " ", ev.nation)
	var bodies: Array = []
	var goals := 0
	var fights := 0
	var won := 0
	var ends := {}
	for i in weeks:
		if not Am.on(w):
			break
		f = Mode.selected(w)
		if f.retired:
			break
		if Am.entry(w).is_empty():
			for ev: Dictionary in Am.calendar(w, f, w.week + 1, w.week + 9):
				if Am.enter(w, f, ev):
					if loud:
						print("s", w.week, " inscrição ", Am.title(ev), " em ", int(ev.week) - w.week, " sem · saldo ", roundi(Am.wallet(w, f)), " · quadro ", Rt.phase(w, f))
					break
		Rt.plan(w, f)
		Rt.sync(w, f)
		if Am.today(w):
			var c := Am.open_cup(w, f)
			_need((c.tree[0] as Array).size() * 2 == int(c.ev.n), "chave completa")
			var ids := {}
			for m: Array in c.tree[0]:
				ids[int(m[0])] = true
				ids[int(m[1])] = true
			_need(ids.size() == int(c.ev.n) and not ids.has(-1), "ninguém repetido na chave")
			var kg := float(c.kg)
			var out := Am.auto(w, f)
			_need(not out.is_empty(), "campeonato fechado")
			for x: Dictionary in out.fights:
				fights += 1
				won += int(x.won)
				goals += int(x.ok)
				ends[x.m] = int(ends.get(x.m, 0)) + 1
				_need(int(x.t) <= 180, "round de três minutos")
			bodies.append(c.body)
			print("s", w.week, " ", out.name, " lugar ", out.place, " pts ", out.pts, " rk ", out.rank0, "→", out.rank, " kg ", kg, " nv ", f.level(), " cond ", roundi(f.condition), " ", (out.fights as Array).map(func(x: Dictionary) -> String: return ("V" if x.won else "D") + " " + x.m + " R%d" % x.r + (" ★" if x.ok else "")), " lesão ", out.hurt, " olheiro ", Am.state(w).scout, " saldo ", roundi(Am.wallet(w, f)))
		_life(w, f)
		Career.advance_week(w, true)
	f = Mode.selected(w)
	var s := Am.state(w)
	print("cartel amador ", Am.record_text(f), " medalhas ", s.m, " nível ", f.level(), " lutas ", fights, " vitórias ", won, " metas ", goals, " fins ", ends)
	print("rk ", Am.table(w, f).slice(0, 6).map(func(r: Dictionary) -> String: return "%s %d" % [Am.who(w, f, int(r.id)).short_name(), int(r.pts)]))
	for b: Dictionary in bodies.slice(0, 8):
		print("  corpo ", "cabeça %.2f corpo %.2f perna %.2f corte %.2f inchaço %.2f gás %.2f" % [b.head, b.body, b.legs, b.cut, b.swell, b.gas])
	print("rivais mais vistos: ", (s.pool as Array).filter(func(p: Dictionary) -> bool: return int(p.met[0]) + int(p.met[1]) > 1).map(func(p: Dictionary) -> String: return "%s %d-%d nv %d" % [Am.live(p).short_name(), p.met[0], p.met[1], Am.live(p).level()]))
	# O save leva tudo.
	var again := GameWorld.from_dict(w.to_dict())
	_need(JSON.stringify(again.athlete.am.m) == JSON.stringify(s.m), "medalhas no save")
	_need(Am.live(again.athlete.am.pool[0]).first == Am.live(s.pool[0]).first, "rivais no save")
	print("tamanho do circuito no save: ", var_to_bytes(w.athlete.am).size() / 1024, " KB")
	print("técnico: ", Am.stage(w, f), " ", Am.coach_words(w, f))
	Am.turn_pro(w, f)
	_need(not Am.on(w), "assinou como profissional")
	print("propostas ", Mode.offers(w, f).size(), " vitrine ", f.vida.get("vitrine", 0.0), " ", Mode.offers(w, f).map(func(o: Dictionary) -> String: return "%s %s" % [w.fighter(int(o.opp)).short_name() if w.fighter(int(o.get("opp", -1))) != null else "?", str(o.get("purse", o.get("show", "")))]))
	for i in 40:
		f = Mode.selected(w)
		var os := Mode.offers(w, f)
		if not os.is_empty():
			Mode.book(w, os[0])
		_life(w, f)
		Career.advance_week(w, true)
	f = Mode.selected(w)
	if _args.has("vida"):
		for p: Dictionary in People.all(w):
			if (p.get("chat", []) as Array).is_empty():
				continue
			print("\n== %s · %s · vínculo %d%s" % [p.name, People.role_name(p), int(p.bond), " · saiu" if bool(p.get("gone", false)) else ""])
			for row: Dictionary in p.chat:
				print("  [%3d] %s%s" % [int(row.w) - int(w.athlete.start), "            EU: " if row.has("m") else "", Story.words(f, p, row)])
	print("histórias do amador: %d de %d · %s · andando %s" % [_told.size(), Novice.STORIES.size(), ", ".join(_told.keys()), Story.threads(w).map(func(x: Dictionary) -> String: return "%s/%s" % [x.id, x.s])])
	print("profissional ", f.record_text(), " turma no mundo: ", w.fighters.values().filter(func(x: Fighter) -> bool: return x.vida.has("amador") and x.id != f.id).map(func(x: Fighter) -> String: return "%s %s (rivalidade %d)" % [x.short_name(), x.record_text(), roundi(Rivalry.heat(w, f, x))]))
	print("RESULTADO: ", "ok" if _bad.is_empty() else str(_bad))
	quit(0 if _bad.is_empty() else 1)
