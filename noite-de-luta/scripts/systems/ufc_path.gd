class_name UfcPath
extends RefCounted
## Radar de prospectos (3.31): quem está fora do UFC e o que falta para o contrato.
##
## Usa as mesmas regras da contratação (Promotions: `_candidate`, `prospect_score` e a vaga do mês
## em `_scout_month`; Contender Series em `dwcs_eligible`), só que mostra cada degrau: quem está
## pronto e espera vaga, quem está perto e o que falta, e quem ainda está longe. O radar de cada
## categoria fica guardado no começo do mês (`w.scouting.radar`) para mostrar quem subiu ou caiu;
## quem o jogador segue (ou é da equipe dele) e fica pronto vira notícia.

## Nota do modo clássico. No elenco completo vale Promotions.direct_path.
const READY_SCORE := 62
const BOARD_N := 30

static var _cache := {}


## O degrau de um atleta: {"stage": dentro | pronto | perto | longe | fora, "label", "missing": [],
## "route": [], "score"}.
static func status(w: GameWorld, f: Fighter) -> Dictionary:
	var out := {"stage": "longe", "label": "", "missing": [], "route": [], "score": 0}
	if f == null or f.retired:
		out.stage = "fora"
		out.label = "Aposentado"
		return out
	if Promotions.on_roster(w, f):
		out.stage = "dentro"
		out.label = "No UFC"
		return out
	if not f.is_pro():
		out.label = "Amador"
		out.missing.append("estrear como profissional")
		return out
	if Leagues.signed(f) or Rival.signed(f):
		out.stage = "fora"
		out.label = "Com contrato em outra liga"
		out.missing.append("terminar o contrato de lá")
		return out
	if not Promotions.has_division(w, f.division):
		out.stage = "fora"
		out.label = "Categoria que o UFC não tem"
		var down := WeightPlan.neighbor(f, -1)
		if down != "":
			out.missing.append("descer para os %s" % Matchmaker.division_name(down, true))
		return out
	var age := w.age_of(f)
	if age > 39:
		out.stage = "fora"
		out.label = "Passou da idade que o UFC contrata"
		return out
	var wins := int(f.record.w)
	var losses := int(f.record.l)
	var idle := w.week - f.last_fight_week
	var belt := Promotions._holds_cont_belt(w, f)
	var score := Promotions.prospect_score(w, f)
	out.score = roundi(score)
	var missing: Array = out.missing
	if Promotions._waiting(w, f):
		missing.append("duas vitórias fora desde a saída do UFC (ou o cinturão do circuito)")
	if not belt:
		if wins < 3:
			missing.append(Fmt.plural(3 - wins, "vitória como profissional", "vitórias como profissional"))
		if wins <= losses:
			missing.append("cartel positivo")
		if idle > 60:
			missing.append("voltar a lutar")
	if f.streak < 1 and (not belt or Promotions.expanded(w)):
		missing.append("voltar a vencer")
	if f.suspension > 12 or int(f.injury.get("weeks", 0)) > 12:
		missing.append("voltar da lesão" if f.suspension <= 12 else "cumprir a suspensão")
	var route: Array = out.route
	if Promotions.dwcs_eligible(w, f):
		route.append("Contender Series (agosto a outubro)")
	var finishes := int(f.record.get("ko_w", 0)) + int(f.record.get("sub_w", 0))
	if wins >= 4 and finishes * 2 >= wins:
		route.append("Finaliza com frequência: isso abre os olhos do UFC")
	if Promotions.expanded(w) and missing.is_empty():
		var hurdle := Promotions.direct_path(w,f,out.score)
		if hurdle != "":
			missing.append(hurdle)
	if belt and missing.is_empty():
		route.append("Campeão do %s · prioridade na seleção" % Promotions.circuit_name(Promotions.circuit_of(f)))
	if not missing.is_empty():
		out.stage = "longe" if missing.size() >= 2 or score < 45 else "perto"
	elif Promotions.expanded(w) or belt or f.streak >= 2 or score >= READY_SCORE:
		out.stage = "pronto"
		route.push_front("Disputa uma vaga por contratação direta")
	else:
		out.stage = "perto"
		missing.append("mais uma vitória seguida ou um adversário de nome no cartel")
	if out.stage == "pronto" and Promotions.expanded(w) and Promotions.openings(w, f.division) <= 0:
		out.label = "Pronto, espera vaga na categoria"
	else:
		out.label = {"pronto": "Pronto para o UFC", "perto": "Perto do UFC", "longe": "Longe do UFC"}[out.stage]
	return out


