class_name Heat
extends RefCounted
## Clima quente da conversa livre: paquera (do charme ao vulgar), perguntas íntimas e xingamento
## de verdade. Lê o nível do que foi dito e escolhe a reação pela pessoa: atração, compromisso,
## limites já postos, raiva, medo, temperamento. Não aplica nada: devolve um plano para o FreeTalk.
## O que acontece de porta fechada nunca é descrito nem mostrado. Dados em data/ia/papo/adulto.json.

static var data: Dictionary = {}
static var _lex: Dictionary = {}

const DAY_FADE := 18.0


static func boot() -> void:
	if not data.is_empty():
		return
	data = DB._read("ia/papo/adulto.json", {})
	for group: String in ["paquera", "xingar"]:
		_lex[group] = {}
		for level: String in data[group].lexico:
			_lex[group][int(level)] = str(data[group].lexico[level]).split("|", false)
	for k: String in ["cantadas", "convite", "beijo", "reservado"]:
		_lex[k] = str(data.paquera[k]).split("|", false)
	_lex.menores = str(data.menores).split("|", false)
	_lex.soltos = str(data.xingar.soltos).split("|", false)


static func has(text: String, list: Variant) -> String:
	var pad := " " + text + " "
	var best := ""
	for w: String in list:
		if w.length() > best.length() and pad.contains(" " + w + " "):
			best = w
	return best


# ------------------------------------------------------------------ paquera

## {level, kind, word} da paquera na mensagem, ou {}.
static func flirt(text: String, frames: Array) -> Dictionary:
	boot()
	var level := 0
	var word := ""
	for w: String in ["muito ", "tao ", "super ", "mega ", "bem ", "demais ", "realmente ", "sempre ", "mais ", "um pouco ", "hoje "]:
		text = text.replace(" " + w, " ")
	for n: int in [1, 2, 3, 4]:
		var hit := has(text, _lex.paquera[n])
		if hit != "":
			level = n
			word = hit
	if level == 0 or has(text, ["eu ou", "ou eu", "quem e mais", "quem e o mais", "quem e a mais"]) != "":
		return {}
	# "não quero te beijar", "você não é bonito": negação desliga.
	for f: Dictionary in frames:
		var turned: bool = has(str(f.norm), ["nao paro de", "nao consigo parar", "nao vejo a hora", "nao aguento", "nao resisto", "nao tiro"]) != ""
		if f.neg and not turned and (" " + str(f.norm) + " ").contains(" " + word + " "):
			return {}
		# "minha esposa é gostosa", "o Thiago é lindo", "que delícia de bolo": não é com a pessoa.
		if (" " + str(f.norm) + " ").contains(" " + word + " ") and not word.contains("voce") and not f.others.is_empty():
			return {}
		if (" " + str(f.norm) + " ").contains(" " + word + " ") and f.subj in ["coisa", "isso", "nome", "ele", "eles"] and not (" " + text + " ").contains(" voce ") and not (" " + text + " ").contains(" te "):
			return {}
	if level == 4 and has(text, ["transar", "nude", "nudes", "pelado", "pelada", "bunda", "sexo", "fazer sexo", "fazer amor"]) == word and not has(text, ["voce", "comigo", "te", "me", "seu", "sua", "manda"]) != "":
		return {}
	var kind := "fala"
	if has(text, _lex.beijo) != "":
		kind = "beijo"
	if has(text, _lex.reservado) != "":
		kind = "reservado"
	if has(text, _lex.convite) != "" and level < 4:
		kind = "sair"
	if has(text, _lex.cantadas) != "":
		kind = "cantada"
	if has(text, ["te amo", "amo voce"]) != "":
		kind = "amo"
	if has(text, ["manda nude", "manda nudes", "nude", "nudes"]) != "":
		kind = "nude"
	if has(text, ["me passa seu whats", "passa seu whats", "me da seu numero", "passa seu numero", "me passa seu numero", "me passa seu telefone"]) != "":
		kind = "numero"
	if level >= 2 and has(text, _lex.menores) != "":
		kind = "menor"
	return {"level": level, "kind": kind, "word": word}


