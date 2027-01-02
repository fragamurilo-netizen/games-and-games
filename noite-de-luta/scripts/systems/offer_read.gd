class_name OfferRead
extends RefCounted
## O que cada proposta de luta põe em jogo, para comparar caminhos: a chance pelas apostas, onde
## o lutador fica no ranking se vencer e se perder, a bolsa e o tempo de camp.
## As propostas comuns chegam em lote (`set` na proposta, ver Matchmaker.user_offers): até três
## caminhos com adversários diferentes, cada um com o seu `path`:
## - "degrau": adversário mais forte; a vitória pesa no ranking, a derrota custa pouco;
## - "segura": vitória provável, mas o ranking anda pouco e a bolsa é menor;
## - "grande": a luta que o público mais quer ver; paga mais, às vezes com pouco camp.
## Aceitar uma recusa as outras (Matchmaker.accept_offer tira as propostas do lutador).

const PATHS := {
	"degrau": ["Degrau acima", "Adversário mais forte: a vitória pesa no ranking."],
	"segura": ["Luta segura", "Vitória provável, mas o ranking anda pouco."],
	"grande": ["Luta grande", "A luta que o público mais quer ver: paga mais."],
}
const ORDER := ["degrau", "segura", "grande"]
## Multiplicador da bolsa de cada caminho (a luta grande ainda leva o hype, em `_make`).
const PURSE_K := {"degrau": 1.15, "segura": 0.9, "grande": 1.0}
## Chance mínima para o degrau acima (abaixo disso ninguém oferece), a que ele procura e a de uma
## luta segura. Com `tools/offer_paths_probe.gd`, a chance prevista bate com a vencida por caminho.
const STEP_MIN := 0.22
const STEP_AIM := 0.36
const SAFE_MIN := 0.5


static func path_name(path: String) -> String:
	return String((PATHS.get(path, ["Proposta", ""]) as Array)[0])


static func path_help(path: String) -> String:
	return String((PATHS.get(path, ["", ""]) as Array)[1])


static func path_color(path: String) -> Color:
	match path:
		"degrau":
			return UIColors.ORANGE
		"segura":
			return UIColors.GREEN
		"grande":
			return UIColors.GOLD
	return UIColors.ACCENT


## As outras propostas do mesmo lote que ainda estão na mesa (a própria inclusa), na ordem dos
## caminhos.
static func siblings(w: GameWorld, o: Dictionary) -> Array:
	var sid := int(o.get("set", -1))
	if sid < 0:
		return [o]
	var out := w.offers.filter(func(x: Dictionary) -> bool: return int(x.get("set", -1)) == sid)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ORDER.find(String(a.get("path", ""))) < ORDER.find(String(b.get("path", ""))))
	return out


static func set_of(o: Dictionary) -> int:
	return int(o.get("set", -1))


static func of_set(w: GameWorld, sid: int) -> Array:
	return siblings(w, {"set": sid})


## Chance de vencer pelo que as apostas enxergam (Combate.odds).
static func chance(f: Fighter, opp: Fighter, w: GameWorld = null) -> float:
	return Combate.odds(f, opp, w)


## Lugar previsto no ranking depois da luta: 0 = campeão, -1 = fora do ranking (amador). 3.31: a
## mesma regra do painel (Rankings.shifted), com a vitória por decisão.
static func rank_after(w: GameWorld, f: Fighter, opp: Fighter, win: bool, title: bool = false) -> int:
	if f == null or opp == null or not f.is_pro():
		return -1
	var champ := int(w.champions.get(f.division, -1))
	if title and win:
		return 0
	if champ == f.id and not title:
		return 0
	var lst: Array = w.rankings.get(f.division, [])
	var winner := f.id if win else opp.id
	var loser := opp.id if win else f.id
	var out := Rankings.shifted(w, lst, champ, winner, loser, false, false, title, f.division)
	var i := out.find(f.id)
	return i + 1 if i >= 0 else lst.size() + 1


## "sobe para 6º", "fica em 6º", "cai para 14º", "fica com o cinturão".
static func move_text(w: GameWorld, f: Fighter, now: int, after: int) -> String:
	if after < 0:
		return "conta para a estreia no ranking"
	if after == 0:
		return "mantém o cinturão" if now == 0 else "fica com o cinturão"
	if now == 0:
		return "perde o cinturão, vai para %s" % Fmt.ordinal(after)
	if now < 0:
		return "entra no ranking em %s" % Fmt.ordinal(after)
	if after == now:
		return "fica em %s" % Fmt.ordinal(after)
	if after < now:
		return "sobe para %s" % Fmt.ordinal(after)
	return "cai para %s" % Fmt.ordinal(after)


