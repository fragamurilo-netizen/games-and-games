class_name Combate
extends RefCounted
## Combate: o site de MMA dentro do jogo. Toda semana sai uma edição com as matérias (o grande
## resultado da semana, a prévia da luta que vem, o perfil de quem está em alta, uma promessa, a
## despedida de quem se aposentou, a retrospectiva do ano) e os bastidores (curiosidades tiradas
## dos números e fofocas leves pelo jeito de cada um). Ranking peso por peso, listas, promessas e
## aposentados são lidos do mundo na hora. Sorteio próprio (semente + semana), para não mexer no
## resto do mundo.
##
## w.site = {"ed": [{"wk", "a": [matéria], "g": [bastidor]}], "p4p": {"m": [ids], "f": [ids]},
##           "p4p0": {...}, "seen": {"perfil": {"id": semana}, "promessa": {...}}, "vis": [[id, tipo]],
##           "last": semana da última edição}
## matéria = {"k": tipo, "t": título, "l": linha fina, "p": [parágrafos], "f": [ids], "s": peso, "wk"}
## bastidor = {"k": "fato|fofoca|enquete", "t": texto, "f": [ids]}

## Edições guardadas no save.
const KEEP := 12
## Matérias por edição.
const PER_EDITION := 4
const KIND_NAMES := {"resultado": "Resultado", "previa": "Prévia", "perfil": "Perfil", "promessa": "Promessa",
	"adeus": "Aposentadoria", "ano": "Retrospectiva", "memoria": "Memória", "rivalidade": "Rivalidade", "invicto": "Sequência", "vida": "Vida", "noite": "A noite", "coluna": "Coluna"}


static func _rng(w: GameWorld, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "combate", salt])
	return r


static func editions(w: GameWorld) -> Array:
	return w.site.get("ed", [])


## A edição desta semana (gera na hora em save antigo ou carreira nova).
static func latest(w: GameWorld) -> Dictionary:
	ensure(w)
	var ed := editions(w)
	return ed.back() if not ed.is_empty() else {}


static func ensure(w: GameWorld) -> void:
	var ed := editions(w)
	if ed.is_empty() or int((ed.back() as Dictionary).get("wk", -1)) != w.week:
		week(w)


## Todas as matérias guardadas, da mais nova para a mais antiga.
static func articles(w: GameWorld) -> Array:
	var out: Array = []
	var ed := editions(w)
	for i in range(ed.size() - 1, -1, -1):
		for a: Dictionary in (ed[i] as Dictionary).get("a", []):
			out.append(a)
	return out


static func kind_name(k: String) -> String:
	return String(KIND_NAMES.get(k, "Notícia"))


# --- A edição da semana ----------------------------------------------------------------------

## Fecha a edição da semana (chamado no fim de `Career.advance_week`).
static func week(w: GameWorld) -> void:
	var ed: Array = editions(w).filter(func(e: Dictionary) -> bool: return int(e.get("wk", -1)) != w.week)
	# O noticiário da semana (resultados de todas as noites, lutas anunciadas, ranking, fora do UFC).
	if int(w.site.get("wire", -1)) != w.week:
		w.site["wire"] = w.week
		Noticiario.week(w)
	var lst: Array = []
	for a: Variant in [_year_review(w), _recap(w), _preview(w), _farewell(w), _profile(w), _prospect(w), _memory(w), _rivalry(w), _streak(w), _life(w), Noticiario.night_article(w), Noticiario.column(w)]:
		if a != null:
			(a as Dictionary)["wk"] = w.week
			lst.append(a)
	lst.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["s"]) > float(y["s"]))
	lst = lst.slice(0, PER_EDITION)
	# Só marca como visto quem entrou de fato na edição.
	var seen: Dictionary = w.site.get("seen", {})
	for a: Dictionary in lst:
		if String(a["k"]) in ["perfil", "promessa", "rivalidade", "invicto"] and not (a["f"] as Array).is_empty():
			var m: Dictionary = seen.get(String(a["k"]), {})
			m[str(int(a["f"][0]))] = w.week
			seen[String(a["k"])] = m
	w.site["seen"] = seen
	ed.append({"wk": w.week, "a": lst, "g": _gossip(w)})
	w.site["ed"] = ed.slice(maxi(0, ed.size() - KEEP))
	w.site["vis"] = []
	w.site["life"] = []
	w.site["last"] = w.week
	# A seta do peso por peso compara com o mês passado.
	if w.week % 4 == 0 or not w.site.has("p4p0"):
		w.site["p4p0"] = w.site.get("p4p", {})
	w.site["p4p"] = {"m": p4p(w, false).map(func(f: Fighter) -> int: return f.id), "f": p4p(w, true).map(func(f: Fighter) -> int: return f.id)}


static func _was_seen(w: GameWorld, kind: String, fid: int, weeks: int) -> bool:
	var m: Dictionary = (w.site.get("seen", {}) as Dictionary).get(kind, {})
	return m.has(str(fid)) and w.week - int(m[str(fid)]) < weeks


static func _art(kind: String, score: float, title: String, lede: String, paras: Array, ids: Array) -> Dictionary:
	return {"k": kind, "s": snappedf(score, 0.1), "t": title, "l": lede, "p": paras.filter(func(p: String) -> bool: return p != ""), "f": ids}


## Notável o bastante para sair no site.
static func _notable(w: GameWorld, f: Fighter) -> bool:
	return f.is_pro() and (w.rank_of(f) >= 0 or f.popularity >= 30.0 or w.is_user_fighter(f) or w.is_followed(f))


# --- Resultado da semana -----------------------------------------------------------------------

const WIN_LINES := {"KO": "%s venceu %s por nocaute.", "TKO": "%s venceu %s por nocaute.", "FIN": "%s venceu %s por finalização.", "DEC": "%s venceu %s na decisão."}
const QUOTE_WIN := {
	"falastrao": ["\"Eu avisei que ia acontecer e agora quero o cinturão\", disparou %s.", "\"Mais um que falou demais e foi dormir cedo\", provocou %s.", "\"Coloquem o campeão na minha frente, chega de aquecimento\", cobrou %s."],
	"humilde": ["\"Respeito total ao adversário, foi uma honra dividir o octógono\", disse %s.", "\"Ainda tenho muito a aprender, mas hoje deu certo\", disse %s.", "\"Agradeço a quem acordou cedo para ver a luta\", disse %s."],
	"frio": ["\"Fiz o que treinei, nada além disso\", resumiu %s.", "\"Era o plano. Segunda-feira estou no treino\", resumiu %s."],
	"guerreiro": ["\"Podem marcar a próxima, eu luto com qualquer um\", avisou %s.", "\"Apanhei, bati, é isso que eu amo\", disse %s, ainda sangrando."],
	"mercenario": ["\"Agora é sentar e conversar sobre uma bolsa à altura\", disse %s.", "\"Meu empresário já pode atender o telefone\", brincou %s."],
	"nervoso": ["\"Confesso que a mão tremia na entrada, mas deu tudo certo\", contou %s.", "\"Não dormi a semana inteira, agora vou dormir dois dias\", contou %s."],
	"disciplinado": ["\"Foram meses acordando cedo e o resultado veio\", disse %s.", "\"A dieta foi dura, mas cada grama valeu\", disse %s."],
	"preguicoso": ["\"Nem treinei tanto assim e olha no que deu\", brincou %s.", "\"Agora é churrasco, depois a gente pensa em treino\", brincou %s."],
	"encrenqueiro": ["\"Falei que ia bater e bati. Quem mais quer?\", gritou %s, ainda no octógono.", "\"Ele me desrespeitou na coletiva e pagou caro\", disparou %s."],
	"showman": ["\"Vocês vieram para ver espetáculo e eu entreguei\", disse %s, para a plateia.", "\"Esse nocaute vai rodar a internet a semana toda\", disse %s."],
	"": ["\"Essa vitória é da minha equipe e da minha família\", disse %s.", "\"Trabalhamos muito para essa noite\", disse %s.", "\"Agora é descansar e voltar mais forte\", disse %s."],
}