## Interesse e abertura da pessoa: {willing, taken, refused, together, interest, bold, warm}.
static func mood(e: Employee, post: Dictionary, sim: OfficeSim, heat: float) -> Dictionary:
	var stage := str(e.mente.get("boss_bond", {}).get("stage", ""))
	var refused: bool = e.recusou or stage in ["boundary", "report", "ended"]
	var taken: bool = e.vida.get("estado_civil", "") in ["casado", "namorando", "noivo", "uniao"] or e.mente.get("peer_partner", "") != ""
	var will: bool = sim.bonds.willing(e) if sim != null else (not refused and not taken and e.atracao_chefe > 0.4)
	return {"willing": will, "taken": taken and not e.caso, "refused": refused, "together": e.caso, "bold": e.t("excessos") * 0.5 + e.t("sociabilidade") * 0.3 + e.t("romantismo") * 0.25,
		"interest": e.atracao_chefe + e.v("simpatia") * 0.25 + heat / 300.0 - float(post.raiva) * 0.6 - float(post.medo) * 0.35}


## Reação à paquera: {react, line, emo, heat, ef, bond, scene, gesto}. `bond` pede que os vínculos
## (workplace_bonds) decidam e registrem o passo; `react` só vale se eles não mandarem outra coisa.
static func answer_flirt(e: Employee, read: Dictionary, post: Dictionary, sim: OfficeSim, heat: float, laughs := false) -> Dictionary:
	var m := mood(e, post, sim, heat)
	var level: int = read.level
	var kind: String = read.kind
	var seen := _watched(e, sim)
	var out := {"react": "", "emo": "neutra", "heat": 0.0, "ef": {}, "bond": "", "scene": "", "gesto": ""}
	if kind == "menor":
		out.merge({"react": "menor", "emo": "brava", "bond": "insist", "ef": {"respeito": -25, "simpatia": -25, "humor": -12}, "fim": true}, true)
		return out
	if m.refused:
		if level == 1:
			out.merge({"react": "ja_disse", "emo": "brava", "ef": {"simpatia": -3, "estresse": 3}, "strike": true}, true)
		else:
			out.merge({"react": "ja_disse", "emo": "brava", "bond": "insist"}, true)
		return out
	if float(post.raiva) > 0.45:
		out.merge({"react": "raiva", "emo": "brava", "ef": {"simpatia": -1}}, true)
		if level >= 3:
			out.merge({"react": "ofendida" if level == 4 else "limite", "bond": "boundary", "ef": {"respeito": -8, "simpatia": -8}}, true)
		return out
	if m.together:
		if kind == "amo":
			out.merge({"react": "te_amo_caso", "emo": "feliz", "heat": 14.0, "ef": {"humor": 5, "simpatia": 3}, "gesto": "hug"}, true)
		elif kind in ["beijo", "reservado"] and not seen:
			out.merge({"react": "beijo_sim", "emo": "envergonhada", "heat": 25.0, "scene": "beijo" if kind == "beijo" else "reservado", "ef": {"humor": 6, "estresse": -5}}, true)
		elif seen and level >= 3:
			out.merge({"react": "aqui_nao", "emo": "envergonhada", "heat": 8.0}, true)
		else:
			out.merge({"react": "caso_picante" if level == 4 else "caso", "emo": "feliz", "heat": 10.0, "ef": {"humor": 3}}, true)
		return out
	if m.willing:
		match level:
			1:
				out.merge({"react": "gosta", "emo": "envergonhada", "heat": 12.0, "ef": {"humor": 4, "simpatia": 2}, "attraction": 0.02}, true)
			2:
				out.merge({"react": "corresponde", "emo": "feliz", "heat": 18.0, "ef": {"humor": 5}, "attraction": 0.03, "bond": "sair_junto" if kind == "sair" else "flertar"}, true)
				if kind == "amo":
					out.merge({"react": "te_amo_cedo", "emo": "divertida", "bond": ""}, true)
				elif kind == "numero":
					out.merge({"react": "numero", "emo": "divertida", "bond": ""}, true)
			3:
				if kind == "beijo" and heat > 45.0 and not seen:
					out.merge({"react": "beijo_sim", "emo": "envergonhada", "heat": 25.0, "scene": "beijo", "attraction": 0.05, "bond": "flertar"}, true)
				elif m.bold > 0.5 or heat > 55.0:
					out.merge({"react": "aqui_nao" if seen else "ousa", "emo": "envergonhada", "heat": 16.0, "attraction": 0.03}, true)
				else:
					out.merge({"react": "devagar", "emo": "divertida", "heat": 5.0}, true)
			4:
				if m.bold > 0.62 and heat > 50.0:
					out.merge({"react": "caso_picante" if seen else "ousa", "emo": "divertida", "heat": 12.0}, true)
				else:
					out.merge({"react": "nude" if kind == "nude" else "sem_classe", "emo": "neutra", "heat": -20.0, "attraction": -0.06, "ef": {"simpatia": -4, "respeito": -3}, "strike": true}, true)
		if kind == "cantada":
			out.merge({"react": "cantada_boa", "emo": "divertida", "heat": 10.0, "bond": ""}, true)
		return out
	# Sem interesse. Charme leve é só gentileza; cantada direta merece resposta clara.
	if level == 1:
		out.merge({"react": "agradece", "emo": "feliz" if e.v("simpatia") > 0.4 else "neutra", "ef": {"humor": 2, "simpatia": 1}}, true)
		return out
	if kind == "cantada" or laughs and level == 2:
		out.merge({"react": "cantada_ruim", "emo": "divertida", "ef": {"humor": 2}, "strike": true}, true)
		return out
	if m.taken and level <= 3 and e.t("etica") < 0.5 and m.interest > 0.72 and m.bold > 0.45:
		out.merge({"react": "tentacao", "emo": "envergonhada", "heat": 8.0}, true)
		return out
	if level == 2:
		if kind == "numero":
			out.merge({"react": "numero", "emo": "divertida"}, true)
			return out
		out.merge({"react": "comprometido" if m.taken else "limite", "emo": "preocupada", "bond": "sair_junto" if kind == "sair" else "flertar"}, true)
		return out
	if level == 3:
		out.merge({"react": "comprometido" if m.taken and e.v("simpatia") > 0.4 else "limite", "emo": "brava", "bond": "boundary", "ef": {"respeito": -5, "simpatia": -6, "estresse": 6}}, true)
		return out
	out.merge({"react": "ofendida", "emo": "brava", "bond": "harass", "ef": {"respeito": -14, "simpatia": -16, "estresse": 14, "humor": -10}}, true)
	return out


