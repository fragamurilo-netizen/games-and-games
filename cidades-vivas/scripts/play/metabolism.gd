extends RefCounted
## Calcula o metabolismo do protagonista com o relógio do jogo. O balanço do dia
## afeta o peso na virada da data. Deslocamentos grandes (táxi, viagem) não somam passos.

const Fitness := preload("res://scripts/play/conditioning.gd")
var player: Player
var body: Dictionary
var portions: Dictionary
var cfg: Dictionary
var _food: Dictionary
var _energy: Dictionary
var _pos: Vector3


func setup(p: Player, config: Dictionary) -> void:
	player = p
	cfg = config
	_food = DB.need("fome")
	_energy = DB.need("energia")


func restore(data: Dictionary) -> void:
	_pos = player.global_position
	var c: Dictionary = cfg.corpo
	body = {"saciedade": c.saciedade, "hidratacao": c.hidratacao, "energia": c.energia,
		"metros": 0.0, "kcal": 0, "gasto": 0.0, "sono": 0.0, "dia": Clock.day(),
		"peso": float(player.looks.get("peso_kg", 74.0)), "treino": 0.0}
	body.merge(Fitness.initial(player.looks, cfg.academia))
	body.merge(data.get("corpo", {}).duplicate(true), true)
	if data.has("corpo"):
		_sync_shape()
	portions = data.get("porcoes", {}).duplicate()


func update(mins: float) -> bool:
	var before := needs_factor()
	var old_strength := float(body.forca)
	var old_mass := float(body.peso)
	var sleeping := player.mode == Player.SLEEP
	# Distribui o sono e o gasto basal pelos dois dias se atravessou a meia-noite.
	var start := Clock.minutes - mins
	while int(body.dia) < Clock.day():
		var midnight := float(int(body.dia) + 1) * 1440.0
		_rest(maxf(0.0, midnight - start), sleeping)
		_end_day()
		start = midnight
	_rest(Clock.minutes - start, sleeping)
	var v := player.global_position - _pos
	_pos = player.global_position
	var meters := Vector2(v.x, v.z).length()
	if meters < 6.0 and meters > 0.01:
		_exercise(meters)
	if old_strength != body.forca or old_mass != body.peso:
		_sync_shape()
	return before >= 1.0 and needs_factor() < 1.0


func _sync_shape() -> void:
	if Fitness.apply(body, player.looks) and player.has_method("refresh_body"):
		player.call_deferred("refresh_body")


func _rest(mins: float, sleeping: bool) -> void:
	var c: Dictionary = cfg.corpo
	var hours := mins / 60.0
	var base := float(body.peso) * float(c.kcal_kg_hora)
	var age_factor := clampf(1.0 - (player.age - 30.0) * 0.0025, 0.85, 1.04)
	body.gasto += hours * base * age_factor * (0.9 if sleeping else 1.0)
	var rate := -float(_energy.decai)
	if sleeping:
		body.sono += mins
		Fitness.recover(body, cfg.academia, mins)
		rate = float(c.descanso_hora)
	elif player.mode == Player.USE and player.anim.pose.begins_with("sentado"):
		rate = float(c.pausa_hora)
	body.saciedade = maxf(0.0, float(body.saciedade) - hours * float(_food.decai) * (float(_food.sono) if sleeping else 1.0))
	body.hidratacao = maxf(0.0, float(body.hidratacao) - hours * float(c.sede_hora) * (0.4 if sleeping else 1.0))
	body.energia = clampf(float(body.energia) + hours * rate, 0.0, 1.0)


func _exercise(meters: float) -> void:
	var effort := 0.0
	if player.mode == Player.FOOT:
		if player.swim.state >= Swimmer.SWIM:
			effort = 2.3
		else:
			body.metros += meters
			effort = 1.0 if player._speed > Player.WALK else 0.55
	elif player.mode == Player.DRIVE and player.vehicle and player.vehicle.ride is BikeRide:
		effort = 0.28
	if effort == 0.0:
		return
	var spent := float(body.peso) * effort * meters / 1000.0
	exert(spent, 0.25 if effort == 0.55 else 1.0)


func exert(spent: float, aerobic := 1.0) -> void:
	body.gasto += spent
	body.treino += spent
	body.cardio = float(body.get("cardio", 0.0)) + spent * aerobic
	body.hidratacao = maxf(0.0, float(body.hidratacao) - spent * float(cfg.corpo.sede_kcal))
	body.energia = maxf(0.0, float(body.energia) - spent * float(cfg.corpo.cansaco_kcal))


