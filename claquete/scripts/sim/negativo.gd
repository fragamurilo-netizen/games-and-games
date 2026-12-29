extends RefCounted
## Livro de continuidade, negativo e lista de decisões de montagem. Guarda instruções, nunca pixels.
## As tomadas são identificadas por filme + cena + número de claquete. O índice da cena não muda quando
## o montador a desloca. Uma cópia usa um dicionário de fotogramas, mesmo quando repete o mesmo plano.

const VERSAO := 1
const EDICOES := {"sala": "Comercial", "diretor": "Da direção"}
const PLANOS := {"geral": "Aberto", "medio": "Médio", "dois": "Dupla", "close": "Reação", "ombro": "Contraplano", "detalhe": "Mostrar a pista", "cobertura": "Rodar os dois"}
const LUZ := {"natural": "Natural", "quente": "Âmbar", "fria": "Azul", "projetor": "Feixe e fumaça"}
const INTENCAO := {"contida": "Conter", "aberta": "Explodir", "hesita": "Hesitar"}
const SOM := {"seco": "Corte seco", "ponte": "Som em ponte", "pausa": "Pausa"}
const MAX_TOMADAS := 8


static func direcao(c: Dictionary) -> Dictionary:
	var plano: String = {"reacao": "close", "pista": "medio", "pergunta": "geral", "verdade": "detalhe"}.get(c.get("funcao", ""), "dois" if c.quem.size() > 1 else "medio")
	var d := {"plano": plano, "foco": c.get("pov", 0), "marca": 0, "camera": 0, "lente": 50, "mao": c.get("mao", 1),
		"luz": "projetor" if c.set == "teatro" and c.noite else "natural", "intencao": "contida", "ritmo": 1.0, "ensaio": false}
	d.merge(c.get("direcao", {}), true)
	d.foco = clampi(int(d.foco), 0, maxi(0, c.quem.size() - 1))
	return d


static func tomada(c: Dictionary, n := -1) -> Dictionary:
	var v: Array = c.get("tomadas", [])
	if n < 0: n = int(c.get("escolhida", 0))
	return v[n] if n >= 0 and n < v.size() else {}


static func registrar(m: Mundo, f: Dictionary, k: int, custo: float, semanas: int, legado := false) -> void:
	var c: Dictionary = f.cenas[k]
	var d := direcao(c)
	if not c.has("tomadas"): c.tomadas = []
	var n: int = c.tomadas.size()
	var id := "%s/%d/%d" % [f.id, k, n]
	var ano := m.ano0 + int(c.filmada) / 52
	var q := Quadro.base(m, f, k, {"ano": ano})
	q.semente = hash(id)
	q.merge(d, true)
	q.adereco = c.get("objeto", Banco.trailers.adereco.get(c.set, "chave"))
	q.plano = "close" if d.plano == "cobertura" else d.plano
	q.portador = c.get("funcao", "") in ["pista", "reacao"]
	q.projecao = f.get("arco", "") == "projetor" and c.get("funcao", "") in ["reacao", "verdade"]
	var pessoa := int(c.quem[d.foco]) if c.quem else 0
	var t := {"id": id, "ano": ano, "data": c.filmada, "roteiro": int(f.reescritas) + int(c.get("versao", 1)), "direcao": d,
		"quadro": q, "custo": custo, "semanas": semanas, "nota": c.nota, "abordagem": c.abordagem, "legado": legado,
		"dur": snappedf((14.0 + float(q.semente % 4)) / float(d.ritmo), 0.1), "pov": pessoa,
		"continuidade": {"set": c.set, "noite": c.noite, "mao": d.mao, "objeto": q.adereco, "sabe": c.get("sabe", []).duplicate()},
		"texto": c.texto, "fala": c.get("fala", ""), "voz": Nomes.chama(f.papeis[pessoa]), "nome": c.nome,
		"elenco": c.quem.map(func(i): return f.papeis[i].ator)}
	c.tomadas.append(t)
	escolher(c, n)


