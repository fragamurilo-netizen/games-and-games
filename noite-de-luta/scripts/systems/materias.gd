class_name Materias
extends Pauta
## O que as matérias do Combate ainda montam por partes: o perfil do próximo adversário, a linha de cada
## prêmio do ano e pedaços usados pelos fatos (`combate_fatos.gd`). O resto virou peça das três vozes.


const NOUN_F := {"um lutador de pressão": "uma lutadora de pressão", "um contra-atacador": "uma contra-atacadora", "um nocauteador": "uma nocauteadora",
	"um chutador de distância": "uma chutadora de distância", "um trocador que não cai": "uma trocadora que não cai", "um wrestle-boxer": "uma wrestle-boxer",
	"um lutador de clinch": "uma lutadora de clinch", "um wrestler de pressão": "uma wrestler de pressão", "um controlador": "uma controladora",
	"um finalizador": "uma finalizadora", "um brigador": "uma brigadora", "um lutador completo": "uma lutadora completa"}


static func noun(f: Fighter) -> String:
	var n := Archetype.noun_of(Archetype.of(f))
	return String(NOUN_F.get(n, n)) if f.is_female() else n


## Os cartões do lado de quem venceu: "29-28, 28-29 e 29-28".
static func cards_for(b: Bout, side: int) -> String:
	var parts: Array = []
	for c: Variant in b.result.get("cards", []):
		if c is Array and (c as Array).size() >= 2:
			parts.append("%d-%d" % [int(c[side]), int(c[1 - side])])
	return list(parts)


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
	# Quem está em alta fala do momento, quem está em queda também, e o resto fala da próxima luta.
	var nb := w.bout(f.bout_id)
	var o := w.fighter(nb.other(f.id)) if nb != null and nb.status == "marcada" else null
	var table: Dictionary = FALLING if f.streak <= -2 or o == null else (RISING if f.streak >= 3 else BEFORE)
	out.append(quote(line(w, f, table, "perfil", o.short_name() if o != null else ""), f.short_name(), "ao Combate"))
	var ph := phase(w, f)
	out.append(ph if ph != "" else last_loss(w, f))
	if absi(hash([f.id, w.week])) % 2 == 0:
		out.append(coach(w, f))
	out.append(next_step(w, f))
	return out.filter(func(p: String) -> bool: return p != "")


const COMPLAINT_REPLY := {"provoca": "Que venha. Eu durmo bem.", "bolsa": "Se pagarem direito, eu assino hoje.", "grupo": "Respeito. Quem decide isso é a organização.",
	"torcida": "O público quer ver? Então marca.", "tecnica": "{Ele|Ela} sabe o que faltou. Eu também sei.", "desafio": "Pode marcar. Não precisa de coletiva para isso.", "reserva": "Não tenho nada a dizer sobre isso."}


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
