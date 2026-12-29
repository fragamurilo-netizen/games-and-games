class_name Materias
extends Pauta
## O corpo de cada matéria do Combate, parágrafo por parágrafo. A escolha do assunto é do `Combate`; os
## fatos e as frases vêm da `Pauta`.


# --- As matérias ------------------------------------------------------------------------------

const NOUN_F := {"um lutador de pressão": "uma lutadora de pressão", "um contra-atacador": "uma contra-atacadora", "um nocauteador": "uma nocauteadora",
	"um chutador de distância": "uma chutadora de distância", "um trocador que não cai": "uma trocadora que não cai", "um wrestle-boxer": "uma wrestle-boxer",
	"um lutador de clinch": "uma lutadora de clinch", "um wrestler de pressão": "uma wrestler de pressão", "um controlador": "uma controladora",
	"um finalizador": "uma finalizadora", "um brigador": "uma brigadora", "um lutador completo": "uma lutadora completa"}


static func noun(f: Fighter) -> String:
	var n := Archetype.noun_of(Archetype.of(f))
	return String(NOUN_F.get(n, n)) if f.is_female() else n


static func _low(t: String) -> String:
	for head: String in ["Um ", "Uma ", "O ", "A ", "Com ", "Não "]:
		if t.begins_with(head):
			return t.substr(0, 1).to_lower() + t.substr(1)
	return t


## Os cartões do lado de quem venceu: "29-28, 28-29 e 29-28".
static func cards_for(b: Bout, side: int) -> String:
	var parts: Array = []
	for c: Variant in b.result.get("cards", []):
		if c is Array and (c as Array).size() >= 2:
			parts.append("%d-%d" % [int(c[side]), int(c[1 - side])])
	return list(parts)


static func result_lede(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter) -> String:
	var ev := w.event(b.event_id)
	var place := cap(at(ev.name)) + ", " if ev != null else ""
	var d := String(b.result.get("detail", ""))
	if String(b.result.get("method", "")) == "DEC":
		var cards := cards_for(b, 0 if wf.id == b.a else 1)
		var how := "na decisão dividida" if d.contains("dividida") or FightWeek._split(b) else ("na decisão majoritária" if d.contains("majorit") else "por decisão unânime")
		return "%s%s venceu %s %s%s." % [place, wf.short_name(), lf.short_name(), how, ", com %s nos cartões" % cards if cards != "" else ""]
	var end := ending(w, b, wf, lf)
	if end == "" or end.begins_with("O árbitro parou"):
		return "%s%s venceu %s %s." % [place, wf.short_name(), lf.short_name(), Noticiario._how(b)]
	return place + _low(end) if place != "" else end


static func said(w: GameWorld, b: Bout, f: Fighter) -> String:
	for post: Dictionary in Social.timeline(w, "todas", b.id):
		if int(post.f) == f.id and post.k == "vitoria":
			return quote(String(post.t), f.short_name(), "nas redes")
	return quote(Social.result_voice(w, b, f), f.short_name(), "depois da luta")


## O corpo de uma matéria de resultado. `full` traz também a voz de quem perdeu e o retrospecto.
static func report(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, full: bool) -> Array:
	var out: Array = [stakes(w, b, wf, lf), story(w, b, wf, lf)]
	if String(b.result.get("method", "")) == "DEC" and FightWeek._split(b):
		out.append(Noticiario.detail(w, b))
	var spoke := int(b.press.get("fid", -1)) if b.press.has("tq") or b.press.has("followup") else -1
	if spoke != wf.id:
		out.append(said(w, b, wf))
	out.append(ahead(w, b, wf, lf))
	out.append(behind(w, b, wf, lf))
	if full:
		if spoke != lf.id:
			out.append(said(w, b, lf))
		out.append(between(w, wf, lf, b.id))
	return out.filter(func(p: String) -> bool: return p != "")


## Um lado da prévia: como chega, o que já fez e o momento.
static func corner(w: GameWorld, f: Fighter, b: Bout) -> String:
	var r := w.rank_of(f)
	var nm := f.short_name()
	var pos := "é %s dos %s, troca de categoria pela luta" % [g(f, "campe{ão|ã}"), Matchmaker.division_name(f.division, true)] if r == 0 and b.division != f.division else g(f, "é don{o|a} do cinturão") if r == 0 else ("é o %dº do ranking" % r if r > 0 and r <= 15 and not f.is_female() else ("é a %dª do ranking" % r if r > 0 and r <= 15 else "ainda busca um lugar no top 15"))
	var last := last_fight(w, f)
	var out: Array = ["%s (%s) %s%s." % [nm, rec(f), pos, " e %s" % last if last != "" else ""]]
	if f.streak >= 3:
		out.append(pick(w, [f.id, "sq"], ["São %s seguidas.", "A série já tem %s."]) % count(f.streak, "vitória", "vitórias"))
	elif f.streak <= -2:
		out.append("São %s seguidas, e mais uma muda o rumo da carreira." % count(-f.streak, "derrota", "derrotas"))
	out.append(finishing(w, f))
	if b.short_notice == f.id:
		out.append("Entrou de última hora, sem camp completo.")
	elif Fase.kind(f) != "":
		out.append(Fase.why(w, f))
	return say(out)


