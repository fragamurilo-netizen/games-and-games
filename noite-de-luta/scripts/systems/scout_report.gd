class_name ScoutReport
extends RefCounted
## Relatório completo do olheiro (3.36): a nota de A a E e o que vem com ela.
##
## A nota compara o que o olheiro enxerga (o nível de hoje e o teto da faixa) com a régua da casa:
## no presidente, o nível de quem está no fim do elenco da categoria (a vaga que ele tomaria);
## no empresário, a média dos melhores da equipe (no mínimo 60). Idade e riscos pesam. Quanto
## menos a equipe conhece o atleta, mais a nota vem do erro do olheiro (a mesma faixa das
## estrelas), e o relatório diz a confiança.
##
## O que entra no relatório, aos poucos, conforme o conhecimento:
## - onde ele entraria no elenco, hoje e no teto;
## - pontos fortes (sempre) e fracos (a partir de 35%);
## - cabeça (a partir de 55%, com erro): disciplina, frieza, ambição, ousadia e se ouve o córner;
## - riscos: queixo, lesões, doping, peso, tempo parado, idade e cartel contra gente fraca;
## - no presidente, uma estreia de nível parecido no elenco (só sugestão).
## Nada aqui sorteia: consultar não muda a semana seguinte.

const VERDICTS := {"A": "Contratar já", "B": "Boa aposta", "C": "Acompanhar", "D": "Só como complemento", "E": "Descartar"}
const ORDER := ["A", "B", "C", "D", "E"]
## Margem mínima de cada letra (A, B, C, D) sobre a régua.
const CUTS := [13.0, 6.0, 1.0, -5.0]
const CUTS_PRESIDENT := [10.0, 5.0, 0.0, -6.0]

static var _bars := {}
static var _bars_key := ""


## A régua da casa: o nível de quem já está lá.
static func bar(w: GameWorld, f: Fighter) -> float:
	var key := "%d:%d:%d:%s" % [w.get_instance_id(), w.week, w.user_team_id, w.role]
	if key != _bars_key:
		_bars.clear()
		_bars_key = key
	var slot := f.division if w.is_president() else "_equipe"
	if _bars.has(slot):
		return float(_bars[slot])
	var v := 62.0
	if w.is_president():
		var levels: Array = Promotions.roster(w, f.division).map(func(x: Fighter) -> int: return x.level())
		if levels.size() >= 3:
			levels.sort()
			v = float(levels[int((levels.size() - 1) * 0.1)])
	else:
		var mine := w.user_fighters()
		var total := 0.0
		var n := mini(5, mine.size())
		for i in n:
			total += float((mine[i] as Fighter).level())
		v = maxf(60.0, total / n if n > 0 else 60.0)
	_bars[slot] = v
	return v


static func confidence(k: float) -> String:
	if k >= 0.75:
		return I18n.t("Confiança alta")
	if k >= 0.5:
		return I18n.t("Confiança média")
	return I18n.t("Confiança baixa")


