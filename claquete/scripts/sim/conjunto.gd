class_name Conjunto
extends RefCounted
## O elenco como grupo: que lugar cada personagem ocupa na história, se a família parece família,
## se todos falam a língua do filme e quem completa as cenas (garçom, enfermeira, vizinha do lado).

## [homem, mulher, diferença de idade para o protagonista (mín, máx), parente?]. {p} é o protagonista.
const LACOS := {
	"mae": ["Pai de {p}", "Mãe de {p}", 21, 38, true], "avo": ["Avô de {p}", "Avó de {p}", 44, 62, true], "irmao": ["Irmão de {p}", "Irmã de {p}", -9, 9, true],
	"filho": ["Filho de {p}", "Filha de {p}", -38, -21, true], "tio": ["Tio de {p}", "Tia de {p}", 14, 36, true], "primo": ["Primo de {p}", "Prima de {p}", -8, 8, true],
	"amigo": ["Melhor amigo de {p}", "Melhor amiga de {p}", -8, 8, false], "vizinho": ["Vizinho de {p}", "Vizinha de {p}", -12, 40, false], "ex": ["Ex-marido de {p}", "Ex-mulher de {p}", -8, 10, false],
	"par": ["Par romântico de {p}", "Par romântico de {p}", -9, 9, false], "socio": ["Sócio de {p}", "Sócia de {p}", -12, 16, false], "mentor": ["Mentor de {p}", "Mentora de {p}", 16, 42, false],
	"aprendiz": ["Aprendiz de {p}", "Aprendiz de {p}", -30, -8, false], "chefe": ["Chefe de {p}", "Chefe de {p}", 6, 26, false], "parceiro": ["Parceiro de {p}", "Parceira de {p}", -14, 16, false],
	"delegado": ["Delegado do caso", "Delegada do caso", 4, 28, false], "legista": ["Legista", "Legista", -10, 30, false], "informante": ["Informante", "Informante", -16, 24, false], "promotor": ["Promotor", "Promotora", -4, 24, false],
	"advogado": ["Advogado de defesa", "Advogada de defesa", -8, 24, false], "medico": ["Médico da cidade", "Médica da cidade", -4, 32, false], "padre": ["Padre que duvida", "Freira que duvida", 4, 40, false],
	"caseiro": ["Caseiro que sabe demais", "Caseira que sabe demais", 14, 46, false], "cetico": ["Quem não acredita em {p}", "Quem não acredita em {p}", -8, 14, false], "comandante": ["Comandante da missão", "Comandante da missão", 6, 28, false],
	"piloto": ["Piloto da equipe", "Piloto da equipe", -14, 16, false], "tecnico": ["Gênio dos computadores", "Gênio dos computadores", -20, 8, false], "capanga": ["Braço direito do vilão", "Braço direito da vilã", -12, 18, false],
	"guia": ["Guia da expedição", "Guia da expedição", -12, 30, false], "colecionador": ["Colecionador que paga a viagem", "Colecionadora que paga a viagem", 10, 40, false], "cientista": ["Cientista da base", "Cientista da base", -10, 30, false],
	"maquina": ["Voz da máquina", "Voz da máquina", -20, 20, false], "conselheiro": ["Conselheiro da corte", "Conselheira da corte", 12, 42, false], "general": ["General", "General rebelde", 6, 32, false],
	"curandeiro": ["Curandeiro", "Curandeira", 10, 46, false], "bobo": ["Trovador", "Trovadora", -14, 16, false], "maestro": ["Maestro", "Maestrina", 8, 36, false], "empresario": ["Empresário de {p}", "Empresária de {p}", 2, 28, false],
	"bailarino": ["Primeiro bailarino", "Primeira bailarina", -12, 6, false], "noivo": ["Noivo que ficou para trás", "Noiva que ficou para trás", -10, 10, false], "patrao": ["Dono do lugar", "Dona do lugar", 8, 36, false], "jornalista": ["Jornalista atrás da história", "Jornalista atrás da história", -12, 20, false],
	"colega": ["Colega de trabalho", "Colega de trabalho", -14, 18, false], "professor": ["Professor da escola", "Professora da escola", 12, 36, false], "ladrao": ["Trapaceiro simpático", "Trapaceira simpática", -10, 20, false],
	"cameo": ["Participação de um rosto conhecido", "Participação de um rosto conhecido", -20, 44, false]}