static func preview(w: GameWorld, b: Bout, fa: Fighter, fb: Fighter) -> Array:
	var out: Array = [corner(w, fa, b), corner(w, fb, b), between(w, fa, fb)]
	# A chave da luta.
	var ka := String(skills(fa, 1, true)[0])
	var kb := String(skills(fb, 1, true)[0])
	var keys: Array = ["No papel, é %s contra %s." % [noun(fa), noun(fb)],
		"Os dois confiam %s, então o detalhe decide: um precisa esconder %s, o outro, %s." % [inside(ka), gap(fa), gap(fb)] if ka == kb else pick(w, [b.id, "chave"], ["%s aposta %s. %s responde com %s.", "A segurança de %s está %s. A de %s, em outra coisa: %s."]) \
			% [fa.short_name(), inside(ka), fb.short_name(), kb]]
	var dr := fa.reach_cm - fb.reach_cm
	var age := w.age_of(fa) - w.age_of(fb)
	if absi(dr) >= 8:
		keys.append("%s tem %d cm a mais de envergadura." % [(fa if dr > 0 else fb).short_name(), absi(dr)])
	if absi(age) >= 7:
		var old := fa if age > 0 else fb
		keys.append("São %d anos de diferença, e o tempo está do lado de %s." % [absi(age), (fb if old == fa else fa).short_name()])
	out.append(say(keys))
	out.append(quote(line(w, fa, BEFORE, "antes", fb.short_name()), fa.short_name(), "na semana da luta"))
	out.append(quote(line(w, fb, BEFORE, "antes", fa.short_name()), fb.short_name(), "na semana da luta"))
	# O que muda para quem ganhar.
	var ra := w.rank_of(fa)
	var rb := w.rank_of(fb)
	if not b.title and ra > 0 and rb > 0 and ra <= 5 and rb <= 5:
		var champ := w.fighter(int(w.champions.get(b.division, -1)))
		out.append("Quem vencer fica a um passo do cinturão%s." % (" de %s" % champ.short_name() if champ != null else ""))
	elif not b.title and maxi(ra, rb) > 5 and mini(ra, rb) > 0 and mini(ra, rb) <= 5:
		var low := fa if ra > rb else fb
		out.append("%s tem a chance de entrar na conversa pelo cinturão. O outro lado arrisca mais do que ganha." % low.short_name())
	return out.filter(func(p: String) -> bool: return p != "")


static func favorite(fav: Fighter, p: float) -> String:
	if p < 0.57:
		return "As casas de apostas não se decidem: é luta de moeda no ar."
	if p < 0.65:
		return g(fav, "%s sai na frente nas apostas, por pouco.") % fav.short_name()
	if p < 0.78:
		return g(fav, "%s é favorit{o|a} nas casas de apostas.") % fav.short_name()
	return g(fav, "%s é favorit{o|a} com folga. Um tropeço seria a zebra do mês.") % fav.short_name()


static func origin(w: GameWorld, f: Fighter) -> String:
	var t := w.team(f.team_id)
	var debut := Bio.debut_age(w, f)
	var out: Array = ["%s é de %s%s." % [f.short_name(), "%s, %s," % [f.city, DataDB.nation_name(f.nation)] if f.city != "" and t != null else (f.city if f.city != "" else DataDB.nation_name(f.nation)), " e treina na %s" % t.name if t != null else ""]]
	if f.is_pro() and debut > 0 and debut < w.age_of(f):
		out.append("Estreou como profissional aos %d anos e hoje tem %d." % [debut, w.age_of(f)])
	return say(out)


static func best_scalp_line(w: GameWorld, f: Fighter) -> String:
	var bw := Combate._best_win(w, f)
	if bw.is_empty() or String(bw.get("opp_name", "")) == "":
		return ""
	var ev := String(bw.get("event", ""))
	return "A vitória que todo mundo cita é sobre %s%s, %s." % [bw.opp_name, ", " + at(ev) if ev != "" else "", ago(w, int(bw.get("week", w.week)))]


