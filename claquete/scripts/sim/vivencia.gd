class_name Vivencia
extends RefCounted
## Quem é a pessoa que fundou a casa: temperamento, história de vida, laços e a ambição que move a carreira.
## Tudo mora dentro de m.fundador. Efeito que não existe vale zero, então partida antiga e partida sem fundador fazem a mesma conta de antes.
## Os sorteios daqui saem de um dado à parte: a mesma semente continua contando a mesma história.

const MAX_TRACOS := 3

## chave: [frase quando diminui, frase quando aumenta, aumentar é bom, é porcentagem]
const EFEITOS := {
	"cache": ["Cachês %s menores", "Cachês %s maiores", false, true],
	"amizade": ["Relações crescem %s mais devagar", "Relações crescem %s mais rápido", true, true],
	"magoa": ["Desentendimentos pesam %s menos", "Desentendimentos pesam %s mais", false, true],
	"rixa": ["Rixas com rivais crescem %s menos", "Rixas com rivais crescem %s mais", false, true],
	"prazo": ["Produções %s mais curtas", "Produções %s mais longas", false, true],
	"cena": ["Cenas perdem %s na nota", "Cenas ganham %s na nota", true, false],
	"erro": ["Você erra %s menos ao avaliar talentos", "Você erra %s mais ao avaliar talentos", false, true],
	"novato": ["Quem está começando tem %s a menos de interesse", "Quem está começando tem %s a mais de interesse", true, false],
	"famoso": ["Gente famosa tem %s a menos de interesse", "Gente famosa tem %s a mais de interesse", true, false],
	"campanha": ["Campanhas rendem %s menos", "Campanhas rendem %s mais", true, true],
	"sorte": ["Resultados %s mais previsíveis", "Resultados %s mais imprevisíveis", true, true],
	"credito": ["Limite de crédito %s menor", "Limite de crédito %s maior", true, true],
	"custo": ["Filmar custa %s menos", "Filmar custa %s mais", false, true],
	"roteiro": ["Os seus textos perdem %s", "Os seus textos ganham %s", true, false],
	"festival": ["Seleção em festivais com %s a menos", "Seleção em festivais com %s a mais", true, false],
	"reputacao": ["Reputação cresce %s mais devagar", "Reputação cresce %s mais rápido", true, true],
	"imprevisto": ["Imprevistos %s mais raros", "Imprevistos %s mais frequentes", false, true]}

const CURTOS := {"cache": "Cachês", "amizade": "Amizades", "magoa": "Mágoas", "rixa": "Rixas", "prazo": "Prazo", "cena": "Cenas", "erro": "Erro de olheiro", "novato": "Novatos", "famoso": "Famosos", "campanha": "Campanhas",
	"sorte": "Surpresa", "credito": "Crédito", "custo": "Custo do set", "roteiro": "Textos", "festival": "Festivais", "reputacao": "Reputação", "imprevisto": "Imprevistos"}

## chave: [nome, ícone, frase, efeitos, traço que não combina]
const TRACOS := {
	"perfeccionismo": ["Perfeccionismo", "lapis", "A tomada boa é sempre a próxima.", {"cena": 3.0, "prazo": 0.10, "custo": 0.04}, ""],
	"mao_fechada": ["Mão fechada", "dinheiro", "Conta até o cafezinho do set.", {"cache": -0.07, "custo": -0.05, "amizade": -0.20, "famoso": -3.0}, "generosidade"],
	"carisma": ["Carisma", "estrela", "Entra na sala e a conversa muda de rumo.", {"famoso": 7.0, "amizade": 0.15, "prazo": 0.05}, "timidez"],
	"timidez": ["Timidez", "olho", "Prefere a ilha de edição ao tapete vermelho.", {"roteiro": 4.0, "cena": 2.0, "campanha": -0.07, "famoso": -4.0}, "carisma"],
	"risco": ["Gosto pelo risco", "dado", "Se não dá medo, não vale a estreia.", {"sorte": 0.45, "reputacao": 0.25, "credito": -0.15}, "cautela"],
	"cautela": ["Cautela", "cadeado", "Lê o contrato três vezes e dorme antes de assinar.", {"sorte": -0.35, "credito": 0.25, "reputacao": -0.15}, "risco"],
	"garimpo": ["Olho de garimpo", "busca", "Viu o talento antes da fama chegar.", {"erro": -0.25, "novato": 8.0, "famoso": -4.0}, ""],
	"folego": ["Fôlego sem fim", "fogo", "Dorme quando o filme estrear.", {"prazo": -0.10, "imprevisto": 0.25}, "disciplina"],
	"generosidade": ["Generosidade", "coracao", "Divide o crédito e paga o jantar.", {"amizade": 0.35, "magoa": -0.15, "cache": 0.04}, "mao_fechada"],
	"memoria": ["Memória longa", "nota", "Perdoa, mas anota.", {"cache": -0.05, "erro": -0.08, "rixa": 0.40, "magoa": 0.25}, "diplomacia"],
	"nuvens": ["Cabeça nas nuvens", "lua", "Vê o filme inteiro antes de existir roteiro.", {"roteiro": 6.0, "festival": 4.0, "custo": 0.06}, ""],
	"supersticao": ["Superstição", "faisca", "Nunca troca a cadeira de lugar no set.", {"imprevisto": -0.30, "prazo": 0.04}, ""],
	"diplomacia": ["Diplomacia", "aperto", "Todo mundo sai da sala achando que ganhou.", {"rixa": -0.35, "magoa": -0.30, "cena": -1.0}, "memoria"],
	"palanque": ["Gosto por palanque", "megafone", "Toda estreia merece banda, fumaça e multidão.", {"campanha": 0.11, "reputacao": 0.10, "festival": -5.0}, ""],
	"disciplina": ["Disciplina", "relogio", "Cronograma na parede, relógio no pulso.", {"prazo": -0.06, "imprevisto": -0.15, "roteiro": -3.0}, "folego"],
	"notivaga": ["Alma notívaga", "varinha", "As melhores ideias chegam depois da meia-noite.", {"roteiro": 4.0, "amizade": 0.10, "imprevisto": 0.10}, ""]}

