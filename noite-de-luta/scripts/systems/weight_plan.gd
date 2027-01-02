class_name WeightPlan
extends RefCounted
## Peso entre as lutas e a categoria.
##
## - **Dieta** (`Fighter.diet`): relaxada (come o que quer entre as lutas: a moral agradece, mas o
##   peso fora de luta sobe e o corte pesa mais), controlada (dieta de atleta) ou rígida (o corte
##   fica bem mais leve, mas cansa a cabeça de quem não tem disciplina). As academias da CPU fazem
##   a dieta controlada; o jogador escolhe na ficha (aba Treino).
## - **Corte** (`cut`): quanto do peso de fora de luta precisa sair até a pesagem. Acima de 12% é
##   perigoso: na semana da luta o atleta pode passar mal e ir para o hospital (a luta cai e a
##   comissão quer que ele suba de categoria). O nutricionista avisa antes (decisão).
## - **Categoria**: o jogador pode pedir para avaliar a troca (subir, descer ou ficar), sempre com o
##   corte novo e o que muda: quem sobe pequeno perde força e queixo contra gente maior; quem troca
##   recomeça um pouco abaixo no ranking; campeão deixa o cinturão vago.

const DIETS := {
	"relaxado": {"name": "Relaxado", "desc": "Come o que quer entre as lutas. A moral agradece, mas o corte pesa mais e errar o peso fica mais fácil.", "kg": 1.035, "miss": 1.6, "harsh": 1.3},
	"controlado": {"name": "Controlado", "desc": "Dieta de atleta entre as lutas, sem exagero.", "kg": 1.0, "miss": 1.0, "harsh": 1.0},
	"rigido": {"name": "Rígido", "desc": "Dieta apertada o ano todo. O corte fica bem mais leve, mas cansa a cabeça de quem não tem disciplina.", "kg": 0.975, "miss": 0.6, "harsh": 0.7},
}
const ORDER := ["relaxado", "controlado", "rigido"]
## Corte a partir do qual o nutricionista se preocupa e o corpo pode não aguentar.
const DANGER := 0.12
const SAFE := 0.08


static func diet_of(f: Fighter) -> Dictionary:
	return DIETS.get(f.diet, DIETS["controlado"])


static func diet_name(key: String) -> String:
	return String((DIETS.get(key, {}) as Dictionary).get("name", key))


## Peso de fora de luta com a dieta de agora.
static func walk_kg(f: Fighter) -> float:
	return f.natural_kg * float(diet_of(f)["kg"])


static func limit_of(div: String) -> float:
	return float(DataDB.division(div).get("limit_kg", 70.0))


# Limites oficiais em libras. A categoria representa a mesma turma de atletas na
# liga com hidratação, mas o teto da balança é diferente.
const DIV_LB := {"M57": 125, "M61": 135, "M66": 145, "M70": 155, "M77": 170, "M84": 185, "M93": 205, "M120": 265, "F52": 115, "F57": 125, "F61": 135, "F66": 145}
const HYDRATED_LB := {"M57": 135, "M61": 145, "M66": 155, "M70": 170, "M77": 185, "M84": 205, "M93": 225, "M120": 265, "F52": 125, "F57": 135, "F61": 145, "F66": 155}


static func strict_limit(b: Bout, rules: Dictionary) -> bool:
	return b.title or b.interim or b.belt != "" or b.lg in ["vfl:f", "zen:t"] or rules.get("weigh", "") == "hidratacao"


static func scale_limit(b: Bout, rules: Dictionary) -> float:
	# Uma falha na pesagem pode tirar o cinturão de jogo. Preserve o acordo inicial.
	if b.weigh.has("limit"):
		return float(b.weigh.limit)
	var table := HYDRATED_LB if rules.get("league", "") == "zen" else DIV_LB
	var lb := float(table.get(b.division, 0))
	if lb <= 0.0:
		return limit_of(b.division)
	return snappedf((lb + (0.0 if strict_limit(b, rules) else 1.0)) * 0.45359237, 0.1)