const QUOTE_CHAMP := {
	"falastrao": ["\"Quem é o próximo? Esse cinturão não sai daqui\", disparou %s.", "\"Eu disse que era o dono da categoria. Agora é oficial\", disparou %s."],
	"humilde": ["\"O cinturão é de todo mundo que treinou comigo\", disse %s.", "\"Vou levar o cinturão para a academia onde comecei\", disse %s."],
	"frio": ["\"Ainda tem muito trabalho pela frente\", resumiu %s.", "\"Cinturão é responsabilidade. Amanhã volto a treinar\", resumiu %s."],
	"guerreiro": ["\"Tragam o próximo, campeão luta com todo mundo\", avisou %s.", "\"Quero defender em três meses, contra quem for\", avisou %s."],
	"showman": ["\"Agora o show tem cinturão\", disse %s, desfilando com ele pelo octógono."],
	"encrenqueiro": ["\"Quem duvidou de mim pode vir buscar\", provocou %s, de cinturão no ombro."],
	"mercenario": ["\"Cinturão bonito. Agora a bolsa tem que ser de campeão\", disse %s."],
	"": ["\"Esse cinturão é da minha equipe e da minha família\", disse %s.", "\"Sonhei com isso a vida inteira\", disse %s, chorando."],
}


static func _trait(f: Fighter) -> String:
	for t: String in ["falastrao", "encrenqueiro", "showman", "humilde", "frio", "guerreiro", "mercenario", "nervoso", "disciplinado", "preguicoso"]:
		if Persona.has(f, t):
			return t
	return ""


static func _recap(w: GameWorld) -> Variant:
	var best: Bout = null
	var best_s := 0.0
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "feita" or int(b.result.get("winner_id", -1)) < 0:
				continue
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			if fa == null or fb == null:
				continue
			var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
			if ev.tier < 2 and not b.title and not mine:
				continue
			var s := 40.0 + (60.0 if b.title else 0.0) + (10.0 if b.main_event else 0.0) + (25.0 if mine else 0.0)
			var ra := int(b.result.get("ra", w.rank_of(fa)))
			var rb := int(b.result.get("rb", w.rank_of(fb)))
			for r: int in [ra, rb]:
				if r >= 0:
					s += maxf(0.0, 16.0 - r) * 1.5
			var win := int(b.result["winner_id"])
			var edge := float(b.result.get("edge", 0.0)) * (1.0 if win == b.a else -1.0)
			if edge < -80.0:
				s += minf(40.0, (-edge - 60.0) / 3.0)
			if String(b.result.get("method", "")) != "DEC" and int(b.result.get("round", 3)) == 1:
				s += 15.0
			if s > best_s:
				best_s = s
				best = b
	if best == null:
		return null
	var b := best
	var win_id := int(b.result["winner_id"])
	var wf := w.fighter(win_id)
	var lf := w.fighter(b.other(win_id))
	var method := String(b.result.get("method", "DEC"))
	var ra := int(b.result.get("ra", -1))
	var rb := int(b.result.get("rb", -1))
	var lost_belt := b.title and ((ra == 0 and lf.id == b.a) or (rb == 0 and lf.id == b.b))
	var edge := float(b.result.get("edge", 0.0)) * (1.0 if win_id == b.a else -1.0)
	var upset := edge < -80.0
	var title := ""
	var defended := b.title and ((ra == 0 and wf.id == b.a) or (rb == 0 and wf.id == b.b))
	if lost_belt:
		title = ("Nova campeã: %s tira o cinturão de %s" if wf.is_female() else "Novo campeão: %s tira o cinturão de %s") % [wf.display_name(), lf.display_name()]
	elif defended:
		title = "%s defende o cinturão contra %s" % [wf.display_name(), lf.display_name()]
	elif b.title and w.rank_of(wf) == 0:
		title = ("%s é a nova campeã" if wf.is_female() else "%s é o novo campeão") % wf.display_name()
	elif upset:
		title = "Zebra: %s derruba %s" % [wf.display_name(), lf.display_name()]
	else:
		title = {"KO": "%s nocauteia %s", "TKO": "%s nocauteia %s", "FIN": "%s finaliza %s"}.get(method, "%s vence %s na decisão") % [wf.display_name(), lf.display_name()]
	var lede := String(WIN_LINES.get(method, WIN_LINES["DEC"])) % [wf.display_name(), lf.display_name()]
	if method != "DEC":
		lede = _then(lede, "Acabou no %dº round, aos %s." % [int(b.result.get("round", 1)), Fmt.elapsed(float(b.result.get("time", 0.0)))])
	else:
		var cards := _cards(b)
		if cards != "":
			lede = _then(lede, "Os juízes marcaram %s." % cards)
	var paras: Array = []
	if method != "DEC" and _behind_on_all_cards(b, 0 if win_id == b.a else 1):
		paras.append("Antes do desfecho, %s estava atrás nos três cartões." % wf.short_name())
	var p1 := "Com a vitória, %s chega a %s." % [wf.short_name(), wf.record_text()]
	if wf.streak >= 3:
		p1 = _then(p1, "São %s seguidas." % Fmt.plural(wf.streak, "vitória", "vitórias"))
	paras.append(p1)
	var corner := Vida.corner_line(w, wf)
	if corner != "":
		paras.append(corner)
	if lost_belt:
		paras.append("%s perde o cinturão e cai para %s." % [lf.short_name(), lf.record_text()])
	elif defended and wf.title_defenses > 0:
		paras.append("Foi a primeira defesa do cinturão." if wf.title_defenses == 1 else "No total, já são %s." % Fmt.plural(wf.title_defenses, "defesa do cinturão", "defesas do cinturão"))
		paras.append("%s cai para %s." % [lf.short_name(), lf.record_text()])
	else:
		if upset:
			paras.append("Pouca gente apostava nisso: as apostas favoreciam %s." % lf.short_name())
		if w.rank_of(wf) > 0:
			paras.append("No ranking, %s aparece agora em #%d." % [wf.short_name(), w.rank_of(wf)])
		paras.append("%s cai para %s." % [lf.short_name(), lf.record_text()])
	var quotes: Dictionary = QUOTE_CHAMP if b.title and w.rank_of(wf) == 0 else QUOTE_WIN
	paras.append(_quote(quotes, _trait(wf), hash([b.id, "fala"])) % wf.short_name())
	var ev := w.event(b.event_id)
	var s := best_s + (20.0 if lost_belt else 0.0)
	var art := _art("resultado", s, title, lede, paras, [wf.id, lf.id])
	if ev != null:
		art["ev"] = ev.name
	return art


## Duas frases num parágrafo (cada uma traduz sozinha).
static func _then(a: String, b: String) -> String:
	return a + " " + b


static func _behind_on_all_cards(b: Bout, side: int) -> bool:
	var cards: Array = b.result.get("rcards", [])
	if cards.size() != 3:
		return false
	for card: Array in cards:
		var margin := 0
		for score: Array in card:
			margin += int(score[side]) - int(score[1 - side])
		if margin >= 0:
			return false
	return true


## Cartões dos juízes: "29-28, 29-28, 28-29".
static func _cards(b: Bout) -> String:
	var parts: Array = []
	for c: Variant in b.result.get("cards", []):
		if c is Array and (c as Array).size() >= 2:
			parts.append("%d-%d" % [int(c[0]), int(c[1])])
	return ", ".join(parts)


# --- Prévia da luta grande da semana -----------------------------------------------------------

const PICK_LINES := {"KO": "O palpite do Combate: %s por nocaute.", "FIN": "O palpite do Combate: %s por finalização.", "DEC": "O palpite do Combate: %s na decisão."}


