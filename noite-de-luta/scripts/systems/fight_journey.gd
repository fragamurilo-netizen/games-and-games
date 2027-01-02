class_name FightJourney
extends RefCounted
## Calendário e adaptação à sede. Estimativas do jogo, em horas de fuso padrão
## (sem horário de verão). Cidade antes de país, academia antes de nacionalidade.
const CITY := {
	"Las Vegas": -8, "Los Angeles": -8, "San Diego": -8, "San José": -8, "San Jose": -8,
	"Seattle": -8, "Vancouver": -8, "Denver": -7, "Phoenix": -7, "Salt Lake City": -7,
	"Houston": -6, "Dallas": -6, "Chicago": -6, "Austin": -6, "Miami": -5, "Toronto": -5,
	"Nova York": -5, "Montreal": -5, "Boston": -5, "Manaus": -4, "Cuiabá": -4,
	"Moscou": 3, "Makhachkala": 3, "Vladivostok": 10, "Perth": 8, "Sydney": 10,
	"Adelaide": 9.5, "Tijuana": -8, "Cidade do México": -6, "Toluca": -6, "Cancún": -5, "Nashville": -6, "Kansas City": -6, "San Antonio": -6, "Oklahoma City": -6,
	"Sacramento": -8, "Winnipeg": -6,
}
const ZONE := {
	"USA": -5, "BRA": -3, "RUS": 3, "MEX": -6, "ENG": 0, "POL": 1, "CHN": 8, "CAN": -5,
	"AUS": 10, "JPN": 9, "FRA": 1, "KAZ": 5, "KOR": 9, "GEO": 4, "IRL": 0, "UKR": 2,
	"NED": 1, "GER": 1, "SWE": 1, "PER": -5, "ESP": 1, "ARG": -3, "ITA": 1, "CZE": 1,
	"NZL": 12, "UZB": 5, "NGA": 1, "RSA": 2, "SCO": 0, "KGZ": 6, "AZE": 4, "ARM": 4,
	"VEN": -4, "POR": 0, "CMR": 1, "CHI": -4, "ECU": -5, "CRO": 1, "THA": 7, "COL": -5,
	"SRB": 1, "TUR": 3, "TJK": 5, "BLR": 3, "CUB": -5, "PHI": 8, "IRN": 3.5, "BEL": 1,
	"WAL": 0, "ROU": 2, "MAR": 1, "MDA": 2, "LTU": 2, "BUL": 2, "SUI": 1, "NOR": 1,
	"DEN": 1, "AUT": 1, "FIN": 2, "DOM": -4, "PUR": -4, "JAM": -5, "AFG": 4.5, "EGY": 2,
	"ALG": 1, "SEN": 0, "COD": 1, "IND": 5.5, "HUN": 1, "BIH": 1, "ALB": 1, "ANG": 1,
	"GHA": 0, "TPE": 8, "VIE": 7, "ISL": 0, "UAE": 4, "KSA": 3, "QAT": 3, "SGP": 8,
}
const ELEVATION := {"Cidade do México": 2240, "Toluca": 2660, "Denver": 1609, "Salt Lake City": 1288,
	"Bogotá": 2640, "Quito": 2850, "La Paz": 3640, "Joanesburgo": 1753, "Brasília": 1172,
	"Albuquerque": 1619, "Belo Horizonte": 852, "São Paulo": 760, "Las Vegas": 610}
const CAMPS := {"centro":["Las Vegas","USA"], "altitude":["Toluca","MEX"], "thai":["Phuket","THA"],
	"dag":["Makhachkala","RUS"], "rio":["Rio de Janeiro","BRA"]}


static func zone_gap(city: String, nation: String, ev: FightEvent) -> float:
	var source := float(CITY.get(city, ZONE.get(nation, INF)))
	var dest := float(CITY.get(ev.city, ZONE.get(ev.nation, INF)))
	if not is_finite(source) or not is_finite(dest):
		return 0.0
	var delta := absf(dest - source)
	return minf(delta, 24.0 - delta)


