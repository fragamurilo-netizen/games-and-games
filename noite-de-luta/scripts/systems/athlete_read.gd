class_name AthleteRead
extends RefCounted
## Pontos fortes e pontos fracos de qualquer atleta (4.22): da equipe, rival, de outra liga,
## aposentado ou lenda. Antes só existiam no relatório do olheiro, para quem podia ser contratado.
##
## Cada item é uma frase curta ("Cai fácil") com a prova embaixo ("Defende 48% das quedas"). A leitura
## passa por nove áreas (`AREAS`) e muda com o contexto:
## - a categoria: o atributo é comparado com quem luta no mesmo lugar; quem é de elite, com o top 15;
## - o momento: fase, idade, tempo parado, nocaute recente, lesão, balança, categoria nova;
## - as lutas: em que round decide, o que acontece com os juízes, contra que tipo de rival sofre;
## - o adversário (`versus`): o que ajuda e o que atrapalha contra uma pessoa.
## Se o cartel desmente o atributo, o item não entra. Só lê: não sorteia nem grava.

const Stats := preload("res://scripts/systems/fighter_stats.gd")
const SHOW := 4
const MIN_SHOW := 2
const AREAS := [["pe", "Em pé"], ["agarrada", "Agarrado"], ["chao", "Chão"], ["corpo", "Físico"], ["ritmo", "Durante a luta"],
	["rival", "Contra quem"], ["cabeca", "Cabeça"], ["momento", "Momento"], ["carreira", "Carreira"]]
const AREA_OF := {"maos": "pe", "chutes": "pe", "potencia": "pe", "movimentacao": "pe", "defesa": "pe", "velocidade": "pe",
	"clinch": "agarrada", "queda": "agarrada", "def_queda": "agarrada", "por_cima": "chao", "por_baixo": "chao", "finalizacao": "chao",
	"def_finalizacao": "chao", "forca": "corpo", "cardio": "corpo", "queixo": "corpo", "coracao": "cabeca", "qi": "cabeca"}
## [forte, fraco] de cada atributo, sem gênero, porque vale para homem e mulher.
const TEXTS := {
	"maos": ["Mãos afiadas", "Boxe limitado"],
	"chutes": ["Chutes perigosos", "Usa pouco os chutes"],
	"potencia": ["Mão pesada", "Falta poder de nocaute"],
	"clinch": ["Força no clinch", "Perde no clinch"],
	"movimentacao": ["Boa movimentação", "Pouca movimentação"],
	"defesa": ["Difícil de acertar", "Guarda aberta"],
	"queda": ["Derruba bem", "Não derruba"],
	"def_queda": ["Difícil de derrubar", "Cai fácil"],
	"por_cima": ["Jogo pesado por cima", "Controla pouco no chão"],
	"por_baixo": ["Guarda perigosa", "Fica por baixo sem saída"],
	"finalizacao": ["Finaliza bem", "Pouco perigo de finalização"],
	"def_finalizacao": ["Escapa das finalizações", "Exposição à finalização"],
	"forca": ["Força física", "Perde na força"],
	"velocidade": ["Golpes rápidos", "Falta velocidade"],
	"cardio": ["Fôlego de sobra", "Fôlego em dúvida"],
	"queixo": ["Queixo duro", "Queixo frágil"],
	"coracao": ["Não se entrega", "Cede sob pressão"],
	"qi": ["Lê bem a luta", "Decide mal durante a luta"],
}
const TRAITS := {
	"disciplinado": ["Disciplina no camp", ""],
	"guerreiro": ["Cresce na trocação aberta", ""],
	"frio": ["Frieza em noite grande", ""],
	"estrategista": ["Segue o plano até o fim", ""],
	"matador": ["Vai para o nocaute", ""],
	"obcecado": ["Vive na academia", ""],
	"lider": ["Puxa o treino da equipe", ""],
	"leal": ["Veste a camisa da equipe", ""],
	"humilde": ["Aceita conselho", ""],
	"showman": ["Levanta a torcida", ""],
	"falastrao": ["Vende bem a luta", ""],
	"preguicoso": ["", "Treina menos do que devia"],
	"nervoso": ["", "Sente a noite grande"],
	"encrenqueiro": ["", "Cria confusão fora da luta"],
	"mercenario": ["", "Pensa primeiro na bolsa"],
	"festeiro": ["", "A noite atrapalha o treino"],
	"cauteloso": ["", "Arrisca pouco"],
}
## Sobre gente de verdade o jogo não inventa defeito de caráter: destes só fala em atleta fictício.
const NOT_REAL := ["nervoso", "preguicoso", "encrenqueiro", "mercenario", "festeiro"]
const STYLE := {"trocacao": "quem luta em pé", "agarrada": "quem agarra", "completa": "quem faz de tudo"}
## Encaixe contra um adversário: [ataque, defesa do outro, a favor, contra].
const MATCH := [
	["maos", "defesa", "Boxe para furar a guarda", "%s fura a guarda no boxe"],
	["chutes", "movimentacao", "Chutes para mandar na distância", "%s manda na distância com chutes"],
	["potencia", "queixo", "Mão para nocautear", "%s pode nocautear"],
	["velocidade", "velocidade", "Chega antes nos golpes", "%s chega antes nos golpes"],
	["clinch", "clinch", "Manda no clinch", "%s manda no clinch"],
	["queda", "def_queda", "Pode levar para o chão", "%s pode levar para o chão"],
	["por_cima", "por_baixo", "Domina se cair por cima", "%s domina se cair por cima"],
	["finalizacao", "def_finalizacao", "Pode finalizar", "%s pode finalizar"],
	["forca", "forca", "Mais força no corpo a corpo", "%s tem mais força"],
	["cardio", "cardio", "Cresce se a luta esticar", "%s cresce se a luta esticar"],
	["qi", "qi", "Lê melhor a luta", "%s lê melhor a luta"],
]

static var _bars := {}
static var _bars_key := ""


# --- Leitura -----------------------------------------------------------------------------

