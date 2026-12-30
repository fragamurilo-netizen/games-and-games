class_name Marca
extends RefCounted
## O logotipo do estúdio, inteiro em vetor: símbolo, moldura, letra, arranjo e lema. Cada parte sai numa folha de tinta em que
## o vermelho é a cor principal, o verde é a cor de apoio e o azul é recorte. Quem pinta é o material (Lustro), na hora de mostrar.
## As marcas antigas, com símbolo e vinheta em número, continuam valendo: completa() preenche o que faltar.

const ANTIGOS := ["sol", "rolo", "estrela", "montanhas"]
const VINHETAS := ["nascer", "projecao", "bobina"]
const SIMBOLOS := {   # id: [nome, família]
	"rolo": ["Rolo de filme", "Cinema"], "claquete": ["Claquete", "Cinema"], "camera": ["Câmera de bobina", "Cinema"], "projetor": ["Projetor", "Cinema"], "fotograma": ["Fotograma", "Cinema"], "lente": ["Diafragma", "Cinema"],
	"megafone": ["Megafone", "Cinema"], "ingresso": ["Ingresso", "Cinema"], "mascara": ["Máscara", "Cinema"], "cadeira": ["Cadeira da direção", "Cinema"],
	"sol": ["Sol nascente", "Céu"], "lua": ["Lua crescente", "Céu"], "estrela": ["Estrela do norte", "Céu"], "cadente": ["Estrela cadente", "Céu"], "planeta": ["Planeta", "Céu"], "orbita": ["Órbita", "Céu"], "raio": ["Raio", "Céu"], "foguete": ["Foguete", "Céu"], "balao": ["Balão", "Céu"],
	"montanhas": ["Montanhas", "Terra"], "onda": ["Onda", "Terra"], "arvore": ["Árvore", "Terra"], "rosa": ["Rosa", "Terra"], "chama": ["Chama", "Terra"], "farol": ["Farol", "Terra"], "ilha": ["Ilha", "Terra"], "cacto": ["Deserto", "Terra"],
	"coruja": ["Coruja", "Bichos"], "raposa": ["Raposa", "Bichos"], "gato": ["Gato", "Bichos"], "baleia": ["Baleia", "Bichos"], "andorinha": ["Andorinha", "Bichos"], "cavalo": ["Cavalo", "Bichos"], "peixe": ["Peixe", "Bichos"],
	"coroa": ["Coroa", "Objetos"], "ancora": ["Âncora", "Objetos"], "chave": ["Chave", "Objetos"], "lampada": ["Lâmpada", "Objetos"], "ampulheta": ["Ampulheta", "Objetos"], "bussola": ["Bússola", "Objetos"], "diamante": ["Diamante", "Objetos"], "livro": ["Livro", "Objetos"], "pena": ["Pena", "Objetos"], "arco": ["Portal", "Objetos"],
	# daqui para baixo quem desenha é Motivos, a mesma coleção dos cartazes
	"pipoca": ["Pipoca", "Cinema"], "trofeu": ["Troféu", "Cinema"], "cartola": ["Cartola", "Cinema"], "oculos": ["Óculos escuros", "Cinema"], "televisor": ["Televisor", "Cinema"],
	"satelite": ["Satélite", "Céu"], "disco": ["Disco voador", "Céu"], "capacete": ["Astronauta", "Céu"], "nuvem": ["Nuvem de chuva", "Céu"], "floco": ["Floco de neve", "Céu"], "asas": ["Asas", "Céu"],
	"palmeira": ["Palmeira", "Terra"], "girassol": ["Girassol", "Terra"], "folha": ["Folha", "Terra"], "cogumelo": ["Cogumelo", "Terra"], "abacaxi": ["Abacaxi", "Terra"], "gota": ["Gota", "Terra"], "pegada": ["Pegadas", "Terra"],
	"corvo": ["Corvo", "Bichos"], "borboleta": ["Borboleta", "Bichos"], "polvo": ["Polvo", "Bichos"], "cobra": ["Cobra", "Bichos"], "aranha": ["Aranha", "Bichos"], "morcego": ["Morcego", "Bichos"], "elefante": ["Elefante", "Bichos"], "tigre": ["Tigre", "Bichos"],
	"violao": ["Violão", "Música"], "microfone": ["Microfone", "Música"], "piano": ["Teclas de piano", "Música"], "vinil": ["Disco de vinil", "Música"], "radio": ["Rádio", "Música"], "cassete": ["Fita cassete", "Música"], "pandeiro": ["Pandeiro", "Música"], "berimbau": ["Berimbau", "Música"], "sino": ["Sino", "Música"],
	"trem": ["Trem", "Viagem"], "carro": ["Carro", "Viagem"], "aviao": ["Avião", "Viagem"], "barco": ["Barco", "Viagem"], "bicicleta": ["Bicicleta", "Viagem"], "moto": ["Motocicleta", "Viagem"], "onibus": ["Ônibus", "Viagem"], "submarino": ["Submarino", "Viagem"], "paraquedas": ["Paraquedas", "Viagem"], "timao": ["Timão", "Viagem"], "maleta": ["Maleta", "Viagem"],
	"casa": ["Casa", "Lugares"], "predio": ["Arranha-céu", "Lugares"], "ponte": ["Ponte", "Lugares"], "moinho": ["Moinho", "Lugares"], "piramide": ["Pirâmide", "Lugares"], "torii": ["Portal japonês", "Lugares"], "porta": ["Porta entreaberta", "Lugares"], "escada": ["Escada", "Lugares"], "semaforo": ["Semáforo", "Lugares"], "labirinto": ["Labirinto", "Lugares"],
	"coracao": ["Coração", "Objetos"], "coracao_partido": ["Coração partido", "Objetos"], "olho": ["Olho", "Objetos"], "mao": ["Mão", "Objetos"], "digital": ["Impressão digital", "Objetos"], "relogio": ["Relógio", "Objetos"], "vela": ["Vela", "Objetos"], "lanterna": ["Lanterna de papel", "Objetos"], "guarda_chuva": ["Guarda-chuva", "Objetos"], "xicara": ["Xícara", "Objetos"],
	"taca": ["Taça", "Objetos"], "garrafa": ["Garrafa", "Objetos"], "anel": ["Anel", "Objetos"], "carta": ["Carta", "Objetos"], "telefone": ["Telefone", "Objetos"], "maquina": ["Máquina de escrever", "Objetos"], "lupa": ["Lupa", "Objetos"], "fechadura": ["Fechadura", "Objetos"], "espelho": ["Espelho", "Objetos"], "leque": ["Leque", "Objetos"],
	"chapeu": ["Chapéu", "Objetos"], "salto": ["Sapato de salto", "Objetos"], "batom": ["Batom", "Objetos"], "laco": ["Laço de fita", "Objetos"], "tesoura": ["Tesoura", "Objetos"], "martelo": ["Martelo", "Objetos"], "balanca": ["Balança", "Objetos"], "algema": ["Algemas", "Objetos"], "moeda": ["Moeda", "Objetos"], "bau": ["Baú", "Objetos"], "engrenagem": ["Engrenagem", "Objetos"],
	"espada": ["Espada", "Aventura"], "escudo": ["Escudo", "Aventura"], "elmo": ["Elmo", "Aventura"], "cinto": ["Capa de herói", "Aventura"], "luchador": ["Luta livre", "Aventura"], "luva": ["Luva de boxe", "Aventura"], "bola": ["Bola", "Aventura"], "chuteira": ["Chuteira", "Aventura"], "dado": ["Dados", "Aventura"], "as": ["Ás de copas", "Aventura"], "xadrez": ["Cavalo de xadrez", "Aventura"],
	"caveira": ["Caveira", "Fantasia"], "fantasma": ["Fantasma", "Fantasia"], "abobora": ["Abóbora", "Fantasia"], "marionete": ["Marionete", "Fantasia"], "robo": ["Robô", "Fantasia"], "atomo": ["Átomo", "Fantasia"], "dna": ["DNA", "Fantasia"], "bolo": ["Bolo", "Fantasia"], "sorvete": ["Sorvete", "Fantasia"], "talheres": ["Garfo e faca", "Fantasia"],
	"monograma": ["Iniciais", "Letras"], "": ["Sem símbolo", "Letras"]}
const FAMILIAS := ["Cinema", "Céu", "Terra", "Bichos", "Objetos", "Música", "Viagem", "Lugares", "Aventura", "Fantasia", "Letras"]
const MOLDURAS := {"": "Sem moldura", "anel": "Anel", "duplo": "Anel duplo", "disco": "Disco cheio", "escudo": "Escudo", "losango": "Losango", "hexagono": "Hexágono", "selo": "Selo recortado", "pelicula": "Película", "louros": "Louros", "raios": "Raios", "deco": "Leque déco", "engrenagem": "Engrenagem", "quadro": "Quadro", "ingresso": "Ingresso", "portal": "Portal", "lente": "Anel de lente", "claquete": "Claquete"}
const ARRANJOS := {"emblema": "Símbolo em cima", "lado": "Símbolo ao lado", "placa": "Tudo em uma linha", "selo": "Carimbo redondo", "letreiro": "Letreiro largo", "faixa": "Faixa", "curva": "Nome em arco", "abaixo": "Símbolo embaixo", "linhas": "Nome entre linhas", "so_letras": "Só o nome", "so_simbolo": "Só o símbolo"}
const LETRAS := {   # id: [nome, fonte, caixa alta, espaço entre letras]
	"gotica": ["Cartaz", "LeagueGothic", true, 0.03], "bebas": ["Bloco", "BebasNeue", true, 0.05], "anton": ["Peso", "Anton", true, 0.02], "slab": ["Tijolo", "AlfaSlabOne", true, 0.02], "limelight": ["Ribalta", "Limelight", false, 0.02], "poiret": ["Déco fina", "PoiretOne", true, 0.10],
	"monoton": ["Neon", "Monoton", true, 0.03], "fascinate": ["Marquise", "FascinateInline", false, 0.02], "federant": ["Belle Époque", "Federant", false, 0.03], "cinzel": ["Romana", "Cinzel:wght=700", true, 0.08], "decorativa": ["Coroada", "CinzelDecorative", false, 0.03], "abril": ["Manchete", "AbrilFatface", false, 0.01],
	"playfair": ["Editorial", "PlayfairDisplay:wght=700", false, 0.01], "yeseva": ["Folhetim", "YesevaOne", false, 0.02], "righteous": ["Redonda", "Righteous", false, 0.02], "bungee": ["Fachada", "Bungee", true, 0.0], "vast": ["Oeste em relevo", "VastShadow", false, 0.02], "rye": ["Faroeste", "Rye", true, 0.03],
	"lobster": ["Lanchonete", "Lobster", false, 0.0], "pacifico": ["Praia", "Pacifico", false, 0.0], "vibes": ["Assinatura", "GreatVibes", false, 0.0], "shrikhand": ["Anos 70", "Shrikhand", false, 0.01], "audiowide": ["Pista", "Audiowide", true, 0.04], "orbitron": ["Futuro", "Orbitron:wght=800", true, 0.06],
	"michroma": ["Painel", "Michroma", true, 0.08], "gruppo": ["Leve", "Gruppo", true, 0.14], "megrim": ["Arame", "Megrim", true, 0.08], "pixel": ["Fliperama", "PressStart2P", true, 0.0], "maquina": ["Máquina de escrever", "SpecialElite", false, 0.02], "marcador": ["Marcador", "PermanentMarker", false, 0.01], "fraktur": ["Gótica", "UnifrakturCookBold", false, 0.02], "franklin": ["Sem serifa", "LibreFranklin:wght=800", true, 0.05],
	"alta": ["Bem alta", "SixCaps", true, 0.05], "autoral": ["Autoral", "DMSerifDisplay", false, 0.0], "parisiense": ["Parisiense", "Parisienne", false, 0.0], "pincel": ["Pincel rápido", "KaushanScript", false, 0.0], "mao": ["Letra de mão", "Caveat:wght=700", false, 0.0], "roteiro": ["Roteiro", "CourierPrimeBold", true, 0.06],
	"militar": ["Militar", "BlackOpsOne", true, 0.02], "estencil": ["Estêncil", "SairaStencil", true, 0.03], "metal": ["Metal", "MetalMania", false, 0.01], "terror": ["Terror", "Creepster", false, 0.02], "quadrinhos": ["Quadrinhos", "Bangers", true, 0.04], "terminal": ["Terminal", "VT323", true, 0.04]}
