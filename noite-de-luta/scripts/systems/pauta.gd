class_name Pauta
extends RefCounted
## A apuração das matérias. O Combate escolhe o assunto; daqui saem os fatos em texto corrido: como a
## luta andou round a round, o que cada um tinha a perder, quem eles venceram antes, o que muda no
## ranking, a fase da carreira e a fala de cada um. Tudo é lido do resultado guardado, do histórico
## e da ficha. Nada é inventado: sem o dado, a frase não sai.
##
## As variações de frase usam um sorteio fixo (semente, semana, atleta): reabrir a matéria não muda o texto.


static func pick(w: GameWorld, salt: Variant, opts: Array) -> String:
	return I18n.t(String(opts[absi(hash([w.seed, w.week, "pauta", salt])) % opts.size()]))


## "{o|a}" pelo gênero de quem se fala.
static func g(f: Fighter, text: String) -> String:
	return Pedidos.gender(f, text)


## Junta frases num parágrafo só.
static func say(parts: Array) -> String:
	var kept := parts.filter(func(p: Variant) -> bool: return String(p) != "")
	# Fora do português cada frase é traduzida sozinha: juntas, o molde de uma engole a outra.
	return " ".join(kept if I18n.is_pt() else kept.map(func(p: Variant) -> String: return I18n.t(String(p))))


static func list(items: Array) -> String:
	return Noticiario._and(items) if not items.is_empty() else ""


static func cap(t: String) -> String:
	return Noticiario._cap(t)


## "no UFC 341", "na Noite de Luta 12".
const FEM_EVENTS := ["Noite", "Copa", "Arena", "Liga", "Final", "Batalha", "Edição", "Guerra", "Taça"]


static func at(event: String) -> String:
	event = event.get_slice(": ", 0)
	if I18n.lang in ["en", "es"]:
		return ("at " if I18n.lang == "en" else "en ") + event
	return ("na " if FEM_EVENTS.has(event.get_slice(" ", 0)) else "no ") + event


## As cidades que o mundo guarda na língua de lá, como se escrevem aqui.
const CITY := {"Moskva": "Moscou", "Tokyo": "Tóquio", "London": "Londres", "Warszawa": "Varsóvia", "Praha": "Praga", "Köln": "Colônia", "Göteborg": "Gotemburgo", "Stockholm": "Estocolmo",
	"Seoul": "Seul", "Kyiv": "Kiev", "București": "Bucareste", "Marseille": "Marselha", "Berlin": "Berlim", "Ciudad de México": "Cidade do México", "Cape Town": "Cidade do Cabo",
	"Johannesburg": "Joanesburgo", "Amsterdam": "Amsterdã", "Kazan": "Cazã", "Beograd": "Belgrado", "Wien": "Viena", "München": "Munique", "Roma": "Roma", "Milano": "Milão", "Sankt-Peterburg": "São Petersburgo",
	"Sofija": "Sófia", "København": "Copenhague", "Helsinki": "Helsinque", "Bruxelles": "Bruxelas", "Lisbon": "Lisboa", "New York": "Nova York", "Shanghai": "Xangai", "Singapore": "Singapura", "Sydney": "Sydney", "Toshkent": "Tashkent"}


static func place(city: String) -> String:
	if city == "":
		return ""
	match city:
		"Cazaquistão":
			return "no Cazaquistão"
		"Irlanda do Norte":
			return "na Irlanda do Norte"
	return "em " + String(CITY.get(city, city))


## Troca o nome da cidade dentro de uma frase pronta.
static func local(text: String) -> String:
	for k: String in CITY:
		if text.contains(k):
			return text.replace(k, String(CITY[k]))
	return text


## O cartel como se fala: sem o "-0" dos empates nem as lutas sem resultado.
static func rec(f: Fighter) -> String:
	return "%d-%d" % [int(f.record["w"]), int(f.record["l"])] + ("-%d" % int(f.record["d"]) if int(f.record["d"]) > 0 else "")


## "neste sábado", "no sábado que vem", "no dia 7 de agosto".
static func day(w: GameWorld, week: int) -> String:
	if week <= w.week:
		return "neste sábado"
	if week == w.week + 1:
		return "no sábado que vem"
	var d := GameWorld.date_of(week, 5)
	var text := "em %d de %s" % [int(d["day"]), Fmt.month_full(int(d["month"]))]
	if I18n.lang in ["en", "es"]:
		text = ("on %s %d" % [Fmt.month_full(int(d["month"])), int(d["day"])]) if I18n.lang == "en" else "el %d de %s" % [int(d["day"]), Fmt.month_full(int(d["month"]))]
	return text if int(d["year"]) == w.year() else "%s de %d" % [text, int(d["year"])]


## O atributo como quem comenta luta fala, no forte e no fraco.
const SKILL := {"maos": "o boxe", "chutes": "os chutes", "potencia": "a mão pesada", "clinch": "o clinch", "movimentacao": "a movimentação", "defesa": "a defesa em pé",
	"queda": "as quedas", "def_queda": "a defesa de queda", "por_cima": "o jogo por cima", "por_baixo": "a guarda", "finalizacao": "a finalização", "def_finalizacao": "a calma para sair de finalização",
	"forca": "a força", "velocidade": "a velocidade", "cardio": "o fôlego", "queixo": "o queixo", "coracao": "a cabeça fria no pior momento", "qi": "a leitura de luta"}
const GAP := {"maos": "o boxe curto demais", "chutes": "os chutes fracos", "potencia": "a mão que não assusta", "clinch": "o clinch", "movimentacao": "os pés parados", "defesa": "a guarda baixa",
	"queda": "a entrada de queda", "def_queda": "a defesa de queda", "por_cima": "o que fazer quando cai por cima", "por_baixo": "o jogo de costas no chão", "finalizacao": "o ataque de finalização",
	"def_finalizacao": "o pescoço exposto", "forca": "a força no corpo a corpo", "velocidade": "a velocidade", "cardio": "o fôlego no fim", "queixo": "o queixo", "coracao": "a reação quando apanha", "qi": "as escolhas sob pressão"}
