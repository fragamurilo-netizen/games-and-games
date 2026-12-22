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
var puddles := 0.0              # volume acumulado nas depressões, distinto da umidade
var gust_wind := 4.0            # brisa média mais rajadas locais, em m/s
var wind_dir := Vector2(-0.342, -0.94)
var agitation := 0.0             # cristas e vento na superfície das águas
var _gust_time := 0.0
var _wind_phase := 0.0
var _detail := 2.0
var sea := "normal"
var fog := 0.0                  # neblina agora, 0..1 (à parte do tempo: manhã úmida e calma)
var fog_target := 0.0
var fog_vis := 250.0            # visibilidade em metros com a neblina no máximo
var last_rain_min := -99999.0   # minuto de jogo da última chuva (neblina gosta de chão úmido)
var _fog_day := -1
var swell_until := -1.0         # minuto de jogo em que a ressaca acaba
var next_change := 0.0
var rng := RandomNumberGenerator.new()
var regional := preload("res://scripts/world/regional_weather.gd").new()
var local_weather: Dictionary
var _front := "sol"
var _front_wind := 4.0
var _force_weather := false
var _forecast_timer := 0.0
var _local_minute := -100.0
var _last_point := Vector2.ZERO
var _morning_draw := 1.0
var _morning_base := 0.0
var _fog_set := false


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
	var map := get_parent().get("costa") as CostaVerde if get_parent() else null
	var cities: Array = map.data.meta.get("cidades", []) if map else []
	regional.setup(cfg.regional, cities, rng.seed)
	_enter(str(cfg.get("inicial", "sol")))
	_read_station(_position())
	wind = wind_target
	rain = rain_target
	if Ocean.current:
		wind_dir = Ocean.current.wind_dir
	sea = _sea_for(wind)
	if Ocean.current:
		Ocean.current.set_condition(sea)
	_update_gusts(0.0)
	_publish()


func _exit_tree() -> void:
	if current == self:
		current = null
		RenderingServer.global_shader_parameter_set("cv_wet", 0.0)
		RenderingServer.global_shader_parameter_set("cv_wind", 3.0)
		RenderingServer.global_shader_parameter_set("cv_weather", Vector4(0, 0, 2, 0))
		RenderingServer.global_shader_parameter_set("cv_breeze", Vector4(-0.342, -0.94, 0, 0))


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


func force_fog(amount: float, vis := 150.0) -> void:
	## Para testes e fotos: neblina já, sem esperar a madrugada.
	_fog_set = true
	fog = amount
	fog_target = amount
	fog_vis = vis
	_fog_day = Clock.day()


func visibility_m() -> float:
	## Quanto se enxerga agora (neblina e chuva somadas). Céu limpo: dezenas de km.
	var v := 40000.0
	if fog > 0.001:
		v = minf(v, lerpf(6000.0, fog_vis, fog))
	if rain > 0.01:
		v = minf(v, lerpf(20000.0, 900.0, rain))
	return v


func _fog_step(delta: float) -> void:
	## Neblina da manhã: decidida uma vez por dia, às 4 h; cresce até o nascer e o sol a queima.
	var nb: Dictionary = cfg.get("neblina", {})
	var h := Clock.hour_f()
	var d := Clock.day()
	var se: Array = nb.get("some_entre", [8.0, 10.5])
	# Também ao acordar depois das 5 h ou avançar o relógio durante uma viagem.
	if h >= 4.0 and h < float(se[1]) and _fog_day != d:
		_fog_day = d
		_fog_set = false
		_morning_base = float(nb.get("chance", 0.15))
		if Clock.minutes - last_rain_min < 18.0 * 60.0:
			_morning_base = float(nb.get("chance_apos_chuva", 0.55))
		var weather_seed := absi(hash([regional.seed_id, d, "nevoa"]))
		_morning_draw = float(weather_seed % 1000) * 0.001
		var vr: Array = nb.get("visibilidade_m", [70.0, 400.0])
		fog_vis = lerpf(float(vr[0]), float(vr[1]), float(weather_seed / 1000 % 1000) * 0.001)
	if not _fog_set:
		var chance := _morning_base + float(local_weather.nevoa)
		var calm := wind < float(nb.get("vento_max", 5.5)) + float(local_weather.nevoa) * 2.0
		var mist := h >= 4.0 and _fog_day == d and _morning_draw < chance and calm and rain < 0.3
		fog_target = 1.0 - smoothstep(float(se[0]), float(se[1]), h) if mist else 0.0
	elif h >= float(se[0]) and h < 20.0:
		fog_target = minf(fog_target, 1.0 - smoothstep(float(se[0]), float(se[1]), h))
	if wind > float(nb.get("vento_max", 5.5)) * 1.6:
		fog_target = 0.0
	fog = move_toward(fog, fog_target, delta * 0.01)


