extends Node

const Season := preload("res://scripts/reality/sim/season.gd")
const Stage := preload("res://scripts/reality/stage.gd")
var checks := 0
var errors := 0


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", note)


func sample() -> RefCounted:
	var s := Season.new()
	s.create({"modo": "participante", "participantes": 12, "dias": 40, "clima_seed": 71}, 716, [], 0)
	s.now = 680.0
	s._weather_day(0)
	s._wx.forca = 0
	s._wx.nuvem = 0.03
	for h: RefCounted in s.cast:
		s._update(h)
		h.needs.fill(0.79)
	return s


func start(s: RefCounted, p: RefCounted, id: String, mins: float, opt := -1) -> void:
	s.do_activity(p, id, -1, opt)
	check(p.act.get("id") == id, "reservou " + id)
	if p.act.is_empty(): return
	p.act.ate = p.act.ini + mins
	s.now = p.act.ini
	p.trip = {}
	s._update(p)


func finish(s: RefCounted, p: RefCounted) -> void:
	if p.act.is_empty(): return
	s.now = p.act.ate
	s._update(p)
	s._end_act(p)
	s.space.leave(p)


func _ready() -> void:
	_sun()
	_exercise()
	_swim()
	_plan()
	_weather()
	_save()
	_autonomy()
	print("%d verificações, %d falhas" % [checks, errors])
	get_tree().quit(1 if errors else 0)


func _sun() -> void:
	var dose := []
	for covered in [false, true]:
		var s := sample()
		var p: RefCounted = s.cast[0]
		if covered:
			start(s, p, "protetor", 4.0)
			finish(s, p)
			check(p.thermal.spf == 1.0, "aplicou")
		start(s, p, "sol", 52.0)
		s.now += 11.0
		var first: Dictionary = s.climate.status(p)
		check(first.tan > 0 and first.burn > 0 and first.heat > 0.23, "mudança gradual")
		finish(s, p)
		dose.append(p.burn)
		check(p.habits.hoje.sol > 40.0, "tempo equivalente")
		check(p.burn > first.burn and p.thermal.heat > first.heat, "exposição acumulada")
		check(p.thermal.spf < 0.75, "reaplicação necessária")
	check(dose[0] > 4 * dose[1], "proteção altera a dose e não impede exposição")
	print("Sol sem/com filtro ", dose)


func _exercise() -> void:
	var values := []
	for pace in [0, 1, 2]:
		var s := sample()
		var p: RefCounted = s.cast[0]
		start(s, p, "esteira", 30.0, pace)
		s.now += 4.0
		var glance: Dictionary = s.climate.status(p)
		check(glance.exertion > 0.0 and glance.sweat > 0.0 and glance.flush > 0.0, "esforço gradual")
		check(p.sweat == 0 and p.thermal.exertion == 0, "ver não avança")
		finish(s, p)
		values.append([p.thermal.exertion, p.sweat, p.thermal.flush, p.needs[1], p.needs[3]])
		check(p.sweat > glance.sweat and p.thermal.exertion > glance.exertion, "suor e esforço crescentes")
		var before: float = p.thermal.heat
		var interest: float = s.climate.preference(p, "ducha")
		start(s, p, "ducha", 11)
		finish(s, p)
		check(p.sweat < 0.02 and p.thermal.wet > 0.98 and p.thermal.heat < before, "lavou o suor")
		check(s.climate.preference(p, "ducha") < interest, "perde a vontade de ducha")
	for i in 2:
		for j in 3: check(values[i][j] < values[i + 1][j], "intensidade " + str(j))
		check(values[i][3] > values[i + 1][3], "mais sede")
		check(values[i][4] > values[i + 1][4], "mais gasto de energia")
	print("Esforço, suor, rubor, hidratação, energia ", values)


func _swim() -> void:
	for opt in [0, 1, 2]:
		var s := sample()
		var p: RefCounted = s.cast[0]
		var stage := Stage.new()
		stage.setup(s)
		check(s.climate.blocked(p, "toalha") != "", "pele seca")
		s.do_activity(p, "nadar", -1, opt)
		var state := stage.state(p, {})
		check(state.wet == 0.0, "não molha no caminho")
		if p.act.is_empty(): check(false, "reservar piscina"); return
		s.now = p.act.ini + 5.0
		state = stage.state(p, {})
		check(state.pose == ("boiar" if opt == 0 else "nadar"), "pose escolhida")
		check(state.wet > 0.99 and state.wet_hair > 0.75, "molha na água")
		var initial: float = p.skills.natacao
		finish(s, p)
		check((p.skills.natacao > initial) == (opt != 0), "só nado desenvolve habilidade")
		check((p.habits.hoje.exercicio > 0) == (opt != 0), "boiar conta como descanso")
		if opt == 0:
			start(s, p, "toalha", 4.0)
			finish(s, p)
			check(p.thermal.wet < 0.14 and p.thermal.wet_hair < 0.4, "secagem por toalha")
		else:
			p.room = "S"
			s.now += 22.0
			var dry: Dictionary = s.climate.status(p)
			check(dry.wet < 0.4 and dry.wet_hair > dry.wet, "cabelo leva mais tempo")
			s.now += 340.0
			check(s.climate.status(p).wet_hair < 0.01, "seco após algumas horas")


