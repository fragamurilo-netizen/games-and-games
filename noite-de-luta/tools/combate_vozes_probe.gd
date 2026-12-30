extends SceneTree
## A régua das três vozes do Combate (`data/world/vozes_combate.json`).
## 1) Cada autor tem pelo menos 30 peças, cada peça só usa fatos que existem e fecha com uma linha final;
##    Lívia não pergunta nem exclama, Nestor fala com o leitor, Jair fala em primeira pessoa.
## 2) Joga algumas semanas e escreve cada peça com fatos de verdade: nada de chave sobrando, frase
##    repetida ou texto comprido.
## godot --headless --path . --script res://tools/combate_vozes_probe.gd -- [--papel=presidente] [--semanas=20] [--mostra] [--so=N05]

const Voices := preload("res://scripts/systems/combate_vozes.gd")
const Facts := preload("res://scripts/systems/combate_fatos.gd")

## O que cada caso sempre tem, fora do que a própria peça exige em `se`.
const PERSON := ["%U", "%s", "cartel_%s", "idade_%s", "lutas_%s", "forte_%s", "golpe_%s", "em_%s", "fraco_%s", "tipo_%s"]
const ALWAYS := {
	"resultado": [["v", "p"], ["div", "ev", "evento", "do_ev", "como", "round_n", "relogio"]],
	"noite": [["v", "p"], ["div", "ev", "evento", "do_ev", "como", "publico", "lotacao", "fins_noite", "lutas_noite"]],
	"previa": [["a", "o"], ["div", "ev", "evento", "do_ev", "quando", "chance_a", "chance_o", "faltam", "fav", "azar", "arma_fav", "furo_azar"]],
	"marcada": [["a", "o"], ["div", "ev", "evento", "do_ev", "quando", "prazo", "chance_a", "chance_o", "faltam", "fav", "azar", "arma_fav", "furo_azar"]],
	"queixa": [["a"], ["div", "fala"]], "resposta": [["a"], ["div", "fala", "faz"]],
	"fase": [["a"], ["div", "causa", "fala"]],
	"sensacao": [["a"], ["div", "fala"]],
	"rivalidade": [["a", "o"], ["div", "fala", "fala_o"]],
	"fila": [["a", "c"], ["div"]],
	"baixa": [["a", "o"], ["div", "motivo", "prazo", "ev"]],
	"adeus": [["a"], ["div", "fala"]], "saida": [["a"], ["div"]], "vida": [["a"], ["div", "texto"]],
}
## Um fato que só existe junto com outros.
const BRINGS := {"embalo_v": ["serie_v"], "acertou_mais_p": ["golpes_v", "golpes_p"], "igual": ["golpes_v", "golpes_p"], "quedas_v": ["controle_v"],
	"um_golpe": ["golpe"], "golpe": ["um_golpe"], "kos3_p": ["ko_ord_p"], "desafiante": ["dono"], "prox_a": ["prox_data_a"]}
const FIRST := ["eu ", "me ", "meu ", "minha ", "perdi", "fui ", "treinei", "lutei", "tomei", "já lutei", "quebrei", "fiz ", "fiquei", "tive ", "ganhei", "vi ", "passei", "pedi"]
const MAX_WORDS := 125

var _bad := 0
var _seen := {}
var _show := false
var _only := ""


func _fail(text: String) -> void:
	_bad += 1
	print("FALHA: ", text)


func _initialize() -> void:
	var weeks := 20
	var role := "empresario"
	var seed_v := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a.begins_with("--papel="):
			role = a.substr(8)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a == "--mostra":
			_show = true
		elif a.begins_with("--so="):
			_only = a.substr(5)
			_show = true
	_static_rules()
	var w: GameWorld = Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], seed_v) if role == "presidente" \
		else Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	for i in weeks:
		if role == "empresario" and i % 3 == 0 and w.user_fighters().size() < 6:
			var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and Signing.block_reason(w, f) == "")
			free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return Signing.chance(w, a, 0.2, 5, 0.0) * a.level() > Signing.chance(w, b, 0.2, 5, 0.0) * b.level())
			for f: Fighter in free.slice(0, 3):
				Signing.offer(w, f, 0.2, 5, 0.0, 0.5 if not f.is_pro() else 0.0)
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
		_walk(w)
	var total := Voices.pieces().size()
	var missing: Array = Voices.pieces().filter(func(pc: Dictionary) -> bool: return not _seen.has(pc.id)).map(func(pc: Dictionary) -> String: return pc.id)
	print("peças escritas com fatos de verdade: %d de %d" % [_seen.size(), total])
	if not missing.is_empty():
		print("sem caso nestas semanas: ", ", ".join(missing))
	print("vozes: %d falhas" % _bad)
	quit(1 if _bad > 0 else 0)