const POR_GENERO := {
	"acao": ["comandante", "piloto", "tecnico", "capanga", "irmao", "informante", "ex", "mentor", "filho"], "aventura": ["guia", "piloto", "colecionador", "mentor", "ladrao", "irmao", "amigo", "capanga", "avo"],
	"comedia": ["amigo", "mae", "vizinho", "patrao", "colega", "primo", "ex", "tio", "ladrao"], "drama": ["mae", "irmao", "medico", "advogado", "vizinho", "filho", "colega", "avo", "ex"],
	"romance": ["amigo", "ex", "mae", "noivo", "irmao", "colega", "avo", "patrao"], "suspense": ["cetico", "vizinho", "delegado", "jornalista", "medico", "colega", "irmao", "chefe"],
	"terror": ["cetico", "padre", "caseiro", "medico", "irmao", "amigo", "vizinho", "mae"], "ficcao": ["cientista", "comandante", "maquina", "tecnico", "piloto", "filho", "cetico", "chefe"],
	"fantasia": ["mentor", "curandeiro", "general", "bobo", "ladrao", "aprendiz", "irmao", "conselheiro"], "musical": ["maestro", "empresario", "bailarino", "amigo", "mae", "professor", "ex"],
	"policial": ["parceiro", "delegado", "legista", "informante", "promotor", "jornalista", "capanga", "ex"], "historico": ["conselheiro", "general", "mae", "medico", "irmao", "aprendiz", "tio", "mentor"]}
## Ofícios que não existiam em histórias antigas.
const MODERNOS := ["piloto", "tecnico", "legista", "jornalista", "delegado", "promotor", "empresario", "maquina", "cientista", "ex"]
const JOVENS := {"heroi": ["Colega de turma", "Colega de turma"], "par": ["Sobrinho de {p}", "Sobrinha de {p}"], "apoio": ["Vizinho mais novo", "Vizinha mais nova"]}
## Em volta de uma criança que protagoniza: família, escola e gente do bairro.
const ADULTOS_DA_CRIANCA := ["mae", "avo", "tio", "professor", "medico", "patrao", "delegado", "padre", "ladrao", "colecionador"]
## Quantos coadjuvantes a história costuma pedir, além dos três principais.
const TAMANHO := {"acao": [3, 5], "aventura": [3, 5], "comedia": [3, 5], "drama": [2, 5], "romance": [2, 4], "suspense": [2, 4], "terror": [2, 5], "ficcao": [3, 5], "fantasia": [3, 6], "musical": [3, 5], "policial": [3, 5], "historico": [3, 6]}
const PESOS := [0.3, 0.2, 0.15, 0.12, 0.1, 0.09]

const NIVEIS := [
	{"nome": "Enxuto", "texto": "Poucos rostos, muitos deles repetidos.", "verba": 0.0, "nota": -1.6, "n": 0.55},
	{"nome": "Completo", "texto": "Cada fala pequena tem um intérprete.", "verba": 0.012, "nota": 0.0, "n": 1.0},
	{"nome": "Caprichado", "texto": "Teste para todas as falas, até a do garçom.", "verba": 0.03, "nota": 1.7, "n": 1.5}]
