extends RefCounted
## Retrato esportivo no primeiro dia de carreira. Nenhuma consulta online,
## sorteio, alteração de cartel, data de luta, contrato ou resultado.
const Book := preload("res://scripts/systems/athlete_book.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
const SOURCE := ["Elenco", "UFCStats", "ESPN", "Sherdog", "UFC", "Arquivo Sherdog"]
const METHOD := {
	"mata-leão":"mata_leao", "guilhotina":"guilhotina", "katagatame":"katagatame",
	"chave de braço":"chave_braco", "triângulo":"triangulo", "kimura":"kimura",
	"anaconda":"anaconda", "d'arce":"darce", "chave de calcanhar":"chave_calcanhar",
	"chave de joelho":"chave_joelho", "chave de pescoço":"neck_crank",
	"estrangulamento norte-sul":"norte_sul", "botinha":"botinha", "americana":"americana",
	"ezequiel":"ezekiel", "omoplata":"omoplata", "twister":"twister",
	"chute alto":"chute_alto", "chute giratório":"chute_giratorio",
	"chute no corpo":"chute_corpo", "chutes nas pernas":"chute_baixo",
	"joelhada":"joelhada", "joelhada voadora":"joelhada_voadora",
	"cotoveladas":"cotovelada", "backfist giratório":"backfist",
}
const SIGNAL := {
	"mata_leao":"back", "guilhotina":"guillotine", "chave_calcanhar":"legs",
	"chave_joelho":"legs", "botinha":"legs", "triangulo":"guard",
	"chute_baixo":"low_kicks", "chute_corpo":"body", "chute_giratorio":"spin",
	"backfist":"spin", "cotovelada":"elbows", "joelhada":"plum",
}
const MEDICAL := ["lesão", "interrupção médica", "desistência no córner", "desclassificação"]


## Apenas a coluna de detalhe identifica a técnica. "Soco" não distingue
## jab, cruzado e gancho. "Finalização" não especifica qual estrangulamento.
static func count(rows: Array, source: int) -> Dictionary:
	var x := {"src":source, "n":0, "first":0, "last":0, "form":"", "w":0, "l":0, "d":0, "nc":0,
		"ko":0, "fin":0, "dec":0, "r1":0, "late":0, "late_w":0, "ko_l":0, "fin_l":0,
		"power":0, "hands":0, "floor":0, "body":0, "kicks":0, "close":0,
		"finishes":{}, "recency":{}, "rematches":0, "belt":0}
	var seen := {}
	var opponents := {}
	for row: Array in rows:
		if row.size() < 8 or row[1] not in ["V", "D", "E", "SR"]:
			continue
		var day := String(row[0])
		if day.length() != 10 or day > "2026-12-31":
			continue
		var rival := String(row[2]).strip_edges().to_lower()
		var key := day + "|" + rival
		if seen.has(key):
			continue
		seen[key] = true
		var year := int(day.left(4))
		if int(x.n) == 0:
			x.first = year
		x.last = year
		x.n += 1
		x.form = (String(x.form) + ("N" if row[1] == "SR" else String(row[1]))).right(5)
		if row.size() > 9 and not String(row[9]).is_empty():
			var uid := String(row[9])
			if opponents.has(uid):
				x.rematches += 1
			opponents[uid] = true
		if row.size() > 8 and int(row[8]) in [1, 2]:
			x.belt += 1
		if row[1] == "SR":
			x.nc += 1
			continue
		if row[1] == "E":
			x.d += 1
			continue
		var rnd := int(row[5])
		var detail := String(row[4]).to_lower().strip_edges()
		var ko: bool = row[3] in ["KO", "TKO"]
		var fin: bool = row[3] == "FIN"
		if rnd >= 3:
			x.late += 1
		if row[1] == "D":
			x.l += 1
			if ko and detail not in MEDICAL:
				x.ko_l += 1
			elif fin:
				x.fin_l += 1
			continue
		x.w += 1
		if rnd >= 3:
			x.late_w += 1
		if row[3] == "DEC":
			if detail != "desclassificação":
				x.dec += 1
			continue
		if not ko and not fin:
			continue
		if ko:
			x.ko += 1
		else:
			x.fin += 1
		if detail in MEDICAL:
			continue
		if rnd == 1:
			x.r1 += 1
		if ko:
			if detail.contains("no chão"):
				x.floor += 1
			else:
				x.power += 1
				if detail.contains("soco"):
					x.hands += 1
				if detail.contains("chute"):
					x.kicks += 1
				if detail.contains("joelhada") or detail.contains("cotovelada"):
					x.close += 1
				if detail.contains("no corpo"):
					x.body += 1
		var technique := String(METHOD.get(detail.get_slice("(",1).trim_suffix(")"), ""))
		if technique != "":
			x.finishes[technique] = int(x.finishes.get(technique, 0)) + 1
			x.recency[technique] = x.n
	return x


## Quando faltam as lutas do UFCStats, o recorte da ficha oficial do
## UFC é cronológico e separado. Nunca se somam duas amostras superpostas.
static func _recent(e: Dictionary) -> Array:
	var rows := []
	for item: Dictionary in e.get("_profile", {}).get("ultimas", []):
		var label := String(item.get("metodo", "")).to_lower()
		var method := ""
		if label.begins_with("decisão"):
			method = "DEC"
		elif label.begins_with("finaliza"):
			method = "FIN"
		elif label in ["ko/tko", "ko", "tko"]:
			method = "TKO"
		rows.append([item.get("data", ""), item.get("res", ""), item.get("rival", ""),
			method, label, item.get("round", 0), "", ""])
	rows.reverse()
	return rows


static func _technical(x: Dictionary, rep: Dictionary, f: Fighter, e: Dictionary) -> void:
	var traits: Dictionary = rep.get("t", {})
	var subs: Dictionary = rep.get("s", {})
	var strikes: Dictionary = rep.get("g", {})
	var best := ""
	var score := 0.0
	for k: String in x.finishes:
		var total := int(x.finishes[k])
		if total < 2:
			continue
		var value := total + 0.5 * float(x.recency[k]) / maxf(1.0, x.n)
		if value > score:
			score = value
			best = k
		if SIGNAL.has(k):
			var tag := String(SIGNAL[k])
			traits[tag] = maxf(float(traits.get(tag, 0.0)), minf(0.80, 0.17 + 0.11 * total))
		if FightEngine.STRIKES.has(k):
			strikes[k] = maxf(float(strikes.get(k, 1.0)), minf(1.57, 1.0 + 0.12 * total))
		elif Styles.doc().subs.has(k):
			subs[k] = maxf(float(subs.get(k, 0.0)), minf(6.0, 1.35 * total))
	if x.floor >= 2:
		traits["gnp"] = maxf(float(traits.get("gnp", 0)), minf(0.82, 0.18 * x.floor))
	if x.body >= 2:
		traits["body"] = maxf(float(traits.get("body", 0)), minf(0.75, 0.18 * x.body))
	if x.r1 >= 3 and x.n >= 5:
		traits["blitz"] = maxf(float(traits.get("blitz", 0)), minf(0.65, float(x.r1) / (x.n + 3.0)))
	if not traits.is_empty():
		rep.t = traits
	if not strikes.is_empty():
		rep.g = strikes
	if not subs.is_empty():
		rep.s = subs
	if best != "":
		x.key = best
		x.repeats = x.finishes[best]
		if f.sig == "" and not e.has("golpes") and not rep.has("sig"):
			f.sig = best
			rep.sig = best
	# A segunda arte abaixo é uma aproximação de jogo. Não certifica
	# uma escola ou graduação. Um campo vazio escrito no editor é soberano.
	if f.base2.is_empty() and not e.has("estilo2") and x.n >= 6 and x.w >= 4:
		var family := Styles.family(f.base)
		if family != "agarrada" and x.fin >= 3 and x.fin * 3 >= x.w and not subs.is_empty():
			f.base2 = "nogi"
		elif family != "trocacao" and x.kicks >= 2 and x.kicks > x.hands:
			f.base2 = "kickboxing"
		elif family != "trocacao" and x.hands >= 3 and x.hands * 3 >= x.w:
			f.base2 = "boxe"


## Atribuições editoriais vencem os ajustes. Limitamos o deslocamento
## a quatro pontos por dimensão. A amostra de controle é de cinco lutas.
static func _weights(f: Fighter, e: Dictionary, x: Dictionary, facts: Dictionary) -> Dictionary:
	var delta := {}
	# Mesmo sem histórico, experiência e cartel da ficha ajudam a separar
	# novatos de veteranos. Parciais por método nunca saem da estimativa de
	# UfcSample.methods, pois ali o próprio atributo entra na conta.
	var w := int(f.record.w)
	var l := int(f.record.l)
	if e.has("cartel") and w + l > 0:
		delta.qi = clampf((w + l - 10.0) / 11.0, -0.85, 1.55)
		delta.coracao = clampf((w - l - 3.0) / (w + l + 8.0), -0.5, 0.72)
	var ko := int(x.power)
	var sub := int(x.fin)
	var dec := int(x.dec)
	var denominator := float(x.w)
	var ko_total := denominator
	var sub_total := denominator
	# O arquivo pode oferecer os totais de métodos mesmo sem as datas.
	# Não atribuir às mãos um TKO por lesão, nem toda finalização à guarda.
	if e.has("nocautes") and w >= denominator:
		ko = maxi(0, int(e.nocautes) - (int(x.ko) - int(x.power)))
		ko_total = w
	if e.has("finalizacoes") and w >= denominator:
		sub = int(e.finalizacoes)
		sub_total = w
	var wins: Array = facts.get("vitorias", [])
	var official: Array = facts.get("cartel", [])
	# No ONE a divisão por método cobre apenas o ONE. Usar a amostra
	# mais ampla e nunca misturar o seu denominador com o total da carreira.
	if facts.get("escopo") == "ONE" and wins.size() == 3 and official.size() >= 3 and int(official[0]) == int(wins[0]+wins[1]+wins[2]) and int(official[0]) > denominator:
		if not e.has("nocautes"):
			ko = int(wins[0])
			ko_total = float(official[0])
		if not e.has("finalizacoes"):
			sub = int(wins[2])
			sub_total = float(official[0])
	if ko >= 2 and ko_total >= 3:
		delta.potencia = clampf(10.0 * (ko - ko_total * 0.28) / (ko_total + 5.0), 0.0, 4.0)
	if sub >= 2 and sub_total >= 3:
		delta.finalizacao = clampf(11.0 * (sub - sub_total * 0.19) / (sub_total + 5.0), 0.0, 4.0)
	if dec >= 3:
		delta.cardio = maxf(0.0, 5.0 * (dec - denominator * 0.31) / (denominator + 5.0))
	if x.late >= 3:
		var late: float = (float(x.late_w) - 0.5 * x.late) / (5.0 + x.late)
		delta.cardio = float(delta.get("cardio", 0)) + 3.5 * late
		delta.qi = float(delta.get("qi", 0)) + 3.0 * late
	if x.ko_l >= 2:
		delta.queixo = -minf(3.5, 8.0 * x.ko_l / (x.l + 6.0))
	if x.fin_l >= 2:
		delta.def_finalizacao = -minf(3.5, 8.0 * x.fin_l / (x.l + 6.0))
	if x.r1 >= 3:
		delta.velocidade = 3.0 * x.r1 / (x.n + 5.0)
	for pair: Array in [["maos","hands"], ["chutes","kicks"], ["por_cima","floor"], ["clinch","close"]]:
		var n := int(x[pair[1]])
		if n >= 2:
			delta[pair[0]] = minf(2.4, 4.5 * n / (denominator + 4.0))
	# Contagens absolutas do UFC por posição. O perfil antigo já usa a
	# precisão, então aqui só entra o local da troca, com 220 golpes de prior.
	var position: Array = facts.get("posicao", [])
	if position.size() == 3 and int(facts.get("lutas", 0)) >= 3:
		var total := float(position[0] + position[1] + position[2])
		if total >= 65.0:
			delta.movimentacao = 8.0 * (float(position[0]) - 0.73 * total) / (total + 220.0)
			delta.clinch = float(delta.get("clinch",0)) + 13.0 * (float(position[1]) - 0.10 * total) / (total + 220.0)
			delta.por_cima = float(delta.get("por_cima",0)) + 10.0 * (float(position[2]) - 0.17 * total) / (total + 220.0)
	return delta


static func _apply(f: Fighter, e: Dictionary, x: Dictionary, facts: Dictionary, weigh: bool = true) -> void:
	var rep := RealRep.of(f)
	_technical(x, rep, f, e)
	if not rep.is_empty():
		f.vida.rep = rep
	var locked: Dictionary = e.get("atributos", {}) if e.get("atributos") is Dictionary else {}
	# A ficha refinada (RealRefino) já contou estas provas nos atributos.
	var delta := _weights(f, e, x, facts) if weigh else {}
	for key: String in delta:
		if not locked.has(key):
			f.attrs[key] = clampf(f.a(key) + clampf(delta[key], -4.0, 4.0), 15.0, 98.0)
	# Não reter o histórico inteiro no save, só o recorte exibido.
	var summary := {"src":x.src, "n":x.n}
	if x.n > 0:
		for k: String in ["first","last","form","w","l","d","nc","ko","fin","dec","r1","late","late_w","rematches","belt","key","repeats"]:
			if x.has(k) and (x[k] is String or int(x[k]) > 0):
				summary[k] = x[k]
	if not e.has("estilo2") and not f.base2.is_empty():
		summary["secondary"] = true
	if not e.has("estilo") or e.get("estilo") != f.base:
		summary["primary"] = true
	if e.has("nocautes"):
		summary["known_ko"] = int(e.nocautes)
	if e.has("finalizacoes"):
		summary["known_fin"] = int(e.finalizacoes)
	f.vida["amostra_mma"] = summary


static func opening(f: Fighter, e: Dictionary, lg: Dictionary, fights: Array, weigh: bool = true) -> void:
	var rows := fights
	var full := RealBouts.full(RealBouts.key_of(f))
	var src := 3 if full or lg.has("sherdog") else (1 if f.vida.has("ufcstats") else 2)
	if rows.is_empty():
		rows = _recent(e) if e.get("_profile") is Dictionary else []
		src = 0 if rows.is_empty() else 4
	var facts := {}
	if f.vida.has("ufcstats") or (e.get("org") == "one" and not e.has("chave_ligas")):
		var record: Dictionary = Book.published().get(RealPhotos.slug(f.first, f.last), {})
		if f.vida.has("ufcstats") and record.get("ufcstats") == f.vida.ufcstats:
			facts = record
		elif e.get("org") == "one" and record.get("liga") == "ONE" and record.get("modalidade") == "MMA":
			facts = record
	_apply(f, e, count(rows, src), facts, weigh)


static func historic(f: Fighter, key: String) -> void:
	var row: Dictionary = Archive.records().get(Archive.key_for_history(key), {})
	if row.is_empty():
		return
	var entry := {"estilo":f.base, "estilo2":f.base2}
	_apply(f, entry, count(row.fights, 5), {})
	f.potential = maxf(f.potential, float(f.level()))


## Texto esportivo sem nomes, siglas ou detalhes de terceiros. Vale também
## para o espelho. Em saves anteriores, a consulta não grava novas notas.
static func summary(w: GameWorld, f: Fighter) -> Dictionary:
	if f.vida.has("amostra_mma"):
		return f.vida.amostra_mma
	if not RealWorld.is_real(w):
		return {}
	var rows := RealBouts.raw(f) if RealWorld.is_real_fighter(f) else Archive.documented(w, f)
	return count(rows, 0) if not rows.is_empty() else {}


static func description(x: Dictionary) -> String:
	if x.has("key") and int(x.get("repeats", 0)) >= 2:
		var name := String(Signature.NAMES.get(x.key, "")).to_lower()
		if not name.is_empty():
			return "Já venceu %d vezes com %s." % [int(x.repeats), name]
	if int(x.get("r1",0)) >= 3 and 3 * int(x.r1) >= int(x.n):
		return "Costuma começar forte. Já venceu %d vezes no primeiro round." % int(x.r1)
	if int(x.get("late",0)) >= 4 and int(x.get("late_w",0)) * 3 >= int(x.late) * 2:
		return "Venceu %d de %d combates que chegaram ao terceiro round." % [int(x.late_w), int(x.late)]
	var fin := maxi(int(x.get("known_fin",0)), int(x.get("fin",0)))
	var ko := maxi(int(x.get("known_ko",0)), int(x.get("ko",0)))
	if fin >= 3 and ko >= 3:
		return "Soma %d vitórias por KO ou TKO e %d por finalização." % [ko, fin]
	if fin >= 3:
		return "Tem pelo menos %d vitórias por finalização." % fin
	if ko >= 3:
		return "Tem pelo menos %d vitórias por nocaute ou nocaute técnico." % ko
	return ""


static func journey(x: Dictionary) -> String:
	if int(x.get("n", 0)) < 2:
		return ""
	var years := str(int(x.first))
	if x.last != x.first:
		years += "–" + str(int(x.last))
	var parts := PackedStringArray()
	if int(x.get("belt",0)) > 0:
		parts.append(Fmt.plural(int(x.belt), "disputa de cinturão", "disputas de cinturão"))
	if int(x.get("rematches",0)) > 0:
		parts.append(Fmt.plural(int(x.rematches), "reencontro", "reencontros"))
	if int(x.get("late", 0)) > 0:
		parts.append(Fmt.plural(int(x.late), "luta até o 3º round ou além", "lutas até o 3º round ou além"))
	var early := int(x.get("r1", 0))
	if early > 0 and parts.size() < 2:
		parts.append(Fmt.plural(early, "vitória no 1º round", "vitórias no 1º round"))
	if parts.is_empty():
		parts.append(Fmt.plural(int(x.n), "combate", "combates"))
	return years + " · " + " · ".join(parts)
