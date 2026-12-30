class_name Censura
extends RefCounted
## Cinema para maiores de 18: o tom ousado que o filme assume, quem topa fazer e o que a censura de cada país e época
## deixa passar. O corte e a classificação limitam os efeitos que podem entrar na cópia.
## Filme sensual só leva elenco e direção inventados, maiores de 21; gente real nunca é escalada nele.

const OUSADIA := ["", "Sugerido", "Ousado", "Sem concessões"]
const OUSADIA_DESC := ["", "Quase tudo fica fora do quadro. Costuma passar com 16 anos.", "O filme assume o que é. Vai para maiores de 18.", "Nenhum corte por conta própria. A censura vai ler cada cena."]


static func tom(f: Dictionary) -> Dictionary:
	if not f.has("adulto"): return {}
	for t in Banco.bastidores.tons: if t.id == f.adulto.tom: return t
	return {}


static func sensual(f: Dictionary) -> bool:
	return tom(f).get("sensual", false)


## Por que este tom não cabe no filme; vazio quando cabe.
static func impede(m: Mundo, f: Dictionary, t: Dictionary) -> String:
	if m.ano() < int(t.get("desde", 0)): return "Ainda não existe em %d" % m.ano()
	if m.ano() > int(t.get("ate", 9999)): return "Saiu de moda"
	if t.has("paises") and m.estudio.pais not in t.paises: return "Só no cinema %s" % Banco.do_pais(t.paises[0])
	if f.genero not in t.generos and f.genero2 not in t.generos: return "Não combina com %s" % Banco.genero(f.genero).to_lower()
	if f.tecnica != "live": return "Só com atores em cena"
	if Mirins.tem(f): return "O elenco tem criança ou adolescente"
	if t.get("sensual", false):
		for c in Producao.cargos(f):
			var id := Producao.quem(f, c)
			if id != "" and (c.begins_with("p") or c == "direcao") and not Bastidores.pode(m, id): return "Pede elenco e direção inventados"
	return ""


static func definir(m: Mundo, f: Dictionary, id: String, ousadia: int) -> String:
	if f.fase != "desenvolvimento": return "Só dá para mudar o tom antes do sinal verde."
	if id == "":
		if f.has("adulto"):
			f.publico = f.adulto.antes
			for i in f.papeis.size():
				f.papeis[i].idade_min = f.adulto.idades[i][0]
				f.papeis[i].idade_max = f.adulto.idades[i][1]
			f.erase("adulto")
		return ""
	var t: Dictionary = Banco.bastidores.tons.filter(func(x): return x.id == id)[0]
	var nao := impede(m, f, t)
	if nao: return nao
	var antes: String = f.adulto.antes if f.has("adulto") else f.publico
	var idades: Array = f.adulto.idades if f.has("adulto") else f.papeis.map(func(p): return [p.idade_min, p.idade_max])
	f.adulto = {"tom": id, "ousadia": clampi(ousadia, 1, 3), "antes": antes, "idades": idades, "versao": "integral", "min": 0, "exame": "", "restrito": false, "proibido": false, "recorreu": false, "diretor": -1}
	f.publico = "16" if ousadia == 1 else "18"
	if t.get("sensual", false):
		for p in f.papeis:
			p.idade_min = maxi(Bastidores.MIN_IDADE + 1, int(p.idade_min))
			p.idade_max = maxi(p.idade_min + 6, int(p.idade_max))
		_agencia(m, f)
	return ""