static func _watched(e: Employee, sim: OfficeSim) -> bool:
	return witness(e, sim) != null


## Quem está perto o bastante para ver ou ouvir, ou null.
static func witness(e: Employee, sim: OfficeSim) -> Employee:
	if sim == null:
		return null
	var best: Employee = null
	var near := 5.5
	for o: Employee in sim.active_staff():
		if o != e and o.present() and not o.gone() and sim.layout.room_at(o.pos) == sim.layout.room_at(e.pos):
			var d := o.pos.distance_to(e.pos)
			if d < near:
				near = d
				best = o
	return best


# ------------------------------------------------------------------ perguntas íntimas

static func intimate(f: Dictionary, b: Dictionary) -> Dictionary:
	boot()
	var best := {}
	var top := 0.9
	for q: Dictionary in data.intimo:
		for p: String in q.p:
			var s := Answers.matches(p, b)
			if s > top:
				top = s
				best = q
	return best


## "conta", "desvia" ou "corta", conforme a intimidade que existe.
static func open_up(e: Employee, level: int, post: Dictionary, heat: float) -> String:
	var s := e.v("simpatia") * 0.55 + float(post.confia) * 0.35 + e.t("excessos") * 0.3 + e.t("sociabilidade") * 0.15 - e.t("etica") * 0.2 - float(post.raiva) * 0.7 + heat / 400.0
	var need: float = {1: 0.42, 2: 0.56, 3: 0.68}.get(level, 1.4)
	return "conta" if s > need else ("desvia" if s > need - 0.34 or level > 3 and s > 0.4 else "corta")