## No jogo a comissão abre uma segunda janela para excesso pequeno na
## véspera. A nova leitura e o tempo perdido ficam fixos para essa luta.
static func recheck(w: GameWorld, b: Bout, f: Fighter, rule: String, kg: float, limit: float, staff: float, relief: float) -> Dictionary:
	var out := {"kg":kg, "loss":0.0, "strain":0.0}
	var excess := kg - limit
	if rule != "vespera" or excess < 0.05 or excess > minf(1.0, limit * 0.013):
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, b.id, f.id, "retorno à balança"])
	var ready := clampf(0.3 + staff * 0.003 + float(Persona.profile(f).discipline) * 0.24 + relief * 0.23, 0.0, 1.0)
	var delta := snappedf(minf(excess, rng.randf_range(0.12, 0.25 + 0.64 * ready)), 0.1)
	out.kg = maxf(limit, snappedf(kg - delta, 0.1))
	out.loss = minf(snappedf(0.15 + delta * 0.30, 0.1), maxf(0.0, night_kg(out.kg, walk_kg(f), rule, staff / 100.0) - float(out.kg)))
	out.strain = delta / maxf(limit, 1.0) * (1.6 - ready)
	return out


static func fine(b: Bout, fid: int) -> float:
	var missed: Array = b.weigh.get("missed", [])
	if missed.size() != 1 or int(missed[0]) != fid:
		return 0.0
	return snappedf(float(b.purse_of(fid).get("show",0.0)) * FightWeek.WEIGHT_FINE, 0.01)


## No modo presidente a comissão registra o incidente em FightWeek.
## No modo empresário a perda do título também vale para os rivais.
static func belt_on_scale(w: GameWorld, b: Bout) -> void:
	var missed: Array = b.weigh.get("missed", [])
	if missed.is_empty() or not (b.title or b.interim):
		return
	var champ := int(w.champions.get(b.division, -1))
	if b.title and champ in missed:
		var f := w.fighter(champ)
		FightWeek._strip(w, b, f)
		w.add_news("cinturao", "%s perdeu o cinturão na balança." % f.display_name(), [champ], true)
	if missed.size() == 2:
		b.title = false
		b.interim = false
		b.title_for = -1
	elif b.title and champ >= 0 and champ not in missed:
		b.title = false
	elif b.title or b.interim:
		b.title_for = b.other(int(missed[0]))


## Estimativa de simulação. A janela até a luta limita a recuperação de massa.
static func night_kg(measured: float, walk: float, schedule: String, readiness: float = 0.5) -> float:
	var room := maxf(0.0, walk - measured)
	var recovery := clampf(readiness, 0.0, 1.0)
	var regain := minf(room * (0.63 + 0.19 * recovery), measured * (0.065 + 0.03 * recovery))
	if schedule == "mesmo_dia":
		regain = minf(0.25 * room, measured * 0.025)
	elif schedule == "hidratacao":
		regain = minf(0.12 * room, measured * 0.014)
	return snappedf(measured + regain, 0.1)


## Corte até o limite da categoria (0 a 1).
static func cut(f: Fighter, limit: float) -> float:
	var kg := maxf(1.0, walk_kg(f))
	return maxf(0.0, (kg - limit) / kg)


static func cut_for(f: Fighter, div: String) -> float:
	return cut(f, limit_of(div))


## Nome do risco do corte: seguro, duro ou perigoso.
static func cut_label(c: float) -> String:
	if c >= DANGER:
		return "Perigoso"
	if c >= SAFE:
		return "Duro"
	return "Seguro"


static func cut_color(c: float) -> Color:
	if c >= DANGER:
		return UIColors.RED
	if c >= SAFE:
		return UIColors.ORANGE
	return UIColors.GREEN


## Multiplicador da chance de errar o peso e do castigo do corte (ver Career.weigh_in).
static func miss_k(f: Fighter) -> float:
	return float(diet_of(f)["miss"])


static func harsh_k(f: Fighter) -> float:
	return float(diet_of(f)["harsh"])


