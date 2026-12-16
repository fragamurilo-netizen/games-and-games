class_name Weather
extends Node
## Clima do dia (cap. 12.4 e 22): sol, nublado, chuva ou temporal, trocando de tantas em tantas
## horas de jogo. O vento decide o mar (`Ocean.blend_to`, sem salto nas ondas) e a chuva molha o
## chão e as roupas (`cv_wet`). Ressaca é um evento raro à parte: swell de uma tempestade longe,
## que deixa o mar bravo por um ou dois dias mesmo com sol.
##
## Dados em `data/weather.json`. Acesso por `Weather.current`.

signal changed(state: String, sea: String)

static var current: Weather

var cfg: Dictionary = {}
var state := "sol"
var wind := 4.0                 # m/s agora
var wind_target := 4.0
var rain := 0.0                 # 0..1 agora
var rain_target := 0.0
var wet := 0.0                  # chão molhado (demora a secar)
var sea := "normal"
var swell_until := -1.0         # minuto de jogo em que a ressaca acaba
var next_change := 0.0
var rng := RandomNumberGenerator.new()


static func build(parent: Node, seed_: int) -> Weather:
	var w := Weather.new()
	w.name = "Clima"
	w.rng.seed = seed_
	parent.add_child(w)
	w.setup()
	return w


func setup() -> void:
	current = self
	var f := FileAccess.open("res://data/weather.json", FileAccess.READ)
	if f:
		var v: Variant = JSON.parse_string(f.get_as_text())
		if v is Dictionary:
			cfg = v
	_enter(str(cfg.get("inicial", "sol")))
	wind = wind_target
	rain = rain_target
	sea = _sea_for(wind)
	if Ocean.current:
		Ocean.current.set_condition(sea)


func state_name() -> String:
	return str((cfg.get("estados", {}).get(state, {}) as Dictionary).get("nome", state))


func label() -> String:
	## Texto curto para a HUD: "Sol", "Chuva · ressaca".
	var s := state_name()
	if is_swell_event():
		s += " · ressaca"
	return s


func is_swell_event() -> bool:
	return swell_until > Clock.minutes


func force(st: String, swell_hours := 0.0) -> void:
	## Para testes e eventos de história: troca já (o mar ainda faz a transição).
	_enter(st)
	wind = wind_target
	rain = rain_target
	swell_until = Clock.minutes + swell_hours * 60.0 if swell_hours > 0.0 else -1.0
	_update_sea()


func _enter(st: String) -> void:
	var defs: Dictionary = cfg.get("estados", {})
	if not defs.has(st):
		st = "sol"
	state = st
	var d: Dictionary = defs.get(st, {})
	var wr: Array = d.get("vento", [3.0, 6.0])
	wind_target = rng.randf_range(float(wr[0]), float(wr[1]))
	rain_target = float(d.get("chuva", 0.0))
	var hr: Array = cfg.get("troca_horas", [3.0, 8.0])
	next_change = Clock.minutes + rng.randf_range(float(hr[0]), float(hr[1])) * 60.0


func _roll() -> void:
	## Próximo tempo: sorteio pelo peso, puxado para os vizinhos (o sol não vira temporal de golpe).
	var order := ["sol", "nublado", "chuva", "temporal"]
	var here := order.find(state)
	var defs: Dictionary = cfg.get("estados", {})
	var tot := 0.0
	var ws: Array = []
	for i in order.size():
		var wgt := float((defs.get(order[i], {}) as Dictionary).get("peso", 1.0))
		wgt *= 1.0 if absi(i - here) <= 1 else 0.15
		ws.append(wgt)
		tot += wgt
	var r := rng.randf() * tot
	var pick: String = order[0]
	for i in order.size():
		r -= float(ws[i])
		if r <= 0.0:
			pick = order[i]
			break
	_enter(pick)
	var rs: Dictionary = cfg.get("ressaca", {})
	if not is_swell_event() and rng.randf() < float(rs.get("chance_por_troca", 0.05)):
		var hr: Array = rs.get("horas", [12.0, 36.0])
		swell_until = Clock.minutes + rng.randf_range(float(hr[0]), float(hr[1])) * 60.0


func _sea_for(w: float) -> String:
	var out := "normal"
	for pair: Array in cfg.get("mar_por_vento", []):
		if w >= float(pair[0]):
			out = str(pair[1])
	if is_swell_event():
		out = "ressaca"
	return out


func _update_sea() -> void:
	var s := _sea_for(wind)
	if s == sea:
		return
	sea = s
	if Ocean.current:
		Ocean.current.blend_to(sea, float(cfg.get("transicao_mar_s", 90.0)))
	changed.emit(state, sea)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if Clock.minutes >= next_change:
		var before := state
		_roll()
		if state != before:
			changed.emit(state, sea)
	# vento e chuva chegam aos poucos (segundos reais)
	wind = move_toward(wind, wind_target, delta * 0.08)
	rain = move_toward(rain, rain_target, delta * 0.02)
	# chão: molha rápido, seca devagar
	if rain > wet:
		wet = move_toward(wet, rain, delta * 0.05)
	else:
		wet = move_toward(wet, rain, delta / maxf(float(cfg.get("secar_chao_s", 240.0)), 1.0))
	RenderingServer.global_shader_parameter_set("cv_wet", wet)
	_update_sea()
