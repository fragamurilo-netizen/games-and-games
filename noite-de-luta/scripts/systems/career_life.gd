class_name CareerLife
extends RefCounted
## O que aconteceu com o atleta fora das lutas, com data: equipes, mudanças de peso, lesões longas,
## vida pessoal, fases, prêmios, doping, Hall da Fama e a parada. É a outra metade da biografia e da
## linha do tempo (as lutas vêm do `CareerLog`). Só lê o que o jogo já guardou.

## Lesão mais curta que isso não vira história.
const LONG_INJURY := 12
const Catalog := preload("res://scripts/systems/real_catalog.gd")

const PHASE := {"salto": "começou a evoluir rápido", "voando": "estava voando", "renasceu": "viveu um renascimento", "ma_fase": "entrou em má fase", "acomodou": "se acomodou",
	"estagnou": "estagnou", "desgaste": "começou a sentir o desgaste", "cabeca": "estava com a cabeça longe"}


## [{week, kind, title, text, tone, weight}], do mais antigo para o mais novo.
## kind: "vida", "equipe", "peso", "lesao", "fase", "premio", "doping", "marco", "fim".
static func of(w: GameWorld, f: Fighter) -> Array:
	var log := CareerLog.of(w, f)
	BioProse.fem = f.is_female()
	var out: Array = []
	_teams(w, f, out)
	_weights(w, f, log, out)
	for e: Array in Vida.log_of(f):
		_add(out, int(e[0]), "vida", BioProse.ext(String(e[2])), BioProse.ext(_past(String(e[3]))), String(e[4]), {"volta": 9.0, "filho": 7.0, "casamento": 6.5, "luto": 7.0, "faixa": 6.5, "policia": 6.0,
			"boxe": 6.0, "boxe_res": 6.5, "greve": 5.5, "academia": 5.5, "rumo": 8.0, "fora": 4.0}.get(String(e[1]), 3.5))
	for it: Array in f.inj_log:
		if int(it[2]) >= LONG_INJURY:
			_add(out, int(it[0]), "lesao", BioProse.tx("Lesão longa"), BioProse.tx("Parou por %s: %s.", [CareerLog.span(int(it[2])), _low(BioProse.ext(String(it[1])))]), "bad", 4.0 + minf(int(it[2]), 52) / 10.0)
	for a: Array in Fase.arc(f):
		var k := String(a[1])
		if Fase.KINDS.has(k):
			var why := Fase.cause_text(w, f, k, String(a[2]), int(a[4]) if a.size() > 4 else -1)
			if why != "":
				_add(out, int(a[0]), "fase", Fase.name_of(f, k), why, "good" if int(Fase.KINDS[k].tone) > 0 else "bad", 4.5)
				out.back()["told"] = "%s: %s" % [BioProse.tx(String(PHASE.get(k, "mudou de fase"))), _low(why)]
	if f.vida.has("sens"):
		_add(out, int(f.vida.sens.s), "fase", BioProse.tx("A sensação"), BioProse.tx("Virou o nome mais comentado da categoria."), "good", 7.5)
	for season: Dictionary in w.awards:
		for it: Dictionary in season.get("items", []):
			if int(it.get("id", -1)) == f.id:
				_add(out, _year_end(int(season.year)), "premio", BioProse.tx("%s de %d", [BioProse.ext(String(it.title)), int(season.year)]), _prize(f, it), "gold", 8.0)
				out.back()["told"] = BioProse.tx("ganhou o prêmio de %s", Biography._low(BioProse.ext(String(it.title))))
	for h: Dictionary in w.hall:
		if int(h.get("id", -1)) == f.id:
			_add(out, _year_end(int(h.year)), "premio", BioProse.tx("Hall da Fama"), BioProse.tx("Entrou para o Hall da Fama."), "gold", 9.5)
	if int(f.dope.get("cases", 0)) > 0 and f.dope.has("last"):
		var n := int(f.dope.cases)
		_add(out, int(f.dope.last), "doping", BioProse.tx("Antidoping"), BioProse.tx("Caiu no antidoping%s: %s.", ["" if n == 1 else BioProse.tx(" pela %s vez", CareerLog.ordinal(n, true)),
			BioProse.ext(String((Doping.SUBS.get(String(f.dope.get("sub", "")), {}) as Dictionary).get("short", "substância proibida")))]), "bad", 8.0)
	var last := int((log.rows as Array).back().week) if not (log.rows as Array).is_empty() else 0
	for it: Dictionary in Catalog.milestones(w, f):
		var end := bool(it.end) and f.retired and int(it.week) >= last
		# O que já é uma luta do cartel é contado como luta.
		if not (log.rows as Array).any(func(r: Dictionary) -> bool: return absi(int(r.week) - int(it.week)) <= 1):
			_add(out, int(it.week), "fim" if end else "marco", BioProse.tx("Despedida") if end else BioProse.tx("Marco da carreira"), BioProse.ext(String(it.text)), "", 8.0)
	if f.retired and _stop_known(w, f, log):
		var d := GameWorld.date_of(f.retired_week)
		_add(out, f.retired_week, "fim", BioProse.tx("Parou de lutar"), BioProse.tx("Encerrou a carreira aos %d anos, com cartel de %s.", [CareerLog.age_at(f, d), CareerLog.record_of(f)]), "", 9.0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week) if int(a.week) != int(b.week) else float(a.weight) > float(b.weight))
	return out


