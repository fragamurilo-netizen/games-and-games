class_name Camp
extends RefCounted
## Camp: o campo de treino das semanas antes da luta. Começa oito semanas antes (ou quando a
## luta é marcada, se for em cima da hora) e vale só para aquela luta: junta pontos de forma
## toda semana (`week`) e, na noite, vira ajuste de atributo (`mods`) pelo foco escolhido.
##
## O que o jogador decide (aba Treino do perfil, enquanto houver luta marcada):
## - foco: estudar o adversário, afiar o ponto forte, fôlego ou corte de peso;
## - onde: em casa (os técnicos da academia) ou fora, numa academia grande (paga por semana);
## - sparring contratado: parceiros que imitam o adversário (pago, rende mais, risco de lesão);
## - a intensidade do treino é a mesma da aba: pesado junta mais forma e cansa. Chegar na semana
##   da luta com a condição física baixa cobra fôlego e queixo, então as últimas semanas pedem
##   treino leve.
## Durante o camp o treino normal rende 75% (o tempo vai para a luta, não para evoluir).
##
## Os lutadores das outras equipes fazem o camp sozinhos (`auto_points`): a qualidade vem da
## academia, do jeito do lutador e de um pouco de sorte.

## Semanas de camp antes da luta.
const WEEKS := 8
const AWAY_QUALITY := 80.0
const FOCUS := {
	"plano": {"name": "Estudar o adversário", "help": "Treina a resposta para a arma mais forte dele: rende QI de luta e a defesa certa."},
	"forte": {"name": "Afiar o ponto forte", "help": "Aposta no que o seu lutador faz de melhor."},
	"folego": {"name": "Fôlego", "help": "Gás para a luta longa. Vale mais em luta de cinco rounds."},
	"peso": {"name": "Corte de peso", "help": "Dieta desde cedo: bate o peso sem drama e sem perder o fôlego."},
}
const FOCUS_ORDER := ["plano", "forte", "folego", "peso"]

## Onde fazer o camp (1.50): em casa ou num dos campos de fora, cada um com o seu forte (como os
## campos de altitude, de muay thai na Tailândia e de wrestling no Daguestão da vida real). Nomes
## inventados. q: nível dos técnicos; cost: peso do preço por semana; bonus: atributos que o
## lugar ensina na noite (cheio com o camp inteiro lá); spar: já tem parceiro de nível.
const PLACES := {
	"casa": {"name": "Em casa", "where": "", "q": 0.0, "cost": 0.0, "bonus": {}, "help": "Os técnicos da academia. De graça."},
	"centro": {"name": "Desert Peak Performance", "where": "Las Vegas, EUA", "q": 86.0, "cost": 1.35, "bonus": {"qi": 1.0, "defesa": 1.0},
		"help": "Centro de alto rendimento: os melhores técnicos e ciência do esporte."},
	"altitude": {"name": "Serra Alta Camp", "where": "Toluca, México", "q": 72.0, "cost": 0.95, "bonus": {"cardio": 3.0, "coracao": 1.5},
		"help": "Treino na altitude: o fôlego chega lá em cima na noite."},
	"thai": {"name": "Baan Sila Muay Thai", "where": "Phuket, Tailândia", "q": 78.0, "cost": 0.8, "bonus": {"chutes": 2.0, "clinch": 2.0},
		"help": "Duas sessões por dia com veteranos do estádio: chute e clinch."},
	"dag": {"name": "Kaspiy Wrestling", "where": "Makhachkala, Rússia", "q": 80.0, "cost": 0.85, "bonus": {"queda": 2.0, "def_queda": 2.0, "por_cima": 1.0},
		"help": "Tatame de wrestling sem fim: quedas e defesa de queda."},
	"rio": {"name": "Casa do Tatame", "where": "Rio de Janeiro, Brasil", "q": 76.0, "cost": 0.7, "bonus": {"finalizacao": 2.0, "def_finalizacao": 2.0, "por_baixo": 1.0},
		"help": "Faixas-pretas de competição: finalização e defesa no chão."},
}
const PLACE_ORDER := ["casa", "centro", "altitude", "thai", "dag", "rio"]
## Polimento: nas duas últimas semanas o treino fica leve sozinho (condição cheia na noite).
const TAPER_WEEKS := 2


## O lugar do camp (save de antes da 1.50 guardava só "fora").
static func place_of(c: Dictionary) -> String:
	var p := String(c.get("place", "casa"))
	if p == "fora":
		return "centro"
	return p if PLACES.has(p) else "casa"


