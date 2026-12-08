extends SceneTree
## Sonda de tradução do texto que o jogo monta sozinho: deixa um mundo andar N semanas no idioma
## pedido, junta tudo o que fica guardado em português (matérias e bastidores do Combate, notícias,
## caixa de entrada, diário e conselhos do assistente, reinados, lutas e cartas da história) e passa
## cada frase pela tradução como a tela faz. Imprime o que voltou sem tradução (SEM) e o que voltou
## com português no meio (MEIO). O tools/i18n_check.py só prova que a chave existe; frase colada,
## molde que nunca casa e pedaço esquecido só aparecem aqui.
## godot --headless --path . --script res://tools/i18n_world_probe.gd -- --lang=en [--weeks=60] [--role=presidente] [--seed=2027] [--all]

const PT := ["não", "uma", "com", "é", "já", "foi", "vai", "seu", "sua", "ele", "ela", "dele", "dela", "pelo", "pela", "nos", "ao",
	"às", "são", "luta", "lutas", "cinturão", "cinturões", "vitória", "vitórias", "venceu", "anos", "ainda", "depois", "agora",
	"campeão", "campeã", "mês", "meses", "em", "na", "no", "os", "as", "um", "que", "por", "para", "mais", "sem", "tem", "quer",
	"esse", "essa", "isso", "quem", "onde", "quando", "como", "muito", "também", "só", "até", "entre", "sobre", "desde", "cada",
	"todo", "toda", "outro", "outra", "hoje", "noite", "vez", "vezes", "fez", "faz", "ser", "está", "estão", "foram", "pode",
	"deve", "tudo", "nada", "melhor", "maior", "primeiro", "primeira", "semana", "semanas", "contra", "há", "nem", "mas", "ou",
	"se", "à", "dias", "ano", "equipe", "academia", "lutador", "lutadora", "nocaute", "decisão", "round", "rounds",
	"sudeste", "nordeste", "sul", "norte"]
## Palavras da lista que também existem no idioma (não contam como português).
const SAME := {
	"en": ["no", "as", "round", "rounds", "a"],
	"es": ["no", "que", "por", "para", "nos", "como", "cada", "todo", "toda", "entre", "sobre", "desde", "nada", "vez", "ser",
		"meses", "se", "contra", "semana", "semanas", "academia", "round", "rounds", "mayor", "a", "está", "están", "sin",
		"sudeste", "nordeste", "norte"],
	"de": ["um", "round", "rounds", "a"],
	"fr": ["que", "entre", "nos", "mais", "se", "ou", "à", "round", "rounds", "a"],
	"ru": [], "zh": [],
}
## Minúsculas latinas que aparecem em nomes próprios (não contam em russo e chinês).
const NAME_BITS := ["de", "da", "do", "dos", "das", "van", "von", "der", "den", "del", "la", "le", "el", "al", "bin", "di", "du", "vs"]
const START := ["Não", "Uma", "Com", "Já", "Foi", "Ainda", "Depois", "Agora", "Quem", "Quando", "Hoje", "Um", "Em", "Na", "No", "Os", "As", "Para", "Por", "Mais", "Sem"]

var _word_re := RegEx.create_from_string("\\p{L}+")
var _latin_low_re := RegEx.create_from_string("(?<![\\p{L}'’.-])[a-zà-ÿ]{3,}(?![\\p{L}'’-])")


func _initialize() -> void:
	var lang := "en"
	var weeks := 60
	var role := "empresario"
	var seed_v := 2027
	var all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			lang = a.substr(7)
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--role="):
			role = a.substr(7)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a == "--all":
			all = true
	I18n.apply(lang)
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("Liga Teste", "LT", "BRA", Color("#B3262E"), Color("#F1F0EC"), 2000000.0, seed_v)
	else:
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
		var r := RandomNumberGenerator.new()
		r.seed = seed_v
		var cand := StaffMarket.make(w, "assistente", 60.0, r)
		w.staff_market.append(cand)
		StaffMarket.hire(w, cand)
	w.tut["on"] = false
	var texts := {}
	_gather(w, texts)
	for i in weeks:
		# Metade do tempo o assistente decide tudo (diário), na outra metade ele só aconselha.
		if role != "presidente" and i % 12 == 0:
			Assistant.set_all(w, i % 24 == 0)
		Career.advance_week(w, false)
		for b: Bout in Career.pending_user_bouts(w):
			if b.week < w.week:
				Career.simulate(w, b)
		_gather(w, texts)
	var miss := 0
	var half := 0
	var keys: Array = texts.keys()
	keys.sort()
	for s: String in keys:
		var out := I18n.t(s)
		var why := ""
		if out == s:
			if _looks_pt(s, lang):
				why = "SEM "
				miss += 1
		elif _looks_pt(out, lang):
			why = "MEIO"
			half += 1
		if why != "":
			print("%s [%s] %s\n       → %s" % [why, String(texts[s]), s, out])
		elif all:
			print("ok   [%s] %s\n       → %s" % [String(texts[s]), s, out])
	print("\n%s %s, %d semanas: %d textos, %d sem tradução, %d com português no meio" % [lang, role, weeks, keys.size(), miss, half])
	I18n.apply("pt")
	quit()