## capítulo: [pergunta, ícone, {chave: [título, frase, o que deixou]}]. "dom" sobe uma competência, "ef" soma ao temperamento, "ini" muda o começo.
const CAPITULOS := {
	"infancia": ["Onde o cinema te achou", "casa", {
		"cabine": ["A cabine de projeção", "O projetor esquentava a sala e você trocava os rolos no escuro.", {"dom": "leitura"}],
		"radio": ["O rádio da cozinha", "As vozes vinham sem imagem. As imagens eram por sua conta.", {"dom": "criatividade"}],
		"camera": ["A câmera emprestada", "Você dirigia os primos no quintal e gritava corta.", {"dom": "direcao"}],
		"feira": ["A feira de sábado", "Aprendeu a pechinchar antes de aprender a ler.", {"dom": "negociacao"}],
		"caderno": ["O caderno da venda", "O fiado do bairro inteiro cabia nas suas contas.", {"dom": "financas"}],
		"time": ["O time da rua", "Quem escalava todo mundo era você.", {"dom": "lideranca"}],
		"circo": ["O circo que voltava todo ano", "Antes de a lona subir, você já sabia quem ia ser estrela.", {"dom": "descoberta"}],
		"porta": ["A porta do cinema", "Colava os cartazes e anunciava a sessão para a rua toda.", {"dom": "marketing"}]}],
	"trabalho": ["O primeiro emprego", "bilhete", {
		"bilheteria": ["Na bilheteria", "Pelo vidro, dava para saber quem volta e por quê.", {"ef": {"campanha": 0.04}}],
		"cabos": ["Carregando cabo no set", "Chegava antes da luz e saía depois dela.", {"ef": {"prazo": -0.04}}],
		"jornal": ["Na redação de um jornal", "Escrevia sobre os filmes dos outros até a madrugada.", {"ini": {"reputacao": 5, "seguidores": 0.6}}],
		"agencia": ["No balcão de uma agência", "Atendia o telefone e decorava o preço de cada nome.", {"ef": {"cache": -0.03}}],
		"banco": ["No guichê de um banco", "Gravata, carimbo e a certeza de que não era ali.", {"ef": {"credito": 0.20}}],
		"teatro": ["Num teatro de bairro", "Fazia a luz, o som e o papel de quem faltava.", {"ef": {"novato": 6.0}}],
		"laboratorio": ["No laboratório de revelação", "As mãos cheiravam a química e a cinema.", {"ef": {"custo": -0.04}}],
		"folhetim": ["Escrevendo capítulo por dia", "Folhetim, rádio, o que pagasse. Sem tempo para ter medo da página.", {"ef": {"roteiro": 4.0}}]}],
	"virada": ["O dia em que tudo mudou", "faisca", {
		"curta": ["Um curta que viajou", "Filmado com quase nada e aplaudido em quatro países.", {"ini": {"reputacao": 6}, "ef": {"festival": 3.0}}],
		"fracasso": ["Um fracasso que ninguém esquece", "A sala vazia ensinou mais do que qualquer escola.", {"ini": {"reputacao": -4}, "ef": {"reputacao": 0.35, "cena": 1.0}}],
		"heranca": ["Uma herança inesperada", "Um envelope, uma assinatura e a chance que faltava.", {"ini": {"patrimonio": 0.5}, "ef": {"reputacao": -0.10}}],
		"demissao": ["Uma demissão por telefone", "Era uma casa grande. Você prometeu voltar maior.", {"ini": {"rival": 28}, "ef": {"cena": 2.0}}],
		"gaveta": ["O roteiro da gaveta", "Escrito de madrugada e recusado por todo mundo.", {"ini": {"gaveta": 1}}],
		"dupla": ["A dupla de sempre", "A promessa é dos tempos de escola: a primeira chance se divide.", {"ini": {"dupla": 1}}],
		"viagem": ["Um ano em outro país", "Voltou com uma mala de latas de filme e outro idioma.", {"ini": {"lingua": 1}, "ef": {"custo": -0.02}}],
		"premio": ["Um prêmio que ninguém esperava", "O telefone tocou tanto que você tirou do gancho.", {"ini": {"prestigio": 3}, "ef": {"famoso": 3.0}}]}]}

## O que a pessoa quer da vida. chave: [nome, como se cumpre, ícone, alvo]
const AMBICOES := {
	"primeiro": ["O primeiro longa", "Estrear um filme da casa", "claquete", 1],
	"obra": ["Uma obra-prima", "Lançar um filme com nota 90 ou mais", "estrela", 1],
	"multidao": ["Cem milhões de pessoas", "Somar 100 milhões de ingressos", "bilhete", 100],
	"estatueta": ["O Oscar de melhor filme", "Vencer a categoria principal", "trofeu", 1],
	"palma": ["Tapete em Cannes", "Vencer o Festival de Cannes", "trofeu", 1],
	"revelar": ["Revelar cinco estrelas", "Contratar gente com fama abaixo de 20 que passe de 70", "olho", 5],
	"lider": ["A maior casa do mundo", "Fechar um ano em primeiro nas bilheterias", "sobe", 1],
	"autoria": ["Dez filmes com a minha mão", "Escrever ou atuar em 10 filmes lançados", "lapis", 10],
	"acervo": ["Um acervo de cinquenta filmes", "Lançar 50 filmes", "rolo", 50],
	"estrada": ["Trinta anos de portas abertas", "Manter a carreira por 30 anos", "relogio", 30]}