static func escolher(c: Dictionary, n: int, reacao := -1) -> bool:
	var t := tomada(c, n)
	if t.is_empty() or (reacao >= 0 and tomada(c, reacao).is_empty()): return false
	c.escolhida = n
	c.reacao = reacao
	c.abordagem = t.abordagem
	c.erase("nova_abordagem")
	c.nota = float(t.nota) if reacao < 0 else lerpf(t.nota, tomada(c, reacao).nota, 0.34)
	c.antologica = c.nota >= 90.0
	c.filmada = t.data
	c.entrada = 0.0
	c.saida = 0.0
	return true


static func ordem(f: Dictionary, incluir_fora := false) -> Array:
	var v: Array = f.corte.get("ordem", range(f.cenas.size())).duplicate()
	if incluir_fora: return v
	return v.filter(func(k): return f.cenas[k].corte)


static func mover(f: Dictionary, k: int, passo: int) -> bool:
	if f.fase != "pos": return false
	var v := ordem(f, true)
	var i := v.find(k)
	if i < 0 or i + passo < 0 or i + passo >= v.size(): return false
	v.remove_at(i)
	v.insert(i + passo, k)
	f.corte.ordem = v
	f.corte.seu = true
	return true


static func duracao(c: Dictionary) -> float:
	return maxf(4.0, float(tomada(c).get("dur", 14)) - float(c.get("entrada", 0)) - float(c.get("saida", 0)))


## Verifica a cadeia de informação do corte em exibição, sem descobrir a nota oculta.
static func continuidade(f: Dictionary) -> Dictionary:
	var avisos := []
	var sabe := {}
	var plateia := {}
	var relacao := 0
	var v := ordem(f)
	var total := 0.0
	for k in v: total += duracao(f.cenas[k])
	var tempo := 0.0
	var custo := 0.0
	var por_cena := {}
	for k in v:
		var c: Dictionary = f.cenas[k]
		var t := tomada(c)
		var d: Dictionary = t.get("direcao", direcao(c))
		var minuto := maxi(1, roundi(float(f.corte.get("dur", f.dur)) * tempo / maxf(1, total)))
		var problema := ""
		var corta_pista: bool = c.get("funcao", "") == "pista" and float(c.get("entrada", 0)) > 3
		for chave in c.get("requer", []):
			if not plateia.has(chave):
				problema = "Faltou preparar a %s antes de “%s”." % [chave, c.nome]
				custo += 6.0
				break
		if c.get("funcao", "") == "reacao" and d.plano in ["detalhe", "cobertura"] and not c.get("guardar", false):
			plateia["imagem"] = k
			if f.genero in ["suspense", "terror", "policial"]:
				problema = "Vi a resposta em “%s” antes do clímax. Perdi o suspense." % c.nome
				custo += 4.0
		if c.get("reacao", -1) >= 0 and t:
			var b := tomada(c, c.reacao)
			if b and (b.direcao.mao != d.mao or b.direcao.luz != d.luz):
				problema = "A luz ou a mão do objeto muda no contraplano de “%s”." % c.nome
				custo += 3.0
		if not problema.is_empty(): avisos.append({"min": minuto, "texto": problema, "cena": k})
		if not corta_pista and c.has("entrega"):
			plateia[c.entrega] = k
			for i in c.get("sabe", []):
				if not sabe.has(i): sabe[i] = []
				sabe[i].append(c.entrega)
		relacao += int(c.get("relacao", 0))
		por_cena[k] = {"min": minuto, "relacao": relacao, "sabe": sabe.duplicate(true)}
		tempo += duracao(c)
	return {"avisos": avisos, "sabe": sabe, "relacao": relacao, "plateia": plateia, "custo": minf(24, custo), "cenas": por_cena}


## São apenas referências às tomadas originais e pontos de corte. Ainda se pode recuperar um outro corte.
static func guardar(f: Dictionary, nome: String) -> bool:
	if f.fase != "pos" or not EDICOES.has(nome) or ordem(f).is_empty(): return false
	if not f.has("versoes"): f.versoes = {}
	var lista := []
	for c in f.cenas:
		lista.append({"corte": c.corte, "escolhida": c.get("escolhida", 0), "reacao": c.get("reacao", -1), "entrada": c.get("entrada", 0), "saida": c.get("saida", 0), "som": c.get("som", "seco"), "guardar": c.get("guardar", false)})
	f.corte.edicao = nome
	f.versoes[nome] = {"corte": f.corte.duplicate(true), "cenas": lista, "avisos": continuidade(f).avisos.size()}
	return true