func _plan() -> void:
	var s := sample()
	var p: RefCounted = s.cast[2]
	p.thermal.care = 1.0
	check(s.climate.prepare(p, "sol"), "protetor antes do sol")
	finish(s, p)
	check(s.climate.resume(p) and p.act.get("id") == "sol", "retoma o objetivo")
	finish(s, p)
	check(not s.climate.resume(p), "plano consumido")
	p.drunk = 0.41
	check(s.climate.blocked(p, "nadar") != "", "piscina aguarda efeito da bebida")
	p.drunk = 0.0
	check(s.climate.blocked(p, "nadar") == "", "recuperação")
	var q: RefCounted = s.cast[3]
	q.traits.empatia = 0.98
	p.room = "M"
	q.room = "M"
	q.loc = p.loc + Vector3.RIGHT * 4.0
	p.thermal.heat = 0.82
	p.thermal.next_help = -1.0
	s.climate._care(p)
	check(q.goals.is_empty(), "distância oculta desconforto")
	q.loc = p.loc + Vector3.RIGHT
	s.climate._care(p)
	check(not q.goals.is_empty() and q.goals[0].inter == "aconselhar", "testemunha próxima se preocupa")


func _weather() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	var full: float = s.climate.sun()
	var warm: float = s.climate.air()
	var appeal: float = s.climate.pool_appeal(p, s.weather())
	s._wx.merge({"nuvem": 0.96, "forca": 1.0, "ini": 500.0, "fim": 1200.0}, true)
	check(s.climate.pool_appeal(p, s.weather()) < appeal, "a tarde de sol convida para a piscina")
	check(s.climate.sun() < full and s.climate.air() < warm, "chuva reduz calor e radiação")
	check(s.climate.blocked(p, "sol") != "" and s.climate.blocked(p, "nadar") != "", "chuva")
	p.room = "G"
	s.now += 11.0
	check(s.climate.status(p).wet > 0.75, "chuva molha fora")
	s.now = 1350.0
	check(s.climate.sun() == 0, "noite")


func _save() -> void:
	var s := sample()
	var p: RefCounted = s.cast[0]
	start(s, p, "treinar", 40, 2)
	s.now += 13.0
	var stage := Stage.new()
	stage.setup(s)
	var before := stage.state(p, {})
	var snap: Dictionary = s.to_dict()
	var old: Dictionary = snap.duplicate(true)
	old.cast[0].erase("thermal")
	var legacy := Season.new()
	legacy.from_dict(old)
	check(not legacy.cast[0].thermal.is_empty(), "migra sem clima")
	var r := Season.new()
	var file := "user://clima-%d.save" % OS.get_process_id()
	check(s.save_file(file) and r.load_file(file), "persistência")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var peer: RefCounted = r.cast[0]
	var after: Dictionary = r.climate.status(peer)
	for key: String in ["wet", "wet_hair", "heat", "sweat", "exertion", "flush", "tan", "burn", "spf"]:
		check(absf(before[key] - after[key]) < 0.00002, "preservou " + key)
	for i in 120:
		s.now += 0.15
		stage.state(p, {})
	finish(s, p)
	finish(r, peer)
	check(absf(p.sweat - peer.sweat) < 0.00002 and s.rng.state == r.rng.state, "olhar não muda decisões")
	print("Depois de recarregar   ", after.heat, "  ", after.exertion, "  ", after.sweat)


func _autonomy() -> void:
	var s := Season.new()
	s.create({"modo": "espectador", "participantes": 12, "dias": 40}, 716)
	s.run_until(42 * 1440)
	for k: String in ["nadou", "boiou", "sentiu_calor", "protetor", "seguiu_plano_sol", "toalha", "notou_cansaco"]:
		print(k, "  ", s.freq.get(k, 0))
	check(s.finished, "chegou à final")
	check(s.freq.get("protetor", 0) > 0 and s.freq.get("toalha", 0) > 0 and s.freq.get("seguiu_plano_sol", 0) > 0, "autonomia e retomada")
