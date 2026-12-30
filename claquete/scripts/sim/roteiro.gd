class_name Roteiro
extends RefCounted
## Gera roteiros: título, enredo em três atos, papéis com exigências próprias, cenas-chave e cinco qualidades
## que o jogador só conhece por leitura.

const PARTES := {"estrutura": "Estrutura", "personagens": "Personagens", "dialogos": "Diálogos", "original": "Originalidade", "comercial": "Apelo comercial"}
const TIPOS_PAPEL := {"protagonista": "Protagonista", "copro": "Segundo papel", "antagonista": "Antagonista", "rival": "Rival", "coadjuvante": "Coadjuvante", "participacao": "Participação"}


## o (tudo opcional): genero, genero2, tema, temas, titulo, base (qualidade), autor, tom, epoca, loc, publico, origem, lingua, pais, franquia, parte
static func criar(m: Mundo, o := {}) -> Dictionary:
	var R: Dictionary = Banco.roteiros
	var g: String = o.get("genero", "")
	if g == "":
		g = _pelo_peso(m, Banco.generos.keys(), func(x): return Banco.entre(Banco.generos[x].moda, m.ano_f()))
	var g2: String = o.get("genero2", "")
	if not o.has("genero2") and m.rng.randf() < 0.62:
		g2 = m.sortear(Banco.generos.keys())
	if g2 == g: g2 = ""
	var pais: String = o.get("pais", m.estudio.get("pais", "US"))
	var lingua: String = o.get("lingua", Banco.paises.get(pais, {}).get("lingua", "en"))
	var temas: Array = o.get("temas", [])
	if temas.is_empty():
		temas = [_pelo_peso(m, R.temas.keys(), func(x): return 2.2 if g in R.temas[x].bom else (0.25 if g in R.temas[x].ruim else 1.0))]
		if m.rng.randf() < 0.5:
			var t2: String = m.sortear(R.temas.keys())
			if t2 != temas[0]: temas.append(t2)
	var ep: String = o.get("epoca", "")
	if ep == "":
		ep = _pelo_peso(m, R.epocas.keys(), func(x): return _peso_epoca(m, x, g))
	var loc: String = o.get("loc", "")
	if loc == "":
		loc = _pelo_peso(m, Banco.locacoes.map(func(l): return l.id), func(x): return _peso_loc(x, g, ep, pais))
	var sexo: String = o.get("sexo", "M" if m.rng.randf() < 0.5 else "F")
	var autor: String = o.get("autor", "")
	if autor == "": autor = _autor(m, lingua)
	var tal: float = m.pessoa(autor).talento if autor != "" else 52.0
	var base: float = o.get("base", 0.0)
	if base <= 0.0: base = 24.0 + tal * 0.46 + m.rng.randfn(0.0, 10.0)
	var af := 0
	for t in temas: af += afinidade(t, g)
	base += af * 2.5
	var orig: String = o.get("origem", "original" if m.rng.randf() < 0.55 else m.sortear(["livro", "livro", "peca", "conto", "fatos", "radio" if m.ano() < 1965 else ("quadrinhos" if m.ano() < 1995 or m.rng.randf() < 0.6 else "jogo")]))
	var og: Dictionary = R.origens[orig]
	var partes := {}
	for k in ["estrutura", "personagens", "dialogos"]:
		partes[k] = clampf(base + m.rng.randfn(0.0, 7.0), 8, 98)
	partes.original = clampf(m.rng.randfn(56.0, 15.0) + float(og.original) + (6.0 if g2 != "" else 0.0) + (base - 55.0) * 0.25, 5, 99)
	partes.comercial = clampf(m.rng.randfn(50.0, 13.0) + float(og.comercial) + (6.0 if g in ["acao", "aventura", "fantasia", "comedia", "ficcao"] else 0.0), 8, 98)
	if o.get("parte", 1) > 1:
		partes.original = maxf(8.0, partes.original - 18.0)
		partes.comercial = minf(98.0, partes.comercial + 10.0)
	var l := Banco.locacao(loc)
	var r := {
		"id": m.novo_id("s"), "titulo": o.get("titulo", ""), "genero": g, "genero2": g2, "temas": temas, "epoca": ep, "loc": loc, "origem": orig, "lingua": lingua, "pais": pais,
		"tom": clampf(float(o.get("tom", _tom(m, g))), 0, 100), "publico": o.get("publico", _publico(m, g)), "autor": autor, "partes": partes,
		"dur": int(clampf(float(Banco.generos[g].duracao) * (0.72 if m.ano() < 1930 else 1.0) + m.rng.randfn(0, 11), 62, 210)),
		"franquia": o.get("franquia", ""), "parte": o.get("parte", 1), "reescritas": 0, "criado": m.semana}
	r.papeis = _papeis(m, r, sexo, l.get("iso", pais))
	_enredo(m, r, sexo)
	if r.titulo == "": r.titulo = titulo(m, r)
	if o.has("motivo"): r.motivo = o.motivo
	r.q = geral(r)
	r.preco = snappedf((0.05 + pow(r.q / 100.0, 3.2) * 3.6 * (0.55 + tal / 130.0) * m.rng.randf_range(0.7, 1.3)) * m.indice(), 0.001)
	r.leitura = ler(m, r)
	return r