## A luta mais esperada da semana que começa (liga principal: cinturão ou luta principal).
## `wk` escolhe outra semana (o gancho do fim da sessão olha a seguinte).
static func big_bout(w: GameWorld, wk: int = -1) -> Bout:
	var best: Bout = null
	var best_s := 0.0
	for ev: FightEvent in Calendar.events_in_week(w, w.week if wk < 0 else wk):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada":
				continue
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			if fa == null or fb == null:
				continue
			var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
			if ev.tier < 2 and not mine:
				continue
			var s := 30.0 + (60.0 if b.title else 0.0) + (20.0 if b.main_event else 0.0) + (25.0 if mine else 0.0) + Rivalry.heat(w, fa, fb) * 0.4
			for f: Fighter in [fa, fb]:
				var r := w.rank_of(f)
				if r >= 0:
					s += maxf(0.0, 16.0 - r)
			if s > best_s:
				best_s = s
				best = b
	return best


## A manchete que o Combate deve dar na semana que vem (a prévia da luta mais esperada), ou "".
static func teaser(w: GameWorld) -> String:
	for wk in [w.week + 1, w.week + 2]:
		var b := big_bout(w, wk)
		if b == null:
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		return ("%s × %s vale o cinturão" if b.title else "%s × %s: o que esperar da luta") % [fa.display_name(), fb.display_name()]
	return ""


## Chance (0 a 1) de `a` vencer `b` pelo que o público enxerga: rating e nível.
static func odds(fa: Fighter, fb: Fighter) -> float:
	var d := (fa.rating - fb.rating) + (fa.level() - fb.level()) * 6.0
	return clampf(1.0 / (1.0 + pow(10.0, -d / 400.0)), 0.08, 0.92)


static func _preview(w: GameWorld) -> Variant:
	var b := big_bout(w)
	if b == null:
		return null
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var ev := w.event(b.event_id)
	var evn := ev.name if ev != null else ""
	var title := ("%s × %s vale o cinturão" if b.title else "%s × %s: o que esperar da luta") % [fa.display_name(), fb.display_name()]
	var lede := ("O cinturão está em jogo no %s." % evn) if b.title else ("%s e %s fazem a luta principal do %s." % [fa.short_name(), fb.short_name(), evn] if b.main_event else "%s e %s se enfrentam no %s." % [fa.short_name(), fb.short_name(), evn])
	var paras: Array = []
	paras.append("%s chega com cartel de %s; %s, com %s." % [fa.short_name(), fa.record_text(), fb.short_name(), fb.record_text()])
	paras.append("No papel, é %s contra %s." % [Archetype.noun_of(Archetype.of(fa)), Archetype.noun_of(Archetype.of(fb))])
	var dr := fa.reach_cm - fb.reach_cm
	if absi(dr) >= 8:
		paras.append("%s leva vantagem de %d cm na envergadura." % [(fa if dr > 0 else fb).short_name(), absi(dr)])
	var h2h := Rivalry.h2h_text(fa, fb.id)
	if h2h != "":
		paras.append("Eles já se enfrentaram: %s para %s." % [h2h, fa.short_name()])
	elif Rivalry.heat(w, fa, fb) >= 20.0:
		paras.append("A rivalidade entre os dois esquentou nas últimas semanas.")
	var p := odds(fa, fb)
	var fav := fa if p >= 0.5 else fb
	if absf(p - 0.5) < 0.07:
		paras.append("As apostas estão divididas.")
	else:
		paras.append("As apostas favorecem %s." % fav.short_name())
	paras.append(String(PICK_LINES[_pick_method(fav)]) % fav.short_name())
	var tag := Vida.event_tag(ev)
	if tag != "":
		paras.insert(0, "É %s." % tag)
	var pd := Vida.pundit(w)
	if pd != null and pd.id != fa.id and pd.id != fb.id:
		var pr := _rng(w, "comentarista")
		var pick := fa if pr.randf() < p else fb
		var who := ("ex-campe%s e comentarista" % ("ã" if pd.is_female() else "ão")) if pd.titles_won > 0 else "comentarista"
		paras.append("Para %s, %s, quem leva é %s." % [pd.display_name(), who, pick.short_name()])
	var s := 45.0 + (50.0 if b.title else 0.0) + (15.0 if b.main_event else 0.0) + ((25.0 if w.is_user_fighter(fa) or w.is_user_fighter(fb) else 0.0))
	var art := _art("previa", s, title, lede, paras, [fa.id, fb.id])
	art["ev"] = evn
	art["poll"] = int(round(odds(fa, fb) * 100.0))
	return art


## Como o favorito costuma vencer: pelo estilo que a ficha mostra.
static func _pick_method(f: Fighter) -> String:
	var st := f.avg(["maos", "chutes", "potencia"])
	var gr := f.avg(["finalizacao", "por_baixo"])
	if f.a("potencia") >= 72.0 and st >= gr:
		return "KO"
	if gr >= st + 6.0:
		return "FIN"
	return "DEC"


# --- Perfil de quem está em alta ---------------------------------------------------------------

const QUOTE_PROFILE := {
	"falastrao": ["\"Não existe ninguém nessa categoria que me pare\", garante %s.", "\"O campeão sabe que eu sou o pesadelo dele\", diz %s."],
	"humilde": ["\"Cada luta é uma prova nova e eu chego sempre para aprender\", diz %s.", "\"Meu sonho é dar uma casa para a minha mãe\", conta %s."],
	"frio": ["\"Barulho não ganha luta, o treino ganha\", diz %s.", "\"Eu não leio o que falam de mim\", diz %s."],
	"guerreiro": ["\"Pode ser o primeiro do ranking, eu quero os melhores\", avisa %s.", "\"Prefiro perder numa guerra do que ganhar sem lutar\", diz %s."],
	"mercenario": ["\"Luta é trabalho e eu sei quanto valho\", diz %s.", "\"Paixão não paga as contas\", diz %s."],
	"nervoso": ["\"A ansiedade aparece, mas eu aprendi a usar a favor\", conta %s.", "\"Faço terapia e não tenho vergonha de dizer\", conta %s."],
	"disciplinado": ["\"Rotina, dieta e treino, não tem segredo\", diz %s.", "\"Durmo às nove e acordo às cinco, há dez anos\", diz %s."],
	"preguicoso": ["\"Talento ajuda, mas sei que preciso treinar mais\", admite %s.", "\"Treino pesado é bom, mas descanso também ganha luta\", diz %s, rindo."],
	"encrenqueiro": ["\"Se me olhar torto na pesagem, a luta começa ali\", avisa %s.", "\"Não vim fazer amigos\", diz %s."],
	"showman": ["\"Luta é entretenimento. Eu vendo ingresso\", diz %s.", "\"Quero que a criança na arquibancada saia imitando meu golpe\", diz %s."],
	"": ["\"Quero chegar ao cinturão e ficar lá por muito tempo\", diz %s.", "\"Cada vitória me deixa mais perto do topo\", diz %s."],
}


## Uma das falas do traço (sorteio fixo pela semente: a matéria não muda ao reabrir).
static func _quote(table: Dictionary, tr: String, seed_v: int) -> String:
	var opts: Array = table.get(tr, table[""])
	return String(opts[absi(seed_v) % opts.size()])