## Falas pequenas: [homem, mulher, idade mín, idade máx]
const PONTAS := {
	"": [["Garçom", "Garçonete", 20, 55], ["Taxista", "Taxista", 28, 66], ["Porteiro", "Porteira", 30, 70], ["Médico de plantão", "Médica de plantão", 30, 62], ["Enfermeiro", "Enfermeira", 24, 58], ["Balconista", "Balconista", 19, 50], ["Homem no ônibus", "Mulher no ônibus", 25, 75], ["Recepcionista", "Recepcionista", 20, 48], ["Policial de rua", "Policial de rua", 24, 52], ["Vizinho do lado", "Vizinha do lado", 35, 80], ["Vendedor de flores", "Vendedora de flores", 25, 78], ["Repórter de TV", "Repórter de TV", 25, 50], ["Motorista", "Motorista", 28, 64], ["Cozinheiro", "Cozinheira", 26, 66], ["Senhor do banco da praça", "Senhora do banco da praça", 62, 88]],
	"antigo": [["Guarda do portão", "Criada da casa", 20, 55], ["Mensageiro", "Mensageira", 18, 40], ["Taberneiro", "Taberneira", 32, 68], ["Ferreiro", "Tecelã", 26, 62], ["Monge", "Freira", 28, 78], ["Mercador", "Mercadora", 30, 66], ["Soldado ferido", "Viúva", 20, 60], ["Pescador", "Lavadeira", 22, 70], ["Escrivão", "Parteira", 30, 72], ["Velho da aldeia", "Velha da aldeia", 62, 88]],
	"espaco": [["Operador da ponte", "Operadora da ponte", 22, 50], ["Mecânico da doca", "Mecânica da doca", 25, 60], ["Guarda da comporta", "Guarda da comporta", 22, 48], ["Médico de bordo", "Médica de bordo", 30, 62], ["Colono", "Colona", 24, 70], ["Voz do comunicador", "Voz do comunicador", 25, 65], ["Cozinheiro da nave", "Cozinheira da nave", 28, 66], ["Recruta", "Recruta", 19, 26]]}


# ---------------------------------------------------------------- roteiro

## Escolhe o lugar de cada coadjuvante na história. idade: a do protagonista.
static func lacos(m: Mundo, r: Dictionary, idade: int, quantos: int) -> Array:
	var v: Array = POR_GENERO[r.genero].duplicate() if r.mirim != "heroi" else ADULTOS_DA_CRIANCA.duplicate()
	if r.mirim != "heroi" and r.get("genero2", "") != "": for x in POR_GENERO[r.genero2].slice(0, 4): if x not in v: v.append(x)
	var antigo: bool = r.epoca in ["antiguidade", "medieval", "colonial", "fabula"]
	v = v.filter(func(x): return not (antigo and x in MODERNOS) and not (x == "filho" and idade < 41) and not (x == "avo" and idade > 40) and not (x == "mae" and idade > 56) and not (x in ["tio", "mentor"] and idade > 56) and not (x == "ex" and idade < 25) and not (x == "aprendiz" and idade < 32))
	var fora := []
	while fora.size() < quantos and v:   # os primeiros da lista são os mais típicos do gênero
		var k := int(pow(m.rng.randf(), 1.35) * v.size())
		fora.append(v.pop_at(k))
	while fora.size() < quantos: fora.append("patrao" if not antigo else "conselheiro")
	return fora


static func centro(m: Mundo, laco: String, idade: int) -> int:
	var L: Array = LACOS[laco]
	return clampi(idade + m.rng.randi_range(int(L[2]), int(L[3])), 20, 82)


## "Mãe de Clara", "Delegada do caso". Vazio para os papéis sem lugar definido.
static func lugar(f: Dictionary, i: int) -> String:
	var p: Dictionary = f.papeis[i]
	var l: String = p.get("laco", "")
	var s := 1 if p.sexo == "F" else 0
	if l.begins_with("j:"): return JOVENS[l.substr(2)][s].replace("{p}", Nomes.chama(f.papeis[0]))
	if not LACOS.has(l): return ""
	return LACOS[l][s].replace("{p}", Nomes.chama(f.papeis[0]))


## O mesmo, com a importância do papel quando não há lugar definido.
static func funcao(f: Dictionary, i: int) -> String:
	var t := lugar(f, i)
	return t if t != "" else String(Roteiro.TIPOS_PAPEL.get(f.papeis[i].tipo, ""))


## Franquias trocam personagens de lugar: laço com quem não é mais o protagonista deixa de valer.
static func solta(r: Dictionary) -> void:
	for p in r.papeis:
		if LACOS.has(p.get("laco", "")) and String(LACOS[p.laco][0]).contains("{p}"): p.erase("laco")