static func place_name(key: String) -> String:
	return String((PLACES.get(key, PLACES["casa"]) as Dictionary)["name"])


## O campo de fora que mais combina com o foco e com o adversário.
static func suggest_place(f: Fighter, opp: Fighter, focus: String) -> String:
	if focus == "folego":
		return "altitude"
	if focus == "forte":
		var sa: Array = strong_attrs(f)
		if sa.has("queda"):
			return "dag"
		if sa.has("finalizacao"):
			return "rio"
		return "thai"
	if opp != null:
		match counter_attr(opp):
			"def_queda":
				return "dag"
			"def_finalizacao":
				return "rio"
	return "centro"


## Fase do camp pelas semanas que faltam.
static func phase(left: int) -> String:
	if left <= 0:
		return "Semana da luta"
	if left <= TAPER_WEEKS:
		return "Polimento"
	if left <= 5:
		return "Específico"
	return "Base"


## Parceiro de sparring da própria equipe (o id, ou -1): de graça, rende mais quando ele luta
## parecido com o adversário.
static func partner(w: GameWorld, f: Fighter) -> Fighter:
	var p := w.fighter(int(f.camp.get("partner", -1)))
	if not contact_ok(f) or p == null or p.retired or p.team_id != f.team_id or p.id == f.id or not contact_ok(p):
		return null
	if f.bout_id >= 0 and p.bout_id == f.bout_id:
		return null
	return p


## Colegas de equipe que servem de parceiro (categoria vizinha, sem lesão), os mais parecidos
## com o adversário primeiro.
static func partner_options(w: GameWorld, f: Fighter, opp: Fighter) -> Array:
	var out: Array = []
	if not contact_ok(f):
		return out
	var di := DataDB.divisions().map(func(d: Dictionary) -> String: return String(d["id"]))
	var my := di.find(f.division)
	for m: Fighter in w.user_fighters():
		if m.id == f.id or m == opp or not contact_ok(m) or m.retired:
			continue
		if absi(di.find(m.division) - my) > 1 or m.division.substr(0, 1) != f.division.substr(0, 1):
			continue
		out.append(m)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return partner_fit(a, opp) > partner_fit(b, opp))
	return out


## Quanto o parceiro rende (1,05 a 1,18): luta parecido com o adversário e é bom.
static func partner_fit(p: Fighter, opp: Fighter) -> float:
	if p == null:
		return 1.0
	var same := opp != null and strong_attrs(p) == strong_attrs(opp)
	return 1.05 + (0.08 if same else 0.0) + clampf((p.level() - 50.0) / 400.0, 0.0, 0.05)


## A luta marcada para a qual o camp vale (ou null).
static func bout_of(w: GameWorld, f: Fighter) -> Bout:
	var b := w.bout(f.bout_id)
	return b if b != null and b.status == "marcada" else null


static func blank(b: Bout, week: int) -> Dictionary:
	return {"bout": b.id, "focus": "plano", "place": "casa", "spar": false, "weeks": 0, "pts": 0.0, "cost": 0.0, "start": week, "taper": true}


## Camp do lutador para a luta marcada (cria na primeira vez; vazio se não há luta).
static func ensure(w: GameWorld, f: Fighter) -> Dictionary:
	var b := bout_of(w, f)
	if b == null:
		if not f.camp.is_empty():
			_restore(f)
			f.camp = {}
		return {}
	if int(f.camp.get("bout", -1)) != b.id:
		var c := blank(b, w.week)
		# O foco começa no que a comissão escolheria (o mesmo das outras equipes); o jogador muda
		# na aba Treino. Mantém o jeito de trabalhar do camp anterior (onde, sparring e parceiro).
		c["focus"] = auto_focus(f, b)
		if not f.camp.is_empty():
			_restore(f)
			c["place"] = place_of(f.camp)
			c["spar"] = bool(f.camp.get("spar", false))
			c["partner"] = int(f.camp.get("partner", -1))
			c["taper"] = bool(f.camp.get("taper", true))
		f.camp = c
	return f.camp


## Semanas de camp que ainda faltam (a semana da luta não conta: é só a pesagem).
static func weeks_left(w: GameWorld, f: Fighter) -> int:
	var b := bout_of(w, f)
	if b == null:
		return 0
	return clampi(b.week - w.week, 0, WEEKS)


