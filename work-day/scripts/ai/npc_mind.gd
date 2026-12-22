class_name NpcMind
extends RefCounted
## Memória de episódios e postura de uma pessoa diante de quem fala com ela. Cada coisa que o
## chefe faz vira um episódio com valência (-1 ruim, +1 bom), força e se foi em público. A
## postura (raiva, gratidão, confiança, medo, carinho, intimidade) sai da soma desses episódios,
## que vão esmaecendo com os dias; orgulho faz guardar rancor, empatia faz perdoar mais rápido.

const MAX_EP := 40


static func remember(e: Employee, day: int, minute: float, kind: String, valence: float, strength := 1.0, public := false, about := "") -> void:
	var eps: Array = e.mente.get("episodios", [])
	eps.push_front({"dia": day, "min": minute, "tipo": kind, "val": clampf(valence, -1.0, 1.0),
		"forca": strength, "publico": public, "sobre": about})
	if eps.size() > MAX_EP:
		eps.pop_back()
	e.mente["episodios"] = eps


const PEER := ["briga"]      # aconteceu entre colegas: azeda o dia, mas não é culpa da chefia


static func episodes(e: Employee) -> Array:
	return e.mente.get("episodios", [])


static func decay(e: Employee, ep: Dictionary, day: int) -> float:
	var days := maxf(0.0, float(day - int(ep["dia"])))
	var hold := 0.55 + e.t("orgulho") * 0.3 - e.t("empatia") * 0.15 if float(ep["val"]) < 0.0 else 0.6 + e.t("lealdade") * 0.25
	return pow(clampf(hold, 0.3, 0.92), days)


static func posture(e: Employee, day: int) -> Dictionary:
	## Como a pessoa se sente em relação ao chefe agora, de 0 a 1.
	var neg := 0.0
	var pos := 0.0
	var humil := 0.0
	var last_neg := ""
	var last_pos := ""
	for ep: Dictionary in episodes(e):
		var w := float(ep["forca"]) * decay(e, ep, day) * (1.5 if ep["publico"] and float(ep["val"]) < 0.0 else 1.0)
		if str(ep["tipo"]) in PEER:
			neg += maxf(0.0, -float(ep["val"])) * w * 0.2
			continue
		if float(ep["val"]) < 0.0:
			neg += -float(ep["val"]) * w
			if last_neg == "":
				last_neg = str(ep["tipo"])
			if ep["publico"]:
				humil += w
		else:
			pos += float(ep["val"]) * w
			if last_pos == "":
				last_pos = str(ep["tipo"])
	var raiva := clampf(neg * (0.35 + e.t("orgulho") * 0.4 + e.t("temperamento") * 0.25) - pos * 0.12, 0.0, 1.0)
	raiva = maxf(raiva, clampf((0.5 - e.v("simpatia")) * 0.8 + (e.v("estresse") - 0.6) * 0.5, 0.0, 1.0))
	var caps := maxf(1.0, float(e.capitulos.size()))
	return {
		"raiva": raiva,
		"gratidao": clampf(pos * 0.3, 0.0, 1.0),
		"confia": clampf(e.v("simpatia") * 0.55 + e.v("respeito") * 0.25 + e.t("lealdade") * 0.2 - raiva * 0.3, 0.0, 1.0),
		"medo": e.v("medo"),
		"carinho": clampf(e.atracao_chefe * (0.6 + e.t("romantismo") * 0.4) + (0.3 if e.caso else 0.0) - (0.4 if e.recusou else 0.0), 0.0, 1.0),
		"intimidade": clampf(e.capitulos_vistos / caps * 0.6 + e.conhecidos.size() * 0.05, 0.0, 1.0),
		"humilhado": clampf(humil * 0.4, 0.0, 1.0),
		"ultimo_ruim": last_neg,
		"ultimo_bom": last_pos,
	}


static func recent(e: Employee, day: int, kinds: Array, max_days := 2) -> Dictionary:
	for ep: Dictionary in episodes(e):
		if day - int(ep["dia"]) > max_days:
			break
		if kinds.is_empty() or str(ep["tipo"]) in kinds:
			return ep
	return {}


static func count(e: Employee, kind: String, day: int, max_days := 3) -> int:
	var n := 0
	for ep: Dictionary in episodes(e):
		if day - int(ep["dia"]) <= max_days and str(ep["tipo"]) == kind:
			n += 1
	return n