static func _profile(w: GameWorld) -> Variant:
	var r := _rng(w, "perfil")
	var best: Fighter = null
	var best_s := 0.0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		var rk := w.rank_of(f)
		if rk < 0 and f.popularity < 40.0:
			continue
		if f.streak < 3 and rk != 0 and f.popularity < 50.0:
			continue
		if _was_seen(w, "perfil", f.id, 30):
			continue
		var s := f.streak * 6.0 + f.popularity * 0.5 + (35.0 if rk == 0 else (maxf(0.0, 11.0 - rk) * 2.0 if rk > 0 else 0.0)) + (12.0 if w.is_user_fighter(f) or w.is_followed(f) else 0.0) + r.randf_range(0.0, 14.0)
		if s > best_s:
			best_s = s
			best = f
	if best == null:
		return null
	var f := best
	var rk := w.rank_of(f)
	var title := ""
	if rk == 0:
		title = "%s e o peso do cinturão" % f.display_name()
	elif f.streak >= 5:
		title = "%s não para de vencer" % f.display_name()
	elif f.popularity >= 55.0:
		title = "%s, o nome do momento" % f.display_name()
	else:
		title = "A ascensão de %s" % f.display_name()
	var lede := ("De %s, %s soma %s seguidas." % [Bio.hometown(f), f.short_name(), Fmt.plural(f.streak, "vitória", "vitórias")]) if f.streak >= 2 else ("De %s, %s é um dos nomes mais comentados do circuito." % [Bio.hometown(f), f.short_name()])
	var paras: Array = []
	var t := w.team(f.team_id)
	if t != null:
		paras.append(_team_line(f, t))
	paras.append("O cartel é %s, com %s e %s." % [f.record_text(), Fmt.plural(int(f.record.get("ko_w", 0)), "nocaute", "nocautes"), Fmt.plural(int(f.record.get("sub_w", 0)), "finalização", "finalizações")])
	paras.append("Estilo de luta: %s." % f.style_label())
	if rk == 0:
		if f.title_defenses > 0:
			paras.append("%s defendeu o cinturão %s." % [f.short_name(), Fmt.plural(f.title_defenses, "vez", "vezes")])
	elif rk > 0:
		paras.append("No ranking, %s aparece em #%d." % [f.short_name(), rk])
	paras.append(_quote(QUOTE_PROFILE, _trait(f), hash([f.id, w.week, "perfil"])) % f.short_name())
	var nb := w.bout(f.bout_id)
	if nb != null and nb.status == "marcada":
		var o := w.fighter(nb.other(f.id))
		if o != null:
			paras.append("A próxima luta é contra %s, em %s." % [o.display_name(), GameWorld.fight_date_text(nb.week)])
	return _art("perfil", 30.0 + best_s * 0.4, title, lede, paras, [f.id])


## "Fulano treina na Equipe X." ou "Fulano treina na equipe Club Y."
static func _team_line(f: Fighter, t: Team) -> String:
	if t.name.begins_with("Equipe ") or t.name.begins_with("Academia "):
		return "%s treina na %s." % [f.short_name(), t.name]
	return "%s treina na equipe %s." % [f.short_name(), t.name]


# --- Promessa ----------------------------------------------------------------------------------

## O que o site acha do teto de um jovem (0 a 100): o potencial com um erro fixo de ±10.
static func grade(f: Fighter) -> float:
	var n := float(absi(hash([f.id, "combate"])) % 2001) / 100.0 - 10.0
	return clampf(f.potential + n, 30.0, 99.0)


static func prospects(w: GameWorld, n: int = 10) -> Array:
	var y := w.year()
	var m := w.month()
	var lst: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired or y - f.birth_year > 24 or f.age(y, m) > 23:
			continue
		var amateur_ok := int(f.amateur.get("w", 0)) >= 3
		if not (f.is_pro() and f.fights() <= 10) and not amateur_ok:
			continue
		lst.append([grade(f) + f.level() * 0.3, f])
	lst.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	return lst.slice(0, n).map(func(a: Array) -> Fighter: return a[1])


static func _prospect(w: GameWorld) -> Variant:
	if w.week % 2 == 1:
		return null
	var pick: Fighter = null
	for f: Fighter in prospects(w, 12):
		if not _was_seen(w, "promessa", f.id, 52):
			pick = f
			break
	if pick == null:
		return null
	var f := pick
	var title := ("Fique de olho: %s" if w.week % 4 == 0 else "Promessa: %s chega com tudo") % f.display_name()
	var lede := "Com %d anos, %s já chama a atenção de quem acompanha o circuito." % [w.age_of(f), f.short_name()]
	var paras: Array = []
	if f.is_pro():
		paras.append("Como profissional, o cartel é %s." % f.record_text())
	if int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0)) > 0:
		paras.append("No amador, foram %d vitórias e %d derrotas." % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))])
	var t := w.team(f.team_id)
	if t != null:
		paras.append(_team_line(f, t))
		paras.append("Vem de %s." % Bio.hometown(f))
	else:
		paras.append("Ainda sem equipe, vem de %s." % Bio.hometown(f))
	paras.append("Estilo de luta: %s." % f.style_label())
	var g := grade(f)
	paras.append("Quem viu de perto fala em futuro campeão." if g >= 85.0 else ("O teto parece alto." if g >= 74.0 else "Ainda é cedo, mas os números animam."))
	return _art("promessa", 28.0 + g * 0.25, title, lede, paras, [f.id])


# --- Despedida -------------------------------------------------------------------------------

static func retirees(w: GameWorld, weeks: int = 104) -> Array:
	var lst: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.retired and f.retired_week >= 0 and w.week - f.retired_week <= weeks and (f.titles_won > 0 or f.popularity >= 30.0 or (f.fights() >= 15 and float(f.record["w"]) >= f.fights() * 0.6)))
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.retired_week > b.retired_week or (a.retired_week == b.retired_week and a.popularity > b.popularity))
	return lst


static func _farewell(w: GameWorld) -> Variant:
	var since := int(w.site.get("last", w.week - 1))
	var best: Fighter = null
	var best_s := 0.0
	for f: Fighter in w.fighters.values():
		if not f.retired or f.retired_week < since or f.retired_week < 0:
			continue
		var good := f.fights() >= 15 and float(f.record["w"]) >= f.fights() * 0.6
		if not good and f.titles_won == 0 and f.popularity < 35.0 and not w.is_user_fighter(f):
			continue
		var s := 45.0 + f.titles_won * 15.0 + f.popularity * 0.5 + (25.0 if Legacy.legacy_score(f) >= Legacy.HOF_MIN else 0.0)
		if s > best_s:
			best_s = s
			best = f
	if best == null:
		return null
	var f := best
	var title := ("Fim de uma era: %s se aposenta" if f.titles_won > 0 else "%s pendura as luvas") % f.display_name()
	var lede := "Aos %d anos, %s encerra a carreira com cartel de %s." % [w.age_of(f), f.short_name(), f.record_text()]
	var paras: Array = []
	if f.titles_won > 0:
		if f.title_defenses > 0:
			paras.append("Conquistou o cinturão %s e o defendeu %s." % [Fmt.plural(f.titles_won, "vez", "vezes"), Fmt.plural(f.title_defenses, "vez", "vezes")])
		else:
			paras.append("Conquistou o cinturão %s." % Fmt.plural(f.titles_won, "vez", "vezes"))
	else:
		paras.append("O cinturão não veio, mas foram %s na carreira." % Fmt.plural(f.fights(), "luta", "lutas"))
	paras.append("Somou %s e %s." % [Fmt.plural(int(f.record.get("ko_w", 0)), "nocaute", "nocautes"), Fmt.plural(int(f.record.get("sub_w", 0)), "finalização", "finalizações")])
	var bw := _best_win(w, f)
	if not bw.is_empty():
		paras.append(("A vitória mais lembrada: %s, no %s." % [String(bw["opp_name"]), String(bw["event"])]) if String(bw.get("event", "")) != "" else ("A vitória mais lembrada: %s." % String(bw["opp_name"])))
	paras.append("O Hall da Fama é questão de tempo." if Legacy.legacy_score(f) >= Legacy.HOF_MIN else "Fica o respeito de quem acompanhou cada luta.")
	return _art("adeus", best_s, title, lede, paras, [f.id])


# --- Vida fora do octógono ------------------------------------------------------------------------

