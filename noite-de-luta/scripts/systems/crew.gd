class_name Crew
extends RefCounted
## Comissão técnica com gente de verdade: cada profissional do staff tem um jeito (`s["pers"]`),
## e a mistura dá o clima da academia (`Team.climate`, 0 a 100). O clima mexe no treino e na
## moral; brigas e propostas de academias rivais viram decisões com prazo (Decisions, "crew").
##
## Especialistas novos (só na academia do jogador): técnico de boxe (mãos, potência, defesa),
## técnico de muay thai (chutes, clinch) e psicólogo do esporte (moral, nervosismo, volta de
## nocaute). Nada aqui gasta `w.rng` ou `w.new_id`.

const PERS := {
	"agregador": {"name": "Agregador", "desc": "Une o vestiário: o clima melhora.", "clima": 8.0, "w": 1.0},
	"exigente": {"name": "Exigente", "desc": "Cobra muito: o treino rende mais, mas o clima pesa.", "clima": -3.0, "w": 1.0},
	"vaidoso": {"name": "Vaidoso", "desc": "Quer os holofotes e bate de frente com outros técnicos.", "clima": -5.0, "w": 0.7},
	"paizao": {"name": "Paizão", "desc": "Cuida dos atletas: a moral sobe, o treino fica um pouco mais leve.", "clima": 4.0, "w": 0.9},
	"metodico": {"name": "Metódico", "desc": "Planilha para tudo: menos lesão no treino.", "clima": 0.0, "w": 1.0},
	"inovador": {"name": "Inovador", "desc": "Traz técnica nova: os jovens evoluem mais.", "clima": 1.0, "w": 0.8},
	"explosivo": {"name": "Pavio curto", "desc": "Perde a paciência fácil: rende briga no vestiário.", "clima": -7.0, "w": 0.5},
}
const PERS_F := {"agregador": "Agregadora", "exigente": "Exigente", "vaidoso": "Vaidosa", "paizao": "Mãezona", "metodico": "Metódica", "inovador": "Inovadora", "explosivo": "Pavio curto"}
## Quem treina o quê, além do técnico da área (o especialista soma).
const SPEC_OF := {"maos": "boxe", "potencia": "boxe", "defesa": "boxe", "chutes": "muaythai", "clinch": "muaythai"}
const CLIMATE := [[75.0, "Ótimo"], [55.0, "Bom"], [35.0, "Tenso"], [-1.0, "Ruim"]]


static func pers_of(s: Dictionary) -> String:
	if s.has("pers"):
		return String(s["pers"])
	var keys := PERS.keys()
	var tot := 0.0
	for k: String in keys:
		tot += float((PERS[k] as Dictionary)["w"])
	var x := float(absi(hash([int(s.get("id", 0)), String(s.get("name", "")), "jeito"])) % 10000) / 10000.0 * tot
	var pick := String(keys[0])
	for k: String in keys:
		x -= float((PERS[k] as Dictionary)["w"])
		if x <= 0.0:
			pick = k
			break
	s["pers"] = pick
	return pick


static func pers_name(s: Dictionary) -> String:
	var p := pers_of(s)
	if bool(s.get("fem", false)):
		return String(PERS_F.get(p, p))
	return String((PERS.get(p, {}) as Dictionary).get("name", p))


static func pers_desc(s: Dictionary) -> String:
	return String((PERS.get(pers_of(s), {}) as Dictionary).get("desc", ""))


static func has_pers(t: Team, p: String) -> bool:
	if t == null:
		return false
	for s: Dictionary in t.staff:
		if pers_of(s) == p:
			return true
	return false


static func climate_label(c: float) -> String:
	for it: Array in CLIMATE:
		if c >= float(it[0]):
			return String(it[1])
	return "Ruim"


static func climate_color(c: float) -> Color:
	if c >= 75.0:
		return UIColors.GREEN
	if c >= 55.0:
		return UIColors.GOLD
	if c >= 35.0:
		return UIColors.ORANGE
	return UIColors.RED


# --- Efeitos ---------------------------------------------------------------------------------

