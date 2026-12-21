extends RefCounted
## O tempo do estado é modulado por região. Usa os centros do próprio mapa
## e a data do jogo. Uma consulta à previsão nunca consome o sorteio do tempo.

var stations: Array[Dictionary] = []
var base: Dictionary
var seed_id: int


func setup(cfg: Dictionary, cities: Array, seed_v: int) -> void:
	base = cfg["campo"]
	seed_id = seed_v
	stations.clear()
	var regions: Dictionary = cfg["regioes"]
	for city: Dictionary in cities:
		var spec: Dictionary = regions.get(city.id, {})
		stations.append({"pos": Vector2(city.c[0], city.c[1]), "nome": city.nome, "spec": spec,
				"luz": float(spec.get("luz", 0.24)), "raio": sqrt(float(city.area_km2) / PI) * 1.35})


func sample(p: Vector2, minutes: float, rain: float, cloudy: bool) -> Dictionary:
	var hour := fposmod(minutes, 1440.0) / 60.0
	var d := floori(minutes / 1440.0)
	var today := Clock.date()
	var calendar := Time.get_unix_time_from_datetime_dict(today) + (d - Clock.day()) * 86400
	var date := Time.get_datetime_dict_from_unix_time(calendar)
	var month := int(date.month)
	var year := float(month - 1) + float(date.day - 1) / 30.5
	var winter := 0.5 - 0.5 * cos((year - 0.5) * PI / 6.0)
	var dry_month := smoothstep(4.0, 5.0, year) * (1.0 - smoothstep(8.5, 9.5, year))
	var pollution := 0.02
	var zone := String(base.nome)
	var temp := float(base.temperatura) - winter * float(base.inverno)
	var swing := float(base.amplitude)
	var mist := 0.0
	var dry := 0.0
	var shower := 0.0
	var nearest := 0.0
	for s in stations:
		var dist := p.distance_to(s.pos)
		var light := 1.0 - smoothstep(float(s.raio) * 0.28, float(s.raio) * 1.42, dist)
		pollution = maxf(pollution, light * float(s.luz))
		if light > nearest:
			nearest = light
			zone = s.nome
		var spec: Dictionary = s.spec
		if spec.is_empty():
			continue
		var w := 1.0 - smoothstep(float(spec.raio) * 0.48, float(spec.raio), dist)
		if w <= 0.0:
			continue
		temp = lerpf(temp, float(spec.temperatura) - winter * float(spec.inverno), w)
		swing = lerpf(swing, float(spec.amplitude), w)
		mist = maxf(mist, w * float(spec.get("nevoa", 0.0)))
		dry = maxf(dry, w * dry_month * float(spec.get("seca", 0.0)))
		if not spec.has("pancada"):
			continue
		# A cortina de chuva atravessa a região de sudeste para noroeste.
		# Os horários coincidem na previsão e na rua, inclusive ao atravessar a meia-noite.
		var event: Array = spec.pancada
		var chance := lerpf(float(event[0]), float(event[1]), winter)
		var value := absi(hash([seed_id, d, s.nome])) % 1000000
		if value % 1000 >= roundi(chance * 1000.0):
			continue
		var delay := (p - Vector2(s.pos)).dot(Vector2(-0.34, -0.94)) / 8700.0
		var peak := lerpf(float(event[2]), float(event[3]), float(value / 1000) * 0.001) + delay
		var window := 1.0 - smoothstep(0.2, float(event[4]), absf(hour - peak))
		shower = maxf(shower, w * window * float(event[5]))
	var target := maxf(rain * (1.0 - dry), shower)
	var rise := smoothstep(5.0, 14.5, hour)
	var fall := smoothstep(14.5, 29.0, hour if hour >= 5.0 else hour + 24.0)
	var heat := rise - fall if hour >= 5.0 else 1.0 - fall
	temp += swing * (heat * 2.0 - 1.0)
	temp -= (1.5 if cloudy else 0.0) * heat + 3.5 * target
	return {"regiao": zone, "temperatura": temp, "chuva": target, "luz": pollution,
			"nevoa": mist, "seca": dry, "pancada": shower}