# ---------------------------------------------------------------- leitura do grupo

## Quanto esta pessoa combina com quem já está no elenco (usado nas sugestões do departamento).
static func combina(m: Mundo, f: Dictionary, papel: Dictionary, id: String) -> float:
	var h: String = f.papeis[0].ator
	if h == "" or h == id or papel == f.papeis[0]: return 0.0
	var l: String = papel.get("laco", "")
	var n := 0.0
	if LACOS.has(l) and not Mirins.papel(papel) and not Mirins.papel(f.papeis[0]):
		n -= minf(16.0, _fora(l, Elenco.idade(m, id) - Elenco.idade(m, h)) * 1.4)
		if LACOS[l][4] and m.pessoa(id).pais == m.pessoa(h).pais: n += 5.0
	return n


## Anos fora da diferença de idade que o laço pede.
static func _fora(l: String, dif: int) -> float:
	var L: Array = LACOS[l]
	return float(maxi(0, maxi(int(L[2]) - 4 - dif, dif - int(L[3]) - 4)))


## O que o grupo tem de bom e de estranho: [{texto, v}]. v entra na nota de elenco.
static func leitura(m: Mundo, f: Dictionary) -> Array:
	var v := []
	var ids: Array = f.papeis.map(func(p): return p.ator)
	var quem := ids.filter(func(x): return x != "")
	if quem.size() < 2: return v
	var h: String = ids[0]
	if h != "" and not Mirins.papel(f.papeis[0]):
		var certos := 0
		for i in range(1, ids.size()):
			var l: String = f.papeis[i].get("laco", "")
			if ids[i] == "" or not LACOS.has(l) or not LACOS[l][4] or Mirins.papel(f.papeis[i]): continue
			var dif := Elenco.idade(m, ids[i]) - Elenco.idade(m, h)
			var e := _fora(l, dif)
			if e > 0.0:
				var a := m.pessoa(ids[i])
				var como := "%d anos mais velh%s" % [dif, "a" if a.sexo == "F" else "o"] if dif > 0 else ("%d anos mais nov%s" % [-dif, "a" if a.sexo == "F" else "o"] if dif < 0 else "da mesma idade")
				v.append({"texto": "%s faz %s e é %s. O público estranha." % [a.nome, _artigo(lugar(f, i), a.sexo), como], "v": -minf(3.0, 0.8 + e * 0.12)})
			else: certos += 1
		if certos: v.append({"texto": "A família convence como família.", "v": minf(1.6, certos * 0.8)})
	var fala := quem.filter(func(x): return Elenco.fala(m, x, f)).size()
	if fala == quem.size(): v.append({"texto": "Todos falam %s sem precisar de treino." % Banco.lingua(f.lingua), "v": 0.6})
	elif fala < quem.size() * 0.7: v.append({"texto": "%d de %d vão atuar numa língua que não dominam." % [quem.size() - fala, quem.size()], "v": -1.8})
	var par := []
	for i in mini(5, quem.size()):
		for j in range(i + 1, mini(5, quem.size())):
			var js := Elenco.juntos(m, quem[i], quem[j]).filter(func(x): return x != f.titulo)
			if js: par.append([js.size(), quem[i], quem[j], js[-1]])
	if par:
		par.sort_custom(func(a, b): return a[0] > b[0])
		v.append({"texto": "%s e %s já trabalharam juntos em %s." % [m.pessoa(par[0][1]).nome, m.pessoa(par[0][2]).nome, par[0][3]], "v": minf(1.8, 0.6 + par.size() * 0.4)})
	var famas := quem.map(func(x): return m.fama(x))
	var astros: int = famas.filter(func(x): return x >= 72.0).size()
	if astros >= 3: v.append({"texto": "%d nomes de cartaz no mesmo filme: a estreia vira assunto e cada um quer a melhor fala." % astros, "v": -0.7 if astros < 5 else -1.6})
	elif astros == 0 and famas.size() >= 4: v.append({"texto": "Nenhum nome puxa o público sozinho. O grupo inteiro vai ter de brilhar.", "v": 0.4})
	var premiados: int = quem.filter(func(x): return float(m.pessoa(x).talento) >= 84.0).size()
	if premiados >= 2: v.append({"texto": "%d intérpretes de primeira linha levantam as cenas dos outros." % premiados, "v": minf(2.2, premiados * 0.6)})
	var niv: Dictionary = NIVEIS[nivel(f)]
	if niv.nota != 0.0: v.append({"texto": "Elenco de apoio %s: %s" % [niv.nome.to_lower(), niv.texto.to_lower()], "v": niv.nota})
	return v