## Os acontecimentos que viram matéria (o resto vai para os bastidores), com o peso de cada um.
const LIFE_STORY := {"volta": 92.0, "boxe_res": 86.0, "boxe": 80.0, "greve": 72.0, "policia": 62.0}
const LIFE_TITLES := {
	"volta": "%s anuncia a volta",
	"boxe_res": "%s no ringue de boxe: o resultado",
	"boxe": "%s vai lutar boxe",
	"greve": "%s cruza os braços e cobra bolsa maior",
	"policia": "%s vai parar na delegacia",
}


static func _life(w: GameWorld) -> Variant:
	var best: Array = []
	var best_s := 0.0
	for it: Array in w.site.get("life", []):
		var k := String(it[1])
		if not LIFE_STORY.has(k):
			continue
		var f := w.fighter(int(it[0]))
		if f == null:
			continue
		var sc := float(LIFE_STORY[k]) + f.popularity * 0.3 + (15.0 if f.titles_won > 0 else 0.0) + (20.0 if w.is_user_fighter(f) else 0.0)
		if sc > best_s:
			best_s = sc
			best = it
	if best.is_empty():
		return null
	var f := w.fighter(int(best[0]))
	var k := String(best[1])
	var paras: Array = []
	var rk := w.rank_of(f)
	if f.retired:
		paras.append("Parou com cartel de %s." % f.record_text())
	elif rk == 0:
		paras.append("É o dono do cinturão, com cartel de %s." % f.record_text())
	elif rk > 0:
		paras.append("Está em %dº no ranking, com cartel de %s." % [rk, f.record_text()])
	else:
		paras.append("Tem cartel de %s." % f.record_text())
	match k:
		"volta":
			paras.append("O retorno pede exame médico e um tempo de camp antes da primeira luta.")
			if f.titles_won > 0:
				paras.append("Ex-campe%s, já pensa em brigar pelo cinturão de novo." % ("ã" if f.is_female() else "ão"))
		"boxe":
			paras.append("A bolsa é maior do que qualquer luta no octógono. Os fãs de MMA torcem o nariz; a organização não gostou.")
		"greve":
			paras.append("Enquanto não houver acordo, a categoria anda sem ele.")
		"policia":
			paras.append("A comissão atlética abriu processo e a suspensão pode tirar %s do próximo evento." % f.short_name())
	var ttl := String(LIFE_TITLES[k]) % f.display_name()
	if k == "boxe_res":
		ttl = ("%s vence no boxe" if String((f.vida.get("box", {}) as Dictionary).get("res", "")) == "V" else "%s perde no boxe") % f.display_name()
	var art := _art("vida", best_s, ttl, String(best[2]), paras, [f.id])
	return art


## A vitória que mais pesa no histórico: cinturão primeiro, depois o adversário mais forte.
static func _best_win(w: GameWorld, f: Fighter) -> Dictionary:
	var best := {}
	var best_s := -1.0
	for h: Dictionary in f.history:
		if String(h.get("res", "")) != "V":
			continue
		var o := w.fighter(int(h.get("opp", -1)))
		var s := (100.0 if bool(h.get("title", false)) else 0.0) + (float(o.level()) if o != null else 40.0) + int(h.get("tier", 0)) * 5.0
		if s > best_s:
			best_s = s
			best = h
	return best


# --- Memória, rivalidade e sequência -----------------------------------------------------------

## "Há 12 anos": uma luta marcante da história da liga feita no mesmo mês, de vez em quando.
static func _memory(w: GameWorld) -> Variant:
	if w.week % 3 != 1:
		return null
	var y := w.year()
	var m := w.month()
	var pick: Array = []
	for e: Array in History.memorable(w):
		var d := GameWorld.date_of(int(e[0]))
		if int(d["month"]) == m and y - int(d["year"]) >= 3 and not _was_seen(w, "memoria", absi(hash(e[7])) % 1000000, 300):
			pick.append(e)
	if pick.is_empty():
		return null
	var r := _rng(w, "memoria")
	var e: Array = pick[r.randi_range(0, pick.size() - 1)]
	var idx := int(String(e[7]).substr(2))
	if idx < 0 or idx >= History.fights().size():
		return null
	var it: Dictionary = History.fights()[idx]
	var years := y - int(GameWorld.date_of(int(e[0]))["year"])
	var wa := w.fighter(int(e[1]))
	var wb := w.fighter(int(e[2]))
	var na := wa.display_name() if wa != null else String(e[5])
	var nb := wb.display_name() if wb != null else String(e[6])
	var title_fight := int(e[4]) == 1
	var paras: Array = ["%s venceu %s no %s: %s." % [na, nb, LeaguePast.event_name(w, int(e[0]), title_fight), History.fight_how(it)]]
	for f: Fighter in [wa, wb]:
		if f == null:
			continue
		if not f.retired:
			paras.append(("%s ainda luta, aos %d anos." if f.titles_won == 0 else "%s, ex-campeão, ainda luta aos %d anos.") % [f.short_name(), w.age_of(f)] if not f.is_female() else ("%s ainda luta, aos %d anos." if f.titles_won == 0 else "%s, ex-campeã, ainda luta aos %d anos.") % [f.short_name(), w.age_of(f)])
		elif Legacy.in_hall(w, f.id):
			paras.append("%s está no Hall da Fama." % f.short_name())
	var ids: Array = []
	for f: Fighter in [wa, wb]:
		if f != null:
			ids.append(f.id)
	var a := _art("memoria", 46.0 + (10.0 if title_fight else 0.0), "Há %d anos: %s × %s" % [years, na, nb], History.note_of(e), paras, ids)
	# Marca a luta (não o lutador) como lembrada
	var seen: Dictionary = w.site.get("seen", {})
	var mm: Dictionary = seen.get("memoria", {})
	mm[str(absi(hash(e[7])) % 1000000)] = w.week
	seen["memoria"] = mm
	w.site["seen"] = seen
	return a


## A rivalidade mais quente entre nomes da liga: quem provocou, o histórico entre os dois e a fala
## de cada um pelo jeito dele.
static func _rivalry(w: GameWorld) -> Variant:
	var best: Array = []
	var best_h := 0.0
	for k: String in w.rivalries:
		var e: Dictionary = w.rivalries[k]
		var h := float(e.get("heat", 0.0))
		if h < 40.0 or int(e.get("last", -99)) < w.week - 3:
			continue
		var parts := k.split(":")
		var fa := w.fighter(int(parts[0]))
		var fb := w.fighter(int(parts[1]))
		if fa == null or fb == null or fa.retired or fb.retired or not (_notable(w, fa) and _notable(w, fb)):
			continue
		if _was_seen(w, "rivalidade", mini(fa.id, fb.id), 10):
			continue
		if h > best_h:
			best_h = h
			best = [fa, fb, e]
	if best.is_empty():
		return null
	var fa: Fighter = best[0]
	var fb: Fighter = best[1]
	var e: Dictionary = best[2]
	var paras: Array = []
	var why := String(e.get("why", ""))
	if why != "":
		paras.append("Motivo da rivalidade: %s." % why)
	var hh := Rivalry.h2h(fa, fb.id)
	var lead := fa if int(hh[0]) >= int(hh[1]) else fb
	var trail := fb if lead == fa else fa
	var h2h := Rivalry.h2h_text(lead, trail.id)
	if h2h == "":
		paras.append("Os dois ainda não se enfrentaram.")
	elif int(hh[0]) == int(hh[1]):
		paras.append("No retrospecto, empate: %s." % h2h)
	else:
		paras.append("No retrospecto, %s leva %s sobre %s." % [lead.short_name(), h2h, trail.short_name()])
	for f: Fighter in [fa, fb]:
		var tr := _trait(f)
		paras.append(_quote(RIVAL_QUOTES, tr, hash([f.id, w.week, "rival"])) % f.short_name())
	var ids: Array = [mini(fa.id, fb.id), maxi(fa.id, fb.id)]
	var first := fa if fa.id == ids[0] else fb
	var other := fb if first == fa else fa
	return _art("rivalidade", 40.0 + best_h * 0.4, "%s e %s: a rivalidade esquenta" % [first.display_name(), other.display_name()],
		"%s contra %s virou a briga mais falada da semana." % [first.short_name(), other.short_name()], paras, ids)