## Só a letra ("" sem nada para avaliar). É o que as listas mostram.
static func grade(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired:
		return ""
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return ""
	return _grade(w, f, est, _risk_weight(w, f, float(est["known"])))


## Quanto o atleta passa (ou fica abaixo) da régua da casa, na conta do olheiro.
static func margin(w: GameWorld, f: Fighter) -> float:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return -99.0
	return _margin(w, f, est, _risk_weight(w, f, float(est["known"])))


static func _margin(w: GameWorld, f: Fighter, est: Dictionary, risk: float) -> float:
	var lv := float(f.level())
	var top := float(est["mid"])
	var youth := clampf((26.0 - w.age_of(f)) * 0.8, -5.0, 4.0)
	var reach := 0.55 if w.is_president() else 0.65
	return top * reach + lv * (1.0 - reach) + youth - risk - bar(w, f)


static func _grade(w: GameWorld, f: Fighter, est: Dictionary, risk: float) -> String:
	var lv := float(f.level())
	var b := bar(w, f)
	var diff := _margin(w, f, est, risk)
	var cut: Array = CUTS_PRESIDENT if w.is_president() else CUTS
	var g := "E"
	for i in cut.size():
		if diff >= float(cut[i]):
			g = ORDER[i]
			break
	# O presidente quer gente pronta: longe da régua hoje, no máximo "acompanhar".
	if w.is_president() and lv < b - 12.0 and g in ["A", "B"]:
		g = "C"
	return g


# --- Riscos -------------------------------------------------------------------------------

static func _ko_losses(f: Fighter) -> int:
	return int(f.record.get("ko_l", 0))


static func _missed_weight(w: GameWorld, f: Fighter) -> int:
	var n := 0
	for i in range(f.history.size() - 1, maxi(-1, f.history.size() - 7), -1):
		var b := w.bout(int((f.history[i] as Dictionary).get("bout", -1)))
		if b != null and f.id in b.weigh.get("missed", []):
			n += 1
	return n


## Nível médio dos últimos adversários (-1 = poucas lutas para dizer).
static func _opposition(w: GameWorld, f: Fighter) -> float:
	var total := 0.0
	var n := 0
	for i in range(f.history.size() - 1, maxi(-1, f.history.size() - 6), -1):
		var o := w.fighter(int((f.history[i] as Dictionary).get("opp", -1)))
		if o != null and o != f:
			total += o.level()
			n += 1
	return total / n if n >= 3 else -1.0


## [texto, peso]. O peso entra na nota; o texto vai para o relatório.
static func risks(w: GameWorld, f: Fighter, k: float) -> Array:
	var out: Array = []
	var age := w.age_of(f)
	var kos := _ko_losses(f)
	if kos >= 3 or (k >= 0.5 and f.wear >= 4.0):
		out.append([I18n.t("Queixo já sentiu: %s") % Fmt.plural(kos, "derrota por nocaute", "derrotas por nocaute") if kos > 0 else I18n.t("Muito dano acumulado na cabeça"), 3.0])
	elif kos == 2:
		out.append([I18n.t("Duas derrotas por nocaute no cartel"), 1.5])
	var injuries := f.inj_log.size()
	if not f.sequelae.is_empty() and k >= 0.45:
		out.append([I18n.t("Lesão deixou sequela"), 2.5])
	elif injuries >= 3:
		out.append([I18n.t("Histórico de lesões: %d") % injuries, 1.5])
	if int(f.dope.get("cases", 0)) > 0:
		out.append([I18n.t("Já caiu no antidoping"), 2.5])
	var missed := _missed_weight(w, f)
	if missed > 0:
		out.append([I18n.t("Errou o peso em %s") % Fmt.plural(missed, "luta recente", "lutas recentes"), 1.5 * missed])
	if f.fights() > 0 and f.last_fight_week > -999:
		var idle := w.week - f.last_fight_week
		if idle >= 40:
			out.append([I18n.t("Parado há %d meses") % int(idle / 4.3), 1.5 if idle < 70 else 3.0])
	if age >= 34:
		out.append([I18n.t("%d anos: pouco tempo de auge pela frente") % age, 2.0])
	var opp := _opposition(w, f)
	if opp >= 0.0 and f.level() - opp >= 8.0 and int(f.record.get("w", 0)) > int(f.record.get("l", 0)):
		out.append([I18n.t("Cartel feito contra adversários fracos"), 1.0])
	if k >= 0.6:
		if Persona.has(f, "festeiro"):
			out.append([I18n.t("Vida noturna preocupa a comissão"), 1.0])
		if Persona.has(f, "encrenqueiro"):
			out.append([I18n.t("Dá trabalho no vestiário"), 1.0])
	return out


static func _risk_weight(w: GameWorld, f: Fighter, k: float) -> float:
	var total := 0.0
	for r: Array in risks(w, f, k):
		total += float(r[1])
	return minf(total, 8.0)


# --- Leitura ------------------------------------------------------------------------------

## Os dois atributos mais fortes e os dois mais fracos, no jeito de falar do olheiro.
static func _attrs(f: Fighter) -> Array:
	var keys: Array = Fighter.ATTRS.duplicate()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var x := f.a(a)
		var y := f.a(b)
		return x > y if x != y else a < b)
	return keys


static func strengths(f: Fighter) -> String:
	var keys := _attrs(f)
	return _join([String(Fighter.ATTR_NAMES[keys[0]]).to_lower(), String(Fighter.ATTR_NAMES[keys[1]]).to_lower()])


static func weaknesses(f: Fighter) -> String:
	var keys := _attrs(f)
	return _join([String(Fighter.ATTR_NAMES[keys[keys.size() - 1]]).to_lower(), String(Fighter.ATTR_NAMES[keys[keys.size() - 2]]).to_lower()])


