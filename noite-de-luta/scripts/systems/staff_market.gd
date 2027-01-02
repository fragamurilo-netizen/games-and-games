class_name StaffMarket
extends RefCounted
## Staff da academia: quem melhora os lutadores. Mais velho e mais rodado custa mais e rende
## mais (como no LEATHER). Os candidatos do mercado mudam todo mês.

const Coaching := preload("res://scripts/systems/coaching.gd")
const ROLES := {
	"assistente": {"name": "Assistente", "help": "Toca o que você delegar. Cada um é forte numa coisa e fraco em outra."},
	"striking": {"name": "Técnico de striking", "help": "Treino de mãos, chutes, potência, clinch, movimentação e defesa."},
	"wrestling": {"name": "Técnico de wrestling", "help": "Quedas, defesa de queda e jogo por cima."},
	"jiujitsu": {"name": "Professor de jiu-jitsu", "help": "Jogo por baixo, finalização e defesa de finalização."},
	"fisico": {"name": "Preparador físico", "help": "Força, velocidade e cardio. Condição física volta mais rápido."},
	"fisio": {"name": "Fisioterapeuta", "help": "Lesões saram mais rápido e acontecem menos no treino."},
	"nutri": {"name": "Nutricionista", "help": "Corte de peso mais seguro: menos chance de errar o peso e menos fôlego perdido."},
	"olheiro": {"name": "Olheiro", "help": "Dá a faixa do potencial de quem está fora da equipe, viaja para observar de perto e indica nomes do mercado todo mês."},
	"boxe": {"name": "Técnico de boxe", "help": "Mãos, potência e defesa. Somado ao técnico de striking, rende mais."},
	"muaythai": {"name": "Técnico de muay thai", "help": "Chutes e clinch. Somado ao técnico de striking, rende mais."},
	"psicologo": {"name": "Psicólogo do esporte", "help": "Moral mais estável, menos nervosismo nas noites grandes e clima melhor na academia."},
}
const ORDER := ["assistente", "striking", "boxe", "muaythai", "wrestling", "jiujitsu", "fisico", "fisio", "nutri", "psicologo", "olheiro"]
## Funções que chegaram depois (1.22): o mercado delas tem sorteio próprio.
const LATE := ["boxe", "muaythai", "psicologo"]


static func role_name(role: String) -> String:
	return String((ROLES.get(role, {}) as Dictionary).get("name", role))


static func wage_for(quality: float) -> float:
	return snappedf(250.0 + quality * quality * 0.32, 50.0)


static func make(w: GameWorld, role: String, quality: float, rng: RandomNumberGenerator = null, fixed_id: int = -1) -> Dictionary:
	var r := rng if rng != null else w.rng
	var nat := FighterGenerator.pick_nation(r, false)
	var origin := NameGenerator.pick_origin(r, nat)
	var fem := r.randf() < 0.18
	var nm := NameGenerator.generate(r, String(origin["c"]), {}, fem, null, nat, {"eth": origin.eth, "born": w.year() - 46})
	var full := (String(nm["last"]) + " " + String(nm["first"])) if bool(nm.get("family_first", false)) else (String(nm["first"]) + " " + String(nm["last"]))
	var q := clampf(quality, 15.0, 95.0)
	var age := clampi(int(round(28.0 + q * 0.32 + r.randfn(0.0, 6.0))), 26, 70)
	var s := {"id": fixed_id if fixed_id >= 0 else w.new_id(), "name": full, "role": role, "quality": roundf(q), "age": age, "wage": wage_for(q), "nation": nat,
		"eth": int(origin["eth"]), "face": r.randi(), "fem": fem}
	if role == "assistente":
		# Cada assistente tem um jeito: forte numa coisa, fraco em outra. A qualidade (e o salário)
		# é a média dos cinco.
		var dev: Array = []
		var mean := 0.0
		for k: String in Assistant.ATTRS:
			dev.append(r.randfn(0.0, 15.0))
			mean += float(dev.back()) / float(Assistant.ATTRS.size())
		var at := {}
		var sum := 0.0
		for i in Assistant.ATTRS.size():
			at[Assistant.ATTRS[i]] = int(clampf(round(q + float(dev[i]) - mean), 10.0, 98.0))
			sum += float(at[Assistant.ATTRS[i]])
		s["attrs"] = at
		s["quality"] = roundf(sum / float(Assistant.ATTRS.size()))
		s["wage"] = Assistant.wage_for(float(s["quality"]))
	return s