## Nota do texto pronta para a produção. Originalidade pesa pouco aqui porque conta de novo na crítica.
static func geral(r: Dictionary) -> float:
	var p: Dictionary = r.partes
	return p.estrutura * 0.32 + p.personagens * 0.32 + p.dialogos * 0.26 + p.original * 0.1


static func afinidade(tema: String, genero: String) -> int:
	var t: Dictionary = Banco.roteiros.temas[tema]
	return 1 if genero in t.bom else (-1 if genero in t.ruim else 0)


## Parecer do departamento: cada qualidade com erro que cai conforme o nível.
static func ler(m: Mundo, r: Dictionary) -> Dictionary:
	var erro := 13.0 - 2.3 * m.nivel("roteiro")
	var d := {}
	for k in r.partes: d[k] = int(clampf(r.partes[k] + m.rng.randfn(0.0, erro), 4, 99))
	d.geral = int(clampf(d.estrutura * 0.32 + d.personagens * 0.32 + d.dialogos * 0.26 + d.original * 0.1, 4, 99))
	d.margem = int(ceil(erro))
	return d


static func parecer(r: Dictionary) -> String:
	var l: Dictionary = r.leitura
	var frases := {
		"estrutura": ["A história anda firme do começo ao fim.", "O segundo ato perde o rumo."],
		"personagens": ["Dá vontade de conhecer essa gente.", "As personagens ainda parecem rascunho."],
		"dialogos": ["As falas têm ouvido.", "Todo mundo fala igual."],
		"original": ["Nunca li nada parecido.", "Já vimos essa história."],
		"comercial": ["Tem cara de sala cheia.", "Vai ser difícil de vender."]}
	var ks: Array = r.partes.keys()
	ks.sort_custom(func(a, b): return l[a] > l[b])
	var t: Array = [frases[ks[0]][0]]
	if l[ks[1]] >= 66: t.append(frases[ks[1]][0])
	if l[ks[-1]] < 56: t.append(frases[ks[-1]][1])
	return " ".join(t)


# ---------------------------------------------------------------- título

## Título que ninguém usou nesta partida e que não repete filme conhecido de verdade.
static func titulo(m: Mundo, r: Dictionary) -> String:
	var t := ""
	for i in 40:
		t = Nomes.titulo(m.rng, r, m.ano())
		if m.titulos.has(t) or t.length() > 36 or Banco.obra_de_titulo(t) != null: continue
		m.titulos[t] = true
		return t
	return t + " II"


# ---------------------------------------------------------------- escolhas com peso

static func _pelo_peso(m: Mundo, itens: Array, peso: Callable) -> Variant:
	var ps := []
	var tot := 0.0
	for i in itens:
		var p := maxf(0.0, float(peso.call(i)))
		ps.append(p)
		tot += p
	var x := m.rng.randf() * tot
	for k in itens.size():
		x -= ps[k]
		if x <= 0.0: return itens[k]
	return itens[-1]


static func _peso_epoca(m: Mundo, e: String, g: String) -> float:
	var d: Dictionary = Banco.roteiros.epocas[e]
	if int(d.ano) != 0 and int(d.ano) > m.ano() - 8: return 0.0
	if e == "atual": return 5.0 if g not in ["fantasia", "historico"] else 0.4
	if g == "historico" and int(d.ano) == 0: return 0.0
	if e == "fabula": return 9.0 if g == "fantasia" else 0.05
	if e in ["futuro", "espaco"]: return 5.0 if g == "ficcao" else 0.05
	return 1.3 if g in d.bom else (0.5 if g in d.serve else 0.08)


