extends RefCounted
## Leitura esportiva para o editor. O relatório contém estimativas de jogo,
## nunca uma identificação de escola, medidas corporais ou dados de carreira.
## Os pontos de referência arredondam a mediana e os quartis da amostra
## empacotada com pelo menos quinze minutos de exposição (572 registros).

const FAMILIES := {
	"boxe": ["boxe"],
	"kickboxing": ["kickboxing", "muay_thai", "dutch_kb", "karate", "kyokushin", "taekwondo", "sanda", "capoeira", "savate", "lethwei", "kudo", "kenpo"],
	"wrestling": ["wrestling", "folkstyle", "greco", "judo", "sambo", "combat_sambo", "kurash", "laamb", "shuai_jiao", "kushti", "bokh", "sumo"],
	"nogi": ["nogi", "bjj", "luta_livre", "catch", "shootfighting"],
}
const LABELS := {"boxe":"Boxe de volume", "kickboxing":"Chutes à distância", "wrestling":"Quedas e controle", "nogi":"Busca pela finalização"}
const PERCENT := ["str_acc", "str_def", "td_acc", "td_def", "leg_share", "ctrl_share", "leg_acc"]
const RATES := {"slpm":"sig", "sapm":"opp_sig", "pace":"sig_att", "td_avg":"td", "td_attempts":"td_att", "sub_avg":"sub", "kd_avg":"kd", "opp_kd_avg":"opp_kd"}
const RATIOS := {
	"str_acc":["sig", "sig_att"], "str_def":["opp_sig", "opp_sig_att"],
	"td_acc":["td", "td_att"], "td_def":["opp_td", "opp_td_att"],
	"leg_share":["leg_att", "sig_att"], "leg_acc":["leg", "leg_att"], "ctrl_share":["ctrl", "s"],
}
const SKILLS := ["maos", "chutes", "defesa", "queda", "def_queda", "por_cima", "finalizacao", "potencia"]


## -1 representa dado ausente. Zero tentativas e zero acertos em vinte
## tentativas têm significados diferentes para a precisão da técnica.
static func _num(value: Variant, limit: float = 1e7) -> float:
	if not (value is float or value is int):
		return -1.0
	var number := float(value)
	return number if is_finite(number) and number >= 0.0 and number <= limit else -1.0


static func _metrics(sample: Dictionary, seconds: int) -> Dictionary:
	var out := {}
	var profile: Dictionary = sample.metrics if sample.get("metrics") is Dictionary else sample
	for key: String in RATES:
		var total := _num(sample.get(RATES[key]))
		var rate := _num(profile.get(key), 100.0)
		if seconds > 0 and total >= 0.0:
			var unit := 60.0 if key in ["slpm", "sapm", "pace"] else 900.0
			rate = total * unit / seconds
		if rate >= 0.0 and rate <= 100.0:
			out[key] = rate
	for key: String in PERCENT:
		var pair: Array = RATIOS[key]
		var hits := _num(sample.get(pair[0]))
		var tries := _num(sample.get(pair[1]))
		var rate := _num(profile.get(key), 1.0)
		if tries == 0.0:
			continue
		if hits >= 0.0 and tries > 0.0:
			if hits > tries:
				continue
			rate = hits / tries
			if key in ["td_def", "str_def"]:
				rate = 1.0 - rate
		# As fichas podem exibir 0% para uma categoria sem exposição.
		if rate >= 0.0 and not (tries < 0.0 and rate == 0.0 and key in ["td_acc", "td_def"]):
			out[key] = rate
	return out


