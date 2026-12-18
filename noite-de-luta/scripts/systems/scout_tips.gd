class_name ScoutTips
extends RefCounted
## Destaques e dicas da busca de talentos (3.36).
##
## Destaques: quem venceu nas últimas semanas e ainda está livre para a casa (ScoutNetwork.available),
## com o motivo (nocaute no 1º round, vitória sobre um favorito, sequência, invencibilidade).
##
## Dicas: o que a casa faria agora na busca, assinado pelo assistente quando o empresário tem um,
## senão pelo olheiro (ou pelo departamento, no presidente). Quem assina erra: o olho para talento
## do assistente (ou a qualidade do olheiro) mexe na ordem dos nomes, sempre para o mesmo lado.
## Cada dica é {t, act, arg}; act: "open" (id), "brief" ({div, perfil}), "region" (reg) ou "staff".
## Nada aqui sorteia nem muda o mundo: consultar não altera a semana seguinte.

const WEEKS := 6

static var _cache := {}
static var _cache_key := ""


static func _key(w: GameWorld) -> String:
	return "%d:%d:%d:%s:%d" % [w.get_instance_id(), w.week, w.user_team_id, w.role, w.fighters.size()]


# --- Destaques ----------------------------------------------------------------------------

## [{id, why, score}] dos melhores, do maior para o menor.
static func highlights(w: GameWorld, n: int = 5) -> Array:
	var key := _key(w)
	if key != _cache_key:
		_cache = {}
		_cache_key = key
	if not _cache.has("hl"):
		_cache["hl"] = _scan(w)
	return (_cache["hl"] as Array).slice(0, n)


static func _scan(w: GameWorld) -> Array:
	var rows: Array = []
	for f: Fighter in w.fighters.values():
		if f.history.is_empty() or not ScoutNetwork.available(w, f):
			continue
		var h: Dictionary = f.history.back()
		if String(h.get("res", "")) != "V" or w.week - int(h.get("week", -999)) > WEEKS:
			continue
		var lv := float(f.level())
		var opp := w.fighter(int(h.get("opp", -1)))
		var gap := float(opp.level()) - lv if opp != null else 0.0
		var method := String(h.get("method", ""))
		var finish := method in ["KO", "TKO", "FIN"]
		var rd := int(h.get("round", 3))
		var score := lv * 0.55 + float(h.get("pf", 60)) * 0.35 + clampf(gap, 0.0, 15.0) + minf(float(f.streak), 6.0) * 1.5
		if finish:
			score += 8.0 if rd == 1 else 4.0
		if w.age_of(f) <= 24:
			score += 3.0
		rows.append({"id": f.id, "why": _why(f, h, opp, gap, finish, rd), "score": score, "week": int(h.get("week", 0))})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.score) > float(b.score) if not is_equal_approx(float(a.score), float(b.score)) else int(a.id) < int(b.id))
	return rows.slice(0, 40)


static func _why(f: Fighter, h: Dictionary, opp: Fighter, gap: float, finish: bool, rd: int) -> String:
	var method := String(h.get("method", ""))
	if finish and rd == 1:
		return I18n.t("Finalizou no 1º round") if method == "FIN" else I18n.t("Nocaute no 1º round")
	if opp != null and gap >= 6.0:
		return I18n.t("Venceu um favorito: %s") % opp.short_name()
	if f.streak >= 4:
		return I18n.t("%d vitórias seguidas") % f.streak
	if f.is_pro() and int(f.record.get("l", 0)) == 0 and int(f.record.get("w", 0)) >= 5:
		return I18n.t("Invicto: %d-0") % int(f.record.get("w", 0))
	if finish:
		return (I18n.t("Finalizou no %dº round") if method == "FIN" else I18n.t("Nocaute no %dº round")) % rd
	if float(h.get("pf", 0)) >= 75.0:
		return I18n.t("Grande atuação")
	return I18n.t("Vitória por decisão")


# --- Dicas --------------------------------------------------------------------------------

## Quem assina as dicas.
static func signer(w: GameWorld) -> String:
	var a := Assistant.who(w)
	if not a.is_empty():
		return String(a.get("name", I18n.t("O assistente")))
	return Scouting.scout_name(w)


## Título do bloco: do assistente, do olheiro ou do departamento.
static func title(w: GameWorld) -> String:
	if not Assistant.who(w).is_empty():
		return I18n.t("Dicas do assistente")
	if Scouting.quality(w) <= 0.0:
		return I18n.t("Dicas")
	if w.is_president():
		return I18n.t("Dicas do departamento")
	return I18n.t("Dicas do olheiro")


## O quanto quem assina enxerga (0–100).
static func eye(w: GameWorld) -> float:
	var a := Assistant.who(w)
	if not a.is_empty():
		return Assistant.attr(w, "olho")
	return Scouting.quality(w)


## A nota como quem assina a enxerga: a margem do relatório com o erro fixo do olho dele.
static func seen(w: GameWorld, f: Fighter) -> float:
	var who := str(Assistant.who(w).get("id", "olheiro"))
	var noise := float(absi(hash([f.id, who, "dica"])) % 2001) / 1000.0 - 1.0
	return ScoutReport.margin(w, f) + noise * (100.0 - eye(w)) * 0.12


static func tips(w: GameWorld, n: int = 3) -> Array:
	var key := _key(w)
	if key != _cache_key:
		_cache = {}
		_cache_key = key
	if not _cache.has("tips"):
		_cache["tips"] = _build(w)
	return (_cache["tips"] as Array).slice(0, n)