static func _peso_loc(id: String, g: String, ep: String, pais: String) -> float:
	var l := Banco.locacao(id)
	var p := 1.0 + (1.6 if g in l.bom else 0.0)
	if l.iso == pais: p *= 9.0
	if ep in ["antiguidade", "medieval"] and l.visual in ["cidade", "praia"]: p *= 0.2
	if ep in ["antiguidade", "medieval", "fabula"] and l.iso in ["US", "BR", "AR", "CA", "AU"]: p *= 0.15
	return p


static func _tom(m: Mundo, g: String) -> float:
	return {"comedia": 82, "musical": 74, "romance": 62, "aventura": 66, "fantasia": 62, "acao": 50, "ficcao": 44, "historico": 38, "drama": 32, "policial": 30, "suspense": 24, "terror": 16}[g] + m.rng.randfn(0, 9)


static func _publico(m: Mundo, g: String) -> String:
	var x := m.rng.randf()
	match g:
		"terror": return "18" if x < 0.4 else "16"
		"acao", "policial", "suspense": return "16" if x < 0.5 else ("18" if x < 0.6 else "12")
		"fantasia", "aventura", "musical", "comedia": return "livre" if x < 0.45 else "12"
	return "12" if x < 0.55 else "16"


## Quem escreveu: gente que de fato escrevia cinema naquela época, de preferência na língua do filme.
static var _autores := {}

static func _autor(m: Mundo, lingua: String) -> String:
	var ch := "%d|%s" % [m.ano(), lingua]
	if not _autores.has(ch):
		if _autores.size() > 8: _autores.clear()
		var l := Elenco.procurar(m, {"cargo": "roteiro", "lingua": lingua, "ordem": "fama", "quantos": 160})
		if l.size() < 12: l += Elenco.procurar(m, {"cargo": "roteiro", "ordem": "fama", "quantos": 120})
		_autores[ch] = l.filter(func(x): return x.begins_with("Q"))
	var v: Array = _autores[ch]
	if v.is_empty(): return ""
	return v[mini(v.size() - 1, int(pow(m.rng.randf(), 0.8) * v.size()))]


# ---------------------------------------------------------------- papéis