func force(st: String, swell_hours := 0.0) -> void:
	## Para testes e eventos de história: troca já (o mar ainda faz a transição).
	_enter(st)
	_force_weather = true
	_read_station(_position())
	wind = wind_target
	rain = rain_target
	swell_until = Clock.minutes + swell_hours * 60.0 if swell_hours > 0.0 else -1.0
	_update_sea()
	_update_gusts(0.0)
	_publish()


func force_stable(st: String, swell_hours := 0.0) -> void:
	## Para ferramentas de foto: inclui poças, mar e nuvens já estabilizados.
	## A simulação normal usa as transições graduais de step().
	force(st, swell_hours)
	wet = rain
	puddles = _water_target()
	force_fog(0.0)
	if Ocean.current:
		Ocean.current.set_condition(sea)
		Ocean.current._squall = agitation
		Ocean.current.mat_near.set_shader_parameter("squall", agitation)
	if Atmosphere.current:
		var at := Atmosphere.current
		at.cloud = at._target_cloud()
		at._slow_t = 0.0
		at._lut_t = 0.0
	_publish()


func _enter(st: String) -> void:
	var defs: Dictionary = cfg.get("estados", {})
	if not defs.has(st):
		st = "sol"
	_front = st
	state = st
	var d: Dictionary = defs.get(st, {})
	var wr: Array = d.get("vento", [3.0, 6.0])
	wind_target = rng.randf_range(float(wr[0]), float(wr[1]))
	_front_wind = wind_target
	rain_target = float(d.get("chuva", 0.0))
	var hr: Array = cfg.get("troca_horas", [3.0, 8.0])
	next_change = Clock.minutes + rng.randf_range(float(hr[0]), float(hr[1])) * 60.0


func _next_state(draw: float) -> String:
	## Próximo tempo: sorteio pelo peso, puxado para os vizinhos (o sol não vira temporal de golpe).
	var order: Array = cfg.get("ordem", ["sol", "nublado", "chuva", "temporal"])
	var here := order.find(_front)
	var defs: Dictionary = cfg.get("estados", {})
	var tot := 0.0
	var ws: Array = []
	for i in order.size():
		var wgt := float((defs.get(order[i], {}) as Dictionary).get("peso", 1.0))
		wgt *= 1.0 if absi(i - here) <= 1 else 0.15
		ws.append(wgt)
		tot += wgt
	var r := draw * tot
	var pick: String = order[0]
	for i in order.size():
		r -= float(ws[i])
		if r <= 0.0:
			pick = order[i]
			break
	return pick


func _roll() -> void:
	_force_weather = false
	_enter(_next_state(rng.randf()))
	var rs: Dictionary = cfg.get("ressaca", {})
	if not is_swell_event() and rng.randf() < float(rs.get("chance_por_troca", 0.05)):
		var hr: Array = rs.get("horas", [12.0, 36.0])
		swell_until = Clock.minutes + rng.randf_range(float(hr[0]), float(hr[1])) * 60.0


func _position() -> Vector2:
	var p := get_parent().get("player") as Player if get_parent() else null
	if p:
		return Vector2(p.global_position.x, p.global_position.z)
	return _last_point


func _at(point: Vector2, when: float, front: String, forced := false) -> Dictionary:
	var amount := float(cfg.estados[front].chuva)
	var local := regional.sample(point, when, amount, front != "sol")
	var rain_here := float(local.chuva)
	var kind := front
	if forced:
		local.chuva = amount
	elif not is_equal_approx(amount, rain_here):
		if rain_here >= 0.85:
			kind = "temporal"
		elif rain_here >= 0.4:
			kind = "chuva"
		elif rain_here >= 0.12:
			kind = "garoa"
		else:
			kind = "nublado"
	local.estado = kind
	return local


func _read_station(point: Vector2) -> void:
	_last_point = point
	_local_minute = Clock.minutes
	_forecast_timer = 0.5
	local_weather = _at(point, Clock.minutes, _front, _force_weather)
	state = local_weather.estado
	rain_target = local_weather.chuva
	var diff := rain_target - float(cfg.estados[_front].chuva)
	wind_target = clampf(_front_wind + diff * 8.5, 1.0, 22.0)


func bulletin() -> String:
	## A próxima frente usa a mesma amostra em uma cópia do sorteador.
	## O intervalo mínimo de mudança é de três horas.
	var point := _position()
	var now := _at(point, Clock.minutes, _front, _force_weather)
	var then := Clock.minutes + 180.0
	var later := _front
	if then >= next_change:
		var copy := RandomNumberGenerator.new()
		copy.state = rng.state
		later = _next_state(copy.randf())
	var forecast := _at(point, then, later, then < next_change and _force_weather)
	var summary := String(cfg.estados[now.estado].nome)
	if fog > 0.35:
		summary += " com neblina"
	elif float(now.seca) > 0.45 and rain < 0.12:
		summary += " e ar seco"
	var clock := int(then) % 1440
	return "%s · %s · %d °C\nPrevisão para %02dh%02d · %s · %d °C" % [
		now.regiao, summary, roundi(now.temperatura), clock / 60, clock % 60,
		cfg.estados[forecast.estado].nome, roundi(forecast.temperatura)]


