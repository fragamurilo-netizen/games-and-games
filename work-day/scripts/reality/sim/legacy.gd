extends RefCounted


const D = preload("res://scripts/reality/sim/defs.gd")
const Cast = preload("res://scripts/reality/sim/cast_gen.gd")
const TRACE := [D.AFIN, D.CONF, D.RESP, D.ADMI, D.RESS, D.RIVA, D.CRED]


static func return_cast(previous: RefCounted, as_player: int, sd: int) -> Dictionary:
	if not previous.finished or previous.champion < 0 or as_player < -1 or as_player >= previous.cast.size(): return {}
	var edition: int = int(previous.cfg.get("edicao", 1)) + 1
	var root: String = previous.cfg.get("franquia", previous.cfg.get("programa", "VIGIADOS"))
	var rules: Dictionary = previous.defaults()
	for k: String in rules: rules[k] = previous.cfg.get(k, rules[k])
	for k in ["tema", "decor"]:
		if previous.cfg.has(k): rules[k] = previous.cfg[k]
	rules.franquia = root
	rules.edicao = edition
	rules.legado = []
	var cards := []
	for p: RefCounted in previous.cast:
		var profile := Cast.card(p)
		var last: Dictionary = p.bio.get("carreira", {})
		var points: int = int(last.get("titulos", 0)) + int(p.id == previous.champion)
		profile.bio.carreira = {"titulos": points, "edicoes": edition - 1, "dias": int(last.get("dias", 0)) + int(p.st.dias),
			"vitorias": int(last.get("vitorias", 0)) + int(p.st.vitorias), "seguidores": int(p.st.seguidores)}
		cards.append(profile)
		var record := {"segmentos": [], "rel": [], "fama": previous.audience.popularity(p.id), "venceu": p.id == previous.champion}
		for op: PackedFloat32Array in previous.audience.op: record.segmentos.append(op[p.id])
		for other: RefCounted in previous.cast:
			var trace := []
			if p != other:
				for k: int in TRACE: trace.append(p.rel[other.id][k])
			record.rel.append(trace)
		rules.legado.append(record)
	return {"modo": "participante" if as_player >= 0 else "espectador", "programa": root + " · " + str(edition),
		"regras": rules, "seed": sd if sd != previous.seed_v else sd + 1, "jogador": as_player, "elenco": cards}


static func inherit_season(s: RefCounted) -> void:
	var past: Array = s.cfg.get("legado", [])
	s.cfg.erase("legado")
	if past.size() != s.cast.size(): return
	for p: RefCounted in s.cast:
		var memo: Dictionary = past[p.id]
		var prev: Dictionary = p.bio.carreira
		p.st.seguidores = maxi(p.st.seguidores, mini(5000000, int(prev.seguidores * 0.64)))
		for j in mini(s.audience.op.size(), memo.segmentos.size()):
			var shift: float = memo.segmentos[j] * 0.29
			s.audience.op[j][p.id] = clampf(s.audience.op[j][p.id] + shift, -0.62, 0.62)
		var best := -1
		var weight := 0.16
		for q: RefCounted in s.cast:
			if p == q: continue
			var r: Array = memo.rel[q.id]
			var rel: PackedFloat32Array = p.rel[q.id]
			var strength: float = 0.25 + p.t("apego") * 0.17
			for n in TRACE.size():
				var k: int = TRACE[n]
				var factor: float = 0.41 - 0.25 * p.t("perdao") if k in [D.RESS, D.RIVA] else strength
				rel[k] = lerpf(rel[k], float(r[n]), factor)
			p.rel[q.id] = rel
			if past[q.id].venceu:
				p.belief_threat[q.id] = minf(1.0, p.belief_threat[q.id] + 0.14)
			var val: float = 0.55 * r[0] + 0.25 * r[1] - 0.52 * r[4] - 0.19 * r[5]
			if absf(val) > absf(weight):
				weight = val
				best = q.id
		if best >= 0:
			var feeling := "carinho" if weight > 0 else "desconfianca"
			s.social.remember(p, "conversa", [p.id, best], weight, 0.66, feeling, 0.88, -1, {"edicao": s.cfg.edicao - 1}, 0.53, "S")
			prev.reencontro = best
			prev.positivo = weight > 0
		s.strat.choose_style(p)