static func restaurar(f: Dictionary, nome: String) -> bool:
	if f.fase != "pos" or not f.get("versoes", {}).has(nome): return false
	var versao: Dictionary = f.versoes[nome]
	f.corte = versao.corte.duplicate(true)
	for i in f.cenas.size():
		var a: Dictionary = versao.cenas[i]
		escolher(f.cenas[i], a.escolhida, a.reacao)
		f.cenas[i].merge(a, true)
	return true


static func _plano(v: Array, k: int, t: Dictionary, plano: String, dur: float, legenda: String, parte: String, tempo: float, som: String, imagens: Dictionary) -> void:
	# A legenda e a interpretação acompanham o tempo da tomada mesmo numa busca no meio da cena.
	var q: Dictionary = t.quadro
	if not imagens.has(t.id): imagens[t.id] = q.duplicate(true)
	var foco: int = int(q.foco)
	if plano == "ombro" and q.pers.size() < 2: plano = "close"
	var op := {"cena": k, "nome": t.nome, "plano": plano, "foco": foco, "fonte": t.id, "sem": q.semente,
		"locutor": int(q.foco), "origem": tempo, "legenda": legenda, "som": som, "mov": "aprox" if plano in ["close", "detalhe"] else "fixo"}
	v.append(Trailer._corte("quadro", dur, parte, op))


## Monta em cima de um único negativo. A mão e o locutor continuam os da tomada
## mesmo se a câmera estiver observando quem ouve. A reação manual A+B tem prioridade.
static func _cobrir(v: Array, k: int, c: Dictionary, t: Dictionary, a: String, dur: float, primeiro: String, fala: String, parte: String, entrada: float, som: String, imagens: Dictionary) -> void:
	var n: int = t.quadro.pers.size()
	var foco := int(t.quadro.foco)
	var outro := (foco + 1) % n
	var avanca := "esq" if foco % 2 else "dir"
	var insere: bool = c.get("funcao", "") in ["pista", "desvio"] and entrada <= 3 and not c.get("guardar", false) and not t.quadro.get("projecao", false)
	# Cena longa começa pelo lugar: a câmera chega antes da conversa.
	if dur >= 13.0:
		var chega := _chegada(c, t, a, v)
		if chega != "":
			var d0 := dur * 0.16
			_plano(v, k, t, chega, d0, primeiro, parte, entrada, som, imagens)
			v[-1].locutor = -1
			v[-1].mov = ["dir", "esq", "afasta", "sobe"][absi(int(t.quadro.semente)) % 4] if t.ano >= 1930 else "fixo"
			dur -= d0
			entrada += d0
			som = "ponte"
			primeiro = ""
	var d1 := dur * (0.32 if primeiro != "" or a == "detalhe" else 0.235)
	var d2 := dur * (0.2 if insere else 0.245)
	var d3 := dur - d1 - d2
	_plano(v, k, t, a, d1, primeiro, parte, entrada, som, imagens)
	v[-1].locutor = -1
	if a in ["geral", "dois", "medio"]: v[-1].mov = avanca
	var perto := _de_perto(c, t, a, v)
	var insert := "detalhe" if insere else _de_apoio(c, t, a, perto, v)
	var reacao_depois: bool = not insere and c.get("funcao", "") in ["pacto", "perda", "resposta", "verdade"]
	if reacao_depois:
		_plano(v, k, t, perto, d3, fala, parte, entrada + d1, "ponte", imagens)
		_plano(v, k, t, insert if n > 1 else "geral", d2, "", parte, entrada + d1 + d3, "ponte", imagens)
		v[-1].foco = outro
		v[-1].mov = "afasta" if n == 1 else "fixo"
	else:
		_plano(v, k, t, insert, d2, "", parte, entrada + d1, "ponte", imagens)
		if not insere: v[-1].foco = outro
		_plano(v, k, t, perto, d3, fala, parte, entrada + d1 + d2, "ponte", imagens)


## O plano que abre a cena longa: o lugar visto de longe, as costas de quem chega ou o vidro da janela.
static func _chegada(c: Dictionary, t: Dictionary, a: String, v: Array) -> String:
	var ja := _recentes(v, 5)
	for p in [["longe", "costas", "vazio"], ["costas", "longe", "vazio"], ["janela", "vazio", "longe"], ["vazio", "longe", "costas"]][absi(int(t.quadro.semente)) / 3 % 4]:
		if p != a and p not in ja and Quadro.cabe(p, c, t.quadro.get("epoca", "atual")): return p
	return ""