## Semanas até o camp começar (0 = já começou).
static func starts_in(w: GameWorld, f: Fighter) -> int:
	var b := bout_of(w, f)
	if b == null:
		return 0
	return maxi(0, b.week - w.week - WEEKS)


static func in_window(w: GameWorld, f: Fighter) -> bool:
	var b := bout_of(w, f)
	return b != null and b.week > w.week and b.week - w.week <= WEEKS


# --- Custos -------------------------------------------------------------------------------

## Os custos acompanham o tamanho da luta (a bolsa garantida): camp completo fora de casa, com
## sparring, por oito semanas custa perto de um quarto da bolsa.
static func _show(w: GameWorld, f: Fighter) -> float:
	var b := bout_of(w, f)
	return float(b.purse_of(f.id).get("show", 2500.0)) if b != null else 2500.0


static func spar_cost(w: GameWorld, f: Fighter) -> float:
	if w.role == "atleta" and w.is_user_fighter(f) and float((w.athlete.get("rt", {}) as Dictionary).get("fee", 0.0)) > 0.0:
		# O atleta combina o preço com quem veio fazer sparring.
		return float(w.athlete.rt.fee)
	return maxf(60.0, snappedf(_show(w, f) * 0.012, 10.0))


static func away_cost(w: GameWorld, f: Fighter, place: String = "centro") -> float:
	var k := float((PLACES.get(place, PLACES["centro"]) as Dictionary)["cost"])
	if k <= 0.0:
		return 0.0
	return maxf(100.0, snappedf(_show(w, f) * 0.02 * k, 10.0))


## A escolha permanece salva durante o afastamento. Não cobrar ou dar bônus de
## sparring sem contato, inclusive quando a lesão é do parceiro da equipe.
static func contact_ok(f: Fighter) -> bool:
	return f.suspension <= 0 and f.injury.is_empty()


static func has_sparring(f: Fighter) -> bool:
	return contact_ok(f) and bool(f.camp.get("spar", false))


static func intensity_for(f: Fighter) -> int:
	return clampi(int(f.training.get("intensity", 1)), 0, 2) if contact_ok(f) else 0


static func weekly_cost(w: GameWorld, f: Fighter) -> float:
	var c := f.camp
	if c.is_empty():
		return 0.0
	var cost := away_cost(w, f, place_of(c)) + (spar_cost(w, f) if has_sparring(f) else 0.0)
	if _boarding(w, f):
		cost += FightJourney.price(w, f)
	return cost


## Previsão com as escolhas atuais, incluindo a viagem uma vez.
static func remaining_cost(w: GameWorld, f: Fighter) -> float:
	var weeks := weeks_left(w, f)
	if weeks == 0 or f.camp.is_empty():
		return 0.0
	var total := weekly_cost(w, f) * weeks
	if weeks > 1 and bool(f.camp.get("early", false)) and not bool(f.camp.get("arrived", false)):
		if FightJourney.forecast(w, f, bout_of(w, f)).can_adapt:
			total += FightJourney.price(w, f)
	return total


## A viagem é cobrada junto com a última semana, uma vez. Uma troca de sede
## pode tornar a reserva desnecessária antes de qualquer gasto.
static func _boarding(w: GameWorld, f: Fighter) -> bool:
	if not bool(f.camp.get("early", false)) or bool(f.camp.get("arrived", false)):
		return false
	var b := bout_of(w, f)
	return b != null and b.week - w.week == 1 and bool(FightJourney.forecast(w, f, b).can_adapt)


# --- Semana -------------------------------------------------------------------------------

## Qualidade dos técnicos que tocam o camp.
static func coach_quality(w: GameWorld, f: Fighter, team: Team) -> float:
	var home := Morale.gym_quality(w, team)
	var pl := place_of(f.camp)
	if pl != "casa":
		return maxf(home, float(PLACES[pl]["q"]))
	return home


## Pontos de forma que uma semana de camp rende hoje (para a prévia na tela).
static func week_gain(w: GameWorld, f: Fighter, team: Team) -> float:
	if not f.injury.is_empty() or int(f.training.get("off", -1)) == w.week:
		return 0.0
	var intensity := intensity_for(f)
	var g: float = (3.0 + coach_quality(w, f, team) * 0.1) * [0.72, 1.0, 1.22][intensity]
	if f.condition < 70.0:
		g *= 0.75
	if has_sparring(f):
		g *= 1.2
	g *= partner_fit(partner(w, f), w.fighter(bout_of(w, f).other(f.id)) if bout_of(w, f) != null else null)
	return g * Persona.train_k(f) * Morale.train_k(w, f) * Facilities.camp_k(team)