static func _build(w: GameWorld) -> Array:
	var out: Array = []
	var q := Scouting.quality(w)
	if q <= 0.0:
		if not w.is_president():
			out.append({"t": I18n.t("Sem olheiro, a equipe só conhece quem aparece no noticiário. Contrate um."), "act": "staff", "arg": {}})
		return out
	var pool := _pool(w)
	# 1. O nome para fechar agora.
	var best: Fighter = null
	var best_v := -999.0
	for f: Fighter in pool:
		var g := ScoutReport.grade(w, f)
		if not g in ["A", "B"]:
			continue
		if not w.is_president() and Signing.block_reason(w, f) != "":
			continue
		if w.is_president() and g != "A" and Promotions.openings(w, f.division) <= 0:
			continue
		var v := seen(w, f)
		if v > best_v:
			best_v = v
			best = f
	if best != null:
		var g := ScoutReport.grade(w, best)
		var line := I18n.t("Eu fecharia com %s agora: nota %s, %d anos, %s.") % [best.display_name(), g, w.age_of(best), Matchmaker.division_short(best.division)]
		if w.is_president():
			var open := Promotions.openings(w, best.division)
			line = I18n.t("%s merece vaga no %s: nota %s.") % [best.display_name(), Matchmaker.division_short(best.division), g]
			if open > 0:
				line += " " + I18n.t("Vagas abertas: %d.") % open
		out.append({"t": line, "act": "open", "arg": {"id": best.id}})
	# 2. Observar quem parece bom mas ainda é só impressão.
	if Scouting.slots_used(w) < Scouting.max_jobs(w):
		var look: Fighter = null
		var look_v := -999.0
		for f: Fighter in pool:
			if f == best or Scouting.knowledge(w, f) >= 0.5 or not Scouting.job_of(w, f).is_empty() or Scouting.block_reason(w, f) != "":
				continue
			if not ScoutReport.grade(w, f) in ["A", "B", "C"]:
				continue
			var v := seen(w, f)
			if v > look_v:
				look_v = v
				look = f
		if look != null:
			out.append({"t": I18n.t("Tem olheiro livre. Mande ver %s de perto: a primeira impressão é boa, mas ainda é só impressão.") % look.display_name(), "act": "open", "arg": {"id": look.id}})
	# 3. Onde a rede rende pouco.
	var reg := _weak_region(w)
	if reg != "":
		out.append({"t": I18n.t("Os destaques têm saído da %s e a rede lá é fraca. Vale pôr foco.") % ScoutNetwork.region_name(reg), "act": "region", "arg": {"reg": reg}})
	# 4. Pedido de busca para o buraco do elenco.
	if ScoutNetwork.brief_block(w, "") == "":
		var hole := _hole(w)
		if not hole.is_empty():
			out.append(hole)
	# 5. Quem pode sair da lista.
	for id in w.followed:
		var f := w.fighter(int(id))
		if f == null or Scouting.knowledge(w, f) < 0.5 or ScoutReport.grade(w, f) != "E" or w.is_user_fighter(f):
			continue
		out.append({"t": I18n.t("Pode parar de seguir %s: o relatório fechou em nota E.") % f.short_name(), "act": "open", "arg": {"id": f.id}})
		break
	return out


## Quem as dicas consideram: indicações, destaques e alvos seguidos, ainda livres.
static func _pool(w: GameWorld) -> Array:
	var ids := {}
	for x: Dictionary in w.scouting.get("finds", []):
		ids[int(x["id"])] = true
	for r: Dictionary in highlights(w, 20):
		ids[int(r.id)] = true
	for id in w.followed:
		ids[int(id)] = true
	var out: Array = []
	for id: int in ids:
		var f := w.fighter(id)
		if f != null and ScoutNetwork.available(w, f):
			out.append(f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	return out


## A região de onde mais saem destaques, com rede fraca e vaga de foco sobrando.
static func _weak_region(w: GameWorld) -> String:
	if ScoutNetwork.focus(w).size() >= ScoutNetwork.slots(w):
		return ""
	var count := {}
	for r: Dictionary in highlights(w, 20):
		var reg := ScoutNetwork.region_of(w.fighter(int(r.id)))
		count[reg] = int(count.get(reg, 0)) + 1
	var pick := ""
	var most := 2
	for reg: String in ScoutNetwork.REGIONS:
		if ScoutNetwork.focus(w).has(reg) or ScoutNetwork.coverage(w, reg) >= 40.0:
			continue
		if int(count.get(reg, 0)) > most:
			most = int(count.get(reg, 0))
			pick = reg
	return pick


## O buraco do elenco: no presidente, a categoria com mais vagas; no empresário, a equipe abaixo
## do tamanho que a academia comporta.
static func _hole(w: GameWorld) -> Dictionary:
	if w.is_president():
		var div := ""
		var most := 0
		for d: Dictionary in Promotions.divisions(w):
			var n := Promotions.openings(w, String(d.id))
			if n > most:
				most = n
				div = String(d.id)
		if div == "":
			return {}
		return {"t": I18n.t("O %s tem %s. Peça uma busca de atletas prontos para lutar.") % [Matchmaker.division_short(div), Fmt.plural(most, "vaga aberta", "vagas abertas")],
			"act": "brief", "arg": {"div": div, "perfil": "pronto"}}
	if w.user_fighters().size() >= Assistant.roster_target(w) or not ScoutNetwork.briefs(w).is_empty():
		return {}
	return {"t": I18n.t("Cabe mais gente na equipe. Peça ao olheiro uma busca de promessas."), "act": "brief", "arg": {"div": "", "perfil": "promessa"}}