## Quem sobe pequeno demais para a categoria sente o tamanho do outro: força e queixo caem.
static func size_mods(f: Fighter, limit: float) -> Dictionary:
	var gap := (limit * 0.99 - walk_kg(f)) / limit
	if gap <= 0.0:
		return {}
	var k := clampf(gap * 40.0, 0.0, 6.0)
	return {"forca": -k, "queixo": -k * 0.6}


## Lesão de treino: dieta rígida com a cabeça cansada machuca mais.
static func injury_k(f: Fighter) -> float:
	if f.diet == "rigido" and f.morale < 45.0:
		return 1.25
	return 1.0


## Treino: dieta rígida rende menos para quem não tem disciplina.
static func train_k(f: Fighter) -> float:
	if f.diet != "rigido":
		return 1.0
	return lerpf(0.9, 1.0, float(Persona.profile(f).get("discipline", 0.5)))


## Semana a semana na equipe do jogador: a dieta mexe na moral e no corpo.
static func week(w: GameWorld, f: Fighter) -> void:
	if f.diet == "controlado":
		return
	var disc := float(Persona.profile(f).get("discipline", 0.5))
	if f.diet == "relaxado":
		if f.morale < 75.0 and w.week % 4 == 0:
			Morale.bump(w, f, 1.0, "Folga na dieta")
		f.look["bf"] = snappedf(clampf(float(f.look.get("bf", 0.15)) + 0.0006, 0.04, 0.6), 0.001)
	else:
		if w.week % 4 == 0 and disc < 0.55:
			Morale.bump(w, f, -1.0 - (0.55 - disc) * 4.0, "Dieta rígida")
		f.look["bf"] = snappedf(clampf(float(f.look.get("bf", 0.15)) - 0.0006, 0.05 if not f.is_female() else 0.12, 0.6), 0.001)


static func set_diet(w: GameWorld, f: Fighter, key: String) -> void:
	if not DIETS.has(key) or key == f.diet:
		return
	f.diet = key
	if w.is_user_fighter(f):
		w.add_news("equipe", "Dieta de %s: %s." % [f.short_name(), diet_name(key).to_lower()], [f.id])


# --- Semana da luta ---------------------------------------------------------------------------

## Começo da semana: quem tem luta no sábado e corte perigoso pode passar mal tentando bater o
## peso. A luta cai, ele vai para o hospital e a comissão pede para subir de categoria.
static func fight_week(w: GameWorld) -> void:
	for b: Bout in w.bouts.values():
		if b.status != "marcada" or b.week != w.week:
			continue
		var limit := scale_limit(b, Promotions.rules_for_bout(w, b))
		for fid: int in [b.a, b.b]:
			var f := w.fighter(fid)
			if f == null:
				continue
			var c := cut(f, limit)
			if w.role == "atleta" and w.is_user_fighter(f):
				c = load("res://scripts/systems/athlete_camp.gd").danger(w, f)
			if c < DANGER:
				continue
			var team := w.team(f.team_id)
			var nutri := team.staff_quality("nutri") if team != null else 30.0
			var p := (c - DANGER) * 1.8 * (1.3 - nutri / 100.0) * Persona.weight_k(f) * (1.0 - Camp.cut_relief(w, f, b) * 0.7) * Facilities.cut_k(team)
			var r := RandomNumberGenerator.new()
			r.seed = hash([w.seed, b.id, f.id, "hospital"])
			if r.randf() >= clampf(p, 0.0, 0.35):
				continue
			_hospital(w, f, b, c)
			break


static func _hospital(w: GameWorld, f: Fighter, b: Bout, c: float) -> void:
	var dn := Matchmaker.division_name(f.division, true)
	Career.cancel_bout(w, b, "%s passou mal no corte de peso" % f.display_name(), f.id)
	w.add_news("equipe" if w.is_user_fighter(f) else "resultado", "%s passa mal no corte de peso e vai para o hospital. Corte de %d%% para os %s." % [f.display_name(), int(round(c * 100.0)), dn], [f.id], w.is_user_fighter(f))
	Health.injure(w, f, "desidratacao", "no corte de peso")
	Morale.bump(w, f, -6.0, "Passou mal no corte de peso")
	f.popularity = maxf(1.0, f.popularity - 1.0)
	Repute.add(w, f, -3.0, -4.0, "Passou mal no corte de peso")
	var up := neighbor(f, 1)
	if up == "":
		return
	if w.is_user_fighter(f) and not w.is_president():
		ask(w, f, "%s foi parar no hospital tentando bater o peso. A comissão quer subir de categoria." % f.short_name(), 1)
	elif int(w.champions.get(f.division, -1)) != f.id:
		change(w, f, up, "passou mal no corte de peso")


