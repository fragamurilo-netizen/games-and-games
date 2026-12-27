extends RefCounted


const D := preload("res://scripts/reality/sim/defs.gd")
const OPEN := ["sol", "piscina_borda", "nadar", "ducha", "protetor", "toalha"]
const WORK := ["treinar", "esteira", "nadar"]
const LOAD := {"treinar": 0.84, "esteira": 0.94, "nadar": 0.87, "dancar": 0.71, "alongar": 0.34, "limpar": 0.32, "lavar_roupa": 0.24, "arrumar_cama": 0.27}
const LIGHT := {"sol": 1.0, "piscina_borda": 0.67, "nadar": 0.5, "ducha": 0.25, "toalha": 0.4, "protetor": 0.36}
var host: WeakRef
var s: RefCounted:
	get: return host.get_ref()
var bank: Dictionary
var _views := {}


func setup(season: RefCounted) -> void:
	host = weakref(season)
	bank = D.read("clima.json")


func ensure(p: RefCounted) -> void:
	if not p.thermal.is_empty(): return
	var key := int(p.looks.get("semente", p.id))
	var preference := "agua" if p.bio.get("treino") == "agua" or p.skills.natacao > 0.69 else "ducha" if p.t("vaidade") > 0.6 else "leve" if p.t("paciencia") > 0.55 else "sombra"
	var density: float = p.looks.get("cabelo_fx", {}).get("densidade", 0.52)
	if p.looks.get("cabelo", "") in ["careca", "raspado", ""]: density = 0.0
	p.thermal = {"at": p.last_upd, "heat": 0.23, "exertion": 0.0, "flush": 0.0, "wet": 0.0, "wet_hair": 0.0, "spf": 0.0,
		"heat_gain": 0.86 + posmod(hash([key, 1]), 260) * 0.001, "sweat_gain": 0.74 + posmod(hash([key, 2]), 510) * 0.001,
		"hair_time": 17.0 + 44.0 * density, "preference": preference, "care": 0.18 + 0.45 * p.t("organizacao") + 0.32 * p.t("autocontrole"),
		"response": "", "until": 0.0, "plan": "", "deadline": -1, "next_help": -1, "last_wet": -9999.0}


func _radiation(t: float, wx: Dictionary) -> float:
	var day := clampf((fposmod(t, 1440.0) - 367.0) / 744.0, 0.0, 1.0)
	if day <= 0.0 or day >= 1.0: return 0.0
	return sin(day * PI) * (1.0 - 0.75 * float(wx.nuvem)) * (1.0 - 0.61 * float(wx.chuva))


func _air_at(t: float, wx: Dictionary) -> float:
	var day := int(t / 1440.0)
	var climate_seed := int(s.cfg.get("clima_seed", 1))
	var peak := 0.5 + 0.5 * cos(TAU * (t - 868.0) / 1440.0)
	var variation := 2.4 * sin((day + climate_seed % 43) * 1.091) + 1.05 * sin(day * 1.7 + 1.4)
	return 20.8 + variation + 12.4 * peak - (1.0 + 4.4 * peak) * float(wx.nuvem) - 3.3 * float(wx.chuva)


func air() -> float:
	return _air_at(s.now, s.weather())


func sun() -> float:
	return _radiation(s.now, s.weather())


func _rest(v: Dictionary, minutes: float) -> void:
	if minutes <= 0.0: return
	v.heat = lerpf(0.23, v.heat, exp(-minutes / 19.0))
	v.exertion *= exp(-minutes / 11.0)
	v.flush *= exp(-minutes / 15.0)
	v.sweat *= exp(-minutes / 20.0)
	v.wet *= exp(-minutes / 18.0)
	v.wet_hair *= exp(-minutes / v.hair_time)
	v.spf = maxf(0.0, v.spf - minutes / 178.0)