func _static_rules() -> void:
	var per := {}
	var ids := {}
	for pc: Dictionary in Voices.pieces():
		per[pc.por] = int(per.get(pc.por, 0)) + 1
		if ids.has(pc.id):
			_fail("%s aparece duas vezes" % pc.id)
		ids[pc.id] = true
		if not ALWAYS.has(pc.caso):
			_fail("%s: caso desconhecido %s" % [pc.id, pc.caso])
			continue
		var have := {}
		for x: String in ALWAYS[pc.caso][0]:
			for k: String in PERSON:
				have[k.replace("%U", x.to_upper()).replace("%s", x)] = true
		for k: String in ALWAYS[pc.caso][1]:
			have[k] = true
		for k: String in pc.get("se", []):
			have[k] = true
			if k == "S":
				for t: String in PERSON:
					have[t.replace("%U", "S").replace("%s", "s")] = true
			for k2: String in BRINGS.get(k, []):
				have[k2] = true
		if pc.caso == "sensacao":
			have["serie_a"] = true
			if (pc.get("se", []) as Array).has("caiu") or (pc.get("se", []) as Array).has("confirmou"):
				have["desde"] = true
				for t: String in PERSON:
					have[t.replace("%U", "O").replace("%s", "o")] = true
		var texts: Array = (pc.t as Array) + [pc.l] + (pc.p as Array) + [pc.f]
		for t: String in texts:
			for k: String in Voices.needs(t)[0]:
				if not have.has(k):
					_fail("%s usa {%s} fora de [[ ]] sem exigir o fato" % [pc.id, k])
			if t.count("[[") != t.count("]]") or t.count("{") != t.count("}"):
				_fail("%s tem colchete ou chave sem par" % pc.id)
			var depth := t.split("[[")
			for part: String in depth.slice(1):
				if not part.contains("]]"):
					_fail("%s tem [[ ]] dentro de [[ ]]" % pc.id)
		var all := " ".join(texts).to_lower()
		if String(pc.f) == "":
			_fail("%s não tem a linha final" % pc.id)
		match String(pc.por):
			"livia":
				if all.replace("{?", "").replace("{!", "").contains("?") or all.replace("{!", "").contains("!"):
					_fail("%s: a repórter não pergunta nem exclama" % pc.id)
			"nestor":
				if not all.replace("{?", "").replace("{!", "").contains("?") and not all.contains("você"):
					_fail("%s: o colunista fala com o leitor" % pc.id)
			"jair":
				if not FIRST.any(func(k: String) -> bool: return all.contains(k)):
					_fail("%s: o ex-lutador fala em primeira pessoa" % pc.id)
	for who: String in Voices.AUTHORS:
		if int(per.get(who, 0)) < 30:
			_fail("%s tem %d peças, o mínimo é 30" % [who, int(per.get(who, 0))])
	print("peças por autor: ", per)