const RIVAL_QUOTES := {
	"falastrao": ["\"Ele sabe que eu sou o pior pesadelo dele\", disparou %s.", "\"Marca a luta que eu resolvo em um round\", provocou %s."],
	"encrenqueiro": ["\"Se encontrar na rua, já era\", ameaçou %s.", "\"Ele que não apareça na minha frente antes da luta\", avisou %s."],
	"humilde": ["\"Respeito ele, mas quero a vitória\", disse %s.", "\"Rivalidade é para a imprensa. No octógono é esporte\", disse %s."],
	"frio": ["\"Não penso nele\", resumiu %s.", "\"Falar é fácil\", respondeu %s."],
	"showman": ["\"Isso vai vender muito ingresso\", sorriu %s.", "\"Que venha o maior evento do ano\", disse %s."],
	"guerreiro": ["\"Pode marcar para amanhã\", disse %s.", "\"Eu luto com ele em qualquer lugar\", disse %s."],
	"mercenario": ["\"Paguem o que eu valho e a luta sai\", disse %s."],
	"": ["\"Isso se resolve no octógono\", disse %s.", "\"Não tenho nada contra ele, mas vou vencer\", disse %s."],
}


## Sequência: o invicto ou a maior série de vitórias em aberto entre os nomes da liga.
static func _streak(w: GameWorld) -> Variant:
	if w.week % 2 != 0:
		return null
	var best: Fighter = null
	var best_n := 0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or not _notable(w, f) or _was_seen(w, "invicto", f.id, 30):
			continue
		if f.fights() < 6:
			continue
		# A série conta as lutas de antes do jogo também: `Fighter.streak` já vem do cartel todo
		# (LeaguePast/History) e o ranking atualiza a cada luta. Remontar o cartel de cada um com
		# PastFights custava perto de 700 ms nesta edição.
		var n := maxi(0, f.streak)
		var unbeaten := int(f.record["l"]) == 0
		var score := n + (4 if unbeaten else 0)
		if n >= 6 and score > best_n:
			best_n = score
			best = f
	if best == null:
		return null
	var f := best
	var unbeaten := int(f.record["l"]) == 0
	var n := best_n - (4 if unbeaten else 0)
	var title := ("%s segue invicto: %s" if not f.is_female() else "%s segue invicta: %s") % [f.display_name(), f.record_text()] if unbeaten else "%s não para: %s seguidas" % [f.display_name(), Fmt.plural(n, "vitória", "vitórias")]
	var paras: Array = []
	var rk := w.rank_of(f)
	if rk == 0:
		paras.append("Ainda por cima é o dono do cinturão dos %s." % Matchmaker.division_name(f.division, true) if not f.is_female() else "Ainda por cima é a dona do cinturão dos %s." % Matchmaker.division_name(f.division, true))
	elif rk > 0:
		paras.append("A sequência levou ao %dº lugar do ranking dos %s." % [rk, Matchmaker.division_name(f.division, true)])
	paras.append("Na carreira, são %s e %s." % [Fmt.plural(int(f.record.get("ko_w", 0)), "nocaute", "nocautes"), Fmt.plural(int(f.record.get("sub_w", 0)), "finalização", "finalizações")])
	paras.append(_quote(QUOTE_PROFILE, _trait(f), hash([f.id, w.week, "serie"])) % f.short_name())
	return _art("invicto", 38.0 + n * 2.0 + (8.0 if unbeaten else 0.0), title, "Aos %d anos, %s é o assunto da categoria." % [w.age_of(f), f.short_name()], paras, [f.id])


# --- Retrospectiva (primeira edição do ano) ------------------------------------------------------

static func _year_review(w: GameWorld) -> Variant:
	var y := w.year()
	if int(GameWorld.date_of(w.week - 1)["year"]) >= y:
		return null
	var items: Array = []
	for a: Dictionary in w.awards:
		if int(a["year"]) == y - 1:
			items = a["items"]
	if items.is_empty():
		return null
	var paras: Array = []
	var ids: Array = []
	for it: Dictionary in items:
		if it.has("a"):
			var fa := w.fighter(int(it["a"]))
			var fb := w.fighter(int(it["b"]))
			if fa != null and fb != null:
				paras.append("%s: %s × %s." % [String(it["title"]), fa.display_name(), fb.display_name()])
		else:
			var f := w.fighter(int(it.get("id", -1)))
			if f != null:
				paras.append("%s: %s." % [String(it["title"]), f.display_name()])
				ids.append(f.id)
	return _art("ano", 120.0, "O ano de %d no Combate" % (y - 1), "Os prêmios da liga e os nomes que marcaram a temporada.", paras, ids.slice(0, 2))


# --- Bastidores ---------------------------------------------------------------------------------

const GOSSIP_TRAIT := {
	"falastrao": ["%s provocou %s nas redes sociais e a resposta veio rápida.", "%s diz que ninguém da categoria aguenta três rounds na frente.",
		"%s chamou %s de \"campeão de papel\" num podcast.", "%s postou uma montagem com o cinturão de %s na própria cintura.",
		"%s apareceu na pesagem dos outros só para encarar %s."],
	"humilde": ["%s voltou à academia onde começou e deu aula para as crianças.", "%s pagou o almoço de toda a equipe depois do treino.",
		"%s visitou um hospital infantil com o cinturão da academia.", "%s mandou flores para o técnico que o descobriu.",
		"%s respondeu um por um os fãs que mandaram mensagem."],
	"disciplinado": ["%s chega ao treino todo dia às seis da manhã.", "%s cortou o açúcar de vez, até no aniversário.",
		"%s mostrou a planilha do camp: 14 semanas, nenhum dia de folga.", "%s já está no peso da próxima luta, com dois meses de antecedência."],
	"preguicoso": ["Flagra: %s num churrasco em plena semana de treino.", "%s faltou ao treino de cardio e culpou o despertador.",
		"%s apareceu na academia com dez quilos acima do peso da categoria.", "%s foi visto na balada às três da manhã, a um mês da luta."],
	"mercenario": ["%s avisou que só volta a lutar por uma bolsa maior.", "%s fechou mais um patrocínio e já usa o boné em todo lugar.",
		"%s recusou uma luta por causa de 5 mil de diferença na bolsa.", "%s lançou uma linha de roupas com o próprio apelido."],
	"guerreiro": ["%s pediu luta contra qualquer um, em qualquer data.", "%s quer lutar duas vezes no mesmo mês.",
		"%s se ofereceu como substituto de qualquer luta do próximo card.", "%s treinou com o nariz quebrado e só contou depois."],
	"nervoso": ["%s contou que não consegue dormir na semana da luta.", "%s disse que roe as unhas vendo as lutas dos outros.",
		"%s começou a meditar antes dos treinos.", "%s vomitou de nervoso no vestiário e venceu mesmo assim."],
	"frio": ["%s passou a sessão de fotos inteira sem dar um sorriso.", "%s respondeu a entrevista inteira com uma palavra por pergunta.",
		"%s dormiu no vestiário meia hora antes de entrar.", "%s nem olhou para %s na encarada."],
	"encrenqueiro": ["%s e %s tiveram que ser separados no hotel do evento.", "%s foi multado pela comissão atlética por xingar o árbitro.",
		"%s jogou uma garrafa de água em direção a %s na coletiva.", "%s brigou com um fã no aeroporto e o vídeo já tem um milhão de visualizações."],
	"showman": ["%s entrou no treino aberto fantasiado e parou a imprensa.", "%s prometeu um mortal na comemoração se vencer por nocaute.",
		"%s vai entrar na próxima luta com uma bateria de escola de samba.", "%s gravou um videoclipe com a música de entrada."],
}
const GOSSIP_ANY := ["%s adotou um cachorro e já levou para o treino.", "%s abriu uma lanchonete no bairro onde cresceu.",
	"%s lançou um podcast sobre luta.", "%s gravou um comercial de TV para uma marca de suplementos.",
	"%s virou meme depois de errar o nome do adversário na entrevista.", "%s passou o fim de semana ensinando defesa pessoal numa escola.",
	"%s começou a aprender violão para relaxar no camp.", "%s doou a bolsa da última luta para um projeto social da cidade natal.",
	"%s parou o aeroporto: fila de fãs pedindo foto.", "%s apareceu no estádio e a torcida aplaudiu de pé.",
	"%s vai ser pai pela primeira vez.", "%s se formou na faculdade de educação física entre um camp e outro.",
	"%s trocou de técnico de boxe e está treinando em outro país.", "%s fez a primeira tatuagem: o nome da avó.",
	"%s foi chamado para o elenco de um filme de ação.", "%s está passando férias na cidade natal e foi recebido com carreata.",
	"%s ganhou um prêmio de esportista do ano no estado.", "%s apareceu de faixa nova: virou faixa-preta de jiu-jitsu.",
	"%s ensinou o filho de seis anos a dar o primeiro golpe e o vídeo viralizou.", "%s decidiu morar na academia durante o camp.",
	"%s abriu a própria academia, a primeira da carreira.", "%s está estudando inglês para as entrevistas."]
