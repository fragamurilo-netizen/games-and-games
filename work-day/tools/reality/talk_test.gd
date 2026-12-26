extends Node
## Teste da fala: 20.000 falas com gente variada, confissões, redes, apresentador, texto do jogador e o adaptador local.
##   godot --headless --path . -- --tool=reality/talk_test [--amostras=60] [--mv=briga] [--semente=7]

const Talk = preload("res://scripts/reality/talk/talk.gd")
const Gr = preload("res://scripts/reality/talk/grammar.gd")
const Scene = preload("res://scripts/reality/talk/scene.gd")
const Llm = preload("res://scripts/reality/talk/llm.gd")
const CASTGEN := "res://scripts/reality/sim/cast_gen.gd"
const MOVES := ["saudacao", "papo", "resposta", "pergunta", "historia", "piada", "riso", "desabafo", "consolo", "conselho", "elogio", "agradece", "critica", "rebate", "provocacao", "ameaca", "grito", "acusacao",
	"defesa_propria", "defende_terceiro", "flerte", "flerte_aceita", "flerte_recusa", "convite_danca", "pede_desculpa", "aceita_desculpa", "recusa_desculpa", "fofoca", "reage_fofoca", "segredo", "reage_segredo",
	"estrategia", "propoe_alianca", "aceita_alianca", "recusa_alianca", "rompe_alianca", "combina_voto", "aceita_voto", "desconversa", "promete", "duvida", "mente", "confronta_mentira", "interrompe", "muda_assunto",
	"silencio", "concorda", "discorda", "ironia", "despedida", "comemora", "lamenta", "declara_voto", "recorda", "pergunta_publico", "discurso_lider", "indica"]
const TOPICS := ["familia", "trabalho", "passado", "musica", "futebol", "comida", "sonho", "medo", "infancia", "relacionamento", "viagem", "casa", "prova", "votacao", "jogo", "pessoa", "publico", "fofoca", "festa", "saudade", "dinheiro", "sono", "tarefas"]
const MEMS := ["conversa", "piada", "desabafo", "consolo", "elogio", "critica", "provocacao", "briga", "pazes", "desculpa", "perdao", "abraco", "flerte", "beijo", "fora", "casal", "termino", "danca", "segredo", "fofoca",
	"mentira", "mentira_descoberta", "promessa", "promessa_quebrada", "alianca", "rompimento", "defesa", "acusacao", "exclusao", "choro", "cozinhou", "louca_suja", "combinou_voto", "voto", "voto_contra", "indicacao",
	"paredao", "salvo", "eliminacao", "lider", "imune", "castigo", "poder", "prova_venceu", "prova_perdeu", "festa", "confessionario", "desistencia", "quarto_secreto", "volta", "roda_verdade", "telefone", "comida_pouca",
	"bebedeira", "saudade", "chegada", "final", "campeao"]
const TONES := ["neutro", "carinho", "raiva", "triste", "humor", "flerte", "deboche", "segredo", "firme"]
const RUIM := ["critica", "provocacao", "briga", "fora", "termino", "fofoca", "mentira", "mentira_descoberta", "promessa_quebrada", "rompimento", "acusacao", "exclusao", "choro", "louca_suja", "voto_contra", "indicacao", "paredao", "eliminacao", "castigo", "prova_perdeu", "desistencia", "roda_verdade", "comida_pouca", "saudade"]

var fails: Array = []
var rng := RandomNumberGenerator.new()
var opt := {}


class Mock extends RefCounted:
	var id := 0
	var nome := ""
	var apelido := ""
	var sexo := "f"
	var idade := 30
	var cidade := "Recife"
	var uf := "PE"
	var profissao := "feirante"
	var bio := {}
	var traits := {}
	var skills := {}
	var voz := {}
	var rel: Array = []
	var emos := {}
	func emo_v(k: String) -> float:
		return emos.get(k, 0.1)


func bad(kind: String, txt: String) -> void:
	fails.append(kind + ": " + txt)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	rng.seed = int(opt.get("semente", "7"))
	_count()
	var cast := _cast(40)
	_lines(cast)
	_repeat(cast)
	_save(cast)
	_confessions(cast)
	_media(cast)
	_presenter(cast)
	_parse()
	await _llm()
	if Gr.missing > 0:
		bad("listas sem resultado", str(Gr.missing))
	if fails.is_empty():
		print("OK")
		get_tree().quit(0)
		return
	print("FALHAS: ", fails.size())
	for f: String in fails.slice(0, 40):
		print("  ", f)
	get_tree().quit(1)