## Tudo o que se sabe: {"pros": [...], "cons": [...]}. Cada item é {key, area, text, note, weight}, do
## mais forte ao mais fraco, um por assunto.
static func full(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null:
		return {"pros": [], "cons": []}
	var pros: Array = []
	var cons: Array = []
	var bar := baseline(w, f)
	var real := RealWorld.is_real_fighter(f) or (RealWorld.is_real(w) and History.is_legend(w, f))
	var rates := _rates(f, real)
	var log: Dictionary = Trivia.career(w, f) if f.is_pro() else {"rows": [], "whole": false}
	_skills(f, bar, real, rates, pros, cons)
	_numbers(f, real, rates, pros, cons)
	_rhythm(f, bar, log, pros, cons)
	_against(w, f, log, pros, cons)
	_record(w, f, pros, cons)
	_body(f, bar, pros, cons)
	_moment(w, f, log, pros, cons)
	_temper(f, real, log, pros, cons)
	return {"pros": _tidy(pros), "cons": _tidy(cons)}


static func _add(list: Array, area: String, key: String, text: String, note: String, weight: float) -> void:
	list.append({"key": key, "area": area, "text": I18n.t(text), "note": note, "weight": weight})


static func _tidy(list: Array) -> Array:
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.weight) > float(b.weight) if not is_equal_approx(float(a.weight), float(b.weight)) else String(a.key) < String(b.key))
	var out: Array = []
	var seen := {}
	for it: Dictionary in list:
		# O "menos forte" só completa a lista de quem quase não tem ponto fraco.
		if seen.has(it.key) or (float(it.weight) < 1.0 and out.size() >= MIN_SHOW):
			continue
		seen[it.key] = true
		out.append(it)
	return out


## Os principais, alternando as áreas para não falar só de um lado do jogo.
static func top(list: Array, count := SHOW) -> Array:
	var out: Array = []
	var used := {}
	var left := list.duplicate()
	while not left.is_empty() and out.size() < count:
		var best := 0
		var most := -INF
		for i in left.size():
			var v := float(left[i].weight) - 1.6 * int(used.get(left[i].area, 0))
			if v > most + 0.0001:
				most = v
				best = i
		var pick: Dictionary = left.pop_at(best)
		used[pick.area] = int(used.get(pick.area, 0)) + 1
		out.append(pick)
	return out


## A leitura inteira por área: [{name, pros, cons}, ...], sem as áreas vazias.
static func by_area(read: Dictionary) -> Array:
	var out: Array = []
	for a: Array in AREAS:
		var mine := func(it: Dictionary) -> bool: return it.area == a[0]
		var pros: Array = (read.pros as Array).filter(mine)
		var cons: Array = (read.cons as Array).filter(mine)
		if not pros.is_empty() or not cons.is_empty():
			out.append({"name": I18n.t(a[1]), "pros": pros, "cons": cons})
	return out


## A régua: a média de cada atributo e do corpo entre os profissionais que lutam no mesmo lugar que
## ele (o elenco da liga principal ou o resto da categoria). Quem é de elite se mede com o top 15:
## contra o elenco inteiro um campeão não teria ponto fraco.
static func baseline(w: GameWorld, f: Fighter) -> Dictionary:
	var stamp := "%d:%d" % [w.get_instance_id(), w.week]
	if stamp != _bars_key:
		_bars.clear()
		_bars_key = stamp
	var inside := f.retired or Stats.in_league(w, f)
	var key := f.division + ("/liga" if inside else "/fora")
	if not _bars.has(key):
		_bars[key] = _mean(w.in_division(f.division).filter(func(o: Fighter) -> bool:
			return not o.retired and o.is_pro() and Stats.in_league(w, o) == inside))
	if inside:
		var peak := key + "/15"
		if not _bars.has(peak):
			_bars[peak] = _mean((w.rankings.get(f.division, []) as Array).slice(0, 15).map(func(id: int) -> Fighter: return w.fighter(id)).filter(func(o: Fighter) -> bool: return o != null))
			_bars[peak]["elite"] = true
			_bars[peak]["order"] = _bars[key].order
		if int(_bars[peak].n) >= 8 and f.level() >= float(_bars[peak].level) - 5.0:
			return _bars[peak]
	return _bars[key]


static func _mean(list: Array) -> Dictionary:
	var order := {}
	var level := 0.0
	var height := 0.0
	var reach := 0.0
	for k: String in Fighter.ATTRS:
		order[k] = []
	for o: Fighter in list:
		for k: String in Fighter.ATTRS:
			(order[k] as Array).append(o.a(k))
		level += o.level()
		height += o.height_cm
		reach += o.reach_cm
	var n := maxi(1, list.size())
	var out := {"n": list.size(), "level": level / n, "attrs": {}, "order": order, "height": height / n, "reach": reach / n, "elite": false}
	for k: String in Fighter.ATTRS:
		var sum := 0.0
		for v: float in order[k]:
			sum += v
		(order[k] as Array).sort()
		out.attrs[k] = sum / n if not list.is_empty() else 50.0
	return out


# --- Atributos ---------------------------------------------------------------------------

static func _skills(f: Fighter, bar: Dictionary, real: bool, rates: Dictionary, pros: Array, cons: Array) -> void:
	var own := 0.0
	for k: String in Fighter.ATTRS:
		own += f.a(k)
	own /= Fighter.ATTRS.size()
	var order: Array = []
	for k: String in Fighter.ATTRS:
		var against_all := f.a(k) - float(bar.attrs[k])
		var against_self := f.a(k) - own
		var score := against_all * 0.5 + against_self * 0.5
		if not (real and k in ["coracao", "queixo", "qi"]):
			order.append([against_self, k])
		if absf(against_all) < 1.5 or score * against_all <= 0.0:
			continue
		var good := score > 0.0
		var proof := _proof(f, rates, k, good, real)
		if proof[0]:
			_add(pros if good else cons, AREA_OF[k], k, TEXTS[k][0 if good else 1], String(proof[1]) if proof[1] != "" else _standing(f, bar, k, good), 2.0 + absf(score) * 0.3 + float(proof[2]))
	# Todo mundo tem um lado melhor e um pior, mesmo quando a régua não acusa nenhum dos dois.
	order.sort()
	for i in 3:
		var low := String(order[i][1])
		var high := String(order[order.size() - 1 - i][1])
		_add(cons, AREA_OF[low], low, I18n.t("Menos forte: %s") % _attr(low), "", 0.6 - i * 0.1)
		_add(pros, AREA_OF[high], high, I18n.t("Melhor arma: %s") % _attr(high), "", 0.6 - i * 0.1)


## Onde o atributo fica entre os da categoria, em palavras.
static func _standing(f: Fighter, bar: Dictionary, k: String, good: bool) -> String:
	var order: Array = bar.order[k]
	var n := order.size()
	if f.retired or n < 12:
		return ""
	var above := n - order.bsearch(f.a(k), false)
	var below := order.bsearch(f.a(k))
	if good:
		if above == 0:
			return I18n.t("Melhor da categoria" if n - below <= 1 else "Entre os melhores")
		if above <= 2:
			return I18n.t("%dº da categoria") % (above + 1)
		return I18n.t("Entre os melhores") if above * 7 <= n else I18n.t("Acima da média da categoria")
	if below * 7 <= n:
		return I18n.t("Entre os piores")
	return I18n.t("Abaixo da média do top 15") if bar.elite else I18n.t("Abaixo da média da categoria")


static func _attr(k: String) -> String:
	return I18n.t("QI de luta") if k == "qi" else String(Fighter.ATTR_NAMES[k]).to_lower()