## Enquadramentos usados há pouco: repetir o mesmo olhar toda cena cansa.
static func _recentes(v: Array, n: int) -> Array:
	return v.slice(-n).filter(func(x): return x.t == "quadro").map(func(x): return x.plano)


## O plano da fala: close quase sempre; no susto, na revelação e no auge a câmera chega aos olhos, à fresta ou ao espelho.
static func _de_perto(c: Dictionary, t: Dictionary, a: String, feito: Array) -> String:
	var ja := _recentes(feito, 8)
	ja.erase("close")
	var h := absi(int(t.quadro.semente)) / 7
	var v: Array = {"susto": ["olhos", "fresta"], "tensao": ["fresta", "olhos", "close"], "revelacao": ["olhos", "espelho", "close"], "emocao": ["close", "espelho", "olhos", "janela"], "romance": ["close", "olhos", "janela"],
		"confronto": ["close", "olhos", "baixo"], "acao": ["baixo", "close"], "luta": ["baixo", "olhos"], "perseguicao": ["carro", "baixo", "close"]}.get(c.tipo, ["close", "close", "janela", "baixo"])
	for i in v.size():
		var p: String = v[(h + i) % v.size()]
		if p != a and p not in ja and Quadro.cabe(p, c, t.quadro.get("epoca", "atual")) and not (p == "carro" and t.quadro.pers.any(func(q): return float(q.op.get("idade", 30)) < 18.0)): return p
	return "close" if a != "close" else "medio"


## O plano entre um e outro: quem escuta, o grupo inteiro, o carro em movimento.
static func _de_apoio(c: Dictionary, t: Dictionary, a: String, perto: String, feito: Array) -> String:
	var ja := _recentes(feito, 4)
	ja.erase("ombro")
	var n: int = t.quadro.pers.size()
	var h := absi(int(t.quadro.semente)) / 11
	var v := ["ombro", "ombro", "grupo", "dois"] if n > 2 else (["ombro", "ombro", "dois", "costas"] if n > 1 else ["medio", "costas", "janela", "espelho"])
	for i in v.size():
		var p: String = v[(h + i) % v.size()]
		if p not in [a, perto] and p not in ja and Quadro.cabe(p, c, t.quadro.get("epoca", "atual")): return p
	return "geral" if a != "geral" else "close"


## Emendas entre cenas, do jeito de cada época, e tela dividida no auge dos filmes de movimento.
static func _emendas(v: Array, capitulos: Array, genero: String, ano: int, corrido: bool) -> void:
	var inicio := {}
	for i in capitulos.size(): inicio[capitulos[i][0]] = i
	var antes := ""
	for i in v.size():
		var c: Dictionary = v[i]
		if c.t != "quadro": continue
		if inicio.has(i):
			var h := absi(int(c.sem)) / 5 % 6
			if c.get("som", "") == "ponte": c.trans = "corte"
			elif ano < 1930: c.trans = "iris" if h < 3 or inicio[i] == 0 else "fade"
			elif inicio[i] == 0 or c.parte != antes: c.trans = "fade"
			elif ano < 1962: c.trans = "cortina" if h < 2 and genero in ["aventura", "comedia", "acao", "historico", "fantasia"] else ("fade" if h == 2 else "corte")
			elif genero in ["acao", "comedia", "policial"] and h == 0: c.trans = "chicote"
			elif genero in ["terror", "suspense", "ficcao"] and h == 0 and ano >= 1999: c.trans = "falha"
			elif h == 1 and ano in range(1968, 1999): c.trans = "queima"
			else: c.trans = "corte"
		antes = c.parte
	if ano < 1966 or not corrido or genero not in ["acao", "policial", "musical", "comedia", "aventura", "ficcao"]: return
	var auge := range(v.size()).filter(func(i): return v[i].t == "quadro" and v[i].parte == "climax" and v[i].legenda == "" and v[i].dur >= 2.0)
	if auge.is_empty(): return
	var x: Dictionary = v[auge[0]]
	var q := {}
	for c in v: if c.t == "quadro" and c.fonte == x.fonte and c.plano != x.plano: q = c
	if q: x.junto = [{"cena": q.cena, "plano": q.plano, "foco": q.foco, "sem": q.sem, "fonte": q.fonte, "mov": "sobe"}]