static func stage_color(stage: String) -> Color:
	match stage:
		"pronto":
			return UIColors.GREEN
		"perto":
			return UIColors.ORANGE
		"dentro":
			return UIColors.GOLD
	return UIColors.MUTED


## Os melhores de fora de uma categoria ("" = todas), pela nota do olheiro, com o degrau de cada um.
static func board(w: GameWorld, div: String = "") -> Array:
	var ck := "%d|%d|%s" % [w.get_instance_id(), w.week, div]
	if _cache.has(ck):
		return _cache[ck]
	if _cache.size() > 16:
		_cache.clear()
	var rows: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or (div != "" and f.division != div) or Promotions.on_roster(w, f):
			continue
		if Leagues.signed(f) or Rival.signed(f) or not Promotions.has_division(w, f.division) or w.age_of(f) > 37:
			continue
		if int(f.record.w) <= int(f.record.l) and f.streak < 2:
			continue
		var st := status(w, f)
		if st.stage in ["fora", "dentro"]:
			continue
		st["id"] = f.id
		st["move"] = _move(w, f)
		rows.append(st)
	var order := {"pronto": 0, "perto": 1, "longe": 2}
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.stage != b.stage:
			return int(order[a.stage]) < int(order[b.stage])
		if (a.missing as Array).size() != (b.missing as Array).size():
			return (a.missing as Array).size() < (b.missing as Array).size()
		return a.id < b.id if a.score == b.score else a.score > b.score)
	var out := rows.slice(0, BOARD_N if div != "" else BOARD_N * 3)
	_cache[ck] = out
	return out


## Subiu ou caiu no radar da categoria desde o começo do mês (999 = entrou agora, 0 = igual).
static func _move(w: GameWorld, f: Fighter) -> int:
	var prev: Array = (w.scouting.get("radar", {}) as Dictionary).get(f.division, [])
	if prev.is_empty():
		return 0
	var i := prev.find(f.id)
	if i < 0:
		return 999
	var now: Array = (w.scouting.get("radar_now", {}) as Dictionary).get(f.division, [])
	var j := now.find(f.id)
	return 0 if j < 0 else i - j


## Começo do mês: guarda o radar de cada categoria e avisa quando alguém seguido fica pronto.
static func month(w: GameWorld) -> void:
	if not Promotions.ready(w):
		return
	var snap := {}
	var ready_before: Dictionary = w.scouting.get("radar_ready", {})
	var ready_now := {}
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var ids: Array = []
		for row: Dictionary in board(w, div):
			ids.append(int(row.id))
			if row.stage == "pronto":
				ready_now[str(row.id)] = true
		snap[div] = ids
	w.scouting["radar"] = w.scouting.get("radar_now", snap)
	w.scouting["radar_now"] = snap
	for k: String in ready_now:
		if ready_before.has(k):
			continue
		var f := w.fighter(int(k))
		if f != null and (w.is_followed(f) or w.is_user_fighter(f)):
			w.add_news("mercado", "%s está %s para o UFC: %s." % [f.display_name(), "pronta" if f.is_female() else "pronto", String(status(w, f).route[0]) if not (status(w, f).route as Array).is_empty() else "espera a ligação"], [f.id], w.is_user_fighter(f))
	w.scouting["radar_ready"] = ready_now