## Pontos de partida prontos: [nome, frase, origem, traços, infância, emprego, virada, ambição, expressão, roupas por preferência]
const ARQUETIPOS := {
	"cineclube": ["Cinefilia de carteirinha", "Viu tudo. Lembra de tudo. Agora quer fazer.", "cinefilo", ["garimpo", "nuvens"], "cabine", "bilheteria", "curta", "palma", "charme", ["esporte_fino", "malha", "xadrez", "colete"]],
	"set": ["Cria do set", "Conhece cada cabo pelo nome.", "montador", ["perfeccionismo", "disciplina"], "camera", "cabos", "demissao", "obra", "serio", ["workwear", "denim", "couro", "camisa"]],
	"palco": ["Gente de palco", "Sabe onde fica a luz e entra nela.", "interprete", ["carisma", "palanque"], "circo", "teatro", "premio", "estatueta", "sorriso", ["terno_festa", "smoking", "terno"]],
	"caderno": ["Caderno na mão", "Ouve conversa de ônibus e chama de pesquisa.", "roteirista", ["timidez", "notivaga"], "radio", "folhetim", "gaveta", "autoria", "neutro", ["malha", "tweed", "xadrez", "colete"]],
	"contas": ["Contas em dia", "Acredita em arte e em nota fiscal.", "empresario", ["mao_fechada", "cautela"], "caderno", "banco", "heranca", "lider", "serio", ["terno_cruzado", "terno_risca", "terno"]],
	"agenda": ["Agenda cheia", "Conhece alguém que conhece alguém.", "agente", ["diplomacia", "carisma"], "feira", "agencia", "dupla", "revelar", "charme", ["costume", "terno_moderno", "blazer", "terno_cinza"]],
	"aposta": ["Tudo ou nada", "Já perdeu tudo uma vez. Achou emocionante.", "empresario", ["risco", "palanque"], "porta", "jornal", "fracasso", "multidao", "sorriso", ["aviao", "couro", "terno_risca"]],
	"mala": ["Mala pronta", "Fala três línguas e perde o avião em todas.", "cinefilo", ["diplomacia", "folego"], "time", "laboratorio", "viagem", "estrada", "charme", ["linho", "sobretudo", "camisa"]]}

const ASSINATURAS := {"fina": ["GreatVibes", "Fina"], "francesa": ["Parisienne", "Francesa"], "cursiva": ["MarckScript", "De escola"], "bilhete": ["Caveat", "De bilhete"],
	"pincel": ["KaushanScript", "Pincel"], "letreiro": ["Lobster", "Letreiro"], "marcador": ["PermanentMarker", "Marcador"], "pressa": ["RockSalt", "Com pressa"], "solta": ["Sedgwick", "Solta"]}

const LINGUAS_DE_VIAGEM := ["en", "fr", "es", "it", "de", "ja"]
const OFICIOS_DA_DUPLA := {"direcao": "Direção", "roteiro": "Roteiro", "ator": "Atuação", "fotografia": "Fotografia", "montagem": "Montagem", "musica": "Música"}


# ---------------------------------------------------------------- leitura

## Quanto a pessoa muda esta conta. Só vale enquanto ela mesma dirige a casa.
static func efeito(m: Mundo, k: String) -> float:
	var d := m.fundador
	if not d.has("efeitos") or d.get("gestao", "direta") != "direta": return 0.0
	return d.efeitos.get(k, 0.0)


static func capitulo(d: Dictionary, c: String) -> Array:
	return CAPITULOS[c][2].get(d.get("capitulos", {}).get(c, ""), [])


## Soma de traços, capítulos e do que a vida ensinou depois.
static func soma(d: Dictionary) -> Dictionary:
	var r := {}
	var partes := []
	for t in d.get("tracos", []): if TRACOS.has(t): partes.append(TRACOS[t][3])
	for c in CAPITULOS:
		var x := capitulo(d, c)
		if x: partes.append(x[2].get("ef", {}))
	partes.append(d.get("vida", {}).get("licoes", {}))
	for p in partes: for k in p: r[k] = r.get(k, 0.0) + float(p[k])
	return r


## O que cada efeito quer dizer, em palavras: [[texto, é bom], …], com o que ajuda primeiro.
static func frases(ef: Dictionary) -> Array:
	var bons := []
	var maus := []
	for k in EFEITOS:
		var v: float = ef.get(k, 0.0)
		if absf(v) < 0.004: continue
		var E: Array = EFEITOS[k]
		var n := "%d%%" % roundi(absf(v) * 100.0) if E[3] else ("%s ponto%s" % [str(snappedf(absf(v), 0.5)).trim_suffix(".0").replace(".", ","), "" if absf(v) < 1.5 else "s"])
		var bom: bool = (v > 0) == E[2]
		if k == "sorte": bom = true
		(bons if bom else maus).append([(E[1] if v > 0 else E[0]) % n, bom])
	return bons + maus