## As médias que valem como prova. De um atleta real só entram as publicadas (a amostra do UFC): a
## estimativa das lutas sem súmula serve ao jogo, não para afirmar algo dele.
static func _rates(f: Fighter, real: bool) -> Dictionary:
	if not f.is_pro() or f.fights() < 3:
		return {}
	var d: Dictionary = UfcSample.of(f) if real else {}
	if real and (int(d.get("n", 0)) < 3 or float(d.get("s", 0.0)) < 900.0):
		return {}
	if not real or f.history.size() >= int(d.n):
		var r := Stats.values(f)
		r["tries"] = int(f.stats.get("ta", 0))
		return r
	var mins := float(d.s) / 60.0
	var units := mins / 15.0
	return {"slpm": float(d.sig) / mins, "acc": float(d.sig) / maxf(1.0, float(d.sig_att)), "sapm": float(d.opp_sig) / mins,
		"def": 1.0 - float(d.opp_sig) / maxf(1.0, float(d.opp_sig_att)), "td15": float(d.td) / units, "tries": int(d.td_att),
		"tdacc": float(d.td) / maxf(1.0, float(d.td_att)), "tddef": 1.0 - float(d.opp_td) / float(d.opp_td_att) if int(d.opp_td_att) >= 5 else -1.0,
		"sub15": float(d.sub) / units, "ctrl15": float(d.ctrl) / units, "kd": float(d.kd) / float(d.n), "kdt": float(d.opp_kd) / float(d.n)}


## O que o cartel e as médias dizem de um atributo: [vale, prova, peso da prova]. `vale` é falso
## quando desmentem.
static func _proof(f: Fighter, rates: Dictionary, k: String, good: bool, real: bool) -> Array:
	var rec := f.record
	var wins := int(rec.w)
	var ko := int(rec.get("ko_w", 0))
	var sub := int(rec.get("sub_w", 0))
	var ko_l := int(rec.get("ko_l", 0))
	var sub_l := int(rec.get("sub_l", 0))
	var n := f.fights()
	match k:
		"coracao":
			return [good or not real, "", 0.0]
		"potencia":
			var share := float(ko) / maxi(1, wins)
			if good:
				return [wins < 6 or share >= 0.2, _of_wins(ko, wins, "nocaute", "nocautes") if ko >= 2 and share >= 0.33 else "", share * 5.0 if ko >= 2 else 0.0]
			return [share < (0.34 if real else 0.45) or wins < 4, _of_wins(ko, wins, "nocaute", "nocautes") if wins >= 5 and share <= 0.25 else "", 1.0]
		"finalizacao":
			var tapped := float(sub) / maxi(1, wins)
			if good:
				return [wins < 8 or tapped >= 0.12, _of_wins(sub, wins, "finalização", "finalizações") if sub >= 2 and tapped >= 0.33 else "", tapped * 5.0 if sub >= 2 else 0.0]
			return [tapped < 0.33 or wins < 4, _of_wins(sub, wins, "finalização", "finalizações") if wins >= 5 and tapped <= 0.17 else "", 0.5]
		"queixo":
			if good:
				return [ko_l * 6 <= n or ko_l < 2, I18n.t("Nunca foi nocauteada" if f.is_female() else "Nunca foi nocauteado") if ko_l == 0 and n >= 8 else "", 1.5 if ko_l == 0 and n >= 12 else 0.0]
			return [ko_l * 10 >= n or n < 10, Fmt.plural(ko_l, "derrota por nocaute", "derrotas por nocaute") if ko_l >= 1 else "", minf(ko_l, 5) * 0.8]
		"def_finalizacao":
			if good:
				return [sub_l * 6 <= n or sub_l < 2, I18n.t("Nunca foi finalizada" if f.is_female() else "Nunca foi finalizado") if sub_l == 0 and n >= 8 else "", 1.0 if sub_l == 0 and n >= 12 else 0.0]
			return [sub_l * 10 >= n or n < 10, Fmt.plural(sub_l, "derrota por finalização", "derrotas por finalização") if sub_l >= 1 else "", minf(sub_l, 5) * 0.8]
	if rates.is_empty():
		# Atleta real sem números publicados: só vale o que combina com a escola dele.
		if real and not good:
			return [false, "", 0.0]
		if real:
			var schools := [Styles.family(f.base), Styles.family(f.base2) if f.base2 != "" else ""]
			if k in ["queda", "por_cima", "def_queda"] and "agarrada" not in schools and "completa" not in schools:
				return [false, "", 0.0]
			if k in ["maos", "chutes"] and "trocacao" not in schools and "completa" not in schools:
				return [false, "", 0.0]
			if (k in ["queda", "por_cima"] and "agarrada" in schools) or (k in ["maos", "chutes"] and "trocacao" in schools):
				return [true, "", 2.0]
		return [true, "", 0.0]
	match k:
		"def_queda":
			var td := float(rates.tddef)
			if td < 0.0:
				return [true, "", 0.0]
			if good:
				return [td >= 0.5, I18n.t("Defende %s das quedas") % Fmt.percent(td) if td >= 0.7 else "", 2.0 if td >= 0.7 else 0.0]
			return [td <= 0.8, I18n.t("Defende só %s das quedas") % Fmt.percent(td) if td <= 0.58 else "", 2.0 if td <= 0.58 else 0.0]
		"queda":
			var rate := float(rates.td15)
			if good:
				return [rate >= 0.8, I18n.t("%s quedas a cada 15 min") % Fmt.dec(rate, 1) if rate >= 1.8 else "", minf(rate, 5.0) * 0.8 if rate >= 1.8 else 0.0]
			return [rate <= 1.8, "", 1.0 if rate <= 0.3 else 0.0]
		"maos":
			var hit := float(rates.slpm)
			return [hit >= 2.6, "", 1.5 if hit >= 4.6 else 0.0] if good else [hit <= 5.0, "", 0.0]
		"defesa":
			var evade := float(rates["def"])
			var taken := float(rates.sapm)
			if good:
				return [evade >= 0.52 and taken <= 4.5, I18n.t("Evita %s dos golpes") % Fmt.percent(evade) if evade >= 0.58 else "", 1.5 if evade >= 0.58 else 0.0]
			return [evade <= 0.6, I18n.t("Leva %s golpes por minuto") % Fmt.dec(taken, 1) if taken >= 4.4 else "", 1.5 if taken >= 4.4 else 0.0]
	return [true, "", 0.0]


static func _of_wins(n: int, wins: int, one: String, many: String) -> String:
	if n == 0:
		return I18n.t("Nenhum %s em %d vitórias" if one == "nocaute" else "Nenhuma %s em %d vitórias") % [one, wins]
	return I18n.t("%s em %d vitórias") % [Fmt.plural(n, one, many), wins]


# --- Números -----------------------------------------------------------------------------

