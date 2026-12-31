extends RefCounted
## Janela móvel de seis meses. Só guarda semana e geral, nunca o potencial.
static func sample(w: GameWorld, f: Fighter) -> void:
	var points: Array = f.vida.get("ovr26", [])
	if points.is_empty() or w.week - int(points.back()[0]) >= 4:
		points.append([w.week, f.level()])
		while points.size() > 7:
			points.pop_front()
		f.vida["ovr26"] = points


static func movement(w: GameWorld, f: Fighter) -> Dictionary:
	var points: Array = f.vida.get("ovr26", [])
	var since := w.week
	var level := f.level()
	var base := level
	for row: Array in points:
		if int(row[0]) >= w.week - 26 and int(row[0]) < w.week:
			since = int(row[0])
			base = int(row[1])
			break
	return {"weeks":w.week-since, "base":base, "delta":level-base, "now":level}


static func home(w: GameWorld, f: Fighter) -> bool:
	return Promotions.on_roster(w, f) if Promotions.ready(w) else Org.eligible(w, f)


static func hot(w: GameWorld, f: Fighter) -> bool:
	return not f.retired and f.is_pro() and f.streak >= 2 and 0 <= w.week - f.last_fight_week and w.week - f.last_fight_week <= 35


static func league(w: GameWorld, f: Fighter) -> String:
	if Leagues.signed(f):
		return Leagues.name_of(Leagues.org_of(f))
	if Rival.signed(f):
		return Rival.name(w)
	if home(w, f):
		return w.league_short()
	if RealOrgs.active():
		var regional := RealOrgs.name_of_roster(RealOrgs.roster_code(w,f))
		if regional != "":
			return regional
	return I18n.t("Circuito regional")


static func headline(w: GameWorld, f: Fighter, m: Dictionary) -> String:
	if m.delta <= -2:
		return I18n.t("Em queda")
	if m.delta >= 3 and f.streak >= 2 and w.week - f.last_fight_week <= 26:
		return I18n.t("Ascensão meteórica")
	if m.delta >= 2:
		return I18n.t("Salto técnico")
	if f.streak >= 3 and w.week - f.last_fight_week <= 35:
		return I18n.t("Embalado" if not f.is_female() else "Embalada")
	return ""


static func publish(w: GameWorld) -> void:
	# No máximo dois perfis por mês. Alterna o foco entre as ligas e
	# evita que a mesma estrela ocupe o jornal sempre que a nota oscila.
	if w.week % 4 != 0:
		return
	var best := {}
	var scores := {}
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or w.week - int(f.vida.get("last_feature",-100)) < 24:
			continue
		var m := movement(w, f)
		var tag := headline(w, f, m)
		if tag.is_empty() or (abs(int(m.delta)) < 2 and w.week - f.last_fight_week > 4):
			continue
		var slot := "queda" if m.delta < 0 else ("casa" if home(w, f) else "fora")
		var score := absi(m.delta) * 6 + mini(absi(f.streak), 8) + int(w.is_followed(f)) * 5
		if score > int(scores.get(slot, -1)):
			scores[slot] = score
			best[slot] = f
	var primary := "fora" if w.week % 8 == 0 else "casa"
	var secondary := "casa" if primary == "fora" else "fora"
	for slot: String in [primary if best.has(primary) else secondary, "queda"]:
		if not best.has(slot):
			continue
		var f: Fighter = best[slot]
		var m := movement(w, f)
		var parts := ["%s: %s, %d anos, %s." % [headline(w, f, m), f.display_name(), w.age_of(f), league(w, f)]]
		var last := Pauta.last_fight(w, f)
		if f.streak >= 2:
			parts.append(I18n.t("%s soma %s seguidas e %s.") % [f.short_name(), Pauta.count(f.streak, "vitória", "vitórias"), last])
		elif f.streak <= -2:
			parts.append(I18n.t("%s soma %s seguidas e %s.") % [f.short_name(), Pauta.count(-f.streak, "derrota", "derrotas"), last])
		elif last != "":
			parts.append("%s %s." % [f.short_name(), last])
		var why := Fase.why(w, f)
		if why != "":
			parts.append(why)
		elif m.delta >= 2:
			parts.append("Quem treina junto diz que é outro atleta em relação ao começo do ano." if not f.is_female() else "Quem treina junto diz que é outra atleta em relação ao começo do ano.")
		elif m.delta <= -2:
			parts.append("As pernas já não chegam na hora em que chegavam.")
		w.add_news("carreira", Pauta.say(parts), [f.id], w.is_followed(f))
		f.vida["last_feature"] = w.week