## O mesmo em etiquetas: [[texto curto, é bom, frase inteira], …].
static func curtas(ef: Dictionary) -> Array:
	var bons := []
	var maus := []
	for k in EFEITOS:
		var v: float = ef.get(k, 0.0)
		if absf(v) < 0.004: continue
		var n := "%d%%" % roundi(absf(v) * 100.0) if EFEITOS[k][3] else str(snappedf(absf(v), 0.5)).trim_suffix(".0").replace(".", ",")
		var f: Array = frases({k: v})[0]
		(bons if f[1] else maus).append(["%s %s%s" % [CURTOS[k], "+" if v > 0 else "−", n], f[1], f[0]])
	return bons + maus


static func heranca_curta(op: Array) -> Array:
	if op.is_empty(): return []
	var x: Dictionary = op[2]
	var r := []
	if x.has("dom"): r.append(["+1 " + Fundador.COMPETENCIAS[x.dom], true])
	var i: Dictionary = x.get("ini", {})
	if i.has("reputacao"): r.append(["Reputação %s%d" % ["+" if i.reputacao > 0 else "−", absi(i.reputacao)], i.reputacao > 0])
	if i.has("seguidores"): r.append(["Leitores fiéis", true])
	if i.has("prestigio"): r.append(["Prestígio +%d" % i.prestigio, true])
	if i.has("patrimonio"): r.append(["Patrimônio +%d%%" % roundi(i.patrimonio * 100.0), true])
	if i.has("rival"): r.append(["Um desafeto", false])
	if i.has("gaveta"): r.append(["Um roteiro pronto", true])
	if i.has("dupla"): r.append(["Alguém de confiança", true])
	if i.has("lingua"): r.append(["Mais um idioma", true])
	var inteiras := heranca(op)
	for q in r.size(): r[q].append(inteiras[q][0])
	return r + curtas(x.get("ef", {}))


## O que um capítulo deixou, em palavras.
static func heranca(op: Array) -> Array:
	if op.is_empty(): return []
	var x: Dictionary = op[2]
	var r := []
	if x.has("dom"): r.append(["+1 em %s" % Fundador.COMPETENCIAS[x.dom], true])
	var i: Dictionary = x.get("ini", {})
	if i.has("reputacao"): r.append(["%s%d de reputação no começo" % ["+" if i.reputacao > 0 else "−", absi(i.reputacao)], i.reputacao > 0])
	if i.has("seguidores"): r.append(["Começa com leitores fiéis", true])
	if i.has("prestigio"): r.append(["+%d de prestígio no começo" % i.prestigio, true])
	if i.has("patrimonio"): r.append(["Patrimônio pessoal %d%% maior" % roundi(i.patrimonio * 100.0), true])
	if i.has("rival"): r.append(["Uma grande casa já começa como desafeto", false])
	if i.has("gaveta"): r.append(["Começa com um roteiro seu em desenvolvimento", true])
	if i.has("dupla"): r.append(["Começa com alguém de confiança no elenco ou na equipe", true])
	if i.has("lingua"): r.append(["Fala mais um idioma", true])
	return r + frases(x.get("ef", {}))


## Competências que a infância deu.
static func dons(d: Dictionary) -> Dictionary:
	var r := {}
	for c in CAPITULOS:
		var x := capitulo(d, c)
		if x and x[2].has("dom"): r[x[2].dom] = r.get(x[2].dom, 0) + 1
	return r


## Liga ou desliga um traço. Os que não combinam se excluem. Devolve o motivo quando não dá.
static func troca_traco(d: Dictionary, t: String) -> String:
	var v: Array = d.get_or_add("tracos", [])
	if t in v:
		v.erase(t)
		return ""
	var contra: String = TRACOS[t][4]
	if contra in v: return "%s não combina com %s." % [TRACOS[t][0], TRACOS[contra][0].to_lower()]
	if v.size() >= MAX_TRACOS: return "São no máximo três traços. Tire um antes."
	v.append(t)
	return ""


static func roupa_de(lista: Array, ano: int) -> String:
	var tem := EditorFundador.roupas_de(ano)
	for r in lista: if r in tem: return r
	return "terno" if "terno" in tem else tem[0]


## Veste um ponto de partida pronto. O rosto, o nome e o corpo não mudam.
static func veste(d: Dictionary, k: String, ano: int) -> void:
	var A: Array = ARQUETIPOS[k]
	d.merge({"arquetipo": k, "origem": A[2], "tracos": A[3].duplicate(), "capitulos": {"infancia": A[4], "trabalho": A[5], "virada": A[6]}, "meta": A[7],
		"roupa": roupa_de(A[9], ano), "profissao": Fundador.ORIGENS[A[2]][1], "contato": Fundador.ORIGENS[A[2]][3], "experiencia": Fundador.sugestao(A[2]), "ambicao": AMBICOES[A[7]][0]}, true)
	d.ensina = fraco(d)
	d.ficha.get_or_add("retrato", {}).expr = A[8]


## Partidas e rascunhos de versões anteriores guardavam o jeito de ser de outra forma: vira o traço equivalente ou a expressão da foto.
static func traduz(d: Dictionary) -> void:
	var j = d.get("jeito")
	if j == null: return
	d.erase("jeito")
	if j is String:
		if j: d.ficha.get_or_add("retrato", {}).get_or_add("expr", j)
		return
	if d.get("tracos", []): return
	var novo := {"perfeccionista": "perfeccionismo", "carismatico": "carisma", "mao_fechada": "mao_fechada", "sonhador": "nuvens", "garimpeiro": "garimpo", "duro": "memoria", "paizao": "generosidade", "estudioso": "disciplina"}
	d.tracos = []
	for k in j: if novo.has(k) and d.tracos.size() < MAX_TRACOS: troca_traco(d, novo[k])