static func _papeis(m: Mundo, r: Dictionary, sexo: String, iso: String) -> Array:
	var R: Dictionary = Banco.roteiros
	var g: String = r.genero
	var conflito := "rival" if g in ["romance", "comedia", "musical", "drama"] else "antagonista"
	var tipos := [["protagonista", 1.0], ["copro", 0.7], [conflito, 0.46], ["coadjuvante", 0.3]]
	var tam: Array = Conjunto.TAMANHO[g]
	for i in range(1, m.rng.randi_range(int(tam[0]), int(tam[1]))): tipos.append(["coadjuvante", Conjunto.PESOS[i]])
	if m.rng.randf() < 0.34: tipos.append(["participacao", 0.08])
	var fora := []
	var usados := {}
	var culturas := [iso, iso, iso, r.pais]
	var mirim := Mirins.sortear(m, r)
	r.mirim = mirim
	if mirim == "heroi": tipos.append(["coadjuvante", 0.3])
	var jovens: Array = {"heroi": [0, tipos.size() - 1], "par": [1], "apoio": [3]}.get(mirim, [])
	var idade0 := 0
	var fila := []
	for i in tipos.size():
		var s: String = sexo if i == 0 else ("F" if m.rng.randf() < 0.5 else "M")
		if i == 1 and (g == "romance" or m.rng.randf() < 0.7): s = "F" if sexo == "M" else "M"
		var centro: int = m.sortear([22, 26, 30, 34, 38, 42, 47, 54, 62, 70] if i != 1 else [24, 28, 32, 36, 40, 46])
		var jovem: bool = i in jovens
		if jovem: centro = Mirins.idade_central(m)
		if i == 0:
			idade0 = centro
			fila = Conjunto.lacos(m, r, centro if not jovem else 11, tipos.size())
		var laco := ""
		if i > 0 and jovem: laco = "j:" + mirim
		elif i == 1: laco = "par" if g == "romance" and mirim != "heroi" else ("mentor" if mirim == "heroi" else "")
		elif tipos[i][0] == "participacao": laco = "cameo"
		elif i > 2:
			laco = fila.pop_front()
		if laco != "" and not jovem: centro = Conjunto.centro(m, laco, idade0)
		var parente: bool = Conjunto.LACOS.has(laco) and Conjunto.LACOS[laco][4]
		var terra: String = m.sortear(culturas) if not parente else fora[0].iso
		var n: String = Nomes.personagem(m.rng, terra, s, r.epoca, centro, m.ano())
		var ch: String = Nomes.apelido(n, terra)
		for k in 20:
			if not usados.has(ch): break
			n = Nomes.personagem(m.rng, terra, s, r.epoca, centro, m.ano())
			ch = Nomes.apelido(n, terra)
		if parente and n.contains(" ") and String(fora[0].nome).contains(" ") and r.epoca not in ["antiguidade", "medieval", "espaco", "fabula"]:   # parente usa o sobrenome da casa
			var casa := Nomes.sobrenome(fora[0].nome, terra)
			n = "%s %s" % [casa, ch] if String(fora[0].nome).begins_with(casa + " ") else "%s %s" % [ch, casa]
		usados[ch] = true
		var tr := []
		for k in (2 if i < 4 else 1):
			var t: String = m.sortear(R.tracos_genero[g]) if m.rng.randf() < 0.75 else m.sortear(R.tracos.keys())
			if t not in tr: tr.append(t)
		var pede: Dictionary = Banco.generos[g].atrib.duplicate()
		for t in tr:
			for a in R.tracos[t].pede: pede[a] = pede.get(a, 0.0) + float(R.tracos[t].pede[a]) * 1.4
		fora.append({"nome": n, "chama": ch, "iso": terra, "tipo": tipos[i][0], "laco": laco, "peso": tipos[i][1], "sexo": s, "idade_min": maxi(18, centro - 7) if not jovem else maxi(Mirins.MIN, centro - 2), "idade_max": centro + 9 if not jovem else mini(Mirins.ADULTO - 1, centro + 2), "tracos": tr, "pede": pede,
			"ator": "", "cache": 0.0, "pct": 0.0, "nome_cartaz": false, "bonus": 0.0})
	return fora


# ---------------------------------------------------------------- enredo e cenas

static func _f(t: String, sexo: String) -> String:
	if sexo != "F": return t
	for par in [["contratado para", "contratada para"], ["confundido com o novo dono", "confundida com a nova dona"], ["fica preso", "fica presa"], ["dele mesmo", "dela mesma"], ["ele mesmo", "ela mesma"],
			[" dele", " dela"], [" ele ", " ela "], [" ele.", " ela."], ["quem ele", "quem ela"], ["do que ele", "do que ela"], ["noivo sem", "noivo sem"], ["parceiro de vinte", "parceiro de vinte"]]:
		t = t.replace(par[0], par[1])
	if t.ends_with(" ele"): t = t.left(-3) + "ela"
	return t