static func _numbers(f: Fighter, real: bool, rates: Dictionary, pros: Array, cons: Array) -> void:
	if rates.is_empty():
		return
	var acc := float(rates.acc)
	if acc >= 0.52:
		_add(pros, "pe", "precisao", "Golpe preciso", I18n.t("Acerta %s dos golpes") % Fmt.percent(acc), 2.6 + (acc - 0.52) * 20.0)
	elif acc <= 0.4:
		_add(cons, "pe", "precisao", "Erra muitos golpes", I18n.t("Acerta só %s") % Fmt.percent(acc), 2.6 + (0.4 - acc) * 20.0)
	var pace := float(rates.slpm)
	if pace >= 5.2:
		_add(pros, "pe", "volume", "Volume alto em pé", I18n.t("%s golpes por minuto") % Fmt.dec(pace, 1), 2.6 + (pace - 5.2) * 0.8)
	elif pace <= 2.5:
		_add(cons, "pe", "volume", "Solta poucos golpes", I18n.t("%s por minuto") % Fmt.dec(pace, 1), 2.6 + (2.5 - pace) * 0.8)
	if float(rates.kd) >= 0.45:
		_add(pros, "pe", "knockdown", "Derruba com os golpes", I18n.t("%s knockdowns por luta") % Fmt.dec(float(rates.kd), 1), 2.4 + float(rates.kd))
	if float(rates.kdt) >= 0.4:
		_add(cons, "corpo", "abalo", "Costuma sentir os golpes", I18n.t("%s knockdowns sofridos por luta") % Fmt.dec(float(rates.kdt), 1), 2.6 + float(rates.kdt))
	if int(rates.tries) >= 10:
		if float(rates.tdacc) >= 0.5:
			_add(pros, "agarrada", "mira_queda", "Acerta as quedas que tenta", Fmt.percent(float(rates.tdacc)), 2.4 + (float(rates.tdacc) - 0.5) * 8.0)
		elif float(rates.tdacc) <= 0.26:
			_add(cons, "agarrada", "mira_queda", "Erra as quedas que tenta", I18n.t("Completa só %s") % Fmt.percent(float(rates.tdacc)), 2.4 + (0.26 - float(rates.tdacc)) * 8.0)
	if float(rates.ctrl15) >= 270.0:
		_add(pros, "agarrada", "controle", "Segura o adversário", I18n.t("%s de controle a cada 15 min") % Fmt.elapsed(float(rates.ctrl15)), 2.6 + (float(rates.ctrl15) - 270.0) * 0.008)
	if float(rates.sub15) >= 1.0:
		_add(pros, "chao", "caca", "Procura a finalização", I18n.t("%s tentativas a cada 15 min") % Fmt.dec(float(rates.sub15), 1), 2.4 + float(rates.sub15) * 0.4)
	# Onde ele bate. Do atleta real, a contagem publicada; do fictício, a da carreira.
	var sheet: Dictionary = Trivia.sheet(f) if real else {}
	var zones: Array = sheet.get("alvo", []) if real else CareerStats.targets(f)
	var total := 0.0
	for v: Variant in zones:
		total += float(v)
	if zones.size() == 3 and total >= 150.0:
		if float(zones[2]) / total >= 0.21:
			_add(pros, "pe", "pernas", "Castiga as pernas", I18n.t("%s dos golpes vão nelas") % Fmt.percent(float(zones[2]) / total), 2.6)
		if float(zones[1]) / total >= 0.23:
			_add(pros, "pe", "tronco", "Trabalha o corpo", I18n.t("%s dos golpes vão nele") % Fmt.percent(float(zones[1]) / total), 2.5)
		if float(zones[0]) / total >= 0.8:
			_add(cons, "pe", "alvo", "Só procura a cabeça", I18n.t("%s dos golpes") % Fmt.percent(float(zones[0]) / total), 2.4)
	var places: Array = sheet.get("posicao", [])
	if places.size() == 3 and total >= 150.0:
		if float(places[1]) / total >= 0.2:
			_add(pros, "agarrada", "sujo", "Bate bem no clinch", I18n.t("%s dos golpes saem dali") % Fmt.percent(float(places[1]) / total), 2.5)
		if float(places[2]) / total >= 0.28:
			_add(pros, "chao", "socos_chao", "Castiga no chão", I18n.t("%s dos golpes saem dali") % Fmt.percent(float(places[2]) / total), 2.7)


# --- Durante a luta ----------------------------------------------------------------------

static func _rhythm(f: Fighter, bar: Dictionary, log: Dictionary, pros: Array, cons: Array) -> void:
	var rec := f.record
	var wins := int(rec.w)
	var losses := int(rec.l)
	var judged := int(rec.get("dec_w", 0)) + int(rec.get("dec_l", 0))
	if judged >= 5:
		var kept := int(rec.dec_w)
		if kept * 4 >= judged * 3:
			_add(pros, "ritmo", "juizes", "Convence os juízes", I18n.t("Ganhou %d de %d decisões") % [kept, judged], 2.6 + float(kept) / judged)
		elif kept * 5 <= judged * 2:
			_add(cons, "ritmo", "juizes", "Perde nas decisões", I18n.t("Ganhou só %d de %d") % [kept, judged], 3.4)
	var stops := int(rec.get("ko_w", 0)) + int(rec.get("sub_w", 0))
	if wins >= 6 and stops * 4 >= wins * 3:
		_add(pros, "ritmo", "encerra", "Encerra antes do fim", I18n.t("%d de %d vitórias") % [stops, wins], 3.4 + float(stops) / wins)
	elif wins >= 7 and stops * 10 <= wins * 3:
		_add(cons, "ritmo", "encerra", "Depende dos juízes", I18n.t("%d de %d vitórias por decisão") % [wins - stops, wins], 3.2)
	if not log.whole:
		return
	var early_w := 0
	var early_l := 0
	var late_w := 0
	var late_l := 0
	var deep := 0
	for h: Dictionary in log.rows:
		var ended: bool = String(h.method) in ["KO", "TKO", "FIN"]
		deep += int(int(h.round) >= 4)
		if h.res == "V" and ended:
			early_w += int(int(h.round) == 1)
			late_w += int(int(h.round) >= 3)
		elif h.res == "D" and ended:
			early_l += int(int(h.round) == 1)
			late_l += int(int(h.round) >= 3)
	if early_w >= 4 and early_w * 20 >= wins * 9:
		_add(pros, "ritmo", "cedo", "Perigo no primeiro round", I18n.t("%d de %d vitórias saíram nele") % [early_w, wins], 3.2 + float(early_w) / wins)
	if late_w >= 3:
		_add(pros, "ritmo", "tarde", "Decide no fim", I18n.t("%d vitórias do 3º round em diante") % late_w, 2.8 + late_w * 0.2)
	if early_l >= 2 and early_l * 2 >= losses:
		_add(cons, "ritmo", "cedo_mal", "Cai cedo quando perde", I18n.t("%d de %d derrotas no 1º round") % [early_l, losses], 3.0 + early_l * 0.25)
	if late_l >= 2 and late_l * 5 >= losses * 2:
		_add(cons, "ritmo", "tarde_mal", "Perde força no fim", I18n.t("%d derrotas do 3º round em diante") % late_l, 3.0 + late_l * 0.3)
	if deep >= 3:
		_add(pros, "ritmo", "cinco", "Acostumado a cinco rounds" if not f.is_female() else "Acostumada a cinco rounds", I18n.t("Já passou do 3º round %d vezes") % deep, 2.6 + deep * 0.12)
	elif deep == 0 and bar.elite and f.fights() >= 8 and not f.retired:
		_add(cons, "ritmo", "cinco", "Sem prova em cinco rounds", I18n.t("Nunca passou do 3º round"), 2.8)