func _count() -> void:
	Gr.load_all()
	var tot := 0
	var talk := 0
	for k: String in Gr.pools:
		var n: int = Gr.pools[k].items.size()
		tot += n
		if k.get_slice(".", 0).get_slice("@", 0) in MOVES or k.begins_with("mem.") or k.begins_with("mc."):
			talk += n
		for p: Gr.Phrase in Gr.pools[k].items:
			for vc: int in [0, 1, 2, 10]:
				for op: Variant in Gr._compile(Gr._voiced(p.raw, vc)):
					if op is Array and int(op[0]) == 2 and not Gr.pools.has(op[1]):
						bad("lista inexistente", op[1])
	for m: String in MOVES:
		if not Gr.pools.has(m) or Gr.pools[m].items.size() < 10:
			bad("movimento sem frases", m)
	for t: String in TOPICS:
		for m: String in ["papo", "resposta", "pergunta", "historia"]:
			if not Gr.pools.has(m + "." + t):
				bad("assunto sem frases", m + "." + t)
	print("Frases-base: %d no total, %d de conversa" % [tot, talk])
	if talk < 1500:
		bad("poucas frases", str(talk))


func _cast(n: int) -> Array:
	var l: Array = []
	if ResourceLoader.exists(CASTGEN):
		var g: Variant = load(CASTGEN)
		if g is Script and g.can_instantiate():
			l = g.new().make(n, "misto", rng)
	if l.is_empty():
		for i in n:
			var p := Mock.new()
			p.id = i
			p.sexo = "f" if i % 2 == 0 else "m"
			p.apelido = ["Bia", "Rafa", "Carol", "Diego", "Tainá", "Caio"][i % 6] + ("" if i < 6 else str(i))
			p.uf = ["PE", "SP", "RS", "PA", "GO", "MG", "BA", "RJ"][i % 8]
			p.traits = {"humor": rng.randf(), "orgulho": rng.randf(), "honestidade": rng.randf(), "int_estrategica": rng.randf()}
			p.voz = {"formal": rng.randf(), "giria": rng.randf(), "verboso": rng.randf(), "palavrao": rng.randf(), "vicio": ["né", "tipo", ""][i % 3], "bordao": "é sobre isso"}
			p.bio = {"sonho": "abrir um restaurante", "medo": "altura", "musica": "samba", "comida": "pizza", "time": "nenhum time"}
			l.append(p)
		print("(elenco de mentira: gerador da simulação indisponível)")
	for p: Variant in l:
		if p is Mock:
			for q in n:
				var r := PackedFloat32Array()
				r.resize(17)
				r[0] = rng.randf_range(-0.8, 0.9)
				p.rel.append(r)
			p.emos = {"raiva": rng.randf(), "tristeza": rng.randf(), "ansiedade": rng.randf()}
		else:
			for q in n:
				if p.rel[q] is PackedFloat32Array:
					var r: PackedFloat32Array = p.rel[q]
					r[0] = rng.randf_range(-0.8, 0.9)
					p.rel[q] = r
			for e in p.emo.size():
				p.emo[e] = pow(rng.randf(), 2.0)
	return l


func _ctx(cast: Array, move: String, topic: String) -> Dictionary:
	var a: Variant = cast[rng.randi() % cast.size()]
	var b: Variant = cast[rng.randi() % cast.size()]
	var c: Variant = cast[rng.randi() % cast.size()]
	if b == a or rng.randf() < 0.06:
		b = null
	if c == a or c == b or rng.randf() < 0.3:
		c = null
	var dia := rng.randi_range(1, 80)
	var mem := {}
	if rng.randf() < 0.5:
		var q: Array = [a.id]
		var o: Variant = b if rng.randf() < 0.6 else c
		if o != null:
			q = [a.id, o.id] if rng.randf() < 0.5 else [o.id, a.id]
		mem = {"tipo": MEMS[rng.randi() % MEMS.size()], "quem": q, "abs": rng.randf() * dia * 1440.0}
		mem["val"] = rng.randf() * (-1.0 if mem["tipo"] in RUIM else 1.0)
	var forms: Array = {"elogio": ["o jeito", "a aparência", "o jogo", "a comida", "a força"], "critica": ["o jogo", "o jeito de falar", "a preguiça", "o ego", "louça na pia", "banheiro sujo", "cama desarrumada", "comida que sumiu"],
		"provocacao": ["indireta na sala", "ironia", "sorriso atravessado", "apelido"], "piada": ["imitar alguém da casa", "contar causo", "trocadilho", "rir de si mesmo"], "flerte": ["olhar demorado", "elogio no pé do ouvido", "brincadeira de mão"]}.get(move, [])
	return {"a": a, "b": b, "c": c, "topic": topic, "mem": mem, "tone": TONES[rng.randi() % TONES.size()], "first": rng.randf() < 0.3, "group": rng.randf() < 0.15,
		"d": {"dia": dia, "hora": rng.randf() * 24.0, "form": forms[rng.randi() % forms.size()] if not forms.is_empty() and rng.randf() < 0.3 else ""}}