## A competência mais fraca é a que a mentoria costuma ensinar.
static func fraco(d: Dictionary) -> String:
	var r: String = Fundador.COMPETENCIAS.keys()[0]
	for k in Fundador.COMPETENCIAS: if int(d.experiencia.get(k, 0)) < int(d.experiencia.get(r, 0)): r = k
	return r


# ---------------------------------------------------------------- o começo

static func _nova_vida(m: Mundo) -> Dictionary:
	return {"semente": hash([m.fundador.nome, m.estudio.nome, m.ano0, m.rng.seed]), "prox": m.semana + 12, "vistos": {}, "licoes": {}, "album": [], "aulas": 0, "promessa": {}}


static func _a_parte(m: Mundo, sal: Variant, fn: Callable) -> Variant:
	var semente := m.rng.seed
	var estado := m.rng.state
	m.rng.seed = hash([m.fundador.vida.semente, m.semana, sal])
	var r: Variant = fn.call()
	m.rng.seed = semente
	m.rng.state = estado
	return r


## Roda por último na criação do mundo, quando as casas rivais e o mercado já existem.
static func comecar(m: Mundo) -> void:
	var d := m.fundador
	if d.is_empty() or d.has("vida"): return
	d.vida = _nova_vida(m)
	d.efeitos = soma(d)
	_a_parte(m, "nascer", func(): _passado(m, d))


## Carreira de antes de existir temperamento e história de vida: dá para contar uma vez.
static func falta(d: Dictionary) -> bool:
	return d.get("tracos", []).is_empty() and d.get("capitulos", {}).values().all(func(x): return str(x) == "")


## Conta a história no meio da carreira. O passado traz as marcas de sempre, menos a herança: o dinheiro já teria chegado.
static func conta(m: Mundo, x: Dictionary) -> void:
	var d := m.fundador
	if not falta(d): return
	for k in ["tracos", "capitulos", "dupla", "meta", "assinatura", "ensina"]: if x.has(k): d[k] = x[k].duplicate(true) if x[k] is Dictionary or x[k] is Array else x[k]
	if AMBICOES.has(d.get("meta", "")): d.ambicao = AMBICOES[d.meta][0]
	if not d.has("vida"): d.vida = _nova_vida(m)
	var antes: Array = d.vida.album
	d.vida.album = []
	_a_parte(m, "nascer", func(): _passado(m, d, true))
	d.vida.album = antes + d.vida.album
	d.efeitos = soma(d)


## Ilustração de um momento do álbum: capítulo, ambição cumprida ou momento vivido.
static func imagem(d: Dictionary, x: Dictionary) -> String:
	if CAPITULOS.has(x.id): return d.get("capitulos", {}).get(x.id, "")
	if x.id == "ambicao":
		for k in AMBICOES: if AMBICOES[k][0] == x.titulo: return k
	return "m_" + x.id


static func _passado(m: Mundo, d: Dictionary, tarde := false) -> void:
	for c in CAPITULOS:
		var x := capitulo(d, c)
		if x.is_empty(): continue
		d.vida.album.append({"s": m.semana, "id": c, "titulo": x[0], "txt": x[1]})
		var i: Dictionary = x[2].get("ini", {})
		if i.has("reputacao"): d.reputacao = clampf(d.reputacao + float(i.reputacao), 0.0, 100.0)
		if i.has("seguidores"): m.estudio.seguidores += int(1000.0 * float(i.seguidores))
		if i.has("prestigio"): m.estudio.prestigio = clampf(m.estudio.prestigio + float(i.prestigio), 0.0, 100.0)
		if i.has("patrimonio") and not tarde:
			var v: float = d.patrimonio * float(i.patrimonio)
			d.patrimonio += v
			Fundador.registrar(m, "Herança da família", v, 0.0, false)
		if i.has("rival"): _desafeto(m, d, float(i.rival))
		if i.has("gaveta"): _gaveta(m, d)
		if i.has("dupla"): _dupla(m, d)
		if i.has("lingua"): _idioma(m, d)


static func _desafeto(m: Mundo, d: Dictionary, v: float) -> void:
	var casas := Concorrentes.casas(m)
	if casas.is_empty(): return
	casas.sort_custom(func(a, b): return a.prestigio > b.prestigio)
	var c: Dictionary = casas[0]
	c.rixa = minf(100.0, c.rixa + v)
	c.respeito = maxf(5.0, c.respeito - 8.0)
	d.vida.desafeto = c.id


static func _gaveta(m: Mundo, d: Dictionary) -> void:
	var r := Roteiro.criar(m, {"autor": Fundador.ID, "base": 48.0 + 3.0 * d.experiencia.criatividade + 2.0 * d.experiencia.leitura + efeito(m, "roteiro"), "epoca": "atual",
		"pais": m.estudio.pais, "lingua": Banco.paises[m.estudio.pais].lingua})
	r.preco = 0.0
	var f := Producao.criar(m, r)
	f.gaveta = true
	m.filmes[f.id] = f
	d.vida.gaveta = f.id


static func _dupla(m: Mundo, d: Dictionary) -> void:
	var x: Dictionary = d.get("dupla", {})
	var oficio: String = x.get("oficio", "roteiro")
	var sexo: String = x.get("sexo", "") if x.get("sexo", "") in ["F", "M"] else ("F" if m.rng.randf() < 0.5 else "M")
	var p := m.novo_talento(oficio, m.estudio.pais, sexo, clampi(d.idade + m.rng.randi_range(-3, 3), 21, 72), 64.0)
	p.id = m.novo_id("n")
	var nome: String = String(x.get("nome", "")).strip_edges()
	if nome: p.nome = nome
	p.fama = m.rng.randf_range(6.0, 11.0)
	p.desc = "personagem do jogo"
	p.bio = "Personagem do jogo. Estudou com %s e divide com a casa uma promessa antiga." % d.nome
	m.novatos[p.id] = p
	m.mudar_relacao(p.id, 70.0)
	d.amizades[p.id] = 1
	d.vida.dupla = p.id


