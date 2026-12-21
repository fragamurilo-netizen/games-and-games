extends Node
## Verifica regiões, boletim, recarga, ativação dos postes e sombras.
## godot --headless --path . -- --tool=clima_regional_test

const Lights := preload("res://scripts/world/street_lights.gd")
var checks := 0
var failures := 0
var points := {}


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var original := Clock.minutes
	var host := Node3D.new()
	add_child(host)
	var wx := Weather.build(host, 2026)
	var map: Dictionary = DB._read("world/mundo.json", {})
	wx.regional.setup(wx.cfg.regional, map.cidades, wx.rng.seed)
	for city: Dictionary in map.cidades:
		points[city.id] = Vector2(city.c[0], city.c[1])
	_regions(wx)
	_forecast(wx)
	_light_pool(host, wx)
	Clock.minutes = original
	host.free()
	print("Clima regional · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _regions(wx: Weather) -> void:
	var now := Clock.minutes
	var start := Clock.day() * 1440
	# O norte recebe a faixa da tarde mesmo quando a massa de ar é seca.
	var peak := 0.0
	var peak_minute := 0
	for i in range(13 * 60, 20 * 60, 5):
		var north := wx._at(points.ribeira_do_norte, start + i, "sol")
		if float(north.chuva) > peak:
			peak = north.chuva
			peak_minute = i
		_check(north.chuva >= 0.0 and north.chuva <= 1.0, "Intensidade de chuva inválida")
	var dry := wx._at(points.nova_paulania, start + peak_minute, "sol")
	_check(peak > 0.94 and dry.chuva == 0, "A pancada local atravessou o estado inteiro")
	var earlier := wx._at(points.ribeira_do_norte, start + 9 * 60, "sol")
	_check(earlier.chuva == 0, "Pancada começou pela manhã")
	var city := wx._at(points.nova_paulania, now, "sol")
	var forest := wx._at(Vector2(-9000, -30000), now, "sol")
	var hills := wx._at(points.serra_azul, now, "sol")
	_check(city.luz > forest.luz * 5.0, "Centro não tem mais brilho que a mata")
	_check(hills.temperatura < city.temperatura and hills.nevoa > city.nevoa, "Serra sem nevoeiro ou frio")
	# Leva a data do calendário para janeiro e julho. A temperatura base acompanha a estação.
	var date := Clock.date()
	var january := Time.get_unix_time_from_datetime_dict({"year": date.year, "month": 1, "day": 15})
	var jul := Time.get_unix_time_from_datetime_dict({"year": date.year, "month": 7, "day": 15})
	var base := Time.get_unix_time_from_datetime_dict(date)
	var summer := wx._at(points.planalto_central, start + (january - base) / 60.0 + 770, "chuva")
	var winter := wx._at(points.planalto_central, start + (jul - base) / 60.0 + 770, "chuva")
	_check(winter.seca > 0.7 and summer.seca == 0.0, "Estação seca ausente")
	_check(summer.chuva > winter.chuva * 4.0, "Mesma chuva no inverno seco")
	print("Pancada de %.2f no Norte, serra %.1f °C, metrópole %.1f °C" % [peak, hills.temperatura, city.temperatura])


func _forecast(wx: Weather) -> void:
	wx._read_station(points.nova_paulania)
	wx.next_change = Clock.minutes + 120
	var before := wx.rng.state
	var report := wx.bulletin()
	_check(wx.rng.state == before and report == wx.bulletin(), "Previsão alterou a sequência")
	var now := Clock.minutes
	var data: Dictionary = JSON.parse_string(JSON.stringify(wx.snapshot()))
	Clock.minutes += 180
	wx.step(0.0)
	_check(report.get_slice("\n", 1).contains(wx.state_name()), "Frente prevista não chegou")
	print(report)
	Clock.minutes = now
	wx.restore(data)
	_check(wx.rng.state == before and wx.bulletin() == report, "Previsão mudou ao carregar")
	wx.force_stable("temporal", 8.0)
	wx.step(0.8)
	var storm: Dictionary = JSON.parse_string(JSON.stringify(wx.snapshot()))
	var gust := wx.gust_wind
	wx.force_stable("sol")
	wx.restore(storm)
	_check(wx.rain == 1.0 and wx.wet == 1.0 and wx.puddles == 1.0, "Perdeu poças ou chuva na recarga")
	_check(wx.sea == "ressaca" and is_equal_approx(gust, wx.gust_wind), "Mar ou rajada mudou ao carregar")
	wx.restore({})
	_check(wx.sea == "ressaca", "Save antigo deveria conservar a condição inicial")


func _light_pool(host: Node3D, wx: Weather) -> void:
	var pool: Array = []
	for i in 4:
		var lamp := OmniLight3D.new()
		host.add_child(lamp)
		pool.append(lamp)
	var poles := [Vector3(130, 6, 0), Vector3(110, 6, 0), Vector3(0, 6, 5100)]
	var focus := Vector3(124, 0, 0)
	wx.force_stable("sol")
	Lights.apply(pool, focus, poles, null, 0.0)
	_check(not pool[0].visible, "Poste aceso no meio do dia")
	Lights.apply(pool, focus, poles, null, 0.45)
	var dusk := float(pool[0].light_energy)
	Lights.apply(pool, focus, poles, null, 1.0)
	_check(dusk > 0.0 and dusk < pool[0].light_energy, "Sem transição à noite")
	_check(pool[0].visible and pool[1].visible and not pool[2].visible, "Seleção de postes próximos")
	_check(pool[0].light_color != pool[1].light_color, "Circuitos iguais")
	wx.force_stable("temporal")
	Lights.apply(pool, focus, poles, null, 0.0)
	_check(pool[0].visible, "Temporal com postes apagados")
	Lights.apply(pool, Vector3(-3000, 0, 1000), poles, null, 1.0)
	_check(not pool[0].visible, "Poste fora de alcance")