static func _confidence(n: int, seconds: int, m: Dictionary) -> int:
	if m.is_empty():
		return 0
	# Duração e número de adversários limitam a confiança de forma
	# independente. O perfil online sem duração tem um teto mais baixo.
	var fights := float(n) / (n + 2.5)
	var exposure := float(seconds) / (seconds + 1350.0) if seconds > 0 else 0.56
	var coverage := 0
	for k: String in ["slpm", "sapm", "str_acc", "str_def", "td_avg", "td_def", "sub_avg", "leg_share", "ctrl_share", "kd_avg"]:
		coverage += int(m.has(k))
	var value := 100.0 * sqrt(fights * exposure) * (0.34 + 0.066 * coverage)
	if n == 0:
		return mini(16, m.size() * 2)
	if n < 3 or (seconds > 0 and seconds < 900):
		return mini(29, roundi(value))
	return roundi(value)


## Regride cada taxa em direção à referência da liga de acordo com o
## denominador correspondente. O relatório conserva também as taxas brutas.
static func _adjusted(raw: Dictionary, d: Dictionary, n: int, seconds: int) -> Dictionary:
	var refs := {"slpm":4.0, "sapm":3.65, "pace":8.3, "str_acc":0.48, "str_def":0.54, "td_avg":1.25,
		"td_attempts":3.3, "sub_avg":0.35, "td_acc":0.38, "td_def":0.68, "leg_share":0.085,
		"leg_acc":0.82, "ctrl_share":0.17, "kd_avg":0.32, "opp_kd_avg":0.32}
	var priors := {"td_acc":16.0, "td_def":16.0, "leg_acc":35.0, "str_acc":220.0, "str_def":220.0, "leg_share":140.0}
	for k: String in raw:
		var prior := 2700.0 if k in ["kd_avg", "opp_kd_avg", "sub_avg"] else 1350.0
		var volume := float(seconds)
		if priors.has(k):
			volume = _num(d.get(RATIOS[k][1]))
			prior = priors[k]
		var weight := volume / (volume + prior) if volume > 0.0 else float(n) / (n + 4.0)
		refs[k] = lerpf(float(refs[k]), float(raw[k]), weight)
	return refs


## Cada índice é independente. Poucas tentativas de queda não provam
## que o atleta é boxeador, nem tempo de controle sozinho prova wrestling.
static func _scores(m: Dictionary, v: Dictionary) -> Dictionary:
	var scores := {"boxe":0, "kickboxing":0, "wrestling":0, "nogi":0}
	if m.has("leg_share"):
		scores.kickboxing = roundi(100.0 * smoothstep(0.055, 0.188, v.leg_share))
		if m.has("slpm"):
			var rhythm := smoothstep(2.65, 5.45, v.slpm)
			var hands := 1.0 - smoothstep(0.042, 0.135, v.leg_share)
			scores.boxe = roundi(100.0 * rhythm * hands * (1.0 - 0.50 * smoothstep(1.6, 4.2, v.td_avg)))
	if m.has("td_avg") or m.has("td_attempts"):
		var landed := smoothstep(0.4, 3.65, v.td_avg)
		var entries := smoothstep(1.5, 9.0, v.td_attempts)
		var control := smoothstep(0.08, 0.42, v.ctrl_share)
		var mix := 0.58 * landed + 0.26 * entries + 0.16 * control
		if not m.has("td_attempts"):
			mix = landed * (0.85 + 0.15 * control)
		scores.wrestling = roundi(100.0 * mix)
	if m.has("sub_avg"):
		scores.nogi = roundi(100.0 * smoothstep(0.12, 1.28, v.sub_avg))
	return scores


## Exposição nas duas direções, sem tratar só o volume ou a sequência
## de vitórias e derrotas como sinal de trocação aberta.
static func _chaos(m: Dictionary, v: Dictionary) -> int:
	if not m.has("slpm") or not m.has("sapm"):
		return 0
	var two_way := smoothstep(3.15, 6.0, minf(v.slpm, v.sapm))
	var exposure := 1.0 - smoothstep(0.34, 0.59, v.str_def)
	var swings := smoothstep(0.25, 1.15, minf(v.kd_avg, v.opp_kd_avg))
	var score := 0.76 * two_way + 0.14 * exposure + 0.10 * swings
	if m.has("open_share"):
		score = lerpf(score, m.open_share, 0.22)
	return roundi(100.0 * score)