## A última derrota, para quem está em série: quem foi e o que mudou.
static func last_loss(w: GameWorld, f: Fighter) -> String:
	if f.streak < 3 or int(f.record.get("l", 0)) == 0:
		return ""
	var src: Array = PastFights.of(w, f) + f.history
	for i in range(src.size() - 1, -1, -1):
		var h: Dictionary = src[i]
		if String(h.get("res", "")) == "D" and String(h.get("opp_name", "")) != "":
			return "A última derrota foi para %s, %s. De lá para cá, só vitórias." % [h.opp_name, ago(w, int(h.get("week", w.week)))]
	return ""


static func next_step(w: GameWorld, f: Fighter) -> String:
	var nb := w.bout(f.bout_id)
	if nb != null and nb.status == "marcada":
		var o := w.fighter(nb.other(f.id))
		if o != null:
			return "O próximo compromisso é contra %s, %s, %s." % [o.display_name(), "pelo cinturão" if nb.title else rank_noun(o, w.rank_of(o)), day(w, nb.week)]
	var r := w.rank_of(f)
	if r == 0:
		var q := Rankings.title_queue(w, f.division, 1)
		return "Na fila pelo cinturão, o primeiro nome é %s." % (q[0] as Fighter).display_name() if not q.is_empty() else ""
	if r > 0 and r <= 15:
		var lst: Array = w.rankings.get(f.division, [])
		for i in range(maxi(0, r - 4), maxi(0, r - 1)):
			var up := w.fighter(int(lst[i])) if i < lst.size() else null
			if up != null and up.bout_id < 0 and not up.retired and up.team_id != f.team_id:
				return "Sem luta marcada, %s olha para cima no ranking: %s, o %dº, também está livre." % [f.short_name(), up.short_name(), i + 1] if not f.is_female() \
					else "Sem luta marcada, %s olha para cima no ranking: %s, a %dª, também está livre." % [f.short_name(), up.short_name(), i + 1]
	return "Ainda não há luta marcada."


static func profile(w: GameWorld, f: Fighter) -> Array:
	var out: Array = [origin(w, f)]
	out.append(say([finishing(w, f), victims(w, f), best_scalp_line(w, f) if w.rank_of(f) >= 0 else ""]))
	out.append(say(["É %s." % noun(f), strong_weak(w, f)]))
	out.append(quote(line(w, f, FALLING if f.streak <= -2 else RISING, "perfil"), f.short_name(), "ao Combate"))
	var ph := phase(w, f)
	out.append(ph if ph != "" else last_loss(w, f))
	if absi(hash([f.id, w.week])) % 2 == 0:
		out.append(coach(w, f))
	out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


static func prospect(w: GameWorld, f: Fighter, grade: float) -> Array:
	var out: Array = [origin(w, f)]
	var am := int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0))
	if f.is_pro():
		out.append(say(["Como profissional soma %s." % rec(f), finishing(w, f), "No amador foram %s em %s." % [count(int(f.amateur.get("w", 0)), "vitória", "vitórias"), count(am, "luta", "lutas")] if am > 0 else ""]))
	else:
		out.append("Ainda no amador, venceu %s de %s." % [str(int(f.amateur.get("w", 0))), count(am, "luta", "lutas")])
	out.append(say(["É %s." % noun(f), strong_weak(w, f)]))
	out.append(coach(w, f))
	out.append(quote(line(w, f, RISING, "promessa"), f.short_name(), "ao Combate"))
	out.append(pick(w, [f.id, "teto"], ["Quem viu de perto fala em cinturão, e não fala baixo.", "Os olheiros das ligas maiores já pediram o telefone da academia."]) if grade >= 85.0 \
		else ("Falta encarar alguém que aguente o primeiro round. É ali que se descobre o tamanho de uma promessa." if grade >= 74.0 else "É cedo para prometer qualquer coisa. Mas é o tipo de nome que se anota."))
	return out.filter(func(p: String) -> bool: return p != "")