## O que a proposta põe em jogo: {chance, win_rank, loss_rank, now, camp, show, win}.
static func read(w: GameWorld, o: Dictionary) -> Dictionary:
	var f := w.fighter(int(o["fighter"]))
	var opp := w.fighter(int(o["opp"]))
	if f == null or opp == null:
		return {}
	var title := bool(o.get("title", false))
	return {"chance": chance(f, opp, w), "now": w.rank_of(f),
		"win_rank": rank_after(w, f, opp, true, title), "loss_rank": rank_after(w, f, opp, false, title),
		"camp": clampi(int(o["week"]) - w.week, 0, Camp.WEEKS), "show": float(o["show"]), "win": float(o["win"])}


## Curta e verificável: usa nível de aposta, contrato e data deste convite.
static func selection_reason(w: GameWorld, o: Dictionary) -> String:
	var why := Matchmaker.offer_reason(w, o)
	if why != "":
		return why
	var f := w.fighter(int(o.fighter))
	var opponent := w.fighter(int(o.opp))
	var night := w.event(int(o.event))
	var plan := String(o.get("path", ""))
	var r := w.rank_of(opponent)
	var standing := "Campeão da categoria" if r == 0 else ("Adversário nº %d no ranking" % r if r > 0 else "Adversário fora do ranking")
	var lead := "%s até a data" % Fmt.plural(night.week-w.week,"semana","semanas")
	if bool(o.get("title", false)) or bool(o.get("interim", false)):
		return "%s · %s · disputa de %s no card." % [standing, lead, "cinturão interino" if bool(o.get("interim", false)) else "cinturão"]
	if bool(o.get("substituto", false)):
		return I18n.t("%s · substituto em cima da hora, %s. Sem camp inteiro: fôlego, defesa e leitura chegam abaixo.") % [standing, lead]
	if bool(o.get("dwcs", false)):
		return "Convite do Contender Series · %s. Uma luta não garante contrato." % lead
	if String(o.get("belt", "")) != "":
		return "%s · %s · cinturão do circuito em jogo." % [standing, lead]
	match plan:
		"degrau":
			return "%s · %s. Desafio mais difícil nas projeções, com tempo de camp." % [standing, lead]
		"segura":
			return "%s · %s. Melhor chance prevista deste lote, sem garantia de vitória." % [standing, lead]
		"grande":
			var draw := roundi(float(Hype.pair(w, f, opponent, false, false, night.nation).value))
			return "%s · %s. A escolha valoriza o apelo; hype atual %d/100." % [standing, lead, draw]
	return "%s · %s. Esta noite tem vaga para o confronto." % [standing, lead]

## Linhas para comparar: [[rótulo, valor, cor]].
static func rows(w: GameWorld, o: Dictionary) -> Array:
	var r := read(w, o)
	if r.is_empty():
		return []
	var f := w.fighter(int(o["fighter"]))
	var p := float(r["chance"])
	var out: Array = []
	out.append(["Chance pelas apostas", Fmt.percent(p), UIColors.GREEN if p >= 0.55 else (UIColors.ORANGE if p >= 0.4 else UIColors.RED)])
	var now := int(r["now"])
	if f.is_pro():
		out.append(["Se vencer", move_text(w, f, now, int(r["win_rank"])), UIColors.GREEN])
		out.append(["Se perder", move_text(w, f, now, int(r["loss_rank"])), UIColors.RED if int(r["loss_rank"]) > now + 2 or now == 0 else UIColors.TEXT])
	out.append(["Bolsa", "%s + %s pela vitória" % [Fmt.money(float(r["show"])), Fmt.money(float(r["win"]))], UIColors.TEXT])
	var camp := int(r["camp"])
	out.append(["Tempo de camp", "%s de %d" % [Fmt.plural(camp, "semana", "semanas"), Camp.WEEKS], UIColors.ORANGE if camp <= 3 else UIColors.TEXT])
	var plan := CareerPlan.offer_text(w, f, o, r)
	if plan != "":
		out.append(["Plano de carreira", plan, UIColors.GREEN])
	return out