func _apply(p: RefCounted, v: Dictionary, id: String, start: float, duration: float) -> void:
	if duration <= 0.0: return
	var effort := float(LOAD.get(id, 0)) * float(p.act.get("ritmo", 1.0))
	var outside: bool = id in OPEN or p.room in ["P", "G", "F", "E"]
	var washing := id in ["nadar", "ducha", "banho"]
	if not outside and not washing and effort == 0:
		_rest(v, duration)
		return
	var t := start + duration * 0.5
	var wx: Dictionary = s.weather_at(t) if outside else {}
	var uv := _radiation(t, wx) if outside else 0.0
	var air_heat := (_air_at(t, wx) - 22.0) / 17.0 if outside else 0.1
	var rain := float(wx.chuva) if outside else 0.0
	var exposure := float(LIGHT.get(id, 0.11 if outside else 0.0)) * uv
	var vigor := float(p.habits.get("vigor", 0.5))
	var scale := clampf(effort * (0.99 - 0.32 * vigor + 0.06 * p.fatigue), 0, 1)
	var before: float = v.heat
	v.exertion = lerpf(scale, v.exertion, exp(-duration / (6.0 + 4.5 * vigor)))
	var target := clampf((0.18 + air_heat * 0.49 + 0.35 * exposure + 0.68 * scale) * float(v.heat_gain), 0.04, 1.0)
	if washing: target = 0.13 + 0.21 * scale + 0.08 * exposure
	elif id == "piscina_borda": target *= 0.83
	elif id == "roda_fogo": target = maxf(0.39, target)
	v.heat = lerpf(target, v.heat, exp(-duration / (4.6 if washing else 15.0)))
	var perspiration := clampf((0.36 * scale + maxf(0.0, (target - 0.3) * 0.97)) * float(v.sweat_gain), 0.0, 1.0)
	v.sweat = lerpf(0.0 if washing else perspiration, v.sweat, exp(-duration / (0.78 if washing else 8.2)))
	var red := clampf(0.42 * scale + maxf(0.0, target - 0.3) * 0.83, 0, 1)
	v.flush = lerpf(red, v.flush, exp(-duration / (5.4 if washing else 10.6)))
	if washing:
		v.wet = lerpf(1.0, v.wet, exp(-duration / 0.19))
		v.wet_hair = lerpf(0.83 if id == "nadar" and p.act.get("boiar", false) else 1.0, v.wet_hair, exp(-duration / 0.77))
		v.last_wet = start + duration
	else:
		var dry := maxf(0.45, 0.96 + air_heat * 0.35 + 0.36 * exposure - rain * 0.53)
		v.wet = lerpf(rain, v.wet, exp(-duration * dry / (3.2 if rain > 0.0 else 18.0)))
		v.wet_hair = lerpf(rain, v.wet_hair, exp(-duration * dry / (4.6 if rain > 0.0 else v.hair_time)))
	var cover: float = v.spf
	v.spf = maxf(0, cover - duration * (1.0 + 0.93 * perspiration + float(washing) * 2.5) / 178.0)
	var dose := exposure * duration / 60.0 * (1.0 - 0.87 * smoothstep(0.0, 0.6, (cover + v.spf) * 0.5))
	var pigment := clampf(float(p.looks.get("melanina", 0.4)), 0.05, 1.0)
	v.tan = clampf(v.tan + dose * 0.075 * (1.0 - v.tan), 0.0, 1.0)
	v.burn = clampf(v.burn + dose * (0.66 - 0.54 * pigment), 0.0, 1.0)
	var hot := maxf(0.0, (before + v.heat) * 0.5 - 0.51)
	v.thirst = duration / 60.0 * (0.11 * scale + 0.23 * hot)
	v.cost = duration / 60.0 * (0.115 * scale + 0.058 * hot)
	v.discomfort = duration / 60.0 * hot
	v.sun_minutes = duration * exposure


func _project(p: RefCounted, write := false) -> Dictionary:
	var v: Dictionary = p.thermal if write else p.thermal.duplicate()
	var stop: float = s.now
	var start: float = v.at
	var elapsed := maxf(0.0, stop - start)
	v.tan = maxf(0.0, p.tan - elapsed * 0.0007 / 60.0)
	v.burn = maxf(0.0, p.burn - elapsed * 0.014 / 60.0)
	v.sweat = p.sweat
	v.thirst = 0.0
	v.cost = 0.0
	v.discomfort = 0.0
	v.sun_minutes = 0.0
	if elapsed > 0.0:
		var arrival := clampf(p.act.get("ini", p.trip.get("t1", start)), start, stop)
		var end := clampf(p.act.get("ate", stop), arrival, stop)
		_rest(v, arrival - start)
		_apply(p, v, p.act.get("id", ""), arrival, end - arrival)
		_rest(v, stop - end)
	v.at = stop
	return v


func status(p: RefCounted) -> Dictionary:
	return _project(p)


func visual_state(p: RefCounted) -> Dictionary:
	var cached: Dictionary = _views.get(p.id, {})
	if not cached.is_empty() and cached.base == p.thermal.at and s.now >= cached.at and s.now - cached.at < 0.18 and cached.action == p.act.get("id", ""):
		return cached
	var v := _project(p)
	v.base = p.thermal.at
	v.action = p.act.get("id", "")
	_views[p.id] = v
	return v