static func _idioma(m: Mundo, d: Dictionary) -> void:
	for l in LINGUAS_DE_VIAGEM:
		if l in d.linguas or not Banco.linguas.has(l): continue
		d.linguas.append(l)
		m.novatos[Fundador.ID].linguas.append(l)
		return


# ---------------------------------------------------------------- a semana

static func semana(m: Mundo) -> void:
	var d := m.fundador
	if d.is_empty() or d.get("gestao", "direta") != "direta": return
	if not d.has("vida"):
		d.vida = _nova_vida(m)
		d.efeitos = soma(d)
	_mentoria(m, d)
	_promessa(m, d)
	if m.semana % 4 == 0: _ambicao(m, d)
	if m.semana < int(d.vida.prox) or not m.pendencias.is_empty(): return
	_a_parte(m, "momento", func():
		d.vida.prox = m.semana + m.rng.randi_range(20, 34)
		var p := _sorteia(m, d)
		if p: m.pendencias.append(p))


static func album(m: Mundo, id: String, titulo: String, txt: String) -> void:
	m.fundador.vida.album.push_front({"s": m.semana, "id": id, "titulo": titulo, "txt": txt})
	if m.fundador.vida.album.size() > 60: m.fundador.vida.album.resize(60)


## No primeiro e no terceiro ano, a mentoria sobe um ponto naquilo que se combinou aprender.
static func _mentoria(m: Mundo, d: Dictionary) -> void:
	if d.mentores.is_empty() or not d.has("ensina") or d.vida.aulas >= 2: return
	if m.semana - int(d.desde) < [52, 156][d.vida.aulas]: return
	d.vida.aulas += 1
	var k: String = d.ensina
	if int(d.experiencia.get(k, 0)) >= 5: return
	d.experiencia[k] += 1
	m.novatos[Fundador.ID] = Fundador.pessoa(d).merged({"premios": m.novatos[Fundador.ID].premios}, true)
	var txt := "%s sobe para %d com a ajuda de %s." % [Fundador.COMPETENCIAS[k], d.experiencia[k], d.mentores[0]]
	album(m, "mentoria", "Aprendizado", txt)
	m.noticia("estudio", txt, "", Fundador.ID)


static func _promessa(m: Mundo, d: Dictionary) -> void:
	var x: Dictionary = d.vida.promessa
	if x.is_empty(): return
	var nome: String = m.pessoa(x.quem).get("nome", "")
	for f in m.filmes.values():
		if f.lancado < 0 and f.get("sinal", -1) < int(x.s): continue
		if x.quem in Producao.gente(f) and (f.get("sinal", -1) >= int(x.s) or f.lancado >= int(x.s)):
			d.vida.promessa = {}
			m.mudar_relacao(x.quem, 20.0)
			d.reputacao = minf(100.0, d.reputacao + 4.0)
			album(m, "dupla", "Promessa cumprida", "%s está em %s." % [nome, f.titulo])
			m.noticia("estudio", "%s cumpre a promessa: %s está em %s." % [d.nome, nome, f.titulo], f.id, x.quem)
			return
	if m.semana <= int(x.ate): return
	d.vida.promessa = {}
	m.mudar_relacao(x.quem, -28.0)
	album(m, "dupla", "Promessa quebrada", "O ano virou e %s continua esperando." % nome)
	m.noticia("estudio", "%s não esperou mais: o filme prometido por %s não veio." % [nome, d.nome], "", x.quem)


# ---------------------------------------------------------------- a ambição

## [quanto já foi, quanto falta chegar]
static func andamento(m: Mundo, k: String) -> Array:
	var A: Array = AMBICOES[k]
	var v := 0.0
	var ls := m.lancados()
	match k:
		"primeiro", "acervo": v = ls.size()
		"obra": v = float(ls.any(func(f): return f.critica >= 90))
		"multidao": for f in ls: v += f.ingressos
		"estatueta": v = float(m.conquistas.has("oscar"))
		"palma": v = float(m.conquistas.has("palma"))
		"revelar": for id in m.vivos: v += float(m.vivos[id].get("entrou_com", 99.0) < 20.0 and id != Fundador.ID and m.fama(id) > 70.0)
		"lider": v = float(Concorrentes.dados(m).get("anos", {}).values().any(func(a): return int(a.lugar) == 1))
		"autoria": v = m.fundador.get("filmografia", []).size()
		"estrada": v = m.semana / 52
	return [minf(v, float(A[3])), float(A[3])]


static func _ambicao(m: Mundo, d: Dictionary) -> void:
	var k: String = d.get("meta", "")
	if not AMBICOES.has(k) or k in d.get("metas_feitas", []): return
	var x := andamento(m, k)
	if x[0] < x[1]: return
	d.get_or_add("metas_feitas", []).append(k)
	d.reputacao = minf(100.0, d.reputacao + 10.0)
	m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 3.0)
	album(m, "ambicao", AMBICOES[k][0], "A ambição de uma vida, cumprida em %s." % m.data_txt())
	m.noticia("conquista", "%s cumpre a ambição da carreira: %s." % [d.nome, String(AMBICOES[k][0]).to_lower()], "", Fundador.ID)


## Escolhe a próxima. As cumpridas ficam guardadas.
static func mira(m: Mundo, k: String) -> void:
	if not AMBICOES.has(k) or k in m.fundador.get("metas_feitas", []): return
	m.fundador.meta = k
	m.fundador.ambicao = AMBICOES[k][0]