# --- Contra quem -------------------------------------------------------------------------

## O saldo contra cada tipo de rival, só com quem ainda está no mundo: [vitórias, derrotas].
static func _kinds(w: GameWorld, f: Fighter, rows: Array) -> Dictionary:
	var out := {"trocacao": [0, 0], "agarrada": [0, 0], "completa": [0, 0], "canhoto": [0, 0], "longo": [0, 0], "campeao": [0, 0]}
	for h: Dictionary in rows:
		if not h.res in ["V", "D"]:
			continue
		var o := w.fighter(int(h.get("opp", -1)))
		if o == null:
			continue
		var side := int(h.res == "D")
		out[_family(o)][side] += 1
		if o.southpaw:
			out.canhoto[side] += 1
		if o.reach_cm - f.reach_cm >= 5:
			out.longo[side] += 1
		if o.titles_won > 0:
			out.campeao[side] += 1
	return out


static func _family(o: Fighter) -> String:
	var fam := Styles.family(o.base)
	if fam == "completa" and o.base2 != "":
		fam = Styles.family(o.base2)
	return fam if STYLE.has(fam) else "completa"


static func _against(w: GameWorld, f: Fighter, log: Dictionary, pros: Array, cons: Array) -> void:
	var losses := int(f.record.l)
	var kinds := _kinds(w, f, log.rows)
	var groups := {"trocacao": "Bem contra quem luta em pé|Sofre contra quem luta em pé", "agarrada": "Bem contra quem agarra|Sofre contra quem agarra",
		"completa": "Bem contra quem faz de tudo|Sofre contra quem faz de tudo", "canhoto": "Bem contra canhotos|Sofre contra canhotos",
		"longo": "Bem contra braço mais comprido|Sofre contra braço mais comprido"}
	if f.is_female():
		groups["canhoto"] = "Bem contra canhotas|Sofre contra canhotas"
	var worst := ""
	for k: String in groups:
		var gap := int(kinds[k][1]) - int(kinds[k][0])
		if int(kinds[k][1]) >= 2 and gap > 0 and (worst == "" or gap > int(kinds[worst][1]) - int(kinds[worst][0])):
			worst = k
	for k: String in groups:
		var won := int(kinds[k][0])
		var lost := int(kinds[k][1])
		if won >= 3 and lost == 0 and losses >= 1:
			_add(pros, "rival", k, String(groups[k]).get_slice("|", 0), I18n.t("Pelo menos %s") % Fmt.plural(won, "vitória", "vitórias"), 2.4 + won * 0.15)
		elif k == worst:
			_add(cons, "rival", k, String(groups[k]).get_slice("|", 1), I18n.t("Pelo menos %s") % Fmt.plural(lost, "derrota", "derrotas"), 2.8 + (lost - won) * 0.3)
	if int(kinds.campeao[0]) >= 2:
		_add(pros, "rival", "campeao", "Ganha de quem já teve cinturão", I18n.t("Pelo menos %d vezes") % int(kinds.campeao[0]), 3.2 + int(kinds.campeao[0]) * 0.25)
	var belts := [0, 0]
	for h: Dictionary in log.rows:
		if (bool(h.get("title", false)) or bool(h.get("interim", false))) and h.res in ["V", "D"]:
			belts[int(h.res == "D")] += 1
	if belts[0] == 0 and belts[1] >= 2:
		_add(cons, "rival", "disputa", "Perde as disputas de cinturão", I18n.t("%d tentativas") % belts[1], 3.4)


# --- Cartel ------------------------------------------------------------------------------

static func _record(w: GameWorld, f: Fighter, pros: Array, cons: Array) -> void:
	if not f.is_pro():
		return
	var rec := f.record
	var wins := int(rec.w)
	var n := f.fights()
	if int(rec.l) == 0 and wins >= 4:
		_add(pros, "carreira", "fase", "Cartel invicto", Fmt.plural(wins, "vitória", "vitórias") if int(rec.d) == 0 else I18n.t("%d vitórias e %s") % [wins, Fmt.plural(int(rec.d), "empate", "empates")], 8.0)
	if n >= 28:
		_add(pros, "carreira", "rodagem", "Muita rodagem", I18n.t("%d lutas") % n, 2.6 + minf(n - 28, 20) * 0.05)
	elif n <= 7 and not f.retired:
		_add(cons, "carreira", "rodagem", "Pouca experiência", Fmt.plural(n, "luta profissional", "lutas profissionais"), 4.2 - n * 0.3)
	if f.titles_won > 0:
		_add(pros, "carreira", "cinturao", "Sabe ganhar cinturão", Fmt.plural(f.title_defenses, "defesa de cinturão", "defesas de cinturão") if f.title_defenses > 0 else "", 3.8 + minf(f.title_defenses, 8) * 0.25)
	if f.history.size() >= 4:
		var opp := ScoutReport._opposition(w, f)
		if opp >= 0.0 and f.level() - opp >= 8.0 and wins > int(rec.l):
			_add(cons, "carreira", "nivel", "Enfrentou gente mais fraca", "", 2.8)
		elif opp >= 0.0 and opp - f.level() >= 5.0:
			_add(pros, "carreira", "nivel", "Enfrenta gente mais forte", "", 2.6)


# --- Corpo -------------------------------------------------------------------------------

