extends RefCounted
## A roupa de quem está na tela é uma cópia da ficha. A semente pessoal e a rotação
## do armário não consomem sorteios da simulação nem alteram a anatomia herdada.

static func _destination(p) -> Dictionary:
	var place: Dictionary = p.goal.get("place", {})
	if not p.has_meta("plano"):
		return place
	# A conversa interrompe a caminhada. Na volta para casa a pessoa continua com
	# a roupa com que saiu, até ter onde se trocar.
	var home: bool = place.get("nome") == "casa" and p.goal.get("act") == "ir"
	if not home and not place.is_empty():
		return place
	var plan: Array = p.get_meta("plano")
	if int(plan[0]) != Clock.day():
		return place
	var now := Clock.minute_of_day()
	var previous: Dictionary = {}
	var current: Dictionary = {}
	for step: Array in plan[1]:
		if float(step[0]) > now:
			break
		previous = current
		current = step[1]
	if home and current.get("nome") == "casa":
		return previous
	return current if not current.is_empty() else place


static func _occasion(p, hour: float, rain: bool, city: String) -> String:
	var place := _destination(p)
	var work: Dictionary = p.get_meta("trabalho", {})
	var action := String(p.goal.get("act", ""))
	var activity := String(place.get("faz", p.goal.get("faz", "")))
	var destination := String(place.get("nome", ""))
	var job: Dictionary = DB.jobs.get(p.job, {})
	var on_shift: bool = p.in_uniform or activity == "vender" or (action != "" and action == job.get("atividade"))
	if not work.is_empty() and work.get("pos") == place.get("pos") and work.get("nome") == destination:
		on_shift = true
	if on_shift or place.get("pausa_trabalho", false):
		return "trabalho"
	if p.is_adult() and (action == "nadar" or activity == "nadar" or not p.swim.is_empty()):
		return "banho"
	if rain and p.bid < 0 and p.state != Person.AWAY and p.swim.is_empty():
		return "chuva"
	if not p.is_adult():
		return "juvenil"
	if p.home_bid >= 0 and p.home_bid == p.bid and action == "dormir":
		return "pijama"
	if p.home_bid >= 0 and p.home_bid == p.bid and (hour < 7.0 or hour >= 21.0):
		return "casa"
	var rules: Dictionary = DB.wardrobe.regra
	for occasion: String in rules:
		if activity in rules[occasion] or action in rules[occasion] or destination in rules[occasion]:
			return occasion
	if city == "serra_azul" and (hour < 8.0 or hour >= 17.0 or int(Clock.date().month) in [6, 7, 8]):
		return "serra"
	if place.has("inicio") or (hour >= 19.0 and p.bid < 0 and p.id % 3 != 0):
		return "noite"
	return "classico" if (p.age >= 55 and p.id % 3 != 0) or p.id % 11 == 1 else "casual"


static func context(p) -> Dictionary:
	var district: Dictionary = p.get_meta("bairro_origem", {})
	var city := String(district.get("perfil", DB.cfg("cidade_inicial", "")))
	var hour := Clock.hour_f()
	var wx := Weather.current
	var rain := wx != null and wx.rain > 0.3
	return {"ocasiao": _occasion(p, hour, rain, city), "dia": Clock.day(), "hora": hour,
		"cidade": city, "bairro": district.get("estilo", ""), "chuva": rain,
		"sol": (wx == null or wx.state == "sol") and p.bid < 0 and p.state != Person.AWAY}


static func _sun(ctx: Dictionary) -> bool:
	var hour := float(ctx.get("hora", 12.0))
	return hour >= 8.0 and hour < 17.0 and ctx.get("sol", true) and not ctx.get("chuva", false)


static func _slot(p, ctx: Dictionary) -> int:
	# Renda afeta o tamanho do armário, nunca a qualidade do modelo.
	var slots := 8 if p.money >= 350 else (5 if p.money >= 200 else 3)
	return posmod(int(ctx.get("dia", 0)) + hash(p.id), slots)


static func stamp(p, ctx: Dictionary) -> int:
	return hash([p.job, _slot(p, ctx), ctx.ocasiao, _sun(ctx), ctx.get("chuva", false)])


static func _pick(r: RandomNumberGenerator, choices: Array) -> String:
	return choices[r.randi_range(0, choices.size() - 1)]


static func uniform_for(job: String) -> String:
	for style: String in DB.wardrobe.uniformes:
		if job in DB.wardrobe.uniformes[style]:
			return style
	return String(DB.jobs.get(job, {}).get("uniforme", ""))


static func _uniform(r: RandomNumberGenerator, lk: Dictionary, style: String, rain: bool) -> void:
	var cfg := DB.wardrobe
	var st: Dictionary = DB.looks.estilos.get(style, cfg.oficina)
	lk.blusa = _pick(r, st.blusa)
	lk.calca = _pick(r, st.calca)
	if lk.sexo == "m":
		if lk.blusa == "blusa_social":
			lk.blusa = "camisa"
		if lk.calca == "saia_social":
			lk.calca = "calca_social"
	lk.cor_blusa = _pick(r, st.cores_blusa)
	lk.cor_calca = _pick(r, st.cores_calca)
	lk.cor_calcado = _pick(r, st.calcado)
	lk.calcado = "coturno" if style in cfg.botas else ("sapato" if style in ["social", "hotel", "rodoviario"] else "tenis")
	lk.cinto = st.get("cinto", false)
	lk.coldre = style == "policia"
	if st.has("chapeu"):
		lk.chapeu = st.chapeu
	if rain and style in cfg.servico_externo:
		lk.blusa = "corta_vento"
		lk.calca = "calca_cargo"
		lk.calcado = "bota"