## A data da parada só entra quando é de verdade: a do jogo, a de um atleta fictício ou a que a ficha
## real traz. A estimada para um atleta real que parou antes do jogo fica de fora.
static func _stop_known(w: GameWorld, f: Fighter, log: Dictionary) -> bool:
	if bool(log.real) and f.retired_week < 0 and not f.vida.has("volta_real"):
		return false
	if Catalog.memorial_block(w, f):
		return false
	var rows: Array = log.rows
	return rows.is_empty() or f.retired_week >= int((rows.back() as Dictionary).week)


static func _add(out: Array, week: int, kind: String, title: String, text: String, tone: String, weight: float) -> void:
	out.append({"week": week, "kind": kind, "title": title, "text": text, "tone": tone, "weight": weight})


## A nota do dia fala no presente; na história, vira passado.
static func _past(t: String) -> String:
	for it: Array in [["Parou de lutar e vira ", "Virou "], ["Parou de lutar e agora toca ", "Passou a tocar "], ["Parou de lutar e quer ser ", "Disse que queria ser "], [" Já está no mercado.", ""],
			["Parou de lutar e foi cuidar", "Foi cuidar"], ["Anuncia a volta", "Anunciou a volta"], ["Vai trocar o octógono pelo ringue: luta de boxe", "Trocou o octógono pelo ringue para uma luta de boxe"],
			["Gostou da volta e assina por", "Gostou da volta e assinou por"], [" Por enquanto, continua lutando.", ""], ["Diz que só volta a lutar", "Avisou que só voltaria a lutar"]]:
		t = t.replace(String(it[0]), String(it[1]))
	return t


static func _low(t: String) -> String:
	return t.substr(0, 1).to_lower() + t.substr(1)


static func _year_end(year: int) -> int:
	return mini(History._raw_week(year, 12, 28), 999999)


static func _prize(f: Fighter, it: Dictionary) -> String:
	var t := String(it.get("text", ""))
	return BioProse.ext(t) if t != "" else BioProse.tx("Eleit%s o melhor do ano.", ("a" if f.is_female() else "o"))