# ---------------------------------------------------------------- momentos

static func _filmes_em(m: Mundo, fase: String) -> Array:
	return m.filmes.values().filter(func(f): return f.fase == fase and not f.get("empresa_anterior", false))


static func _cabe(m: Mundo, d: Dictionary, x: Dictionary) -> bool:
	if m.semana - int(d.vida.vistos.get(x.id, -999)) < 130: return false
	if x.get("unico", false) and d.vida.vistos.has(x.id): return false
	if x.has("traco") and x.traco not in d.get("tracos", []): return false
	if x.has("capitulo") and x.capitulo not in d.get("capitulos", {}).values(): return false
	if x.has("fase") and _filmes_em(m, x.fase).is_empty(): return false
	if x.has("rival") and Concorrentes.casas(m).is_empty(): return false
	if x.has("mentor") and (d.mentores.is_empty() or m.ano() - int(d.nasc) > 62): return false
	if x.has("dupla") and (not m.novatos.has(d.vida.get("dupla", "")) or not d.vida.promessa.is_empty()): return false
	if x.has("anos") and m.semana - int(d.desde) < int(x.anos) * 52: return false
	if x.has("cinco") and (m.semana < 252 or (m.semana + 8) % 260 > 40): return false
	return true


static func _sorteia(m: Mundo, d: Dictionary) -> Dictionary:
	var op := Banco.vivencia.filter(func(x): return _cabe(m, d, x))
	if op.is_empty(): return {}
	# O que nasce de quem a pessoa é aparece mais do que o assunto geral.
	var tot := 0.0
	for x in op: tot += _peso(x)
	var r := m.rng.randf() * tot
	for x in op:
		r -= _peso(x)
		if r <= 0.0: return cartao(m, d, x)
	return cartao(m, d, op[-1])


static func _peso(x: Dictionary) -> float:
	return 4.0 if x.has("cinco") else (3.0 if x.has("capitulo") or x.has("dupla") else (2.0 if x.has("traco") else 1.0))


## Monta o momento com os nomes desta partida e diz o que cada saída custa ou traz.
static func cartao(m: Mundo, d: Dictionary, x: Dictionary) -> Dictionary:
	d.vida.vistos[x.id] = m.semana
	var ctx := {"mentor": d.mentores[0] if d.mentores else "", "anos": str(roundi((m.semana + 8) / 260.0) * 5), "f": "", "casa": ""}
	if x.has("fase"):
		var fs := _filmes_em(m, x.fase)
		var f: Dictionary = fs[m.rng.randi() % fs.size()]
		ctx.merge({"f": f.id, "filme": f.titulo}, true)
	elif x.opcoes.any(func(o): return o.e.has("hype")):
		var v := m.filmes.values().filter(func(f): return f.fase in ["pre", "filmagem", "pos", "pronto"])
		if v: ctx.f = v[-1].id
	if x.has("rival"):
		var cs := Concorrentes.casas(m)
		cs.sort_custom(func(a, b): return a.rixa > b.rixa)
		var c: Dictionary = cs[m.rng.randi() % mini(3, cs.size())]
		ctx.merge({"c": c.id, "casa": c.nome, "chefe": c.chefe.nome}, true)
	if d.vida.get("dupla", "") and m.novatos.has(d.vida.dupla): ctx.dupla = m.pessoa(d.vida.dupla).nome
	var ops := []
	for o in x.opcoes:
		if o.e.has("hype") and ctx.f == "": continue
		ops.append({"t": o.t, "det": detalhe(m, o, ctx), "custo": 0.0, "r": o.r, "e": o.e, "mais": {"promessa": o.get("promessa", false), "aposta": o.get("aposta", false)}})
	var quem := [Fundador.ID]
	if x.has("dupla"): quem = [d.vida.dupla]
	return {"tipo": "vida", "id": x.id, "ic": x.ic, "titulo": String(x.titulo).format(ctx), "texto": String(x.texto).format(ctx), "opcoes": ops, "ctx": ctx, "filme": ctx.f, "quem": quem}


static func _sinal(v: float) -> String:
	return ("+" if v > 0 else "−") + str(snappedf(absf(v), 0.1)).trim_suffix(".0").replace(".", ",")


## Custos e efeitos por extenso, na mesma ordem em que são aplicados.
static func detalhe(m: Mundo, o: Dictionary, ctx: Dictionary) -> String:
	var e: Dictionary = o.e
	var r := []
	var f: Dictionary = m.filmes.get(ctx.f, {})
	if e.has("custo") and f:
		var v: float = float(e.custo) * f.orcamento
		r.append(("Custa %s" if v > 0 else "Economiza %s") % m.dinheiro(absf(v)))
	if o.get("aposta", false): r.append("Vale %s" % m.dinheiro(float(e.caixa) * m.indice()))
	elif e.has("caixa"): r.append(("Custa %s" if e.caixa > 0 else "Rende %s") % m.dinheiro(absf(float(e.caixa)) * m.indice()))
	if e.has("semanas"): r.append("%s semana" % _sinal(e.semanas))
	if e.has("espera"): r.append("%d semanas a mais no texto" % int(e.espera))
	for x in [["clima", "clima no set"], ["elenco", "com o elenco e a equipe"], ["hype", "expectativa"], ["rep", "reputação"], ["prest", "prestígio"], ["respeito", "respeito da casa"], ["respeito_todos", "respeito das casas rivais"], ["rixa", "rixa"], ["ajuste", "na nota do filme"], ["original", "originalidade"], ["estrutura", "estrutura"], ["dupla", "com %s" % ctx.get("dupla", "")]]:
		if e.has(x[0]) and (x[0] != "clima" or Bastidores.ligado(m)): r.append("%s %s" % [_sinal(e[x[0]]), x[1]])
	if e.has("seguidores"): r.append("Mais gente de olho")
	if e.get("novato", false): r.append("Um nome novo no mercado")
	for x in frases(e.get("ef", {})): r.append(x[0])
	return "  ·  ".join(r) if r else "Sem custo"