static func farewell(w: GameWorld, f: Fighter) -> Array:
	var all: Array = PastFights.of(w, f) + f.history
	var out: Array = []
	var first := int((all[0] as Dictionary).get("week", w.week)) if not all.is_empty() else w.week
	var years := roundi((w.week - first) / 52.0)
	var life: Array = []
	if years >= 2:
		life.append("Foram %d anos de estrada, desde a estreia em %d." % [years, int(GameWorld.date_of(first)["year"])])
	life.append(finishing(w, f))
	out.append(say(life))
	if f.titles_won > 0:
		out.append(g(f, "O nome fica na lista de campe{ões|ãs}: %s%s.") % ["um cinturão" if f.titles_won == 1 else count(f.titles_won, "conquista", "conquistas") + " de cinturão",
			" e %s" % count(f.title_defenses, "defesa", "defesas") if f.title_defenses > 0 else ", sem defesa"])
	elif all.any(func(x: Dictionary) -> bool: return bool(x.get("title", false)) and String(x.get("res", "")) == "D"):
		out.append("Chegou a disputar o cinturão. Ele não veio.")
	var h: Dictionary = all.back() if not all.is_empty() else {}
	var top := Combate._best_win(w, f)
	if String(top.get("opp_name", "")) != String(h.get("opp_name", "-")):
		out.append(best_scalp_line(w, f))
	if String(h.get("opp_name", "")) != "":
		out.append(say(["A última noite foi %s, %s: %s." % ["contra " + String(h.opp_name), ago(w, int(h.week)), "%s saiu com a vitória e parou ali" % f.short_name() if String(h.res) == "V" else ("derrota por " + _method_noun(String(h.get("method", ""))) if String(h.res) == "D" else "terminou empatada")],
			chin(f), "O corpo já vinha dando sinais." if Fase.kind(f) == "desgaste" else ""]))
	out.append(quote(line(w, f, GOODBYE, "adeus"), f.short_name(), "na despedida"))
	out.append("A vaga no Hall da Fama é questão de tempo." if Legacy.legacy_score(f) >= Legacy.HOF_MIN else pick(w, [f.id, "fim"], ["Fica o respeito de quem dividiu a grade com %s.", "A última luva de %s já está pendurada na academia."]) % f.short_name())
	return out.filter(func(p: String) -> bool: return p != "")


static func run(w: GameWorld, f: Fighter, n: int) -> Array:
	var rk := w.rank_of(f)
	var out: Array = []
	var pos := ""
	if rk == 0:
		pos = g(f, "E é {o dono|a dona} do cinturão dos %s.") % division(f)
	elif rk > 0:
		pos = "A série já rendeu um lugar no top 15 dos %s." % division(f) if rk <= 15 and rk > 5 else ("Só %s de distância até o cinturão." % ("um nome" if rk == 1 else count(rk, "nome", "nomes", false)) if rk <= 5 else "")
	out.append(say([victims(w, f, 4), pos]))
	out.append(say([finishing(w, f), last_loss(w, f)]))
	out.append(quote(line(w, f, RISING, "serie"), f.short_name(), "ao Combate"))
	out.append(strong_weak(w, f))
	out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


# --- A sensação, a virada e a reclamação -------------------------------------------------------

