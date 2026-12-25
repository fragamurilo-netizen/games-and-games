extends Node
## Onde o tempo da simulação vai: chama as peças soltas num dia típico e mede.
const Season = preload("res://scripts/reality/sim/season.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")


func t(nome: String, n: int, f: Callable) -> void:
	var a := Time.get_ticks_usec()
	for i in n:
		f.call()
	print("%-22s %8.1f us" % [nome, float(Time.get_ticks_usec() - a) / n])


func _ready() -> void:
	var s := Season.new()
	s.create({}, 3)
	var a0 := Time.get_ticks_msec()
	s.run_until(1440.0 * 10 + 900)
	print("10 dias: %d ms, %d decisões, %d conversas, vagas %d" % [Time.get_ticks_msec() - a0, s.stats["dec"], s.stats["conv"], s.space.slots.size()])
	if "_pf" in s: print("ms por tipo ", s._pf.map(func(x: int) -> int: return x / 1000), s._pn)
	var p: RefCounted = s.cast[s.inside[3]]
	var q: RefCounted = s.cast[s.inside[5]]
	t("best_activity", 300, func() -> void: s.best_activity(p))
	t("pick_target", 300, func() -> void: s.social.pick_target(p))
	t("context", 300, func() -> void: s.social.context(p, q))
	var c: Dictionary = s.social.context(p, q)
	t("vec", 300, func() -> void: s.social.vec(p, q, c))
	t("best_interaction", 200, func() -> void: s.social.best_interaction(p))
	t("interpret", 300, func() -> void: s.social.interpret(p, q, Defs.db().inter_by["papo"], c))
	t("free_slot conversar", 300, func() -> void: s.space.free_slot("conversar", p.loc, s.rng))
	t("stand_near", 300, func() -> void: s.space.stand_near(p.loc, 0.95, 0.4))
	t("news_for", 300, func() -> void: s.social.news_for(p, q))
	t("foe", 300, func() -> void: s.social.foe(p, 1))
	t("crowd", 300, func() -> void: s.crowd("S"))
	t("_update", 300, func() -> void:
		p.last_upd -= 10
		s._update(p))
	t("episode", 5, func() -> void: s.audience.episode(s.events.slice(-250)))
	t("compress", 20, func() -> void: s.social.compress(p))
	t("night", 20, func() -> void: s.social.night(p))
	t("daily", 20, func() -> void: s.strat.daily(p))
	t("intent", 50, func() -> void: s.strat.intent(p))
	t("story", 5, func() -> void: s.story.day_end([]))
	print("know ", s.cast.map(func(x: RefCounted) -> int: return x.know.size()), " infos ", s.infos.size())
	get_tree().quit()