## O catálogo traz os acertos de cada lado depois do evento (colunas
## 7 e 8). As seis colunas do arquivo antigo não trazem essas contagens.
## Não extrapolar a taxa de uma luta encerrada em poucos segundos.
static func _recent(sample: Dictionary, m: Dictionary) -> void:
	var recent: Variant = sample.get("history", sample.get("recent"))
	if not recent is Array:
		return
	var checked := 0
	var open := 0
	for bout: Variant in recent.slice(-5):
		if bout is Dictionary:
			# Histórico online traz as mesmas contagens por nome.
			bout = ["", "", "", "", bout.get("round"), bout.get("time"), "",
				bout.get("sig"), bout.get("opp_sig"), null, null]
		if not bout is Array or bout.size() < 11 or not bout[5] is String:
			continue
		var clock := String(bout[5]).split(":")
		if clock.size() != 2 or not clock[0].is_valid_int() or not clock[1].is_valid_int():
			continue
		var r := int(_num(bout[4], 5))
		var seconds := 60 * int(clock[0]) + int(clock[1])
		if r < 1 or seconds < 0 or seconds > 300 or int(clock[0]) < 0 or int(clock[1]) < 0 or int(clock[1]) >= 60:
			continue
		var elapsed := (r - 1) * 300 + seconds
		var low := minf(_num(bout[7]), _num(bout[8]))
		if low < 0.0 or elapsed < 180:
			continue
		checked += 1
		open += int(60.0 * low / elapsed >= 4.8)
	if checked >= 3:
		m.open_share = float(open) / checked
		m.recent_n = checked


static func _style(entry: Dictionary, key: String, fallback: String) -> String:
	var id: Variant = entry.get(key, entry.get(fallback, ""))
	return id if id is String and Styles.bases().has(id) else ""


static func _family(id: String) -> String:
	for family: String in FAMILIES:
		if id in FAMILIES[family]:
			return family
	return ""


static func _classify(r: Dictionary, entry: Dictionary) -> void:
	var first := _style(entry, "estilo", "base")
	var second := _style(entry, "estilo2", "base2")
	if second == first:
		second = ""
	r.base = first if not first.is_empty() else "mma"
	r.base2 = second
	var order: Array = r.scores.keys()
	order.sort_custom(func(a: String, b: String): return r.scores[a] > r.scores[b])
	var best: String = order[0]
	var other: String = order[1]
	var high := int(r.scores[best])
	var next := int(r.scores[other])
	r.specialist = r.can_apply and r.confidence >= 42 and high >= 67 and high - next >= 19 and r.chaos < 64
	if not r.ok:
		r.label = "Sem dados suficientes"
		r.summary = "Faltam estatísticas de luta para estimar o perfil."
	elif not r.can_apply:
		r.label = "Leitura preliminar"
		r.summary = "A amostra ainda é pequena para alterar a ficha."
	elif r.chaos >= 64:
		r.label = "Trocação aberta"
		r.summary = "Conecta e recebe golpes em ritmo alto."
	elif high >= 52:
		r.label = LABELS[best]
		r.summary = "A amostra favorece uma especialidade." if r.specialist else "O repertório combina mais de uma tendência."
	elif r.metrics.has("slpm") and r.metrics.has("sapm") and r.metrics.slpm > r.metrics.sapm + 1.25:
		r.label = "Trocação eficiente"
		r.summary = "Conecta mais golpes do que recebe."
	elif r.metrics.has("slpm") and r.metrics.slpm >= 4.9:
		r.label = "Trocação de volume"
		r.summary = "Mantém um ritmo alto de golpes por minuto."
	else:
		r.label = "MMA versátil" if r.metrics.size() >= 6 else "Perfil parcial"
		r.summary = "Nenhuma especialidade se destaca com segurança."
	if not r.can_apply or high < 52 or r.confidence < 34:
		return
	# Conservar uma arte declarada quando os mesmos números também
	# podem descrever outra escola (ex. jiu-jítsu com e sem quimono).
	if _family(first) == best:
		r.base = first
	elif r.specialist:
		r.base = second if _family(second) == best else best
		r.base2 = first if first not in ["", "mma"] else second
	elif _family(second) != best and second.is_empty():
		r.base2 = best
	if next >= 52 and r.base2 == "" and _family(r.base) != other:
		r.base2 = other
	if r.base == r.base2:
		r.base2 = ""


