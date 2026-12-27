extends RefCounted


static func values(traits: Dictionary, custom: Dictionary, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_v, "linguagem"])
	var confidence := float(traits.get("autoconfianca", 0.5))
	var energy := float(traits.get("impulsividade", 0.5))
	var social := float(traits.get("extroversao", 0.5))
	var humor := float(traits.get("humor", 0.5))
	var base := {
		"postura": 0.18 + 0.46 * confidence + 0.18 * float(traits.get("orgulho", 0.5)),
		"passo": 0.21 + 0.25 * confidence + 0.33 * energy,
		"bracos": 0.15 + 0.39 * energy + 0.31 * social,
		"quadril": 0.3 + 0.4 * social,
		"gesto": 0.08 + 0.54 * social + 0.3 * humor,
		"contato": 0.29 + 0.47 * confidence + 0.23 * social - 0.28 * float(traits.get("inseguranca", 0.5)),
		"expressao": 0.07 + 0.33 * humor + 0.24 * social + 0.29 * float(traits.get("sensibilidade", 0.5)),
		"sorriso": 0.2 + 0.42 * humor
	}
	for key: String in base:
		var n := clampf(float(base[key]) + rng.randf_range(-0.17, 0.17), 0.0, 1.0)
		var fixed: Variant = custom.get(key, null)
		base[key] = clampf(float(fixed), 0.0, 1.0) if (fixed is float or fixed is int) and is_finite(float(fixed)) else n
	return base


static func apply(style: Dictionary, values_now: Dictionary, hand: String) -> void:
	var p := (float(values_now.postura) - 0.5) * 2.0
	style.coluna = 0.3 * style.coluna - 6.0 * p
	style.peito = 0.28 * style.peito - 3.1 * p
	style.cabeca = 0.75 * style.cabeca + 2.85 * p
	style.passo = lerpf(0.88, 1.13, values_now.passo)
	style.braco = lerpf(0.53, 1.3, values_now.bracos)
	style.quadril = lerpf(0.12, 1.14, values_now.quadril)
	style.gesto = lerpf(0.24, 1.54, values_now.gesto)
	style.contato = values_now.contato
	style.expressao = values_now.expressao
	style.sorriso = values_now.sorriso
	if hand in ["esquerda", "direita"]:
		style.mao = 1 if hand == "esquerda" else -1