## Garante candidatos inventados suficientes para cada papel do filme sensual.
static func _agencia(m: Mundo, f: Dictionary) -> void:
	var pais: String = f.get("pais", m.estudio.pais)
	if Banco.paises.get(pais, {}).get("lingua", "") != f.lingua: pais = m.estudio.pais
	for i in f.papeis.size() + 1:
		var dir: bool = i == f.papeis.size()
		var cargo := "direcao" if dir else "p%d" % i
		var papel: Dictionary = {"sexo": "", "idade_min": 30, "idade_max": 58} if dir else f.papeis[i]
		var tem := 0
		for id in m.novatos:
			var p: Dictionary = m.novatos[id]
			var a := m.ano() - int(p.nasc)
			if m.fama(id) >= 15.0 and Elenco.serve(m, id, cargo, papel) and a >= int(papel.idade_min) - 3 and a <= int(papel.idade_max) + 4 and aceita(m, f, id, cargo) == "": tem += 1
		for k in maxi(0, 4 - tem):
			var sexo: String = papel.sexo if papel.sexo in ["F", "M"] else m.sortear(["F", "M"])
			var id := Bastidores.inventar(m, "direcao" if dir else "ator", pais, sexo, m.rng.randi_range(int(papel.idade_min), int(papel.idade_max)), m.rng.randf_range(16.0, 58.0))
			m.novatos[id].limite = 3


## Até onde a pessoa inventada topa ir, de 1 a 3. Com preparo de cenas íntimas mais gente se sente segura.
static func limite(m: Mundo, id: String) -> int:
	var p := m.pessoa(id)
	return mini(3, int(p.get("limite", 1 + absi(hash(id + "cena")) % 3)) + (1 if Bastidores.conduta(m, "intimidade") >= 2 else 0))


## Por que a pessoa não pode ou não quer este filme; vazio quando topa.
static func aceita(m: Mundo, f: Dictionary, id: String, cargo: String) -> String:
	if not sensual(f) or not (cargo.begins_with("p") or cargo == "direcao"): return ""
	if not Bastidores.pode(m, id): return "Filme sensual só tem elenco e direção inventados"
	if cargo.begins_with("p") and limite(m, id) < int(f.adulto.ousadia): return "Não faz filmes tão ousados"
	return ""


# ---------------------------------------------------------------- quem corta

static func orgao(iso: String, ano: int) -> Dictionary:
	for x in Banco.bastidores.censores.get(iso, Banco.bastidores.censores["*"]):
		if ano >= int(x[0]) and ano <= int(x[1]): return {"nome": x[2], "sexo": float(x[3]), "violencia": float(x[4]), "politica": float(x[5])}
	return {"nome": "Comissão de Classificação", "sexo": 20.0, "violencia": 20.0, "politica": 10.0}


## O que o filme mostra, de 0 a 100, em cada assunto que a censura olha.
static func peso(f: Dictionary) -> Dictionary:
	var d := {"sexo": {"16": 10.0, "18": 22.0}.get(f.publico, 0.0), "violencia": 0.0, "politica": 0.0}
	if f.genero in ["terror", "acao", "policial", "suspense"]: d.violencia = {"12": 14.0, "16": 28.0, "18": 42.0}.get(f.publico, 0.0)
	var t := tom(f)
	if t.is_empty(): return d
	var v: float = 14.0 + int(f.adulto.ousadia) * 22.0 + int(t.nivel) * 4.0
	var k := "sexo" if t.get("sensual", false) else ("politica" if t.get("politica", false) else "violencia")
	d[k] = maxf(d[k], v)
	return d


## O maior excesso aos olhos da censura: {assunto, sobra, min, proibe}.
static func leitura(m: Mundo, f: Dictionary, iso := "") -> Dictionary:
	var o := orgao(iso if iso else m.estudio.pais, m.ano())
	var p := peso(f)
	var pior := {"assunto": "sexo", "sobra": -99.0}
	for k in p:
		var s: float = p[k] + o[k] - 104.0 - 4.0 * Bastidores.conduta(m, "juridico")
		if p[k] > 0.0 and s > pior.sobra: pior = {"assunto": k, "sobra": s}
	pior.min = maxi(0, int(ceil(pior.sobra / 3.6)))
	pior.proibe = pior.sobra > 52.0
	pior.orgao = o.nome
	return pior