func _add(texts: Dictionary, where: String, s: Variant) -> void:
	var t := String(s)
	if t != "" and not texts.has(t):
		texts[t] = where


func _gather(w: GameWorld, texts: Dictionary) -> void:
	for ed: Dictionary in Combate.editions(w):
		for a: Dictionary in ed.get("a", []):
			_add(texts, "matéria " + String(a["k"]), a["t"])
			_add(texts, "matéria " + String(a["k"]), a["l"])
			for p: String in a["p"]:
				_add(texts, "matéria " + String(a["k"]), p)
		for g: Dictionary in ed.get("g", []):
			_add(texts, "bastidor", g["t"])
	for l: Dictionary in Combate.lists(w):
		_add(texts, "lista", l["t"])
		for row: Array in l["rows"]:
			_add(texts, "lista", row[2])
	for n: Dictionary in w.news:
		_add(texts, "notícia", n["text"])
	for m: Dictionary in w.inbox:
		_add(texts, "caixa de entrada", m["t"])
		_add(texts, "caixa de entrada", m["x"])
		_add(texts, "remetente", m["from"])
	for e: Dictionary in w.assist.get("log", []):
		_add(texts, "diário", e["t"])
	for a: Dictionary in Assistant.advice(w, 12):
		_add(texts, "conselho", a["t"])
	if w.week > 1 and w.week % 26 != 0:
		return
	for div: String in w.champions.keys():
		for r: Dictionary in History.reigns(w, div):
			_add(texts, "reinado", r.get("how", ""))
			_add(texts, "reinado", r.get("event", ""))
			var fim: Variant = r.get("fim", null)
			if fim is Dictionary:
				var ft := String((fim as Dictionary).get("txt", ""))
				if ft != "":
					_add(texts, "reinado", ft.substr(0, 1).to_upper() + ft.substr(1) + ".")
			elif fim is String and String(fim) != "":
				# A tela mostra o motivo com maiúscula e ponto final.
				_add(texts, "reinado", String(fim).substr(0, 1).to_upper() + String(fim).substr(1) + ".")
	for e: Array in History.memorable(w):
		_add(texts, "luta marcante", History.note_of(e))
	for t: Dictionary in History.tournaments(w):
		_add(texts, "torneio", t["text"])
		_add(texts, "torneio", t["note"])
		_add(texts, "torneio", t["event"])
	for it: Dictionary in History.fights():
		_add(texts, "luta da história", History.fight_how(it))
	for era: Dictionary in History.eras():
		_add(texts, "era", era.get("nome", ""))
		_add(texts, "era", era.get("texto", ""))
	_add(texts, "organização", History.org().get("texto", ""))
	for key: String in History.legends():
		for line: Variant in (History.legend(key) as Dictionary).get("bio", []):
			_add(texts, "lenda", line)
	for h: Dictionary in w.hall:
		_add(texts, "hall", h.get("text", h.get("txt", "")))
	for a: Dictionary in w.awards:
		_add(texts, "prêmio", a.get("text", a.get("txt", "")))


func _looks_pt(s: String, lang: String) -> bool:
	if lang in ["ru", "zh"]:
		for m in _latin_low_re.search_all(s):
			if not m.get_string() in NAME_BITS:
				return true
		return false
	var same: Array = SAME.get(lang, [])
	var first := true
	for m in _word_re.search_all(s):
		var wd := m.get_string()
		if wd == wd.to_lower():
			if wd in PT and not wd in same:
				return true
		elif first and wd in START and not wd.to_lower() in same:
			return true
		first = false
	return false