static func _maiusc(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func quando(r: Dictionary) -> String:
	return {"atual": "", "antiguidade": "na Antiguidade", "medieval": "na Idade Média", "colonial": "no século XVII", "sec19": "no século XIX", "guerra1": "durante a Primeira Guerra", "entreguerras": "nos anos 1920",
		"guerra2": "durante a Segunda Guerra", "anos50": "nos anos 1950", "anos70": "nos anos 1970", "anos80": "nos anos 1980", "futuro": "daqui a alguns anos", "espaco": "num futuro distante", "fabula": "num mundo de fábula"}[r.epoca]


const _MODERNO := ["radialista", "pilot", "caminhon", "telefon", "mergência", "técnic", "celular", "ônibus", "hidroavi", "voo", "aeroporto", "carro", "polic", "comercial", "nadadora", "boxeador", "ligação", "televis", "turismo", "bombeir", "trem", "ferrovi", "guarda-costas", "rádio", "grava uma voz", "hotel", "sétimo andar"]

## Sorteia uma frase que caiba na época da trama: nada de telefone na Idade Média.
static func _da_epoca(m: Mundo, lista: Array, antigo: bool) -> Variant:
	if antigo:
		var v := lista.filter(func(x): return not _MODERNO.any(func(w): return str(x).contains(w)))
		if v.size() >= 2: return m.sortear(v)
	return m.sortear(lista)


static func _enredo(m: Mundo, r: Dictionary, sexo: String) -> void:
	var G: Dictionary = Banco.roteiros.generos[r.genero]
	var antigo: bool = int(Banco.roteiros.epocas[r.epoca].ano) != 0 and int(Banco.roteiros.epocas[r.epoca].ano) < 1905 or r.epoca == "fabula"
	var prot: String = _da_epoca(m, G.prot, antigo)[0 if sexo == "M" else 1]
	var gat := _f(_da_epoca(m, G.gatilho, antigo), sexo)
	var obj := _f(_da_epoca(m, G.objetivo, antigo), sexo)
	var ant := _f(m.sortear(G.antagonista), sexo)
	var apo := _f(m.sortear(G.aposta), sexo)
	if r.get("mirim", "") == "heroi":
		var h := Mirins.enredo(m, sexo)
		prot = h.prot
		gat = h.gat
		obj = h.obj
		ant = h.ant
		apo = h.apo
	var q := quando(r)
	var lugar: String = Banco.locacao(r.loc).get("nome", "") if r.epoca not in ["espaco", "fabula"] else ""
	var ab := ""
	if lugar != "" and q != "": ab = "%s, %s" % [lugar, q]
	elif lugar != "": ab = lugar
	else: ab = _maiusc(q)
	var n0: String = Nomes.chama(r.papeis[0])
	r.premissa = "%s %s e %s." % [_maiusc(prot), gat, obj]
	r.sinopse = ["%s. %s, %s, %s." % [ab, n0, prot, gat], "%s %s. No caminho está %s." % [n0, obj, ant], "%s." % _maiusc(apo)]
	r.gancho = apo
	r.cenas = cenas(m, r)


static func cenas(m: Mundo, r: Dictionary) -> Array:
	var v := []
	var usadas := {}
	var ep := int(Banco.roteiros.epocas[r.epoca].ano)
	if ep != 0 and ep < 1905 or r.epoca == "fabula":
		for id in ["declaracao", "perseguicao", "bar_briga", "final_delegacia", "interrogatorio", "abertura_humor"]: usadas[id] = true
	var todas: Array = Banco.roteiros.cenas
	if Mirins.tem(r): todas = todas.filter(Mirins.cena_cabe)
	var slots := [0, 1, 2, 3, 4, 5, 6]
	if r.dur >= 95 or r.genero in ["romance", "suspense", "comedia"]: slots.insert(3, 3)
	for slot in slots:
		var op: Array = todas.filter(func(c): return r.genero in c.generos and float(slot) in c.slot and not usadas.has(c.id))
		if op.is_empty() and r.genero2 != "": op = todas.filter(func(c): return r.genero2 in c.generos and float(slot) in c.slot and not usadas.has(c.id))
		if op.is_empty(): op = todas.filter(func(c): return float(slot) in c.slot and not usadas.has(c.id))
		if op.is_empty(): op = todas.filter(func(c): return float(slot) in c.slot)
		var c: Dictionary = m.sortear(op)
		usadas[c.id] = true
		v.append(montar_cena(r, c, slot))
	return v


static func montar_cena(r: Dictionary, c: Dictionary, slot: int) -> Dictionary:
	var idx := {"P": 0, "C": 1, "A": 2, "S": 3}
	var nomes := {}
	for k in idx: nomes[k] = Nomes.chama(r.papeis[idx[k]])
	var quem := []
	for q in c.quem:
		if idx.has(q): quem.append(idx[q])
	return {"id": c.id, "nome": c.nome, "texto": String(c.texto).format(nomes), "tipo": c.tipo, "set": c.set, "noite": c.noite, "ext": c.ext, "quem": quem, "multidao": "X" in c.quem, "slot": slot,
		"abordagem": "", "sua": false, "nota": 0.0, "filmada": -1, "corte": true, "antologica": false}


## Os acontecimentos estão na cena, não na posição dela na montagem. Permite tirar a pista, mudar
## a ordem e contar a mesma história do outro lado da mesa sem trocar a identidade dos planos.
const ARCOS := {
	"investigacao": [
		["pergunta", "Quem deixou a chave aqui?", [], "dúvida"],
		["pista", "Uma das pontas está quebrada.", ["dúvida"], "pista"],
		["pacto", "Se a gente achar a porta, abre junto.", ["pista"], "promessa"],
		["desvio", "A fechadura foi trocada de madrugada.", ["promessa"], "suspeita"],
		["perda", "Alguém chegou aqui antes de nós.", ["suspeita"], "perigo"],
		["reacao", "A ponta que faltava está do lado de dentro.", ["pista"], "prova"],
		["verdade", "A porta nunca esteve trancada. Alguém a segurava.", ["prova"], "verdade"],
		["resposta", "Desta vez, a chave fica comigo.", ["verdade"], "escolha"]],
	"comedia": [
		["pergunta", "Todo mundo conhece a minha assinatura.", [], "dúvida"],
		["pista", "Nunca assino sem fazer essa voltinha.", [], "preparo"],
		["pacto", "Você assina por mim. Só desta vez.", ["preparo"], "promessa"],
		["desvio", "Ensaiamos até a mão doer.", ["promessa"], "ensaio"],
		["perda", "Agora estão pedindo um autógrafo.", ["promessa"], "aperto"],
		["reacao", "Posso dar uma olhada antes?", ["preparo"], "espera"],
		["verdade", "Faltou a voltinha. Eu também esqueço.", ["preparo", "espera"], "surpresa"],
		["resposta", "Dois autógrafos pelo preço de um!", ["surpresa"], "escolha"]],
	"romance": [
		["pergunta", "Você sempre reserva dois lugares?", [], "encontro"],
		["pista", "O outro era seu, se quisesse voltar.", ["encontro"], "aproximação"],
		["pacto", "Amanhã, na mesma hora.", ["aproximação"], "promessa"],
		["desvio", "Pela primeira vez, o tempo não passa.", ["promessa"], "saudade"],
		["perda", "Você vendeu os dois lugares sem me contar.", ["promessa"], "ruptura"],
		["reacao", "Guardei o recibo. Veja a data.", ["ruptura"], "dúvida"],
		["verdade", "Comprei duas passagens com o dinheiro.", ["ruptura", "dúvida"], "convite"],
		["resposta", "Você escolhe a janela. Eu escolho o destino.", ["convite"], "escolha"]],
	"aventura": [
		["pergunta", "E se não houver caminho de volta?", [], "risco"],
		["pista", "Três marcas indicam a passagem.", ["risco"], "pista"],
		["pacto", "Ninguém fica para trás.", ["risco"], "promessa"],
		["desvio", "Perdemos o mapa na travessia.", ["promessa"], "perda"],
		["perda", "Não chegaremos a tempo por esse caminho.", ["promessa"], "perigo"],
		["reacao", "As mesmas três marcas. Estávamos andando em círculos.", ["pista"], "atalho"],
		["verdade", "A passagem atravessa o lugar de onde partimos.", ["atalho"], "saída"],
		["resposta", "Voltamos por quem ainda faltava.", ["promessa", "saída"], "escolha"]],
	"projetor": [
		["pergunta", "Última sessão. Amanhã derrubam o cinema.", [], "despedida"],
		["pista", "Essa emenda é do meu pai. Ele cortava na diagonal.", ["despedida"], "pista"],
		["pacto", "E se a gente visse o que ele cortou?", ["pista"], "promessa"],
		["desvio", "Uma lata sem título. Por que estava atrás da tela?", ["promessa"], "achado"],
		["perda", "Vão cortar a luz. Se quiser ver, tem que ser agora.", ["promessa"], "perigo"],
		["reacao", "Espera. Eu conheço essa pessoa.", ["pista"], "prova"],
		["verdade", "Minha mãe operava a câmera. E diziam que ela nunca pôs os pés aqui.", ["prova"], "verdade"],
		["resposta", "O cinema fechou. Na cópia da família, deixei a emenda à vista.", ["verdade"], "escolha"]],
	"familia": [
		["pergunta", "Trouxe de volta o que ficou da casa.", [], "perda"],
		["pista", "Atrás da carta há um segundo endereço.", ["perda"], "pista"],
		["pacto", "Vamos ler juntos, como antes.", ["perda"], "promessa"],
		["desvio", "Reconheço a letra até de olhos fechados.", ["promessa"], "lembrança"],
		["perda", "É tarde para pedir desculpas?", ["promessa"], "mágoa"],
		["reacao", "O endereço é o nosso. Olhe de novo.", ["pista"], "descoberta"],
		["verdade", "A carta era para nós. Esperou anos na gaveta.", ["descoberta"], "verdade"],
		["resposta", "Escrevemos a resposta mesmo assim.", ["verdade"], "escolha"]]
}
const FIM := {"aberto": "Ninguém viu o que fiz depois.", "amargo": "Era tarde demais. Voltei só.", "feliz": "Quando voltei, todos esperavam por mim."}
const LUGARES_PROJETOR := ["teatro", "camarim", "corredor", "porao", "corredor", "teatro", "teatro", "rua"]
const CINEMA := ["A última sessão", "A emenda", "O acordo", "A lata esquecida", "As luzes", "O reconhecimento", "O outro lado da câmera", "A cópia da família"]


static func construir_arco(f: Dictionary) -> void:
	var arco: String = {"romance": "romance", "comedia": "comedia", "drama": "familia", "historico": "familia", "musical": "familia", "policial": "investigacao", "suspense": "investigacao", "terror": "investigacao"}.get(f.genero, "aventura")
	if f.get("motivo", "") == "projetor": arco = "projetor"
	f.arco = arco
	f.objeto = {"romance": "ingresso", "comedia": "pena", "projetor": "rolo", "familia": "carta", "investigacao": "chave", "aventura": "bussola"}[arco]
	var desejos := ["descobrir quem deixou a pista", "cumprir a promessa", "impedir a descoberta", "guardar o segredo", "provar que merece confiança", "reunir o grupo", "negociar a saída"]
	match arco:
		"projetor": desejos[0] = "recuperar a memória da família"
		"romance": desejos[0] = "convidar a outra pessoa para voltar"
		"comedia": desejos[0] = "não ser reconhecido pela assinatura"
		"aventura": desejos[0] = "achar uma saída para o grupo"
		"familia": desejos[0] = "reunir a família antes de vender a casa"
	for i in f.papeis.size(): f.papeis[i].desejo = desejos[i % desejos.size()]
	var meio := 0
	for c in f.cenas:
		var slot := int(c.slot)
		var j := slot if slot < 3 else slot + 1
		if slot == 3:
			j = 3 + mini(1, meio)
			meio += 1
		var e: Array = ARCOS[arco][j]
		if arco == "projetor":
			c.merge({"set": LUGARES_PROJETOR[j], "nome": CINEMA[j], "ext": j == 7, "noite": true, "tipo": ["emocao", "tensao", "dialogo", "revelacao", "tensao", "emocao", "revelacao", "emocao"][j],
				"quem": [0] if j in [0, 7] else [0, 1], "multidao": false}, true)
			if not c.get("autoral", false):
				c.texto = e[1]
				c.pov = 1 if j in [2, 4] else 0
		c.merge({"funcao": e[0], "fala": e[1], "requer": e[2].duplicate(), "entrega": e[3],
			"versao": 1, "segredo": j >= 5, "objeto": f.objeto, "pov": 0, "mao": 1,
			"relacao": [0, 1, 2, 0, -3, 1, 2, 0][j]})
		if c.quem.is_empty(): c.quem = [0]
		c.sabe = c.quem.duplicate()
		if j in [1, 5]: c.sabe = [c.quem[0]]


static func reescrever_cena(f: Dictionary, k: int, texto: String, fala: String, pov: int) -> bool:
	if f.fase not in ["desenvolvimento", "pre", "filmagem"] or k < 0 or k >= f.cenas.size(): return false
	var c: Dictionary = f.cenas[k]
	if c.filmada >= 0 or texto.strip_edges().is_empty() or pov < 0 or pov >= c.quem.size(): return false
	c.merge({"texto": texto.strip_edges(), "fala": fala.strip_edges(), "autoral": true, "pov": pov, "versao": int(c.get("versao", 1)) + 1}, true)
	c.sabe = [c.quem[pov]]
	c.direcao = c.get("direcao", {}).merged({"foco": pov}, true)
	return true