static func sensation(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var fin := Fase.finishes(f)
	out.append(say(["Aos %d anos, %s soma %s seguidas%s." % [w.age_of(f), f.short_name(), count(f.streak, "vitória", "vitórias"),
		", e %s das últimas cinco acabaram antes do gongo final" % ("todas as cinco" if fin >= 5 else String(NUM_F[fin])) if fin >= 2 else ""] if fin < 5 \
		else "Aos %d anos, %s soma %s seguidas, e nenhuma das últimas cinco chegou aos cartões." % [w.age_of(f), f.short_name(), count(f.streak, "vitória", "vitórias")], victims(w, f, 4)]))
	out.append(origin(w, f))
	out.append(strong_weak(w, f))
	out.append(quote(line(w, f, RISING, "sensacao"), f.short_name(), "ao Combate"))
	out.append(coach(w, f))
	# Quem já ocupou esse lugar e caiu.
	var fell: Fighter = null
	for o: Fighter in w.fighters.values():
		var s: Dictionary = o.vida.get("sens", {})
		if String(s.get("st", "")) == "caiu" and w.week - int(s.get("e", -999)) < 60 and (fell == null or int(s.e) > int(fell.vida.sens.e)):
			fell = o
	if fell != null:
		var by := w.fighter(int(fell.vida.sens.o))
		out.append(say(["O posto já teve outros ocupantes. %s era o nome da vez até perder para %s, %s." % [fell.short_name(), by.short_name() if by != null else "um azarão", ago(w, int(fell.vida.sens.e))],
			"Agora a pergunta é quanto %s aguenta." % f.short_name()]))
	else:
		out.append("A pergunta que a categoria faz é simples: isso resiste a um nome do topo?")
	out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


static func sensation_end(w: GameWorld, f: Fighter, o: Fighter, b: Bout) -> Array:
	var ok := String(f.vida.sens.st) == "ok"
	var held := ago(w, int(f.vida.sens.s))
	var out: Array = []
	if b != null and b.status == "feita" and int(b.result.get("winner_id", -1)) >= 0:
		out.append(story(w, b, f if ok else o, o if ok else f))
	if ok:
		out.append("O Combate apontou %s como a sensação da categoria %s. Faltava um nome grande, e ele veio." % [f.short_name(), held])
		out.append(quote(line(w, f, RISING, "confirma"), f.short_name(), "depois da luta"))
	else:
		out.append("O nome de %s dominava a conversa desde o destaque do Combate, %s. Durou até alguém não se impressionar." % [f.short_name(), held])
		out.append(quote(line(w, f, FALLING, "tombo"), f.short_name(), "depois da luta"))
		out.append("%s sai com parte do barulho que era do outro lado: %s, %s." % [o.short_name(), rec(o), rank_noun(o, w.rank_of(o))])
		if w.age_of(f) <= 26:
			out.append("Aos %d anos, há tempo de sobra para voltar. Muito campeão tem uma noite dessas no cartel." % w.age_of(f))
	out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


## A linha fina da virada. A causa concreta vem no primeiro parágrafo.
const TURN_LEDE := {
	"salto": ["Os golpes são os mesmos. A hora de soltar mudou.", "A diferença aparece até no aquecimento."],
	"voando": ["Tem semana em que o adversário parece chegar atrasado em tudo.", "Confiança não entra em planilha, mas dá para ver de longe."],
	"renasceu": ["Muita gente já tinha escrito o último capítulo. Sobrou página.", "Quando a categoria virou o rosto, a carreira recomeçou."],
	"ma_fase": ["Os golpes continuam lá. A certeza, não.", "A pergunta que ninguém na equipe quer responder."],
	"acomodou": ["O sucesso chegou, e com ele os convites, os jantares e o sono até as nove.", "A geladeira cheia é um adversário que ninguém estuda."],
	"estagnou": ["O jogo que levou até aqui já não assusta ninguém.", "Os rivais fizeram o dever de casa."],
	"desgaste": ["O corpo guarda cada luta. Uma hora ele mostra a lista.", "A vontade continua inteira. O resto, nem tanto."],
	"cabeca": ["Tem luta que não aparece no cartaz.", "O treino acontece. A atenção está em outro lugar."],
}
const TURN_TITLES := {"salto": ["O que mudou em %s", "%s virou outr{o|a} atleta"], "voando": ["%s está em outra rotação", "O melhor momento de %s"],
	"renasceu": ["A segunda vida de %s", "%s voltou, e não é por saudade"], "ma_fase": ["O que aconteceu com %s?", "%s no pior momento da carreira"],
	"acomodou": ["%s e o preço do sucesso", "%s tirou o pé?"], "estagnou": ["%s bateu no teto?", "Por que %s parou de evoluir"],
	"desgaste": ["Quanto ainda resta para %s?", "A conta chegou para %s"], "cabeca": ["%s com a cabeça longe da academia", "%s luta com o que está fora da grade"]}


static func turn_title(w: GameWorld, f: Fighter) -> String:
	return g(f, pick(w, [f.id, "virada"], TURN_TITLES[Fase.kind(f)])) % f.display_name()


static func turn_lede(w: GameWorld, f: Fighter) -> String:
	return pick(w, [f.id, "linha"], TURN_LEDE[Fase.kind(f)])


static func turn(w: GameWorld, f: Fighter) -> Array:
	var up := Fase.tone(f) > 0
	var out: Array = [Fase.why(w, f)]
	var last := last_fight(w, f)
	out.append(say(["%s %s." % [f.short_name(), last] if last != "" else "", "São %s seguidas." % count(f.streak, "vitória", "vitórias") if f.streak >= 3 else ("São %s seguidas." % count(-f.streak, "derrota", "derrotas") if f.streak <= -2 else ""), victims(w, f) if up else ""]))
	# As viradas de antes, para quem já teve mais de uma.
	var arc := Fase.arc(f)
	if arc.size() >= 2:
		var p: Array = arc[arc.size() - 2]
		var text := Fase.cause_text(w, f, String(p[1]), String(p[2]), int(p[4]) if p.size() > 4 else -1)
		if text != "" and String(p[1]) != Fase.kind(f):
			out.append("Não é a primeira virada. %s o assunto era outro: %s" % [cap(ago(w, int(p[0]))), _low(text)])
	out.append(quote(g(f, fresh(w, [f.id, "fala"], TURN[Fase.kind(f)])), f.short_name(), "ao Combate"))
	if Fase.kind(f) == "desgaste":
		out.append(say([chin(f), "São %d anos de idade e %s nas costas." % [w.age_of(f), count(f.fights(), "luta", "lutas")]]))
	elif up:
		out.append(coach(w, f))
	else:
		var t := w.team(f.team_id)
		if t != null:
			out.append(pick(w, [f.id, "casa"], ["Na %s, a ordem é não falar do assunto.", "Na %s, o discurso é de paciência.", "Quem treina na %s diz que o problema não é talento."]) % t.name)
	out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


const COMPLAINT_REPLY := {"provoca": "Que venha. Eu durmo bem.", "bolsa": "Se pagarem direito, eu assino hoje.", "grupo": "Respeito. Quem decide isso é a organização.",
	"torcida": "O público quer ver? Então marca.", "tecnica": "{Ele|Ela} sabe o que faltou. Eu também sei.", "desafio": "Pode marcar. Não precisa de coletiva para isso.", "reserva": "Não tenho nada a dizer sobre isso."}
const COMPLAINT_CTX := {
	"bolsa": "O contrato foi assinado antes desta fase. Pelas contas do empresário, a bolsa ficou para trás.",
	"card": "A última luta foi nas preliminares, com a arena ainda enchendo.",
	"liberacao": "O clima entre as partes vem azedando há meses, e outras ligas acompanham de perto.",
	"juiz": "A comissão atlética recebeu o pedido e ainda não respondeu.",
}


static func complaint(w: GameWorld, f: Fighter, q: Dictionary) -> Array:
	var kind := String(q.k)
	var o := w.fighter(int(q.get("o", -1)))
	var last := last_fight(w, f)
	var r := w.rank_of(f)
	var out: Array = []
	out.append(say(["%s %s%s." % [f.short_name(), "é %s" % rank_noun(f, r) if r >= 0 and r <= 15 else "está fora do ranking", " e " + last if last != "" else ""],
		"São %s seguidas." % count(f.streak, "vitória", "vitórias") if f.streak >= 3 else ""]))
	match kind:
		"luta":
			out.append("Já são %s sem entrar no octógono, e nenhuma data à vista." % count(maxi(2, roundi((w.week - f.last_fight_week) / 4.35)), "mês", "meses", false))
		"juiz":
			var b := w.bout(int((f.history.back() as Dictionary).get("bout", -1))) if not f.history.is_empty() else null
			out.append(say([Noticiario.detail(w, b) if b != null else "", COMPLAINT_CTX["juiz"]]))
		"disputa":
			if o != null:
				var cb := w.bout(o.bout_id)
				out.append("%s tem luta marcada com outro nome da fila." % o.short_name() if cb != null and cb.status == "marcada" else "%s ainda não tem adversário definido para a próxima defesa." % o.short_name())
		"revanche":
			out.append(between(w, f, o) if o != null else "")
		_:
			out.append(String(COMPLAINT_CTX.get(kind, "")))
	if o != null and kind in ["disputa", "revanche", "juiz"]:
		out.append(quote(g(f, I18n.t(String(COMPLAINT_REPLY.get(Persona.voice(o), COMPLAINT_REPLY["reserva"])))), o.short_name(), "em resposta"))
	out.append(pick(w, [f.id, "liga"], ["A organização não comentou até o fechamento desta edição.", "Procurada, a liga respondeu que trata do assunto internamente.", "Na liga, o recado foi recebido. A resposta, ainda não."]))
	return out.filter(func(p: String) -> bool: return p != "")


## O desfecho: [manchete, linha fina].
static func complaint_end(w: GameWorld, f: Fighter, q: Dictionary) -> Array:
	var ok := String(q.st) == "sim"
	var nm := f.display_name()
	var s := f.short_name()
	var o := w.fighter(int(q.get("o", -1)))
	var nb := w.bout(f.bout_id)
	var foe := w.fighter(nb.other(f.id)) if nb != null and nb.status == "marcada" else null
	match String(q.k):
		"bolsa":
			if ok:
				return [g(f, "%s consegue o contrato que queria") % nm, "A cobrança em público deu certo: a liga refez as contas e %s assinou com bolsa maior." % s]
			if String(q.get("x", "")) == "greve":
				return ["%s cruza os braços" % nm, "Sem acordo sobre a bolsa, %s avisou que não aceita luta até a conversa mudar." % s]
			return ["A liga não mexe no contrato de %s" % nm, "O pedido foi ouvido e recusado. %s volta ao treino com a mesma bolsa." % s]
		"disputa":
			if foe != null and nb.title:
				return ["%s cobrou e vai disputar o cinturão" % nm, "A luta contra %s sai %s." % [foe.short_name(), day(w, nb.week)]]
			if ok:
				return ["%s ganha a palavra da liga pelo cinturão" % nm, "Ainda sem data, mas com promessa: o nome de %s está no topo da lista." % s]
			return ["O cinturão vai esperar por %s" % nm, "A liga quer mais uma vitória antes de falar em disputa."]
		"revanche":
			if foe != null and o != null and foe.id == o.id:
				return ["%s consegue a revanche contra %s" % [nm, o.display_name()], "O reencontro acontece %s." % day(w, nb.week)]
			if ok and o != null:
				return ["Revanche de %s entra na conversa" % nm, "A liga gostou da ideia de repetir a luta com %s. Falta data." % o.short_name()]
			return ["Sem revanche para %s" % nm, "A liga considera o assunto encerrado e quer a fila andando."]
		"luta":
			if ok and foe != null:
				return ["%s reclamou e já tem luta" % nm, "A luta contra %s é %s." % [foe.display_name(), day(w, nb.week)]]
			return ["%s continua sem luta" % nm, "Semanas depois da cobrança, o telefone de %s não tocou." % s]
		"liberacao":
			if ok:
				return ["%s está livre no mercado" % nm, "A liga aceitou o pedido, e o contrato foi encerrado em comum acordo."]
			return ["Liga nega a saída de %s" % nm, "O contrato segue valendo. As partes prometem baixar o tom."]
		"juiz":
			return ["Resultado mantido: comissão responde a %s" % nm, "Os cartões não mudam. %s segue com a derrota no cartel." % s]
		"card":
			if ok:
				return ["%s sai das preliminares" % nm, "A liga prometeu a próxima luta no card principal."]
			return ["%s segue nas preliminares" % nm, "A resposta foi curta: horário nobre se conquista."]
	return []


static func complaint_after(w: GameWorld, f: Fighter, q: Dictionary) -> Array:
	var out: Array = ["Tudo começou %s, com a frase que rodou o circuito." % ago(w, int(q.wk)), quote(String(q.q), f.short_name(), ago(w, int(q.wk)))]
	if String(q.k) == "bolsa" and String(q.st) != "sim":
		out.append("Quem negocia com a liga lembra que o caminho mais curto para um contrato novo ainda é ganhar a próxima.")
	elif f.bout_id < 0 and String(q.k) != "liberacao":
		out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


# --- A noite e a coluna -------------------------------------------------------------------------

## Uma luta do card em duas frases: como acabou e o que quer dizer.
static func capsule(w: GameWorld, b: Bout) -> String:
	var win := int(b.result.get("winner_id", -1))
	if win < 0:
		return cap(Noticiario._line(w, b)) + "."
	var wf := w.fighter(win)
	var lf := w.fighter(b.other(win))
	var out: Array = []
	var end := ending(w, b, wf, lf) if String(b.result.get("method", "")) != "DEC" else ""
	out.append(end if end != "" and not end.begins_with("O árbitro parou") else "%s venceu %s %s." % [wf.short_name(), lf.short_name(), Noticiario._how(b)])
	var side := 0 if win == b.a else 1
	var was := int(b.result.get("ra" if side == 0 else "rb", -1))
	var now := w.rank_of(wf)
	if b.title:
		out.append("O cinturão dos %s %s." % [division(wf), "fica onde estava" if was == 0 else "muda de mãos"])
	elif wf.streak >= 4:
		out.append("São %s seguidas." % count(wf.streak, "vitória", "vitórias"))
	elif now > 0 and now <= 15 and (was < 0 or was > 15):
		out.append("%s entra no top 15, em %dº." % [wf.short_name(), now])
	elif Fase.run_before(lf) >= 4:
		out.append("Termina ali uma série de %s." % count(Fase.run_before(lf), "vitória", "vitórias"))
	elif lf.streak <= -3:
		out.append("É a %s derrota seguida de %s." % [ordinal(-lf.streak, true), lf.short_name()])
	return say(out)


## Um nome na fila do cinturão: o argumento a favor e o contra.
static func contender(w: GameWorld, f: Fighter, champ: Fighter) -> String:
	var r := w.rank_of(f)
	var out: Array = ["%s, %s (%s), %s." % [f.display_name(), "o %dº" % r if not f.is_female() else "a %dª" % r, rec(f), last_fight(w, f)]]
	var claim := Rankings.claim_line(Rankings.claim(w, f))
	if claim != "":
		out.append(claim + ".")
	var bt := between(w, f, champ)
	if bt != "":
		out.append(bt)
	if f.bout_id >= 0:
		var nb := w.bout(f.bout_id)
		var o := w.fighter(nb.other(f.id)) if nb != null else null
		out.append("Antes, tem %s pela frente." % o.short_name() if o != null else "")
	return say(out)


# --- A rivalidade -------------------------------------------------------------------------------

static func feud(w: GameWorld, fa: Fighter, fb: Fighter, why: String) -> Array:
	var out: Array = []
	var met := between(w, fa, fb) if Rivalry.meetings(fa, fb.id) > 0 else "Dentro da grade, ainda não se encontraram."
	out.append(say([I18n.t(String(FEUD[why])) if FEUD.has(why) else ("O motivo: %s." % why if why != "" else ""), met]))
	return out


## Onde a briga pode acabar: a luta marcada, a distância no ranking ou a categoria.
static func feud_next(w: GameWorld, fa: Fighter, fb: Fighter) -> String:
	var b := w.bout(fa.bout_id)
	if b != null and b.status == "marcada" and b.has(fb.id):
		return "Tem data para acabar: %s, na grade." % day(w, b.week)
	if fa.division != fb.division:
		return "Falta combinar o peso: %s luta entre os %s, e %s entre os %s." % [fa.short_name(), division(fa), fb.short_name(), division(fb)]
	var busy: Array = [fa, fb].filter(func(f: Fighter) -> bool: return f.bout_id >= 0)
	if busy.size() == 1:
		return "Por enquanto não há como: %s já tem outra luta assinada." % (busy[0] as Fighter).short_name()
	if busy.is_empty():
		return "Os dois estão sem luta marcada. Só falta alguém ligar."
	return "Os dois têm outro compromisso antes. O assunto não vai esfriar até lá."


# --- Fora da grade e o ano ----------------------------------------------------------------------

static func life(w: GameWorld, f: Fighter, k: String) -> Array:
	var rk := w.rank_of(f)
	var nm := f.short_name()
	var out: Array = []
	var last := last_fight(w, f)
	if f.retired:
		out.append("%s parou com cartel de %s." % [nm, rec(f)])
	else:
		out.append("%s (%s) %s%s." % [nm, rec(f), "é %s" % rank_noun(f, rk) if rk >= 0 and rk <= 15 else "está fora do top 15", " e " + last if last != "" else ""])
	match k:
		"volta":
			out.append(say(["O retorno passa por exames e por um camp inteiro antes da primeira luta.", g(f, "Ex-campe{ão|ã}, já fala em cinturão de novo.") if f.titles_won > 0 else ""]))
			out.append(quote(line(w, f, FALLING, "volta"), nm, "no anúncio"))
		"boxe":
			out.append("A bolsa passa de qualquer coisa que o octógono pagou até aqui. Quem ama MMA torce o nariz, e a organização não gostou de ser avisada pela imprensa.")
			out.append(next_step(w, f))
		"boxe_res":
			out.append("Agora a dúvida é outra: se volta para a grade ou se fica com as luvas de dez onças.")
		"greve":
			out.append("Sem acordo, a categoria anda sem ele. Os rivais já se ofereceram para ocupar o lugar no card.".replace("sem ele", g(f, "sem {ele|ela}")))
			out.append(quote(Pedidos.quote(f, "bolsa"), nm, "sobre a bolsa"))
		"policia":
			out.append("A comissão atlética abriu processo, e uma suspensão pode tirar %s do próximo evento. O empresário pediu para esperar a investigação." % nm)
			out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


## O ano de quem levou o prêmio: "Foram três vitórias, duas por nocaute."
static func year_line(w: GameWorld, f: Fighter, y: int) -> String:
	var wins := 0
	var fin := 0
	var losses := 0
	var big := ""
	for h: Dictionary in f.history:
		if int(GameWorld.date_of(int(h.get("week", 0)))["year"]) != y:
			continue
		if String(h.get("res", "")) == "V":
			wins += 1
			fin += int(String(h.get("method", "")) in ["KO", "TKO", "FIN"])
			big = String(h.get("opp_name", ""))
		elif String(h.get("res", "")) == "D":
			losses += 1
	if wins == 0:
		return ""
	var t := "Foram %s no ano" % count(wins, "vitória", "vitórias") if wins > 1 else "Foi uma vitória no ano, sobre %s" % big
	if wins > 1 and fin > 0:
		t += ", %s antes do gongo final" % ("todas" if fin == wins else String(NUM_F[mini(fin, 10)]))
	return t + (" e nenhuma derrota." if losses == 0 and wins > 1 else ".")
