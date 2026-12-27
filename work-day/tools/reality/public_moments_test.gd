extends Node

const Season := preload("res://scripts/reality/sim/season.gd")
const Moments := preload("res://scripts/reality/sim/public_moments.gd")
const Stage := preload("res://scripts/reality/stage.gd")
var errors := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", what)


func _ready() -> void:
	var s := Season.new()
	s.create({"participantes": 12, "dias": 40, "adulto": true, "gravura": true}, 933)
	s.text_on = true
	s.now = 750
	s._weather_day(0)
	s._wx.forca = 0
	var p: RefCounted = s.cast[0]
	for id: String in ["banho", "ducha", "piscina_borda"]:
		s.flags.erase("solo_deque")
		p.habits.erase("solo_deque")
		s.do_activity(p, id)
		s.now = p.act.ate
		p.trip = {}
		var stage := Stage.new()
		stage.setup(s)
		s.now = lerpf(p.act.ini, p.act.ate, 0.5)
		check(stage.state(p, {}).get("gravura", false) == (id == "banho"), "sem gravura na área pública")
		s.now = p.act.ate
		var n := s.events.size()
		p.act.dupla = 1
		check(Moments.report(s, p, p.act, 1.0).is_empty(), "sem dupla")
		p.act.erase("dupla")
		p.act.privado = true
		check(Moments.report(s, p, p.act, 1.0).is_empty(), "sem ato privado")
		p.act.erase("privado")
		check(Moments.report(s, p, p.act, 0.42).is_empty(), "sem interrupção")
		print(id, " ", p.room, " ", s.space.slots[p.slot].recipe)
		s._end_act(p)
		if id == "banho":
			check(s.events.size() == n, "banho reservado")
			continue
		check(s.events.size() == n + 1, "evento de " + id)
		if s.events.size() == n: continue
		var e: Dictionary = s.events.back()
		check(e.tipo == "rotina_publica" and e.d.cena == id and e.quem == [0] and not e.privado, "fato solo")
		check(Moments.opinion(e, "analista", p.apelido, 0) != Moments.opinion(e, "fa", p.apelido, 0), "opiniões divergentes")
		var prev: float = s.audience.seen[0]
		s.audience.episode([e])
		check(s.audience.seen[0] > prev and not s.audience.feed.is_empty(), "audiência e feed")
		check(s.audience.feed.any(func(m: Dictionary) -> bool: return m.ev == e.id and m.txt.contains(p.apelido)), "post da cena")
	s.party = "pista"
	s.party_def = {"ato": 1}
	p.emo.fill(0.0)
	p.needs.fill(0.9)
	p.fatigue = 0.1
	p.thermal.heat = 0.2
	p.thermal.exertion = 0.0
	for key: String in ["extroversao", "risco", "autoconfianca", "humor"]: p.traits[key] = 0.95
	var hits := 0
	var first := {}
	for i in 100:
		s.now = 1270 + i
		s.do_activity(p, "dancar")
		if p.act.has("dance"):
			hits += 1
			first = p.act
	print("Dança em ", hits, "/100 rodadas de alta ousadia")
	check(hits > 8 and hits < 48, "ocasional")
	if not first.is_empty():
		p.act = first
		s.now = p.act.ini + 0.15
		p.trip = {}
		var stage := Stage.new()
		stage.setup(s)
		check(stage.state(p, {}).get("dance") == "balanco", "pose")
		s.cfg.adulto = false
		check(not stage.state(p, {}).has("dance"), "opção desligada")
		s.cfg.adulto = true
		p.drunk = 0.4
		check(not stage.state(p, {}).has("dance"), "sobriedade")
		p.drunk = 0
		p.act.dupla = 1
		check(not Moments.solo(s, p, p.act), "não em dupla")
		p.act.erase("dupla")
		var copy := Season.new()
		copy.from_dict(s.to_dict())
		check(copy.cast[0].act.get("dance") == "balanco", "persistência")
	print(checks, " verificações, ", errors, " falhas")
	get_tree().quit(1 if errors else 0)