## Só lutas que antecedem o evento. O último round usa o relógio efetivamente
## disputado, inclusive em lutas de cinco rounds e em vitórias rápidas.
static func recent(f: Fighter, week: int) -> Dictionary:
	var minutes := 0.0
	var load := 0.0
	var count := 0
	for idx in range(f.history.size() - 1, -1, -1):
		var bout: Dictionary = f.history[idx]
		var gap := week - int(bout.get("week", -999))
		if gap > 26:
			break
		if gap <= 0 or bout.get("method") == "SR":
			continue
		var fought := 5.0 * maxi(0, int(bout.get("round", 1)) - 1) + clampf(float(bout.get("time", 0.0)) / 60.0, 0.0, 5.0)
		minutes += fought
		count += 1
		load += (fought + (6.0 if bout.get("res") == "D" and bout.get("method") in ["KO","TKO"] else 0.0)) * (1.0 - smoothstep(2.0, 26.0, gap))
	var idle := maxi(0, week - f.last_fight_week) if f.last_fight_week > -900 else 0
	return {"minutes": snappedf(minutes, 0.1), "count":count, "load":load, "idle":idle}


static func forecast(w: GameWorld, f: Fighter, b: Bout) -> Dictionary:
	var ev := w.event(b.event_id)
	var team := w.team(f.team_id)
	var own := Camp.has_own(w, f, b)
	var city := team.city if team != null and team.city != "" else f.city
	var nation := team.nation if team != null else f.nation
	if own:
		# No dia da luta vale o último local treinado, nunca uma troca de última hora.
		var camp := Camp.place_of(f.camp) if b.week > w.week else String(f.camp.get("trained_at", "casa"))
		if CAMPS.has(camp):
			city = CAMPS[camp][0]
			nation = CAMPS[camp][1]
	var route := recent(f, b.week)
	var shift := zone_gap(city, nation, ev) if ev != null else 0.0
	var elevation := int(ELEVATION.get(ev.city, 0)) if ev != null else 0
	var climb := maxi(0, elevation - int(ELEVATION.get(city, 0)))
	var short := b.short_notice == f.id
	var can_adapt := not short and (shift >= 3.0 or climb > 900)
	var early := false
	if can_adapt:
		if w.is_user_fighter(f):
			early = own and (bool(f.camp.get("arrived", false)) or (w.week < b.week and bool(f.camp.get("early", false))))
		else:
			# A estrutura da academia e a bolsa determinam quem consegue viajar cedo.
			early = team != null and team.reputation >= 58.0 and float(b.purse_of(f.id).get("show", 0.0)) >= 9000.0
	var clock := smoothstep(1.0, 11.0, shift) * (0.22 if early else (1.2 if short else 0.80))
	var thin := smoothstep(800.0, 2750.0, float(climb)) * (0.48 if early else 1.0)
	var load := smoothstep(12.0, 39.0, float(route.load))
	var rust := smoothstep(34.0, 88.0, float(route.idle))
	var mods := {"cardio": -3.4 * clock - 6.0 * thin - 4.0 * load, "velocidade": -1.8 * clock - 1.6 * load,
		"rust": rust, "altitude": thin}
	route.merge({"city": city, "shift":shift, "elevation":elevation, "short":short, "early":early,
		"can_adapt":can_adapt, "mods":mods})
	return route


static func price(w: GameWorld, f: Fighter) -> float:
	var b := Camp.bout_of(w, f)
	if b == null:
		return 0.0
	var ev := w.event(b.event_id)
	return roundf(780.0 * (Venue.wealth(ev.city) if ev != null else 1.0))


## A mesma previsão nos dois papéis e a mesma leitura depois da pesagem.
static func summary(route: Dictionary) -> String:
	var parts: PackedStringArray = []
	if route.short:
		parts.append(I18n.t("Última hora"))
	if route.shift >= 1.0:
		parts.append(I18n.t("%s h de fuso") % str(snappedf(route.shift, 0.5)).trim_suffix(".0").replace(".", ","))
	if route.elevation >= 950:
		parts.append(I18n.t("%d m de altitude") % int(route.elevation))
	if route.early:
		parts.append(I18n.t("Chegada antecipada"))
	if route.idle >= 35:
		parts.append(I18n.t("%d semanas sem lutar") % route.idle)
	elif route.count > 0:
		parts.append(I18n.t("%s min de luta em 26 semanas") % str(route.minutes).replace(".", ","))
	if float(route.mods.cardio) < -0.45:
		parts.append((I18n.t("Fôlego %+.1f") % float(route.mods.cardio)).replace(".", ","))
	return " · ".join(parts)