# ------------------------------------------------------------------ regras de texto

func check(t: String, who: Dictionary, kind: String, lower := false) -> void:
	if t.strip_edges() == "":
		bad("vazia", kind)
		return
	for x: String in ["{", "}", "<", ">", "|", "  ", " ,", " .", ",,", "..,", ",.", "?.", "!.", "null", "[", "]", " de de "]:
		if t.contains(x):
			bad("sobra \"%s\"" % x, "%s → %s" % [kind, t])
			return
	if not lower and t[0] != t[0].to_upper():
		bad("minúscula no começo", kind + " → " + t)
	if t.contains(" de o ") or t.contains(" em o ") or t.contains(" em a ") or t.contains(" por o "):
		bad("contração", kind + " → " + t)
	# artigo e nome
	for n: String in who:
		var i := t.find(n)
		while i > 1:
			var e := i + n.length()
			if t[i - 1] == " " and (e >= t.length() or not Gr.UP.contains(t[e].to_lower())):
				var w := t.left(i - 1).get_slice(" ", t.left(i - 1).count(" ")).to_lower()
				if who[n] == "f" and w in ["o", "do", "no", "pro", "ao"] or who[n] == "m" and w in ["a", "da", "na", "à"]:
					bad("artigo errado", "%s → %s" % [kind, t])
			i = t.find(n, i + 1)


func check_self(t: String, sexo: String, kind: String) -> void:
	## Adjetivo de quem fala contra o sexo de quem fala.
	var m := Gr.rx("(?i)(?<![a-zçáéíóúâêôãõ])(eu )?(tô|fiquei|fui|estou|me sinto|me senti|sou) (muito |tão |meio |mais |bem |até |nem )?([a-zçáéíóúâêôãõ]+)(?![a-zçáéíóúâêôãõ])").search_all(t)
	for x: RegExMatch in m:
		var w := x.get_string(4).to_lower()
		var fem: bool = w.ends_with("ada") or w.ends_with("ida") or w in ["sozinha", "quieta", "louca", "nervosa", "ansiosa", "exausta", "injusta", "solta", "doida", "tonta", "presa", "expulsa", "inteira"]
		var mas: bool = w.ends_with("ado") or w.ends_with("ido") or w in ["sozinho", "quieto", "louco", "nervoso", "ansioso", "exausto", "injusto", "solto", "doido", "tonto", "preso", "expulso", "inteiro"]
		if (sexo == "m" and fem and not w in ["nada", "cada", "vida", "comida", "saída"]) or (sexo == "f" and mas and not w in ["lado", "sido"]):
			bad("gênero", "%s (%s) → %s" % [kind, sexo, t])
	if sexo == "m" and t.to_lower().contains("obrigada") or sexo == "f" and t.to_lower().contains("obrigado"):
		bad("gênero", kind + " → " + t)


# ------------------------------------------------------------------ baterias

