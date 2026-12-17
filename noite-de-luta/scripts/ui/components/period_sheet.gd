class_name PeriodSheet
extends RefCounted
## Resumo do Adiantar: quando o jogador adianta duas semanas ou mais, uma folha curta com o que
## aconteceu com a equipe no período (lutas, ranking, lesões, caixa) antes de voltar ao Início.
## `snap` vem de `take` antes de avançar.


## O retrato da equipe antes de avançar.
static func take(w: GameWorld) -> Dictionary:
	var ranks := {}
	var hurt := {}
	for f: Fighter in w.user_fighters():
		ranks[f.id] = w.rank_of(f)
		if not f.injury.is_empty():
			hurt[f.id] = true
	var t := w.user_team()
	return {"week": w.week, "ranks": ranks, "hurt": hurt, "cash": t.balance if t != null else 0.0}


## As linhas do resumo: [texto, cor]. Vazio quando nada aconteceu com a equipe.
static func lines(w: GameWorld, snap: Dictionary) -> Array:
	var out: Array = []
	var start := int(snap.get("week", w.week))
	var ids := {}
	for f: Fighter in w.user_fighters():
		ids[f.id] = true
	var ranks: Dictionary = snap.get("ranks", {})
	for id in ranks:
		ids[int(id)] = true
	# Lutas da equipe no período, da mais antiga para a mais nova.
	var fights: Array = []
	for b: Bout in w.bouts.values():
		if b.status != "feita" or b.week < start or b.week >= w.week:
			continue
		var mine := w.fighter(b.a) if ids.has(b.a) else (w.fighter(b.b) if ids.has(b.b) else null)
		if mine != null:
			fights.append([b, mine])
	fights.sort_custom(func(x: Array, y: Array) -> bool: return (x[0] as Bout).week < (y[0] as Bout).week)
	for it: Array in fights:
		var b: Bout = it[0]
		var f: Fighter = it[1]
		var opp := w.fighter(b.other(f.id))
		var wid := int(b.result.get("winner_id", -1))
		var col := UIColors.GREEN if wid == f.id else (UIColors.RED if wid >= 0 else UIColors.TEXT)
		out.append(["%s vs %s: %s" % [f.short_name(), opp.short_name() if opp != null else "?", FightKit.result_text(b, f.id)], col])
		# Uma frase do porquê: a que combina com o resultado, se houver.
		var why := FightReading.lines_of(b)
		if not why.is_empty():
			var pick: Array = why[0]
			var want := 1 if wid == f.id else (-1 if wid >= 0 else 0)
			for ln: Array in why:
				if int(ln[1]) == want:
					pick = ln
					break
			out.append(["  " + String(pick[0]), UIColors.MUTED])
	# Ranking: quem subiu, caiu, entrou ou saiu.
	for f: Fighter in w.user_fighters():
		if not ranks.has(f.id):
			continue
		var before := int(ranks[f.id])
		var now := w.rank_of(f)
		if before == now:
			continue
		var div := Matchmaker.division_name(f.division, true)
		if now == 0:
			out.append([("%s é a campeã dos %s." if f.is_female() else "%s é o campeão dos %s.") % [f.short_name(), div], UIColors.GOLD])
		elif now > 0 and (before < 0 or now < before):
			out.append(["%s subiu para %s dos %s." % [f.short_name(), w.rank_text(f), div], UIColors.GREEN])
		elif now < 0:
			out.append(["%s saiu do ranking dos %s." % [f.short_name(), div], UIColors.RED])
		elif before >= 0:
			out.append(["%s caiu para %s dos %s." % [f.short_name(), w.rank_text(f), div], UIColors.RED])
	# Lesões novas.
	var hurt: Dictionary = snap.get("hurt", {})
	for f: Fighter in w.user_fighters():
		if not f.injury.is_empty() and not hurt.has(f.id):
			out.append(["%s se machucou: %s, %s." % [f.short_name(), String(f.injury.get("name", "lesão")).to_lower(),
				Fmt.plural(int(f.injury.get("weeks", 1)), "semana", "semanas")], UIColors.RED])
	return out


## Abre a folha se houver o que contar. `weeks` é quantas semanas o Adiantar fechou.
static func open(w: GameWorld, snap: Dictionary, weeks: int) -> void:
	if weeks < 2 or w.is_president():
		return
	var rows := lines(w, snap)
	if rows.is_empty():
		return
	var v := UIKit.vbox(UITokens.S1)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.kicker("%d semanas" % weeks))
	v.add_child(UIKit.label("Enquanto o tempo passou", "Section", true))
	for r: Array in rows.slice(0, 14):
		v.add_child(UIKit.colored(String(r[0]), r[1], "Small" if String(r[0]).begins_with("  ") else "Body", true))
	var t := w.user_team()
	var d := (t.balance - float(snap.get("cash", 0.0))) if t != null else 0.0
	if absf(d) >= 1.0:
		v.add_child(UIKit.kv("Caixa no período", "%s%s" % ["+" if d >= 0.0 else "−", Fmt.money(absf(d))], UIColors.GREEN if d >= 0.0 else UIColors.RED))
	var ok := UIKit.button("Continuar", "PrimaryButton", func(): UIManager.close_modal())
	v.add_child(ok)
	UIManager.show_modal(v, true)