## Só sugerir notas com evidência direta. A soma da carreira, o queixo,
## o potencial, o coração e o QI ficam fora de alcance dessas estatísticas.
static func _grades(m: Dictionary, v: Dictionary, entry: Dictionary, confidence: int) -> Dictionary:
	var offsets := {}
	if m.has("str_acc") and m.has("slpm") and m.has("leg_share"):
		offsets.maos = ((v.str_acc - 0.48) * 34.0 + (v.slpm - 4.0) * 1.75) * (1.0 - v.leg_share)
	if m.has("leg_share") and m.has("leg_acc"):
		offsets.chutes = (v.leg_share - 0.085) * 47.0 + (v.leg_acc - 0.82) * 18.0
	if m.has("str_def"):
		offsets.defesa = (v.str_def - 0.54) * 39.0
	if m.has("td_acc") and m.has("td_avg"):
		offsets.queda = (v.td_avg - 1.25) * 1.7 + (v.td_acc - 0.38) * 17.0
	elif m.has("td_avg") and v.td_avg > 1.5:
		offsets.queda = (v.td_avg - 1.25) * 1.6
	if m.has("td_def"):
		offsets.def_queda = (v.td_def - 0.68) * 23.0
	if m.has("ctrl_share") and m.has("td_avg") and m.td_avg >= 0.6:
		offsets.por_cima = (v.ctrl_share - 0.17) * 24.0
	if m.has("sub_avg") and v.sub_avg >= 0.42:
		offsets.finalizacao = (v.sub_avg - 0.35) * 4.8
	if m.has("kd_avg"):
		offsets.potencia = (v.kd_avg - 0.32) * 5.0
	# Se a ficha do elenco também estiver presente, a referência é o
	# rascunho atual. Assim o treino da carreira entra na comparação.
	var supplied: Variant = entry.get("attrs", entry.get("atributos", entry))
	var attrs: Dictionary = supplied if supplied is Dictionary else {}
	var level := _num(entry.get("level", entry.get("nivel")), 100.0)
	var result := {}
	for key: String in offsets:
		var before := _num(attrs.get(key), 100.0)
		var original := before if before >= 1.0 else (level if level >= 1.0 else 70.0)
		var change := roundi(clampf(float(offsets[key]), -9.0, 9.0) * confidence / 100.0)
		var after := clampi(roundi(original) + change, 1, 100)
		if after != roundi(original):
			result[key] = after
	return result


static func _display(number: float, decimals: int = 1) -> String:
	return String.num(number, decimals).replace(".", ",")