func _walk(w: GameWorld) -> void:
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and b.status == "feita":
				_try(w, "resultado", Facts.luta(w, b))
				if ev.report.has("crowd") and b.main_event:
					_try(w, "noite", Facts.noite(w, ev, b))
	for ev: FightEvent in w.events.values():
		if ev.week < w.week or ev.week > w.week + 9 or ev.done:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada" or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			for pair: Array in [[b.a, b.b], [b.b, b.a]]:
				_try(w, "previa" if ev.week == w.week else "marcada", Facts.confronto(w, b, w.fighter(pair[0]), w.fighter(pair[1])))
			if ev.week > w.week and b.id % 7 == 0:
				_try(w, "baixa", Facts.baixa(w, {"f": b.a, "o": b.b, "ev": ev.name, "why": "%s se machucou no treino (mão quebrada)" % w.fighter(b.a).display_name(), "wk0": ev.week, "s": -1}))
				_try(w, "baixa", Facts.baixa(w, {"f": b.b, "o": b.a, "ev": ev.name, "why": "%s passou mal no corte de peso" % w.fighter(b.b).display_name(), "wk0": ev.week, "s": w.fighters.keys()[b.id % 90], "t": b.title}))
	for q: Dictionary in w.site.get("queixas", []):
		var f := w.fighter(int(q.f))
		if f != null:
			_try(w, "queixa" if String(q.st) == "aberta" else "resposta", Facts.queixa(w, f, q) if String(q.st) in ["aberta", "sim", "nao"] else {})
	for f: Fighter in w.fighters.values():
		if f.vida.has("fase"):
			_try(w, "fase", Facts.fase(w, f))
		if f.vida.has("sens"):
			var o := w.fighter(int((f.vida.sens as Dictionary).get("o", -1)))
			if String((f.vida.sens as Dictionary).st) == "alta":
				_try(w, "sensacao", Facts.sensacao(w, f))
			elif o != null:
				_try(w, "sensacao", Facts.sensacao_fim(w, f, o))
		if f.retired and f.fights() >= 12:
			_try(w, "adeus", Facts.adeus(w, f))
		if not f.past_teams.is_empty():
			_try(w, "saida", Facts.saida(w, f, f.past_teams.back()))
	for m: Dictionary in Promotions.movements(w).slice(0, 12):
		var f := w.fighter(int(m.id))
		if f != null and String(m.kind) == "saida":
			_try(w, "saida", Facts.saida(w, f, {"cause": m.reason}))
	for k: String in w.rivalries:
		var parts := k.split(":")
		var fa := w.fighter(int(parts[0]))
		var fb := w.fighter(int(parts[1]))
		if fa != null and fb != null and float(w.rivalries[k].heat) > 25.0:
			_try(w, "rivalidade", Facts.rivalidade(w, fa, fb, w.rivalries[k]))
	for div: String in w.champions:
		var c := w.fighter(int(w.champions[div]))
		var q := Rankings.title_queue(w, div, 5)
		if c != null and q.size() >= 2 and c.bout_id < 0:
			_try(w, "fila", Facts.fila(w, c, q[0], q[1]))
	for it: Array in w.site.get("life", []):
		var f := w.fighter(int(it[0]))
		if f != null:
			_try(w, "vida", Facts.vida(w, f, String(it[1]), String(it[2])))


func _try(w: GameWorld, kind: String, d: Dictionary) -> void:
	if d.is_empty():
		return
	for pc: Dictionary in Voices.pieces():
		if String(pc.caso) != kind or int(_seen.get(pc.id, 0)) >= 3 or not Voices.fits(pc, d):
			continue
		_seen[pc.id] = int(_seen.get(pc.id, 0)) + 1
		var a := Voices.render(w, pc, d)
		var text := "%s\n%s\n%s" % [a.t, a.l, "\n".join(a.p)]
		for junk: String in ["{", "}", "[[", "]]", "~~", " .", " ,", "..", "  ", "<null>", ": .", "“”"]:
			if text.contains(junk):
				_fail("%s saiu com '%s': %s" % [pc.id, junk, text])
		if String(a.t) == "" or String(a.l) == "" or (a.p as Array).size() < (1 if String(pc.por) == "livia" else 2):
			_fail("%s saiu incompleta: %s" % [pc.id, text])
		var n := text.split(" ", false).size()
		if n > MAX_WORDS:
			_fail("%s saiu com %d palavras" % [pc.id, n])
		if _show and (_only == "" or pc.id == _only) and (int(_seen[pc.id]) == 1 or _only != ""):
			print("\n[%s · %s · %s · %d palavras]\n%s" % [pc.id, pc.por, kind, n, text])