static func _join(items: Array) -> String:
	if items.size() <= 1:
		return "".join(items)
	return ", ".join(items.slice(0, items.size() - 1)) + " " + I18n.t("e") + " " + String(items[-1])


const HEAD := {
	"discipline": ["Disciplinado no camp", "Precisa de cobrança no treino"],
	"composure": ["Frio sob pressão", "Sente a pressão das noites grandes"],
	"ambition": ["Quer o cinturão logo", "Pouca fome de subir"],
	"boldness": ["Vai para a troca", "Luta com cautela"],
	"coachability": ["Ouve o córner", "Difícil de treinar"],
}


## As duas marcas mais fortes da cabeça dele, com o erro do olheiro. Vazio abaixo de 55%.
static func head(f: Fighter, k: float) -> Array:
	if k < 0.55:
		return []
	var p := Persona.profile(f)
	var rows: Array = []
	for axis: String in HEAD:
		var v := float(p.get(axis, 0.5)) + Scouting._noise(f, "cabeca-" + axis) * (1.0 - k) * 0.25 - 0.5
		if absf(v) >= 0.12:
			rows.append([absf(v), I18n.t(String(HEAD[axis][0 if v > 0.0 else 1]))])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	return rows.slice(0, 2).map(func(r: Array) -> String: return String(r[1]))


## Onde ele entraria: posição no elenco da categoria (presidente) ou na equipe (empresário), hoje e
## com o nível do teto.
static func fit(w: GameWorld, f: Fighter, top: float) -> String:
	var lv := f.level()
	if w.is_president():
		var others: Array = Promotions.roster(w, f.division).filter(func(x: Fighter) -> bool: return x != f)
		if others.is_empty():
			return I18n.t("A categoria ainda não tem elenco")
		var now := 1
		var then := 1
		for x: Fighter in others:
			if x.level() > lv:
				now += 1
			if float(x.level()) > top:
				then += 1
		var line := I18n.t("Hoje: %dº de %d no %s") % [now, others.size() + 1, Matchmaker.division_short(f.division)]
		if then < now:
			line += "  ·  " + (I18n.t("no teto, briga pelo cinturão") if then <= 2 else I18n.t("no teto, top %d") % then)
		return line
	var mine: Array = w.user_fighters().filter(func(x: Fighter) -> bool: return x != f)
	if mine.is_empty():
		return I18n.t("Seria o primeiro atleta da equipe")
	var pos := 1
	var peak := 1
	for x: Fighter in mine:
		if x.level() > lv:
			pos += 1
		if float(x.level()) > top:
			peak += 1
	var txt := I18n.t("Hoje seria o melhor da equipe") if pos == 1 else I18n.t("Hoje seria o %dº da equipe") % pos
	if peak < pos:
		txt += "  ·  " + (I18n.t("no teto, o melhor") if peak == 1 else I18n.t("no teto, o %dº") % peak)
	return txt


## Uma estreia de nível parecido no elenco (presidente, para quem está fora). null = nenhuma.
static func debut(w: GameWorld, f: Fighter) -> Fighter:
	if not w.is_president() or Promotions.on_roster(w, f):
		return null
	var best: Fighter = null
	var gap := 999
	for x: Fighter in Promotions.roster(w, f.division):
		var r := w.rank_of(x)
		if (r >= 0 and r <= 15) or x.bout_id >= 0 or not x.available():
			continue
		var d := absi(x.level() - f.level())
		if d < gap or (d == gap and best != null and x.id < best.id):
			gap = d
			best = x
	return best if gap <= 8 else null


## Tudo do relatório. {} quando a equipe não sabe nada do atleta.
static func build(w: GameWorld, f: Fighter) -> Dictionary:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return {}
	var k := float(est["known"])
	var rk := risks(w, f, k)
	var weight := 0.0
	for r: Array in rk:
		weight += float(r[1])
	var g := _grade(w, f, est, minf(weight, 8.0))
	var out := {
		"grade": g,
		"verdict": I18n.t(String(VERDICTS[g])),
		"known": k,
		"confidence": confidence(k),
		"fit": fit(w, f, float(est["mid"])),
		"plus": strengths(f),
		"minus": weaknesses(f) if k >= 0.35 else "",
		"head": head(f, k),
		"risks": rk.map(func(r: Array) -> String: return String(r[0])).slice(0, 3),
		"region": ScoutNetwork.region_name(ScoutNetwork.region_of(f)),
	}
	var d := debut(w, f)
	if d != null:
		out["debut"] = d.id
	return out