## Fundo, cor principal, cor de apoio.
const PALETAS := [["142736", "f1ddbf", "e0a13c", "Noite e marfim"], ["542339", "f9d9a8", "e8745c", "Vinho e mel"], ["214e42", "d8f0b5", "f2c14e", "Mata"], ["e4cfb5", "242338", "b4423a", "Papel e tinta"], ["192536", "81dfdf", "f6f3ea", "Aurora"], ["371f43", "fac7db", "ffb45e", "Ameixa"], ["171717", "f2efe8", "b9b2a6", "Prata"], ["171e38", "ff967e", "ffd98a", "Entardecer"],
	["1a0a10", "ffd15c", "c2283f", "Gala"], ["0d1b2a", "f7b93a", "e4572e", "Farol"], ["f3e9d6", "7a1b2c", "d79a2b", "Bilhete"], ["101418", "ff4d6d", "4de1ff", "Neon"], ["23110b", "f0a868", "fff0d8", "Cobre"], ["0b2b2e", "ffe9c9", "ff7a59", "Lagoa"], ["fff6e6", "1f4f8b", "e5483c", "Marinheiro"], ["2b2140", "d9c8ff", "8ef0c8", "Lunar"], ["33291b", "f5e6bd", "9db36a", "Safári"], ["0a0a0f", "e9f1ff", "7f8cff", "Aço"], ["501014", "fff3e0", "ffb81c", "Cortina"], ["173a2b", "ffe7b0", "e86a92", "Jardim"]]
const M := "#ff0000"     ## principal
const A := "#00ff00"     ## apoio
const X := "#0000ff"     ## recorte


## Preenche a marca com o que o ateliê novo pede, sem mudar o que já foi escolhido.
## O que define um logotipo. Nome e país vêm do estúdio.
const CHAVES := ["lema", "simbolo", "moldura", "letra", "arranjo", "material", "efeito", "abertura", "som", "cores", "fundo", "entrada", "enfeites"]


## Passa um logotipo para a ficha de quem está criando o estúdio. Sem modelo, só completa o que falta.
static func vestir(op: Dictionary, de := {}) -> Dictionary:
	var c := completa(op)
	c.merge(de, true)
	c = completa(c)
	for k in CHAVES: op[k] = c[k].duplicate() if c[k] is Array else c[k]
	return op


static func completa(d: Dictionary) -> Dictionary:
	var r := d.duplicate(true)
	if r.get("logo", {}) is Dictionary and r.get("logo", {}): r = do_logo(r)
	r.erase("logo")
	if r.get("simbolo") is int or r.get("simbolo") is float: r.simbolo = ANTIGOS[clampi(int(r.simbolo), 0, 3)]
	if not SIMBOLOS.has(r.get("simbolo", "rolo")): r.simbolo = "rolo"
	r.simbolo = r.get("simbolo", "rolo")
	if not r.has("abertura"): r.abertura = VINHETAS[clampi(int(r.get("vinheta", 0)), 0, 2)]
	var cores: Array = r.get("cores", PALETAS[0]).slice(0, 3)
	if cores.size() < 3:
		var achou := PALETAS.filter(func(p): return p[0] == cores[0] and p[1] == cores[1])
		cores.append(achou[0][2] if achou else Color(cores[1]).lerp(Color(cores[0]), 0.35).to_html(false))
	r.cores = cores
	for x in [["letra", "gotica", LETRAS], ["moldura", "anel", MOLDURAS], ["arranjo", "emblema", ARRANJOS]]:
		if not x[2].has(r.get(x[0], "?")): r[x[0]] = x[1]
	for x in [["material", "chapado"], ["efeito", ""], ["som", "fanfarra"], ["nome", ""], ["lema", ""], ["desde", 0], ["cena", ""], ["fundo", "holofote"], ["entrada", "surge"], ["enfeites", ["brilho", "poeira"]]]:
		if not r.has(x[0]) or typeof(r[x[0]]) != typeof(x[1]) and x[0] != "desde": r[x[0]] = x[1].duplicate() if x[1] is Array else x[1]
	return r


const DO_LOGO := {   ## nomes do ateliê de camadas -> nomes daqui
	"simbolo": {"iniciais": "monograma", "nenhum": "", "sol_nascente": "sol", "bobina": "rolo", "norte": "estrela", "serra": "montanhas", "lobo": "raposa"},
	"moldura": {"circulo": "anel", "anel": "duplo", "cheio": "disco", "engrenagem": "selo", "arco": "portal"},
	"arranjo": {"acima": "emblema", "nome": "so_letras", "simbolo": "so_simbolo", "gigante": "emblema", "canto": "lado"},
	"material": {"liso": "chapado", "contorno": "chapado", "bloco": "chapado", "sombra": "chapado", "holograma": "holo"},
	"som": {"": "silencio", "grave": "impacto", "sinos": "sino", "cordas": "suspense", "pizzicato": "caixinha"}}


## Marca feita no ateliê de camadas (chave "logo"), traduzida sem perder símbolo, letra, cores, fundo, entrada nem efeitos.
static func do_logo(d: Dictionary) -> Dictionary:
	var l: Dictionary = d.logo
	var r := d.duplicate(true)
	r.erase("logo")
	var de := func(k: String, v: String) -> String: return DO_LOGO[k].get(v, v)
	r.simbolo = de.call("simbolo", str(l.get("simbolo", "bobina")))
	r.moldura = de.call("moldura", str(l.get("moldura", "")))
	r.arranjo = de.call("arranjo", str(l.get("arranjo", "acima")))
	r.material = de.call("material", str(l.get("material", "liso")))
	r.efeito = {"contorno": "contorno", "bloco": "bloco", "sombra": "longa"}.get(l.get("material", ""), "")
	r.som = de.call("som", str(l.get("toque", "")))
	r.letra = "gotica"
	for k in LETRAS: if String(LETRAS[k][1]).get_slice(":", 0) == str(l.get("fonte", "")): r.letra = k
	r.cores = [str(d.get("cores", PALETAS[0])[0]), str(d.get("cores", PALETAS[0])[1]), str(l.get("destaque", d.get("cores", PALETAS[0])[1]))]
	r.abertura = "livre"
	r.fundo = str(l.get("fundo", "degrade"))
	r.entrada = str(l.get("entrada", "surge"))
	r.enfeites = l.get("efeitos", []).duplicate()
	return r


## Marca inteira a partir do nome, sempre a mesma para o mesmo nome. É assim que nascem as casas rivais e o sorteio do ateliê.
static func sortear(rng: RandomNumberGenerator, nome := "", lema := "") -> Dictionary:
	var ids := SIMBOLOS.keys().filter(func(k): return k != "")
	var d := {"nome": nome, "lema": lema, "simbolo": ids[rng.randi() % ids.size()], "letra": LETRAS.keys()[rng.randi() % LETRAS.size()], "cores": PALETAS[rng.randi() % PALETAS.size()].slice(0, 3)}
	d.moldura = MOLDURAS.keys()[rng.randi() % MOLDURAS.size()]
	d.arranjo = ["emblema", "emblema", "emblema", "lado", "lado", "selo", "letreiro", "faixa", "curva"][rng.randi() % 9]
	d.material = Lustro.MATERIAIS.keys()[rng.randi() % Lustro.MATERIAIS.size()]
	d.abertura = Abertura.LISTA.keys()[rng.randi() % Abertura.LISTA.size()]
	d.som = Abertura.SONS.keys()[rng.randi() % Abertura.SONS.size()]
	d.fundo = Logotipo.FUNDOS.keys()[rng.randi() % Logotipo.FUNDOS.size()]
	d.entrada = Logotipo.ENTRADAS.keys()[rng.randi() % Logotipo.ENTRADAS.size()]
	d.enfeites = []
	for i in rng.randi_range(0, 2):
		var e: String = Logotipo.EFEITOS.keys()[rng.randi() % Logotipo.EFEITOS.size()]
		if e not in d.enfeites: d.enfeites.append(e)
	return completa(d)