static func _palette(seed_id: int, ctx: Dictionary, spec: Dictionary) -> Array:
	var cfg := DB.wardrobe
	var pool: Array = cfg.paletas.keys()
	if spec.has("paletas"):
		pool = spec.paletas
	elif seed_id % 10 < 7:
		pool = cfg.cidades.get(ctx.get("cidade", ""), pool)
		if seed_id % 10 < 4:
			pool = cfg.bairros.get(ctx.get("bairro", ""), pool)
	return cfg.paletas[pool[(seed_id / 10) % pool.size()]]


static func _personal(r: RandomNumberGenerator, lk: Dictionary, spec: Dictionary, colors: Array, sun: bool) -> void:
	var cfg := DB.wardrobe
	var female: bool = lk.sexo == "f"
	lk.blusa = _pick(r, spec.get("feminino", spec.cima) if female else spec.cima)
	lk.calca = _pick(r, spec.get("saia", spec.baixo) if female else spec.baixo)
	lk.calcado = _pick(r, spec.get("pes_f", spec.pes) if female else spec.pes)
	var leather: bool = lk.calcado in ["bota", "coturno", "salto", "sapato", "sapatilha"]
	lk.cor_calcado = _pick(r, cfg.sapatos.pele if leather else cfg.sapatos.leve)
	lk.cor_blusa = _pick(r, colors)
	var neutrals: Array = cfg.bases.neutro
	match lk.calca:
		"calca_jeans", "bermuda_jeans": neutrals = cfg.bases.jeans
		"sarja", "calca_cargo", "pescador": neutrals = cfg.bases.sarja
		"bermuda_corrida", "calca_moletom", "legging", "short": neutrals = cfg.bases.esporte
	lk.cor_calca = _pick(r, neutrals)
	if lk.blusa in ["pijama", "pijama_curto"]:
		lk.calca = "calca_pijama" if lk.blusa == "pijama" else "short_pijama"
		lk.cor_calca = lk.cor_blusa
		lk.oculos = ""
	if DB.clothes.pecas[lk.blusa].has("saia"):
		lk.calca = "nenhuma"  # vestido de peça única
	var pattern := _pick(r, spec.estampas)
	if lk.blusa == "flanela":
		pattern = "xadrez"
	elif lk.blusa == "jaqueta_jeans":
		pattern = "liso"
		lk.cor_blusa = _pick(r, cfg.bases.jeans)
	if pattern != "liso":
		var accent := _pick(r, colors)
		var base := Color(lk.cor_blusa)
		if absf(Color(accent).get_luminance() - base.get_luminance()) < 0.14:
			accent = "#243443" if base.get_luminance() > 0.55 else "#E8E0CE"
		lk.estampa_blusa = {"tipo": pattern, "cor2": accent, "escala": r.randf_range(0.78, 1.45)}
		if lk.blusa in ["pijama", "pijama_curto"]:
			lk.estampa_calca = lk.estampa_blusa.duplicate()
	if r.randi_range(1, 100) <= int(spec.get("bone", 0)):
		lk.chapeu = "bone"
	if sun and lk.oculos == "" and r.randi_range(1, 100) <= int(spec.get("sol", 0)):
		lk.oculos = "sol"


static func outfit(p, options: Dictionary = {}) -> Dictionary:
	var ctx := context(p) if options.is_empty() else options
	var occasion := String(ctx.get("ocasiao", "casual"))
	var style := uniform_for(p.job) if occasion == "trabalho" else ""
	if not p.is_adult() and style != "escola":
		style = ""
		occasion = "chuva" if occasion == "chuva" else "juvenil"
	elif style == "" and occasion == "trabalho":
		occasion = "formal"
	var seed_id := absi(hash([p.id, DB.cfg("semente", 2026)]))
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_id, occasion, _slot(p, ctx)])
	var lk: Dictionary = p.looks.duplicate()
	for field in ["chapeu", "cinto", "chinelo", "coldre", "estampa_blusa", "estampa_calca"]:
		lk.erase(field)
	lk.idade = p.age
	lk.sexo = p.sex
	var glasses: bool = lk.get("oculos") == "grau" or (p.age >= 8 and seed_id % 100 < (37 if p.age >= 48 else 11))
	lk.oculos = "grau" if glasses else ""
	var frames: Array = DB.wardrobe.armacoes
	lk.cor_oculos = frames[(seed_id / 100) % frames.size()]
	if style != "":
		_uniform(r, lk, style, ctx.get("chuva", false))
	else:
		var spec: Dictionary = DB.wardrobe.ocasioes.get(occasion, DB.wardrobe.ocasioes.casual)
		_personal(r, lk, spec, _palette(seed_id, ctx, spec), _sun(ctx))
	return lk