const ACTIVE := ["maos", "chutes", "potencia", "clinch", "movimentacao", "queda", "por_cima", "por_baixo", "finalizacao", "velocidade"]


static func skills(f: Fighter, n: int, only_active: bool = false) -> Array:
	var ks: Array = ACTIVE.duplicate() if only_active else Fighter.ATTRS.duplicate()
	ks.sort_custom(func(a: String, b: String) -> bool: return f.a(a) > f.a(b) if f.a(a) != f.a(b) else a < b)
	return ks.slice(0, n).map(func(k: String) -> String: return I18n.t(String(SKILL[k])))


## O ponto fraco. A garra só entra quando destoa muito: ela não se mede de fora.
static func gap(f: Fighter) -> String:
	var ks: Array = Fighter.ATTRS.duplicate()
	var v := func(k: String) -> float: return f.a(k) + (8.0 if k in ["coracao", "qi"] else 0.0)
	ks.sort_custom(func(a: String, b: String) -> bool: return v.call(a) < v.call(b) if v.call(a) != v.call(b) else a < b)
	return I18n.t(String(GAP[ks[0]]))


## "em" + artigo: "nos chutes", "na mão pesada".
static func inside(t: String) -> String:
	return "n" + t if t.substr(0, 2) in ["o ", "a ", "os", "as"] else "em " + t


## As falas já usadas na edição que está fechando (só enquanto `Combate.week` monta as matérias).
static var closing: Array = []
static var on_press := false


static func press(on: bool) -> void:
	on_press = on
	closing = []


## Escolhe a fala que o site não repetiu há pouco (`Combate.week` guarda as últimas em w.site.falas).
static func fresh(w: GameWorld, salt: Variant, opts: Array) -> String:
	var said_l: Array = w.site.get("falas", []) + closing
	var at0 := absi(hash([w.seed, w.week, "pauta", salt]))
	for i in opts.size():
		var t := I18n.t(String(opts[(at0 + i) % opts.size()]))
		var piece := ""
		for part: String in t.split("%s"):
			for seg: String in part.split("{"):
				var clean := seg.get_slice("}", 1) if seg.contains("}") else seg
				piece = clean if clean.length() > piece.length() else piece
		piece = piece.trim_suffix(".")
		if not said_l.any(func(q: String) -> bool: return q.contains(piece)):
			if on_press:
				closing.append(piece)
			return t
	return I18n.t(String(opts[at0 % opts.size()]))


const ORD := ["", "primeir", "segund", "terceir", "quart", "quint", "sext", "sétim", "oitav", "non", "décim"]


static func ordinal(n: int, fem: bool) -> String:
	return ORD[n] + ("a" if fem else "o") if n > 0 and n < ORD.size() else "%dª" % n if fem else "%dº" % n