static func de_nome(nome: String, antiga := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(nome)
	var d := sortear(r, nome)
	if antiga.has("cores"): d.cores = completa(antiga).cores
	return d


static func iniciais(nome: String) -> String:
	var v := ""
	for p in nome.split(" ", false):
		if p.to_lower() in ["de", "da", "do", "dos", "das", "e", "the", "of", "and", "filmes", "films", "pictures", "studios", "estúdio", "estudio", "estúdios", "cinema", "produções", "entertainment"] and nome.split(" ", false).size() > 1: continue
		v += p.left(1).to_upper()
	return v.left(3) if v else nome.left(1).to_upper()


# ---------------------------------------------------------------- composição

## Mede cada parte numa folha comum. Devolve {w, h, simbolo: Rect2, nome: Rect2, lema: Rect2}; o que não existe fica sem área.
static func medidas(d_: Dictionary) -> Dictionary:
	var d := completa(d_)
	var l: Array = LETRAS[d.letra]
	var nome: String = String(d.nome).strip_edges()
	if l[2]: nome = nome.to_upper()
	var tem: bool = d.simbolo != "" or d.moldura != ""
	var arr: String = d.arranjo
	if not tem and arr in ["emblema", "lado", "placa", "curva", "abaixo", "so_simbolo"]: arr = "so_letras"
	var r := {"arranjo": arr, "simbolo": Rect2(), "nome": Rect2(), "lema": Rect2()}
	var tem_lema: bool = String(d.lema).strip_edges() != ""
	if arr == "selo":
		r.simbolo = Rect2(0, 0, 2.6, 2.6)
		r.w = 2.6; r.h = 2.6
		return r
	if arr == "so_simbolo":
		r.simbolo = Rect2(0, 0, 1.6, 1.6)
		r.w = 1.6; r.h = 1.6
		if tem_lema:
			r.lema = Rect2(-0.3, 1.72, 2.2, 0.13)
			r.w = 2.2; r.h = 1.85
			r.simbolo.position.x = 0.3
			r.lema.position.x = 0.0
		return r
	var linhas := _linhas(nome, arr)
	var forma := _forma(linhas, l)
	var w: float = forma.x
	var h: float = forma.y
	match arr:
		"placa":   # símbolo e nome numa linha só, para letreiro comprido
			var k: float = minf(0.62 / h, 4.9 / maxf(w, 0.01))
			var dy: float = 0.10 if tem_lema else 0.0
			r.w = 1.14 + w * k; r.h = 1.0
			r.simbolo = Rect2(0, 0, 1.0, 1.0)
			r.nome = Rect2(1.14, (1.0 - h * k) * 0.5 - dy, w * k, h * k)
			if tem_lema: r.lema = Rect2(1.14, r.nome.end.y + 0.07, w * k, 0.13)
		"lado":
			var alto := 0.62 if linhas.size() < 2 else 0.86
			var k: float = minf(alto / h, 2.7 / maxf(w, 0.01))
			var s := 1.08
			var total: float = s + 0.12 + w * k
			r.w = total; r.h = 1.12
			r.simbolo = Rect2(0, (r.h - s) * 0.5, s, s)
			var dy: float = 0.10 if tem_lema else 0.0
			r.nome = Rect2(s + 0.12, (r.h - h * k) * 0.5 - dy, w * k, h * k)
			if tem_lema: r.lema = Rect2(s + 0.12, r.nome.end.y + 0.07, minf(w * k, 2.7), 0.13)
		"letreiro", "so_letras", "faixa", "curva", "emblema", "abaixo", "linhas":
			var larg: float = {"letreiro": 2.9, "so_letras": 2.7, "faixa": 1.95, "curva": 2.0, "emblema": 2.1, "abaixo": 2.1, "linhas": 2.5}[arr]
			var alto_max: float = {"letreiro": 0.80, "so_letras": 0.95, "faixa": 0.34, "curva": 0.52, "emblema": 0.46, "abaixo": 0.46, "linhas": 0.62}[arr] * (1.0 if linhas.size() < 2 else 1.55)
			var k: float = minf(larg / maxf(w, 0.01), alto_max / h)
			var s: float = {"letreiro": 0.62, "so_letras": 0.0, "faixa": 1.45, "curva": 1.25, "emblema": 1.25, "abaixo": 1.15, "linhas": 0.66}[arr]
			r.w = maxf(maxf(w * k, s), 1.4 if tem_lema else 0.6)
			var y := 0.0
			if s > 0.0 and tem:
				r.simbolo = Rect2((r.w - s) * 0.5, 0, s, s)
				y = s + ({"letreiro": 0.07, "faixa": -0.42, "curva": -0.02, "emblema": 0.12, "linhas": 0.10}.get(arr, 0.0) as float)
			if arr == "faixa": r.w = maxf(r.w, w * k + 0.64)
			if arr == "faixa": r.simbolo.position.x = (r.w - s) * 0.5
			var alto: float = h * k + (ARCO if arr == "curva" else 0.0)
			if arr == "abaixo": y = 0.0
			r.nome = Rect2((r.w - w * k) * 0.5, y, w * k, alto)
			if arr == "linhas":   # os dois filetes fazem parte da folha do nome
				alto += FILETE * 2.0
				r.nome = Rect2((r.w - w * k) * 0.5, y, w * k, alto)
			if arr == "faixa":   # a fita é maior que as letras e tem as pontas dobradas
				r.nome = Rect2((r.w - w * k) * 0.5 - 0.31, y - 0.11, w * k + 0.62, alto + 0.32)
				alto += 0.21
			y += alto
			if arr == "faixa": y = maxf(y, s)
			if tem_lema:
				r.lema = Rect2(0, y + 0.10, r.w, 0.13)
				y += 0.23
			if arr == "abaixo" and s > 0.0 and tem:
				r.simbolo.position.y = y + 0.13
				y += 0.13 + s
			r.h = y
	return r


static func _linhas(nome: String, arr: String) -> PackedStringArray:
	if nome == "": return PackedStringArray([" "])
	var n := 1
	if arr in ["lado", "so_letras"] and nome.length() > 11: n = 2
	if arr in ["emblema", "abaixo", "linhas"] and nome.length() > 20: n = 2
	return Letras.quebra(nome, n)


## Tamanho da tinta das linhas, com altura de letra igual a 1.
static func _forma(linhas: PackedStringArray, l: Array) -> Vector2:
	var w := 0.0
	var h := 0.0
	for i in linhas.size():
		var t := Letras.tinta(linhas[i], l[1], l[3])
		w = maxf(w, t.size.x)
		h += t.size.y + (0.16 if i else 0.0)
	return Vector2(maxf(w, 0.05), maxf(h, 0.05))


## Uma parte da marca pronta para o material: folha de tinta com a cor de cada papel nos canais.
static func parte(d_: Dictionary, qual: String, altura: int) -> ImageTexture:
	var d := completa(d_)
	var md := medidas(d)
	var r: Rect2 = md[qual]
	if not r.has_area(): return null
	var chave := "marca|%s|%s|%d" % [qual, hash([d.nome, d.lema, d.simbolo, d.moldura, d.letra, d.arranjo, d.desde] if qual != "simbolo" or md.arranjo == "selo" or d.simbolo == "monograma" else [d.simbolo, d.moldura, d.arranjo == "faixa"]), altura]
	return Fabrica.textura(chave, func(): return folha(d, qual, altura))


const ARCO := 0.15         ## quanto o nome desce no meio do arco
const FILETE := 0.15       ## folga de cada linha que cerca o nome


## Folga em volta da tinta para o brilho do neon e o relevo caberem.
static func folga(r: Rect2) -> float:
	return r.size.y * 0.48 if r.size.x > r.size.y * 2.2 else minf(r.size.x, r.size.y) * 0.16


static func folha(d: Dictionary, qual: String, altura: int) -> Image:
	var md := medidas(d)
	var r: Rect2 = md[qual]
	var s := Svg.new()
	var vb := Rect2(0, 0, r.size.x, r.size.y)
	match qual:
		"simbolo":
			if md.arranjo == "selo": _carimbo(s, d)
			else:
				s.abre('transform="translate(%s) scale(%s)"' % [Svg.pt(r.size * 0.5), Svg.g(r.size.x * 0.5 / 1.30)])
				_moldura(s, d.moldura)
				s.em(Vector2(0, DESCE.get(d.moldura, 0.0)))
				_simbolo(s, d, _cabe(d.moldura))
				s.fecha(2)
				if md.arranjo == "faixa":   # abre lugar para a fita, para as letras vazadas mostrarem o fundo
					var fx: Rect2 = md.nome
					s.forma(Svg.ret(fx.position.x - r.position.x - 0.03, fx.position.y - r.position.y - 0.03, fx.size.x + 0.06, fx.size.y - 0.04), X)
		"nome": _nome(s, d, md, r)
		"lema":
			var t := String(d.lema).strip_edges().to_upper()
			var esp := 0.16
			var tam := r.size.y / 0.74
			var w := Letras.largura(t, "LibreFranklin:wght=640", tam, esp)
			if w > r.size.x:
				esp = 0.05
				w = Letras.largura(t, "LibreFranklin:wght=640", tam, esp)
				if w > r.size.x: tam *= r.size.x / w
			var x := 0.0 if md.arranjo in ["lado", "placa"] else r.size.x * 0.5
			s.forma(Letras.caminho(t, "LibreFranklin:wght=640", tam, Vector2(x, r.size.y * 0.5 + tam * 0.36), 0.0 if md.arranjo in ["lado", "placa"] else 0.5, esp), A)
	vb = vb.grow(folga(r))
	var k := altura / r.size.y
	var im := s.imagem(maxi(4, int(vb.size.x * k)), maxi(4, int(vb.size.y * k)), vb)
	im.generate_mipmaps()
	return im


## O símbolo com a moldura em tinta chapada, dentro de outro desenho: o portão, a caixa-d'água. Raio na medida do desenho.
static func pintada(s: Svg, d_: Dictionary, c: Vector2, raio: float, tinta: Color, apoio: Color, vazado: Color) -> void:
	var d := completa(d_)
	var a := s.corpo.size()
	var b := s.defs.size()
	s.abre('transform="translate(%s) scale(%s)"' % [Svg.pt(c), Svg.g(raio / 1.30)])
	_moldura(s, d.moldura)
	s.em(Vector2(0, DESCE.get(d.moldura, 0.0)))
	if d.simbolo != "": _simbolo(s, d, _cabe(d.moldura))
	else: s.forma(Letras.caminho(String(d.nome).left(1).to_upper(), LETRAS[d.letra][1], 1.7, Vector2(0, 0.62), 0.5), M)
	s.fecha(2)
	s.troca(func(q: Color) -> Color:
		var t := maxf(q.r + q.g + q.b, 0.001)
		return Color((tinta.r * q.r + apoio.r * q.g + vazado.r * q.b) / t, (tinta.g * q.r + apoio.g * q.g + vazado.g * q.b) / t, (tinta.b * q.r + apoio.b * q.g + vazado.b * q.b) / t), a, b)


## A cor da marca que serve de parede escura, e as duas tintas que se leem sobre ela.
static func de_fachada(d_: Dictionary) -> Array:
	var cs: Array = completa(d_).cores.map(func(x): return Color(x))
	var luz := func(c: Color) -> float: return c.get_luminance()
	cs.sort_custom(func(a, b): return luz.call(a) < luz.call(b))
	var parede: Color = cs[0]
	if luz.call(parede) > 0.22: parede = parede.darkened(0.55)
	elif luz.call(parede) < 0.03: parede = parede.lerp(Color("4a0f1c"), 0.35)
	var clara: Color = cs[2]
	if luz.call(clara) < 0.45: clara = clara.lightened(0.45)
	var meio: Color = cs[1]
	if absf(luz.call(meio) - luz.call(parede)) < 0.16: meio = clara.lerp(parede, 0.35)
	return [parede, clara, meio]


static func _nome(s: Svg, d: Dictionary, md: Dictionary, r: Rect2) -> void:
	var l: Array = LETRAS[d.letra]
	var nome: String = String(d.nome).strip_edges()
	if l[2]: nome = nome.to_upper()
	var linhas := _linhas(nome, md.arranjo)
	var fm := _forma(linhas, l)
	var k := (r.size.y - (ARCO if md.arranjo == "curva" else 0.0) - (FILETE * 2.0 if md.arranjo == "linhas" else 0.0)) / fm.y
	var y := 0.0
	if md.arranjo == "linhas":
		y = FILETE
		for q: float in [0.018, r.size.y - 0.045]:
			s.forma(Svg.ret(0, q, r.size.x, 0.027), A)
			s.forma(Svg.reta(PackedVector2Array([Vector2(r.size.x * 0.5 - 0.075, q + 0.0135), Vector2(r.size.x * 0.5, q - 0.0465), Vector2(r.size.x * 0.5 + 0.075, q + 0.0135), Vector2(r.size.x * 0.5, q + 0.0735)])), M)
	var tinta_ := M
	if md.arranjo == "faixa":
		k = (r.size.y - 0.32) / fm.y
		y = 0.11
		tinta_ = X
		var w := r.size.x
		var h := r.size.y - 0.10
		for q: float in [-1.0, 1.0]:   # pontas dobradas atrás da fita
			var x0 := 0.0 if q < 0.0 else w
			s.forma(Svg.reta(PackedVector2Array([Vector2(x0, 0.10), Vector2(x0 - q * 0.30, 0.10), Vector2(x0 - q * 0.30, h + 0.10), Vector2(x0, h + 0.10), Vector2(x0 - q * 0.11, h * 0.5 + 0.10)])), A)
			s.forma(Svg.reta(PackedVector2Array([Vector2(x0 - q * 0.16, h), Vector2(x0 - q * 0.30, h), Vector2(x0 - q * 0.30, h + 0.10)])), X)
		s.forma(Svg.ret(0.16, 0.0, w - 0.32, h, 0.015), M)
		s.traco(Svg.ret(0.21, 0.045, w - 0.42, h - 0.09, 0.01), Color(X), 0.012)
	for i in linhas.size():
		var t := Letras.tinta(linhas[i], l[1], l[3])
		var x := (r.size.x - t.size.x * k) * (0.0 if md.arranjo == "lado" else 0.5) - t.position.x * k
		var base := y - t.position.y * k
		var curva := Callable()
		if md.arranjo == "curva":
			var w := r.size.x
			curva = func(p: Vector2) -> Vector2:
				var u := p.x / w * 2.0 - 1.0
				return Vector2(p.x, p.y + ARCO * (1.0 - u * u))
		s.forma(Letras.caminho(linhas[i], l[1], k, Vector2(x, base), 0.0, l[3], curva), tinta_)
		y += (t.size.y + 0.16) * k


## Carimbo: o nome corre em volta do símbolo, com o lema ou o ano embaixo.
static func _carimbo(s: Svg, d: Dictionary) -> void:
	var c := Vector2(1.3, 1.3)
	_anel(s, c, 1.28, 0.045, M)
	_anel(s, c, 0.82, 0.030, M)
	var l: Array = LETRAS[d.letra]
	var nome: String = String(d.nome).strip_edges()
	if l[2]: nome = nome.to_upper()
	var baixo := String(d.lema).strip_edges().to_upper()
	if baixo == "" or baixo.length() > 34: baixo = "DESDE %d" % int(d.desde) if int(d.desde) > 0 else "CINEMA"
	_em_roda(s, nome, l[1], l[3] + 0.04, c, 0.90, 1.21, true, M, PI * 1.12)
	_em_roda(s, baixo, "LibreFranklin:wght=700", 0.12, c, 0.975, 1.125, false, A, PI * 0.62)
	for q in [-1, 1]: s.forma(_poli_estrela(c + Vector2(q * 1.05, 0.16), 0.075, 5, 0.42), A)
	s.abre('transform="translate(%s) scale(%s)"' % [Svg.pt(c), Svg.g(0.60 if d.moldura in ["", "anel", "duplo", "disco"] else 0.56)])
	if d.moldura not in ["", "anel", "duplo", "disco"]: _moldura(s, d.moldura)
	s.em(Vector2(0, DESCE.get(d.moldura, 0.0)))
	_simbolo(s, d, 1.0 if d.moldura in ["", "anel", "duplo", "disco"] else _cabe(d.moldura))
	s.fecha(2)


## Texto dobrado em arco entre dois raios. Em cima lê-se por fora; embaixo, por dentro.
static func _em_roda(s: Svg, txt: String, fonte: String, esp: float, c: Vector2, r0: float, r1: float, cima: bool, cor: String, abre_max: float) -> void:
	if txt == "": return
	var t := Letras.tinta(txt, fonte, esp)
	var k := (r1 - r0) / maxf(t.size.y, 0.1)
	var rm := (r0 + r1) * 0.5
	if t.size.x * k / rm > abre_max:
		var q := abre_max * rm / (t.size.x * k)
		k *= q
	var meio := t.size.x * k * 0.5
	var alto := t.size.y * k
	var dobra := func(p: Vector2) -> Vector2:
		var ang := (p.x - meio) / rm
		var alt := -p.y + (rm - alto * 0.5) if cima else p.y + (rm - alto * 0.5)
		if cima: return c + Vector2(sin(ang), -cos(ang)) * alt
		return c + Vector2(sin(ang), cos(ang)) * alt
	# em cima, y cresce para fora a partir da base; embaixo, y cresce para fora com a letra em pé
	var base := Vector2(-t.position.x * k, (t.end.y) * -k) if cima else Vector2(-t.position.x * k, -t.position.y * k)
	s.forma(Letras.caminho(txt, fonte, k, base, 0.0, esp, dobra), cor)


# ---------------------------------------------------------------- molduras (raio 1,30)

const DESCE := {"portal": 0.16, "claquete": 0.30}   ## molduras com o centro mais baixo

## Quanto o símbolo encolhe para caber na moldura.
static func _cabe(m: String) -> float:
	return {"": 1.24, "anel": 0.92, "duplo": 0.86, "disco": 0.86, "escudo": 0.72, "losango": 0.66, "hexagono": 0.82, "selo": 0.80, "pelicula": 0.76, "louros": 0.78, "raios": 0.66, "deco": 0.70, "engrenagem": 0.72, "quadro": 0.84, "ingresso": 0.62, "portal": 0.72, "lente": 0.76, "claquete": 0.66}.get(m, 0.9)


static func _anel(s: Svg, c: Vector2, r: float, w: float, cor: String) -> void:
	s.forma(Svg.oval(c, r, r) + Svg.oval(c, r - w, r - w), cor, 1.0, 'fill-rule="evenodd"')


static func _poli_estrela(c: Vector2, r: float, n: int, dentro: float, giro := -PI * 0.5) -> String:
	var p := PackedVector2Array()
	for i in n * 2: p.append(c + Vector2.from_angle(giro + i * PI / n) * r * (1.0 if i % 2 == 0 else dentro))
	return Svg.reta(p)


static func _regular(r: float, n: int, giro := -PI * 0.5) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n: p.append(Vector2.from_angle(giro + TAU * i / n) * r)
	return p


static func _moldura(s: Svg, m: String) -> void:
	var o := Vector2.ZERO
	match m:
		"anel": _anel(s, o, 1.28, 0.075, M)
		"duplo":
			_anel(s, o, 1.28, 0.085, M)
			_anel(s, o, 1.12, 0.03, A)
		"disco":
			s.forma(Svg.oval(o, 1.28, 1.28), M)
			_anel(s, o, 1.17, 0.03, X)
		"escudo":
			var e := func(k: float) -> String: return Svg.curva(PackedVector2Array([Vector2(0, -1.28) * k, Vector2(0, -1.28) * k, Vector2(0.55, -1.10) * k, Vector2(1.10, -1.08) * k, Vector2(1.10, -1.08) * k, Vector2(1.08, -0.10) * k, Vector2(0.72, 0.72) * k, Vector2(0, 1.28) * k, Vector2(0, 1.28) * k, Vector2(-0.72, 0.72) * k, Vector2(-1.08, -0.10) * k, Vector2(-1.10, -1.08) * k, Vector2(-1.10, -1.08) * k, Vector2(-0.55, -1.10) * k]), true)
			s.forma(e.call(1.0), M); s.forma(e.call(0.92), X); s.traco(e.call(0.84), Color(A), 0.035)
		"losango":
			s.forma(Svg.reta(PackedVector2Array([Vector2(0, -1.30), Vector2(1.30, 0), Vector2(0, 1.30), Vector2(-1.30, 0)])), M)
			s.forma(Svg.reta(PackedVector2Array([Vector2(0, -1.18), Vector2(1.18, 0), Vector2(0, 1.18), Vector2(-1.18, 0)])), X)
			s.traco(Svg.reta(PackedVector2Array([Vector2(0, -1.06), Vector2(1.06, 0), Vector2(0, 1.06), Vector2(-1.06, 0)])), Color(A), 0.03)
		"hexagono":
			s.forma(Svg.reta(_regular(1.30, 6)), M); s.forma(Svg.reta(_regular(1.20, 6)), X); s.traco(Svg.reta(_regular(1.09, 6)), Color(A), 0.03)
		"selo":
			var p := PackedVector2Array()
			for i in 48: p.append(Vector2.from_angle(TAU * i / 48.0) * (1.29 if i % 2 == 0 else 1.17))
			s.forma(Svg.curva(p, true), M); s.forma(Svg.oval(o, 1.08, 1.08), X); _anel(s, o, 1.02, 0.03, A)
		"pelicula":
			_anel(s, o, 1.29, 0.27, M)
			for i in 28:
				s.em(Vector2.from_angle(TAU * i / 28.0) * 1.155, 1.0, rad_to_deg(TAU * i / 28.0))
				s.forma(Svg.ret(-0.055, -0.065, 0.11, 0.13, 0.03), X)
				s.fecha()
		"louros":
			for q: int in [-1, 1]:
				var haste := PackedVector2Array()
				for i in 13:
					var ang := PI * 0.5 - q * (0.10 + i * 0.185)
					haste.append(Vector2(cos(ang), sin(ang)) * 1.10)
				s.traco(Svg.curva(haste), Color(A), 0.035)
				for i in range(1, 13):
					var ang := PI * 0.5 - q * (0.10 + i * 0.185)
					var p := Vector2(cos(ang), sin(ang)) * 1.10
					var tg := Vector2(sin(ang), -cos(ang)) * q
					for lado: float in [-1.0, 1.0]:
						var dir := (tg + Vector2(cos(ang), sin(ang)) * lado * 0.75).normalized()
						var n := Vector2(-dir.y, dir.x) * 0.062
						var e := p + dir * 0.27
						s.forma(Svg.curva(PackedVector2Array([p, p, p + dir * 0.13 + n, e, e, p + dir * 0.13 - n]), true), M)
		"raios":
			for i in 32:
				var a := TAU * i / 32.0
				var g := 0.055 if i % 2 == 0 else 0.03
				s.forma(Svg.reta(PackedVector2Array([Vector2.from_angle(a - g) * 0.90, Vector2.from_angle(a - g * 0.8) * (1.29 if i % 2 == 0 else 1.13), Vector2.from_angle(a + g * 0.8) * (1.29 if i % 2 == 0 else 1.13), Vector2.from_angle(a + g) * 0.90])), M if i % 2 == 0 else A)
			_anel(s, o, 0.86, 0.045, M)
		"deco":
			for i in 5:
				var r := 1.29 - i * 0.105
				var arco := PackedVector2Array()
				for q in 25: arco.append(Vector2.from_angle(PI + PI * q / 24.0) * r + Vector2(0, 0.12))
				if i % 2 == 0: s.traco(Svg.reta(arco, false), Color(M if i == 0 else A), 0.06 if i == 0 else 0.028)
			for i in 9:
				var a := PI + PI * (i + 0.5) / 9.0
				s.traco(Svg.reta(PackedVector2Array([Vector2.from_angle(a) * 0.90 + Vector2(0, 0.12), Vector2.from_angle(a) * 1.21 + Vector2(0, 0.12)]), false), Color(A), 0.028)
			for i in 4: s.forma(Svg.ret(-1.29 + i * 0.16, 0.86 + i * 0.12, 2.58 - i * 0.32, 0.055), M if i == 0 else A)
		"engrenagem":
			var p := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				for q in [[-0.115, 1.12], [-0.085, 1.30], [0.085, 1.30], [0.115, 1.12]]: p.append(Vector2.from_angle(a + q[0]) * q[1])
			s.forma(Svg.reta(p), M); s.forma(Svg.oval(o, 0.99, 0.99), X); _anel(s, o, 0.94, 0.03, A)
		"ingresso":
			var t := func(k: float, r: float) -> String: return "M%s %sH%sV%sA%s %s 0 0 0 %s %sV%sH%sV%sA%s %s 0 0 0 %s %sZ" % [-k, -k * 0.68, k, -r, r, r, k, r, k * 0.68, -k, r, r, r, -k, -r].map(Svg.f)
			s.forma(t.call(1.30, 0.22), M); s.forma(t.call(1.20, 0.24), X)
			for i in 13:
				for q: float in [-0.93, 0.93]: s.forma(Svg.ret(q - 0.018, -0.74 + i * 0.118, 0.036, 0.062, 0.01), A)
		"portal":
			var t := func(l: float, pe: float) -> String: return "M%s %sV%sA%s %s 0 0 1 %s %sV%sZ" % [-l, pe, -0.22, l, l, l, -0.22, pe].map(Svg.f)
			s.forma(t.call(1.02, 1.28), M); s.forma(t.call(0.92, 1.18), X)
			s.traco(t.call(0.82, 1.08), Color(A), 0.03)
			s.forma(Svg.ret(-1.24, 1.18, 2.48, 0.10, 0.02), M)
		"lente":
			_anel(s, o, 1.29, 0.13, M)
			for i in 60:
				var v := Vector2.from_angle(TAU * i / 60.0)
				s.traco(Svg.reta(PackedVector2Array([v * 1.10, v * (0.99 if i % 5 else 0.93)]), false), Color(A), 0.024 if i % 5 else 0.036)
			_anel(s, o, 0.90, 0.022, M)
		"claquete":
			s.forma(Svg.ret(-1.24, -0.62, 2.48, 1.86, 0.10), M); s.forma(Svg.ret(-1.14, -0.52, 2.28, 1.66, 0.05), X)
			s.em(Vector2(-1.18, -0.70), 1.0, -9.0)
			s.forma(Svg.ret(-0.04, -0.34, 2.50, 0.32, 0.04), M)
			for i in 5: s.forma(Svg.reta(PackedVector2Array([Vector2(0.10 + i * 0.50, -0.04), Vector2(0.24 + i * 0.50, -0.32), Vector2(0.46 + i * 0.50, -0.32), Vector2(0.32 + i * 0.50, -0.04)])), X)
			s.fecha()
			s.forma(Svg.oval(Vector2(-1.12, -0.66), 0.055, 0.055), A)
		"quadro":
			s.forma(Svg.ret(-1.29, -1.05, 2.58, 2.10, 0.10), M); s.forma(Svg.ret(-1.19, -0.95, 2.38, 1.90, 0.05), X)
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				s.traco(Svg.reta(PackedVector2Array([q * Vector2(1.10, 0.62), q * Vector2(1.10, 0.86), q * Vector2(0.86, 0.86)]), false), Color(A), 0.035)


# ---------------------------------------------------------------- símbolos (raio 1)

static func _v(l: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, l.size(), 2): p.append(Vector2(l[i], l[i + 1]))
	return p


## Desenha o símbolo com raio k em volta da origem.
static func _simbolo(s: Svg, d: Dictionary, k := 1.0) -> void:
	if d.simbolo == "": return
	var antes := s.corpo.size()
	s.abre('transform="scale(%s)"' % Svg.g(k * {"claquete": 0.88, "lampada": 0.92, "orbita": 0.95}.get(d.simbolo, 1.0)))
	var o := Vector2.ZERO
	match d.simbolo:
		"rolo":
			s.forma(Svg.ret(0, 0.79, 1.06, 0.23, 0.02), A)
			for i in 6: s.forma(Svg.ret(0.12 + i * 0.16, 0.85, 0.075, 0.11, 0.02), X)
			s.forma(Svg.oval(o, 1, 1), M)
			_anel(s, o, 0.93, 0.03, X)
			for i in 5: s.forma(Svg.oval(Vector2.from_angle(-PI * 0.5 + i * TAU / 5) * 0.565, 0.255, 0.255), X)
			s.forma(Svg.oval(o, 0.135, 0.135), X)
			s.forma(Svg.oval(o, 0.06, 0.06), A)
		"claquete":
			s.forma(Svg.ret(-0.92, -0.22, 1.84, 1.08, 0.08), M)
			s.forma(Svg.ret(-0.80, 0.20, 1.60, 0.035), X); s.forma(Svg.ret(-0.80, 0.50, 1.60, 0.035), X)
			s.forma(Svg.ret(-0.28, 0.20, 0.035, 0.30), X); s.forma(Svg.ret(0.28, 0.20, 0.035, 0.30), X)
			s.forma(_poli_estrela(Vector2(0, -0.01), 0.135, 5, 0.42), A)
			s.forma(Svg.ret(-0.92, -0.50, 1.84, 0.24, 0.03), M)
			for i in 5: s.forma(Svg.reta(_v([-0.80 + i * 0.36, -0.26, -0.66 + i * 0.36, -0.50, -0.50 + i * 0.36, -0.50, -0.64 + i * 0.36, -0.26])), X)
			s.em(Vector2(-0.90, -0.50), 1.0, -16.0)
			s.forma(Svg.ret(0, -0.27, 1.84, 0.24, 0.03), A)
			for i in 5: s.forma(Svg.reta(_v([0.12 + i * 0.36, -0.27, 0.26 + i * 0.36, -0.03, 0.42 + i * 0.36, -0.03, 0.28 + i * 0.36, -0.27])), X)
			s.fecha()
		"camera":
			for q in [[-0.44, -0.50, 0.40], [0.28, -0.55, 0.34]]:
				s.forma(Svg.oval(Vector2(q[0], q[1]), q[2], q[2]), M)
				for i in 5: s.forma(Svg.oval(Vector2(q[0], q[1]) + Vector2.from_angle(i * TAU / 5 - 0.3) * q[2] * 0.56, q[2] * 0.23, q[2] * 0.23), X)
				s.forma(Svg.oval(Vector2(q[0], q[1]), q[2] * 0.14, q[2] * 0.14), A)
			s.forma(Svg.ret(-0.78, -0.16, 1.22, 0.62, 0.07), M)
			s.forma(Svg.ret(-0.64, -0.03, 0.50, 0.34, 0.04), X); s.forma(Svg.ret(-0.58, 0.03, 0.38, 0.22, 0.03), A)
			s.forma(Svg.oval(Vector2(0.17, 0.14), 0.13, 0.13), X)
			s.forma(Svg.reta(_v([0.48, 0.06, 0.96, -0.18, 0.96, 0.46, 0.48, 0.24])), A)
			for q in [[-0.17, 0.50, -0.62, 1.0], [-0.17, 0.50, -0.17, 1.0], [-0.17, 0.50, 0.28, 1.0]]: s.traco(Svg.reta(_v(q), false), Color(M), 0.075)
		"projetor":
			for i in 3: s.forma(Svg.reta(_v([-0.10, 0.06, -1.06, -0.66 + i * 0.46, -1.06, -0.36 + i * 0.46, -0.10, 0.14])), A)
			s.forma(Svg.ret(-0.02, -0.18, 0.92, 0.62, 0.08), M)
			s.forma(Svg.ret(-0.20, 0.0, 0.22, 0.24, 0.03), M)
			for q in [[0.18, -0.52, 0.34], [0.72, -0.46, 0.28]]:
				s.forma(Svg.oval(Vector2(q[0], q[1]), q[2], q[2]), M)
				for i in 4: s.forma(Svg.oval(Vector2(q[0], q[1]) + Vector2.from_angle(i * TAU / 4 + 0.5) * q[2] * 0.54, q[2] * 0.25, q[2] * 0.25), X)
			for i in 4: s.forma(Svg.ret(0.42 + i * 0.10, 0.02, 0.05, 0.26, 0.02), X)
			s.traco(Svg.reta(_v([0.16, 0.44, 0.02, 0.96]), false), Color(M), 0.08); s.traco(Svg.reta(_v([0.72, 0.44, 0.88, 0.96]), false), Color(M), 0.08)
		"fotograma":
			s.forma(Svg.ret(-0.80, -1.0, 1.60, 2.0, 0.08), M)
			for i in 7:
				for q in [-0.70, 0.54]: s.forma(Svg.ret(q, -0.90 + i * 0.27, 0.16, 0.17, 0.03), X)
			s.forma(Svg.ret(-0.46, -0.60, 0.92, 1.20, 0.05), X)
			s.forma(Svg.ret(-0.46, -1.0, 0.92, 0.30), X); s.forma(Svg.ret(-0.46, 0.70, 0.92, 0.30), X)
			s.forma(Svg.reta(_v([-0.22, -0.36, 0.36, 0.0, -0.22, 0.36])), A)
		"lente":
			s.forma(Svg.oval(o, 1, 1), M)
			_anel(s, o, 0.92, 0.035, X)
			var h := _regular(0.40, 6, 0.3)
			s.forma(Svg.reta(h), X)
			for i in 6:
				var a := h[i]
				var dir := (h[i] - h[(i + 5) % 6]).normalized()
				s.traco(Svg.reta(PackedVector2Array([a, a + dir * 0.66]), false), Color(X), 0.04)
			s.forma(_poli_estrela(o, 0.27, 4, 0.30), A)
		"megafone":
			s.em(o, 1.0, -14.0)
			s.forma(Svg.curva(_v([-0.62, -0.20, -0.62, -0.20, -0.10, -0.26, 0.46, -0.72, 0.46, -0.72, 0.46, 0.72, 0.46, 0.72, -0.10, 0.26, -0.62, 0.20, -0.62, 0.20]), true), M)
			s.forma(Svg.oval(Vector2(0.46, 0), 0.13, 0.74), A)
			s.forma(Svg.ret(-0.86, -0.21, 0.22, 0.42, 0.06), M)
			s.forma(Svg.reta(_v([-0.50, 0.24, -0.20, 0.30, -0.10, 0.80, -0.36, 0.80])), M)
			for i in 3: s.traco(Svg.reta(_v([0.74, -0.36 + i * 0.36, 1.0 - 0.06 * absi(i - 1), -0.48 + i * 0.48]), false), Color(A), 0.075)
			s.fecha()
		"ingresso":
			s.em(o, 1.0, -20.0)
			s.forma(Svg.ret(-1.0, -0.54, 2.0, 1.08, 0.06), M)
			for q in [-1.0, 1.0]: s.forma(Svg.oval(Vector2(q, 0), 0.17, 0.17), X)
			for i in 7: s.forma(Svg.ret(0.40, -0.48 + i * 0.145, 0.04, 0.085), X)
			s.traco(Svg.ret(-0.76, -0.40, 1.04, 0.80, 0.03), Color(X), 0.035)
			s.forma(_poli_estrela(Vector2(-0.24, 0.02), 0.32, 5, 0.42), A)
			for i in 3: s.forma(Svg.ret(0.54, -0.27 + i * 0.21, 0.24, 0.10), X)
			s.fecha()
		"mascara":
			s.em(Vector2(0.34, 0.20), 0.80, 14.0)
			s.forma(Svg.curva(_v([-0.72, -0.80, -0.72, -0.80, 0, -0.66, 0.72, -0.80, 0.72, -0.80, 0.70, 0.10, 0.36, 0.72, 0, 0.92, -0.36, 0.72, -0.70, 0.10]), true), A)
			s.fecha()
			s.em(Vector2(-0.20, -0.10), 1.0, -8.0)
			var rosto := Svg.curva(_v([-0.74, -0.80, -0.74, -0.80, 0, -0.64, 0.74, -0.80, 0.74, -0.80, 0.72, 0.10, 0.38, 0.74, 0, 0.94, -0.38, 0.74, -0.72, 0.10]), true)
			s.traco(rosto, Color(X), 0.10); s.forma(rosto, M)
			for q in [-1, 1]: s.forma(Svg.curva(_v([q * 0.14, -0.18, q * 0.14, -0.18, q * 0.34, -0.38, q * 0.56, -0.22, q * 0.56, -0.22, q * 0.36, -0.14]), true), X)
			s.forma(Svg.curva(_v([-0.42, 0.18, -0.42, 0.18, 0, 0.34, 0.42, 0.18, 0.42, 0.18, 0.28, 0.52, 0, 0.64, -0.28, 0.52]), true), X)
			s.fecha()
		"cadeira":
			for q in [[-0.62, 0.92, 0.62, 0.10], [0.62, 0.92, -0.62, 0.10]]: s.traco(Svg.reta(_v(q), false), Color(M), 0.10)
			s.forma(Svg.ret(-0.74, 0.03, 1.48, 0.15, 0.04), A)
			for q in [-1, 1]:
				s.forma(Svg.ret(q * 0.66 - 0.05, -0.98, 0.10, 1.10, 0.03), M)
				s.forma(Svg.ret(q * 0.66 - 0.15, -0.30, 0.30, 0.09, 0.03), M)
			s.forma(Svg.ret(-0.72, -0.92, 1.44, 0.42, 0.04), A)
			s.forma(_poli_estrela(Vector2(0, -0.70), 0.16, 5, 0.42), X)
			s.forma(Svg.ret(-0.76, 0.90, 0.34, 0.08, 0.02), M); s.forma(Svg.ret(0.42, 0.90, 0.34, 0.08, 0.02), M)
		"sol":
			for i in 13:
				var a := PI + PI * i / 12.0
				var g := 0.055
				s.forma(Svg.reta(PackedVector2Array([Vector2.from_angle(a - g) * 0.62, Vector2.from_angle(a) * (1.02 if i % 2 == 0 else 0.86), Vector2.from_angle(a + g) * 0.62])), M if i % 2 == 0 else A)
			var meio := PackedVector2Array()
			for i in 25: meio.append(Vector2.from_angle(PI + PI * i / 24.0) * 0.52)
			s.forma(Svg.reta(meio), M)
			for i in 4:
				var y := 0.16 + i * 0.21
				var w := sqrt(maxf(0.02, 1.0 - y * y)) * (1.0 - i * 0.06)
				s.forma(Svg.ret(-w, y - 0.045, w * 2, 0.10 - i * 0.012, 0.05), M if i % 2 == 0 else A)
		"lua":
			var p := PackedVector2Array()
			for i in 33: p.append(Vector2(-0.08, 0) + Vector2.from_angle(-1.02 - (TAU - 2.04) * i / 32.0) * 0.96)
			for i in 25: p.append(Vector2(0.30, 0) + Vector2.from_angle(1.48 + (TAU - 2.96) * i / 24.0) * Vector2(0.82, 0.82))
			s.forma(Svg.reta(p), M)
			s.forma(_poli_estrela(Vector2(0.44, -0.06), 0.36, 5, 0.42, -PI * 0.5 + 0.2), A)
			s.forma(_poli_estrela(Vector2(0.80, -0.58), 0.13, 4, 0.32), A)
		"estrela":
			for i in 8:
				var lon := i % 2 == 0
				var a := -PI * 0.5 + i * PI / 4.0
				var ponta := Vector2.from_angle(a) * (1.06 if lon else 0.62)
				var b1 := Vector2.from_angle(a - PI / 8.0) * (0.235 if lon else 0.215)
				var b2 := Vector2.from_angle(a + PI / 8.0) * (0.235 if lon else 0.215)
				if lon: continue
				s.forma(Svg.reta(PackedVector2Array([o, b1, ponta])), M); s.forma(Svg.reta(PackedVector2Array([o, ponta, b2])), A)
			for i in 4:
				var a := -PI * 0.5 + i * PI / 2.0
				var ponta := Vector2.from_angle(a) * 1.06
				s.forma(Svg.reta(PackedVector2Array([o, Vector2.from_angle(a - PI / 4.0) * 0.25, ponta])), M); s.forma(Svg.reta(PackedVector2Array([o, ponta, Vector2.from_angle(a + PI / 4.0) * 0.25])), A)
		"cadente":
			for i in 3:
				var b := Vector2(0.10 - i * 0.02, -0.10 + i * 0.16)
				s.forma(Svg.curva(PackedVector2Array([b, b, Vector2(-0.45, 0.20 + i * 0.16), Vector2(-1.02 + i * 0.16, 0.78 + i * 0.10), Vector2(-1.02 + i * 0.16, 0.78 + i * 0.10), Vector2(-0.38, 0.36 + i * 0.17), b + Vector2(0.10, 0.14)]), true), A if i != 1 else M)
			var e := _poli_estrela(Vector2(0.36, -0.36), 0.66, 5, 0.44, -PI * 0.5 + 0.28)
			s.traco(e, Color(X), 0.10); s.forma(e, M)
			s.forma(_poli_estrela(Vector2(0.36, -0.36), 0.36, 5, 0.44, -PI * 0.5 + 0.28), X)
		"planeta":
			s.em(o, 1.0, -20.0)
			var anel := Svg.oval(o, 1.10, 0.33) + Svg.oval(o, 0.90, 0.19)
			s.forma(anel, A, 1.0, 'fill-rule="evenodd"')
			s.traco(Svg.oval(o, 0.63, 0.63), Color(X), 0.09)
			s.forma(Svg.oval(o, 0.63, 0.63), M)
			for q in [[-0.30, 0.55], [-0.10, 0.62], [-0.44, 0.45]]: s.traco(Svg.curva(_v([-q[1] * 0.94, q[0], 0, q[0] + 0.06, q[1] * 0.94, q[0]])), Color(X), 0.035)
			var frente := PackedVector2Array()
			for i in 25: frente.append(Vector2(cos(PI * i / 24.0) * 1.10, sin(PI * i / 24.0) * 0.33))
			for i in 25: frente.append(Vector2(cos(PI - PI * i / 24.0) * 0.90, sin(PI - PI * i / 24.0) * 0.19))
			s.traco(Svg.reta(frente), Color(X), 0.08); s.forma(Svg.reta(frente), A)
			s.fecha()
			s.forma(_poli_estrela(Vector2(0.78, -0.76), 0.17, 4, 0.30), M)
		"orbita":
			for i in 3:
				s.em(o, 1.0, 30.0 + 60.0 * i)
				s.traco(Svg.oval(o, 1.02, 0.37), Color(M), 0.065)
				s.fecha()
			s.traco(Svg.oval(o, 0.20, 0.20), Color(X), 0.09)
			s.forma(_poli_estrela(o, 0.36, 5, 0.44), A)
			for i in 3: s.forma(Svg.oval(Vector2.from_angle(deg_to_rad(30.0 + 60.0 * i)) * 1.02 * (1 if i != 1 else -1), 0.10, 0.10), A)
		"raio":
			for i in 2:
				var arc := PackedVector2Array()
				for q in 17: arc.append(Vector2.from_angle(PI * i + 0.55 + (PI - 1.10) * q / 16.0 + PI * 0.5) * 0.98)
				s.traco(Svg.reta(arc, false), Color(A), 0.09)
			s.forma(Svg.reta(_v([0.26, -1.06, -0.58, 0.14, -0.06, 0.14, -0.26, 1.06, 0.60, -0.22, 0.08, -0.22])), M)
		"foguete":
			s.em(o, 1.0, 38.0)
			s.forma(Svg.curva(_v([-0.17, 0.56, -0.17, 0.56, -0.26, 0.86, 0, 1.16, 0, 1.16, 0.26, 0.86, 0.17, 0.56, 0.17, 0.56]), true), A)
			for q in [-1, 1]: s.forma(Svg.curva(_v([q * 0.24, 0.10, q * 0.24, 0.10, q * 0.62, 0.36, q * 0.64, 0.80, q * 0.64, 0.80, q * 0.40, 0.58, q * 0.20, 0.54, q * 0.20, 0.54]), true), A)
			s.forma(Svg.curva(_v([0, -1.12, 0, -1.12, 0.31, -0.62, 0.34, 0.0, 0.22, 0.56, 0.22, 0.56, -0.22, 0.56, -0.22, 0.56, -0.34, 0.0, -0.31, -0.62]), true), M)
			s.forma(Svg.oval(Vector2(0, -0.30), 0.17, 0.17), X); s.forma(Svg.oval(Vector2(0, -0.30), 0.10, 0.10), A)
			s.forma(Svg.ret(-0.30, 0.34, 0.60, 0.05), X)
			s.fecha()
		"balao":
			for i in 5:
				var x0 := -0.74 + i * 0.296
				var x1 := x0 + 0.296
				var pt := func(x: float, y: float) -> Vector2: return Vector2(x * sqrt(maxf(0.0, 1.0 - pow((y + 0.30) / (0.76 if y < -0.30 else 0.98), 2.0))) if y < 0.52 else x * lerpf(0.54, 0.24, (y - 0.52) / 0.12), y)
				var p := PackedVector2Array()
				for q in 21: p.append(pt.call(x0, lerpf(-1.055, 0.52, q / 20.0)))
				for q in 21: p.append(pt.call(x1, lerpf(0.52, -1.055, q / 20.0)))
				s.forma(Svg.reta(p), M if i % 2 == 0 else A)
			for q in [-0.36, 0.36]: s.traco(Svg.reta(_v([q, 0.54, q * 0.45, 0.78]), false), Color(M), 0.03)
			s.forma(Svg.ret(-0.20, 0.78, 0.40, 0.27, 0.05), M); s.forma(Svg.ret(-0.20, 0.84, 0.40, 0.035), X)
		"montanhas":
			s.forma(Svg.oval(Vector2(0.44, -0.52), 0.27, 0.27), A)
			s.forma(Svg.reta(_v([0.02, 0.62, 0.55, -0.22, 1.08, 0.62])), M)
			s.forma(Svg.reta(_v([0.55, -0.22, 0.73, 0.06, 0.62, 0.02, 0.54, 0.12, 0.46, 0.02, 0.37, 0.07])), X)
			var pico := _v([-1.06, 0.62, -0.26, -0.80, 0.54, 0.62])
			s.traco(Svg.reta(pico), Color(X), 0.08); s.forma(Svg.reta(pico), M)
			s.forma(Svg.reta(_v([-0.26, -0.68, 0.02, -0.18, -0.12, -0.24, -0.24, -0.08, -0.36, -0.22, -0.52, -0.14])), X)
			for i in 3: s.forma(Svg.ret(-0.86 + i * 0.20, 0.72 + i * 0.12, 1.72 - i * 0.40, 0.055, 0.02), A if i % 2 == 0 else M)
		"onda":
			s.forma(Svg.oval(Vector2(0.40, -0.40), 0.34, 0.34), A)
			var w := Svg.curva(_v([-1.06, 0.80, -1.06, 0.80, -0.96, 0.10, -0.62, -0.50, -0.02, -0.80, 0.42, -0.62, 0.56, -0.24, 0.56, -0.24, 0.34, -0.42, 0.06, -0.34, -0.06, 0.0, 0.16, 0.36, 0.62, 0.50, 1.06, 0.38, 1.06, 0.38, 1.06, 0.80, 1.06, 0.80]), true)
			s.traco(w, Color(X), 0.10); s.forma(w, M)
			for i in 3: s.traco(Svg.curva(_v([-0.86 + i * 0.17, 0.66 - i * 0.02, -0.70 + i * 0.17, 0.06 - i * 0.04, -0.34 + i * 0.11, -0.44 + i * 0.12, -0.06 + i * 0.02, -0.58 + i * 0.13])), Color(X), 0.035)
			for i in 3: s.forma(Svg.ret(-0.90 + i * 0.16, 0.86 + i * 0.09, 1.80 - i * 0.32, 0.045, 0.02), A)
		"arvore":
			s.forma(Svg.curva(_v([-0.10, 0.80, -0.10, 0.80, -0.06, 0.30, -0.12, 0.0, -0.12, 0.0, 0.12, 0.0, 0.12, 0.0, 0.06, 0.30, 0.10, 0.80, 0.10, 0.80, 0.34, 0.92, 0.34, 0.92, -0.34, 0.92, -0.34, 0.92]), true), M)
			for q in [[0, -0.66, 0.38], [-0.46, -0.38, 0.36], [0.46, -0.38, 0.36], [-0.26, -0.02, 0.32], [0.26, -0.02, 0.32], [0, -0.30, 0.42]]: s.forma(Svg.oval(Vector2(q[0], q[1]), q[2], q[2]), M)
			for q in [[0, 0.20, 0, -0.62], [0, 0.0, -0.42, -0.38], [0, 0.0, 0.42, -0.38], [0, -0.26, -0.24, -0.62], [0, -0.26, 0.24, -0.62]]: s.traco(Svg.reta(_v(q), false), Color(X), 0.045)
			for i in 9: s.forma(Svg.oval(Vector2.from_angle(i * 2.399) * (0.16 + 0.056 * i) + Vector2(0, -0.34), 0.055, 0.055), A)
			s.forma(Svg.ret(-0.86, 0.94, 1.72, 0.055, 0.02), A)
		"rosa":
			for q in [-1, 1]:
				s.forma(Svg.curva(_v([0, 0.98, 0, 0.98, q * 0.40, 0.92, q * 0.72, 0.56, q * 0.72, 0.56, q * 0.28, 0.58, 0, 0.98]), true), A)
			s.traco(Svg.reta(_v([0, 0.36, 0, 1.02]), false), Color(A), 0.06)
			for i in 5:
				var a := -PI * 0.5 + TAU * i / 5.0
				s.traco(Svg.oval(Vector2(0, -0.20) + Vector2.from_angle(a) * 0.36, 0.40, 0.40), Color(X), 0.05)
				s.forma(Svg.oval(Vector2(0, -0.20) + Vector2.from_angle(a) * 0.36, 0.40, 0.40), M)
			var esp := PackedVector2Array()
			for i in 60:
				var t := i / 59.0
				esp.append(Vector2(0, -0.20) + Vector2.from_angle(t * TAU * 2.3) * (0.03 + t * 0.52))
			s.traco(Svg.curva(esp), Color(X), 0.055)
			for i in 5:
				var a := -PI * 0.5 + PI / 5.0 + TAU * i / 5.0
				s.traco(Svg.reta(PackedVector2Array([Vector2(0, -0.20) + Vector2.from_angle(a) * 0.56, Vector2(0, -0.20) + Vector2.from_angle(a + 0.16) * 0.74]), false), Color(X), 0.045)
		"chama":
			s.forma(Svg.curva(_v([0.10, -1.08, 0.10, -1.08, 0.22, -0.56, 0.60, -0.16, 0.70, 0.36, 0.46, 0.84, 0, 1.02, -0.46, 0.84, -0.70, 0.36, -0.56, -0.06, -0.40, -0.26, -0.40, -0.26, -0.30, 0.04, -0.16, 0.10, -0.16, 0.10, -0.18, -0.52]), true), M)
			s.forma(Svg.curva(_v([0.06, -0.20, 0.06, -0.20, 0.32, 0.16, 0.38, 0.52, 0.20, 0.82, 0, 0.88, -0.22, 0.80, -0.36, 0.52, -0.24, 0.28, -0.24, 0.28, -0.10, 0.36, -0.02, 0.32, -0.02, 0.32, -0.04, 0.02]), true), X)
			s.forma(Svg.curva(_v([0.03, 0.24, 0.03, 0.24, 0.20, 0.50, 0.16, 0.72, 0, 0.80, -0.16, 0.70, -0.14, 0.54]), true), A)
		"farol":
			for q in [-1, 1]:
				s.forma(Svg.reta(_v([q * 0.16, -0.72, q * 1.10, -1.02, q * 1.10, -0.72])), A)
				s.forma(Svg.reta(_v([q * 0.16, -0.66, q * 1.10, -0.60, q * 1.10, -0.36])), A)
			s.forma(Svg.reta(_v([-0.20, -0.50, 0.20, -0.50, 0.34, 0.66, -0.34, 0.66])), M)
			for i in 3: s.forma(Svg.reta(_v([-0.26 - i * 0.04, -0.28 + i * 0.32, 0.28 + i * 0.04, -0.20 + i * 0.32, 0.30 + i * 0.04, -0.06 + i * 0.32, -0.28 - i * 0.04, -0.14 + i * 0.32])), X)
			s.forma(Svg.ret(-0.30, -0.58, 0.60, 0.09, 0.02), M)
			s.forma(Svg.ret(-0.15, -0.84, 0.30, 0.26), M); s.forma(Svg.ret(-0.09, -0.79, 0.18, 0.17), X)
			s.forma(Svg.reta(_v([-0.21, -0.84, 0, -1.08, 0.21, -0.84])), M)
			for i in 3:
				var p := PackedVector2Array()
				for q in 17: p.append(Vector2(-0.92 + i * 0.12 + (1.84 - i * 0.24) * q / 16.0, 0.76 + i * 0.13 + sin(q * PI / 2.0 + i) * 0.032))
				s.traco(Svg.curva(p), Color(M if i % 2 == 0 else A), 0.06)
		"ilha":
			s.forma(Svg.oval(Vector2(0.10, -0.10), 0.72, 0.72), A)
			for i in 4: s.forma(Svg.ret(-0.70, 0.12 + i * 0.13, 1.60, 0.022 + i * 0.014), X)
			s.traco(Svg.curva(_v([-0.30, 0.66, -0.16, 0.20, -0.14, -0.22, -0.22, -0.58])), Color(X), 0.19)
			s.traco(Svg.curva(_v([-0.30, 0.66, -0.16, 0.20, -0.14, -0.22, -0.22, -0.58])), Color(M), 0.10)
			for q in [[-0.92, -0.34, -0.60, -0.84], [-0.86, -0.72, -0.52, -0.98], [-0.30, -1.10, -0.24, -0.98], [0.30, -0.92, 0.0, -1.0], [0.52, -0.46, 0.16, -0.86], [0.20, -0.14, 0.10, -0.52]]:
				var pp := Vector2(-0.22, -0.60)
				var fim := Vector2(q[0], q[1])
				var m := Vector2(q[2], q[3])
				var folha_ := Svg.curva(PackedVector2Array([pp, pp, m, fim, fim, m.lerp((pp + fim) * 0.5, 0.52), pp]), true)
				s.traco(folha_, Color(X), 0.04); s.forma(folha_, M)
			s.forma(Svg.curva(_v([-0.86, 0.78, -0.86, 0.78, -0.40, 0.56, 0.10, 0.60, 0.56, 0.78, 0.56, 0.78]), true), M)
			for i in 2: s.forma(Svg.ret(-0.94 + i * 0.22, 0.84 + i * 0.12, 1.88 - i * 0.44, 0.055, 0.02), M if i == 0 else A)
		"cacto":
			s.forma(Svg.oval(Vector2(0.30, -0.22), 0.52, 0.52), A)
			for q in [[0.0, -0.80, 0.0, 0.76, 0.30], [-0.56, -0.24, -0.56, 0.10, 0.22], [0.56, -0.02, 0.56, 0.28, 0.22]]:
				s.traco(Svg.reta(_v([q[0], q[1], q[2], q[3]]), false), Color(X), q[4] + 0.09)
			for q in [[0.0, -0.80, 0.0, 0.76, 0.30], [-0.56, -0.24, -0.56, 0.10, 0.22], [0.56, -0.02, 0.56, 0.28, 0.22]]:
				s.traco(Svg.reta(_v([q[0], q[1], q[2], q[3]]), false), Color(M), q[4])
			s.traco(Svg.curva(_v([-0.56, 0.10, -0.54, 0.26, -0.36, 0.32, 0.0, 0.32])), Color(M), 0.20); s.traco(Svg.curva(_v([0.56, 0.28, 0.54, 0.44, 0.36, 0.50, 0.0, 0.50])), Color(M), 0.20)
			for q in [-0.06, 0.06]: s.traco(Svg.reta(_v([q, -0.78, q, 0.74]), false), Color(X), 0.022)
			s.forma(Svg.ret(-1.0, 0.86, 2.0, 0.07, 0.03), M); s.forma(Svg.ret(-0.70, 1.0, 1.40, 0.05, 0.02), A)
		_:
			if DOS_CARTAZES.has(str(d.simbolo)): _da_colecao(s, str(d.simbolo), k)
			else: _simbolo2(s, d)
	s.fecha()
	if d.moldura == "disco": s.troca(func(c: Color) -> Color: return Color(c.b, c.g, c.r), antes, s.defs.size())   # no disco cheio o símbolo é vazado


static func _simbolo2(s: Svg, d: Dictionary) -> void:
	var o := Vector2.ZERO
	match d.simbolo:
		"coruja":
			s.forma(Svg.curva(_v([-0.62, -0.96, -0.62, -0.96, -0.30, -0.78, 0, -0.76, 0.30, -0.78, 0.62, -0.96, 0.62, -0.96, 0.70, -0.40, 0.66, 0.30, 0.40, 0.84, 0, 1.0, -0.40, 0.84, -0.66, 0.30, -0.70, -0.40]), true), M)
			for q in [-1, 1]:
				s.forma(Svg.oval(Vector2(q * 0.30, -0.36), 0.30, 0.30), X); s.forma(Svg.oval(Vector2(q * 0.30, -0.36), 0.235, 0.235), A)
				s.forma(Svg.oval(Vector2(q * 0.27, -0.36), 0.105, 0.105), X)
				s.traco(Svg.curva(_v([q * 0.64, -0.06, q * 0.46, 0.30, q * 0.44, 0.74])), Color(X), 0.05)
			s.forma(Svg.reta(_v([-0.10, -0.26, 0.10, -0.26, 0, -0.02])), A)
			for i in 3:
				for j in 3 - i:
					var c := Vector2((j - (2 - i) * 0.5) * 0.24, 0.22 + i * 0.20)
					s.traco(Svg.curva(PackedVector2Array([c + Vector2(-0.09, -0.05), c + Vector2(0, 0.06), c + Vector2(0.09, -0.05)])), Color(X), 0.045)
		"raposa":
			s.forma(Svg.reta(_v([-0.92, -0.92, -0.36, -0.46, 0.36, -0.46, 0.92, -0.92, 0.86, 0.02, 0.0, 0.96, -0.86, 0.02])), M)
			for q in [-1, 1]:
				s.forma(Svg.reta(_v([q * 0.78, -0.62, q * 0.46, -0.36, q * 0.72, -0.20])), X)
				s.forma(Svg.reta(_v([q * 0.84, 0.06, q * 0.24, 0.20, 0, 0.92])), A)
				s.forma(Svg.reta(_v([q * 0.16, 0.02, q * 0.50, -0.12, q * 0.40, 0.10])), X)
			s.forma(Svg.reta(_v([-0.14, 0.66, 0.14, 0.66, 0, 0.88])), X)
			s.traco(Svg.reta(_v([0, -0.44, 0, 0.10]), false), Color(X), 0.03)
		"gato":
			s.traco(Svg.curva(_v([0.34, 0.78, 0.80, 0.84, 0.98, 0.46, 0.76, 0.12, 0.90, -0.16])), Color(A), 0.13)
			s.forma(Svg.curva(_v([-0.18, -0.30, -0.18, -0.30, -0.42, 0.10, -0.52, 0.60, -0.40, 0.94, -0.40, 0.94, 0.42, 0.94, 0.42, 0.94, 0.52, 0.56, 0.34, 0.04, 0.18, -0.30, 0.18, -0.30]), true), M)
			s.forma(Svg.reta(_v([-0.40, -1.02, -0.14, -0.80, 0.14, -0.80, 0.40, -1.02, 0.42, -0.50, 0.24, -0.24, -0.24, -0.24, -0.42, -0.50])), M)
			s.forma(Svg.oval(Vector2(0, -0.52), 0.40, 0.32), M)
			for q in [-1, 1]: s.forma(Svg.curva(_v([q * 0.08, -0.52, q * 0.08, -0.52, q * 0.18, -0.62, q * 0.28, -0.54, q * 0.28, -0.54, q * 0.18, -0.46]), true), A)
			s.forma(Svg.reta(_v([-0.05, -0.42, 0.05, -0.42, 0, -0.35])), X)
			s.traco(Svg.reta(_v([0, 0.46, 0, 0.92]), false), Color(X), 0.04)
		"baleia":
			for q in [-1, 0, 1]: s.traco(Svg.curva(_v([-0.40, -0.46, -0.40 + q * 0.12, -0.74, -0.40 + q * 0.36, -0.86 + absf(q) * 0.12])), Color(A), 0.065)
			s.forma(Svg.curva(_v([-1.02, 0.10, -0.92, -0.26, -0.46, -0.44, 0.06, -0.32, 0.48, 0.02, 0.70, -0.10, 0.74, -0.44, 0.74, -0.44, 0.50, -0.74, 0.50, -0.74, 0.84, -0.66, 0.92, -0.52, 1.06, -0.74, 1.10, -0.82, 1.10, -0.82, 1.08, -0.38, 1.0, 0.10, 0.72, 0.52, 0.10, 0.72, -0.56, 0.64, -0.96, 0.42]), true), M)
			s.forma(Svg.curva(_v([-0.99, 0.30, -0.99, 0.30, -0.56, 0.36, -0.12, 0.26, 0.14, 0.44, 0.10, 0.71, 0.10, 0.71, -0.56, 0.64, -0.92, 0.46]), true), A)
			for i in 4: s.traco(Svg.curva(_v([-0.86 + i * 0.20, 0.40, -0.76 + i * 0.22, 0.56, -0.66 + i * 0.22, 0.66])), Color(X), 0.028)
			s.forma(Svg.oval(Vector2(-0.62, 0.06), 0.055, 0.055), X)
			for i in 2: s.forma(Svg.ret(-0.84 + i * 0.26, 0.82 + i * 0.13, 1.68 - i * 0.52, 0.055, 0.02), A if i else M)
		"andorinha":
			s.forma(Svg.curva(_v([-1.08, -0.62, -1.08, -0.62, -0.44, -0.56, -0.02, -0.12, -0.02, -0.12, 0.16, -0.62, 0.66, -0.98, 0.66, -0.98, 0.46, -0.46, 0.44, -0.10, 0.62, 0.02, 0.98, 0.08, 0.98, 0.08, 0.66, 0.24, 0.42, 0.34, 0.12, 0.38, -0.12, 0.62, -0.42, 1.04, -0.42, 1.04, -0.34, 0.62, -0.34, 0.62, -0.80, 0.86, -0.80, 0.86, -0.36, 0.36, -0.24, 0.10, -0.56, -0.24]), true), M)
			s.forma(Svg.curva(_v([0.62, 0.05, 0.62, 0.05, 0.40, 0.10, 0.16, 0.24, 0.12, 0.37, 0.12, 0.37, 0.42, 0.33, 0.66, 0.23]), true), A)
			s.forma(Svg.oval(Vector2(0.64, 0.10), 0.032, 0.032), X)
		"cavalo":
			s.forma(Svg.curva(_v([0.10, -1.02, 0.10, -1.02, 0.12, -0.78, 0.42, -0.60, 0.62, -0.10, 0.62, 0.36, 0.52, 0.62, 0.52, 0.62, -0.50, 0.62, -0.50, 0.62, -0.42, 0.30, -0.10, 0.02, -0.12, -0.12, -0.12, -0.12, -0.40, 0.02, -0.60, 0.10, -0.80, -0.06, -0.80, -0.06, -0.62, -0.44, -0.46, -0.66, -0.16, -0.80]), true), M)
			s.forma(Svg.ret(-0.62, 0.68, 1.26, 0.13, 0.04), A); s.forma(Svg.ret(-0.74, 0.86, 1.50, 0.15, 0.05), M)
			s.forma(Svg.oval(Vector2(-0.28, -0.46), 0.06, 0.06), X)
			for i in 4: s.traco(Svg.curva(_v([0.12 + i * 0.11, -0.68 + i * 0.20, 0.24 + i * 0.09, -0.52 + i * 0.20, 0.24 + i * 0.07, -0.32 + i * 0.20])), Color(X), 0.04)
			s.traco(Svg.reta(_v([-0.72, -0.10, -0.54, -0.06]), false), Color(X), 0.035)
		"peixe":
			s.forma(Svg.curva(_v([-1.02, 0, -1.02, 0, -0.52, -0.46, 0.06, -0.46, 0.50, -0.10, 0.50, -0.10, 1.04, -0.56, 1.04, -0.56, 0.88, 0, 1.04, 0.56, 1.04, 0.56, 0.50, 0.10, 0.50, 0.10, 0.06, 0.46, -0.52, 0.46]), true), M)
			s.forma(Svg.curva(_v([-0.40, -0.43, -0.40, -0.43, -0.08, -0.86, 0.36, -0.74, 0.36, -0.74, 0.14, -0.42, 0.14, -0.42]), true), A)
			s.forma(Svg.curva(_v([-0.20, 0.46, -0.20, 0.46, 0.0, 0.76, 0.28, 0.72, 0.28, 0.72, 0.12, 0.42, 0.12, 0.42]), true), A)
			s.traco(Svg.curva(_v([-0.58, -0.40, -0.40, 0, -0.58, 0.40])), Color(X), 0.05)
			for i in 3:
				for j in 3 - i % 2:
					var c := Vector2(-0.22 + i * 0.21, (j - (2 - i % 2) * 0.5) * 0.24)
					s.traco(Svg.curva(PackedVector2Array([c + Vector2(-0.05, -0.09), c + Vector2(0.06, 0), c + Vector2(-0.05, 0.09)])), Color(X), 0.035)
			s.forma(Svg.oval(Vector2(-0.74, -0.08), 0.06, 0.06), X)
		"coroa":
			s.forma(Svg.reta(_v([-0.86, 0.44, -1.0, -0.44, -0.52, 0.02, 0, -0.78, 0.52, 0.02, 1.0, -0.44, 0.86, 0.44])), M)
			for q in [[-1.0, -0.50, 0.10], [0, -0.86, 0.13], [1.0, -0.50, 0.10]]: s.forma(Svg.oval(Vector2(q[0], q[1]), q[2], q[2]), A)
			s.forma(Svg.ret(-0.88, 0.54, 1.76, 0.24, 0.05), M)
			for i in 5: s.forma(Svg.reta(_v([-0.64 + i * 0.32, 0.58, -0.56 + i * 0.32, 0.66, -0.64 + i * 0.32, 0.74, -0.72 + i * 0.32, 0.66])), A)
			s.forma(Svg.reta(_v([0, -0.36, 0.17, 0.0, 0, 0.34, -0.17, 0.0])), X)
		"ancora":
			s.traco(Svg.curva(_v([-0.92, 0.18, -0.74, 0.66, -0.36, 0.92, 0, 1.0, 0.36, 0.92, 0.74, 0.66, 0.92, 0.18])), Color(M), 0.15)
			for q in [-1, 1]: s.forma(Svg.reta(_v([q * 0.98, -0.12, q * 1.12, 0.36, q * 0.64, 0.24])), M)
			s.traco(Svg.reta(_v([0, -0.52, 0, 0.96]), false), Color(M), 0.15)
			s.traco(Svg.reta(_v([-0.46, -0.30, 0.46, -0.30]), false), Color(M), 0.13)
			s.traco(Svg.oval(Vector2(0, -0.76), 0.19, 0.19), Color(M), 0.11)
			s.traco(Svg.curva(_v([0.20, -0.66, 0.50, -0.50, 0.30, -0.10, -0.24, 0.10, -0.28, 0.40, 0.18, 0.52, 0.40, 0.76])), Color(X), 0.15); s.traco(Svg.curva(_v([0.20, -0.66, 0.50, -0.50, 0.30, -0.10, -0.24, 0.10, -0.28, 0.40, 0.18, 0.52, 0.40, 0.76])), Color(A), 0.075)
		"chave":
			s.em(o, 1.0, -45.0)
			s.forma(Svg.oval(Vector2(-0.56, 0), 0.46, 0.46), M); s.forma(Svg.oval(Vector2(-0.56, 0), 0.31, 0.31), X)
			s.forma(_poli_estrela(Vector2(-0.56, 0), 0.27, 5, 0.44, -PI * 0.25), A)
			s.forma(Svg.ret(-0.14, -0.085, 1.20, 0.17, 0.03), M)
			s.forma(Svg.ret(0.60, 0.05, 0.13, 0.32, 0.02), M); s.forma(Svg.ret(0.86, 0.05, 0.16, 0.42, 0.02), M); s.forma(Svg.ret(-0.02, -0.14, 0.09, 0.28, 0.02), A)
			s.fecha()
		"lampada":
			for i in 7:
				var a := PI + PI * i / 6.0
				s.traco(Svg.reta(PackedVector2Array([Vector2(0, -0.26) + Vector2.from_angle(a) * 0.76, Vector2(0, -0.26) + Vector2.from_angle(a) * (0.98 if i % 2 else 0.90)]), false), Color(A), 0.075)
			s.forma(Svg.curva(_v([-0.20, 0.50, -0.20, 0.50, -0.30, 0.24, -0.54, -0.04, -0.56, -0.42, -0.30, -0.76, 0, -0.84, 0.30, -0.76, 0.56, -0.42, 0.54, -0.04, 0.30, 0.24, 0.20, 0.50, 0.20, 0.50]), true), M)
			s.forma(_poli_estrela(Vector2(0, -0.26), 0.31, 5, 0.44), X)
			s.traco(Svg.reta(_v([0, 0.02, 0, 0.48]), false), Color(X), 0.04)
			for i in 3: s.forma(Svg.ret(-0.22 + i * 0.03, 0.57 + i * 0.14, 0.44 - i * 0.06, 0.09, 0.04), A if i == 1 else M)
		"ampulheta":
			for q in [-1, 1]:
				s.forma(Svg.ret(-0.70, q * 0.90 - 0.09, 1.40, 0.18, 0.05), M)
				s.forma(Svg.ret(q * 0.56 - 0.035, -0.84, 0.07, 1.68), M)
			s.forma(Svg.curva(_v([-0.44, -0.78, -0.44, -0.78, -0.42, -0.36, -0.06, -0.02, -0.06, 0.02, -0.42, 0.36, -0.44, 0.78, -0.44, 0.78, 0.44, 0.78, 0.44, 0.78, 0.42, 0.36, 0.06, 0.02, 0.06, -0.02, 0.42, -0.36, 0.44, -0.78, 0.44, -0.78]), true), M)
			s.forma(Svg.curva(_v([-0.35, -0.72, -0.35, -0.72, -0.33, -0.38, 0, -0.07, 0.33, -0.38, 0.35, -0.72, 0.35, -0.72]), true), X)
			s.forma(Svg.curva(_v([-0.35, 0.72, -0.35, 0.72, -0.33, 0.38, 0, 0.07, 0.33, 0.38, 0.35, 0.72, 0.35, 0.72]), true), X)
			s.forma(Svg.curva(_v([-0.30, -0.36, -0.30, -0.36, 0.30, -0.36, 0.30, -0.36, 0.0, -0.08]), true), A)
			s.forma(Svg.curva(_v([-0.33, 0.70, -0.33, 0.70, -0.14, 0.46, 0, 0.40, 0.14, 0.46, 0.33, 0.70, 0.33, 0.70]), true), A)
			s.traco(Svg.reta(_v([0, -0.08, 0, 0.44]), false), Color(A), 0.035)
		"bussola":
			_anel(s, o, 1.0, 0.09, M)
			for i in 24:
				var a := TAU * i / 24.0
				s.traco(Svg.reta(PackedVector2Array([Vector2.from_angle(a) * 0.85, Vector2.from_angle(a) * (0.72 if i % 6 == 0 else 0.79)]), false), Color(M if i % 6 == 0 else A), 0.045 if i % 6 == 0 else 0.025)
			s.em(o, 1.0, 32.0)
			s.forma(Svg.reta(_v([0, -0.76, 0.19, 0, -0.19, 0])), M); s.forma(Svg.reta(_v([0, 0.76, 0.19, 0, -0.19, 0])), A)
			s.fecha()
			s.forma(Svg.oval(o, 0.075, 0.075), X)
		"diamante":
			s.forma(Svg.reta(_v([-0.56, -0.70, 0.56, -0.70, 1.02, -0.16, 0, 0.98, -1.02, -0.16])), M)
			s.forma(Svg.reta(_v([-0.34, -0.16, 0.34, -0.16, 0, 0.98])), A)
			for q in [[-1.02, -0.16, 1.02, -0.16], [-0.56, -0.70, -0.34, -0.16], [0.56, -0.70, 0.34, -0.16], [0, -0.70, -0.34, -0.16], [0, -0.70, 0.34, -0.16], [-0.34, -0.16, 0, 0.98], [0.34, -0.16, 0, 0.98]]: s.traco(Svg.reta(_v(q), false), Color(X), 0.035)
		"livro":
			for q in [-1, 1]:
				s.forma(Svg.curva(_v([0, 0.10, 0, 0.10, q * 0.36, -0.10, q * 1.02, -0.04, q * 1.02, -0.04, q * 1.02, 0.78, q * 1.02, 0.78, q * 0.40, 0.72, 0, 0.92, 0, 0.92]), true), M)
				for i in 3: s.traco(Svg.curva(_v([q * 0.16, 0.26 + i * 0.18, q * 0.50, 0.14 + i * 0.18, q * 0.86, 0.14 + i * 0.18])), Color(X), 0.04)
			s.traco(Svg.reta(_v([0, 0.10, 0, 0.92]), false), Color(X), 0.05)
			s.forma(_poli_estrela(Vector2(0, -0.52), 0.40, 5, 0.42), A)
			for q in [-1, 1]:
				s.forma(_poli_estrela(Vector2(q * 0.56, -0.40), 0.14, 4, 0.32), A)
		"pena":
			s.forma(Svg.curva(_v([0.86, -1.02, 0.86, -1.02, 0.92, -0.40, 0.56, 0.16, 0.06, 0.46, -0.34, 0.52, -0.34, 0.52, -0.40, 0.10, -0.12, -0.46, 0.34, -0.84]), true), M)
			s.traco(Svg.curva(_v([0.80, -0.94, 0.26, -0.22, -0.26, 0.42, -0.72, 0.96])), Color(X), 0.05)
			for q in [[0.44, -0.46, 0.78, -0.30], [0.16, -0.10, 0.52, 0.10], [0.28, -0.26, 0.10, -0.60], [-0.04, 0.16, -0.24, -0.16]]: s.traco(Svg.reta(_v(q), false), Color(X), 0.045)
			s.forma(Svg.curva(_v([-0.26, 0.42, -0.26, 0.42, -0.42, 0.56, -0.78, 1.02, -0.78, 1.02, -0.62, 0.92, -0.34, 0.62, -0.18, 0.46]), true), M)
			s.traco(Svg.curva(_v([-0.72, 0.98, -0.30, 0.86, 0.10, 1.02, 0.46, 0.84, 0.92, 0.94])), Color(A), 0.06)
		"arco":
			for i in 3:
				var r := 0.98 - i * 0.24
				var arc := "M%sL%s" % [Svg.pt(Vector2(-r, 0.92)), Svg.pt(Vector2(-r, 0))] + "A%s %s 0 0 1 %s" % [Svg.f(r), Svg.f(r), Svg.pt(Vector2(r, 0))] + "L%s" % Svg.pt(Vector2(r, 0.92))
				s.traco(arc, Color(M if i != 1 else A), 0.13 if i != 1 else 0.08)
			s.forma(_poli_estrela(Vector2(0, 0.10), 0.27, 5, 0.42), A)
			for i in 3: s.forma(Svg.ret(-0.34 + i * 0.04, 0.50 + i * 0.16, 0.68 - i * 0.08, 0.07), M)
			s.forma(Svg.ret(-1.08, 0.94, 2.16, 0.09, 0.02), M)
		"monograma":
			var l: Array = LETRAS[d.letra]
			var t := iniciais(d.nome)
			if t == "": t = "F"
			var q := Letras.tinta(t, l[1], 0.0)
			var k := minf(1.62 / maxf(q.size.x, 0.1), 1.36 / maxf(q.size.y, 0.1))
			s.forma(Letras.caminho(t, l[1], k, Vector2(-q.get_center().x * k, -q.get_center().y * k), 0.0, 0.0), M)


# ---------------------------------------------------------------- a coleção dos cartazes, em três tintas

static var DOS_CARTAZES := _dos_cartazes()


static func _dos_cartazes() -> Dictionary:
	var v := {}
	var daqui := false
	for id in SIMBOLOS:   # a ordem da lista separa os desenhos da casa dos que vêm de Motivos
		if id == "pipoca": daqui = true
		if daqui and Motivos.TODOS.has(id): v[id] = true
	return v


## Motivos pinta com três tons: claro vira a cor principal, meio-tom vira o apoio. O escuro é detalhe quando cai sobre
## outra tinta, e aí vira recorte; solto no fundo (o tronco da palmeira, o cabo do martelo) também vira apoio, para não sumir.
static func _da_colecao(s: Svg, id: String, _k: float) -> void:
	var inteiro := Svg.new()
	Motivos.desenha(inteiro, id, Color.WHITE, Color(0.6, 0.6, 0.6), Color(0.2, 0.2, 0.2))
	var claro := func(c: Color) -> Color: return Color(M) if c.get_luminance() > 0.70 else Color(A)
	var folhas := []
	for q in ["solto", "claro", "recorte"]:
		var v := Svg.new()
		v.defs = inteiro.defs.duplicate()
		for x in inteiro.corpo:
			if x.begins_with("<g") or x.begins_with("</g") or _escuro(x) == (q != "claro"): v.corpo.append(x)
		v.troca({"solto": func(_c: Color) -> Color: return Color(A), "claro": claro, "recorte": func(_c: Color) -> Color: return Color(X)}[q])
		folhas.append(v.imagem(560, 560, Rect2(-0.7, -0.7, 1.4, 1.4)))
	var r := Rect2i(0, 0, 560, 560)
	var im: Image = folhas[0]
	im.blend_rect(folhas[1], r, Vector2i.ZERO)
	im.blend_rect_mask(folhas[2], folhas[1], r, Vector2i.ZERO)
	s.pintura(im, Rect2(-1.204, -1.204, 2.408, 2.408))


## O elemento é pintado com tinta escura? Manchas macias contam como claras.
static func _escuro(x: String) -> bool:
	for k in ["fill=\"#", "stroke=\"#"]:
		var a := x.find(k)
		if a >= 0: return Color(x.substr(a + k.length(), 6)).get_luminance() <= 0.34
	return false
