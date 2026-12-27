class_name Regulamento
extends RefCounted
## Regulamentos por edição dos Jogos (data/regulamentos.json). Cada edição guarda só o que muda em relação à anterior a
## ela na lista, então a regra de 2008 vale até alguém dizer que mudou.
## `Regulamento.r("mesa", "pontos", 11)` lê uma regra; `Regulamento.formato(ev)` diz as fases da prova.

const ATUAL := "2028"
static var ano := ATUAL
static var _d := {}
static var _junto := {}            # "edição|parte" -> dicionário já somado


static func dados() -> Dictionary:
	if _d.is_empty():
		_d = DB.read("regulamentos")
	return _d


static func anos() -> Array:
	var l: Array = dados().get("edicoes", {}).keys()
	l.sort()
	return l


static func edicao() -> Dictionary:
	return dados().get("edicoes", {}).get(ano, {})


## Soma uma parte ("regras", "torneios" ou "fases") desde a edição mais antiga até a escolhida.
static func _soma(parte: String) -> Dictionary:
	var chave := ano + "|" + parte
	if _junto.has(chave):
		return _junto[chave]
	var out := {}
	for a: String in anos():
		if a > ano:
			break
		var rs: Dictionary = dados()["edicoes"][a].get(parte, {})
		for m: String in rs:
			if parte == "regras":
				if not out.has(m):
					out[m] = {}
				(out[m] as Dictionary).merge(rs[m], true)
			else:
				out[m] = rs[m]         # torneio e fases mudam por inteiro
	_junto[chave] = out
	return out


## Uma regra da modalidade (chaves de atributos.json) na edição escolhida.
static func r(mod: String, chave: String, padrao: Variant = null) -> Variant:
	return (_soma("regras").get(mod, {}) as Dictionary).get(chave, padrao)


## A prova existe nesta edição?
static func tem(ev: Dictionary) -> bool:
	var fora: Array = edicao().get("fora", [])
	return not (Atributos.modalidade(ev) in fora or str(ev.get("id", "")) in fora)


## Troca a edição em vigor. Fora da lista, vale a de 2028.
static func escolhe(a: String) -> void:
	ano = a if a in anos() else ATUAL


## Nomes para a tela de opções, da mais nova para a mais antiga.
static func nomes() -> Array:
	var l := anos()
	l.reverse()
	return l.map(func(a: String) -> String: return str(dados()["edicoes"][a]["nome"]))


static func pela_opcao(i: int) -> void:
	var l := anos()
	l.reverse()
	escolhe(str(l[clampi(i, 0, l.size() - 1)]))


## O torneio da prova nesta edição: {grupos, times, saida} ou {chave, bronzes, repescagem}. Vazio se não é confronto.
static func torneio(ev: Dictionary) -> Dictionary:
	if str(ev.get("script", "")) == "air":
		return {}
	var id := str(ev.get("id", ""))
	var t := _soma("torneios")
	return t.get(id, t.get(id.get_slice("_", 0), {}))


## Fases que esta edição muda no caminho por marcas. Vazio deixa valer a tabela de Percurso.
static func fases(ev: Dictionary) -> Array:
	var id := str(ev.get("id", ""))
	var f := _soma("fases")
	return f.get(id, f.get(id.trim_suffix("_m").trim_suffix("_f"), []))


## Quantos atletas um país pode ter na prova.
static func cota(ev: Dictionary) -> int:
	return 1 if ev.get("time", false) else int(dados().get("cotas", {}).get(Atributos.modalidade(ev), 3))


## O formato por extenso, para a tela de regras. Diz quando o detalhe ainda não foi confirmado pela federação.
static func resumo(ev: Dictionary) -> String:
	var t := torneio(ev)
	var out := ""
	if t.has("grupos"):
		var g := int(t["grupos"])
		var n := int(t["times"])
		out = "%d %s " % [g * n, "duplas" if str(ev["id"]).begins_with("praia") or ev.get("p", {}).has("dupla") else ("atletas" if not ev.get("time", false) else "seleções")]
		out += "num grupo único" if g == 1 else "em %d grupos de %d" % [g, n]
		out += {
			"semi": ". Os dois primeiros de cada grupo vão à semifinal" if g > 1 else ". Os quatro primeiros vão à semifinal",
			"final": ". Os dois primeiros decidem o ouro; terceiro e quarto, o bronze",
			"folga": ". O líder de cada grupo vai direto à semifinal; os outros quatro jogam as quartas",
			"b3": ". Os dois primeiros vão à semifinal; do terceiro ao sexto, repescagem",
			"b3x12": ". Os dois primeiros de cada grupo vão às quartas; do terceiro ao sexto, repescagem",
			"praia": ". Dois por grupo, mais os melhores terceiros, vão às oitavas",
		}.get(str(t.get("saida", "")), ". Os líderes vão às oitavas" if g == 16 else ". Oito vão às quartas de final")
		if g == 3 and not t.has("saida"):
			out = out.replace("Oito vão às quartas de final", "Dois por grupo e os dois melhores terceiros vão às quartas")
	elif t.has("chave"):
		out = "Mata-mata com %d %s" % [int(t["chave"]), "duplas" if ev.get("p", {}).has("dupla") else "atletas"]
		match str(t.get("repescagem", "")):
			"quartas": out += ". Quem perde nas quartas tem repescagem, e saem dois bronzes"
			"finalistas": out += ". Quem perde para um finalista tem repescagem, e saem dois bronzes"
			_:
				if int(t.get("bronzes", 1)) == 2:
					out += ". Os dois semifinalistas vencidos levam o bronze"
	else:
		var nomes := []
		for f: Array in Percurso.de(ev):
			nomes.append(str(f[0]).to_lower())
		if nomes.is_empty():
			return "Classificação por tempo e mata-mata até a final." if str(ev["script"]) == "climb_speed" or str(ev.get("p", {}).get("tipo", "")) == "paralelo" else "Final direta."
		out = str(nomes[0]).left(1).to_upper() + ", ".join(nomes).substr(1) + " e final"
	var c := cota(ev)
	if not ev.get("time", false):
		out += ". No máximo %d por país" % c if c > 1 else ". Um atleta por país"
	match str(t.get("certeza", "")):
		"provável": out += ". Número de equipes confirmado; a divisão dos grupos ainda é a mais provável"
		"convidado": out += ". Esporte convidado pelo jogo, fora do programa oficial"
	return out + "."


## Apresenta o formato que o motor realmente montou. A tabela de
## grupos é a de Tournament, inclusive nas chaves com folgas.
static func formato(ev: Dictionary) -> Dictionary:
	var fs: Dictionary = dados().get("formatos", {})
	var f: Dictionary = (fs.get(Atributos.modalidade(ev), {}) as Dictionary).duplicate()
	f.merge(fs.get(str(ev.get("id", "")), {}), true)
	if ev.has("pools"):
		f["grupos"] = int(ev.pools)
		f["inscritos"] = int(ev.n)
	elif ev.get("p", {}).has("fases"):
		f["fases"] = int(ev.p.fases)
		f["inscritos"] = int(ev.get("n", 8))
	var m: Variant = r(Atributos.modalidade(ev), "formato")
	if m is Dictionary:
		f.merge(m, true)
	return f