## Letreiros do fim, na ordem de um filme de verdade.
static func _letreiros(m: Mundo, f: Dictionary, studio: String) -> Array:
	var v := [[m.pessoa(f.equipe.direcao.id).get("nome", studio), "Direção", 3.0]]
	var autor: String = m.pessoa(f.get("autor", "")).get("nome", "")
	if autor: v.append([autor, "Roteiro", 1.7])
	var ps: Array = f.papeis.filter(func(p): return p.ator != "")
	for p in ps.slice(0, 4): v.append([m.pessoa(p.ator).get("nome", ""), p.nome, 1.7])
	for q in [["fotografia", "Fotografia"], ["musica", "Música"], ["montagem", "Montagem"]]:
		var nome: String = m.pessoa(f.equipe[q[0]].id).get("nome", "")
		if nome: v.append([nome, q[1], 1.4])
	return v.filter(func(x): return x[0] != "")


## A edição condensada nasce do mesmo material da ilha. Para variar a duração sem retimar entradas,
## toda a sequência é projetada a uma velocidade comum, respeitando os intervalos entre os planos.
static func copia(m: Mundo, f: Dictionary) -> Dictionary:
	var v := []
	var imagens := {}
	var ano := m.ano0 + int(f.get("filmado", m.semana)) / 52
	var marca: Dictionary = f.get("marca", {"nome": m.estudio.nome}).duplicate(true)
	var studio := str(marca.get("nome", m.estudio.nome))
	v.append(Trailer._corte("estudio", 2.8, "abre", {"txt": studio}))
	v.append(Trailer._corte("titulo", 3.6, "abre"))
	var lista := ordem(f)
	var retida := {}
	var capitulos := []
	var cobrir: bool = f.corte.get("cobertura_auto", true)
	for k in lista:
		var c: Dictionary = f.cenas[k]
		if c.filmada < 0: continue
		var t := tomada(c)
		if t.is_empty():
			# Só partidas anteriores a esta versão. Reconstrói na data da filmagem sem alterar o save.
			var local := f.duplicate()
			local.cenas = f.cenas.duplicate()
			local.cenas[k] = c.duplicate(true)
			registrar(m, local, k, 0, 0, true)
			t = tomada(local.cenas[k])
		var partes := ["abre", "vira", "vira", "sobe", "sobe", "climax", "fim"]
		var parte: String = partes[clampi(c.slot, 0, 6)]
		var plano: String = t.direcao.plano
		var a: String = t.quadro.plano
		var b: String = "detalhe" if plano == "cobertura" else a
		var dur := duracao(c)
		var entrada := float(c.get("entrada", 0))
		var som: String = c.get("som", "seco")
		var decisao: bool = c.get("funcao", "") == "reacao"
		var primeiro := str(t.texto)
		if c.slot == 0 and not c.get("autoral", false) and f.get("arco", "") != "projetor": primeiro = f.premissa
		if c.get("funcao", "") == "pista" and entrada > 3.0: primeiro = ""
		var fala: String = t.fala
		if c.get("funcao", "") == "resposta": fala = Roteiro.FIM.get(f.corte.final, fala)
		if primeiro == fala: primeiro = ""
		if c.get("funcao", "") == "pista" and entrada > 3.0: fala = ""
		if fala != "": fala = "%s  —  %s" % [t.voz, fala]
		if decisao and c.get("guardar", false) and plano in ["detalhe", "cobertura"]:
			retida = {"k": k, "t": t}
			if plano == "detalhe": continue
			b = a
		if c.slot == 5 and retida:
			_plano(v, retida.k, retida.t, "detalhe", 4.2, "", parte, 0, "pausa", imagens)
			retida = {}
		capitulos.append([v.size(), t.nome])
		var segundo := tomada(c, int(c.reacao)) if int(c.get("reacao", -1)) >= 0 else {}
		if segundo: b = segundo.quadro.plano
		else: segundo = t
		if cobrir and a == b and segundo.id == t.id and dur >= 9.0 and a not in ["vazio", "contra"] and t.quadro.pers.size() > 0 and not (c.get("funcao", "") == "pista" and entrada > 3):
			_cobrir(v, k, c, t, a, dur, primeiro, fala, parte, entrada, som, imagens)
		elif a == b and segundo.id == t.id:
			_plano(v, k, t, a, dur, primeiro, parte, entrada, som, imagens)
			v[-1].resposta = fala
		else:
			_plano(v, k, t, a, dur * 0.58, primeiro, parte, entrada, som, imagens)
			_plano(v, k, segundo, b, dur * 0.42, fala, parte, 0, som, imagens)
	if retida: _plano(v, retida.k, retida.t, "detalhe", 4.2, "", "fim", 0, "pausa", imagens)
	if imagens.is_empty(): return {}
	var letreiros := _letreiros(m, f, studio)
	for i in letreiros.size(): v.append(Trailer._corte("credito", letreiros[i][2], "fim", {"txt": letreiros[i][0], "sub": letreiros[i][1], "trans": "fade" if i == 0 else "corte"}))
	v.append(Trailer._corte("preto", 1.2, "fim"))
	var fixos := 0.0
	for p in v: if p.t != "quadro": fixos += p.dur
	var duracao_planos := Trailer.duracao(v) - fixos
	var escala := clampf((1.0 + (50.0 - float(f.corte.ritmo)) * 0.003) * duracao_planos * (0.79 if cobrir else 1.0), 79.1, 178.0 - fixos) / duracao_planos
	for p in v:
		if p.t == "quadro": p.dur *= escala
	if cobrir: _emendas(v, capitulos, f.genero, ano, f.corte.ritmo >= 45)
	var tr := {"versao": VERSAO, "filme": true, "titulo": f.titulo, "ano": ano, "semana": m.semana, "genero": f.genero,
		"promessa": "fiel", "imagens": imagens, "cortes": v, "capitulos": capitulos, "ritmo": f.corte.ritmo,
		"marca": marca, "plateia": int(f.get("testado", {}).get("publico", -1)), "formato": f.formato, "capa": Cartaz.de(m, f).duplicate(true), "edicao": f.corte.get("edicao", "sala")}
	Trucagem.aplicar(m,f,v,false)
	tr.som = Banco.trailers.musicas[f.genero].duplicate(true)
	tr.seg = Trailer.duracao(v)
	return tr