func _lines(cast: Array) -> void:
	var talk := Talk.new()
	var who := {}
	for p: Variant in cast:
		who[Scene.nick(p)] = p.sexo
	var sample := {}
	var all := {}
	var ctxs: Array = []
	var i := 0
	while ctxs.size() < 20000:
		var mv: String = MOVES[i % MOVES.size()]
		var tp: String = TOPICS[(i / MOVES.size()) % TOPICS.size()] if rng.randf() < 0.9 else ""
		ctxs.append([mv, tp, _ctx(cast, mv, tp)])
		i += 1
	var res: Array = []
	res.resize(ctxs.size())
	talk.line("papo", ctxs[0][2], rng)
	var worst := 0
	var t0 := Time.get_ticks_usec()
	for k in ctxs.size():
		var t1 := Time.get_ticks_usec()
		res[k] = talk.line(ctxs[k][0], ctxs[k][2], rng)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
	var us := float(Time.get_ticks_usec() - t0) / ctxs.size()
	var words := 0
	var long := 0
	for k in ctxs.size():
		var x: Dictionary = ctxs[k][2]
		var t: String = res[k]
		check(t, who, ctxs[k][0])
		check_self(t, x["a"].sexo, ctxs[k][0])
		all[t] = 1
		var n := t.count(" ") + 1
		words += n
		if n > 26:
			long += 1
		var key: String = ctxs[k][0]
		if not sample.has(key):
			sample[key] = []
		sample[key].append([t, x, ctxs[k][1]])
	# repetição idêntica em janela de 300
	var worst_rep := _rep(res, 300)
	print("20.000 falas · %.3f ms por fala (pior %.2f ms) · %d textos diferentes · %.1f palavras em média · %d com mais de 26 · repetição na pior janela %.2f%%" % [us / 1000.0, worst / 1000.0, all.size(), float(words) / res.size(), long, worst_rep * 100.0])
	if us > 300.0:
		bad("lento", "%.0f us" % us)
	if worst_rep > 0.02:
		bad("repetição", "%.2f%%" % (worst_rep * 100.0))
	var want := int(opt.get("amostras", "60"))
	var only := str(opt.get("mv", ""))
	for k in want:
		var mv: String = only.split(",")[k % only.split(",").size()] if only != "" else MOVES[rng.randi() % MOVES.size()]
		var it: Array = sample[mv][rng.randi() % sample[mv].size()]
		print("  [%s%s] %s/%s: %s" % [mv, "." + it[2] if it[2] != "" and mv in ["papo", "resposta", "pergunta", "historia"] else "", Scene.nick(it[1]["a"]), it[1]["a"].uf, it[0]])


static func _rep(l: Array, w: int) -> float:
	var worst := 0.0
	for st in range(0, l.size() - w + 1, 50):
		var seen := {}
		var r := 0
		for k in range(st, st + w):
			if seen.has(l[k]):
				r += 1
			seen[l[k]] = 1
		worst = maxf(worst, float(r) / w)
	return worst


func _repeat(cast: Array) -> void:
	## Caso ruim de verdade: as mesmas duas pessoas, os mesmos movimentos, uma tarde inteira.
	var talk := Talk.new()
	var l: Array = []
	for k in 900:
		var mv: String = ["papo", "resposta", "pergunta", "historia", "fofoca", "reage_fofoca", "piada", "combina_voto", "estrategia", "desabafo"][k % 10]
		var x := _ctx(cast, mv, TOPICS[(k / 10) % 23])
		x["a"] = cast[k % 2]
		x["b"] = cast[1 - k % 2]
		x["c"] = cast[2 + (k / 7) % 5]
		l.append(talk.line(mv, x, rng))
	var r := _rep(l, 300)
	print("Dupla conversando 900 falas: repetição na pior janela de 300 = %.2f%%" % (r * 100.0))
	if r > 0.02:
		bad("repetição na dupla", "%.2f%%" % (r * 100.0))


func _save(cast: Array) -> void:
	var talk := Talk.new()
	for k in 400:
		talk.line(MOVES[k % MOVES.size()], _ctx(cast, MOVES[k % MOVES.size()], "jogo"), rng)
	var d: Variant = JSON.parse_string(JSON.stringify(talk.to_dict()))
	var t2 := Talk.new()
	t2.from_dict(d)
	if t2.used != talk.used or t2.serial != talk.serial or t2.sexes != talk.sexes:
		bad("salvar", "histórico diferente depois de carregar")
	var x := _ctx(cast, "papo", "jogo")
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 99
	r2.seed = 99
	if talk.line("papo", x, r1) != t2.line("papo", x, r2):
		bad("salvar", "fala diferente com a mesma semente depois de carregar")


func _facts(cast: Array, p: Variant, n: int) -> Array:
	var out: Array = []
	for k in n:
		var o: Variant = cast[rng.randi() % cast.size()]
		var z: Variant = cast[rng.randi() % cast.size()]
		if o == p or z == p or z == o:
			continue
		var q: Array = [[p.id, o.id], [o.id, p.id], [o.id, z.id], [p.id], [o.id]][rng.randi() % 5]
		var m := {"tipo": MEMS[rng.randi() % MEMS.size()], "quem": q, "abs": rng.randf_range(1440.0 * 8, 1440.0 * 14), "val": 0.0, "forca": 0.6, "interp": "", "now": 1440.0 * 14.0}
		m["val"] = rng.randf() * (-1.0 if m["tipo"] in RUIM else 1.0)
		m["nomes"] = q.map(func(i: int) -> String: return cast[i].apelido)
		m["dia"] = int(m["abs"] / 1440.0) + 1
		out.append(m)
	return out


