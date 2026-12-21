extends RefCounted
## Metas do dia: três objetivos curtos (negócio, equipe e zoeira), cada um vale uma estrela e um
## prêmio na hora. Os contadores vêm da zoeira, das conversas e da produção. Números em metas.json.

signal changed
signal completed(goal: Dictionary)

const TALK := ["elogiar", "conversar", "perguntar_vida", "perguntar", "motivar", "ouvir", "cobrar", "bronca", "dar_folga", "mandar_trabalhar", "mandar_cafe"]

var data: Dictionary = DB._read("metas.json", {})
var goals: Array[Dictionary] = []      # {id, texto, conta|fim, n, feito, ok, perdido}
var stars_total := 0
var streak := 0                        # dias seguidos com as três
var _talked: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref() if _office != null else null


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("metas|" + str(s.rng.seed))
	s.free.performed.connect(_on_free)


func new_day() -> void:
	goals.clear()
	_talked.clear()
	# As primeiras metas ensinam os três lados do jogo.
	var opening := {"negocio": "pontos", "equipe": "conversas", "zoeira": "mira"}
	for kind: String in ["negocio", "equipe", "zoeira"]:
		var pool: Array = data.metas.filter(func(m: Dictionary) -> bool: return m.tipo == kind)
		var m: Dictionary = pool[_rng.randi() % pool.size()]
		if sim.day == 1:
			m = pool.filter(func(x: Dictionary) -> bool: return x.id == opening[kind])[0]
		var n := 1
		if m.has("n"):
			n = _rng.randi_range(int(m.n[0]), int(m.n[1])) if sim.day > 1 else int(m.n[0])
		goals.append({"id": m.id, "tipo": kind, "texto": str(m.texto).format({"n": n}), "conta": m.get("conta", ""), "fim": m.get("fim", ""),
			"min": float(m.get("min", -INF)), "max": float(m.get("max", INF)), "maximo": m.get("maximo", false), "n": n, "feito": 0.0, "ok": false})
	changed.emit()


func stars() -> int:
	return goals.filter(func(g: Dictionary) -> bool: return g.ok).size()


## Soma (ou guarda o maior valor) no contador das metas do dia.
func count(key: String, amount := 1.0) -> void:
	for g: Dictionary in goals:
		if g.conta != key or g.ok or amount <= 0.0:
			continue
		g.feito = maxf(g.feito, amount) if g.maximo else g.feito + amount
		if g.feito >= g.n:
			_complete(g)
		elif key != "pontos":
			changed.emit()


## Uma conversa ou ordem da chefia com alguém.
func talked(who: String, action: String) -> void:
	count(action)
	if not _talked.has(who):
		_talked[who] = true
		count("pessoas")


func _on_free(id: String, tally: Dictionary) -> void:
	count("riu", tally.get("riu", 0))
	count("dancou", tally.get("dancou", 0))
	count("revidou", tally.get("revidou", 0))
	count("combo", sim.free.combo)
	if id == "guerra":
		count("guerra")
	if tally.get("acertou", 0):
		if sim.free.actions[id].has("objeto"):
			count("arremesso")
		if id == "toca_aqui" and tally.irritou > 0:
			return
		count(id)


func _complete(g: Dictionary) -> void:
	g.ok = true
	stars_total += 1
	_reward(data.premio)
	for e: Employee in sim.active_staff():
		e.add("humor", float(data.premio.moral))
	sim._feed("Meta cumprida: %s. Bônus de R$ %s." % [g.texto, OfficeSim._money(data.premio.dinheiro)], "bom")
	completed.emit(g)
	if stars() == goals.size():
		streak += 1
		_reward(data.completo)
		sim._feed("%s Bônus de R$ %s." % [data.completo.texto, OfficeSim._money(data.completo.dinheiro)], "bom")
	changed.emit()


func _reward(prize: Dictionary) -> void:
	sim.money += float(prize.dinheiro)
	sim.report.receita += float(prize.dinheiro)
	sim.reputacao = clampf(sim.reputacao + float(prize.reputacao), 0.0, 100.0)


## Confere as metas que só fecham com o expediente. Chamar com o relatório pronto.
func close_day(report: Dictionary) -> void:
	for g: Dictionary in goals:
		if g.fim == "" or g.ok or not report.has(g.fim):
			continue
		var raw: Variant = report[g.fim]
		var value := float(raw.size()) if raw is Array else float(raw)
		if value >= g.min and value <= g.max:
			_complete(g)
	if stars() < goals.size():
		streak = 0
	report["metas"] = goals.duplicate(true)
	report["estrelas"] = stars()
	report["dinheiro"] = sim.money


func to_save() -> Dictionary:
	return {"goals": goals.map(func(g: Dictionary) -> Dictionary: return {"id": g.id, "n": g.n, "feito": g.feito, "ok": g.ok}),
		"stars": stars_total, "streak": streak, "rng": str(_rng.state)}


func from_save(d: Dictionary) -> void:
	stars_total = int(d.get("stars", 0))
	streak = int(d.get("streak", 0))
	_rng.state = str(d.get("rng", "1")).to_int()
	var saved: Array = d.get("goals", [])
	if saved.size() != 3:
		return
	var fresh: Array[Dictionary] = []
	for row: Dictionary in saved:
		for m: Dictionary in data.metas:
			if m.id == row.id:
				fresh.append({"id": m.id, "tipo": m.tipo, "texto": str(m.texto).format({"n": int(row.n)}), "conta": m.get("conta", ""), "fim": m.get("fim", ""),
					"min": float(m.get("min", -INF)), "max": float(m.get("max", INF)), "maximo": m.get("maximo", false), "n": int(row.n), "feito": float(row.feito), "ok": bool(row.ok)})
	if fresh.size() == 3:
		goals = fresh
	changed.emit()