## Filme pronto passa pela censura. Quase sempre libera; quando não, o estúdio decide.
static func examinar(m: Mundo, f: Dictionary) -> void:
	if not Bastidores.adulto(m): return
	var l := leitura(m, f)
	var t := tom(f)
	if t and f.adulto.exame == "":
		f.hype += float(t.hype) * (0.5 + 0.25 * int(f.adulto.ousadia))
		f.critica = clampf(f.critica + float(t.critica), 3, 99)
		f.base_critica += float(t.critica)
		f.aj_critica += float(t.critica)
		m.estudio.prestigio = clampf(m.estudio.prestigio + float(t.prestigio) * 0.5 * int(f.adulto.ousadia), 1.0, 100.0)
	if l.min <= 0:
		if t:
			f.adulto.exame = "livre"
			m.noticia("censura", "%s libera %s sem cortes, para maiores de %s." % [l.orgao, f.titulo, f.publico], f.id)
		return
	if not f.has("adulto"): f.adulto = {"tom": "", "ousadia": 1, "antes": f.publico, "idades": [], "versao": "integral", "min": 0, "exame": "", "restrito": false, "proibido": false, "recorreu": false, "diretor": -1}
	f.adulto.exame = "exigiu"
	var v: Array = Banco.bastidores.implicancias[l.assunto].duplicate()
	var a: String = m.sortear(v)
	v.erase(a)
	var c := snappedf(0.012 * f.orcamento, 0.0001)
	var ops := [{"t": "Cortar %d minuto%s" % [l.min, "s" if l.min > 1 else ""], "det": "passa com 16 anos", "custo": 0.0, "faz": "cortar", "r": ""},
		{"t": "Trocar por uma sugestão", "det": "%s, depende da direção" % m.dinheiro(c), "custo": c, "faz": "sugerir", "r": ""}]
	if not f.adulto.recorreu: ops.append({"t": "Recorrer", "det": "3 semanas", "custo": 0.0, "faz": "recorrer", "r": ""})
	ops.append({"t": "Estrear só fora do país", "det": "proibido em casa, assunto no mundo", "custo": 0.0, "faz": "fora", "r": ""} if l.proibe else {"t": "Lançar sem nenhum corte", "det": "menos salas, mais conversa", "custo": 0.0, "faz": "integral", "r": ""})
	m.pendencias.append({"tipo": "censura", "filme": f.id, "titulo": "A tesoura chegou", "ic": "tesoura", "quem": [], "min": l.min, "opcoes": ops,
		"texto": "%s viu %s e %s. Implicou com %s e com %s." % [l.orgao, f.titulo, "não quer liberar" if l.proibe else "pede cortes", a, m.sortear(v)]})


static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var f: Dictionary = m.filmes[p.filme]
	var a: Dictionary = f.adulto
	if op.custo > 0.0: m.paga_filme(f, op.custo)
	match op.faz:
		"cortar":
			_corta(f, int(p.min))
			return "Saíram %d minutos. A sala de montagem guardou a lata, com etiqueta." % int(p.min)
		"sugerir":
			var tal := Elenco.atrib(m, f.equipe.direcao.id, "visao") if Banco.ATRIB_TEC.has("visao") else float(m.pessoa(f.equipe.direcao.id).talento)
			if m.rng.randf() * 100.0 < tal - 6.0:
				_nota(f, 2.0)
				a.exame = "sugerido"
				return "Uma porta que se fecha, uma música que continua. Ficou melhor do que era, e a censura não achou o que cortar."
			_corta(f, int(p.min))
			return "A cena nova não convenceu ninguém. Voltaram a pedir os cortes, e o estúdio fez."
		"recorrer":
			a.recorreu = true
			if m.rng.randf() < 0.34 + 0.13 * Bastidores.conduta(m, "juridico"):
				a.exame = "livre"
				f.publico = "18"
				f.livre_em = maxi(int(f.get("livre_em", 0)), m.semana + 3)
				return "Três sessões e um parecer de doze páginas depois, %s sai inteiro, para maiores de 18." % f.titulo
			_corta(f, int(p.min) + 2)
			f.livre_em = maxi(int(f.get("livre_em", 0)), m.semana + 3)
			return "O recurso caiu, e pediram mais dois minutos."
		"integral":
			a.exame = "integral"
			a.restrito = true
			f.publico = "18"
			f.hype += 8.0
			_nota(f, 1.0)
			Bastidores.nota(m, "censura", "%s vai aos cinemas sem os cortes pedidos. Muitos donos de sala já avisaram que não exibem." % f.titulo, [], f.id)
			return "O filme sai como foi feito. Metade das salas não quer passar, e a outra metade já tem fila."
		"fora":
			a.exame = "proibido"
			a.proibido = true
			f.hype += 10.0
			_nota(f, 2.0)
			m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 1.0)
			Bastidores.nota(m, "censura", "%s está proibido %s. Os festivais de fora já pediram uma cópia." % [f.titulo, Banco.no_pais(m.estudio.pais)], [], f.id)
			return "Proibido em casa. A cópia viajou numa mala de roupas."
	return ""