func _confessions(cast: Array) -> void:
	var talk := Talk.new()
	talk.set_cast(cast)
	var who := {}
	for p: Variant in cast:
		who[Scene.nick(p)] = p.sexo
	for k in 3000:
		var p: Variant = cast[rng.randi() % cast.size()]
		var f := _facts(cast, p, rng.randi_range(0, 5))
		var c := talk.confession(p, f, rng)
		if c.size() < 3 or c.size() > 6:
			bad("confissão com %d frases" % c.size(), " ".join(c))
		for t: String in c:
			check(t, who, "confissão")
			check_self(t, p.sexo, "confissão")
		var q := talk.question(p, f, rng)
		check(q, who, "pergunta da produção")
		if k < int(opt.get("conf", "4")):
			print("  P: ", q, "\n  ", p.apelido, ": ", " / ".join(c))


func _ev(cast: Array, k: int) -> Dictionary:
	var a := rng.randi() % cast.size()
	var b := (a + 1 + rng.randi() % (cast.size() - 1)) % cast.size()
	var tp: String = MEMS[k % MEMS.size()]
	var q: Array = [a] if tp in ["lider", "prova_venceu", "eliminacao", "campeao", "volta", "bebedeira", "cozinhou", "telefone", "poder", "confessionario", "saudade"] else (range(20) if tp in ["festa", "chegada", "final", "comida_pouca"] else [a, b])
	return {"id": k, "abs": rng.randf() * 90000.0, "tipo": tp, "quem": q, "sala": "S", "forca": 0.7, "tags": {}, "privado": false, "d": {}}


func _media(cast: Array) -> void:
	var talk := Talk.new()
	talk.set_cast(cast)
	var names: Array = cast.map(func(p: Variant) -> String: return p.apelido)
	var who := {}
	for p: Variant in cast:
		who[Scene.nick(p)] = p.sexo
	var show := int(opt.get("posts", "14"))
	for k in 4000:
		var ev := _ev(cast, k / 8)
		var pf: String = ["fa", "hater", "humor", "noticia", "influencer", "analista", "casual", "torcida"][k % 8]
		var t := talk.post(ev, {"tipo": pf, "nome": "@x", "quem": ev["quem"][rng.randi() % mini(2, ev["quem"].size())]}, names, rng)
		check(t, who if not t.contains("#") else {}, "post " + pf, true)
		if k % 8 == 0:
			var h := talk.headline(ev, names, rng)
			var r := talk.recap(ev, names, rng)
			check(h, who, "manchete")
			check(r, who, "resumo")
			if k < show * 8:
				print("  [manchete] ", h, "\n  [resumo] ", r)
		if k < show * 9 and k % 9 == 0:
			print("  [post %s] %s" % [pf, t])


func _presenter(cast: Array) -> void:
	var talk := Talk.new()
	talk.set_cast(cast)
	var who := {}
	for p: Variant in cast:
		who[Scene.nick(p)] = p.sexo
	var seen := {}
	for k in 600:
		var p: Variant = cast[rng.randi() % cast.size()]
		var t := talk.presenter("eliminacao", {"p": p, "dia": 34, "pct": rng.randf_range(0.34, 0.8), "fatos": _facts(cast, p, 5)}, rng)
		check(t, who, "eliminação")
		var n := Talk.sentences(t)
		if n < 6 or n > 10:
			bad("discurso com %d frases" % n, t)
		if not t.contains(p.apelido):
			bad("discurso sem o nome", t)
		seen[t] = 1
		if k < int(opt.get("disc", "2")):
			print("  [eliminação] ", t)
	print("Discursos de eliminação diferentes em 600: ", seen.size())
	if seen.size() < 590:
		bad("discursos repetidos", str(seen.size()))
	for kind: String in ["abertura", "chegada", "prova", "lider", "indicacao", "voto", "paredao", "festa", "castigo", "volta", "quarto_secreto", "salvo", "desistencia", "campeao", "final", "boa_noite", "outra_coisa"]:
		for k in 40:
			var p: Variant = cast[rng.randi() % cast.size()]
			var o: Variant = cast[(p.id + 1) % cast.size()]
			var t := talk.presenter(kind, {"p": p, "alvo": o if k % 2 == 0 else null, "lista": [p.apelido, o.apelido, cast[(p.id + 2) % cast.size()].apelido], "dia": 12, "n": 14, "prova": "Fio da Navalha", "pct": 0.55}, rng)
			check(t, who, "apresentador " + kind)
			if k == 0:
				print("  [%s] %s" % [kind, t])