static func _body(f: Fighter, bar: Dictionary, pros: Array, cons: Array) -> void:
	if int(bar.n) < 8:
		return
	var reach := roundi(f.reach_cm - float(bar.reach))
	var height := roundi(f.height_cm - float(bar.height))
	if reach >= 6:
		_add(pros, "corpo", "alcance", "Braço comprido", I18n.t("%d cm acima da média da categoria") % reach, 2.2 + reach * 0.16)
	elif reach <= -6:
		_add(cons, "corpo", "alcance", "Braço curto", I18n.t("%d cm abaixo da média da categoria") % -reach, 2.2 - reach * 0.16)
	if height >= 6:
		_add(pros, "corpo", "altura", "Altura rara na categoria", I18n.t("%d cm acima da média") % height, 1.8 + height * 0.1)
	elif height <= -6:
		_add(cons, "corpo", "altura", "Altura abaixo da categoria", I18n.t("%d cm abaixo da média") % -height, 1.8 - height * 0.1)
	if f.southpaw:
		_add(pros, "corpo", "canhota", "Guarda canhota", I18n.t("Muda o ângulo dos golpes"), 1.9)
	if f.retired:
		return
	var limit := WeightPlan.limit_of(f.division)
	var cut := WeightPlan.cut(f, limit)
	if cut > 0.12:
		_add(cons, "corpo", "peso", "Corte de peso duro", I18n.t("Perde %s até a balança") % Fmt.kg(WeightPlan.walk_kg(f) - limit), 2.2 + (cut - 0.12) * 30.0)
	elif cut < 0.03 and f.division not in ["M120"]:
		_add(pros, "corpo", "peso", "Bate o peso sem sofrer", "", 1.8)


# --- Momento -----------------------------------------------------------------------------

static func _moment(w: GameWorld, f: Fighter, log: Dictionary, pros: Array, cons: Array) -> void:
	if f.retired:
		return
	var age := w.age_of(f)
	var old := 38 if f.division in ["M93", "M120"] else 36
	if age <= 23:
		_add(pros, "momento", "idade", "Tem tempo para crescer", I18n.t("%d anos") % age, 2.4 + (23 - age) * 0.5)
	elif age >= old:
		_add(cons, "momento", "idade", "A idade pesa", I18n.t("%d anos") % age, 3.2 + (age - old) * 0.5)
	if not f.is_pro():
		return
	var rows: Array = log.rows
	var lost := int(f.record.l) > 0
	# [é ponto forte, texto, prova, peso] pelos últimos resultados.
	var run: Array = []
	if f.streak >= 3 and lost:
		run = [true, "Vive grande fase", I18n.t("%d vitórias seguidas") % f.streak, 3.6 + minf(f.streak, 10) * 0.35]
	elif f.streak <= -2:
		run = [false, "Vive má fase", I18n.t("%d derrotas seguidas") % -f.streak, 4.0 + minf(-f.streak, 6) * 0.5]
	elif rows.size() >= 5:
		var good := rows.slice(-5).filter(func(h: Dictionary) -> bool: return h.res == "V").size()
		if good >= 4 and lost:
			run = [true, "Boa fase", I18n.t("%d vitórias nas últimas 5") % good, 3.0]
		elif good <= 1:
			run = [false, "Fase ruim", Fmt.plural(good, "vitória nas últimas 5", "vitórias nas últimas 5"), 3.6]
	# A fase da carreira (Fase) manda: a ficha não fala em boa fase ao lado do cartão que diz o contrário.
	var tone := Fase.tone(f)
	if tone != 0 and (run.is_empty() or bool(run[0]) != (tone > 0)):
		run = [tone > 0, Fase.label(f), I18n.t("Há %s") % Fmt.plural(maxi(1, Fase.months(w, f)), "mês", "meses"), 3.8]
	if not run.is_empty():
		_add(pros if run[0] else cons, "momento", "fase", String(run[1]), String(run[2]), float(run[3]))
	if f.fights() > 0 and f.last_fight_week > -900:
		var idle := w.week - f.last_fight_week
		if idle >= 52:
			_add(cons, "momento", "parado", "Muito tempo sem lutar", I18n.t("%d meses") % int(idle / 4.345), 3.2 + minf(idle - 52, 104) * 0.02)
		var last: Dictionary = rows.back() if not rows.is_empty() else {}
		if not last.is_empty() and last.res == "D" and String(last.method) in ["KO", "TKO"] and idle <= 30:
			_add(cons, "momento", "abalado", "Vem de nocaute", I18n.t("Há %s") % Fmt.plural(maxi(1, idle), "semana", "semanas") if idle < 9 else I18n.t("Há %d meses") % int(idle / 4.345), 3.6)
	var lately := rows.filter(func(h: Dictionary) -> bool: return w.week - int(h.get("week", -9999)) <= 52).size()
	if lately >= 3:
		_add(pros, "momento", "ativo", "Ritmo de luta em dia", I18n.t("%d lutas em um ano") % lately, 2.2 + lately * 0.2)
	# Subiu ou desceu de peso há pouco.
	var here := 0
	var there := 0
	for h: Dictionary in rows.slice(-6):
		if String(h.get("div", "")) != "":
			here += int(h.div == f.division)
			there += int(h.div != f.division)
	if there >= 2 and here <= 1:
		_add(cons, "momento", "casa_nova", "Categoria nova", I18n.t("Ainda não lutou nela") if here == 0 else I18n.t("Só uma luta nela"), 3.8)
	var missed := ScoutReport._missed_weight(w, f)
	if missed > 0:
		_add(cons, "momento", "balanca", "Problema com a balança", I18n.t("Errou o peso em %s") % Fmt.plural(missed, "luta recente", "lutas recentes"), 3.6 + missed)
	if not f.injury.is_empty():
		_add(cons, "momento", "lesao", "Está com lesão", "", 4.6)
	elif not f.sequelae.is_empty():
		_add(cons, "momento", "lesao", "Lesão deixou sequela", "", 4.4)
	elif f.inj_log.size() >= 3:
		_add(cons, "momento", "lesao", "Se machuca muito", I18n.t("%d lesões na carreira") % f.inj_log.size(), 3.0 + minf(f.inj_log.size() - 3, 5) * 0.3)
	if int(f.dope.get("cases", 0)) > 0:
		_add(cons, "momento", "doping", "Já caiu no antidoping", "", 4.0)
	if w.is_user_fighter(f):
		if f.morale >= 80.0:
			_add(pros, "momento", "moral", "Moral alta", "", 2.6)
		elif f.morale <= 35.0:
			_add(cons, "momento", "moral", "Moral baixa", "", 3.6)


# --- Cabeça ------------------------------------------------------------------------------

static func _temper(f: Fighter, real: bool, log: Dictionary, pros: Array, cons: Array) -> void:
	for i in f.traits.size():
		var pair: Array = TRAITS.get(f.traits[i], ["", ""])
		for side in 2:
			if pair[side] != "" and not (real and f.traits[i] in NOT_REAL):
				_add([pros, cons][side], "cabeca", String(f.traits[i]), pair[side], "", 2.5 - i * 0.3)
	if not log.whole:
		return
	var back := [0, 0]
	var rows: Array = log.rows
	for i in range(1, rows.size()):
		if rows[i - 1].res == "D":
			back[int(rows[i].res != "V")] += 1
	if back[0] >= 3 and back[1] * 4 <= back[0]:
		_add(pros, "cabeca", "reacao", "Reage depois de perder", I18n.t("Ganhou %d das %d lutas seguintes") % [back[0], back[0] + back[1]], 2.8 + back[0] * 0.2)
	elif back[1] >= 3 and back[0] * 2 <= back[1]:
		_add(cons, "cabeca", "reacao", "Demora a sair da derrota", I18n.t("Ganhou só %d das %d lutas seguintes") % [back[0], back[0] + back[1]], 3.0)