const VIS_LINES := {"cabelo": "%s apareceu de cabelo novo.", "barba": "%s mudou a barba.", "ambos": "%s mudou o cabelo e a barba."}


## Mudança de visual de alguém com nome (chamado por `Development`): sai nos bastidores.
static func visual(w: GameWorld, f: Fighter, kind: String) -> void:
	if not _notable(w, f):
		return
	var v: Array = w.site.get("vis", [])
	v.append([f.id, kind])
	w.site["vis"] = v.slice(maxi(0, v.size() - 6))


static func _gossip(w: GameWorld) -> Array:
	var r := _rng(w, "bastidores")
	var out: Array = []
	var used := {}
	# O calendário (Ramadã) e a vida de quem tem nome (o que não virou matéria).
	for g: Dictionary in Vida.gossip_lines(w):
		out.append(g)
	for it: Array in w.site.get("life", []):
		if out.size() >= 3:
			break
		var lf := w.fighter(int(it[0]))
		if lf == null or used.has(lf.id) or String(it[1]) in LIFE_STORY:
			continue
		out.append({"k": "fato", "t": "%s: %s" % [lf.display_name(), String(it[2])], "f": [lf.id]})
		used[lf.id] = true
	# Visual novo de quem tem nome.
	for it: Array in w.site.get("vis", []):
		var f := w.fighter(int(it[0]))
		if f != null and not used.has(f.id) and out.size() < 2:
			out.append({"k": "fato", "t": String(VIS_LINES.get(String(it[1]), VIS_LINES["cabelo"])) % f.display_name(), "f": [f.id]})
			used[f.id] = true
	var facts := _facts(w, r)
	for i in range(facts.size()):
		var j := r.randi_range(i, facts.size() - 1)
		var tmp: Variant = facts[i]
		facts[i] = facts[j]
		facts[j] = tmp
	var gseen: Dictionary = w.site.get("gseen", {})
	for k: String in gseen.keys():
		if w.week - int(gseen[k]) > 26:
			gseen.erase(k)
	for g: Dictionary in facts:
		if out.size() >= 3:
			break
		var gk := str(hash(String(g["t"])))
		if used.has(int(g["f"][0])) or gseen.has(gk):
			continue
		out.append(g)
		used[int(g["f"][0])] = true
		gseen[gk] = w.week
	# Fofoca leve: quem tem nome, pelo jeito de cada um.
	var pool: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.is_pro() and f.popularity >= 20.0 and not used.has(f.id))
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	var tries := 0
	var lines_used := {}
	while out.size() < 6 and not pool.is_empty() and tries < 16:
		tries += 1
		var f: Fighter = pool[r.randi_range(0, pool.size() - 1)]
		if used.has(f.id):
			continue
		used[f.id] = true
		var tr := _trait(f)
		var line := ""
		if tr != "" and r.randf() < 0.6:
			var opts: Array = GOSSIP_TRAIT[tr]
			line = String(opts[r.randi_range(0, opts.size() - 1)])
		else:
			line = String(GOSSIP_ANY[r.randi_range(0, GOSSIP_ANY.size() - 1)])
		if lines_used.has(line):
			continue
		lines_used[line] = true
		if line.count("%s") == 2:
			var o := _target(w, f)
			if o == null:
				continue
			out.append({"k": "fofoca", "t": line % [f.display_name(), o.display_name()], "f": [f.id, o.id]})
		else:
			out.append({"k": "fofoca", "t": line % f.display_name(), "f": [f.id]})
	w.site["gseen"] = gseen
	# Enquete da luta grande.
	var b := big_bout(w)
	if b != null:
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		var p := int(round(odds(fa, fb) * 100.0 + r.randf_range(-6.0, 6.0)))
		p = clampi(p, 12, 88)
		var fav := fa if p >= 50 else fb
		out.append({"k": "enquete", "t": "Enquete do Combate: %d%% dos leitores apostam em %s na luta grande da semana." % [maxi(p, 100 - p), fav.display_name()], "f": [fav.id]})
	return out


## Com quem o falastrão implica: o rival mais quente, senão o vizinho de ranking.
static func _target(w: GameWorld, f: Fighter) -> Fighter:
	for it: Array in Rivalry.of(w, f, 12.0):
		var o: Fighter = it[0]
		if not o.retired:
			return o
	var lst: Array = w.rankings.get(f.division, [])
	var rk := lst.find(f.id)
	if rk > 0:
		return w.fighter(int(lst[rk - 1]))
	var ch := w.fighter(int(w.champions.get(f.division, -1)))
	if ch != null and ch.id != f.id:
		return ch
	return null