## Treino na academia do jogador: clima (0,94 a 1,04) e o jeito da comissão.
static func train_k(w: GameWorld, f: Fighter) -> float:
	var t := w.team(f.team_id)
	if t == null or not t.is_user:
		return 1.0
	var k := 0.94 + clampf(t.climate, 0.0, 100.0) / 1000.0
	if has_pers(t, "exigente"):
		k *= 1.04
	if has_pers(t, "paizao"):
		k *= 0.98
	if has_pers(t, "inovador") and w.age_of(f) < 25:
		k *= 1.05
	if w.week - t.crew_meet <= 1:
		k *= 0.9
	return k


## Qualidade do técnico para o atributo: o especialista soma com o técnico da área.
static func coach_for(t: Team, attr: String, base_q: float) -> float:
	if t == null or not t.is_user or not SPEC_OF.has(attr):
		return base_q
	var q := t.staff_quality(String(SPEC_OF[attr]))
	if q <= 0.0:
		return base_q
	return maxf(base_q, q) + minf(base_q, q) * 0.12


static func injury_k(w: GameWorld, f: Fighter) -> float:
	var t := w.team(f.team_id)
	return 0.85 if has_pers(t, "metodico") else 1.0


static func psych(w: GameWorld, f: Fighter) -> float:
	var t := w.team(f.team_id)
	if t == null or not t.is_user:
		return 0.0
	return t.staff_quality("psicologo")


## Pontos de moral que a comissão dá (ou tira) por semana: clima, paizão e psicólogo.
static func morale_factor(w: GameWorld, f: Fighter) -> Array:
	var t := w.team(f.team_id)
	if t == null or not t.is_user:
		return []
	var v := (t.climate - 55.0) / 8.0
	if has_pers(t, "paizao"):
		v += 1.5
	v += psych(w, f) / 40.0
	v = clampf(v, -5.0, 5.0)
	if absf(v) < 1.0:
		return []
	return ["Clima na academia: %s" % climate_label(t.climate).to_lower(), v]


# --- Semana ----------------------------------------------------------------------------------