func commit(p: RefCounted) -> void:
	if p.thermal.at >= s.now: return
	var prev: float = p.thermal.heat
	var v := _project(p, true)
	if v.burn > 0.45 and p.burn <= 0.45:
		p.feel(16, 0.14, "queimou_sol")
		p.feel(9, 0.12, "queimou_sol")
		p.needs[5] = maxf(0.0, p.needs[5] - 0.29)
	if v.heat > 0.74 and prev <= 0.74: p.feel(9, 0.048, "calor")
	if v.heat < 0.34 and prev > 0.58: p.feel(15, 0.082, "refresco")
	p.needs[1] = maxf(0.0, p.needs[1] - v.thirst)
	p.needs[5] = maxf(0.0, p.needs[5] - 0.33 * v.discomfort)
	p.needs[3] = maxf(0.0, p.needs[3] - v.cost)
	p.tan = v.tan
	p.burn = v.burn
	p.sweat = v.sweat
	var today: Dictionary = p.habits.hoje
	if v.sun_minutes > 0: today.sol = float(today.get("sol", 0.0)) + v.sun_minutes
	_views.erase(p.id)


func blocked(p: RefCounted, id: String) -> String:
	var why: Dictionary = bank.condicoes
	var a: Dictionary = D.db().ativ_by[id]
	var minute: float = s.minute()
	if minute < a.hora[0] or minute > a.hora[1]:
		return why.horario % [int(a.hora[0] / 60), int(a.hora[0]) % 60, int(a.hora[1] / 60), int(a.hora[1]) % 60]
	if id in OPEN and s.weather().chuva >= 0.25: return why.chuva
	if id == "nadar" and p.drunk >= 0.3: return why.agua
	if id == "protetor" and status(p).spf > 0.72: return why.protegido
	if id == "toalha":
		var v := status(p)
		if maxf(v.wet_hair, maxf(v.wet, v.sweat)) < 0.12: return why.seco
	for seat: Dictionary in s.space.by_tag.get(a.tag, []):
		if s.space.occ[seat.i] in [-1, p.id]: return ""
	return why.lotado


func pool_appeal(p: RefCounted, wx: Dictionary) -> float:
	if p.drunk >= 0.3 or wx.chuva >= 0.25: return 0.0
	var air_factor := smoothstep(24.0, 33.0, _air_at(s.now, wx))
	var today: Dictionary = p.habits.hoje.vezes
	if today.has("nadar") or today.has("piscina_borda"): air_factor *= 0.21
	var want: float = 0.12 + 0.11 * p.skills.natacao + 0.13 * float(p.thermal.preference == "agua")
	return want * air_factor


func preference(p: RefCounted, id: String, pool := 0.0) -> float:
	var v: Dictionary = p.thermal
	var hot := maxf(v.heat - 0.42, 0.0)
	var need: float = 1.0 - p.needs[1]
	match id:
		"protetor": return -5.0
		"toalha":
			if v.last_wet + 50 < s.now or v.wet < 0.22 or p.room not in ["G", "P"]: return -5.0
			return 0.26 + 0.27 * v.wet_hair + 0.14 * v.care
		"piscina_borda", "nadar":
			if p.drunk >= 0.3: return -5.0
			if id == "nadar" and p.needs[3] < 0.31: return -0.35
			return pool * (1.0 if id == "nadar" else 0.73) + hot * (1.08 if v.preference == "agua" else 0.68) - 0.48 * p.burn - 0.26 * v.exertion
		"ducha", "banho":
			return 0.39 * v.sweat + hot * (1.12 if v.preference == "ducha" else 0.76) - 0.68 * v.wet
		"sol":
			return -1.15 * hot - 1.31 * p.burn - 0.4 * v.exertion + 0.12 * v.spf
		"treinar", "esteira":
			return -0.85 * hot - 0.59 * v.exertion - 0.29 * maxf(0.0, need - 0.32)
		"beber_agua": return need * (0.83 * hot + 0.36 * v.sweat + 0.12 * v.exertion)
		"sofa": return hot * (0.76 if v.preference == "sombra" else 0.29) + 0.19 * v.exertion
	return 0.0


func _pace(p: RefCounted, id: String) -> int:
	var pressure: float = p.thermal.heat * 0.44 + 0.3 * p.thermal.exertion + 0.32 * (1.0 - p.needs[3]) + 0.18 * p.fatigue
	if p.thermal.preference == "leve": pressure += 0.08
	var drive: float = 0.32 * p.t("competitividade") + 0.38 * p.habits.vigor + 0.3 * p.needs[3] - pressure
	if id == "nadar":
		if p.habits.foco == "descanso" or drive < 0.19 or p.skills.natacao < 0.21: return 0
		return 2 if drive > 0.48 and p.skills.natacao > 0.6 else 1
	return 0 if drive < 0.34 else 2 if drive > 0.65 else 1