func _end_day() -> void:
	var delta := (float(body.kcal) - float(body.gasto)) / float(cfg.corpo.kcal_kg)
	var limit := float(cfg.corpo.max_kg_semana) / 7.0
	var height := float(player.looks.get("altura", 1.75))
	var kg := float(body.peso)
	# O criador permite combinações além do intervalo de metabolismo. Ao
	# importá-las também vale o limite semanal, sem salto no primeiro dia.
	body.peso = clampf(kg + clampf(delta, -limit, limit), minf(kg, 16.0 * height * height), maxf(kg, 48.0 * height * height))
	Fitness.close_day(body, cfg.academia)
	body.dia = int(body.dia) + 1
	for key in ["metros", "kcal", "gasto", "treino", "sono"]:
		body[key] = 0


func run_factor() -> float:
	return needs_factor() * (1.0 + (float(body.get("folego", 0.35)) - 0.35) * 0.22)


func needs_factor() -> float:
	var level := minf(body.saciedade, minf(body.energia, body.hidratacao))
	return lerpf(float(cfg.corpo.corrida_min), 1.0, clampf(level / float(cfg.corpo.alerta), 0.0, 1.0))


func snack() -> String:
	# Usa primeiro o alimento que melhor atende à necessidade do momento.
	var best := ""
	var score := 0.0
	for id: String in player.bag:
		if not cfg.alimentos.has(id) or not DB.items.has(id):
			continue
		var food: Dictionary = DB.items[id]
		var gain := minf(1.0 - float(body.saciedade), float(food.get("fome", 0.0)))
		gain += minf(1.0 - float(body.hidratacao), float(cfg.alimentos[id].agua))
		gain += minf(1.0 - float(body.energia), float(food.get("energia", 0.0)))
		if gain > score:
			best = id
			score = gain
	return best


func eat(id: String, water := 0.0) -> void:
	var food: Dictionary = DB.items[id]
	var stats: Dictionary = cfg.alimentos[id]
	body.saciedade = minf(1.0, float(body.saciedade) + float(food.get("fome", 0.0)))
	body.energia = minf(1.0, float(body.energia) + float(food.get("energia", 0.0)))
	body.hidratacao = minf(1.0, float(body.hidratacao) + float(stats.agua) + water)
	body.kcal += int(stats.kcal)
	body.proteina = int(body.get("proteina", 0)) + int(stats.get("proteina", 0))


func consume() -> String:
	var id := snack()
	if id == "":
		return "Nenhum alimento disponível ou necessário."
	var left := int(portions.get(id, cfg.alimentos[id].get("porcoes", 1))) - 1
	if left > 0:
		portions[id] = left
	else:
		portions.erase(id)
		player.bag.erase(id)
	eat(id)
	return "%s  ·  %d kcal" % [DB.items[id].nome, cfg.alimentos[id].kcal]


func summary() -> String:
	var servings := 0
	var seen := {}
	for id: String in player.bag:
		if cfg.alimentos.has(id):
			var full := int(cfg.alimentos[id].get("porcoes", 1))
			servings += full if seen.has(id) else int(portions.get(id, full))
			seen[id] = true
	var tip := "Compre no balcão ou peça pelo Rango." if servings == 0 else "Porções na bolsa  ·  %d" % servings
	if float(body.energia) < float(cfg.corpo.alerta):
		tip = "Descanse num banco ou durma em casa ou no hotel."
	var steps := floori(float(body.metros) / float(cfg.corpo.passo_m))
	return "\n".join([
		"Vida  %d%%     Energia  %d%%" % [roundi(player.health), roundi(float(body.energia) * 100.0)],
		"Saciedade  %d%%     Hidratação  %d%%" % [roundi(float(body.saciedade) * 100.0), roundi(float(body.hidratacao) * 100.0)],
		"", "Hoje  ·  %.1f kg  ·  %.1f h de sono" % [body.peso, float(body.sono) / 60.0],
		"Passos  %d  ·  Exercício  %d kcal" % [steps, roundi(body.treino)],
		"%d kcal ingeridas  ·  %d gastas" % [body.kcal, roundi(body.gasto)],
		"Proteína  %d g  ·  Força %d  ·  Fôlego %d" % [body.proteina, roundi(body.forca * 100), roundi(body.folego * 100)], "", tip])