static func _nota(f: Dictionary, v: float) -> void:
	f.aj_critica += v
	f.base_critica += v
	f.critica = clampf(f.critica + v, 3, 99)


static func _corta(f: Dictionary, minutos: int) -> void:
	f.adulto.versao = "cortada"
	f.adulto.exame = "cortado"
	f.adulto.min = minutos
	f.corte.dur = maxi(58, int(f.corte.dur) - minutos)
	f.publico = "16"
	f.hype -= 2.0
	_nota(f, -minf(6.0, minutos * 0.32))


# ---------------------------------------------------------------- bilheteria

## Quanto o tom ajuda ou atrapalha o público possível, pela moda da época.
static func apelo(m: Mundo, f: Dictionary) -> float:
	if not f.has("adulto"): return 1.0
	var t := tom(f)
	var v := 1.0
	if t:
		v = Banco.entre(t.moda, m.ano_f()) * (0.96 + 0.04 * int(f.adulto.ousadia))
		if f.adulto.versao == "cortada": v = lerpf(v, 1.0, 0.45)
	if f.adulto.restrito: v *= 0.78
	return v


## Praça fechada: proibido em casa, ou um país que não deixa este filme entrar.
static func porta(m: Mundo, f: Dictionary, iso: String) -> float:
	if not f.has("adulto"): return 1.0
	if iso == m.estudio.pais: return 0.0 if f.adulto.proibido else 1.0
	if tom(f).is_empty(): return 1.0
	var o := orgao(iso, m.ano())
	var p := peso(f)
	var s := 0.0
	for k in p: if p[k] > 0.0: s = maxf(s, p[k] + o[k] - 104.0)
	return clampf(1.0 - s / 60.0, 0.0, 1.0)


# ---------------------------------------------------------------- versão do diretor

static func pode_diretor(m: Mundo, f: Dictionary) -> String:
	if not f.has("adulto") or f.adulto.versao != "cortada": return "Nada foi cortado"
	if f.adulto.diretor >= 0: return "Já foi relançado"
	if f.lancado < 0 or f.fase != "catalogo": return "O filme precisa sair de cartaz"
	if m.semana - int(f.lancado) < 104: return "Só dois anos depois da estreia"
	var g: Dictionary = f.duplicate()
	g.publico = "18"
	if leitura(m, g).min > 0: return "A censura ainda não deixa"
	return ""


static func versao_do_diretor(m: Mundo, f: Dictionary) -> String:
	var nao := pode_diretor(m, f)
	if nao: return nao
	var custo := snappedf(0.012 * f.orcamento, 0.0001)
	m.paga_filme(f, custo)
	f.adulto.diretor = m.semana
	f.corte.dur = int(f.corte.dur) + int(f.adulto.min)
	var ganho := snappedf(f.bilheteria * 0.045 * (0.5 + f.critica / 90.0), 0.0001)
	m.recebe_filme(f, ganho)
	f.critica = clampf(f.critica + 1.0 + f.adulto.min * 0.35, 3, 99)
	m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.8)
	Bastidores.nota(m, "censura", "%s volta aos cinemas com os %d minutos que a censura cortou." % [f.titulo, int(f.adulto.min)], [], f.id)
	return "A lata etiquetada saiu do arquivo. O relançamento rendeu %s." % m.dinheiro(ganho)