const NUM_F := ["zero", "uma", "duas", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"]
const NUM_M := ["zero", "um", "dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"]


## Até dez por extenso, como em jornal: "três vitórias", "14 vitórias".
static func count(n: int, one: String, many: String, fem: bool = true) -> String:
	var t: Array = NUM_F if fem else NUM_M
	if not I18n.is_pt():
		return "%s %s" % [I18n.tc("num", String(t[n])) if n >= 0 and n < t.size() else str(n), I18n.t(one if n == 1 else many)]
	return "%s %s" % [String(t[n]) if n >= 0 and n < t.size() else str(n), one if n == 1 else many]


static func division(f: Fighter) -> String:
	return Matchmaker.division_name(f.division, true)


static func rank_noun(f: Fighter, r: int) -> String:
	if r == 0:
		return g(f, "don{o|a} do cinturão")
	return ("%dª do ranking" if f.is_female() else "%dº do ranking") % r if r > 0 and r <= 15 else "fora do top 15"


## "há oito meses", "há três semanas".
static func ago(w: GameWorld, week: int) -> String:
	var n := maxi(0, w.week - week)
	if n <= 1:
		return "na semana passada" if n == 1 else "nesta semana"
	if n < 9:
		return I18n.t("há %s") % count(n, "semana", "semanas")
	if n < 80:
		return I18n.t("há %s") % count(maxi(2, roundi(n / 4.35)), "mês", "meses", false)
	return I18n.t("há %s") % count(roundi(n / 52.0), "ano", "anos", false)


# --- O atleta ---------------------------------------------------------------------------------

static func _method_noun(m: String) -> String:
	return {"KO": "nocaute", "TKO": "nocaute", "FIN": "finalização"}.get(m, "decisão")


## As lutas recentes com resultado, da mais nova para a mais velha.
static func recent(w: GameWorld, f: Fighter, res: String, n: int, skip_bout: int = -1) -> Array:
	var out: Array = []
	var src: Array = f.history
	if src.size() < 4:
		src = PastFights.of(w, f) + f.history
	for i in range(src.size() - 1, -1, -1):
		var h: Dictionary = src[i]
		if skip_bout >= 0 and int(h.get("bout", -1)) == skip_bout:
			continue
		if String(h.get("res", "")) == "SR":
			continue
		if String(h.get("res", "")) != res or String(h.get("opp_name", "")) == "":
			break
		out.append(h)
		if out.size() >= n:
			break
	return out


## "Ficaram pelo caminho Fulano (nocaute), Beltrano (decisão) e Sicrano (finalização)."
static func victims(w: GameWorld, f: Fighter, n: int = 3, skip_bout: int = -1) -> String:
	var rows := recent(w, f, "V", n, skip_bout)
	if rows.size() < 2:
		return ""
	var names := rows.map(func(h: Dictionary) -> String: return "%s (%s)" % [h.opp_name, _method_noun(String(h.get("method", "")))])
	return pick(w, [f.id, "vit"], ["Ficaram pelo caminho %s.", "Na conta mais recente estão %s.", "As últimas vítimas foram %s."]) % list(names)


## A última luta em uma frase: "vem de nocaute sobre Fulano, no UFC 341, há quatro meses".
static func last_fight(w: GameWorld, f: Fighter, skip_bout: int = -1) -> String:
	var h := {}
	var src: Array = f.history if not f.history.is_empty() else PastFights.of(w, f)
	for i in range(src.size() - 1, -1, -1):
		if int((src[i] as Dictionary).get("bout", -1)) != skip_bout or skip_bout < 0:
			h = src[i]
			break
	if h.is_empty() or String(h.get("opp_name", "")) == "":
		return ""
	var m := String(h.get("method", ""))
	var where := " " + at(String(h.event)) if String(h.get("event", "")) != "" else ""
	var when := ago(w, int(h.get("week", w.week)))
	match String(h.get("res", "")):
		"V":
			var how: String = {"KO": "nocautear", "TKO": "nocautear", "FIN": "finalizar"}.get(m, "vencer")
			if not I18n.is_pt():
				return I18n.t("vem de %s %s%s, %s") % [I18n.t(how), h.opp_name, where, I18n.t(when)]
			return "vem de %s %s%s, %s" % [how, h.opp_name, where, when]
		"D":
			var how2: String = {"KO": "nocaute", "TKO": "nocaute", "FIN": "finalização"}.get(m, "decisão")
			if not I18n.is_pt():
				return I18n.t("vem de derrota por %s para %s%s, %s") % [I18n.t(how2), h.opp_name, where, I18n.t(when)]
			return "vem de derrota por %s para %s%s, %s" % [how2, h.opp_name, where, when]
		"E":
			if not I18n.is_pt():
				return I18n.t("vem de empate com %s%s, %s") % [h.opp_name, where, I18n.t(when)]
			return "vem de empate com %s%s, %s" % [h.opp_name, where, when]
	return ""


## O cartel em prosa: quanto sai antes dos cartões e onde está o perigo.
static func finishing(w: GameWorld, f: Fighter) -> String:
	var wins := int(f.record.get("w", 0))
	if wins < 3:
		return ""
	var ko := int(f.record.get("ko_w", 0))
	var sub := int(f.record.get("sub_w", 0))
	var both := ko + sub
	if both == wins:
		return "Nenhum adversário vencido chegou a ouvir os cartões: são %s e %s." % [count(ko, "nocaute", "nocautes", false), count(sub, "finalização", "finalizações")]
	if ko * 2 >= wins:
		return "Das %d vitórias, %s." % [wins, "%d vieram por nocaute" % ko if ko != 1 else "uma veio por nocaute"]
	if sub * 2 >= wins:
		return "Das %d vitórias, %s." % [wins, "%d saíram em finalização" % sub if sub != 1 else "uma saiu em finalização"]
	if both * 3 <= wins:
		return "É de luta longa: %d das %d vitórias saíram nos cartões." % [wins - both, wins]
	return "Resolveu %d das %d vitórias antes dos cartões, com %s e %s." % [both, wins, count(ko, "nocaute", "nocautes", false), count(sub, "finalização", "finalizações")]


static func strong_weak(w: GameWorld, f: Fighter) -> String:
	return pick(w, [f.id, "forte"], ["Os rivais reclamam sempre das mesmas coisas: %s. O ponto a explorar: %s.",
		"Quem estuda o jogo aponta primeiro %s. O que falta resolver: %s.", "Nas academias rivais, o recado é o mesmo: cuidado com %s. O alvo: %s."]) % [list(skills(f, 2)), gap(f)]


## O momento da carreira, quando há um para contar (Fase).
static func phase(w: GameWorld, f: Fighter) -> String:
	var why := Fase.why(w, f)
	if why == "":
		return ""
	var nm := f.short_name()
	match Fase.kind(f):
		"salto":
			return say([g(f, pick(w, [f.id, "fs"], ["%s é outr{o|a} atleta.", "O salto de %s aparece até no treino aberto.", "Quem viu %s há um ano não reconhece o jogo de hoje."])) % nm, why])
		"voando":
			return say(["%s vive o melhor momento da carreira." % nm, why])
		"renasceu":
			return say([g(f, "%s parecia de saída, mas voltou a lutar como nos melhores dias.") % nm, why])
		"ma_fase":
			return say(["%s atravessa uma fase ruim." % nm, why])
		"acomodou":
			return say(["Quem frequenta a academia de %s fala em ritmo menor." % nm, why])
		"estagnou":
			return say(["O jogo de %s é o mesmo há muito tempo." % nm, why])
		"desgaste":
			return say([why, chin(f)])
		"cabeca":
			return say(["O foco de %s é a pergunta da semana." % nm, why])
	return ""


static func chin(f: Fighter) -> String:
	var n := Fase.ko_losses(f)
	return "São %s na carreira." % count(n, "nocaute sofrido", "nocautes sofridos", false) if n >= 3 else ""


# --- A luta -----------------------------------------------------------------------------------

## Quem levou cada round na maioria dos juízes: [1 ganhou, -1 perdeu, 0 dividido].
static func rounds_of(b: Bout, side: int) -> Array:
	var out: Array = []
	var cards: Array = b.result.get("rcards", [])
	if cards.size() != 3:
		return out
	for i in b.rounds:
		var v := 0
		for judge: Array in cards:
			if i >= judge.size() or not judge[i] is Array or judge[i].size() < 2:
				return out
			v += signi(int(judge[i][side]) - int(judge[i][1 - side]))
		out.append(signi(v))
	return out


static func _rounds_list(ns: Array) -> String:
	var t: Array = ns.map(func(n: int) -> String: return "%dº" % n)
	return ("o %s round" if ns.size() == 1 else "os rounds %s") % (t[0] if ns.size() == 1 else list(t))


const SUB_FEM := ["guilhotina", "chave", "kimura", "anaconda", "americana", "omoplata", "gravata"]
const HIT_FEM := ["cotovelada", "joelhada", "sequência"]


static func _inside(detail: String) -> String:
	return detail.get_slice("(", 1).trim_suffix(")") if detail.contains("(") else ""


static func _fem(word: String, table: Array) -> bool:
	return table.any(func(k: String) -> bool: return word.begins_with(k))


## O desfecho em uma frase, com o golpe, o round e o relógio.
static func ending(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var d := String(b.result.get("detail", ""))
	var m := String(b.result.get("method", ""))
	var rnd := int(b.result.get("round", 1))
	var tm := float(b.result.get("time", 0.0))
	var clock := "aos %s do %dº round" % [Fmt.elapsed(tm), rnd]
	if tm >= 285.0 and rnd < b.rounds:
		clock = "a %d segundos do fim do %dº round" % [maxi(1, int(300.0 - tm)), rnd]
	elif tm <= 45.0 and rnd == 1:
		clock = "com só %d segundos de luta" % maxi(1, int(tm))
	var x := _inside(d)
	var wn := wf.short_name()
	var ln := lf.short_name()
	if m == "FIN":
		var hold := x.replace(", lesão", "")
		var art := "a" if _fem(hold, SUB_FEM) else "o"
		if d.contains("lesão"):
			return "A luta acabou %s, com %s machucad%s n%s %s." % [at, ln, "a" if lf.is_female() else "o", art, hold]
		if d.begins_with("finalização técnica"):
			return "%s não bateu: apagou n%s %s de %s, %s." % [ln, art, hold, wn, clock]
		return pick(w, [b.id, "fin"], ["%s encaixou %s %s e %s bateu %s.", "%s achou %s %s e obrigou %s a desistir %s."]) % [wn, art, hold, ln, clock]
	if m == "KO":
		var art2 := "Uma" if _fem(x, HIT_FEM) else "Um"
		return pick(w, [b.id, "ko"], ["%s %s de %s apagou %s %s.", "%s %s de %s encerrou a noite de %s %s.", "%s %s de %s derrubou %s de vez %s."]) % [art2, x if x != "" else "golpe limpo", wn, ln, clock]
	if m == "TKO":
		if x == "socos no chão":
			return "Com %s por baixo, %s só parou de bater quando o árbitro entrou, %s." % [ln, wn, clock]
		if x.begins_with("socos"):
			return pick(w, [b.id, "tko"], ["%s já não respondia aos socos de %s quando o árbitro parou, %s.", "%s ficou contra a grade, sem resposta para %s, até o árbitro entrar, %s."]) % [ln, wn, clock]
		if d == "golpe no corpo":
			return "%s acertou o corpo e %s dobrou, %s. Não houve como levantar." % [wn, ln, clock]
		if d == "chutes nas pernas":
			return "De tanto levar chute de %s, %s já não apoiava a perna quando o árbitro encerrou, %s." % [wn, ln, clock]
		if d.begins_with("desistência"):
			return "O córner de %s jogou a toalha no %dº round e a vitória ficou com %s." % [ln, rnd, wn]
		if d.begins_with("interrupção médica"):
			var why: String = {"corte": "O corte", "olho fechado": "O olho fechado", "lesão": "A lesão"}.get(x, "O estado")
			return "%s de %s levou o médico a encerrar a luta, %s, com vitória de %s." % [why, ln, clock, wn]
		return "O árbitro parou %s." % clock
	return ""


## Como a luta andou round a round, com o número que explica cada coisa (o desfecho abre a matéria).
static func story(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var side := 0 if wf.id == b.a else 1
	var wn := wf.short_name()
	var ln := lf.short_name()
	var m := String(b.result.get("method", ""))
	var rnd := int(b.result.get("round", 1))
	var out: Array = []
	if m == "DEC":
		var won: Array = []
		var lost: Array = []
		var rs := rounds_of(b, side)
		for i in rs.size():
			if int(rs[i]) > 0:
				won.append(i + 1)
			elif int(rs[i]) < 0:
				lost.append(i + 1)
		if not won.is_empty() and lost.is_empty():
			out.append(pick(w, [b.id, "todos"], ["%s levou a luta de ponta a ponta.", "%s ganhou todos os rounds para a maioria dos juízes.", "Não houve round em que %s perdesse o controle."]) % wn)
		elif not won.is_empty() and not lost.is_empty():
			if int(lost[0]) < int(won[0]) and lost.size() + won.size() > 2:
				out.append("%s começou melhor e levou %s. %s virou a partir do %dº." % [ln, _rounds_list(lost), wn, won[0]])
			elif int(lost.back()) > int(won.back()):
				out.append("%s abriu vantagem com %s e viu %s crescer no fim." % [wn, _rounds_list(won), ln])
			else:
				out.append("%s ficou com %s. %s levou %s." % [wn, _rounds_list(won), ln, _rounds_list(lost)])
	elif rnd > 1:
		var before := 0
		var full := 0
		var cards: Array = b.result.get("rcards", [])
		if cards.size() == 3:
			for i in rnd - 1:
				var v := 0
				for judge: Array in cards:
					if i < judge.size() and judge[i] is Array and judge[i].size() >= 2:
						v += signi(int(judge[i][side]) - int(judge[i][1 - side]))
						full += 1
				before += signi(v)
		if full > 0:
			if before <= -1:
				out.append(pick(w, [b.id, "atras"], ["Até ali, %s perdia nos cartões.", "%s estava atrás nos cartões e precisava do que veio."]) % wn)
			elif before >= 1:
				out.append(pick(w, [b.id, "frente"], ["%s já vencia nos cartões quando acabou com a conta.", "Os cartões já eram de %s quando veio o desfecho."]) % wn)
			else:
				out.append("A luta não tinha dono até ali.")
	var stats: Array = b.result.stats if b.result.get("stats") is Array else []
	if stats.size() == 2 and stats[0] is Dictionary and stats[1] is Dictionary:
		var me: Dictionary = stats[side]
		var op: Dictionary = stats[1 - side]
		if int(op.get("kd", 0)) > 0:
			out.append("%s chegou a ir à lona antes de reagir." % wn if m != "DEC" else "%s foi à lona no caminho e mesmo assim saiu com o braço erguido." % wn)
		elif int(op.get("sub_lock", 0)) > 0 and m != "FIN":
			out.append("%s teve a finalização encaixada e não conseguiu fechar." % ln)
		out.append_array(_numbers(w, b, wf, lf, me, op))
	return say(out)


static func _numbers(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, me: Dictionary, op: Dictionary) -> Array:
	var out: Array = []
	var wn := wf.short_name()
	var ln := lf.short_name()
	var land := int(me.get("sig_land", 0))
	var took := int(op.get("sig_land", 0))
	var ctrl := float(me.get("ctrl", 0.0))
	var octrl := float(op.get("ctrl", 0.0))
	var td := int(me.get("td", 0))
	var otd := int(op.get("td", 0))
	var otd_att := int(op.get("td_att", 0))
	if td >= 2 and ctrl >= 90.0:
		out.append("A diferença esteve no chão: %s e %s por cima." % [count(td, "queda", "quedas"), minutes(ctrl)])
	elif otd_att >= 5 and otd * 3 <= otd_att:
		out.append("%s tentou derrubar %d vezes e só conseguiu %d." % [ln, otd_att, otd] if otd > 0 else "%s tentou derrubar %d vezes e não conseguiu nenhuma." % [ln, otd_att])
	if land >= took + 12 and land >= 20:
		out.append("Nos golpes significativos, %d a %d para %s." % [land, took, wn])
	elif took > land + 8 and took >= 20:
		out.append("%s acertou mais, %d golpes a %d, e perdeu mesmo assim." % [ln, took, land])
	elif land >= 20 and out.is_empty():
		out.append("Os números mostram o equilíbrio: %d golpes significativos a %d." % [land, took])
	var legs := int(me.get("legs", 0))
	var body := int(me.get("body", 0))
	if legs >= 12 and legs * 3 >= land:
		out.append("Foram %d chutes na perna, e a movimentação de %s sumiu com eles." % [legs, ln])
	elif body >= 14 and body * 3 >= land:
		out.append("O trabalho no corpo, com %d golpes, tirou o fôlego de %s." % [body, ln])
	elif int(me.get("counters", 0)) >= 8:
		out.append("Boa parte saiu no contragolpe: %d vezes %s atacou e pagou por isso." % [int(me.counters), ln])
	if octrl >= 150.0 and otd >= 2 and String(b.result.get("method", "")) != "DEC":
		out.append("%s passou %s por cima e não transformou o controle em dano." % [ln, minutes(octrl)])
	return out.slice(0, 3)


static func minutes(s: float) -> String:
	if s < 60.0:
		return "%d segundos" % int(s)
	var m := int(s) / 60
	return "mais de %s" % count(m, "minuto", "minutos", false)


## O que estava em jogo antes: posição, sequência e favoritismo.
static func stakes(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var side := 0 if wf.id == b.a else 1
	var rw := int(b.result.get("ra" if side == 0 else "rb", -1))
	var rl := int(b.result.get("rb" if side == 0 else "ra", -1))
	var ev := w.event(b.event_id)
	var out: Array = []
	var run := Fase.run_before(lf)
	var where := String(CITY.get(ev.city, ev.city)) if ev != null and not ev.city in ["Cazaquistão", "Irlanda do Norte"] else ""
	if rl >= 0 and rl <= 15:
		out.append("%s chegou%s como %s%s." % [lf.short_name(), " a %s" % where if where != "" else "", rank_noun(lf, rl),
			" e com %s" % count(run, "vitória seguida", "vitórias seguidas") if run >= 3 else ""])
	elif run >= 4:
		out.append("%s chegou%s com %s." % [lf.short_name(), " a %s" % where if where != "" else "", count(run, "vitória seguida", "vitórias seguidas")])
	var edge := float(b.result.get("edge", 0.0)) * (1.0 if side == 0 else -1.0)
	if edge < -80.0:
		out.append(g(wf, "%s entrou como azar{ão|ona} nas casas de apostas.") % wf.short_name())
	elif rw > 15 or (rw < 0 and ev != null and ev.tier == 2):
		out.append("%s ainda buscava a primeira vitória sobre um nome do top 15." % wf.short_name() if rl >= 0 and rl <= 15 and wf.titles_won == 0 and _best_scalp(wf, b.id) > 15 else "")
	if (b.weigh.get("missed", []) as Array).has(lf.id):
		out.append("%s não tinha batido o peso na véspera." % lf.short_name())
	elif (b.weigh.get("missed", []) as Array).has(wf.id):
		out.append("%s não tinha batido o peso e deixou parte da bolsa na balança." % wf.short_name())
	if b.short_notice == wf.id:
		out.append("%s aceitou a luta de última hora." % wf.short_name())
	elif b.short_notice == lf.id:
		out.append("%s aceitou a luta de última hora." % lf.short_name())
	return say(out)


static func _best_scalp(f: Fighter, skip: int) -> int:
	var best := 99
	for h: Dictionary in f.history:
		if String(h.get("res", "")) == "V" and int(h.get("bout", -1)) != skip and int(h.get("opp_rank", -1)) >= 0:
			best = mini(best, int(h.opp_rank))
	return best


## Para o vencedor: cartel, sequência, ranking e o que vem agora.
static func ahead(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var side := 0 if wf.id == b.a else 1
	var was := int(b.result.get("ra" if side == 0 else "rb", -1))
	var now := w.rank_of(wf)
	var wn := wf.short_name()
	var out: Array = []
	var line := "%s vai a %s" % [wn, rec(wf)]
	if wf.streak >= 3:
		line += " e emenda a %s vitória seguida" % ordinal(wf.streak, true)
	elif Fase.run_before(wf) == 0 and int(wf.record.get("l", 0)) > 0 and wf.fights() > 4:
		line += " e volta a vencer"
	out.append(line + ".")
	if now == 0 and not (b.title and was != 0):
		if wf.title_defenses > 0 and b.title:
			out.append("É a %s defesa do cinturão." % ordinal(wf.title_defenses, true))
	elif now > 0 and now <= 30:
		if was < 0 or was > 30:
			out.append("Entra no ranking dos %s em %dº." % [division(wf), now])
		elif now < was:
			out.append("No ranking, sobe do %dº para o %dº lugar." % [was, now])
		else:
			out.append("No ranking, segue em %dº." % now)
	if now >= 1 and now <= 5:
		var champ := w.fighter(int(w.champions.get(wf.division, -1)))
		if champ != null and not w.is_user_fighter(champ):
			var cb := w.bout(champ.bout_id)
			if cb != null and cb.status == "marcada" and cb.title:
				var ch := w.fighter(cb.other(champ.id))
				if ch != null and ch.id != wf.id:
					out.append("O cinturão de %s já tem compromisso com %s, então a espera pode custar mais uma luta." % [champ.short_name(), ch.short_name()])
			elif now <= 2:
				out.append("Entre %s e o cinturão de %s, falta só o convite." % [wn, champ.short_name()])
			else:
				out.append("O cinturão está com %s, e a distância até a disputa ficou menor." % champ.short_name())
	return say(out)


## Para quem perdeu: o tamanho do prejuízo.
static func behind(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var ln := lf.short_name()
	var run := Fase.run_before(lf)
	var out: Array = []
	if run >= 4:
		out.append("%s perde uma sequência de %s e cai para %s." % [ln, count(run, "vitória", "vitórias"), rec(lf)])
	elif int(lf.record.get("l", 0)) == 1 and lf.fights() >= 6:
		out.append(g(lf, "%s perde a invencibilidade: agora são %s.") % [ln, rec(lf)])
	elif lf.streak <= -2:
		out.append("Para %s é a %s derrota seguida, e o cartel vai a %s." % [ln, ordinal(-lf.streak, true), rec(lf)])
	else:
		out.append("%s cai para %s." % [ln, rec(lf)])
	if String(b.result.get("method", "")) in ["KO", "TKO"]:
		var kos := Fase.ko_losses(lf)
		if kos >= 3:
			out.append("É o %s nocaute sofrido na carreira." % ordinal(kos, false))
		if lf.suspension >= 6:
			out.append("A comissão pede pelo menos %s longe do contato." % count(lf.suspension, "semana", "semanas"))
	if Fase.kind(lf) in ["ma_fase", "desgaste"] and int(Fase.of(lf).get("s", -1)) >= w.week - 1:
		out.append(Fase.why(w, lf))
	if w.age_of(lf) >= 38 and lf.streak <= -2:
		out.append("Aos %d anos, a palavra aposentadoria já não é só dos outros." % w.age_of(lf))
	return say(out)


## Como cada rivalidade começou (o motivo guardado em `Rivalry`).
const FEUD := {
	"briga na coletiva": "A coletiva acabou com a segurança entre os dois e uma mesa virada.",
	"provocação na coletiva": "Começou na coletiva: uma piada, uma resposta atravessada, e ninguém mais riu.",
	"pediu o cinturão": "Um pediu o cinturão no microfone. O outro ouviu e não gostou.",
	"chamou na entrevista": "O convite foi feito no microfone, com a arena cheia e o nome completo.",
	"pediu revanche": "Um quer a revanche. O outro diz que já ganhou essa luta uma vez.",
	"reclamou dos juízes": "Os cartões da última luta nunca foram aceitos por um dos lados.",
	"cobrou a disputa em público": "A cobrança pelo cinturão foi feita em público, e a resposta também.",
	"cobrou a luta em público": "A cobrança foi feita em público, e a resposta também.",
	"provocação nas redes": "Começou com um post e já passou de cem respostas.",
	"troca de farpas nas redes": "As farpas nas redes viraram rotina, uma por dia.",
	"briga no hotel": "Os dois se encontraram no saguão do hotel do evento. Foi preciso separar.",
	"pediu a luta nas redes": "O pedido de luta foi feito nas redes, sem rodeio e com foto.",
	"provocação na balança": "Na balança, a testa encostou antes da hora.",
	"derrota do companheiro de equipe": "É assunto de academia: um derrubou o companheiro de treino do outro.",
}


## O que já houve entre os dois.
static func between(w: GameWorld, fa: Fighter, fb: Fighter, skip_bout: int = -1) -> String:
	var met: Array = []
	for h: Dictionary in PastFights.of(w, fa) + fa.history:
		if int(h.get("opp", -1)) == fb.id and (skip_bout < 0 or int(h.get("bout", -1)) != skip_bout):
			met.append(h)
	if met.is_empty():
		var e := Rivalry.entry(w, fa.id, fb.id)
		var why := String(e.get("why", "")) if not e.is_empty() else ""
		return I18n.t(String(FEUD[why])) if skip_bout < 0 and FEUD.has(why) and Rivalry.heat(w, fa, fb) >= 20.0 else ""
	var last: Dictionary = met.back()
	var won := String(last.get("res", ""))
	var who := fa if won == "V" else (fb if won == "D" else null)
	var how := _method_noun(String(last.get("method", "")))
	var when := ago(w, int(last.get("week", w.week)))
	if met.size() == 1:
		var line := g(fa, "{Eles|Elas} já se enfrentaram uma vez, %s: %s." if skip_bout < 0 else "{Os dois|As duas} já tinham se encontrado uma vez, %s: %s.")
		var end := I18n.t("%s venceu por %s") % [who.short_name(), I18n.t(how)] if who != null else I18n.t("deu empate")
		return I18n.t(line) % [when, end]
	var t := [0, 0]
	for h2: Dictionary in met:
		t[0] += int(String(h2.res) == "V")
		t[1] += int(String(h2.res) == "D")
	var score := "%d a %d" % [maxi(t[0], t[1]), mini(t[0], t[1])]
	var lead := "empatado em %s" % score if t[0] == t[1] else "%s para %s" % [score, (fa if t[0] > t[1] else fb).short_name()]
	return "É um capítulo a mais de uma história com %s: %s. Na última, %s, %s." % [count(met.size(), "luta", "lutas"), lead, when, "%s venceu por %s" % [who.short_name(), how] if who != null else "deu empate"]


static func quote(text: String, who: String, where: String) -> String:
	return "“%s” — %s, %s." % [text.trim_suffix("."), who, where] if text != "" else ""


# --- As falas ---------------------------------------------------------------------------------

const BEFORE := {
	"provoca": ["Vou fazer %s se arrepender de ter assinado.", "Já vi o jogo de %s. Não me assustou nada.", "%s vai descobrir a diferença entre falar e lutar.", "%s treina bem. Pena que ninguém luta contra o saco de pancada.", "Se %s quiser desistir, ainda dá tempo de inventar uma lesão."],
	"bolsa": ["Vencer %s muda a minha próxima negociação. É nisso que eu penso.", "É a luta certa, na hora certa. %s tem o que eu quero.", "Não é pessoal com %s. É o meu aluguel dos próximos dez anos.", "Li o contrato três vezes. Vencer %s vale cada cláusula."],
	"grupo": ["Minha equipe acordou às cinco comigo todo dia. Não vou deixar %s estragar isso.", "Tenho respeito por %s. Só não tenho medo.", "Prometi para a minha filha que volto inteir{o|a}. %s vai ter que lidar com isso.", "Do outro lado também tem uma família torcendo. Na hora eu esqueço, depois eu lembro."],
	"torcida": ["Quem comprar ingresso vai lembrar dessa noite. %s também.", "Prometo barulho. Com %s do outro lado, não tem luta chata.", "Já escolhi a música, a roupa e o final. Falta combinar com %s.", "Quem piscar perde. Avisem %s também."],
	"tecnica": ["%s repete um movimento toda vez que cansa. Eu espero por ele.", "A luta com %s se decide em quem controla o centro. O resto é consequência.", "Contei quantas vezes %s baixa a mão direita. É um número alto.", "O plano cabe num guardanapo. Executar contra %s é que dá trabalho."],
	"desafio": ["Pedi essa luta. Queria %s no melhor dia.", "Com %s não tem estudo. É andar para a frente.", "Me ofereceram outro nome. Eu quis %s.", "Se for para ser difícil, que seja com %s."],
	"reserva": ["Treinei. Agora é entrar e fazer.", "Deixo o papo para depois. %s sabe o que vem.", "É uma luta. Vou lutar.", "%s é bom. Eu também."],
}
const RISING := {
	"provoca": ["Falaram que era cedo. Quero ver quem repete isso na minha frente.", "O topo da categoria já sabe meu nome. E não gosta dele.", "Deixa falarem. Eu anoto os nomes.", "A fila é longa e está com medo.", "Eu não corto caminho. Eu passo por cima."],
	"bolsa": ["Estou lutando para não ter que lutar para sempre.", "Cada vitória é um zero a mais no contrato. Eu sei contar.", "Minha mãe não trabalha mais. O resto é bônus.", "O telefone toca mais. As contas também são maiores.", "Quero lutar três vezes no ano. Corpo é que nem carro, desvaloriza parado."],
	"grupo": ["Eu dividia a cama com dois irmãos. Hoje a academia inteira viaja comigo.", "Quem me vê ganhar não vê quem me levantou nas segundas-feiras.", "Tem um garoto de quinze anos na academia que me derruba. Ninguém fala dele ainda.", "Meu pai via as lutas no bar. Hoje o bar vê as minhas.", "Minha equipe riu quando eu disse que queria ser campe{ão|ã}. Riu e segurou a manopla."],
	"torcida": ["Quero que a pessoa largue o celular quando eu entrar.", "Se a arena não levantar, eu não fiz direito.", "Eu ouço cada um lá de dentro. Principalmente os que torcem contra.", "Vencer eu já sei. Agora quero que vocês voltem para casa roucos.", "Na rua me pedem para fazer a cara da encarada. Eu faço."],
	"tecnica": ["Assisto às minhas vitórias procurando o que deu errado. Sempre acho.", "Não mudei o golpe. Mudei a hora de soltar.", "O adversário erra porque eu deixei uma porta aberta. A porta era de propósito.", "Tiro uma coisa do jogo a cada camp. Está ficando simples.", "Ninguém vence por instinto quinze minutos seguidos."],
	"desafio": ["Me deem alguém melhor do que o último. É só isso que eu peço.", "Prefiro uma luta difícil agora a cinco fáceis no ano que vem.", "Perguntem lá em cima quem quer. Eu espero sentad{o|a}.", "Lutei com febre, com costela trincada e sem camp. Agora imagina inteir{o|a}.", "Se tiver uma vaga amanhã, eu viajo hoje."],
	"reserva": ["Não gosto de falar de mim. Vejam as lutas.", "Ainda não fiz nada. Pergunta de novo quando eu tiver o cinturão.", "Está indo.", "Eu treino, eu luto, eu volto para casa. É isso.", "Prefiro que perguntem depois do cinturão."],
}
const FALLING := {
	"provoca": ["Já me enterraram três vezes. Continuo aqui, incomodando.", "Os mesmos que riem hoje vão pedir foto depois.", "Festejem. Eu guardo a foto de cada um.", "Perdi a luta, não perdi a memória."],
	"bolsa": ["Ninguém liga quando você perde. O telefone fica mudo.", "Sei o que uma derrota custa. Está no extrato.", "Quando você ganha, todo mundo é sócio. Quando perde, a conta vem no seu nome."],
	"grupo": ["Peço desculpa para a minha equipe. Eles fizeram a parte deles.", "Meus filhos perguntaram se eu ia parar. Ainda não sei responder.", "Meu treinador ligou no dia seguinte e perguntou do almoço. Nem falou da luta. Eu precisava disso."],
	"torcida": ["Obrigado a quem ficou. Agora eu sei quem é quem.", "Vou voltar a fazer vocês gritarem. Me deem um tempo.", "Um menino me pediu autógrafo no aeroporto, voltando da derrota. Assinei e fui chorar no banheiro."],
	"tecnica": ["O erro está no vídeo e é meu. Dá para corrigir.", "Meu tempo de reação mudou. O treino precisa mudar junto.", "Perdi no segundo minuto. O resto foi consequência."],
	"desafio": ["Não vou escolher adversário para sair dessa. Quero sair lutando.", "Cair faz parte. Ficar no chão, não.", "Já estive pior e com menos dinheiro."],
	"reserva": ["Prefiro não falar disso.", "Estou trabalhando. É o que dá para dizer.", "Aconteceu. Segunda-feira eu treino."],
}
## A fala de quem virou a chave (ou perdeu a mão), pela fase da carreira.
const TURN := {
	"salto": ["Eu fazia tudo rápido demais. Aprendi a esperar um segundo.", "Parei de treinar o que eu já sabia. Doeu no ego e resolveu.", "Continuo com os mesmos golpes. Agora eu sei para que serve cada um.", "Troquei uma hora de saco por uma hora de vídeo. Foi a melhor troca que eu fiz.", "Antes eu entrava para não perder. Hoje eu entro para fazer o que treinei."],
	"voando": ["Estou vendo os golpes antes de eles saírem. Não quero mexer em nada.", "Durmo bem, treino bem e bato melhor ainda. Deixa assim.", "Quando está assim, a gente luta de novo no mês seguinte se deixarem.", "Meu córner tem falado pouco. É bom sinal.", "Não é sorte. Sorte não acorda às cinco."],
	"renasceu": ["Eu já tinha até comprado o terreno da aposentadoria. Está lá, esperando.", "Achavam que eu vinha buscar o último cheque. Vim buscar o cinturão.", "Cortei metade do treino e dobrei o descanso. Devia ter feito isso há cinco anos.", "O corpo reclama, só que agora reclama depois da luta.", "Me chamaram de escada para os mais novos. Escada também sobe."],
	"ma_fase": ["Assisti à luta uma vez só. Ainda não consegui a segunda.", "No treino eu estou bem. O problema é quando a porta fecha.", "Todo mundo tem um conselho. Eu precisava de um treino bom.", "Troquei de rotina, de corredor, de música. Falta trocar o resultado.", "Ninguém desaprende a lutar. Mas dá para esquecer por um tempo."],
	"acomodou": ["Trabalhei a vida inteira para ter isso. Posso aproveitar um mês, não posso?", "Falam da minha barriga. Falem do meu cartel.", "O treino está em dia. Mais ou menos.", "Dormir até as oito não me fez perder nenhuma luta. Ainda.", "Pergunte para quem está atrás de mim se eu parei."],
	"estagnou": ["Faço o que me trouxe até aqui. Talvez seja esse o problema.", "Meus rivais têm vídeo de tudo o que eu sei fazer.", "Não sei se é teto. Sei que faz tempo que ninguém se surpreende comigo.", "Meu treinador quer mudar tudo. Eu quero mudar metade.", "Já tentei coisa nova na luta. Levei um cruzado e voltei para o básico."],
	"desgaste": ["De manhã eu demoro dez minutos para levantar da cama. Depois passa.", "O médico pediu exames a cada luta. Eu faço todos.", "Eu vejo o golpe vindo. Antes eu também saía da frente.", "Sinto cada camp no joelho esquerdo. O direito eu nem comento.", "Em casa já me pediram para parar. Eu pedi mais uma."],
	"cabeca": ["Tem coisa em casa que nenhum treino resolve.", "Treino com o celular do lado do tatame. Não devia.", "Prefiro não falar. Mas não está fácil.", "Quando a luta começa eu esqueço de tudo. O problema são as outras vinte e três horas.", "Minha equipe sabe o que está acontecendo. É o bastante."],
}
const GOODBYE := {
	"provoca": ["Não vou sentir falta de vocês. Vou sentir falta de bater.", "Saio com menos amigos do que rivais. Está ótimo.", "Podem respirar. Eu parei."],
	"bolsa": ["O esporte me deu uma casa e me levou os joelhos. Foi um bom negócio.", "Entrei devendo aluguel e saio dono do prédio. Doeu, mas foi bom."],
	"grupo": ["Entrei por causa da minha família e saio por causa dela.", "Vou ensinar. Alguém me ensinou."],
	"torcida": ["Vou sentir falta do corredor. Aqueles vinte segundos antes de a música começar.", "Se vocês gritarem meu nome num bar, eu apareço."],
	"tecnica": ["Entendi o jogo quando o corpo já não obedecia. É sempre assim.", "Assinei minha última planilha de treino hoje de manhã. Estava errada."],
	"desafio": ["Nunca recusei uma luta. Podem escrever isso.", "Lutei com quem mandaram, onde mandaram. Durmo tranquil{o|a}."],
	"reserva": ["Acabou. Fui feliz aqui dentro.", "Não sei fazer discurso. Obrigado."],
}


static func line(w: GameWorld, f: Fighter, table: Dictionary, salt: Variant, name: String = "") -> String:
	var t := g(f, fresh(w, [f.id, salt], table.get(Persona.voice(f), table["reserva"])))
	return t % name if t.contains("%s") else t


## O treinador conta o que vê todo dia (só quem tem nome na comissão).
const COACH_UP := ["Eu mando parar e {ele|ela} pergunta quanto falta. É o tipo de problema que eu quero.", "Já treinei gente mais forte. Mais teimosa, nunca.",
	"Quando {ele|ela} acerta a distância, a luta acaba. Falta aprender a ter paciência.", "O que {ele|ela} faz na luta é metade do que faz aqui. A outra metade vem.",
	"No primeiro dia {ele|ela} apanhou de todo mundo. No segundo, chegou antes de mim.", "Eu não ensinei esse golpe. Só parei de proibir.",
	"{Ele|Ela} escuta. Você não imagina como isso é raro nesta profissão.", "Tem dia que preciso esconder as luvas para {ele|ela} descansar.",
	"O corpo aguenta seis rounds. A cabeça ainda quer resolver no primeiro."]


static func coach(w: GameWorld, f: Fighter) -> String:
	var who := Vida.head_coach(w, w.team(f.team_id))
	return quote(g(f, fresh(w, [f.id, "coach"], COACH_UP)), who, "que comanda os treinos") if who != "" else ""


# --- Frases curtas para o plantão ---------------------------------------------------------------

## A segunda frase das notas de resultado: o porquê e o que muda.
static func wire(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var side := 0 if wf.id == b.a else 1
	var stats: Array = b.result.stats if b.result.get("stats") is Array else []
	var how: Array = []
	if stats.size() == 2 and stats[0] is Dictionary and stats[1] is Dictionary:
		how = _numbers(w, b, wf, lf, stats[side], stats[1 - side])
	var after := ""
	if wf.streak >= 3:
		after = "São %s seguidas de %s." % [count(wf.streak, "vitória", "vitórias"), wf.short_name()]
	elif Fase.run_before(lf) >= 4:
		after = "Acaba uma sequência de %s de %s." % [count(Fase.run_before(lf), "vitória", "vitórias"), lf.short_name()]
	elif lf.streak <= -3:
		after = "É a %s derrota seguida de %s." % [ordinal(-lf.streak, true), lf.short_name()]
	return say([how[0] if not how.is_empty() else "", after])