# --- Contra um adversário ----------------------------------------------------------------

## Com quem comparar: o próximo adversário, um atleta seu da mesma categoria ou o campeão (para o
## campeão, o primeiro do ranking). {} quando não faz sentido.
static func rival(w: GameWorld, f: Fighter) -> Dictionary:
	if f.retired or not f.is_pro():
		return {}
	var b := w.bout(f.bout_id) if f.bout_id >= 0 else null
	if b != null and f.id in [b.a, b.b]:
		var next := w.fighter(b.b if b.a == f.id else b.a)
		if next != null:
			return {"f": next, "why": I18n.t("Próxima luta"), "bout": b}
	if not w.is_user_fighter(f):
		var mine: Array = w.user_fighters().filter(func(o: Fighter) -> bool: return o != f and not o.retired and o.is_pro() and o.division == f.division)
		if not mine.is_empty():
			mine.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.level() > y.level() if x.level() != y.level() else x.id < y.id)
			return {"f": mine[0], "why": I18n.t("Seu atleta") if not f.is_female() else I18n.t("Sua atleta")}
	if not Stats.in_league(w, f):
		return {}
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if champ != null and champ != f:
		return {"f": champ, "why": I18n.t("Campeã") if f.is_female() else I18n.t("Campeão")}
	for id: int in (w.rankings.get(f.division, []) as Array).slice(0, 5):
		var o := w.fighter(id)
		if o != null and o != f:
			return {"f": o, "why": I18n.t("Primeira do ranking") if f.is_female() else I18n.t("Primeiro do ranking")}
	return {}


## O que ajuda e o que atrapalha `f` contra `o`, no mesmo formato de `full`.
static func versus(w: GameWorld, f: Fighter, o: Fighter, b: Bout = null) -> Dictionary:
	var pros: Array = []
	var cons: Array = []
	_edges(w, f, o, pros, "")
	_edges(w, o, f, cons, o.short_name())
	var reach := f.reach_cm - o.reach_cm
	if absi(reach) >= 4:
		_add(pros if reach > 0 else cons, "corpo", "alcance", "Mais alcance" if reach > 0 else "Menos alcance", I18n.t("%d cm de diferença") % absi(reach), 2.4 + absi(reach) * 0.14)
	var tall := f.height_cm - o.height_cm
	if absi(tall) >= 7:
		_add(pros if tall > 0 else cons, "corpo", "altura", "Mais altura" if tall > 0 else "Menos altura", I18n.t("%d cm de diferença") % absi(tall), 2.0 + absi(tall) * 0.08)
	var years := w.age_of(o) - w.age_of(f)
	if absi(years) >= 6 and maxi(w.age_of(o), w.age_of(f)) >= 34:
		_add(pros if years > 0 else cons, "momento", "idade", "Mais juventude" if years > 0 else "Mais idade", I18n.t("%d anos contra %d") % [w.age_of(f), w.age_of(o)], 2.6 + absi(years) * 0.1)
	var miles := f.fights() - o.fights()
	if absi(miles) >= 10:
		_add(pros if miles > 0 else cons, "carreira", "rodagem", "Mais rodagem" if miles > 0 else "Menos rodagem", I18n.t("%d lutas contra %d") % [f.fights(), o.fights()], 2.2 + minf(absi(miles), 30) * 0.04)
	if f.southpaw != o.southpaw:
		_add(pros if f.southpaw else cons, "corpo", "canhota", "Guarda canhota contra destra" if f.southpaw else I18n.t("%s luta de canhota") % o.short_name(), "", 1.9)
	if f.streak >= 3 and o.streak < 0:
		_add(pros, "momento", "fase", "Chega em fase melhor", I18n.t("%d vitórias seguidas") % f.streak, 3.0)
	elif o.streak >= 3 and f.streak < 0:
		_add(cons, "momento", "fase", "Chega em fase pior", I18n.t("%s vem de %d vitórias") % [o.short_name(), o.streak], 3.0)
	# O que já aconteceu entre os dois e contra gente do mesmo estilo.
	var log := Trivia.career(w, f)
	var won := 0
	var lost := 0
	for h: Dictionary in log.rows:
		if int(h.get("opp", -1)) == o.id:
			won += int(h.res == "V")
			lost += int(h.res == "D")
	if won > 0:
		_add(pros, "rival", "passado", I18n.t("Já ganhou de %s") % o.short_name(), Fmt.plural(won, "vez", "vezes"), 4.4 + won * 0.3)
	if lost > 0:
		_add(cons, "rival", "passado", I18n.t("Já perdeu para %s") % o.short_name(), Fmt.plural(lost, "vez", "vezes"), 4.4 + lost * 0.3)
	var kinds := _kinds(w, f, log.rows)
	var fam := _family(o)
	if int(kinds[fam][1]) >= 2 and int(kinds[fam][1]) > int(kinds[fam][0]):
		_add(cons, "rival", "estilo", I18n.t("Costuma sofrer contra %s") % I18n.t(String(STYLE[fam])), "", 3.2)
	elif int(kinds[fam][0]) >= 3 and int(kinds[fam][1]) == 0:
		_add(pros, "rival", "estilo", I18n.t("Vai bem contra %s") % I18n.t(String(STYLE[fam])), "", 2.8)
	if b != null:
		if b.rounds >= 5 and log.whole:
			var deep := (log.rows as Array).filter(func(h: Dictionary) -> bool: return int(h.round) >= 4).size()
			if deep == 0:
				_add(cons, "ritmo", "cinco", "Primeira vez em cinco rounds", "", 3.4)
			elif deep >= 3:
				_add(pros, "ritmo", "cinco", "Já conhece cinco rounds", I18n.t("Passou do 3º round %d vezes") % deep, 2.8)
		if b.short_notice == f.id:
			_add(cons, "momento", "pressa", "Aceitou a luta em cima da hora", "", 4.0)
		elif b.short_notice == o.id:
			_add(pros, "momento", "pressa", I18n.t("%s aceitou em cima da hora") % o.short_name(), "", 3.6)
	return {"pros": _tidy(pros).slice(0, 6), "cons": _tidy(cons).slice(0, 6)}