## Reaproveitar a pista já rodada custa uma diária de montagem. Só há cobrança com mudança real.
static func conserto(f: Dictionary, aplicar := false) -> Dictionary:
	if f.fase != "pos": return {}
	var v := ordem(f, true)
	var faltas: Array = continuidade(f).avisos
	if faltas.is_empty(): return {}
	var k: int = faltas[0].cena
	var alvo: Dictionary = f.cenas[k]
	for chave in alvo.get("requer", []):
		for item in v:
			var c: Dictionary = f.cenas[item]
			if c.get("entrega", "") != chave: continue
			if c.corte and v.find(item) < v.find(k) and float(c.get("entrada", 0)) <= 3: break
			if aplicar:
				c.corte = true
				c.entrada = 0.0
				if v.find(item) > v.find(k):
					v.erase(item)
					v.insert(v.find(k), item)
					f.corte.ordem = v
				f.corte.seu = true
			return {"txt": "Repor “%s” antes de “%s”" % [c.nome, alvo.nome], "custo": f.orcamento * 0.002}
	return {}


static func reparar(m: Mundo, f: Dictionary) -> bool:
	var op := conserto(f)
	if not op or m.estudio.caixa < float(op.custo) * (1.0 - float(f.socio.parte)): return false
	conserto(f, true)
	m.paga_filme(f, op.custo)
	f.diario.push_front([m.semana, "Montagem · %s." % op.txt])
	return true


## A troca de letreiro ainda é permitida entre o fim da pós e o lançamento. O resto está na lata.
static func lacrar(m: Mundo, f: Dictionary) -> void:
	if f.get("cenas", []).is_empty() or f.get("copia", {}).has("estreia"): return
	if not f.get("copia", {}): f.copia = copia(m, f)
	if not f.copia: return
	f.copia.titulo = f.titulo
	f.copia.capa = Cartaz.de(m, f).duplicate(true)
	f.copia.estreia = m.semana