func _parse() -> void:
	var talk := Talk.new()
	var names := ["Bia", "Rafael", "Tainá", "Diego", "Letícia", "Caio Souza"]
	var l: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/reality/talk_frases.json"))
	var good := 0
	var ab := 0
	var t0 := Time.get_ticks_usec()
	var miss: Array = []
	for x: Array in l:
		var r := talk.parse(x[0], names)
		var okk: bool = r["inter"] in str(x[1]).split("|")
		if okk:
			good += 1
		else:
			miss.append("%s → %s (era %s, conf %.2f)" % [x[0], r["inter"], x[1], r["conf"]])
		if int(r["about"]) == int(x[2]):
			ab += 1
		else:
			miss.append("%s → pessoa %d (era %d)" % [x[0], r["about"], x[2]])
	if opt.has("avulsas"):
		for x: String in FileAccess.get_file_as_string(opt["avulsas"]).split("\n", false):
			print("    %s → %s" % [x, talk.parse(x, names)])
	print("Texto do jogador: %d de %d intenções (%.1f%%), %d pessoas certas, %.2f ms por frase" % [good, l.size(), 100.0 * good / l.size(), ab, (Time.get_ticks_usec() - t0) / 1000.0 / l.size()])
	for m: String in miss:
		print("    ", m)
	if l.size() < 120 or float(good) / l.size() < 0.9 or float(ab) / l.size() < 0.9:
		bad("texto do jogador", "%d/%d intenções, %d pessoas" % [good, l.size(), ab])


func _llm() -> void:
	var n := Llm.new()
	add_child(n)
	var got: Array = []
	var cb := func(t: String) -> void: got.append(t)
	n.refine("papo", {}, "Tá frio hoje.", cb)
	if got != ["Tá frio hoje."]:
		bad("servidor local", "desligado devia devolver na hora")
	for u: String in ["http://exemplo.com/v1", "https://127.0.0.1.exemplo.com/", "http://127.0.0.1@exemplo.com/", "http://10.0.0.2:11434/", "http://localhost.exemplo.com/"]:
		if n.configure(true, u):
			bad("servidor local", "aceitou " + u)
	if not n.configure(true, "http://127.0.0.1:9/v1/chat/completions"):
		bad("servidor local", "recusou a própria máquina")
	got.clear()
	n.refine("papo", {}, "Tá quente hoje.", cb)
	var t0 := Time.get_ticks_msec()
	while got.is_empty() and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	if got != ["Tá quente hoje."]:
		bad("servidor local", "sem servidor devia devolver a fala original")
	# servidor de mentira na própria máquina: a resposta tem de chegar, limpa, e ficar guardada
	var srv := TCPServer.new()
	var port := 18943
	while srv.listen(port, "127.0.0.1") != OK and port < 18960:
		port += 1
	n.configure(true, "http://127.0.0.1:%d/v1/chat/completions" % port)
	for turn in 2:
		got.clear()
		n.refine("papo", {}, "Tá abafado hoje.", cb)
		var peer: StreamPeerTCP = null
		var t1 := Time.get_ticks_msec()
		while got.is_empty() and Time.get_ticks_msec() - t1 < 8000:
			if peer == null and srv.is_connection_available():
				peer = srv.take_connection()
			if peer != null:
				peer.poll()
				if peer.get_available_bytes() > 0:
					peer.get_data(peer.get_available_bytes())
					var b := "{\"choices\":[{\"message\":{\"content\":\"\\\"Que abafado, credo.\\\"\"}}]}".to_utf8_buffer()
					peer.put_data(("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % b.size()).to_utf8_buffer())
					peer.put_data(b)
			await get_tree().process_frame
		if got != ["Que abafado, credo."]:
			bad("servidor local", "resposta %d não chegou: %s" % [turn, got])
	srv.stop()
	if Llm.clean("{\"choices\":[{\"message\":{\"content\":\"\\\"Tá um gelo hoje, hein?\\\"\"}}]}", "Tá frio hoje.") != "Tá um gelo hoje, hein?" or Llm.clean("lixo", "x") != "":
		bad("servidor local", "limpeza da resposta")
	print("Adaptador local: desligado, recusa de fora, sem servidor, com servidor e cache conferidos (%d ms)" % (Time.get_ticks_msec() - t0))