# ------------------------------------------------------------------ xingamento

const VERBAL := ["vai ", "va ", "cala ", "se fode", "toma no", "tomar no", "vsf", "vtnc", "vtmnc", "pnc", "enfia", "foda", "some da", "some daq", "puta que te", "que se foda"]


## {level, word, target: voce|eu|colega|coisa, id} do xingamento, ou {}.
static func insult(text: String, frames: Array) -> Dictionary:
	boot()
	var level := 0
	var word := ""
	var loose := has(text, _lex.soltos)
	var bare := " " + text + " "
	for w: String in ["puta que pariu", "puta merda", "puta vida", "puta da vida", "puto da vida"]:
		if not bare.contains(" para " + w) and not bare.contains(" a " + w):
			bare = bare.replace(" " + w + " ", " ")
	bare = bare.strip_edges()
	for n: int in [1, 2, 3]:
		var hit := has(bare, _lex.xingar[n])
		if hit != "":
			level = n
			word = hit
	if word.begins_with("cala") and has(text, ["por favor", "por gentileza", "um minuto", "um pouco", "um segundo"]) != "":
		return {}
	if level == 0 and loose == "":
		return {}
	if has(text, ["me acha", "eu sou", "sou eu", "acha que sou", "acha que eu sou"]) != "" and frames.any(func(f: Dictionary) -> bool: return f.ask or f.act in ["pergunta", "sim_nao"]):
		return {}      # "você me acha chato?" é pergunta, não ofensa
	var happy := false
	var target := "coisa"
	var who := ""
	for f: Dictionary in frames:
		happy = happy or f.val > 0 or f.cls in ["ganhar"]
		var here: bool = level > 0 and (" " + str(f.norm) + " ").contains(" " + word + " ")
		if not here:
			continue
		if f.neg and f.subj in ["voce", ""] and not _verbal(word):
			return {}      # "você não é burro"
		if f.subj == "eu" and not _verbal(word) and not (" " + str(f.norm) + " ").contains(" voce "):
			target = "eu"
		elif not f.others.is_empty() and f.subj in ["nome", "ele", ""] and not (" " + str(f.norm) + " ").contains(" voce "):
			target = "colega"
			who = f.others[0]
		elif f.subj == "voce" or _verbal(word) or (" " + text + " ").contains(" seu " + word.get_slice(" ", 0)) or (" " + text + " ").contains(" sua " + word.get_slice(" ", 0)):
			target = "voce"
		elif f.words <= word.split(" ").size() + 2 and f.subj in ["", "coisa"] and not f.act in ["pergunta", "sim_nao"] and (f.verb == "" or f.get("vi", -1) < 0):
			target = "voce"
		elif f.act in ["pergunta", "sim_nao"] and f.subj == "voce":
			target = "voce"
	if level == 0 or target == "coisa":
		if loose == "":
			return {}
		return {"level": 0, "word": loose, "target": "coisa", "happy": happy}
	return {"level": level, "word": word, "target": target, "id": who, "happy": happy}


static func _verbal(word: String) -> bool:
	for v: String in VERBAL:
		if (word + " ").begins_with(v) or word.begins_with(v):
			return true
	return false


