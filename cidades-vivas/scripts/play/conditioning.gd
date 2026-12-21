extends RefCounted
## A recuperação usa o relógio e o sono de jogo. A ficha vem do criador e
## conserva traços hereditários mesmo ao mudar o peso usado na semente da malha.

const AnatomyModel = preload("res://scripts/actors/body/anatomy.gd")


static func initial(looks: Dictionary, cfg: Dictionary) -> Dictionary:
	var genes: Dictionary = AnatomyModel.derive(looks).corpo
	var groups := {}
	var last := {}
	for key in cfg.grupos:
		groups[key] = float(genes.musculo)
		last[key] = Clock.day()
	return {
		"base_kg": float(looks.get("peso_kg", 74.0)), "base_corpo": genes,
		"inicio_dia": [float(looks.get("peso_kg", 74.0)), float(genes.musculo), 0.35],
		"forca": float(genes.musculo), "folego": 0.35, "proteina": 0,
		"grupos": groups, "ultimo": last, "cargas": {}, "estimulo": {}, "pausas": {},
		"recuperacao": [], "historico": [], "cardio": 0.0,
		"passe": -1, "ultimo_cardio": Clock.day(), "sessoes": 0,
	}


static func record(body: Dictionary, cfg: Dictionary, action: Dictionary) -> void:
	var areas: Dictionary = action.get("grupos", {})
	# Um aparelho complementar pode completar a sessão de um grupo, mas o
	# estímulo diário não ultrapassa uma série completa para esse músculo.
	for key in areas:
		var prior := float(body.estimulo.get(key, 0.0))
		var extra := minf(1.0 - prior, float(areas[key]))
		if extra <= 0.0:
			continue
		body.estimulo[key] = prior + extra
		body.cargas[key] = float(body.cargas.get(key, 0.0)) + extra
		body.ultimo[key] = int(body.dia)
	body.sessoes += 1
	body.pausas[action.id] = Clock.minutes + float(action.min) + float(cfg.intervalo_min)


static func close_day(body: Dictionary, cfg: Dictionary) -> void:
	_queue_session(body)
	var day := int(body.dia)
	var lag := int(cfg.dias_sem_treino)
	for key in body.grupos:
		if day - int(body.ultimo[key]) >= lag:
			body.grupos[key] = move_toward(float(body.grupos[key]), 0.0, float(cfg.queda_grupo))
	if body.cardio >= 30.0:
		body.ultimo_cardio = day
		var intensity := minf(1.0, float(body.cardio) / 220.0)
		body.folego += intensity * (1.0 - float(body.folego)) * float(cfg.ganho_cardio)
	elif day - int(body.ultimo_cardio) >= lag:
		body.folego = move_toward(float(body.folego), 0.10, float(cfg.queda_grupo))
	body.cardio = 0.0
	body.proteina = 0
	body.sessoes = 0
	body.cargas = {}
	body.estimulo = {}
	body.recuperacao = body.recuperacao.filter(func(s: Dictionary) -> bool: return int(s.dia) == day)
	_update_strength(body)
	body.historico.append([day, body.inicio_dia[0], body.inicio_dia[1], body.inicio_dia[2]])
	body.inicio_dia = [body.peso, body.forca, body.folego]
	if body.historico.size() > 30:
		body.historico.pop_front()


static func _queue_session(body: Dictionary) -> void:
	if not body.cargas.is_empty():
		body.recuperacao.append({"dia": int(body.dia), "sono": 0.0, "grupos": body.cargas, "proteina": body.proteina})
		body.cargas = {}


static func recover(body: Dictionary, cfg: Dictionary, mins: float) -> bool:
	# O sono anterior ao exercício não conta. Guarda o estímulo por até dois
	# dias para cobrir treinos à noite, cochilos e turnos de madrugada.
	_queue_session(body)
	if body.recuperacao.is_empty():
		return false
	var changed := false
	for session: Dictionary in body.recuperacao:
		if int(body.dia) - int(session.dia) > 1:
			continue
		session.sono += mins
		if session.sono < float(cfg.sono_min):
			continue
		var protein := minf(1.0, maxf(float(session.proteina), float(body.proteina)) / (float(cfg.proteina_por_kg) * float(body.peso)))
		for key: String in session.grupos:
			var amount := float(cfg.ganho_grupo) * float(session.grupos[key]) * protein
			body.grupos[key] = lerpf(float(body.grupos[key]), 1.0, amount)
			changed = changed or amount > 0.0
	body.recuperacao = body.recuperacao.filter(func(s: Dictionary) -> bool:
		return int(body.dia) - int(s.dia) <= 1 and s.sono < float(cfg.sono_min))
	if changed:
		_update_strength(body)
	return changed


static func _update_strength(body: Dictionary) -> void:
	var total := 0.0
	for key in body.grupos:
		total += float(body.grupos[key])
	body.forca = total / float(body.grupos.size())


static func apply(body: Dictionary, looks: Dictionary) -> bool:
	# O criador define a gordura inicial. A variação de massa inclui massa
	# magra. Manter o peso ganhando músculo reduz a fração de gordura.
	var base: Dictionary = body.base_corpo
	var delta := float(body.peso) - float(body.base_kg)
	var muscle := float(body.forca)
	var height := float(looks.get("altura", 1.75))
	var fat := clampf(float(base.gordura) + 0.039 * (delta / (height * height) - 5.0 * (muscle - float(base.musculo))), 0.04, 1.0)
	var current: Dictionary = looks.get("corpo", {})
	if is_equal_approx(float(looks.get("peso_kg", body.base_kg)), float(body.peso)) and is_equal_approx(float(current.get("musculo", base.musculo)), muscle):
		return false
	var profile := AnatomyModel.derive(looks)
	var changed: Dictionary = profile.corpo
	for key in body.grupos:
		var id := "m_" + String(key)
		var gain := float(body.grupos[key]) - float(base.musculo)
		changed[id] = clampf(float(base[id]) + 2.0 * gain, -1.0, 1.0)
	changed.gordura = fat
	changed.musculo = muscle
	looks.corpo = changed
	profile.rosto.merge(looks.get("rosto", {}), true)
	looks.rosto = profile.rosto
	looks.peso_kg = body.peso
	looks.peso = fat
	looks.musculo = muscle
	return true