## Onde o ataque de `me` encontra a defesa de `foe`. Com `named`, a frase fala de quem ataca.
static func _edges(w: GameWorld, me: Fighter, foe: Fighter, list: Array, named: String) -> void:
	var bar := baseline(w, me)
	var real := RealWorld.is_real_fighter(foe) or (RealWorld.is_real(w) and History.is_legend(w, foe))
	var rates := _rates(foe, real)
	var spare: Array = []
	for it: Array in MATCH:
		var gap := me.a(it[0]) - foe.a(it[1])
		if gap < 1.0 or not _armed(me, it[0]):
			continue
		var proof := _opening(foe, it[0], rates)
		var note := String(proof[0])
		if note == "":
			note = I18n.t("Diferença grande") if gap >= 16.0 else (I18n.t("Diferença clara") if gap >= 10.0 else I18n.t("Diferença pequena"))
		var row := {"key": it[0], "area": AREA_OF[it[0]], "note": note, "weight": 2.0 + gap * 0.2 + float(proof[1]),
			"text": I18n.t(it[2]) if named == "" else I18n.t(it[3]) % named}
		if gap >= 6.0 and me.a(it[0]) >= float(bar.attrs[it[0]]) - 3.0:
			list.append(row)
		else:
			spare.append(row)
	# Luta desigual também tem saída: o melhor caminho de quem está atrás.
	spare.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.weight) > float(y.weight))
	while list.size() < MIN_SHOW and not spare.is_empty():
		list.append(spare.pop_front())
	if list.is_empty():
		var best: Array = MATCH.filter(func(it: Array) -> bool: return _armed(me, it[0]))
		best.sort_custom(func(x: Array, y: Array) -> bool: return me.a(x[0]) - foe.a(x[1]) > me.a(y[0]) - foe.a(y[1]))
		if not best.is_empty():
			var it: Array = best[0]
			list.append({"key": it[0], "area": AREA_OF[it[0]], "note": I18n.t("O caminho mais curto"), "weight": 1.5,
				"text": I18n.t(it[2]) if named == "" else I18n.t(it[3]) % named})


## Quem quase nunca nocauteou ou finalizou não leva isso como arma.
static func _armed(f: Fighter, k: String) -> bool:
	if k != "potencia" and k != "finalizacao":
		return true
	return f.fights() < 5 or int(f.record.get("ko_w" if k == "potencia" else "sub_w", 0)) >= 2


## A prova de que `f` já deu brecha nisso: [texto, peso]. Sem brecha conhecida, o texto fica vazio.
static func _opening(f: Fighter, k: String, rates: Dictionary) -> Array:
	match k:
		"potencia", "finalizacao":
			var hurt := int(f.record.get("ko_l" if k == "potencia" else "sub_l", 0))
			if hurt > 0:
				var verb := ("nocautead" if k == "potencia" else "finalizad") + ("a" if f.is_female() else "o")
				return [I18n.t("%s já foi %s %s") % [f.short_name(), verb, Fmt.plural(hurt, "vez", "vezes")], minf(hurt, 4) * 0.5]
			return ["", -0.6 if f.fights() >= 10 else 0.0]
		"queda":
			var td := float(rates.get("tddef", -1.0))
			if td >= 0.0 and td < 0.62:
				return [I18n.t("%s defende só %s das quedas") % [f.short_name(), Fmt.percent(td)], 1.0]
			return ["", -0.5 if td >= 0.75 else 0.0]
		"maos":
			if float(rates.get("sapm", 0.0)) >= 4.5:
				return [I18n.t("%s leva %s golpes por minuto") % [f.short_name(), Fmt.dec(float(rates.sapm), 1)], 0.6]
	return ["", 0.0]


# --- Sem carreira aberta -----------------------------------------------------------------

## Medidas publicadas na ficha do atleta: [chave, forte, fraco, sentido, prova].
const SHEET := [
	["slpm", "Volume alto em pé", "Pouco volume em pé", 1, "%s golpes por minuto"],
	["precisao", "Golpe preciso", "Erra muitos golpes", 1, "Acerta %s dos golpes"],
	["sapm", "Difícil de acertar", "Leva muitos golpes", -1, "Leva %s golpes por minuto"],
	["td15", "Derruba bem", "Não derruba", 1, "%s quedas a cada 15 min"],
	["def_queda", "Difícil de derrubar", "Cai fácil", 1, "Defende %s das quedas"],
	["sub15", "Procura a finalização", "Raramente tenta finalizar", 1, "%s tentativas a cada 15 min"],
	["kd", "Mão pesada", "Derruba pouco com golpes", 1, "%s knockdowns por luta"],
	["prec_queda", "Acerta as quedas que tenta", "Erra as quedas que tenta", 1, "Completa %s"],
	["controle", "Segura o adversário", "Segura pouco o adversário", 1, "%s de controle a cada 15 min"],
]
static var _sheet_ref := {}


## A mesma leitura para as consultas fora da carreira, onde só existem os números publicados.
## `all` são as fichas da mesma organização, que servem de régua.
static func of_sheet(b: Dictionary, all: Array) -> Dictionary:
	var pros: Array = []
	var cons: Array = []
	if int(b.get("lutas", 0)) < 3:
		return {"pros": pros, "cons": cons}
	if _sheet_ref.is_empty():
		for m: Array in SHEET:
			var values: Array = []
			for o: Dictionary in all:
				if int(o.get("lutas", 0)) >= 3 and o.has(m[0]) and float(o.get("segundos", 0)) > 0.0:
					values.append(_measure(o, m[0]))
			values.sort()
			_sheet_ref[m[0]] = values
	for m: Array in SHEET:
		var ref: Array = _sheet_ref[m[0]]
		if not b.has(m[0]) or ref.size() < 30 or float(b.get("segundos", 0)) <= 0.0:
			continue
		var v := _measure(b, m[0])
		var place := float(ref.bsearch(v) + ref.bsearch(v, false)) * 0.5 / ref.size()
		if int(m[3]) < 0:
			place = 1.0 - place
		var shown := "%d%%" % roundi(v) if m[0] in ["precisao", "def_queda", "prec_queda"] else (Fmt.elapsed(v) if m[0] == "controle" else Fmt.dec(v, 1))
		if place >= 0.68:
			_add(pros, "pe", m[0], m[1], I18n.t(m[4]) % shown, place)
		elif place <= 0.32:
			_add(cons, "pe", m[0], m[2], I18n.t(m[4]) % shown, 1.0 - place)
	var order := func(x: Dictionary, y: Dictionary) -> bool: return float(x.weight) > float(y.weight)
	pros.sort_custom(order)
	cons.sort_custom(order)
	return {"pros": pros, "cons": cons}


static func _measure(b: Dictionary, key: String) -> float:
	if key == "kd":
		return float(b[key]) / maxf(1.0, float(b.lutas))
	return float(b[key]) / float(b.segundos) * 900.0 if key == "controle" else float(b[key])
