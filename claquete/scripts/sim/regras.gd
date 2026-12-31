class_name Regras
extends RefCounted
## As regras da casa: o que a pessoa ajusta ao abrir uma carreira, além do tamanho e do dinheiro. Ficam em estudio.regras.
## Sem regra gravada vale o padrão, então partida antiga e teste de equilíbrio não mudam em nada.

const PADRAO := {"sessao": "normal", "caixa": 100, "prestigio": 0, "deps": 0, "banco": 16, "imprevistos": 100, "seguro": 100, "salas": 100, "custos": 100, "critica": 0, "rivais": true, "lia": "nada", "guia": true, "herancas": []}
## Jeitos prontos de jogar. O que a sessão não diz fica no padrão.
const SESSOES := {
	"matine": ["Matinê", "Mais caixa, banco paciente, set tranquilo e a Lia cuidando do básico. Para aprender sem susto.", {"caixa": 150, "banco": 32, "imprevistos": 50, "custos": 80, "critica": 3, "lia": "basico"}],
	"normal": ["Sessão das oito", "O jogo como foi pensado: dá para errar uma vez.", {}],
	"meia_noite": ["Sessão da meia-noite", "Caixa curto, banco apressado, crítica azeda e set cheio de surpresa.", {"caixa": 75, "banco": 8, "imprevistos": 150, "custos": 115, "critica": -4, "salas": 90}],
	"ensaio": ["Ensaio livre", "Dinheiro sobrando e banco que nunca fecha a casa. Para brincar com tudo.", {"caixa": 300, "banco": 0, "imprevistos": 50, "prestigio": 20}]}
## chave: [nome, o que muda, valores possíveis, como escrever o valor]
const AJUSTES := {
	"caixa": ["Dinheiro de abertura", "Quanto do capital do contrato entra de fato no caixa.", [50, 75, 100, 125, 150, 200, 300], "%d%%"],
	"prestigio": ["Prestígio de saída", "Pontos a mais de prestígio no primeiro dia. Abre portas de elenco e de festival.", [0, 5, 10, 20, 30], "+%d"],
	"deps": ["Departamentos", "Níveis a mais em todos os setores do estúdio.", [0, 1, 2], "+%d"],
	"banco": ["Paciência do banco", "Semanas seguidas no vermelho até o banco fechar a casa.", [8, 16, 32, 52, 0], "%d sem."],
	"imprevistos": ["Imprevistos no set", "Com que frequência a filmagem e a pós trazem um problema para a sua mesa.", [0, 50, 100, 150, 200], "%d%%"],
	"salas": ["Fatia das salas", "Quanto da bilheteria volta para o caixa do estúdio.", [80, 90, 100, 110, 125], "%d%%"],
	"custos": ["Custo da estrutura", "Aluguel, folha e setores, toda semana.", [50, 80, 100, 115, 130, 150], "%d%%"],
	"critica": ["Humor da crítica", "Pontos a mais ou a menos em toda nota da crítica.", [-8, -4, 0, 3, 6], "%+d"]}
const LIA := {"nada": ["Só quando eu pedir", []], "basico": ["Cuida do básico", ["equipe", "arte", "talentos"]], "tudo": ["Toca a casa", ["historias", "equipe", "sinal", "arte", "estreia", "decisoes", "talentos", "festivais"]]}
## O que a campanha destrava para as carreiras livres. id: [nome, o que faz, lata que entrega]
const HERANCAS := {
	"caderno": ["Caderno da Aurora", "A carreira começa com um bom roteiro já comprado, na gaveta.", 1],
	"seguro": ["Seguro de set", "Todo imprevisto de filmagem custa 30% menos.", 2],
	"cartazista": ["Cartazista da casa", "A capa que o estúdio faz sozinho sai com 8 pontos a mais.", 3],
	"faro": ["Faro de olheiro", "Um olheiro experiente a mais na equipe, sem custo de contratação.", 4],
	"convite": ["Convite permanente", "Oito pontos de prestígio no primeiro dia.", 5],
	"antena": ["Antena ligada", "O caixa abre com 12% a mais, dinheiro da venda de uma série antiga.", 6],
	"aurora": ["Bênção do Aurora", "O banco espera oito semanas a mais antes de fechar a casa.", 7]}


static func de(m: Mundo) -> Dictionary:
	return m.estudio.get("regras", {})


static func v(m: Mundo, k: String) -> Variant:
	return m.estudio.get("regras", {}).get(k, PADRAO[k])


## Fator de multiplicar, a partir de uma regra em porcentagem.
static func f(m: Mundo, k: String) -> float:
	return float(v(m, k)) / 100.0


static func tem(m: Mundo, heranca: String) -> bool:
	return heranca in m.estudio.get("regras", {}).get("herancas", [])


## As regras completas de uma sessão pronta.
static func sessao(id: String) -> Dictionary:
	var r := PADRAO.duplicate(true)
	r.merge(SESSOES.get(id, SESSOES.normal)[2], true)
	r.sessao = id if SESSOES.has(id) else "normal"
	return r