## Uma semana de camp (equipe do jogador). Chamado antes do treino da semana.
static func week(w: GameWorld, f: Fighter, team: Team) -> void:
	var c := ensure(w, f)
	if c.is_empty() or not in_window(w, f):
		return
	var cost := weekly_cost(w, f)
	var left := weeks_left(w, f)
	# Polimento: treino leve sozinho nas últimas semanas (volta ao que era depois da luta).
	if bool(c.get("taper", true)) and left <= TAPER_WEEKS and int(f.training.get("intensity", 1)) > 0 and not c.has("prev_int"):
		c["prev_int"] = int(f.training.get("intensity", 1))
		f.training["intensity"] = 0
	if cost > 0.0 and team != null:
		if team.balance < cost:
			c["place"] = "casa"
			c["early"] = false
			c["spar"] = false
			w.add_news("equipe", "Sem caixa para o camp de %s: voltou a treinar em casa, sem sparring contratado." % f.display_name(), [f.id], true)
		else:
			if _boarding(w, f):
				c["arrived"] = true
			team.add_money(w.week, "Camp de %s" % f.short_name(), -cost)
			c["cost"] = float(c.get("cost", 0.0)) + cost
	c["trained_at"] = place_of(c)
	c["weeks"] = int(c.get("weeks", 0)) + 1
	var gain := week_gain(w, f, team)
	c["pts"] = minf(100.0, float(c.get("pts", 0.0)) + gain)
	var pl := place_of(c)
	var at: Dictionary = c.get("at", {})
	at[pl] = int(at.get(pl, 0)) + 1
	c["at"] = at
	var lg: Array = c.get("log", [])
	lg.append([w.week, snappedf(gain, 0.1), pl, phase(left)])
	c["log"] = lg.slice(maxi(0, lg.size() - 8))
	# Parceiro da casa: de vez em quando um dos dois se machuca no sparring duro.
	var pt := partner(w, f)
	if pt != null and w.rng.randf() < 0.004:
		Development.injure(w, pt, "Mão inchada", w.rng.randi_range(1, 3), "no sparring de %s" % f.short_name())
	# Sparring duro machuca de vez em quando.
	if has_sparring(f) and w.rng.randf() < 0.006:
		Development.injure(w, f, "Corte no supercílio", w.rng.randi_range(2, 4), "no sparring")


# --- Na noite -----------------------------------------------------------------------------

## Camp das outras equipes: pontos de forma pela academia, pelo jeito dele e pela sorte.
static func auto_points(w: GameWorld, f: Fighter, b: Bout) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, f.id, "camp"])
	var team := w.team(f.team_id)
	var q := team.staff_quality("striking") if team != null else 22.0
	return clampf((3.0 + q * 0.1) * 6.5 * Persona.train_k(f) * lerpf(0.9, 1.08, f.morale / 100.0) * r.randf_range(0.75, 1.2), 8.0, 100.0)


static func auto_focus(f: Fighter, b: Bout) -> String:
	if b.rounds >= 5 and f.a("cardio") < 62.0:
		return "folego"
	return "plano" if f.a("qi") >= 58.0 else "forte"


static func has_own(w: GameWorld, f: Fighter, b: Bout) -> bool:
	return w.is_user_fighter(f) and int(f.camp.get("bout", -1)) == b.id


## O atleta controlado pelo jogador tem o camp dele, dia a dia (athlete_camp.gd).
static func lived(w: GameWorld, f: Fighter, b: Bout) -> bool:
	return w.role == "atleta" and has_own(w, f, b)


static func points(w: GameWorld, f: Fighter, b: Bout) -> float:
	if lived(w, f, b):
		return float(load("res://scripts/systems/athlete_camp.gd").night(w, f).form) * 100.0
	if has_own(w, f, b):
		return float(f.camp.get("pts", 0.0))
	return auto_points(w, f, b)


static func focus_of(w: GameWorld, f: Fighter, b: Bout) -> String:
	if has_own(w, f, b):
		return String(f.camp.get("focus", "plano"))
	return auto_focus(f, b)