static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var txt: String = _a_parte(m, "decide" + p.id, func(): return _aplica(m, p, op))
	album(m, p.id, p.titulo, txt)
	if m.filmes.has(p.ctx.f): m.filmes[p.ctx.f].diario.push_front([m.semana, txt])
	return txt


static func _aplica(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var d := m.fundador
	var e: Dictionary = op.e
	var ctx: Dictionary = p.ctx
	var f: Dictionary = m.filmes.get(ctx.f, {})
	if op.mais.aposta: return _aposta(m, f, ctx, float(e.caixa) * m.indice())
	if e.has("custo") and f:
		var v: float = float(e.custo) * f.orcamento
		if v > 0: m.paga_filme(f, v)
		else:
			m.receber(-v)
			f.gasto += v
	if e.has("caixa"):
		if e.caixa > 0: m.pagar(float(e.caixa) * m.indice())
		else: m.receber(-float(e.caixa) * m.indice())
	if f:
		if e.has("semanas") and f.fase in Producao.FASES: f.prazo[f.fase] = maxi(int(f.semana_fase) + 1, int(f.prazo[f.fase]) + int(e.semanas))
		if e.has("espera"): f.reescrita_ate = maxi(int(f.get("reescrita_ate", 0)), m.semana) + int(e.espera)
		if e.has("hype"): f.hype += float(e.hype)
		if e.has("ajuste"): f.ajuste += float(e.ajuste)
		for k in ["original", "estrutura"]: if e.has(k): f.partes[k] = minf(99.0, f.partes[k] + float(e[k]))
		if e.has("elenco"): for id in Producao.gente(f): if id != Fundador.ID: m.mudar_relacao(id, float(e.elenco))
	if e.has("clima") and Bastidores.ligado(m): m.bastidores.clima = clampf(m.bastidores.clima + float(e.clima), 0.0, 100.0)
	if e.has("rep"): d.reputacao = clampf(d.reputacao + float(e.rep), 0.0, 100.0)
	if e.has("prest"): m.estudio.prestigio = clampf(m.estudio.prestigio + float(e.prest), 0.0, 100.0)
	if e.has("seguidores"): m.estudio.seguidores += int(float(e.seguidores) * (400.0 + m.estudio.seguidores * 0.04))
	if ctx.has("c"):
		var c := Concorrentes.casa(m, ctx.c)
		if c:
			if e.has("respeito"): c.respeito = clampf(c.respeito + float(e.respeito), 0.0, 100.0)
			if e.has("rixa"): c.rixa = clampf(c.rixa + float(e.rixa), 0.0, 100.0)
	if e.has("respeito_todos"): for c in Concorrentes.casas(m): c.respeito = clampf(c.respeito + float(e.respeito_todos), 0.0, 100.0)
	if e.has("dupla"): m.mudar_relacao(d.vida.dupla, float(e.dupla))
	if e.get("gato", false): m.estudio.gato = m.semana
	if op.mais.promessa: d.vida.promessa = {"quem": d.vida.dupla, "s": m.semana, "ate": m.semana + 52}
	if e.get("novato", false):
		var id := Bastidores.inventar(m, "ator" if m.rng.randf() < 0.7 else "direcao", m.estudio.pais, "F" if m.rng.randf() < 0.5 else "M", m.rng.randi_range(19, 27), m.rng.randf_range(3.0, 9.0))
		var x: Dictionary = m.novatos[id]
		x.talento = maxi(x.talento, m.rng.randi_range(66, 86))
		x.desc = "talento novo"
		x.bio = "Personagem do jogo. Chegou ao mercado em %d, pelas mãos de %s." % [m.ano(), d.nome]
		m.mudar_relacao(id, 30.0)
		ctx.novato = x.nome
		m.noticia("talento", "%s aparece pela primeira vez, num teste de %s." % [x.nome, m.estudio.nome], "", id)
	if e.has("ef"):
		for k in e.ef: d.vida.licoes[k] = d.vida.licoes.get(k, 0.0) + float(e.ef[k])
		d.efeitos = soma(d)
	return String(op.r).format(ctx)


## Quanto melhor a leitura do filme na mesa, maior a chance de ganhar.
static func _aposta(m: Mundo, f: Dictionary, ctx: Dictionary, v: float) -> String:
	var chance := clampf(0.5 + (float(f.get("qualidade", 60.0)) - 60.0) / 60.0, 0.2, 0.85)
	var c := Concorrentes.casa(m, ctx.c)
	if m.rng.randf() < chance:
		m.receber(v)
		if c: c.respeito = minf(100.0, c.respeito + 6.0)
		m.fundador.reputacao = minf(100.0, m.fundador.reputacao + 2.0)
		return "Na sessão fechada, %s riu nos lugares certos e pagou %s antes de as luzes acenderem." % [ctx.chefe, m.dinheiro(v)]
	m.pagar(v)
	if c: c.rixa = maxf(0.0, c.rixa - 4.0)
	return "%s bocejou no segundo ato. O jantar para cem custou %s, com sobremesa." % [ctx.chefe, m.dinheiro(v)]