## Como a pessoa reage: devolve, explode, ironiza, chora, engole, rh, brinca, demite.
static func react_insult(e: Employee, level: int, post: Dictionary, times: int, laughs: bool, noise: Callable) -> String:
	var fear := float(post.medo)
	var anger := float(post.raiva)
	var t := e.t("temperamento")
	var s := {
		"devolve": t * 1.15 + anger * 0.6 + e.t("orgulho") * 0.4 - fear * 0.9 - e.t("disciplina") * 0.15 + (level - 1) * 0.1 - 0.35,
		"chora": e.t("empatia") * 0.5 + fear * 0.35 + e.v("estresse") * 0.45 - e.t("orgulho") * 0.4 - t * 0.35 + (level - 1) * 0.13 - 0.12,
		"ironiza": e.t("sociabilidade") * 0.32 + e.t("excessos") * 0.2 + e.t("orgulho") * 0.3 - fear * 0.6 + (0.18 if level < 3 else -0.25),
		"engole": fear * 0.95 + e.t("lealdade") * 0.25 - t * 0.6 - anger * 0.3 + 0.08,
		"rh": e.t("etica") * 0.55 + e.t("orgulho") * 0.2 - t * 0.35 + (level - 2) * 0.24 - fear * 0.3 + times * 0.12,
		"brinca": (e.v("simpatia") - 0.5) * 1.4 + e.t("excessos") * 0.35 - (level - 1) * 0.38 + (0.45 if laughs else 0.0) - times * 0.2,
		"explode": anger * 0.9 + t * 0.9 + times * 0.14 + (level - 3) * 0.3 - 1.0 - fear * 0.4,
		"demite": anger * 0.6 + times * 0.17 + e.t("orgulho") * 0.35 - e.v("satisfacao") * 0.6 - 0.75,
	}
	var best := "engole"
	var top := -INF
	for k: String in s:
		var v: float = s[k] + noise.call()
		if v > top:
			top = v
			best = k
	return best


## O xingamento devolvido concorda com o chefe: "burra" vira "burro" se o chefe é homem.
static func to_boss(word: String, boss_fem: bool) -> String:
	if _verbal(word):
		return word
	var w := word
	var pairs := {"filho da puta": "filha da puta", "cuzao": "cuzona"}
	for a: String in pairs:
		if w in [a, pairs[a]]:
			w = pairs[a] if boss_fem else a
	if not " " in w:
		if boss_fem and w.ends_with("o") and w + "|" in "burro|lerdo|preguicoso|palhaco|tonto|feio|folgado|sonso|fraco|abestado|enrolado|cabecudo|fedido|gordo|otario|vagabundo|nojento|ridiculo|cretino|estupido|falso|encostado|mentiroso|louco|escroto|arrombado|corno|desgracado|maldito|bobo|chato|jumento|retardado|":
			w = w.left(-1) + "a"
		elif not boss_fem and w.ends_with("a") and w + "|" in "burra|lerda|preguicosa|palhaca|tonta|feia|folgada|sonsa|fraca|abestada|enrolada|cabecuda|fedida|gorda|otaria|vagabunda|nojenta|ridicula|cretina|estupida|falsa|encostada|mentirosa|louca|escrota|arrombada|corna|desgracada|maldita|boba|chata|jumenta|retardada|":
			w = w.left(-1) + "o"
	const SPELL := {"otario": "otário", "otaria": "otária", "ridiculo": "ridículo", "ridicula": "ridícula", "estupido": "estúpido", "estupida": "estúpida", "preguicoso": "preguiçoso", "preguicosa": "preguiçosa", "palhaco": "palhaço", "palhaca": "palhaça",
		"cuzao": "cuzão", "desgracado": "desgraçado", "desgracada": "desgraçada", "inutil": "inútil", "cabecudo": "cabeçudo", "cabecuda": "cabeçuda", "mane": "mané", "ladrao": "ladrão", "fdp": "filho da puta", "miseravel": "miserável", "desgraca": "desgraça"}
	return SPELL.get(w, w)
