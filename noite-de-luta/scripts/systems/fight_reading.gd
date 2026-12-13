class_name FightReading
extends RefCounted
## "Por que ganhou ou perdeu": duas ou três frases que ligam o plano de luta ao que aconteceu
## ("Levar ao chão funcionou: 4 de 6 quedas", "O ritmo alto esvaziou o tanque no 3º round").
## Lê só o que o motor já contou (plano final, números da luta, fôlego no fim); não gasta sorteio.
## Fica no resultado da luta (`Bout.result["why"]`, só nas lutas da equipe do jogador) como
## [texto em português, tom] com tom 1 (bom para o lutador do jogador), -1 (ruim) ou 0.

const MAX_LINES := 3


## As frases do ponto de vista do lado `side` (0 = canto A, 1 = canto B).
static func explain(e: FightEngine, side: int) -> Array:
	if e == null or side < 0 or side > 1 or e.s.size() < 2:
		return []
	var me := side
	var op := 1 - side
	var plan: Dictionary = e.plans[me] if me < e.plans.size() else {}
	var ta: Dictionary = e.s[me]["total"]
	var tb: Dictionary = e.s[op]["total"]
	var res: Dictionary = e.result
	var winner := int(res.get("winner", -1))
	var won := winner == me
	var lost := winner == op
	var method := String(res.get("method", ""))
	var ko := method in ["KO", "TKO"]
	var out: Array = []
	var counters := int(ta.get("counters", 0))
	var suffered := int(tb.get("counters", 0))
	if counters >= 5 and counters >= suffered + 3:
		out.append(_line(I18n.t("Acertou %d contragolpes, contra %d do rival.") % [counters, suffered], 1, 6.5))
	elif suffered >= 5 and suffered >= counters + 3:
		out.append(_line(I18n.t("O adversário respondeu com %d contragolpes certos.") % suffered, -1, 6.5))
	var linked := int(ta.get("linked", 0))
	if linked >= 2 and linked * 2 >= int(ta.td):
		out.append(_line(I18n.t("Encadear os ataques rendeu %d das %d quedas.") % [linked, ta.td], 1, 7.0))
	if int(ta.get("sub_lock", 0)) >= 2 and method != "FIN":
		out.append(_line(I18n.t("Encaixou %d finalizações, mas o adversário escapou de todas.") % ta.sub_lock, 0, 5.8))
	var pushing := float(ta.get("pressure", 0.0))
	var escapes := int(tb.get("escapes", 0))
	if pushing >= 50.0 and escapes >= 2 and int(ta.get("sig_land", 0)) < int(tb.get("sig_land", 0)):
		out.append(_line(I18n.t("Mesmo com %s de pressão, o rival saiu pelo lado %d vezes e acertou mais golpes.") % [Fmt.elapsed(pushing), escapes], -1, 7.0))
	elif int(ta.get("escapes", 0)) >= 2 and int(ta.get("sig_land", 0)) > int(tb.get("sig_land", 0)):
		out.append(_line(I18n.t("As %d saídas laterais deram espaço para recuperar o centro e pontuar.") % int(ta.escapes), 1, 6.0))
	var jogo := int(plan.get("jogo", 1))
	var ritmo := int(plan.get("ritmo", 1))
	var alvo := int(plan.get("alvo", 0))
	var postura := int(plan.get("postura", 1))
	var td := int(ta["td"])
	var td_att := int(ta["td_att"])
	var their_td := int(tb["td"])
	var their_td_att := int(tb["td_att"])
	var land := int(ta["sig_land"])
	var their_land := int(tb["sig_land"])
	# Jogo: a queda que o plano pediu (ou evitou).
	if jogo == 2 and td_att >= 2:
		if td * 2 >= td_att:
			out.append(_line("Levar ao chão funcionou: %d de %d quedas." % [td, td_att], 1, 6.0 + td))
		else:
			out.append(_line("A queda não entrou: %d de %d tentativas." % [td, td_att], -1, 5.0 + td_att - td))
	elif jogo == 0:
		if their_td >= 2:
			out.append(_line("Ficar em pé não deu certo: levou %d quedas." % their_td, -1, 6.0 + their_td))
		elif their_td_att >= 3:
			out.append(_line("A defesa de queda segurou a luta em pé: só %d de %d quedas entraram." % [their_td, their_td_att], 1, 5.0))
	# Ritmo: o tanque no fim.
	var gas := float(e.s[me]["st"])
	var their_gas := float(e.s[op]["st"])
	if ritmo == 2 and gas < 0.35 and e.round_no >= 2:
		out.append(_line("O ritmo alto esvaziou o tanque no %dº round." % e.round_no, -1, 7.0))
	elif ritmo == 2 and gas > their_gas + 0.2 and e.round_no >= 2:
		out.append(_line("O ritmo alto pesou: no fim só um lado tinha fôlego.", 1, 5.0))
	elif ritmo == 0 and lost and method == "DEC" and land < their_land * 0.8:
		out.append(_line("Ritmo baixo demais: os juízes viram mais golpes do outro lado.", -1, 6.0))
	# Alvo.
	if alvo == 1 and won and ko:
		out.append(_line("Mirar a cabeça deu certo: nocaute no %dº round." % int(res.get("round", e.round_no)), 1, 8.0))
	elif alvo == 2 and int(ta["body"]) >= 12:
		out.append(_line("O trabalho no corpo rendeu: %d golpes no corpo." % int(ta["body"]), 1, 4.0 + int(ta["body"]) / 6.0))
	elif alvo == 3 and int(ta["legs"]) >= 10:
		out.append(_line("Os chutes na perna pesaram: %d na perna." % int(ta["legs"]), 1, 4.0 + int(ta["legs"]) / 6.0))
	# Postura.
	var downs := int(tb["kd"])
	if postura == 2 and lost and downs >= 1:
		out.append(_line("A pressão abriu a guarda: foi ao chão uma vez." if downs == 1 else "A pressão abriu a guarda: foi ao chão %d vezes." % downs, -1, 7.0 + downs))
	elif postura == 0 and lost and land < their_land * 0.75:
		out.append(_line("Cautela demais: %d golpes contra %d." % [land, their_land], -1, 6.0))
	# Trocação, chão e quedas sofridas (sem ligação direta com o plano).
	var diff := land - their_land
	if diff >= 10:
		out.append(_line("Venceu a trocação: %d a %d golpes significativos." % [land, their_land], 1, 3.0 + diff / 10.0))
	elif diff <= -10:
		out.append(_line("Perdeu a trocação: %d a %d golpes significativos." % [land, their_land], -1, 3.0 - diff / 10.0))
	var ctrl := float(ta["ctrl"])
	var their_ctrl := float(tb["ctrl"])
	if ctrl >= 150.0 and ctrl > their_ctrl * 2.0:
		out.append(_line("Controlou %d minutos no chão." % int(round(ctrl / 60.0)), 1, 4.0 + ctrl / 120.0))
	elif their_ctrl >= 150.0 and their_ctrl > ctrl * 2.0:
		out.append(_line("Passou %d minutos sob controle no chão." % int(round(their_ctrl / 60.0)), -1, 4.0 + their_ctrl / 120.0))
	if downs >= 2 and not (postura == 2 and lost):
		out.append(_line("Foi ao chão %d vezes." % downs, -1, 5.0 + downs))
	if int(ta["kd"]) >= 2:
		out.append(_line("Derrubou %d vezes." % int(ta["kd"]), 1, 5.0 + int(ta["kd"])))
	# Leitura do adversário (FightTells): a tendência que o plano explorou, e a nossa que o outro
	# córner explorou.
	for id: String in (e.tells[op] as Array):
		if FightTells.answered(id, plan):
			out.append(_line("%s: o plano explorou isso." % FightTells.name_of(id), 1, 6.5))
			break
	var their_plan: Dictionary = e.plans[op] if op < e.plans.size() else {}
	for id: String in (e.tells[me] as Array):
		if FightTells.answered(id, their_plan):
			out.append(_line("%s: o outro córner explorou isso." % FightTells.name_of(id), -1, 6.0))
			break
	# O que explica o resultado vem primeiro: no triunfo, o que deu certo; na derrota, o que faltou.
	var want := 1 if won else (-1 if lost else 0)
	for it: Dictionary in out:
		if want != 0 and int(it["tone"]) == want:
			it["score"] = float(it["score"]) + 2.0
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var lines: Array = []
	for it: Dictionary in out.slice(0, MAX_LINES):
		lines.append([String(it["text"]), int(it["tone"])])
	return lines


## Título do cartão para quem tem lutador na luta.
static func title(b: Bout, fid: int) -> String:
	var wid := int(b.result.get("winner_id", -1))
	if wid < 0:
		return "Como foi a luta"
	return "Por que ganhou" if wid == fid else "Por que perdeu"


## As frases guardadas do lado do lutador `fid` (o resultado guarda as do lutador do jogador).
static func lines_of(b: Bout) -> Array:
	var v: Variant = b.result.get("why", [])
	return v if v is Array else []


static func _line(text: String, tone: int, score: float) -> Dictionary:
	return {"text": text, "tone": tone, "score": score}