static func refresh(w: GameWorld) -> void:
	w.staff_market = []
	for role: String in ORDER:
		if role == "assistente" or LATE.has(role):
			continue
		for _i in 3:
			w.staff_market.append(make(w, role, w.rng.randf_range(28.0, 90.0)))
	ensure_assistants(w)
	ensure_late(w)


## Candidatos das funções novas, com sorteio e números próprios (não mexem no resto do mundo).
static func ensure_late(w: GameWorld) -> void:
	for c: Dictionary in w.staff_market:
		if LATE.has(String(c["role"])):
			return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "especialistas"])
	for role: String in LATE:
		for i in 2:
			var s := make(w, role, r.randf_range(30.0, 88.0), r, 900000000 + absi(hash([w.seed, w.week, role, i])) % 99999999)
			w.staff_market.append(s)


## Candidatos a assistente (um gerador só deles, para não mexer no sorteio do resto do mundo).
## Também completa o mercado de saves antigos, que não tinham assistente.
static func ensure_assistants(w: GameWorld) -> void:
	for c: Dictionary in w.staff_market:
		if String(c["role"]) == "assistente":
			return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "assistente"])
	for q: float in [r.randf_range(30.0, 50.0), r.randf_range(48.0, 70.0), r.randf_range(64.0, 90.0)]:
		w.staff_market.append(make(w, "assistente", q, r))


static func hire(w: GameWorld, cand: Dictionary) -> String:
	var t := w.user_team()
	if t == null:
		return "Sem equipe."
	if not t.staff_of(String(cand["role"])).is_empty():
		return "Você já tem um %s. Dispense o atual antes." % role_name(String(cand["role"])).to_lower()
	if t.balance < float(cand["wage"]) * 4.0:
		return "Caixa curto: contratar pede pelo menos quatro semanas de salário em caixa."
	var c := cand.duplicate()
	c["since"] = w.week
	t.staff.append(c)
	w.staff_market.erase(cand)
	if String(c["role"]) == "assistente":
		Assistant.hired(w)
	w.add_news("equipe", "%s contrata %s como %s." % [t.name, String(c["name"]), role_name(String(c["role"])).to_lower()])
	return ""


## Troca em um só ato. Valida o candidato, o titular e a reserva antes de pagar
## a rescisão. A saída encerra a formação e libera as sessões não realizadas.
static func replace_member(w: GameWorld, current: Dictionary, cand: Dictionary) -> String:
	var t := w.user_team()
	if t == null or w.is_president() or not w.staff_market.has(cand) or t.staff_of(String(cand.role)) != current:
		return I18n.t("A vaga ou o candidato mudou.")
	if not current.is_empty():
		var severance := float(current.wage) * 2.0
		if t.balance + Coaching.refund(current) - severance < float(cand.wage) * 4.0:
			return I18n.t("A troca exige quatro salários em caixa após a rescisão.")
		fire(w, int(current.id))
	return hire(w, cand)


## Aulas pré-pagas voltam ao caixa também na saída por dívida ou por convite rival.
static func leave(w: GameWorld, s: Dictionary) -> void:
	Coaching.cancel(w, s)
	w.user_team().staff.erase(s)


static func fire(w: GameWorld, staff_id: int) -> void:
	var t := w.user_team()
	for s: Dictionary in t.staff:
		if int(s["id"]) == staff_id:
			# Multa: duas semanas de salário.
			t.add_money(w.week, "Rescisão de %s" % String(s["name"]), -float(s["wage"]) * 2.0)
			leave(w, s)
			if String(s["role"]) == "assistente":
				Assistant.log_line(w, "Dispensado: tudo volta para as suas mãos.", 0, "")
			return