static func baixo(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


static func _artigo(t: String, sexo: String) -> String:
	return ("a " if sexo == "F" else "o ") + baixo(t) if t else "o papel"


static func ajuste(m: Mundo, f: Dictionary) -> float:
	var s := 0.0
	for x in leitura(m, f): s += float(x.v)
	return clampf(s, -6.0, 6.0)


# ---------------------------------------------------------------- elenco de apoio

static func nivel(f: Dictionary) -> int:
	return clampi(int(f.get("apoio_nivel", 1)), 0, NIVEIS.size() - 1)


static func custo(f: Dictionary, n := -1) -> float:
	return float(f.orcamento) * float(NIVEIS[nivel(f) if n < 0 else n].verba)


static func quantas_pontas(f: Dictionary) -> int:
	return int((8 + int(TAMANHO[f.genero][1]) * 1.6) * float(NIVEIS[nivel(f)].n))


## Gente parada, andando, comendo e fugindo ao fundo.
static func figurantes(m: Mundo, f: Dictionary) -> int:
	var k := float(f.orcamento) / maxf(0.001, m.indice())
	return int({"historico": 34.0, "fantasia": 26.0, "acao": 18.0, "aventura": 20.0, "musical": 24.0, "ficcao": 16.0}.get(f.genero, 10.0) * sqrt(maxf(0.05, k)) * float(NIVEIS[nivel(f)].n)) + 12


## Escala as falas pequenas quando a pré-produção começa. O sorteio é próprio e não muda a sorte da partida.
static func escalar(m: Mundo, f: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.id, "apoio", m.ano0])
	var pontas: Array = PONTAS[{"antiguidade": "antigo", "medieval": "antigo", "colonial": "antigo", "fabula": "antigo", "espaco": "espaco", "futuro": "espaco"}.get(f.epoca, "")].duplicate()
	var lista := Elenco.procurar(m, {"cargo": "ator", "filme": f, "lingua": f.lingua, "ordem": "fama", "fama_max": 38.0, "idade_min": 19, "idade_max": 86, "quantos": 420})
	if lista.size() < 40: lista += Elenco.procurar(m, {"cargo": "ator", "filme": f, "ordem": "fama", "fama_max": 34.0, "idade_min": 19, "idade_max": 86, "quantos": 260})
	var usados := {}
	var fora := []
	var volta := 1
	var n := quantas_pontas(f)
	while fora.size() < n and lista:
		if pontas.is_empty():
			volta += 1
			pontas = PONTAS[""].duplicate() if f.epoca not in ["antiguidade", "medieval", "colonial", "fabula"] else PONTAS.antigo.duplicate()
		var p: Array = pontas.pop_at(rng.randi() % pontas.size())
		var achou := ""
		for k in 24:
			var id: String = lista[rng.randi() % lista.size()]
			var a := Elenco.idade(m, id)
			if usados.has(id) or a < int(p[2]) or a > int(p[3]) or Mirins.menor(m, id): continue
			achou = id
			break
		if achou == "":
			if volta > 4: break
			continue
		usados[achou] = true
		var nome: String = p[1] if m.pessoa(achou).sexo == "F" else p[0]
		fora.append({"nome": nome if volta == 1 else "%s %d" % [nome, volta], "id": achou})
	f.apoio = fora
	f.figurantes = figurantes(m, f)
	m.pagar(custo(f))
	f.gasto += custo(f)