## Curiosidades dos números (só com quem tem nome).
static func _facts(w: GameWorld, r: RandomNumberGenerator) -> Array:
	var out: Array = []
	var y := w.year()
	var m := w.month()
	var d := GameWorld.date_of(w.week)
	var top: Array = []
	for div: String in w.rankings:
		var lst: Array = (w.rankings[div] as Array).slice(0, 10)
		var ids: Array = lst.duplicate()
		var ch := int(w.champions.get(div, -1))
		if ch >= 0:
			ids.push_front(ch)
		var fs: Array = []
		for id: int in ids:
			var f := w.fighter(id)
			if f != null and not f.retired:
				fs.append(f)
		if fs.size() >= 4:
			top.append(fs)
	for fs: Array in top:
		var by_reach: Array = fs.duplicate()
		by_reach.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.reach_cm > b.reach_cm)
		var lr: Fighter = by_reach[0]
		if lr.reach_cm - (by_reach[1] as Fighter).reach_cm >= 4:
			out.append({"k": "fato", "t": "%s tem %d cm de envergadura, a maior entre os dez primeiros da categoria." % [lr.display_name(), lr.reach_cm], "f": [lr.id]})
		var by_age: Array = fs.duplicate()
		by_age.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.age(y, m) > b.age(y, m))
		var old: Fighter = by_age[0]
		if old.age(y, m) >= 35:
			out.append({"k": "fato", "t": "Aos %d anos, %s segue entre os dez primeiros da categoria." % [old.age(y, m), old.display_name()], "f": [old.id]})
		var yg: Fighter = by_age.back()
		if yg.age(y, m) <= 25:
			out.append({"k": "fato", "t": "Com %d anos, %s é o nome mais jovem entre os dez primeiros da categoria." % [yg.age(y, m), yg.display_name()], "f": [yg.id]})
		for f: Fighter in fs:
			if f.fights() >= 14 and int(f.record.get("sub_l", 0)) == 0 and r.randf() < 0.35:
				out.append({"k": "fato", "t": "Em %s, %s nunca perdeu por finalização." % [Fmt.plural(f.fights(), "luta", "lutas"), f.display_name()], "f": [f.id]})
			elif f.fights() >= 14 and int(f.record.get("ko_l", 0)) == 0 and r.randf() < 0.35:
				out.append({"k": "fato", "t": "Em %s, %s nunca perdeu por nocaute." % [Fmt.plural(f.fights(), "luta", "lutas"), f.display_name()], "f": [f.id]})
			var r1 := 0
			for h: Dictionary in f.history:
				if String(h.get("res", "")) == "V" and String(h.get("method", "DEC")) != "DEC" and int(h.get("round", 3)) == 1:
					r1 += 1
			if r1 >= 3:
				out.append({"k": "fato", "t": "%s já tem %s no primeiro round." % [f.display_name(), Fmt.plural(r1, "vitória", "vitórias")], "f": [f.id]})
			if int(d["day"]) <= 7 and f.birth_month == int(d["month"]):
				out.append({"k": "fato", "t": "%s completa %d anos este mês." % [f.display_name(), y - f.birth_year], "f": [f.id]})
		# Mesma cidade.
		for i in fs.size():
			for j in range(i + 1, fs.size()):
				var a: Fighter = fs[i]
				var b: Fighter = fs[j]
				if a.city != "" and a.city == b.city and a.nation == b.nation:
					out.append({"k": "fato", "t": "%s e %s são da mesma cidade: %s." % [a.display_name(), b.display_name(), a.city], "f": [a.id, b.id]})
	return out


# --- Ranking peso por peso ----------------------------------------------------------------------

static func p4p_score(w: GameWorld, f: Fighter) -> float:
	return f.rating + f.level() * 4.0 + (60.0 if w.rank_of(f) == 0 else 0.0) + clampi(f.streak, -3, 6) * 8.0


static func p4p(w: GameWorld, fem: bool, n: int = -1) -> Array:
	# Só quem está entre o campeão e o 10º de cada categoria.
	var pool: Array = []
	for div: String in w.rankings:
		var ids: Array = (w.rankings[div] as Array).slice(0, 10)
		var ch := int(w.champions.get(div, -1))
		if ch >= 0:
			ids = [ch] + ids
		for id: int in ids:
			var f := w.fighter(id)
			if f != null and not f.retired and f.is_female() == fem:
				pool.append([p4p_score(w, f), f])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	return pool.slice(0, n if n > 0 else (15 if not fem else 10)).map(func(a: Array) -> Fighter: return a[1])


## Quanto subiu (+) ou caiu (-) desde a edição passada; 99 = estreia na lista.
static func p4p_move(w: GameWorld, fem: bool, f: Fighter, pos: int) -> int:
	var prev: Array = (w.site.get("p4p0", {}) as Dictionary).get("f" if fem else "m", [])
	if prev.is_empty():
		return 0
	var i := prev.find(f.id)
	if i < 0:
		return 99
	return i - pos


# --- Listas -------------------------------------------------------------------------------------

## As listas do site: [{"t": título, "rows": [[Fighter ou null, texto, valor, bandeira]]}].
static func lists(w: GameWorld) -> Array:
	var y := w.year()
	var m := w.month()
	var act: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.is_pro())
	var out: Array = []
	out.append(_list("Invictos", act.filter(func(f: Fighter) -> bool: return int(f.record["l"]) == 0 and int(f.record["w"]) >= 5),
		func(f: Fighter) -> float: return float(f.record["w"]), func(f: Fighter) -> String: return f.record_text()))
	out.append(_list("Maiores sequências em atividade", act.filter(func(f: Fighter) -> bool: return f.streak >= 3),
		func(f: Fighter) -> float: return float(f.streak), func(f: Fighter) -> String: return Fmt.plural(f.streak, "vitória", "vitórias")))
	out.append(_list("Nocauteadores", act, func(f: Fighter) -> float: return float(f.record.get("ko_w", 0)),
		func(f: Fighter) -> String: return Fmt.plural(int(f.record.get("ko_w", 0)), "nocaute", "nocautes")))
	out.append(_list("Finalizadores", act, func(f: Fighter) -> float: return float(f.record.get("sub_w", 0)),
		func(f: Fighter) -> String: return Fmt.plural(int(f.record.get("sub_w", 0)), "finalização", "finalizações")))
	out.append(_list("Os mais populares", act, func(f: Fighter) -> float: return f.popularity, func(f: Fighter) -> String: return w.rank_text(f)))
	# Dinheiro e redes (1.56.0): quem mais ganhou no ano (no começo do ano, o ano passado) e quem
	# mais tem seguidores.
	var ey := y if m >= 4 else y - 1
	var earners := Fortuna.top_earners(w, ey, 5)
	if not earners.is_empty():
		out.append({"t": "Mais bem pagos de %d" % ey, "rows": earners.map(func(it: Array) -> Array: return [it[1], (it[1] as Fighter).display_name(), Fmt.money(float(it[0])), (it[1] as Fighter).nation])})
	out.append(_list("Mais seguidos nas redes", act.filter(func(f: Fighter) -> bool: return f.popularity >= 30.0), func(f: Fighter) -> float: return float(Social.followers(f)),
		func(f: Fighter) -> String: return Social.followers_text(f)))
	out.append(_list("Veteranos na ativa", act.filter(func(f: Fighter) -> bool: return f.fights() >= 10),
		func(f: Fighter) -> float: return float(f.age(y, m)) + f.fights() * 0.01, func(f: Fighter) -> String: return Fmt.plural(f.age(y, m), "ano", "anos")))
	# Academias e países com mais nomes entre os 15 do ranking (campeão incluído).
	var teams := {}
	var nations := {}
	for f: Fighter in act:
		var rk := w.rank_of(f)
		if rk < 0 or rk > 15:
			continue
		var v := 1
		if f.team_id >= 0:
			teams[f.team_id] = int(teams.get(f.team_id, 0)) + v
		nations[f.nation] = int(nations.get(f.nation, 0)) + v
	var tr: Array = []
	for tid: int in teams:
		var t := w.team(tid)
		if t != null:
			tr.append([null, t.name, int(teams[tid]), ""])
	tr.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]) or (int(a[2]) == int(b[2]) and String(a[1]) < String(b[1])))
	out.append({"t": "Academias mais fortes", "rows": tr.slice(0, 5).map(func(a: Array) -> Array: return [null, a[1], Fmt.plural(int(a[2]), "nome no ranking", "nomes no ranking"), ""])})
	var nr: Array = []
	for code: String in nations:
		nr.append([null, DataDB.nation_name(code), int(nations[code]), code])
	nr.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]) or (int(a[2]) == int(b[2]) and String(a[3]) < String(b[3])))
	out.append({"t": "Países mais fortes", "rows": nr.slice(0, 5).map(func(a: Array) -> Array: return [null, a[1], Fmt.plural(int(a[2]), "nome no ranking", "nomes no ranking"), a[3]])})
	return out


static func _list(title: String, pool: Array, key: Callable, text: Callable) -> Dictionary:
	var lst: Array = pool.filter(func(f: Fighter) -> bool: return float(key.call(f)) > 0.0)
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return float(key.call(a)) > float(key.call(b)) or (float(key.call(a)) == float(key.call(b)) and a.id < b.id))
	return {"t": title, "rows": lst.slice(0, 5).map(func(f: Fighter) -> Array: return [f, f.display_name(), String(text.call(f)), f.nation])}