static func week(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null or w.is_president():
		return
	var target := 62.0
	var ps: Array = []
	for s: Dictionary in t.staff:
		var p := pers_of(s)
		ps.append(p)
		target += float((PERS[p] as Dictionary)["clima"])
	target += t.staff_quality("psicologo") / 10.0
	var mine := w.user_fighters()
	if not mine.is_empty():
		var m := 0.0
		for f: Fighter in mine:
			m += f.morale
		target += (m / float(mine.size()) - 55.0) * 0.3
	var pair := conflict_pair(t)
	if not pair.is_empty():
		target -= 6.0
	t.climate = clampf(t.climate + (clampf(target, 5.0, 95.0) - t.climate) * 0.15, 0.0, 100.0)
	# Briga na comissão: com clima ruim e gente que não se bica, cedo ou tarde estoura.
	if not pair.is_empty() and t.climate < 48.0 and Decisions.find(w, "crew", -1).is_empty() and _roll(w, "briga") < 0.12:
		_ask_conflict(w, t, pair)
	# Rival querendo levar um técnico bom.
	if w.role != "atleta" and w.week % 4 == 2 and Decisions.find(w, "crew", -1).is_empty():
		for s: Dictionary in t.staff:
			var q := float(s.get("quality", 0.0))
			if q >= 60.0 and String(s["role"]) != "assistente" and _roll(w, "proposta:%d" % int(s["id"])) < 0.035 + (q - 60.0) * 0.001:
				_ask_poach(w, t, s)
				break


static func _roll(w: GameWorld, salt: String) -> float:
	return float(absi(hash([w.seed, w.week, salt])) % 100000) / 100000.0


## Dois do staff que batem de frente (o pior par), ou [].
static func conflict_pair(t: Team) -> Array:
	var best: Array = []
	var worst := 0
	for i in t.staff.size():
		for j in range(i + 1, t.staff.size()):
			var a: Dictionary = t.staff[i]
			var b: Dictionary = t.staff[j]
			var pa := pers_of(a)
			var pb := pers_of(b)
			var v := 0
			if pa == "vaidoso" and pb == "vaidoso":
				v = 3
			elif (pa == "vaidoso" and pb == "exigente") or (pa == "exigente" and pb == "vaidoso"):
				v = 2
			elif (pa == "explosivo" or pb == "explosivo") and pa != "agregador" and pb != "agregador":
				v = 2
			elif pa == "exigente" and pb == "exigente":
				v = 1
			if v > worst:
				worst = v
				best = [a, b]
	return best


static func _staff(t: Team, sid: int) -> Dictionary:
	for s: Dictionary in t.staff:
		if int(s["id"]) == sid:
			return s
	return {}


static func _ask_conflict(w: GameWorld, t: Team, pair: Array) -> void:
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	var na := String(a["name"])
	var nb := String(b["name"])
	var text := "%s (%s) e %s (%s) bateram de frente no treino. O clima na academia está %s." % [na, StaffMarket.role_name(String(a["role"])).to_lower(), nb, StaffMarket.role_name(String(b["role"])).to_lower(), climate_label(t.climate).to_lower()]
	var opts := [
		["Apoiar %s" % na, "O clima melhora, mas %s se sente desprestigiado e pode pedir para sair." % nb],
		["Apoiar %s" % nb, "O clima melhora, mas %s se sente desprestigiado e pode pedir para sair." % na],
		["Reunião com os dois", "Todo mundo fica, o clima melhora um pouco e a semana de treino rende menos."],
	]
	Decisions.add(w, "crew", -1, "Briga na comissão técnica", text, opts, 2, w.week + 2, {"k": "briga", "a": int(a["id"]), "b": int(b["id"])})


static func _ask_poach(w: GameWorld, t: Team, s: Dictionary) -> void:
	var rivals: Array = w.teams.values().filter(func(x: Team) -> bool: return not x.is_user and x.kind == "academia")
	if rivals.is_empty():
		return
	rivals.sort_custom(func(x: Team, y: Team) -> bool: return x.reputation > y.reputation)
	var rt: Team = rivals[absi(hash([w.week, int(s["id"])])) % mini(8, rivals.size())]
	var offer := snappedf(float(s["wage"]) * 1.3, 50.0)
	var text := "A %s quer levar %s (%s) e oferece %s por semana. Hoje ganha %s." % [rt.name, String(s["name"]), StaffMarket.role_name(String(s["role"])).to_lower(), Fmt.money(offer), Fmt.money(float(s["wage"]))]
	var opts := [
		["Cobrir a proposta", "Fica, com salário de %s por semana." % Fmt.money(offer)],
		["Deixar ir", "Sai na hora. O clima cai um pouco e a vaga fica aberta."],
	]
	Decisions.add(w, "crew", -1, "Proposta por %s" % String(s["name"]), text, opts, 1, w.week + 1, {"k": "proposta", "s": int(s["id"]), "wage": offer, "rival": rt.name})


static func apply_choice(w: GameWorld, d: Dictionary, i: int) -> String:
	var t := w.user_team()
	if t == null:
		return ""
	var a: Dictionary = d.get("a", {})
	match String(a.get("k", "")):
		"briga":
			var sa := _staff(t, int(a.get("a", -1)))
			var sb := _staff(t, int(a.get("b", -1)))
			if sa.is_empty() or sb.is_empty():
				return "Um dos dois já não está mais na academia."
			if i == 2:
				t.crew_meet = w.week
				t.climate = minf(100.0, t.climate + 8.0)
				return "Conversa feita. O clima melhora aos poucos."
			var lose: Dictionary = sb if i == 0 else sa
			t.climate = minf(100.0, t.climate + 12.0)
			if _roll(w, "sai:%d" % int(lose["id"])) < 0.35:
				StaffMarket.leave(w, lose)
				w.add_news("equipe", "%s deixa a %s depois da briga na comissão técnica." % [String(lose["name"]), t.name], [], true)
				return "%s pediu para sair." % String(lose["name"])
			return "%s engoliu, mas ficou." % String(lose["name"])
		"proposta":
			var s := _staff(t, int(a.get("s", -1)))
			if s.is_empty():
				return ""
			if i == 0:
				s["wage"] = float(a.get("wage", s["wage"]))
				t.climate = minf(100.0, t.climate + 2.0)
				return "%s fica na academia." % String(s["name"])
			StaffMarket.leave(w, s)
			t.climate = maxf(0.0, t.climate - 4.0)
			w.add_news("equipe", "%s deixa a %s e vai para a %s." % [String(s["name"]), t.name, String(a.get("rival", "concorrência"))], [], true)
			return "%s foi embora." % String(s["name"])
	return ""
