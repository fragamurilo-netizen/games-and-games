class_name Tastes
extends RefCounted
## O que cada pessoa é por dentro, fora do que a ficha guarda: gostos, manias, passado, opinião
## sobre qualquer assunto. Nada aqui é sorteado na hora: sai do id da pessoa, dos traços e da
## vida dela, então a resposta de hoje combina com a de amanhã. Conteúdo em data/ia/papo.

static var topics: Dictionary = {}     # id -> assunto (assuntos.json)
static var facts: Dictionary = {}      # saberes.json
static var index: Dictionary = {}      # palavra sem acento -> assunto
static var _by_cat: Dictionary = {}    # categoria do léxico -> assunto

const SIGNS := [["capricórnio", 20], ["aquário", 19], ["peixes", 21], ["áries", 20], ["touro", 21], ["gêmeos", 21], ["câncer", 23], ["leão", 23], ["virgem", 23], ["libra", 23], ["escorpião", 22], ["sagitário", 22]]
const MONTHS := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]


static func boot() -> void:
	if not topics.is_empty():
		return
	Language.boot()
	topics = DB._read("ia/papo/assuntos.json", {})
	topics.erase("_doc")
	facts = DB._read("ia/papo/saberes.json", {})
	for id: String in topics:
		for w: String in str(topics[id].p).split(" ", false):
			var key := w.trim_suffix("_").replace("_", " ").replace("-", " ")
			if w.ends_with("_"):
				if not index.has(key):
					index[key] = id        # palavra dividida com outro assunto: o primeiro fica
			else:
				index[key] = id
		for c: String in topics[id].c:
			_by_cat[c] = id


static func roll(e: Employee, salt: String) -> float:
	return float(absi(hash("%s|%s" % [e.id, salt])) % 10007) / 10007.0


static func pick(e: Employee, list: Array, salt: String) -> String:
	return "" if list.is_empty() else str(list[int(roll(e, salt) * list.size()) % list.size()])


## Fato fixo ("medo", "bairro"...) ou do dia ("ontem", "dormiu"...).
static func fact(e: Employee, key: String, day := 0) -> String:
	boot()
	if facts.pessoal.has(key):
		return pick(e, facts.pessoal[key], key)
	if facts.diario.has(key):
		return pick(e, facts.diario[key], "%s|%d" % [key, day])
	return ""


## [item, motivo] do favorito da pessoa numa categoria.
static func fav(e: Employee, key: String) -> Array:
	boot()
	var own := str(e.vida.get({"comida": "comida", "musica": "musica"}.get(key, "_"), ""))
	if own != "":
		return [own, "é o que eu peço sem olhar o cardápio" if key == "comida" else "é o que toca no meu fone o dia inteiro"]
	var list: Array = facts.favoritos.get(key, [])
	if list.is_empty():
		return ["", ""]
	var p := pick(e, list, "fav|" + key).split("|")
	return [p[0], p[1] if p.size() > 1 else ""]


static func birthday(e: Employee) -> Array:
	var month := int(roll(e, "mes") * 12) % 12
	return [1 + int(roll(e, "dia") * 28) % 28, month]


static func sign_of(e: Employee) -> String:
	var b := birthday(e)
	var m := int(b[1])
	return SIGNS[m][0] if int(b[0]) < int(SIGNS[m][1]) else SIGNS[(m + 1) % 12][0]


# ------------------------------------------------------------------ assuntos e opiniões

## Assunto de uma oração: palavra exata primeiro, depois a categoria do núcleo.
static func topic_of(f: Dictionary) -> String:
	boot()
	var best := ""
	# "amo cachorro" é sobre cachorro, e "curte rock" é sobre rock: o verbo só diz o quanto.
	var feel: bool = (f.get("cls", "") in ["gostar", "odiar"] or f.get("verb", "") in ["curtir", "preferir"]) and not f.get("obj", []).is_empty()
	for t: Dictionary in (f.obj if feel else f.get("toks", [])):
		if t.pos in ["ps", "po", "prep", "det", "qu", "poss", "conj", "adv", "nome", "."]:
			continue
		var n := str(t.n)
		var id := _lookup(n)
		if id == "" and t.has("verb") and t.get("lean", "") == "v":
			id = _lookup(str(t.verb[0][0]))
		if id != "" and (best == "" or best in ["trabalho", "colega", "escritorio", "casa", "tempo_idade"]):
			best = id
	if best == "" and f.get("core", "") != "":
		for c: String in f.get("cats", []):
			if _by_cat.has(c):
				return _by_cat[c]
	return best


static func _lookup(n: String) -> String:
	for form: String in [n, n.trim_suffix("s"), n.trim_suffix("es"), n.trim_suffix("oes") + "ao"]:
		if form.length() > 2 and index.has(form):
			return index[form]
	return ""


## -1 odeia, 0 tanto faz, 1 gosta. Traço puxa, o resto é da pessoa.
static func leaning(e: Employee, id: String) -> float:
	boot()
	var t: Dictionary = topics.get(id, {})
	var s := roll(e, "gosto|" + id) * 1.7 - 0.72
	for k: String in t.get("t", {}):
		s += (e.t(k) - 0.5) * 2.0 * float(t.t[k])
	for g: Variant in e.vida.get("gostos", []):
		if str({"futebol": "futebol", "corrida": "academia", "academia": "academia", "games": "jogo", "leitura": "livro", "series": "filme", "culinaria": "comida",
				"musica": "musica", "viagem": "viagem", "plantas": "planta", "fotografia": "arte", "religiao": "religiao", "balada": "festa", "cachorros": "bicho",
				"investimentos": "dinheiro", "artesanato": "arte", "carros": "carro", "politica": "politica"}.get(str(g), "")) == id:
			s += 1.6
	if id in ["cachorro", "gato"] and str(e.vida.get("pet", "")).to_lower().contains(id):
		s += 1.5
	if id == "cafe" and str(e.vida.get("cafe", "")).to_lower().contains("não"):
		s -= 1.6
	if id == "bebida" and e.t("excessos") < 0.2:
		s -= 0.7
	return s


static func stance(e: Employee, id: String) -> String:
	var s := leaning(e, id)
	return "gosta" if s > 0.30 else ("odeia" if s < -0.24 else "tanto_faz")


## Gosto por uma coisa solta (sem assunto cadastrado): sim, não ou talvez, sempre igual.
static func thing(e: Employee, word: String, val := 0) -> String:
	var r := roll(e, "coisa|" + word) + val * 0.35
	return "sim" if r > 0.42 else ("nao" if r < 0.24 else "talvez")


## Escolha entre duas opções: [vencedora, assunto ou ""].
static func prefer(e: Employee, a: String, b: String) -> Array:
	var best := a
	var id := ""
	var score := -INF
	for x: String in [a, b]:
		var topic := ""
		for w: String in Language.strip(x).split(" ", false):
			var got := _lookup(w)
			if got != "":
				topic = got
		var s := roll(e, "prefere|" + Language.strip(x)) + (leaning(e, topic) * 0.6 if topic != "" else 0.0)
		if s > score:
			score = s
			best = x
			id = topic
	return [best, id]