## Completa e limpa o que veio da tela: chave estranha sai, valor fora da lista volta ao padrão.
static func completa(r: Dictionary) -> Dictionary:
	var d := PADRAO.duplicate(true)
	for k in PADRAO:
		if not r.has(k): continue
		if AJUSTES.has(k): d[k] = int(r[k]) if int(r[k]) in AJUSTES[k][2] else PADRAO[k]
		elif k == "lia": d[k] = r[k] if LIA.has(r[k]) else "nada"
		elif k == "herancas": d[k] = (r[k] as Array).filter(func(x): return HERANCAS.has(x))
		elif k == "sessao": d[k] = str(r[k])
		else: d[k] = bool(r[k])
	if d.sessao != "livre" and not SESSOES.has(d.sessao): d.sessao = "normal"
	return d


## A sessão a que estas regras correspondem; "livre" quando a pessoa mexeu à mão.
static func qual(r: Dictionary) -> String:
	for id in SESSOES:
		var s := sessao(id)
		if AJUSTES.keys().all(func(k): return int(r.get(k, PADRAO[k])) == int(s[k])) and r.get("lia", "nada") == s.lia: return id
	return "livre"


static func valor_txt(k: String, x: int) -> String:
	if k == "banco" and x == 0: return "nunca fecha"
	if k == "critica": return {-8: "Feroz", -4: "Azeda", 0: "Justa", 3: "Gentil", 6: "Generosa"}.get(x, "%+d" % x)
	return AJUSTES[k][3] % x


## Uma linha que resume o que foge do padrão, para o jornal da estreia e para a ficha da carreira.
static func resumo(r: Dictionary) -> String:
	var v := []
	for k in AJUSTES:
		var x := int(r.get(k, PADRAO[k]))
		if x != int(PADRAO[k]): v.append("%s: %s" % [Fala.t(String(AJUSTES[k][0])).to_lower(), Fala.t(valor_txt(k, x))])
	if not r.get("rivais", true): v.append(Fala.t("sem casas rivais"))
	if r.get("lia", "nada") != "nada": v.append("Lia: %s" % Fala.t(String(LIA[r.lia][0])).to_lower())
	for h in r.get("herancas", []): v.append(Fala.t(String(HERANCAS[h][0])))
	return ", ".join(v) if v else Fala.t("regras de sempre")


## Grava as regras na partida recém-criada e aplica o que vale só no primeiro dia.
static func aplicar(m: Mundo, r: Dictionary) -> void:
	var d := completa(r)
	m.estudio.regras = d
	var e := m.estudio
	var k := float(d.caixa) / 100.0 * (1.12 if "antena" in d.herancas else 1.0)
	if not is_equal_approx(k, 1.0):
		e.caixa = float(e.caixa) * k
		if m.historico: m.historico[0].caixa = e.caixa
	e.prestigio = minf(100.0, float(e.prestigio) + float(d.prestigio) + (8.0 if "convite" in d.herancas else 0.0))
	if m.historico: m.historico[0].prestigio = e.prestigio
	if int(d.deps) > 0:
		for dep in e.deps: e.deps[dep] = mini(5, int(e.deps[dep]) + int(d.deps))
	if d.lia != "nada":
		var a := Assistente.dados(m)
		for area in LIA[d.lia][1]: if area not in a.areas: a.areas.append(area)
	if "caderno" in d.herancas: _caderno(m)
	if "faro" in d.herancas: _faro(m)


## Quantas semanas no vermelho o banco aguenta; zero quer dizer que ele nunca fecha a casa.
static func banco(m: Mundo) -> int:
	var n := int(v(m, "banco"))
	return n + 8 if n > 0 and tem(m, "aurora") else n


static func banco_txt(m: Mundo) -> String:
	var n := banco(m)
	return "O banco não fecha a casa nesta carreira, mas a dívida cresce." if n == 0 else "Com %d semanas assim, o banco fecha o estúdio." % n


## O melhor roteiro à venda entra de graça na gaveta.
static func _caderno(m: Mundo) -> void:
	if m.roteiros.is_empty(): return
	var melhor: Dictionary = m.roteiros[0]
	for r in m.roteiros: if r.leitura.geral > melhor.leitura.geral: melhor = r
	m.roteiros.erase(melhor)
	var f := Producao.criar(m, melhor)
	m.filmes[f.id] = f
	m.noticia("estudio", "%s abre as portas com \"%s\" na gaveta." % [m.estudio.nome, f.titulo], f.id)


static func _faro(m: Mundo) -> void:
	var livres: Array = m.olheiros.candidatos.duplicate()
	if livres.is_empty(): return
	livres.sort_custom(func(a, b): return float(a.olho) > float(b.olho))
	var s: Dictionary = livres[0]
	m.olheiros.candidatos.erase(s)
	s.desde = m.semana
	m.olheiros.equipe.append(s)