static func _reasons(r: Dictionary) -> Array[String]:
	var m: Dictionary = r.metrics
	var reasons: Array[String] = []
	if m.has("td_avg") and (m.td_avg >= 1.6 or not m.has("slpm")):
		var text := _display(m.td_avg) + " quedas por 15 min"
		if m.has("td_acc"):
			text += " · " + _display(100.0 * m.td_acc, 0) + "% de acerto"
		reasons.append(text)
	if m.has("sub_avg") and m.sub_avg >= 0.6:
		reasons.append(_display(m.sub_avg) + " tentativas de finalização por 15 min")
	if m.has("slpm") and m.has("sapm"):
		reasons.append("%s golpes conectados e %s recebidos por min" % [_display(m.slpm), _display(m.sapm)])
	elif m.has("slpm"):
		reasons.append(_display(m.slpm) + " golpes conectados por min")
	if r.chaos >= 64 and m.has("open_share"):
		reasons.append("Trocação intensa em %d de %d lutas recentes" % [roundi(m.open_share * m.recent_n), m.recent_n])
	if m.has("leg_share"):
		reasons.append(_display(m.leg_share * 100.0, 0) + "% dos golpes tentados miraram as pernas")
	if m.has("ctrl_share"):
		reasons.append(_display(m.ctrl_share * 100.0, 0) + "% do tempo no controle")
	for k: String in ["str_acc", "str_def", "td_def"]:
		if m.has(k) and reasons.size() < 4:
			var name: String = {"str_acc":"de precisão nos golpes", "str_def":"de defesa em pé", "td_def":"de defesa de quedas"}[k]
			reasons.append(_display(m[k] * 100.0, 0) + "% " + name)
	if reasons.is_empty() and m.has("sub_avg"):
		reasons.append(_display(m.sub_avg) + " tentativas de finalização por 15 min")
	if reasons.is_empty() and m.has("sapm"):
		reasons.append(_display(m.sapm) + " golpes recebidos por min")
	return reasons.slice(0, 4)


static func analyze(sample: Dictionary, entry: Dictionary = {}) -> Dictionary:
	var n := maxi(0, int(_num(sample.get("n"), 1000.0)))
	var seconds := maxi(0, int(_num(sample.get("s"))))
	var m := _metrics(sample, seconds)
	# O perfil sem estatísticas do fornecedor traz uma série de 0.00
	# em todas as médias. Não virar nota baixa de defesa ou precisão.
	if seconds == 0 and not m.values().any(func(v: float): return v > 0.0):
		m.clear()
	var v := _adjusted(m, sample, n, seconds)
	var confidence := _confidence(n, seconds, m)
	var warnings: Array[String] = []
	var ok := not m.is_empty()
	var can_apply := ok and n >= 3 and (seconds >= 900 or not sample.has("s")) and m.size() >= 2
	if ok:
		_recent(sample, m)
	if ok and not can_apply:
		warnings.append("Para aplicar, reúna três lutas, dois indicadores e ao menos 15 min quando houver duração.")
	if seconds == 0 and ok:
		warnings.append("Sem duração total, a confiança é menor.")
	elif ok and not m.has("leg_share"):
		warnings.append("Sem alvos dos golpes, a escola de trocação fica em aberto.")
	var report := {"ok":ok, "can_apply":can_apply, "n":n, "seconds":seconds, "confidence":confidence,
		"label":"", "summary":"", "reasons":[], "warnings":warnings, "base":"", "base2":"",
		"specialist":false, "chaos":_chaos(m, v), "metrics":m, "scores":_scores(m, v), "attrs":{}}
	_classify(report, entry)
	report.set_style = report.base != "mma" or report.base2 != ""
	report.reasons = _reasons(report)
	if can_apply:
		report.attrs = _grades(m, v, entry, confidence)
	return report


static func apply_to(f: Fighter, report: Dictionary) -> void:
	if f == null or report.get("can_apply") != true or report.get("ok") != true:
		return
	var primary := _style(report, "base", "base")
	var second := _style(report, "base2", "base2")
	if not primary.is_empty() and report.get("set_style", false):
		f.base = primary
		f.base2 = second if second != primary else ""
	if report.get("attrs") is Dictionary:
		for key: String in SKILLS:
			var value := _num(report.attrs.get(key), 100.0)
			if value >= 1.0 and (not f.attrs.has(key) or absf(f.a(key) - value) <= 9.5):
				f.attrs[key] = roundi(value)


static func preview(f: Fighter, report: Dictionary) -> Fighter:
	if f == null:
		return null
	# O empacotador de save arredonda atributos e atualiza o cache de
	# histórico. A prévia deve conservar até o progresso fracionário.
	var copy := Fighter.new()
	for field: Dictionary in f.get_property_list():
		if not (int(field.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var value: Variant = f.get(field.name)
		copy.set(field.name, value.duplicate(true) if value is Dictionary or value is Array else value)
	apply_to(copy, report)
	return copy