## Chegadas e saídas. Sair de uma e chegar noutra perto disso vira uma troca só.
static func _teams(w: GameWorld, f: Fighter, out: Array) -> void:
	var stints: Array = f.past_teams.duplicate()
	var now := w.team(f.team_id)
	if now != null and not f.retired:
		stints.append({"n": now.name, "s": f.team_since, "e": 999999, "why": "", "t": f.team_id})
	for i in stints.size():
		var st: Dictionary = stints[i]
		var name := BioProse.ext(String(st.get("n", "")))
		var before: Dictionary = stints[i - 1] if i > 0 else {}
		var after: Dictionary = stints[i + 1] if i + 1 < stints.size() else {}
		if name == "":
			continue
		if int(st.get("s", -999)) >= 0:
			if not before.is_empty() and int(st.s) - int(before.e) <= 10:
				_add(out, int(st.s), "equipe", BioProse.tx("Troca de equipe"), BioProse.tx("Trocou a %s pela %s. %s", [BioProse.ext(String(before.n)), name, _stint(before)]), "", 6.0)
			else:
				_add(out, int(st.s), "equipe", BioProse.tx("Nova equipe"), BioProse.tx("Chegou à %s.", name), "", 5.5)
		if int(st.e) < 900000 and String(st.get("why", "")) != "aposentou" and (after.is_empty() or int(after.get("s", -999)) - int(st.e) > 10 or int(after.get("s", -999)) < 0):
			_add(out, int(st.e), "equipe", BioProse.tx("Saída da equipe"), BioProse.tx("Deixou a %s%s. %s", [name, "" if String(st.get("why", "saiu")) == "saiu" else " (%s)" % _low(BioProse.ext(Alumni.why_text(String(st.why)))), _stint(st)]), "", 5.5)


static func _stint(st: Dictionary) -> String:
	var n := int(st.get("v", 0)) + int(st.get("d", 0)) + int(st.get("x", 0))
	if n == 0:
		return BioProse.tx("Não chegou a lutar por lá.")
	var t := BioProse.tx("Foram %s por lá, com cartel de %s", [CareerLog.count(n, BioProse.tx("luta"), BioProse.tx("lutas")), CareerLog.rec(int(st.get("v", 0)), int(st.get("d", 0)), int(st.get("x", 0)))])
	if n == 1:
		t = BioProse.tx("Fez uma luta por lá, com %s", (BioProse.tx("vitória") if int(st.get("v", 0)) > 0 else (BioProse.tx("derrota") if int(st.get("d", 0)) > 0 else BioProse.tx("empate"))))
	if int(st.get("tt", 0)) > 0:
		t += BioProse.tx(" e %s", CareerLog.count(int(st.tt), BioProse.tx("cinturão"), BioProse.tx("cinturões"), false))
	return t + "."


## Mudanças de categoria: as de verdade saem das lutas (uma ou duas fora e a volta é visita, e a
## própria luta já conta); as do jogo vêm de `vida.cats`.
static func _weights(w: GameWorld, f: Fighter, log: Dictionary, out: Array) -> void:
	var runs: Array = []
	for r: Dictionary in log.rows:
		if String(r.div) == "" or int(r.week) >= 0:
			continue
		if runs.is_empty() or String(runs.back().div) != String(r.div):
			runs.append({"div": r.div, "n": 0, "week": r.week})
		runs.back().n += 1
	var base := String(runs[0].div) if not runs.is_empty() else ""
	for i in range(1, runs.size()):
		var r: Dictionary = runs[i]
		var back := String(runs[i + 1].div) == base if i + 1 < runs.size() else f.division == base
		if String(r.div) == base or (int(r.n) <= 2 and back):
			continue
		_move(out, int(r.week), base, String(r.div), "")
		base = String(r.div)
	for c: Array in f.vida.get("cats", []):
		_move(out, int(c[0]), String(c[1]), String(c[2]), String(c[3]))


static func _move(out: Array, week: int, old: String, new: String, why: String) -> void:
	var up := WeightPlan.limit_of(new) > WeightPlan.limit_of(old)
	_add(out, week, "peso", BioProse.tx("Subiu de categoria") if up else BioProse.tx("Desceu de categoria"), BioProse.tx("%s dos %s para os %s%s.", [BioProse.tx("Subiu") if up else BioProse.tx("Desceu"),
		BioProse.div_name(old), BioProse.div_name(new), " (%s)" % BioProse.ext(why) if why != "" else ""]), "", 6.5)
	out.back()["div"] = new