# --- Categoria --------------------------------------------------------------------------------

## A categoria vizinha (+1 acima, -1 abaixo) do mesmo sexo, ou "".
static func neighbor(f: Fighter, step: int) -> String:
	var divs := DataDB.divisions().filter(func(d: Dictionary) -> bool: return String(d.get("sex", "m")) == f.sex)
	for i in divs.size():
		if String(divs[i]["id"]) == f.division:
			var j := i + step
			if j >= 0 and j < divs.size():
				return String(divs[j]["id"])
	return ""


## Por que não dá para trocar agora ("" = pode).
static func block_reason(w: GameWorld, f: Fighter) -> String:
	if f.bout_id >= 0:
		return "Com luta marcada não dá para trocar de categoria."
	if not f.injury.is_empty():
		return "Machucada, ela não troca de categoria agora." if f.is_female() else "Machucado, ele não troca de categoria agora."
	return ""


## O que acontece em cada opção: [[rótulo, consequência, divisão], ...] (a última é ficar).
static func options(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var champ := int(w.champions.get(f.division, -1)) == f.id
	for step: int in [1, -1]:
		var div := neighbor(f, step)
		if div == "" or (Promotions.on_roster(w, f) and not Promotions.has_division(w, div)):
			continue
		var c := cut_for(f, div)
		var dn := Matchmaker.division_name(div, true)
		var label := ("Subir para os %s" if step > 0 else "Descer para os %s") % dn
		var detail := ""
		var small := not size_mods(f, limit_of(div)).is_empty()
		if small:
			detail = "Corte de %d%%. Fica pequeno para a categoria: perde força e queixo contra gente maior." % int(round(c * 100.0))
		else:
			detail = "Corte de %d%%, %s." % [int(round(c * 100.0)), cut_label(c).to_lower()]
		if champ:
			detail += " " + "O cinturão fica vago."
		else:
			var rk := w.rank_of(f)
			var at := 8 if rk >= 1 and rk <= 5 else (13 if rk >= 6 and rk <= 10 else 0)
			detail += " " + ("Entra no ranking de lá perto do %dº." % at if at > 0 else "Recomeça fora do top 15 de lá.")
		out.append([label, detail, div])
	var c0 := cut_for(f, f.division)
	out.append(["Ficar nos %s" % Matchmaker.division_name(f.division, true), "Segue com corte de %d%%." % int(round(c0 * 100.0)), f.division])
	return out


## Abre a decisão da categoria. `prefer` = 1 (subir) ou -1 (descer) vira a opção padrão quando
## quem pede é a comissão ou o nutricionista; 0 deixa ficar como padrão.
static func ask(w: GameWorld, f: Fighter, text: String, prefer: int = 0) -> void:
	var opts := options(w, f)
	var def := opts.size() - 1
	if prefer != 0:
		var want := neighbor(f, prefer)
		for i in opts.size():
			if String((opts[i] as Array)[2]) == want:
				def = i
	Decisions.add(w, "div", f.id, "Categoria de %s" % f.short_name(), text, opts, def, w.week + 1)


## O jogador pediu para avaliar a troca (botão na ficha).
static func request(w: GameWorld, f: Fighter) -> String:
	var why := block_reason(w, f)
	if why != "":
		return why
	ask(w, f, "Você pediu para avaliar a troca de categoria de %s." % f.short_name(), 0)
	return ""


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	var opts: Array = d.get("o", [])
	if i < 0 or i >= opts.size():
		return ""
	var div := String((opts[i] as Array)[2])
	if div == f.division:
		var t := "%s segue na categoria." % f.display_name()
		return t
	if block_reason(w, f) != "":
		return block_reason(w, f)
	var up: bool = limit_of(div) > limit_of(f.division)
	return change(w, f, div, "decidiu subir de categoria" if up else "decidiu descer de categoria")


## Troca de categoria (de qualquer um): cinturão vago, rating um pouco abaixo, o físico do novo peso.
static func change(w: GameWorld, f: Fighter, div: String, why: String) -> String:
	var old := f.division
	if Promotions.on_roster(w, f) and not Promotions.has_division(w, div):
		return I18n.t("O UFC não tem essa categoria.")
	if div == old or div == "":
		return ""
	if int(w.champions.get(old, -1)) == f.id:
		Org.record_vacate(w, old, f, "mudou de categoria e deixou o cinturão vago")
		w.champions[old] = -1
		w.add_news("cinturao", "%s deixa o cinturão dos %s vago para mudar de categoria." % [f.display_name(), Matchmaker.division_name(old, true)], [f.id], true)
		Titles.promote(w, old)
	if int(w.interim.get(old, -1)) == f.id:
		w.interim.erase(old)
	for o: Dictionary in w.offers.duplicate():
		if int(o["fighter"]) == f.id:
			w.offers.erase(o)
	# 3.31: quem tem nome entra direto no ranking da nova categoria (como o painel do UFC faz com
	# ex-campeão e top 5 que mudam de peso); o resto recomeça de fora do top 15.
	var was := w.rank_of(f)
	var champ_here := int(w.champions.get(div, -1)) == f.id
	Rivalry.archive_all(w, f, "mudou de categoria")
	f.division = div
	f.look["wt"] = float(DataDB.division(div).get("wt", 0.5))
	if not champ_here:
		if was == 0:
			f.vida["rank_in"] = 4
		elif was >= 1 and was <= 5:
			f.vida["rank_in"] = 8
		elif was >= 6 and was <= 10:
			f.vida["rank_in"] = 13
		else:
			f.rating -= 60.0
	var cats: Array = f.vida.get("cats", [])
	cats.append([w.week, old, div, why])
	f.vida["cats"] = cats
	var t := "%s vai para os %s." % [f.display_name(), Matchmaker.division_name(div, true)]
	if f.level() >= 66 or w.is_user_fighter(f) or w.is_followed(f):
		w.add_news("categoria", "%s sai dos %s para os %s: %s." % [f.display_name(), Matchmaker.division_name(old, true), Matchmaker.division_name(div, true), why], [f.id], w.is_user_fighter(f))
	return t


## Depois da luta, na equipe do jogador: corte perigoso → o nutricionista sugere subir; três
## derrotas seguidas com corte seguro na de baixo → sugere descer.
static func after_fight(w: GameWorld, f: Fighter) -> void:
	if not w.is_user_fighter(f) or w.is_president() or not Decisions.find(w, "div", f.id).is_empty():
		return
	var c := cut_for(f, f.division)
	if c >= DANGER + 0.01 and neighbor(f, 1) != "":
		ask(w, f, "O corte de %d%% está perigoso para %s. O nutricionista sugere subir de categoria." % [int(round(c * 100.0)), f.short_name()], 1)
		return
	var recent: Array = f.history.slice(maxi(0, f.history.size() - 3))
	var losses := recent.filter(func(h: Dictionary) -> bool: return String(h.get("res", "")) == "D").size()
	var down := neighbor(f, -1)
	if losses >= 2 and down != "":
		var cd := cut_for(f, down)
		if cd < DANGER:
			ask(w, f, "%s perdeu %d das últimas três. Na categoria de baixo, o corte seria de %d%%." % [f.short_name(), losses, int(round(cd * 100.0))], 0)


## As mudanças de categoria da carreira, com o porquê (3.31), para a ficha. As de verdade vêm das
## lutas reais (a categoria de cada luta do UFCStats): uma ou duas lutas fora e a volta é visita
## (superluta, BMF, substituição); a troca que fica é mudança. As do jogo vêm de `vida.cats`.
static func moves_lines(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var runs: Array = []
	for h: Dictionary in PastFights.of(w, f):
		var d := String(h.get("div", ""))
		if d == "":
			continue
		if runs.is_empty() or String((runs.back() as Dictionary)["div"]) != d:
			runs.append({"div": d, "n": 0, "y": int(GameWorld.date_of(int(h.get("week", 0)))["year"]), "title": false, "bmf": false})
		var r: Dictionary = runs.back()
		r["n"] = int(r["n"]) + 1
		if bool(h.get("title", false)) or bool(h.get("interim", false)):
			r["title"] = true
		if bool(h.get("bmf", false)):
			r["bmf"] = true
	var base := String((runs[0] as Dictionary)["div"]) if not runs.is_empty() else ""
	for i in range(1, runs.size()):
		var r: Dictionary = runs[i]
		if String(r["div"]) == base:
			continue
		var up := limit_of(String(r["div"])) > limit_of(base)
		var dn := Matchmaker.division_name(String(r["div"]), true)
		var back := String((runs[i + 1] as Dictionary)["div"]) == base if i + 1 < runs.size() else f.division == base
		var visit := int(r["n"]) <= 2 and back
		if visit:
			var why := "pelo cinturão de cima, sem largar a categoria" if bool(r["title"]) and up else ("pelo cinturão BMF" if bool(r["bmf"]) else ("pelo cinturão" if bool(r["title"]) else "numa luta fora da categoria"))
			var line := "%d: %s nos %s %s" % [r["y"], "subiu para lutar" if up else "desceu para lutar", dn, why]
			if not out.is_empty() and String(out.back()).trim_suffix(" (duas vezes)") == line:
				out[out.size() - 1] = line + " (duas vezes)"
			else:
				out.append(line)
		else:
			out.append("%d: %s para os %s" % [r["y"], "subiu" if up else "desceu", dn])
			base = String(r["div"])
	for c: Array in f.vida.get("cats", []):
		var yr := int(GameWorld.date_of(int(c[0]))["year"])
		var up2 := limit_of(String(c[2])) > limit_of(String(c[1]))
		out.append("%d: %s dos %s para os %s (%s)" % [yr, "subiu" if up2 else "desceu", Matchmaker.division_name(String(c[1]), true), Matchmaker.division_name(String(c[2]), true), String(c[3])])
	return out


## A presidência pode conversar com o elenco e com atletas de fora, inclusive
## do pena feminino. Na representação, a decisão é da equipe do jogador.
static func can_talk(w: GameWorld, f: Fighter) -> bool:
	return f != null and w.fighter(f.id) == f and f.is_pro() and not f.retired and (w.plays_ufc() or (not w.is_president() and w.is_user_fighter(f)))


static func talk_block(w: GameWorld, f: Fighter, target: String) -> String:
	if not can_talk(w, f) or target == "" or not target in [neighbor(f, -1), neighbor(f, 1)]:
		return "Essa mudança não está disponível."
	if (w.plays_ufc() or Promotions.on_roster(w, f)) and not Promotions.has_division(w, target):
		return "O UFC não tem essa categoria."
	var why := block_reason(w, f)
	if why != "":
		return why
	if Leagues.signed(f) or Rival.signed(f):
		return "Preciso resolver o contrato com a outra organização primeiro."
	if Reality.busy(f) or Doping.suspended(f) or not Decisions.find(w, "div", f.id).is_empty():
		return "Tenho uma pendência na carreira. Vamos conversar depois."
	if w.is_interim(f) or f.vida.has("duplo"):
		return "Antes preciso resolver a situação dos cinturões."
	if cut_for(f, target) >= DANGER:
		return "Esse corte seria perigoso para mim. Prefiro ficar onde estou."
	var moves: Array = f.vida.get("cats", [])
	if not moves.is_empty() and w.week - int(moves.back()[0]) < 12:
		return "Ainda estou me adaptando. Vamos esperar 12 semanas desde a última troca."
	return ""


static func talk(w: GameWorld, f: Fighter, target: String) -> String:
	var why := talk_block(w, f, target)
	if why != "":
		return why
	var result := change(w, f, target, "acordo após conversa sobre a categoria")
	Rankings.rebuild(w)
	UfcPath._cache.clear()
	return result