## A defesa que responde à arma mais forte do adversário.
static func counter_attr(opp: Fighter) -> String:
	var st := opp.avg(["maos", "chutes", "potencia"])
	var wr := opp.avg(["queda", "por_cima"])
	var jj := opp.avg(["finalizacao", "por_baixo"])
	if wr >= st and wr >= jj:
		return "def_queda"
	if jj > st:
		return "def_finalizacao"
	return "defesa"


## Os dois atributos do ponto forte dele.
static func strong_attrs(f: Fighter) -> Array:
	var st := f.avg(["maos", "chutes", "potencia"])
	var wr := f.avg(["queda", "por_cima"])
	var jj := f.avg(["finalizacao", "por_baixo"])
	if wr >= st and wr >= jj:
		return ["queda", "por_cima"]
	if jj > st:
		return ["finalizacao", "por_baixo"]
	return ["chutes" if f.a("chutes") > f.a("maos") else "maos", "movimentacao"]


## Ajustes de atributo que o camp dá na noite da luta.
static func mods(w: GameWorld, f: Fighter, opp: Fighter, b: Bout) -> Dictionary:
	if lived(w, f, b):
		return load("res://scripts/systems/athlete_camp.gd").mods(w, f, opp, b)
	var own := has_own(w, f, b)
	var vk := Facilities.video_k(w.team(f.team_id)) if own else 1.0
	return mods_for(points(w, f, b), focus_of(w, f, b), f, opp, b, own and has_sparring(f), vk, f.camp.get("at", {}) if own else {})


## Volta o treino ao que era antes do polimento.
static func _restore(f: Fighter) -> void:
	if f.camp.has("prev_int"):
		f.training["intensity"] = int(f.camp["prev_int"])
		f.camp.erase("prev_int")


static func mods_for(pts: float, focus: String, f: Fighter, opp: Fighter, b: Bout, spar: bool, video_k: float = 1.0, at: Dictionary = {}) -> Dictionary:
	var k := clampf(pts / 100.0, 0.0, 1.0)
	var m := {"cardio": 2.0 * k, "velocidade": 1.0 * k}
	# O que cada campo de fora ensina, pelo tempo que ele passou lá (cheio com o camp inteiro).
	for pl: String in at:
		if not PLACES.has(pl) or pl == "casa":
			continue
		var share := clampf(float(at[pl]) / float(WEEKS - TAPER_WEEKS), 0.0, 1.0)
		var bonus: Dictionary = PLACES[pl]["bonus"]
		for a: String in bonus:
			m[a] = float(m.get(a, 0.0)) + float(bonus[a]) * share * k
	match focus:
		"plano":
			var s := (1.25 if spar else 1.0) * video_k
			m["qi"] = 4.0 * k * s
			var ca := counter_attr(opp)
			m[ca] = float(m.get(ca, 0.0)) + 4.0 * k * s
		"forte":
			for a: String in strong_attrs(f):
				m[a] = float(m.get(a, 0.0)) + 3.0 * k
		"folego":
			m["cardio"] = float(m["cardio"]) + (6.0 if b.rounds >= 5 else 4.0) * k
			m["coracao"] = 2.0 * k
		"peso":
			pass
	for a: String in m.keys():
		m[a] = snappedf(float(m[a]), 0.1)
		if absf(float(m[a])) < 0.05:
			m.erase(a)
	return m


## Quanto do sofrimento do corte de peso o camp tira (0–0,8). Só com o foco no peso.
static func cut_relief(w: GameWorld, f: Fighter, b: Bout) -> float:
	if focus_of(w, f, b) != "peso":
		return 0.0
	return clampf(points(w, f, b) / 100.0, 0.0, 1.0) * 0.8


static func label(pts: float) -> String:
	if pts >= 85.0:
		return "impecável"
	if pts >= 65.0:
		return "muito bom"
	if pts >= 45.0:
		return "bom"
	if pts >= 25.0:
		return "curto"
	return "quase sem camp"


## O que o camp rende na noite, em texto: ["+3 QI de luta", "+3 defesa de queda", ...].
static func gain_lines(m: Dictionary) -> Array:
	var keys := m.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return float(m[a]) > float(m[b]))
	var out: Array = []
	for a: String in keys:
		var v := int(round(float(m[a])))
		if v != 0:
			out.append("%s %s" % [Fmt.signed(v), String(Fighter.ATTR_NAMES.get(a, a)).to_lower().replace("qi de luta", "QI de luta")])
	return out