func begin(p: RefCounted, id: String, option: int) -> void:
	if id in WORK:
		var speeds: Array = bank.ritmos[id]
		var i := option if option >= 0 and option < speeds.size() else _pace(p, id)
		p.act.nome = speeds[i][0]
		p.act.ritmo = speeds[i][1]
		p.act.boiar = id == "nadar" and i == 0
		if p.act.ritmo > 1.0:
			p.act.ate = p.act.ini + (p.act.ate - p.act.ini) * 0.8
	if id == "sol" and (not p.is_player or p.auto or s.cruise):
		var v: Dictionary = p.thermal
		var risk: float = sun() * (1.0 - 0.66 * v.spf) + p.burn + maxf(0, v.heat - 0.44)
		var limit := clampf(74.0 - 49.0 * risk * v.care, 14, 80)
		p.act.ate = minf(p.act.ate, p.act.ini + limit)


func _frequency(key: String) -> void:
	s.freq[key] = int(s.freq.get(key, 0)) + 1


func prepare(p: RefCounted, id: String) -> bool:
	var v: Dictionary = p.thermal
	if id not in ["sol", "nadar", "piscina_borda"] or v.spf > 0.29: return false
	if sun() * v.care + 0.51 * p.burn < 0.39 or blocked(p, "protetor") != "": return false
	s.do_activity(p, "protetor")
	if p.act.is_empty(): return false
	p.act.depois = id
	return true


func resume(p: RefCounted) -> bool:
	var v: Dictionary = p.thermal
	if v.plan == "": return false
	var id: String = v.plan
	v.plan = ""
	if v.deadline < s.now or p.needs[1] < 0.17 or p.needs[2] < 0.11 or s.party != "" or blocked(p, id) != "": return false
	s.do_activity(p, id)
	if p.act.is_empty(): return false
	_frequency("seguiu_plano_sol")
	return true


func _alert(p: RefCounted, key: String) -> void:
	p.thermal.response = key
	p.thermal.until = s.now + 23.0


func _care(p: RefCounted) -> void:
	if p.thermal.next_help > s.now: return
	if p.thermal.heat < 0.72 and p.thermal.exertion < 0.88: return
	for o: int in s.inside:
		if o == p.id: continue
		var q: RefCounted = s.cast[o]
		if q.room != p.room or q.is_player and not q.auto or not s.social.available(q): continue
		if s.pos_at(p).distance_squared_to(s.pos_at(q)) > 8.41 or s.bonds.apart(p, o): continue
		if q.t("empatia") + 0.42 * q.rel[p.id][D.AFIN] < 0.64: continue
		q.goal("cuidado", p.id, "aconselhar", 0.64, s.now)
		p.thermal.next_help = s.now + 720.0
		_frequency("notou_cansaco")
		break


func finish(p: RefCounted, a: Dictionary, fraction: float) -> void:
	if fraction < 0.65: return
	var v: Dictionary = p.thermal
	var id: String = a.id
	match id:
		"protetor":
			v.spf = 1.0
			v.plan = a.get("depois", "")
			v.deadline = s.now + 22.0
			_alert(p, "protetor")
		"toalha":
			v.wet *= 0.13
			v.wet_hair *= 0.4
			p.sweat *= 0.27
			_alert(p, "seco")
		"nadar":
			if a.get("boiar", false):
				p.emo[16] *= 0.85
				p.needs[3] = minf(1.0, p.needs[3] + 0.07 * fraction)
				_frequency("boiou")
			else: _frequency("nadou")
		"ducha", "banho":
			if v.heat < 0.29: _alert(p, "fresco")
		"sol", "treinar", "esteira", "dancar":
			_care(p)
			if v.heat > 0.66: _frequency("sentiu_calor")
	if id in ["protetor", "toalha"]:
		_views.erase(p.id)
		_frequency(id)


func advice(p: RefCounted, details := false) -> String:
	var v := status(p)
	var lines: Dictionary = bank.lembretes
	if p.needs[1] - v.thirst < 0.21: return lines.sede
	if v.burn > 0.4: return lines.sol
	if v.heat > 0.7: return lines.calor
	if v.sweat > 0.62 and p.act.get("id", "") not in WORK: return lines.suor
	if v.until > s.now and v.response != "": return lines[v.response]
	if v.exertion > 0.77: return lines.recuperar
	if v.wet_hair > 0.58 and p.room in ["P", "G"] and v.last_wet + 25.0 > s.now and p.act.get("id", "") not in ["nadar", "ducha", "toalha"]: return lines.toalha
	if (details or p.room in ["P", "G"]) and v.spf < 0.22 and sun() > 0.6 and p.act.get("id", "") != "protetor": return lines.protecao
	return ""