func snapshot() -> Dictionary:
	# JSON converte números em ponto flutuante. A sequência de 64 bits vai como texto.
	return {"frente": _front, "vento_base": _front_wind, "vento": wind, "chuva": rain,
			"molhado": wet, "pocas": puddles, "nevoa": fog, "visao": fog_vis,
			"dia_nevoa": _fog_day, "sorteio": _morning_draw, "chance": _morning_base,
			"ultima_chuva": last_rain_min, "ressaca": swell_until, "troca": next_change,
			"aleatorio": str(rng.state), "fixo": _force_weather, "rajada": _gust_time,
			"nuvens": Atmosphere.current.cloud if Atmosphere.current else -1.0}


func restore(data: Dictionary) -> void:
	if not cfg.estados.has(data.get("frente", "")):
		return
	_front = data.frente
	_front_wind = float(data.get("vento_base", 4.0))
	wind = float(data.get("vento", _front_wind))
	rain = float(data.get("chuva", 0.0))
	wet = float(data.get("molhado", rain))
	puddles = float(data.get("pocas", 0.0))
	fog = float(data.get("nevoa", 0.0))
	fog_vis = float(data.get("visao", 250.0))
	_fog_day = int(data.get("dia_nevoa", -1))
	_morning_draw = float(data.get("sorteio", 1.0))
	_morning_base = float(data.get("chance", 0.0))
	last_rain_min = float(data.get("ultima_chuva", -99999.0))
	swell_until = float(data.get("ressaca", -1.0))
	next_change = float(data.get("troca", Clock.minutes))
	rng.state = int(data.get("aleatorio", str(rng.state)))
	_force_weather = bool(data.get("fixo", false))
	_gust_time = float(data.get("rajada", 0.0))
	_read_station(_position())
	_update_gusts(0.0)
	sea = _sea_for(wind)
	if Ocean.current:
		Ocean.current.set_condition(sea)
	if Atmosphere.current:
		var clouds := float(data.get("nuvens", -1.0))
		Atmosphere.current.cloud = clouds if clouds >= 0.0 else Atmosphere.current._target_cloud()
		Atmosphere.current._slow_t = 0.0
	_publish()


func _sea_for(w: float) -> String:
	var out := "normal"
	w += rain * float(cfg.get("vento_chuva_mar", 2.8))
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


func _water_target() -> float:
	# O piso absorve a garoa. Perto da saturação já se formam lâminas contínuas.
	return smoothstep(0.10, 0.90, rain) * minf(1.0, wet * 1.6)


func _update_gusts(delta: float) -> void:
	# Não consome o sorteio da previsão e não oscila entre dois estados de mar.
	_gust_time += delta
	var slow := sin(_gust_time * 0.81) * 0.6 + sin(_gust_time * 1.73 + 1.7) * 0.4
	var peak := smoothstep(0.18, 0.96, slow)
	gust_wind = wind * (0.93 + peak * (0.24 + rain * 0.30))
	agitation = clampf(rain * 0.53 + smoothstep(5.0, 20.0, gust_wind) * 0.57, 0.0, 1.0)
	_wind_phase = fposmod(_wind_phase + delta * clampf(gust_wind, 1.0, 24.0), TAU * 100.0)


func _publish() -> void:
	RenderingServer.global_shader_parameter_set("cv_wet", wet)
	RenderingServer.global_shader_parameter_set("cv_wind", gust_wind)
	RenderingServer.global_shader_parameter_set("cv_weather", Vector4(rain, puddles, _detail, agitation))
	RenderingServer.global_shader_parameter_set("cv_breeze", Vector4(wind_dir.x, wind_dir.y, _wind_phase, 1.0))


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_forecast_timer -= delta
	var turning := Clock.minutes >= next_change
	if turning or _forecast_timer <= 0.0 or absf(Clock.minutes - _local_minute) > 2.0:
		var before := state
		if turning:
			_roll()
		_read_station(_position())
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
	var target := _water_target()
	var seconds := float(cfg.get("encher_pocas_s", 28.0)) if target > puddles else float(cfg.get("escoar_pocas_s", 105.0))
	puddles = move_toward(puddles, target, delta / maxf(seconds, 1.0))
	_update_gusts(delta)
	_publish()
	if rain > 0.15:
		last_rain_min = Clock.minutes
	_fog_step(delta)
	_update_sea()
