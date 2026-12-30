class_name Corpo
extends RefCounted
## Corpo inteiro de frente, na proporção da altura, do peso, do sexo e da idade, vestido e em pose.
## Mesma unidade do rosto (meia cabeça). O busto dos cartões é o mesmo desenho com outro enquadramento.

## Braços: [ombro, cotovelo] em graus. 0 pende ao lado do corpo; ombro positivo abre, cotovelo positivo dobra para dentro.
## be e bd são os braços do lado esquerdo e direito de quem olha; pe e pd, as pernas [quadril, joelho].
const POSES := {
	"parado": {"be": [9, 8], "bd": [9, 8], "pe": [3, 0], "pd": [3, 0]},
	"relaxado": {"be": [8, 10], "bd": [20, 50], "pe": [2, 0], "pd": [8, 4], "md": "bolso"},
	"cintura": {"be": [42, 86], "bd": [42, 86], "pe": [5, 0], "pd": [5, 0], "me": "cintura", "md": "cintura"},
	"uma_mao": {"be": [8, 6], "bd": [42, 86], "pe": [1, 0], "pd": [9, 6], "md": "cintura"},
	"heroi": {"be": [27, 18], "bd": [27, 18], "pe": [10, 0], "pd": [10, 0], "punho": true},
	"cruzados": {"be": [13, 101], "bd": [13, 108], "pe": [3, 0], "pd": [6, 0], "me": "reta", "md": "reta", "cruza": true},
	"aceno": {"be": [8, 6], "bd": [128, -34], "pe": [3, 0], "pd": [3, 0], "palma": 1},
	"trofeu": {"be": [8, 8], "bd": [150, -14], "pe": [3, 0], "pd": [3, 0], "punho": true},
	"vitoria": {"be": [148, -12], "bd": [148, -12], "pe": [6, 0], "pd": [6, 0], "punho": true},
	"mostra": {"be": [22, 108], "bd": [22, 108], "pe": [3, 0], "pd": [3, 0]},
	"aponta": {"be": [8, 8], "bd": [82, 4], "pe": [6, 0], "pd": [4, 0], "md": "aponta"},
	"queixo": {"be": [13, 97], "bd": [-6, 150], "pe": [3, 0], "pd": [6, 2], "md": "punho", "queixo": 1},
	"danca": {"be": [118, 60], "bd": [64, -30], "pe": [12, 6], "pd": [2, 0]},
	"abraco": {"be": [54, 60], "bd": [54, 60], "pe": [3, 0], "pd": [3, 0]},
	"corre": {"be": [58, -76], "bd": [34, 96], "pe": [26, 40], "pd": [16, 8], "punho": true},
	"guarda": {"be": [30, 128], "bd": [36, 134], "pe": [14, 4], "pd": [12, 2], "punho": true},
	"soco": {"be": [34, 130], "bd": [86, 6], "pe": [16, 6], "pd": [18, 0], "punho": true},
	"recua": {"be": [46, 112], "bd": [40, 118], "pe": [4, 2], "pd": [14, 10], "palma": 1},
	"sentinela": {"be": [10, 10], "bd": [34, 86], "pe": [8, 0], "pd": [8, 0], "punho": true},
}

## Figurinos: peça do tronco, cores e o resto. c1 principal, c2 segunda, c3 detalhe.
const ROUPAS := {
	"denim": {"t": "couro", "c1": "375b7d", "c2": "272934", "c3": "f8eee1", "perna": "calca", "moda": "jeans", "corte": "reta", "pe": "tenis", "desde": 1992, "nome": "Jaqueta jeans", "desc": "Jeans lavado sobre camiseta de algodão"},
	"varsity": {"t": "moletom", "c1": "872f39", "c2": "314659", "c3": "f7e9d1", "perna": "calca", "moda": "varsity", "corte": "larga", "pe": "tenis", "desde": 1992, "nome": "Universitária", "desc": "Lã bicolor e punhos listrados"},
	"aviao": {"t": "couro", "c1": "4e5b4b", "c2": "332f32", "c3": "f0e1ce", "perna": "calca", "moda": "bomber", "corte": "cargo", "pe": "bota", "desde": 1992, "nome": "Bomber de náilon", "desc": "Náilon acetinado, zíper de metal e bolsos utilitários"},
	"marinheiro": {"t": "camisa", "c1": "e3dbc7", "c2": "314560", "c3": "172738", "perna": "calca", "moda": "listra", "corte": "reta", "pe": "mocassim", "desde": 1992, "nome": "Tricô listrado", "desc": "Malha listrada e jeans reto"},
	"moto": {"t": "couro", "c1": "272931", "c2": "495d76", "c3": "e3e0d9", "perna": "calca", "moda": "biker", "corte": "slim", "pe": "bota", "desde": 1992, "nome": "Jaqueta biker", "desc": "Couro, lapela dupla e zíper diagonal"},
	"linho": {"t": "camisa", "c1": "cda97b", "c2": "f0e4cd", "c3": "fdf8ea", "perna": "calca", "moda": "linho", "corte": "larga", "pe": "mocassim", "desde": 1992, "nome": "Linho aberto", "desc": "Camisa de linho aberta e pantalona"},
	"cetim": {"t": "vestido", "c1": "922c40", "c2": "912941", "c3": "e8bb84", "perna": "longa", "moda": "cetim", "corte": "saia", "pe": "salto", "desde": 1992, "nome": "Vestido de cetim", "desc": "Alças finas e caimento enviesado"},
	"oversized": {"t": "camiseta", "c1": "212931", "c2": "83908e", "c3": "e99866", "perna": "calca", "moda": "box", "corte": "cargo", "pe": "tenis", "desde": 2001, "nome": "Camiseta ampla", "desc": "Malha pesada, estampa gráfica e cargo"},
	"tweed": {"t": "blazer", "c1": "bc827b", "c2": "302831", "c3": "fff3da", "perna": "media", "moda": "tweed", "corte": "plissada", "pe": "bota", "desde": 2001, "nome": "Casaqueto", "desc": "Tweed, botões dourados e saia plissada"},
	"track": {"t": "moletom", "c1": "264e67", "c2": "1a2739", "c3": "f3ab4e", "perna": "calca", "moda": "track", "corte": "jogger", "pe": "corrida", "desde": 2001, "nome": "Corta-vento", "desc": "Recortes esportivos, gola alta e elástico"},
	"canelado": {"t": "camisa", "c1": "32242a", "c2": "bd9777", "c3": "e0c58b", "perna": "calca", "moda": "canelado", "corte": "larga", "pe": "salto", "desde": 2001, "nome": "Gola alta", "desc": "Malha canelada com cinto e calça de cintura alta"},
	"costume": {"t": "blazer", "c1": "b3997c", "c2": "b3997c", "c3": "fff5d7", "perna": "calca", "moda": "alfaiate", "corte": "larga", "pe": "mocassim", "desde": 2001, "nome": "Alfaiataria ampla", "desc": "Blazer amplo com lapelas e calça de pregas"},
	"esporte_fino": {"t": "blazer", "c1": "313b50", "c2": "2c3549", "c3": "f0ebe0", "perna": "calca", "moda": "alfaiate", "corte": "reta", "pe": "tenis", "desde": 2001, "nome": "Blazer e malha", "desc": "Blazer com camiseta lisa e tênis de couro"},
	"urban": {"t": "moletom", "c1": "ad5938", "c2": "2b4358", "c3": "f8ebd6", "perna": "calca", "moda": "capuz", "corte": "larga", "pe": "corrida", "desde": 2001, "nome": "Moletom e jeans", "desc": "Capuz duplo e bolso canguru"},
	"colete_moderno": {"t": "regata", "c1": "eee0ca", "c2": "403c3b", "c3": "a58164", "perna": "calca", "moda": "colete", "corte": "larga", "pe": "mocassim", "desde": 2008, "nome": "Colete de alfaiataria", "desc": "Colete acinturado, recorte em V e pantalona"},
	"seda": {"t": "vestido", "c1": "116963", "c2": "0b5e56", "c3": "edc67a", "perna": "longa", "moda": "ombro", "corte": "saia", "pe": "salto", "desde": 2008, "nome": "Ombro único", "desc": "Vestido longo de seda e drapeado lateral"},
	"workwear": {"t": "camisa", "c1": "8f663d", "c2": "e5d4ac", "c3": "222932", "perna": "calca", "moda": "sarja", "corte": "cargo", "pe": "bota", "desde": 2008, "nome": "Sarja utilitária", "desc": "Sarja pespontada com bolsos e gola contrastante"},
	"malha": {"t": "polo", "c1": "36645d", "c2": "dfccb0", "c3": "e8d8af", "perna": "calca", "moda": "polo", "corte": "reta", "pe": "mocassim", "desde": 2008, "nome": "Polo de tricô", "desc": "Gola aberta, textura canelada e vivo contrastante"},
	"cropped": {"t": "couro", "c1": "7695ad", "c2": "313d57", "c3": "f1e5d8", "perna": "media", "moda": "jeans", "corte": "plissada", "pe": "tenis", "desde": 2008, "nome": "Jaqueta curta", "desc": "Jaqueta curta em denim e saia midi"},
	"metal": {"t": "vestido", "c1": "9a8c86", "c2": "aaa099", "c3": "f8e6ba", "perna": "longa", "moda": "ombro", "corte": "saia", "pe": "salto", "desde": 2008, "nome": "Gala metalizada", "desc": "Lamê de um ombro só e saia longa"},
	"tenista": {"t": "polo", "c1": "f4eadb", "c2": "41504a", "c3": "ab5141", "perna": "media", "moda": "polo", "corte": "curta", "pe": "tenis", "desde": 1992, "nome": "Saia de pregas", "desc": "Polo de friso duplo e saia curta de pregas"},
	"saia_midi": {"t": "camisa", "c1": "3a3533", "c2": "9e624c", "c3": "c2995f", "perna": "media", "moda": "canelado", "corte": "plissada", "pe": "bota", "desde": 1992, "nome": "Saia midi", "desc": "Gola alta, cinto e saia terracota"},
	"saia_lapis": {"t": "blazer", "c1": "eee8d9", "c2": "272637", "c3": "c1966f", "perna": "media", "moda": "tweed", "corte": "lapis", "pe": "salto", "desde": 1992, "nome": "Saia lápis", "desc": "Casaqueto de gola redonda e saia ajustada"},
	"vestido_curto": {"t": "vestido", "c1": "314361", "c2": "314361", "c3": "e3bb79", "perna": "media", "moda": "cetim", "corte": "vest_curto", "pe": "salto", "desde": 1992, "nome": "Vestido curto", "desc": "Alças de cetim e barra acima do joelho"},
	"vestido_midi": {"t": "vestido", "c1": "bc5f37", "c2": "bc5f37", "c3": "d6b67e", "perna": "media", "moda": "ombro", "corte": "vest_midi", "pe": "mocassim", "desde": 1992, "nome": "Vestido midi", "desc": "Drapeado de um ombro só em seda"},
	"shorts": {"t": "camiseta", "c1": "f0dfc6", "c2": "496785", "c3": "ac5231", "perna": "short", "moda": "box", "corte": "short", "pe": "tenis", "desde": 1992, "nome": "Short jeans", "desc": "Camiseta estampada, jeans com barra virada e tênis"},
	"short_alfaiataria": {"t": "regata", "c1": "e8d1b1", "c2": "a98e6c", "c3": "bb9363", "perna": "short", "moda": "colete", "corte": "short", "pe": "mocassim", "desde": 2001, "nome": "Short de alfaiataria", "desc": "Conjunto de colete e short com pregas"},
	"bermuda": {"t": "camisa", "c1": "658d96", "c2": "dbc396", "c3": "fbf6e5", "perna": "short", "moda": "linho", "corte": "bermuda", "pe": "tenis", "desde": 1992, "nome": "Bermuda de sarja", "desc": "Camisa solta, camiseta branca e bermuda"},
	"corrida": {"t": "moletom", "c1": "783643", "c2": "191f2c", "c3": "e9d2af", "perna": "short", "moda": "track", "corte": "short", "pe": "corrida", "desde": 2001, "nome": "Short esportivo", "desc": "Corta-vento e short leve para corrida"},
	"terno_moderno": {"t": "terno", "c1": "282e3c", "c2": "282e3c", "c3": "963548", "perna": "calca", "moda": "terno", "corte": "slim", "pe": "mocassim", "desde": 1992, "nome": "Terno slim", "desc": "Dois botões, camisa branca e gravata de seda"},
	"terno_cruzado": {"t": "terno", "c1": "726e68", "c2": "726e68", "c3": "234353", "perna": "calca", "moda": "duplo", "corte": "larga", "pe": "mocassim", "desde": 1992, "nome": "Terno transpassado", "desc": "Abotoamento duplo, pregas e lapela em ponta"},
	"terno_festa": {"t": "smoking", "c1": "18191e", "c2": "1e1d22", "c3": "15131d", "perna": "calca", "moda": "smoking", "corte": "reta", "pe": "mocassim", "desde": 1992, "nome": "Terno de gala", "desc": "Lapela acetinada, borboleta e camisa de pregas"},
	"camiseta": {"t": "camiseta", "c1": "e9e6e0", "perna": "calca", "c2": "3a4d66"},
	"polo": {"t": "polo", "c1": "35684f", "perna": "calca", "c2": "c9b48a"},
	"camisa": {"t": "camisa", "c1": "dfe8ee", "perna": "calca", "c2": "2b3038"},
	"xadrez": {"t": "camisa", "c1": "a83a32", "estampa": "xadrez", "perna": "calca", "c2": "35486b"},
	"moletom": {"t": "moletom", "c1": "6b7480", "perna": "calca", "c2": "2d333b"},
	"terno": {"t": "terno", "c1": "2a3140", "c2": "2a3140", "c3": "8c2230", "perna": "calca"},
	"terno_cinza": {"t": "terno", "c1": "6c737b", "c2": "6c737b", "c3": "24405e", "perna": "calca"},
	"terno_risca": {"t": "terno", "c1": "25262b", "c2": "25262b", "c3": "b08a3c", "estampa": "risca", "perna": "calca"},
	"smoking": {"t": "smoking", "c1": "15161a", "c2": "15161a", "perna": "calca"},
	"smoking_branco": {"t": "smoking", "c1": "ece7da", "c2": "15161a", "perna": "calca"},
	"blazer": {"t": "blazer", "c1": "7a2f3f", "c2": "1f2126", "c3": "f0ebe2", "perna": "calca"},
	"couro": {"t": "couro", "c1": "221e1d", "c2": "39465a", "c3": "e6e2da", "perna": "calca"},
	"sobretudo": {"t": "sobretudo", "c1": "a98f66", "c2": "3b3a3c", "c3": "e6e2da", "perna": "calca"},
	"colete": {"t": "colete", "c1": "4a3626", "c2": "3b322b", "c3": "e9e2d2", "perna": "calca"},
	"regata": {"t": "regata", "c1": "d8d4cc", "perna": "calca", "c2": "4b5443"},
	"gala": {"t": "gala", "c1": "8f1230", "decote": "coracao", "perna": "longa"},
	"gala_preto": {"t": "gala", "c1": "17171c", "decote": "alta", "perna": "longa", "brilho": 1.0},
	"gala_ouro": {"t": "gala", "c1": "c59b45", "decote": "ombro", "perna": "longa", "brilho": 1.0},
	"gala_azul": {"t": "gala", "c1": "28508c", "decote": "v", "perna": "longa"},
	"gala_prata": {"t": "gala", "c1": "b9c2cb", "decote": "coracao", "perna": "longa", "brilho": 1.0},
	"vestido": {"t": "vestido", "c1": "c4574a", "decote": "u", "perna": "media"},
	"vestido_flor": {"t": "vestido", "c1": "e8d9b8", "decote": "u", "perna": "media", "estampa": "flor"},
	"melindrosa": {"t": "vestido", "c1": "2f2a3c", "decote": "v", "perna": "franja", "brilho": 0.8},
	"epoca_f": {"t": "epoca", "c1": "6f7f6a", "c2": "e8dcc0", "decote": "quadrado", "perna": "armada"},
	"epoca_m": {"t": "sobretudo", "c1": "3f4a5c", "c2": "2a2724", "c3": "f0eadc", "lenco": true, "perna": "calca"},
	"cowboy": {"t": "colete", "c1": "6b4527", "c2": "3f4d63", "c3": "c9b48a", "bandana": "a3302a", "perna": "calca", "cinto": true},
	"cangaceiro": {"t": "camisa", "c1": "a98d5c", "c2": "8d7449", "bandana": "b8402f", "cruz": true, "perna": "calca", "cinto": true},
	"soldado": {"t": "farda", "c1": "566045", "c2": "566045", "perna": "calca", "cinto": true},
	"oficial": {"t": "farda", "c1": "24344f", "c2": "24344f", "c3": "d9b24c", "perna": "calca", "cinto": true},
	"policial": {"t": "farda", "c1": "1f2a3d", "c2": "1b2433", "c3": "cfd6dd", "perna": "calca", "cinto": true},
	"armadura": {"t": "armadura", "c1": "9aa4ae", "c2": "5a4a3c", "c3": "7d1f28", "perna": "calca", "capa": "7d1f28"},
	"heroi": {"t": "heroi", "c1": "21458f", "c2": "21458f", "c3": "d8a52c", "perna": "justa", "capa": "b0202c"},
	"heroina": {"t": "heroi", "c1": "7a1f4d", "c2": "2a2233", "c3": "e5c04e", "perna": "justa"},
	"espacial": {"t": "espacial", "c1": "dfe3e6", "c2": "dfe3e6", "c3": "d2691e", "perna": "calca"},
	"tatico": {"t": "tatico", "c1": "2c3136", "c2": "24282c", "perna": "calca", "cinto": true},
	"quimono": {"t": "quimono", "c1": "3b4a78", "c2": "c0392f", "estampa": "flor", "perna": "longa"},
	"hanbok": {"t": "quimono", "c1": "e9a8b5", "c2": "b0304a", "perna": "armada", "saia": "3f7f8c"},
	"hanbok_m": {"t": "quimono", "c1": "4d6f91", "c2": "e6e0d2", "perna": "calca"},
	"sari": {"t": "sari", "c1": "c2325a", "c2": "e2a52f", "perna": "longa"},
	"sherwani": {"t": "farda", "c1": "8f2438", "c2": "e9dfc8", "c3": "e2b64c", "perna": "calca", "longo": true},
	"toga": {"t": "toga", "c1": "ece6d8", "c2": "8c2230", "perna": "longa"},
	"tunica": {"t": "tunica", "c1": "8a7550", "c2": "5b4630", "perna": "calca", "cinto": true},
	"manto": {"t": "tunica", "c1": "3f3752", "c2": "8d7db0", "perna": "longa", "capa": "2b2540"},
	"rei": {"t": "tunica", "c1": "7a1626", "c2": "e2b64c", "perna": "calca", "capa": "8c1c2c", "arminho": true},
	"medico": {"t": "jaleco", "c1": "f1f3f4", "c2": "3b4654", "c3": "6fa3b5", "perna": "calca"},
	"esporte": {"t": "esporte", "c1": "f2c230", "c2": "23508f", "c3": "1f7a45", "perna": "short"},
	"detetive": {"t": "sobretudo", "c1": "6d6456", "c2": "2f2c2b", "c3": "d9d5cb", "perna": "calca"},
	"chef": {"t": "farda", "c1": "f1efe9", "c2": "2b2d31", "c3": "d0ccc2", "perna": "calca"},
	"executiva": {"t": "blazer", "c1": "2d3a4f", "c2": "2d3a4f", "c3": "efe9df", "perna": "lapis"},
}

const DESCE := 0.27  ## quanto a cabeça encaixa no pescoço

var s: Svg
var p: Dictionary
var r: Rosto
var cab: Cabelo
var pose: Dictionary
var ro: Dictionary
var tot := 15.0
var alt := 13.0
var fem := 0.0
var gord := 0.0
var pende := 0.0
var ombros := 0.0
var mus := 0.0
var so := 1.9
var ch := 1.4
var ci := 1.2
var qu := 1.3
var pc := 0.4
var luz := -1.0
var braco := 0.34         ## meia largura do braço
var quadril_x := 0.0      ## o peso numa perna só empurra o quadril para o lado
var ombro_cai := 0.0      ## e o ombro desse lado desce
var vista := Rect2(-3.6, -2.0, 7.2, 19.0)
## Braço, mão e perna recebem a mesma exposição que a luz da cena dá ao rosto e ao colo.
const EXPOE := {"drama": [0.84, 0.74, 0.68], "noite": [0.62, 0.68, 0.86], "terror": [0.6, 0.66, 0.58], "quente": [0.97, 0.87, 0.76]}
var pele := Color.WHITE
var malha_corpo := 26.0   ## pontos por unidade no mapa de alturas do corpo
var c1: Color
var c2: Color
var c3: Color


func _init(folha: Svg, ficha: Dictionary, op := {}) -> void:
	s = folha
	r = Rosto.new(s, ficha, op)
	p = r.p
	cab = Cabelo.new(r, op.get("cabelo", ""))
	luz = r.luz
	pende = op.get("pende", 0.0)
	ombros = op.get("ombros", 0.0)
	var ps = op.get("pose", "parado")
	pose = POSES.get(ps, POSES.parado) if ps is String else ps
	var rp = op.get("roupa", "terno" if p.fem < 0.5 else "vestido")
	if float(p.idade) < 18.0: rp = Moda.jovem(rp if rp is String else "", p.fem_rosto > 0.5, int(p.semente))
	ro = Moda.modelo(rp) if rp is String else rp.duplicate()
	if rp is String and str(p.get("traje", {}).get("de", "")) == rp.get_slice("~", 0): ro.merge(p.traje, true)   # cores e calçado escolhidos por quem fundou o estúdio
	ro.merge(op.get("cores", {}), true)
	c1 = Color(ro.get("c1", "888888")); c2 = Color(ro.get("c2", "333333")); c3 = Color(ro.get("c3", "e8e2d6"))
	fem = p.fem; gord = Fisico.gordura(p); mus = p.musculo
	malha_corpo = op.get("malha_corpo", 26.0)
	var e: Array = EXPOE.get(r.cena, [1.0, 1.0, 1.0])
	pele = Color(r.pele.r * e[0], r.pele.g * e[1], r.pele.b * e[2])
	vista = op.get("vista", vista)
	tot = float(p.altura) / cm()
	alt = tot - 2.0
	so = lerpf(1.88, 1.6, fem) * (1.0 + 0.06 * gord) + 0.14 * mus
	ch = lerpf(1.46, 1.24, fem) * (1.0 + 0.2 * gord + 0.07 * mus)
	ci = lerpf(1.2, 0.96, fem) * (1.0 + 0.42 * gord)
	qu = lerpf(1.24, 1.4, fem) * (1.0 + 0.24 * gord)
	pc = lerpf(0.47, 0.36, fem) * (1.0 + 0.14 * gord + 0.18 * mus)
	if p.has("crianca"):   # ombro, peito e quadril de quem ainda cresce, sem diferença entre menino e menina
		var k: float = p.crianca
		so = lerpf(so, 1.36, k); ch = lerpf(ch, 1.06, k); ci = lerpf(ci, 1.02, k); qu = lerpf(minf(qu, 1.24), 1.04, k); pc = lerpf(pc, 0.29, k)
	ci *= 1.0 + 0.1 * p.meia_idade * (1.0 - 0.45 * fem)
	so *= 1.0 - 0.06 * p.idoso
	ch *= 1.0 - 0.04 * p.idoso
	var forma: Vector3 = p.get("compleicao", Vector3.ZERO)
	so *= 1.0 + 0.105 * forma.x
	ch *= 1.0 + 0.065 * forma.x + 0.035 * forma.y
	ci *= 1.0 + 0.10 * forma.y
	qu *= 1.0 + 0.095 * forma.z
	pc *= 1.0 + 0.08 * forma.x
	if p.has("busto"):
		so *= 1.0 + 0.11*float(p.dorso) + 0.067*mus
		ch *= 1.0 + 0.154*float(p.busto) + 0.046*mus
		ci *= 1.0 + 0.116*float(p.cintura)
		qu *= 1.0 + 0.164*float(p.quadril)
		so = maxf(so,ch+0.136)
		ci = clampf(ci,0.70,so)
		qu = clampf(qu,0.99,2.25) + 0.045 * forma.y


## Como a pessoa se apoia. Sem pose de ação, o peso fica numa perna: o quadril sai para esse lado e o ombro do mesmo lado desce.
func _postura() -> void:
	braco = lerpf(0.36, 0.272, fem) * (1.0 - 0.14 * p.idoso) * (1.0 - 0.14 * p.get("crianca", 0.0)) * (1.0 + 0.3 * gord + 0.35 * mus)
	var lado := 1.0 if int(p.semente) % 2 else -1.0
	var e := float(pose.get("pe", [3, 0])[0])
	var d := float(pose.get("pd", [3, 0])[0])
	if absf(e - d) >= 2.0: lado = 1.0 if e > d else -1.0      # quem abre menos a perna segura o peso
	var peso: float = pose.get("apoio", 0.0 if maxf(e, d) > 9.0 or pose.get("punho", false) else 1.0)
	quadril_x = lado * peso * lerpf(0.13, 0.19, fem)
	ombro_cai = lado * peso * 0.022


## Quantas unidades abaixo dos olhos ficam as solas de quem tem esta altura.
static func solas(altura: float) -> float:
	return altura / ((22.6 + (altura - 170.0) * 0.035) * 0.5) - 1.0


## Quanto a cabeça encaixa no pescoço: com a coluna curvada ela desce entre os ombros; na criança o pescoço é curto.
func desce() -> float:
	return DESCE + 0.24 * p.idoso + 0.26 * p.get("crianca", 0.0)


## Centímetros por unidade de desenho.
func cm() -> float:
	return (22.6 + (float(p.altura) - 170.0) * 0.035) * 0.5


func y(k: float) -> float:
	return 1.0 + alt * k


func desenha() -> void:
	_tras()
	if not r.fino:
		_pernas()
		_pescoco()
		_tronco()
		_cabeca()
		_bracos()
		return
	_postura()
	_liga()
	Membros.pernas(self)
	_meio(false)
	_reserva(0)
	_so_cabeca()
	_camada_bracos()
	_ilumina()


var _donos := []          ## [nome, começo no desenho, camada, começo nos contornos]
var separa := false
var separa_pernas := false


## Daqui em diante o que for desenhado pertence a esta parte móvel.
func dono(nome: String) -> void:
	if nome.begins_with("perna") and not separa_pernas: return
	if separa: _donos.append([nome, s.corpo.size(), s.molde.k if s.molde else 0, s.molde.c().contornos.size() if s.molde else 0])


## O corpo posado, sem a cabeça, em folhas que se movem: tras, perna_e, perna_d, corpo, braco_e e braco_d.
## O volume, a luz e as sombras são calculados uma vez só, com tudo no lugar, e cada folha leva o pedaço dela.
func partes(com_pernas: bool, tinge: Callable) -> Dictionary:
	separa = true
	separa_pernas = com_pernas
	dono("tras")
	_tras()
	_postura()
	_liga()
	dono("corpo")
	Membros.pernas(self)
	dono("corpo")
	_meio(false)
	_camada_bracos()
	s.corpo.resize(_vagas[1])
	var m := s.molde
	s.molde = null
	_donos.append(["fim", s.corpo.size(), 0, 0])
	var area := m.limites.grow(0.12).intersection(vista)
	m.claro = smoothstep(0.55, 0.92, c1.get_luminance())
	var luzes := m.ilumina(area, malha_corpo, luz, r.pele)
	var cont := {}
	var trechos := {}
	for i in _donos.size() - 1:
		var d: Array = _donos[i]
		if not trechos.has(d[0]):
			trechos[d[0]] = []
			cont[d[0]] = PackedStringArray()
		trechos[d[0]].append([d[1], _donos[i + 1][1]])
		if i == 0: continue
		var lista: PackedStringArray = m.camadas[d[2]].contornos
		var ate: int = _donos[i + 1][3] if _donos[i + 1][0] != "fim" and _donos[i + 1][2] == d[2] else lista.size()
		cont[d[0]].append_array(lista.slice(d[3], ate))
	for nome in trechos:
		var luz_: Image = luzes[1 if nome.begins_with("braco") else 0]
		if nome == "tras" or luz_ == null or cont[nome].is_empty(): continue
		var i := s.corpo.size()
		s.recorta("".join(cont[nome]))
		s.pintura(luz_, area)
		s.fecha()
		trechos[nome].append([i, s.corpo.size()])
	s.troca(tinge)
	var folhas := {}
	for nome in trechos:
		var f := Svg.new()
		f.defs = s.defs
		f.fotos = s.fotos
		f._tam = s._tam
		for v in trechos[nome]: f.corpo.append_array(s.corpo.slice(v[0], v[1]))
		if f.corpo.size() and "<path" in "".join(f.corpo): folhas[nome] = f
	return folhas


## Quem carrega um objeto de cena desenha aqui, por baixo dos dedos.
func segura(_p: Vector2, _dir_: Vector2, _l: float) -> bool: return false


## Pescoço e tronco, com a inclinação do quadril.
func _meio(so_tronco: bool) -> void:
	var k := quadril_x / (y(0.4) - 1.3)
	s.matriz(Transform2D(Vector2(1, ombro_cai), Vector2(k, 1), Vector2(-k * 1.3, 0)))
	if not so_tronco: _pescoco()
	_tronco()
	if not so_tronco: Marcas.colo(self)
	s.fecha()


func _liga() -> void:
	s.molde = Molde.new()
	_vagas.clear()


func _so_cabeca() -> void:
	var m := s.molde
	s.molde = null
	_cabeca()
	s.molde = m


func _camada_bracos() -> void:
	s.molde.k = 1
	Membros.bracos(self)
	_reserva(1)


var _vagas := {}


## Guarda o lugar da luz desta camada: ela só pode ser feita quando o corpo inteiro já foi desenhado.
func _reserva(n: int) -> void:
	_vagas[n] = s.corpo.size()
	for i in 3: s.corpo.append("")


func _ilumina() -> void:
	var m := s.molde
	s.molde = null
	if not m.limites.has_area(): return
	var area := m.limites.grow(0.12).intersection(vista)
	if not area.has_area(): return
	m.claro = smoothstep(0.55, 0.92, c1.get_luminance())
	var luzes := m.ilumina(area, malha_corpo, luz, r.pele)
	for n in _vagas:
		if luzes[n] == null: continue
		var i := s.corpo.size()
		s.recorta("".join(m.camadas[n].contornos))
		s.pintura(luzes[n], area)
		s.fecha()
		for k in 3: s.corpo[_vagas[n] + k] = s.corpo[i + k]
		s.corpo.resize(i)


func material_do_pano() -> Color:
	if ro.t == "couro" and ro.get("moda", "") in ["", "biker"]: return Molde.COURO
	if ro.get("moda", "") in ["cetim", "ombro", "bomber"] or ro.t in ["gala", "sari"]: return Molde.CETIM
	if ro.t == "armadura": return Molde.METAL
	return Molde.PANO


func material_da_calca() -> Color:
	return Molde.CETIM if ro.t == "heroi" else Molde.PANO


## Só da cintura para cima, com o braço atrás da borda do quadro: cartões e cartazes.
func busto() -> void:
	_tras()
	if r.fino:
		_postura()
		quadril_x *= 0.4
		_liga()
		if ombros != 0.0:
			s.em(Vector2(0, 1.06), 1.0, ombros)
			s.em(Vector2(0, -1.06))
		_meio(false)
		if ombros != 0.0: s.fecha(2)
		_reserva(0)
		if ombros != 0.0:
			s.em(Vector2(0, 1.06), 1.0, ombros)
			s.em(Vector2(0, -1.06))
		s.molde.k = 1
		Membros.bracos(self)
		if ombros != 0.0: s.fecha(2)
		_reserva(1)
		_so_cabeca()
		_ilumina()
		return
	if ombros != 0.0:
		s.em(Vector2(0, 1.06), 1.0, ombros)
		s.em(Vector2(0, -1.06))
	_pescoco()
	_bracos()
	_tronco()
	if r.fino: Marcas.colo(self)
	if ombros != 0.0: s.fecha(2)
	_cabeca()


var no_cabelo := 0      ## onde o rosto acaba e o cabelo começa, na folha da cabeça


func _cabeca() -> void:
	s.em(Vector2(deg_to_rad(pende) * 0.72, desce()), 1.0, pende)
	r.desenha()
	no_cabelo = s.corpo.size()
	cab.sombra()
	cab.frente()
	cab.oculos()
	cab.chapeu()
	if r.fino: Marcas.cabeca(r)
	s.fecha()


## A mesma cabeça com outra expressão: o cabelo, os óculos e o chapéu vêm prontos da folha de base, já nas cores dela.
func rosto_novo(base: Svg, corte: int, tinge: Callable) -> void:
	s.n = base.n + 1
	s.fotos = base.fotos.duplicate()
	s._tam = base._tam.duplicate()
	s.em(Vector2(deg_to_rad(pende) * 0.72, desce()), 1.0, pende)
	r.desenha()
	s.fecha()
	s.troca(tinge)
	s.defs.append_array(base.defs)
	s.corpo.append(base.corpo[0])
	s.corpo.append_array(base.corpo.slice(corte))


func _tras() -> void:
	if ro.has("capa"):
		_capa_tras()
	s.em(Vector2(deg_to_rad(pende) * 0.72, desce()), 1.0, pende)
	cab.tras()
	s.fecha()


func esc(c: Color, k: float, a := 1.0) -> Color:
	return Color(c.r * (1 - k), c.g * (1 - k), c.b * (1 - k * 0.92), a)


func cla(c: Color, k: float, a := 1.0) -> Color:
	return Color(c.lerp(Color(1, 0.98, 0.93), k), a)


func _pano(c: Color, x: float) -> String:
	if s.molde: return Svg.hexa(Membros.tinta(c))      # a luz vem do molde
	var k := lerpf(1.0, 0.55, c.get_luminance())
	return s.linear(Vector2(x * luz, 0), Vector2(-x * luz, 0.6), [[0.0, cla(c, 0.13)], [0.35, c], [0.75, esc(c, 0.24 * k)], [1.0, esc(c, 0.42 * k)]])


## Meia largura do pescoço e do colo em cada altura.
func _meio_colo(yy: float) -> float:
	var pc2 := pc * 1.12
	var t := [[0.3, pc], [1.1, pc], [1.42, pc2], [1.6, pc2 + 0.24], [1.72, pc2 + 0.5], [1.95, so - 0.2], [2.6, maxf(ch, so - 0.3)], [3.5, ch]]
	for i in t.size() - 1:
		if yy <= t[i + 1][0]: return lerpf(t[i][1], t[i + 1][1], clampf((yy - t[i][0]) / (t[i + 1][0] - t[i][0]), 0.0, 1.0))
	return ch


const COLO := Rect2(-2.2, 0.4, 4.4, 3.1)
var _colo: Image


## Pescoço, clavículas e colo esculpidos e iluminados como o rosto, com a sombra do queixo.
func _pinta_colo() -> void:
	if _colo == null:
		var w := 132 if malha_corpo > 24.0 else (100 if malha_corpo > 15.0 else 72)      # miniatura não precisa de tanta pele
		var h := roundi(w * 93.0 / 132.0)
		var passo := COLO.size.x / w
		var zs := PackedFloat32Array(); zs.resize(w * h)
		var al := PackedFloat32Array(); al.resize(w * h * 3)
		var br := PackedFloat32Array(); br.resize(w * h)
		var a0 := PackedInt32Array(); a0.resize(h)
		var a1 := PackedInt32Array(); a1.resize(h)
		var masc := 1.0 - fem
		var magro := clampf(0.45 - gord, 0.1, 1.0)
		var sang := Color(0.8, 0.36, 0.28).lerp(r.sombra(0.4), 0.3 + 0.6 * float(p.pele))
		for j in h:
			var yy := COLO.position.y + (j + 0.5) * passo
			var m := _meio_colo(yy)
			var sx := r.sy * 0.18 * (1.0 - smoothstep(1.0, 1.7, yy))
			a0[j] = int((-m + sx - COLO.position.x) / passo) + 1
			a1[j] = int((m + sx - COLO.position.x) / passo) - 1
			var fundo := lerpf(pc * 0.95, 0.42, smoothstep(1.25, 1.95, yy))
			for i in w:
				var x := COLO.position.x + (i + 0.5) * passo - sx
				var q := minf(absf(x) / m, 1.0)
				var ax := absf(x)
				var z := fundo * sqrt(maxf(0.0, 1.0 - pow(q, 2.6)))
				if yy < 1.95:
					# Esternocleidomastóideo: da orelha ao meio das clavículas.
					var t := clampf((yy - 0.6) / 1.2, 0.0, 1.0)
					var mx := lerpf(pc * 0.86, 0.1, t)
					z += (0.05 + 0.02 * p.velho) * magro * exp(-pow((ax - mx) / 0.085, 2.0)) * (1.0 - smoothstep(1.72, 1.9, yy))
					z += 0.045 * masc * Relevo._g(ax, yy, 0.0, 1.12, 0.1, 0.12)                      # pomo de adão
				var cl := 1.86 - 0.12 * smoothstep(0.1, 0.9, ax) + 0.05 * smoothstep(0.9, 1.4, ax)   # clavícula
				z += 0.07 * magro * exp(-pow((yy - cl) / 0.055, 2.0)) * smoothstep(0.1, 0.2, ax) * (1.0 - smoothstep(so - 0.7, so - 0.35, ax))
				z -= 0.06 * magro * Relevo._g(ax, yy, 0.62, 1.7, 0.3, 0.1)
				z -= 0.05 * magro * Relevo._g(ax, yy, 0.0, 1.83, 0.09, 0.09)
				z += (0.03 + 0.05 * mus) * masc * Relevo._g(ax, yy, 0.75, 2.7, 0.55, 0.5)
				if fem > 0.5: z += 0.14 * Relevo._g(ax, yy, 0.62, 3.05, 0.42, 0.55)
				var k := j * w + i
				zs[k] = z
				# Sombra do queixo, macia, caindo para o lado oposto à luz.
				var sb := 0.62 * exp(-pow(maxf(yy - 0.98 - 0.16 * gord, 0.0) / 0.3, 2.0)) * (1.0 - 0.3 * smoothstep(0.0, pc, x * luz))
				sb = maxf(sb, 0.3 * exp(-pow((yy - 1.2) / 0.5, 2.0)) * smoothstep(-pc * 0.4, pc, -x * luz) * (1.0 - smoothstep(1.4, 1.8, yy)))
				var c := r.pele.lerp(sang, 0.1 + 0.08 * Relevo._g(ax, yy, 0.0, 1.9, 0.6, 0.35))
				c = Fisico.sombra(c, sb * 1.35)
				al[k * 3] = c.r; al[k * 3 + 1] = c.g; al[k * 3 + 2] = c.b
				br[k] = 0.45 * (1.0 - sb)
		_colo = Relevo.ilumina(Relevo._alisa(zs, w, h), w, h, passo, al, br, a0, a1, r.cena, luz, clampf(1.0 - r.pele.get_luminance() * 1.25, 0.0, 1.0))
		if w < 132: _colo.resize(528, 372, Image.INTERPOLATE_CUBIC)
		_colo.blend_rect(Relevo.poros(), Rect2i(0, 0, 448, 372), Vector2i(0, 0))
		_colo.blend_rect(Relevo.poros(), Rect2i(0, 0, 80, 372), Vector2i(448, 0))
	s.pintura(_colo, COLO)


## Pele à mostra num decote: o mesmo colo pintado aparece pelo recorte.
func _mostra_pele(d: String, cor: Color) -> void:
	if not r.fino:
		s.pinta(d, cor)
		return
	if s.molde:      # a abertura desce até a pele
		var antes := s.molde.material
		s.molde.material = Molde.PRONTO
		s.pinta(d, cor)
		s.molde.c().alt.pinta(d, Color.BLACK)
		s.molde.material = antes
	s.recorta(d)
	_pinta_colo()
	s.fecha()


## Vincos do pano por cima da cor.
func _vincos(tipo: String, area: Rect2, alfa := 1.0) -> void:
	if s.molde: return
	s.pintura(Tecido.dobras(tipo, luz), area, alfa)


func _pescoco() -> void:
	var pc2 := pc * 1.12
	var sx := r.sy * 0.18
	var d := Svg.curva(PackedVector2Array([Vector2(-pc + sx, 0.45), Vector2(-pc + sx * 0.6, 1.1), Vector2(-pc2, 1.42), Vector2(-pc2 - 0.5, 1.72), Vector2(-so + 0.2, 1.95), Vector2(-ch * (0.9 if s.molde else 1.0), 2.6), Vector2(-ch * 0.8, 3.4),
		Vector2(ch * 0.8, 3.4), Vector2(ch * (0.9 if s.molde else 1.0), 2.6), Vector2(so - 0.2, 1.95), Vector2(pc2 + 0.5, 1.72), Vector2(pc2, 1.42), Vector2(pc + sx * 0.6, 1.1), Vector2(pc + sx, 0.45)]), true)
	if s.molde:
		s.molde.material = Molde.PRONTO
		s.molde.parte(d, 0.5, 0.02)
	s.forma(d, s.linear(Vector2(-so * -luz * -1, 1.5), Vector2(so * -luz, 1.7), [[0.0, r.claro(0.06)], [0.4, r.pele], [1.0, r.sombra(0.5)]]))
	s.recorta(d)
	if r.fino:
		_pinta_colo()
		if p.velho > 0.5:
			for i in 2:
				s.suave(Svg.curva(PackedVector2Array([Vector2(-pc * 0.7, 1.12 + i * 0.16), Vector2(0, 1.18 + i * 0.17), Vector2(pc * 0.7, 1.12 + i * 0.16)])), r.sombra(0.95, 0.25), 0.025, 3)
		if gord > 0.4: s.borrao(Vector2(sx * 1.6, 1.12), 0.5 + 0.1 * gord, 0.16, r.sombra(0.8, 0.4))
		Marcas.pescoco(self)
		s.fecha()
		return
	s.borrao(Vector2(sx * 2 - luz * 0.05, 0.98), pc * 1.9, 0.62, r.sombra(1.0, 0.85))
	s.borrao(Vector2(-luz * 0.3, 1.2), pc * 0.8, 0.6, r.sombra(0.95, 0.3))
	for l in [-1.0, 1.0]:  # esternoclido e clavícula
		s.traco(Svg.curva(PackedVector2Array([Vector2(l * pc * 0.75 + sx, 0.95), Vector2(l * pc * 0.5, 1.4), Vector2(l * 0.11, 1.76)])), r.sombra(0.8, 0.22 + 0.25 * p.velho), 0.05)
		s.traco(Svg.curva(PackedVector2Array([Vector2(l * 0.16, 1.82), Vector2(l * 0.7, 1.75), Vector2(l * (so - 0.5), 1.74)])), r.sombra(0.8, 0.32), 0.045)
	if p.velho > 0.5:
		for i in 2:
			s.traco(Svg.curva(PackedVector2Array([Vector2(-pc * 0.7, 1.12 + i * 0.16), Vector2(0, 1.18 + i * 0.17), Vector2(pc * 0.7, 1.12 + i * 0.16)])), r.sombra(0.95, 0.3), 0.025)
	if gord > 0.4:
		s.fecha()
		s.forma(Svg.oval(Vector2(sx * 1.6, 0.93), 0.44 + 0.1 * gord, 0.2 + 0.09 * gord), s.linear(Vector2(0, 0.8), Vector2(0, 1.2), [[0.0, r.sombra(0.6)], [0.7, r.sombra(0.12)], [1.0, r.sombra(0.4)]]))
		return
	s.fecha()


## Metade direita do contorno do tronco, do pescoço à barra. Folga alarga; barra é a fração da altura.
func _lado(folga: float, barra: float, gola := 0.12, ombro := 0.0) -> PackedVector2Array:
	var x := PackedVector2Array([Vector2(pc + gola, 1.36), Vector2(pc + 0.42 + gola, 1.6), Vector2(so - 0.22 + ombro, 1.8 - ombro * 0.3), Vector2(so + ombro, 2.12)])
	x.append(Vector2(ch + folga + 0.06, y(0.135)))
	x.append(Vector2(lerpf(ch, ci, 0.42) + folga + 0.05 * fem, y(0.2)))
	x.append(Vector2(ci + folga, y(0.285)))
	if barra > 0.33:
		x.append(Vector2(lerpf(ci, qu, 0.75) + folga, y(0.35)))
	if barra > 0.4:
		x.append(Vector2(qu + folga, y(0.4)))
	if barra > 0.405:
		x.append(Vector2(qu + folga * 1.4 + (barra - 0.4) * 1.2, y(barra)))
	return x


func _corpo_de(lado: PackedVector2Array, gola_y := 1.5) -> String:
	var pts := lado.duplicate()
	var fim := lado[-1]
	pts.append(Vector2(fim.x * 0.5, fim.y + 0.1))
	for i in range(lado.size() - 1, -1, -1):
		pts.append(Vector2(-lado[i].x, lado[i].y))
	pts.append(Vector2(-pc * 0.6, gola_y)); pts.append(Vector2(0, gola_y + 0.12)); pts.append(Vector2(pc * 0.6, gola_y))
	return Svg.curva(pts, true, 0.13)


func _dobras(c: Color, forca := 1.0) -> void:
	if s.molde: return
	if r.fino:
		var claro_ := smoothstep(0.75, 0.95, c.get_luminance())
		_vincos("firme" if ro.t in ["terno", "smoking", "blazer", "couro", "sobretudo", "farda", "tatico"] else "mole", Rect2(-so - 0.25, 1.35, so * 2 + 0.5, maxf(y(0.44) - 1.3, 1.0)), forca * lerpf(0.95, 0.6, claro_))
	for l in [-1.0, 1.0] if not r.fino else []:
		s.traco(Svg.curva(PackedVector2Array([Vector2(l * ch * 0.98, y(0.14)), Vector2(l * ch * 0.7, y(0.17)), Vector2(l * ch * 0.42, y(0.178))])), esc(c, 0.5, 0.35 * forca), 0.05)
		s.traco(Svg.curva(PackedVector2Array([Vector2(l * ci * 0.95, y(0.27)), Vector2(l * ci * 0.6, y(0.29)), Vector2(l * ci * 0.25, y(0.284))])), esc(c, 0.5, 0.3 * forca), 0.045)
		s.traco(Svg.curva(PackedVector2Array([Vector2(l * ci * 1.0, y(0.31)), Vector2(l * ci * 0.55, y(0.325))])), esc(c, 0.5, 0.25 * forca), 0.04)
	if r.fino:
		s.borrao(Vector2(-luz * 0.42, 1.62), 0.95, 0.42, esc(c, 0.75, 0.42 * forca))      # a cabeça faz sombra no ombro de lá
		for l in [-1.0, 1.0]: s.suave(Svg.curva(PackedVector2Array([Vector2(l * (so - 0.24), 1.74), Vector2(l * (so - 0.36), 2.15), Vector2(l * (so - 0.42), 2.65)])), esc(c, 0.7, 0.4 * forca), 0.016, 3)
	if fem > 0.5:
		s.borrao(Vector2(-luz * ch * 0.45, y(0.172)), ch * 0.5, 0.42, esc(c, 0.5, 0.3 * forca))
		s.borrao(Vector2(luz * ch * 0.42, y(0.145)), ch * 0.4, 0.36, cla(c, 0.4, 0.28 * forca))
	s.borrao(Vector2(-luz * (ch * 0.95), y(0.22)), 0.55, 2.6, esc(c, 0.6, 0.35 * forca))


func _estampa(area: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	match ro.get("estampa", ""):
		"xadrez":
			var x := area.position.x
			while x < area.end.x:
				s.traco(Svg.reta([Vector2(x, area.position.y), Vector2(x, area.end.y)], false), Color(0, 0, 0, 0.32), 0.16); x += 0.46
			var yy := area.position.y
			while yy < area.end.y:
				s.traco(Svg.reta([Vector2(area.position.x, yy), Vector2(area.end.x, yy)], false), Color(0, 0, 0, 0.26), 0.16)
				s.traco(Svg.reta([Vector2(area.position.x, yy + 0.2), Vector2(area.end.x, yy + 0.2)], false), Color(1, 1, 1, 0.22), 0.035); yy += 0.46
		"risca":
			var x := area.position.x
			while x < area.end.x:
				s.traco(Svg.reta([Vector2(x, area.position.y), Vector2(x * 0.96, area.end.y)], false), Color(1, 1, 1, 0.2), 0.03); x += 0.2
		"flor":
			for i in int(area.size.x * area.size.y * 1.1):
				var c := area.position + Vector2(rng.randf(), rng.randf()) * area.size
				var t := Color(["d9455a", "e9a13b", "f4efe4", "4f7f6a"][i % 4])
				for k in 5:
					s.pinta(Svg.oval(c + Vector2.from_angle(k * TAU / 5) * 0.07, 0.055, 0.055), Color(t, 0.85))
				s.pinta(Svg.oval(c, 0.04, 0.04), Color("f3d27a"))


func _brilho(d: String, area: Rect2, k: float) -> void:
	if k <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	s.recorta(d)
	for i in int(area.size.x * area.size.y * 9 * k):
		var c := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		var q := rng.randf_range(0.012, 0.04)
		s.pinta(Svg.oval(c, q, q), Color(1, 1, 0.94, rng.randf_range(0.25, 0.9)))
	s.fecha()


func _peca(folga: float, barra: float, cor: Color, gola_y := 1.5, gola := 0.12, ombro := 0.0, dobra := 1.0) -> String:
	var d := _corpo_de(_lado(folga, barra, gola, ombro), gola_y)
	if s.molde:
		s.molde.material = material_do_pano()
		s.molde.parte(d, 0.62, 0.12)
	s.forma(d, _pano(cor, ch * 1.2))
	s.recorta(d)
	if s.molde: s.molde.mudo += 1
	_estampa(Rect2(-so, 1.3, so * 2, y(barra) - 1.2))
	if s.molde:
		s.molde.mudo -= 1
		Membros.pregas_tronco(self, _caimento(), barra, folga, dobra)
	_dobras(cor, dobra)
	s.fecha()
	return d


## Peça cortada fora do padrão: ganha volume e pregas antes da cor.
func _molda(d: String, tipo: String, barra: float, folga: float) -> void:
	if s.molde == null: return
	s.molde.material = material_do_pano()
	s.molde.parte(d, 0.62, 0.13)
	if tipo == "": return
	s.recorta(d)
	Membros.pregas_tronco(self, tipo, barra, folga)
	s.fecha()


## Como o pano desta roupa cai.
func _caimento() -> String:
	var m: String = ro.get("moda", "")
	if m in ["canelado", "colete"] or ro.t == "heroi": return "justa"
	if m in ["cetim", "ombro"] or ro.t in ["sari", "gala"]: return "seda"
	if m in ["terno", "duplo", "smoking", "alfaiate", "tweed", "biker"]: return "firme"
	if m == "" and ro.t in ["terno", "smoking", "blazer", "couro", "sobretudo", "farda", "tatico", "jaleco", "colete", "epoca", "vestido"]: return "firme"
	return "mole"


## O volume do casaco inteiro, antes de desenhar as metades: as pregas dele são uma peça só.
func _corpo_do_casaco(folga: float, barra: float, gola := 0.14, ombro := -0.02) -> void:
	if s.molde == null: return
	var d := _corpo_de(_lado(folga, barra, gola, ombro))
	s.molde.material = material_do_pano()
	s.molde.parte(d, 0.62, 0.14)
	s.molde.volume_feito = false
	s.recorta(d)
	Membros.pregas_tronco(self, "firme", barra, folga)
	s.fecha()


## Abertura em V que mostra o que está por baixo.
func _vao(ate: float, larg: float, cor: Color) -> void:
	if r.fino:
		_mostra_pele(Svg.reta([Vector2(-pc, 1.15), Vector2(-pc * 1.12 - 0.12, 1.5), Vector2(-pc * 0.8 - larg * 0.4, 1.9), Vector2(0, y(ate)), Vector2(pc * 0.8 + larg * 0.4, 1.9), Vector2(pc * 1.12 + 0.12, 1.5), Vector2(pc, 1.15)]), cor)
		return
	_mostra_pele(Svg.curva(PackedVector2Array([Vector2(-pc - larg, 1.4), Vector2(-pc * 0.7 - larg * 0.4, 1.9), Vector2(0, y(ate)), Vector2(0, y(ate)), Vector2(pc * 0.7 + larg * 0.4, 1.9), Vector2(pc + larg, 1.4), Vector2(0, 1.62)]), true), cor)


## Costura: a linha funda e, ao lado, os pontinhos.
func _costura(p: PackedVector2Array, c: Color, larg := 0.012) -> void:
	s.traco(Svg.curva(p), esc(c, 0.45, 0.55), larg * 1.6)
	s.traco(Svg.curva(p), cla(c, 0.3, 0.4), larg, 'stroke-dasharray="3.4 2.6"')


## Capuz caído nos ombros: a volta de fora, a boca com a sombra de dentro e a bainha pespontada.
func capuz(c: Color) -> void:
	var fora := PackedVector2Array([Vector2(-pc - 0.1, 1.16), Vector2(-pc - 0.4, 1.44), Vector2(-pc - 0.3, 1.74), Vector2(-0.4, 2.02), Vector2(0, 2.16), Vector2(0.4, 2.02), Vector2(pc + 0.3, 1.74), Vector2(pc + 0.4, 1.44), Vector2(pc + 0.1, 1.16)])
	var boca := PackedVector2Array([Vector2(pc * 0.94, 1.42), Vector2(pc * 0.5, 1.74), Vector2(0, 1.94), Vector2(-pc * 0.5, 1.74), Vector2(-pc * 0.94, 1.42)])
	var volta := fora.duplicate()
	volta.append_array(boca)
	var d := Svg.curva(volta, true, 0.12)
	s.suave(Svg.fita(fora.slice(2, 7), PackedFloat32Array([0.06, 0.16, 0.2, 0.16, 0.06])), esc(c, 0.8, 0.55), 0.07, 4)
	s.forma(d, _pano(cla(c, 0.05), pc + 0.4))
	s.recorta(d)
	for l in [-1.0, 1.0]:
		s.suave(Svg.fita(PackedVector2Array([Vector2(l * (pc + 0.12), 1.3), Vector2(l * (pc + 0.02), 1.62), Vector2(l * 0.3, 1.94)]), PackedFloat32Array([0.05, 0.12, 0.04])), esc(c, 0.6, 0.4), 0.05, 4)
		s.suave(Svg.fita(PackedVector2Array([Vector2(l * (pc + 0.27), 1.36), Vector2(l * (pc + 0.18), 1.68), Vector2(l * 0.42, 1.95)]), PackedFloat32Array([0.04, 0.08, 0.03])), cla(c, 0.25, 0.4 if l == luz else 0.2), 0.04, 4)
	s.fecha()
	s.traco(Svg.curva(boca), cla(c, 0.25, 0.7), 0.02)
	var bainha := PackedVector2Array()
	for v in boca: bainha.append(v + Vector2(signf(v.x) * 0.07, 0.07))
	_costura(bainha, c)


## Cordão do capuz com a ponteira.
func cordao(l: float, c: Color) -> void:
	var v := PackedVector2Array([Vector2(l * 0.2, 1.94), Vector2(l * 0.25, 2.4), Vector2(l * 0.21, 2.92)])
	s.traco(Svg.curva(v), Color(0, 0, 0, 0.25), 0.07)
	s.traco(Svg.curva(v), c, 0.04)
	s.traco(Svg.curva(v), esc(c, 0.4, 0.5), 0.04, 'stroke-dasharray="1.1 1.3"')
	s.traco(Svg.reta([v[2], v[2] + Vector2(0, 0.12)], false), esc(c, 0.25), 0.055)


func _lapela(cor: Color, ate: float, larg: float) -> void:
	for l in [-1.0, 1.0]:
		var v := PackedVector2Array([Vector2(l * (pc + 0.08), 1.32), Vector2(l * (pc + 0.36), 1.55), Vector2(l * (0.72 + larg), 2.3), Vector2(l * (0.6 + larg), 2.42), Vector2(l * (0.74 + larg), 2.56), Vector2(l * 0.04, y(ate)), Vector2(l * (pc * 0.62), 2.0)])
		var d := Svg.reta(v)
		if not r.fino:
			s.forma(d, s.linear(Vector2(l * 0.2, 0), Vector2(l * 1.1, 0), [[0.0, esc(cor, 0.12)], [1.0, cla(cor, 0.1)]]))
			s.traco(d, esc(cor, 0.65, 0.7), 0.03)
			continue
		# A lapela é outra camada: faz sombra no paletó, vira redonda na dobra e tem costura na beirada.
		var beira := Svg.curva(PackedVector2Array([v[1], v[1].lerp(v[2], 0.5) + Vector2(l * 0.05, 0), v[2], v[2], v[3], v[3], v[4], v[4], v[4].lerp(v[5], 0.45) + Vector2(l * 0.07, 0), v[5]]))
		s.recorta(_corpo_de(_lado(0.17, 0.455, 0.14, -0.02)))
		s.suave(beira, esc(cor, 0.85, 0.5), 0.06, 5)
		s.fecha()
		var cheio := beira + "L" + Svg.curva(PackedVector2Array([v[5], v[5].lerp(v[6], 0.55) + Vector2(l * 0.04, 0), v[6], v[0]])).substr(1) + "Z"
		s.forma(cheio, s.linear(Vector2(l * 0.16, 2.2), Vector2(l * 1.0, 2.0), [[0.0, esc(cor, 0.42)], [0.14, cla(cor, 0.13 if l == luz else 0.05)], [0.45, cor], [1.0, esc(cor, 0.06) if l == luz else esc(cor, 0.2)]]))
		s.recorta(cheio)
		_vincos("firme", Rect2(-so, 1.2, so * 2.0, 3.4), 0.35)
		s.suave(Svg.curva(PackedVector2Array([v[0], v[6], v[6].lerp(v[5], 0.45) + Vector2(l * 0.04, 0), v[5]])), esc(cor, 0.8, 0.45), 0.05, 4)
		s.fecha()
		# Encontro da gola com a lapela.
		s.suave(Svg.reta([v[3], v[3].lerp(v[6], 0.62) + Vector2(0, -0.1)], false), esc(cor, 0.8, 0.55), 0.014, 3)
		var dentro := PackedVector2Array()
		for q in [v[4], v[4].lerp(v[5], 0.45) + Vector2(l * 0.07, 0), v[5]]: dentro.append(q + Vector2(-l * 0.045, -0.02))
		_costura(dentro, cor, 0.008)
		s.traco(beira, cla(cor, 0.35, 0.4), 0.01)


func _gola_camisa(cor: Color, aberta := false) -> void:
	for l in [-1.0, 1.0]:
		var ponta := Vector2(l * (0.62 if aberta else 0.42), 2.02 if aberta else 1.96)
		if not r.fino:
			s.pinta(Svg.reta([Vector2(l * (pc + 0.05), 1.22), Vector2(l * (pc + 0.2), 1.56), ponta, Vector2(l * (0.2 if aberta else 0.03), 1.72), Vector2(l * (pc * 0.72), 1.42)]), cla(cor, 0.2))
			s.traco(Svg.reta([Vector2(l * (pc + 0.2), 1.56), ponta, Vector2(l * (0.2 if aberta else 0.03), 1.72)], false), esc(cor, 0.5, 0.6), 0.025)
			continue
		var a := Vector2(l * (pc + 0.03), 1.27)
		var b := Vector2(l * (pc + 0.24), 1.56)
		var c := Vector2(l * (0.2 if aberta else 0.03), 1.74)
		var m := Vector2(l * pc * 0.82, 1.44)
		var lado_ := PackedVector2Array([a, a.lerp(b, 0.5) + Vector2(l * 0.045, -0.015), b, b.lerp(ponta, 0.5) + Vector2(l * 0.035, 0.0), ponta, ponta, ponta.lerp(c, 0.5) + Vector2(-l * 0.01, 0.015), c])
		var dobra := PackedVector2Array([c, c.lerp(m, 0.5) + Vector2(l * 0.02, 0.03), m, a])
		var beira := Svg.curva(lado_)
		s.recorta(_corpo_de(_lado(0.13, 0.42)))
		s.suave(beira, esc(cor, 0.75, 0.42), 0.055, 5)                      # sombra no peito da camisa
		s.fecha()
		var d := beira + "L" + Svg.curva(dobra).substr(1) + "Z"
		s.forma(d, s.linear(m, b.lerp(ponta, 0.5), [[0.0, esc(cor, 0.28)], [0.16, cla(cor, 0.34 if l == luz else 0.16)], [0.6, cla(cor, 0.14) if l == luz else cor], [1.0, esc(cor, 0.05 if l == luz else 0.2)]]))
		s.recorta(d)
		s.suave(Svg.curva(dobra), esc(cor, 0.7, 0.3), 0.04, 4)              # a dobra some para dentro do colarinho
		s.fecha()
		var pesp := PackedVector2Array()
		for q in [b + Vector2(-l * 0.05, 0.0), ponta + Vector2(-l * 0.035, -0.06), c + Vector2(l * 0.02, -0.035)]: pesp.append(q)
		_costura(PackedVector2Array([pesp[0], pesp[0].lerp(pesp[1], 0.5) + Vector2(l * 0.03, 0), pesp[1], pesp[1], pesp[2]]), cor, 0.007)
		s.traco(beira, cla(cor, 0.6, 0.55), 0.01)


func _gravata(cor: Color) -> void:
	if r.fino:
		var no := Svg.curva(PackedVector2Array([Vector2(-0.145, 1.69), Vector2(0.145, 1.69), Vector2(0.145, 1.69), Vector2(0.115, 1.83), Vector2(0.075, 1.95), Vector2(-0.075, 1.95), Vector2(-0.115, 1.83), Vector2(-0.145, 1.69)]), true)
		var pano := Svg.curva(PackedVector2Array([Vector2(-0.075, 1.94), Vector2(0.075, 1.94), Vector2(0.075, 1.94), Vector2(0.14, 2.5), Vector2(0.22, y(0.24)), Vector2(0.22, y(0.24)), Vector2(0, y(0.262)), Vector2(0, y(0.262)), Vector2(-0.22, y(0.24)), Vector2(-0.22, y(0.24)), Vector2(-0.14, 2.5), Vector2(-0.075, 1.94)]), true)
		s.suave(pano, Color(0.05, 0.05, 0.08, 0.3), 0.05, 4)
		s.forma(pano, s.linear(Vector2(0.2 * luz, 0), Vector2(-0.2 * luz, 0), [[0.0, cla(cor, 0.2)], [0.35, cor], [0.55, cla(cor, 0.1)], [1.0, esc(cor, 0.45)]]))
		s.recorta(pano)
		s.borrao(Vector2(0, 1.98), 0.16, 0.12, esc(cor, 0.85, 0.7))         # o nó faz sombra no pano
		s.suave(Svg.curva(PackedVector2Array([Vector2(0.01, 1.98), Vector2(-0.025, 2.3), Vector2(0.03, 2.9)])), esc(cor, 0.7, 0.35), 0.025, 3)
		for i in 22: s.traco(Svg.reta([Vector2(-0.3, 2.0 + i * 0.11), Vector2(0.3, 1.86 + i * 0.11)], false), cla(cor, 0.4, 0.14), 0.02)
		s.fecha()
		s.forma(no, s.linear(Vector2(0.14 * luz, 1.7), Vector2(-0.14 * luz, 1.9), [[0.0, cla(cor, 0.32)], [0.4, cla(cor, 0.08)], [1.0, esc(cor, 0.4)]]))
		s.recorta(no)
		s.suave(Svg.curva(PackedVector2Array([Vector2(-0.13, 1.71), Vector2(0.03, 1.8), Vector2(0.12, 1.71)])), esc(cor, 0.7, 0.4), 0.025, 3)
		s.fecha()
		return
	s.pinta(Svg.reta([Vector2(-0.13, 1.68), Vector2(0.13, 1.68), Vector2(0.09, 1.93), Vector2(-0.09, 1.93)]), cla(cor, 0.12))
	var d := Svg.reta([Vector2(-0.09, 1.93), Vector2(0.09, 1.93), Vector2(0.21, y(0.24)), Vector2(0, y(0.262)), Vector2(-0.21, y(0.24))])
	s.forma(d, s.linear(Vector2(-0.2, 0), Vector2(0.2, 0), [[0.0, cla(cor, 0.15)], [0.5, cor], [1.0, esc(cor, 0.35)]]))


func _borboleta(cor: Color) -> void:
	for l in [-1.0, 1.0]:
		s.pinta(Svg.curva(PackedVector2Array([Vector2(l * 0.04, 1.74), Vector2(l * 0.36, 1.6), Vector2(l * 0.4, 1.76), Vector2(l * 0.36, 1.92), Vector2(l * 0.04, 1.78)]), true), cla(cor, 0.12))
	s.pinta(Svg.ret(-0.07, 1.68, 0.14, 0.17, 0.03), cla(cor, 0.24))


func _botoes(x: float, de: float, ate: float, n: int, cor: Color, q := 0.045) -> void:
	for i in n:
		var c := Vector2(x, lerpf(de, ate, i / maxf(n - 1, 1)))
		if not r.fino:
			s.pinta(Svg.oval(c, q, q), cor)
			continue
		s.borrao(c + Vector2(-0.012 * luz, 0.018), q * 1.55, q * 1.45, Color(0.04, 0.04, 0.07, 0.42))
		s.forma(Svg.oval(c, q, q), s.radial(c + Vector2(q * 0.35 * luz, -q * 0.4), q * 1.5, [[0.0, cla(cor, 0.5)], [0.6, cor], [1.0, esc(cor, 0.45)]]))
		for f in 4: s.pinta(Svg.oval(c + Vector2.from_angle(PI * 0.25 + f * PI * 0.5) * q * 0.32, q * 0.12, q * 0.12), esc(cor, 0.75, 0.85))


func _tronco() -> void:
	s.fineza = 0.5 if r.fino else 1.0
	_veste()
	s.fineza = 1.0


func _veste() -> void:
	if ro.has("moda"):
		Moda.tronco(self)
		return
	var yq := y(0.4)
	match ro.t:
		"camiseta", "esporte":
			var d := _peca(0.1, 0.42, c1, 1.66)
			var gola := Svg.curva(PackedVector2Array([Vector2(-pc - 0.13, 1.37), Vector2(-pc * 0.55, 1.7), Vector2(0, 1.82), Vector2(pc * 0.55, 1.7), Vector2(pc + 0.13, 1.37)]))
			if r.fino:      # punho canelado: sombra na pele, a volta do pano e o pesponto
				s.traco(gola, esc(c1, 0.55), 0.105)
				s.traco(gola, cla(c3 if ro.t == "esporte" else c1, 0.08), 0.085)
				s.traco(gola, esc(c1, 0.5, 0.35), 0.085, 'stroke-dasharray="0.8 2.2" style="stroke-linecap:butt"')
				_costura(PackedVector2Array([Vector2(-pc - 0.2, 1.42), Vector2(-pc * 0.62, 1.77), Vector2(0, 1.895), Vector2(pc * 0.62, 1.77), Vector2(pc + 0.2, 1.42)]), c1, 0.007)
			else: s.traco(gola, esc(c3 if ro.t == "esporte" else c1, 0.2), 0.09)
			if ro.t == "esporte":
				s.recorta(d)
				s.pinta(Svg.oval(Vector2(ch * 0.5, y(0.13)), 0.2, 0.24), c3)
				s.fecha()
		"regata":
			var l := _lado(0.02, 0.42, 0.34)
			l[2] = Vector2(so - 0.62, 1.78); l[3] = Vector2(ch * 0.86, 2.5)
			var d := _corpo_de(l, 2.1)
			_molda(d, "mole", 0.42, 0.02)
			s.forma(d, _pano(c1, ch))
			s.recorta(d); _dobras(c1); s.fecha()
		"polo", "camisa":
			_peca(0.13, 0.42, c1, 1.5)
			var peito := Color(r.pele)
			_mostra_pele(Svg.reta([Vector2(-pc * 0.8 if r.fino else -0.22, 1.45), Vector2(pc * 0.8 if r.fino else 0.22, 1.45), Vector2(0.03, 2.25 if not ro.has("bandana") else 1.8)]), esc(peito, 0.12))
			if r.fino:      # a vista: a tira dobrada onde ficam os botões
				s.suave(Svg.reta([Vector2(-0.075, 2.16), Vector2(-0.06, yq + 0.2)], false), esc(c1, 0.6, 0.42), 0.022, 4)
				s.traco(Svg.reta([Vector2(-0.066, 2.16), Vector2(-0.05, yq + 0.2)], false), cla(c1, 0.6, 0.5), 0.014)
				for xx in [-0.03, 0.15]: _costura(PackedVector2Array([Vector2(xx, 2.2), Vector2(xx + 0.01, 3.2), Vector2(xx + 0.015, yq + 0.2)]), c1, 0.007)
				for l in [-1.0, 1.0]: _costura(PackedVector2Array([Vector2(l * (pc + 0.3), 1.62), Vector2(l * (so - 0.55), 1.86), Vector2(l * (so - 0.22), 2.02)]), c1, 0.007)
			else: s.traco(Svg.reta([Vector2(0, 2.1), Vector2(0.02, yq + 0.2)], false), esc(c1, 0.5, 0.55), 0.03)
			_botoes(0.06, 2.35, yq - 0.2, 6 if ro.t == "camisa" else 2, cla(c1, 0.5))
			_gola_camisa(c1, true)
		"moletom":
			_peca(0.22, 0.42, c1, 1.6, 0.2)
			if r.fino:
				capuz(c1)
				for l in [-1.0, 1.0]: cordao(l, cla(c1, 0.6))
			else:
				s.forma(Svg.curva(PackedVector2Array([Vector2(-pc - 0.12, 1.27), Vector2(-pc - 0.36, 1.55), Vector2(-0.42, 1.93), Vector2(0, 2.1), Vector2(0.42, 1.93), Vector2(pc + 0.36, 1.55), Vector2(pc + 0.12, 1.27), Vector2(pc * 0.86, 1.52), Vector2(0, 1.8), Vector2(-pc * 0.86, 1.52)]), true), _pano(cla(c1, 0.06), 1.0))
				for l in [-1.0, 1.0]:
					s.traco(Svg.curva(PackedVector2Array([Vector2(l * 0.2, 2.0), Vector2(l * 0.24, 2.5), Vector2(l * 0.2, 2.95)])), cla(c1, 0.6), 0.045)
			s.traco(Svg.reta([Vector2(-ci * 0.7, yq), Vector2(-ci * 0.5, y(0.31)), Vector2(ci * 0.5, y(0.31)), Vector2(ci * 0.7, yq)], false), esc(c1, 0.45, 0.5), 0.04)
		"terno", "smoking", "blazer":
			_peca(0.0, 0.3, c3 if ro.t == "blazer" else Color("f3f1ec"), 1.5, 0.12, -0.12)
			if ro.t == "blazer":
				_vao(0.09, 0.0, r.sombra(0.05))
			else:
				_gola_camisa(Color("f3f1ec"))
			if ro.t == "terno":
				_gravata(c3)
			var larg := 0.16
			_corpo_do_casaco(0.17, 0.455)
			for l in [-1.0, 1.0]:
				var x := _lado(0.17, 0.455, 0.14, -0.02)
				var pts := PackedVector2Array()
				for v in x:
					pts.append(Vector2(v.x * l, v.y))
				pts.append(Vector2(l * 0.22, x[-1].y + 0.08)); pts.append(Vector2(l * -0.06, y(0.37))); pts.append(Vector2(l * -0.05, y(0.285))); pts.append(Vector2(l * 0.3, y(0.16))); pts.append(Vector2(l * pc * 0.9, 1.8))
				var d := Svg.curva(pts, true, 0.12)
				s.forma(d, _pano(c1, ch * 1.25))
				s.recorta(d); _estampa(Rect2(-so - 0.3, 1.3, so * 2 + 0.6, yq + 0.5)); _dobras(c1, 0.8); s.fecha()
				s.traco(d, esc(c1, 0.6, 0.55 if not r.fino else 0.3), 0.03)
				s.traco(Svg.reta([Vector2(l * ci * 0.45, y(0.335)), Vector2(l * ci * 0.92, y(0.328))], false), esc(c1, 0.6, 0.6), 0.05)
			_lapela(Color("22232a") if ro.t == "smoking" and c1.get_luminance() < 0.4 else cla(c1, 0.05), 0.262, larg)
			_botoes(0.02, y(0.278), y(0.315), 2, esc(c1, 0.55), 0.06)
			if ro.t == "smoking":
				_borboleta(Color("101114"))
			var bx := ch * 0.56
			var by := y(0.115)
			if r.fino:
				if ro.t != "blazer":
					s.forma(Svg.curva(PackedVector2Array([Vector2(bx - 0.17, by), Vector2(bx - 0.13, by - 0.12), Vector2(bx - 0.05, by - 0.06), Vector2(bx + 0.02, by - 0.16), Vector2(bx + 0.09, by - 0.05), Vector2(bx + 0.15, by - 0.1), Vector2(bx + 0.17, by - 0.01)]), true, 0.1), s.linear(Vector2(bx, by - 0.16), Vector2(bx, by), [[0.0, Color("fbf9f4")], [1.0, Color("c9c5bd")]]))
				var bolso := Svg.reta([Vector2(bx - 0.2, by + 0.01), Vector2(bx + 0.2, by - 0.02), Vector2(bx + 0.2, by + 0.06), Vector2(bx - 0.2, by + 0.09)])
				s.suave(bolso, esc(c1, 0.8, 0.4), 0.02, 3)
				s.pinta(bolso, cla(c1, 0.05))
				s.traco(Svg.reta([Vector2(bx - 0.2, by + 0.01), Vector2(bx + 0.2, by - 0.02)], false), cla(c1, 0.35, 0.5), 0.01)
			else: s.pinta(Svg.reta([Vector2(ch * 0.42, y(0.115)), Vector2(ch * 0.7, y(0.112)), Vector2(ch * 0.62, y(0.1)), Vector2(ch * 0.54, y(0.107)), Vector2(ch * 0.47, y(0.098))]), Color("f3f1ec"))
		"colete":
			_peca(0.12, 0.4, c3, 1.5)
			_gola_camisa(c3, true)
			var d := ""
			for l in [-1.0, 1.0]:
				var pts := PackedVector2Array([Vector2(l * (pc + 0.4), 1.6), Vector2(l * (so - 0.5), 1.8), Vector2(l * (ch * 0.82), 2.6), Vector2(l * (ch + 0.14), y(0.16)), Vector2(l * (ci + 0.17), y(0.285)), Vector2(l * (qu + 0.02), y(0.35)), Vector2(l * 0.35, y(0.385)), Vector2(l * 0.02, y(0.35)), Vector2(l * 0.02, y(0.22)), Vector2(l * 0.4, 2.2)])
				d = Svg.curva(pts, true, 0.11)
				s.forma(d, _pano(c1, ch))
				s.traco(d, esc(c1, 0.6, 0.6), 0.03)
			_botoes(0.09, y(0.23), y(0.34), 5, Color("c9a44c"))
		"couro", "sobretudo", "jaleco":
			_peca(0.02, 0.4, c3, 1.6)
			if ro.has("lenco"):
				s.forma(Svg.curva(PackedVector2Array([Vector2(-pc - 0.1, 1.2), Vector2(-0.35, 1.7), Vector2(-0.22, 2.3), Vector2(0, 2.6), Vector2(0.26, 2.25), Vector2(0.35, 1.7), Vector2(pc + 0.1, 1.2), Vector2(0, 1.6)]), true), _pano(Color("f3f0e8"), 0.5))
			var barra: float = {"couro": 0.36, "sobretudo": 0.68, "jaleco": 0.6}[ro.t]
			_corpo_do_casaco(0.24, barra, 0.2, 0.0)
			for l in [-1.0, 1.0]:
				var x := _lado(0.24, barra, 0.2, 0.0)
				var pts := PackedVector2Array()
				for v in x:
					pts.append(Vector2(v.x * l, v.y))
				var ab := 0.42 if ro.t == "couro" else 0.24
				pts.append(Vector2(l * ab, x[-1].y)); pts.append(Vector2(l * ab * 0.9, y(0.3))); pts.append(Vector2(l * ab * 1.2, 2.3)); pts.append(Vector2(l * pc * 1.05, 1.6))
				var d := Svg.curva(pts, true, 0.12)
				s.forma(d, _pano(c1, ch * 1.3))
				s.recorta(d); _dobras(c1, 1.0)
				if ro.t == "couro":
					for k in 5:
						s.borrao(Vector2(l * ch * (0.5 + 0.1 * k), y(0.1 + 0.055 * k)), 0.12, 0.45, Color(1, 1, 1, 0.16), 24 * l)
				s.fecha()
				s.traco(d, esc(c1, 0.7, 0.6), 0.035)
				var gl := Svg.reta([Vector2(l * (pc + 0.12), 1.12), Vector2(l * (pc + 0.5), 1.5), Vector2(l * 1.05, 2.15), Vector2(l * 0.78, 2.5), Vector2(l * 0.4, 2.05), Vector2(l * pc * 0.95, 1.55)])
				s.pinta(gl, cla(c1, 0.09)); s.traco(gl, esc(c1, 0.6, 0.7), 0.03)
			if ro.t == "sobretudo":
				s.pinta(Svg.curva(PackedVector2Array([Vector2(-ci - 0.28, y(0.278)), Vector2(0, y(0.29)), Vector2(ci + 0.28, y(0.278)), Vector2(ci + 0.28, y(0.304)), Vector2(0, y(0.318)), Vector2(-ci - 0.28, y(0.304))]), true), esc(c1, 0.22))
				s.traco(Svg.ret(-0.16, y(0.283), 0.34, 0.42, 0.04), Color("b9a27a"), 0.05)
			elif ro.t == "jaleco":
				s.traco(Svg.curva(PackedVector2Array([Vector2(-pc - 0.1, 1.4), Vector2(-0.5, 2.4), Vector2(-0.3, 3.1)])), Color("20262c"), 0.07)
				s.traco(Svg.curva(PackedVector2Array([Vector2(pc + 0.1, 1.4), Vector2(0.5, 2.4), Vector2(0.42, 2.9)])), Color("20262c"), 0.07)
				s.pinta(Svg.oval(Vector2(-0.3, 3.16), 0.12, 0.12), Color("aab3ba"))
			else:
				s.traco(Svg.reta([Vector2(0.42, 2.3), Vector2(0.4, y(0.35))], false), Color("b7bcc0"), 0.045, 'stroke-dasharray="5 4"')
		"farda", "tatico":
			var barra := 0.66 if ro.has("longo") else 0.44
			_peca(0.13, barra, c1, 1.42, 0.1, 0.0)
			s.pinta(Svg.reta([Vector2(-pc - 0.14, 1.16), Vector2(pc + 0.14, 1.16), Vector2(pc + 0.18, 1.56), Vector2(0.04, 1.78), Vector2(-0.04, 1.78), Vector2(-pc - 0.18, 1.56)]), cla(c1, 0.06))
			s.traco(Svg.reta([Vector2(0, 1.78), Vector2(0, y(barra))], false), esc(c1, 0.6, 0.6), 0.035)
			_botoes(0.09, 2.1, y(0.37), 5, c3 if ro.has("c3") else esc(c1, 0.4), 0.055)
			if ro.t == "farda" and not ro.has("longo"):
				for l in [-1.0, 1.0]:
					s.pinta(Svg.ret(l * ch * 0.5 - 0.27, y(0.128), 0.54, 0.5, 0.05), esc(c1, 0.1))
					s.traco(Svg.reta([Vector2(l * ch * 0.5 - 0.27, y(0.14)), Vector2(l * ch * 0.5, y(0.148)), Vector2(l * ch * 0.5 + 0.27, y(0.14))], false), esc(c1, 0.5, 0.6), 0.03)
					s.pinta(Svg.reta([Vector2(l * (so - 0.72), 1.62), Vector2(l * (so + 0.02), 1.86), Vector2(l * (so - 0.05), 2.02), Vector2(l * (so - 0.76), 1.76)]), c3 if ro.has("c3") else esc(c1, 0.2))
				if ro.has("c3"):
					for i in 3:
						s.pinta(Svg.ret(-ch * 0.5 - 0.24 + i * 0.17, y(0.105), 0.14, 0.12), Color(["c0392f", "2f5fb3", "e3bd55"][i]))
			elif ro.t == "tatico":
				var d := Svg.curva(PackedVector2Array([Vector2(-0.85, 1.72), Vector2(-ch * 0.92, 2.6), Vector2(-ci - 0.05, y(0.29)), Vector2(ci + 0.05, y(0.29)), Vector2(ch * 0.92, 2.6), Vector2(0.85, 1.72), Vector2(0.5, 2.15), Vector2(-0.5, 2.15)]), true, 0.1)
				s.forma(d, _pano(esc(c1, 0.3), ch)); s.traco(d, esc(c1, 0.8, 0.8), 0.04)
				for i in 4:
					s.pinta(Svg.ret(-ci * 0.85 + i * ci * 0.44, y(0.235), ci * 0.38, 0.62, 0.05), esc(c1, 0.1)); s.traco(Svg.reta([Vector2(-ci * 0.85 + i * ci * 0.44, y(0.25)), Vector2(-ci * 0.85 + i * ci * 0.44 + ci * 0.38, y(0.25))], false), esc(c1, 0.6), 0.04)
		"armadura":
			_peca(0.05, 0.42, c2, 1.5)
			var d := Svg.curva(PackedVector2Array([Vector2(-pc - 0.2, 1.4), Vector2(-so + 0.35, 1.8), Vector2(-ch - 0.12, 2.6), Vector2(-ci - 0.12, y(0.27)), Vector2(0, y(0.31)), Vector2(ci + 0.12, y(0.27)), Vector2(ch + 0.12, 2.6), Vector2(so - 0.35, 1.8), Vector2(pc + 0.2, 1.4), Vector2(0, 1.75)]), true, 0.13)
			if s.molde:
				s.molde.material = Molde.METAL
				s.molde.parte(d, 0.72, 0.16)
				for l in [-1.0, 1.0]: s.molde.bolha(Vector2(l * ch * 0.45, 2.9), 0.75, 0.8, 0.2)
			s.forma(d, Svg.hexa(cla(c1, 0.1)) if s.molde else s.linear(Vector2(-ch * -luz * -1, 1.5), Vector2(ch * -luz, 3.5), [[0.0, cla(c1, 0.35)], [0.3, c1], [0.5, cla(c1, 0.55)], [0.62, c1], [1.0, esc(c1, 0.55)]]))
			s.traco(d, esc(c1, 0.65), 0.04)
			s.traco(Svg.curva(PackedVector2Array([Vector2(0, 1.8), Vector2(0.03, 3.0), Vector2(0, y(0.3))])), esc(c1, 0.4, 0.7), 0.04)
			for l in [-1.0, 1.0]:
				s.traco(Svg.curva(PackedVector2Array([Vector2(l * ch * 0.95, 2.7), Vector2(l * ch * 0.5, y(0.17)), Vector2(0, y(0.155))])), esc(c1, 0.45, 0.6), 0.035)
			for i in 5:
				s.pinta(Svg.reta([Vector2(-qu + i * qu * 0.42, y(0.31)), Vector2(-qu + i * qu * 0.42 + qu * 0.38, y(0.31)), Vector2(-qu + i * qu * 0.42 + qu * 0.36, y(0.42)), Vector2(-qu + i * qu * 0.42 + 0.02, y(0.42))]), esc(c2, 0.1 * (i % 2)))
		"heroi":
			var d := _peca(-0.03, 0.42, c1, 1.42, 0.05, 0.03, 0.7)
			s.recorta(d)
			for l in [-1.0, 1.0]:
				s.pinta(Svg.curva(PackedVector2Array([Vector2(l * (so + 0.2), 1.6), Vector2(l * ch * 0.55, 2.6), Vector2(l * ci * 0.75, y(0.29)), Vector2(l * qu, y(0.42)), Vector2(l * (qu + 1.0), y(0.42)), Vector2(l * (so + 1.0), 1.6)]), true), esc(c2, 0.3))
				s.traco(Svg.curva(PackedVector2Array([Vector2(l * ch * 0.9, 2.55), Vector2(l * ch * 0.5, y(0.158)), Vector2(l * 0.08, y(0.15))])), esc(c1, 0.5, 0.45), 0.05)
			for i in 3:
				s.traco(Svg.curva(PackedVector2Array([Vector2(-0.42, y(0.2 + i * 0.03)), Vector2(0, y(0.205 + i * 0.03)), Vector2(0.42, y(0.2 + i * 0.03))])), esc(c1, 0.5, 0.35), 0.04)
			s.fecha()
			s.pinta(Svg.reta([Vector2(-0.62, 2.3), Vector2(0.62, 2.3), Vector2(0.42, 2.72), Vector2(0, 3.12), Vector2(-0.42, 2.72)]), c3)
			s.pinta(Svg.reta([Vector2(0.06, 2.4), Vector2(-0.26, 2.74), Vector2(-0.03, 2.74), Vector2(-0.12, 3.0), Vector2(0.26, 2.62), Vector2(0.02, 2.62)]), c1)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(-ci - 0.05, y(0.31)), Vector2(0, y(0.33)), Vector2(ci + 0.05, y(0.31)), Vector2(ci + 0.08, y(0.332)), Vector2(0, y(0.352)), Vector2(-ci - 0.08, y(0.332))]), true), c3)
		"espacial":
			_peca(0.34, 0.44, c1, 1.42, 0.3, 0.2)
			s.traco(Svg.oval(Vector2(0, 1.52), pc + 0.62, 0.34), esc(c1, 0.25), 0.2)
			s.pinta(Svg.ret(-0.75, y(0.14), 1.5, 1.25, 0.12), esc(c1, 0.16))
			for i in 6:
				s.pinta(Svg.oval(Vector2(-0.5 + (i % 3) * 0.32, y(0.165) + (i / 3) * 0.36), 0.09, 0.09), Color(["c0392f", "e3bd55", "3b8a63", "2f5fb3", "d8dde2", "d2691e"][i]))
			s.pinta(Svg.ret(0.42, y(0.155), 0.22, 0.7, 0.04), Color("20262c"))
			for l in [-1.0, 1.0]:
				s.traco(Svg.curva(PackedVector2Array([Vector2(l * 0.7, y(0.19)), Vector2(l * 1.2, y(0.21)), Vector2(l * 1.15, y(0.13))])), c3, 0.12)
		"quimono":
			_peca(0.16, 0.42, c1, 1.7, 0.1)
			_vao(0.08, 0.02, r.sombra(0.05))
			for l in [1.0, -1.0]:
				s.pinta(Svg.reta([Vector2(l * (pc + 0.05), 1.3), Vector2(l * (pc + 0.36), 1.42), Vector2(-l * 0.32, y(0.255)), Vector2(-l * 0.62, y(0.255))]), c2 if l < 0 else cla(c2, 0.3))
			s.forma(Svg.curva(PackedVector2Array([Vector2(-ci - 0.2, y(0.235)), Vector2(0, y(0.25)), Vector2(ci + 0.2, y(0.235)), Vector2(ci + 0.22, y(0.31)), Vector2(0, y(0.325)), Vector2(-ci - 0.22, y(0.31))]), true), _pano(c2, ci))
			s.traco(Svg.curva(PackedVector2Array([Vector2(-ci - 0.2, y(0.27)), Vector2(0, y(0.286)), Vector2(ci + 0.2, y(0.27))])), Color("f0e6cc"), 0.07)
		"sari":
			_peca(0.0, 0.24, esc(c1, 0.25), 1.95, 0.3)
			if s.molde:
				var bar := Svg.reta([Vector2(-ci, y(0.225)), Vector2(ci, y(0.225)), Vector2(ci, y(0.31)), Vector2(-ci, y(0.31))])
				s.molde.material = Molde.PELE
				s.molde.parte(bar, 0.62, 0.1)
				s.pinta(bar, r.pele)
				s.molde.bolha(Vector2(0, y(0.283)), 0.07, 0.1, -0.35)
			else: s.forma(Svg.curva(PackedVector2Array([Vector2(-ci, y(0.24)), Vector2(ci, y(0.24)), Vector2(ci + 0.02, y(0.29)), Vector2(-ci - 0.02, y(0.29))]), true), s.linear(Vector2(-ci, 0), Vector2(ci, 0), [[0.0, r.pele], [1.0, r.sombra(0.4)]]))
			var d := Svg.curva(PackedVector2Array([Vector2(so - 0.45, 1.66), Vector2(so + 0.02, 1.95), Vector2(ch * 0.7, 3.2), Vector2(0.1, y(0.25)), Vector2(-ci * 0.8, y(0.33)), Vector2(-qu - 0.12, y(0.41)), Vector2(-qu - 0.1, y(0.34)), Vector2(-ci - 0.08, y(0.26)), Vector2(-ch * 0.6, y(0.17)), Vector2(0.4, 2.1)]), true, 0.13)
			_molda(d, "seda", 0.33, 0.05)
			s.forma(d, _pano(c1, ch)); s.traco(Svg.curva(PackedVector2Array([Vector2(so + 0.02, 1.95), Vector2(ch * 0.7, 3.2), Vector2(0.1, y(0.25)), Vector2(-ci * 0.8, y(0.33)), Vector2(-qu - 0.1, y(0.41))])), c2, 0.16)
		"toga", "tunica":
			var d := _peca(0.18, 0.62 if ro.t == "tunica" else 0.44, c1, 1.72, 0.14)
			if ro.t == "toga":
				var f := Svg.curva(PackedVector2Array([Vector2(so - 0.7, 1.5), Vector2(so + 0.1, 1.95), Vector2(ch + 0.2, 3.4), Vector2(ci + 0.2, y(0.32)), Vector2(-qu - 0.2, y(0.42)), Vector2(-ci - 0.2, y(0.27)), Vector2(-0.2, 2.7)]), true, 0.13)
				_molda(f, "", 0.4, 0.1)
				if s.molde:
					s.recorta(f)
					for i in 7: s.molde.prega(PackedVector2Array([Vector2(so - 0.62 + i * 0.09, 1.65), Vector2(0.55 - i * 0.06, y(0.155 + i * 0.032)), Vector2(-ci * 0.9, y(0.262 + i * 0.026))]), 0.17, 0.24)
					s.fecha()
				s.forma(f, _pano(cla(c1, 0.12), ch))
				for i in 6:
					s.traco(Svg.curva(PackedVector2Array([Vector2(so - 0.6 + i * 0.1, 1.7), Vector2(0.5 - i * 0.05, y(0.16 + i * 0.03)), Vector2(-ci, y(0.27 + i * 0.026))])), esc(c1, 0.45, 0.4), 0.04)
				s.traco(Svg.curva(PackedVector2Array([Vector2(so - 0.7, 1.5), Vector2(-0.2, 2.7), Vector2(-ci - 0.2, y(0.27))])), c2, 0.14)
			else:
				s.traco(Svg.curva(PackedVector2Array([Vector2(-pc - 0.12, 1.42), Vector2(-0.24, 1.8), Vector2(0, 2.3), Vector2(0, 2.3), Vector2(0.24, 1.8), Vector2(pc + 0.12, 1.42)])), c2, 0.13)
				s.traco(Svg.curva(PackedVector2Array([Vector2(-qu - 0.2, y(0.612)), Vector2(0, y(0.628)), Vector2(qu + 0.2, y(0.612))])), c2, 0.14)
		"gala", "vestido", "epoca":
			var dec: String = ro.get("decote", "u")
			var l := _lado(0.02, 0.4 if not s.molde else 0.31, 0.3)
			var topo := 2.5
			var meio := PackedVector2Array()
			match dec:
				"coracao": meio = PackedVector2Array([Vector2(ch * 0.97, 2.5), Vector2(ch * 0.55, 2.28), Vector2(0.03, 2.6)])
				"ombro": meio = PackedVector2Array([Vector2(ch * 0.98, 2.3), Vector2(ch * 0.4, 2.28), Vector2(-0.4, 2.0)])
				"v": meio = PackedVector2Array([Vector2(so - 0.72, 1.72), Vector2(pc + 0.32, 1.66), Vector2(0.02, 2.75)])
				"alta": meio = PackedVector2Array([Vector2(so - 0.75, 1.75), Vector2(pc + 0.06, 1.5), Vector2(pc * 0.98, 1.16), Vector2(0.02, 1.4)])
				"quadrado": meio = PackedVector2Array([Vector2(so - 0.35, 1.86), Vector2(pc + 0.52, 1.72), Vector2(pc + 0.42, 2.42), Vector2(pc + 0.42, 2.42), Vector2(0.02, 2.46)])
				_: meio = PackedVector2Array([Vector2(so - 0.62, 1.74), Vector2(pc + 0.4, 1.62), Vector2(pc * 0.9, 2.1), Vector2(0.02, 2.32)])
			var pts := PackedVector2Array()
			for i in range(4, l.size()):
				pts.append(l[i])
			pts.append(Vector2(0, l[-1].y + 0.12))
			for i in range(l.size() - 1, 3, -1):
				pts.append(Vector2(-l[i].x, l[i].y))
			if dec == "ombro":
				pts.append(Vector2(-so + 0.12, 1.95)); pts.append(Vector2(-pc - 0.4, 1.6)); pts.append(Vector2(0.1, 2.12))
			else:
				for v in meio:
					pts.append(Vector2(-v.x, v.y))
			for i in range(meio.size() - (2 if dec != "ombro" else 1), -1, -1):
				if dec == "ombro" and i > 1:
					continue
				pts.append(meio[i])
			var d := Svg.curva(pts, true, 0.13)
			_molda(d, _caimento(), 0.3, 0.02)
			s.forma(d, _pano(c1, ch * 1.1))
			s.recorta(d); _estampa(Rect2(-ch - 0.3, 1.4, ch * 2 + 0.6, yq)); _dobras(c1); s.fecha()
			_brilho(d, Rect2(-ch, 1.4, ch * 2, yq - 1.2), ro.get("brilho", 0.0))
			if ro.t == "epoca":
				s.pinta(Svg.reta([Vector2(-0.42, 2.44), Vector2(0.42, 2.44), Vector2(0.14, y(0.31)), Vector2(-0.14, y(0.31))]), c2)
				for i in 6:
					var yy := lerpf(2.6, y(0.28), i / 5.0)
					var q := lerpf(0.36, 0.13, i / 5.0)
					s.traco(Svg.reta([Vector2(-q, yy), Vector2(q, yy + 0.16)], false), esc(c1, 0.3), 0.035); s.traco(Svg.reta([Vector2(q, yy), Vector2(-q, yy + 0.16)], false), esc(c1, 0.3), 0.035)
			if ro.t == "gala" and dec != "alta":
				for i in 9:
					var a := lerpf(-1.0, 1.0, i / 8.0)
					s.pinta(Svg.oval(Vector2(a * (pc + 0.08), 1.62 + 0.24 * (1 - a * a)), 0.045, 0.045), Color("eef4f7"))
	if ro.has("bandana"):
		var b := Color(ro.bandana)
		s.forma(Svg.curva(PackedVector2Array([Vector2(-pc - 0.12, 1.18), Vector2(-pc - 0.2, 1.52), Vector2(-0.3, 1.95), Vector2(0, 2.35), Vector2(0.3, 1.95), Vector2(pc + 0.2, 1.52), Vector2(pc + 0.12, 1.18), Vector2(0, 1.5)]), true), _pano(b, 0.6))
		for i in 7:
			s.pinta(Svg.oval(Vector2(-0.42 + i * 0.14, 1.66 + 0.1 * (i % 3)), 0.028, 0.028), Color("f3ece0"))
	if ro.has("cruz"):
		for l in [-1.0, 1.0]:
			s.traco(Svg.curva(PackedVector2Array([Vector2(l * (so - 0.55), 1.72), Vector2(l * 0.1, y(0.18)), Vector2(-l * ci, y(0.3))])), Color("6b4527"), 0.26)
			for i in 6:
				var c := Vector2(l * (so - 0.55), 1.85).lerp(Vector2(-l * ci, y(0.3)), (i + 0.5) / 6.0)
				s.pinta(Svg.oval(c, 0.06, 0.06), Color("e3bd55"))
	if ro.has("cinto"):
		s.pinta(Svg.curva(PackedVector2Array([Vector2(-ci - 0.14, y(0.312)), Vector2(-ci - 0.14, y(0.312)), Vector2(0, y(0.326)), Vector2(ci + 0.14, y(0.312)), Vector2(ci + 0.14, y(0.312)), Vector2(ci + 0.17, y(0.338)), Vector2(ci + 0.17, y(0.338)), Vector2(0, y(0.352)), Vector2(-ci - 0.17, y(0.338)), Vector2(-ci - 0.17, y(0.338))]), true), Color("2b1d14"))
		s.traco(Svg.ret(-0.17, y(0.318), 0.34, 0.36, 0.04), Color("d9b24c"), 0.06)
	if ro.has("capa"):
		var c := Color(ro.capa)
		for l in [-1.0, 1.0]:
			s.forma(Svg.curva(PackedVector2Array([Vector2(l * (pc + 0.05), 1.32), Vector2(l * (so - 0.3), 1.62), Vector2(l * (so + 0.16), 2.05), Vector2(l * (so - 0.2), 2.3), Vector2(l * 0.9, 1.98), Vector2(l * 0.35, 1.86)]), true), _pano(Color("efe9da") if ro.has("arminho") else c, so))
			s.pinta(Svg.oval(Vector2(l * 0.42, 1.86), 0.11, 0.11), Color("e3bd55"))


func _capa_tras() -> void:
	var c := Color(ro.capa)
	var d := Svg.curva(PackedVector2Array([Vector2(-so + 0.3, 1.6), Vector2(-so - 0.55, 3.2), Vector2(-so - 1.0, y(0.5)), Vector2(-so - 1.25, y(0.88)), Vector2(-0.8, y(0.92)), Vector2(0.7, y(0.9)), Vector2(so + 1.35, y(0.87)), Vector2(so + 1.0, y(0.5)), Vector2(so + 0.55, 3.2), Vector2(so - 0.3, 1.6)]), true)
	if not r.fino:
		s.forma(d, s.linear(Vector2(-so - 1, 0), Vector2(so + 1, 0), [[0.0, c], [0.3, esc(c, 0.45)], [0.7, esc(c, 0.5)], [1.0, esc(c, 0.2)]]))
		for i in 7:
			var x := lerpf(-so - 0.6, so + 0.6, i / 6.0)
			s.traco(Svg.curva(PackedVector2Array([Vector2(x * 0.6, 2.2), Vector2(x * 0.95, y(0.45)), Vector2(x * 1.15, y(0.86))])), esc(c, 0.65, 0.5), 0.07)
		return
	# A capa é pano pesado: cai dos ombros em gomos fundos, com a barra ondulada e o avesso escuro atrás das pernas.
	_liga()
	var pts := PackedVector2Array([Vector2(-so + 0.3, 1.6), Vector2(-so - 0.42, 3.2), Vector2(-so - 0.8, y(0.5)), Vector2(-so - 1.02, y(0.87))])
	for i in range(1, 24):
		var u := lerpf(-1.0, 1.0, i / 24.0)
		pts.append(Vector2(u * (so + 1.02), y(0.885) + 0.14 * cos(u * 1.5) + 0.09 * sin(i * PI / 2.0)))
	for v in [Vector2(so + 1.02, y(0.87)), Vector2(so + 0.8, y(0.5)), Vector2(so + 0.42, 3.2), Vector2(so - 0.3, 1.6)]: pts.append(v)
	d = Svg.curva(pts, true)
	s.molde.material = Molde.PANO
	s.molde.parte(d, 0.35, 0.0)
	s.forma(d, Svg.hexa(c))
	s.recorta(d)
	for i in 7:
		var x := lerpf(-1.0, 1.0, i / 6.0)
		Membros._gomo(s.molde, PackedVector2Array([Vector2(x * (so - 0.3), 1.9), Vector2(x * (so + 0.45), y(0.45)), Vector2(x * (so + 0.95), y(0.95))]), 0.62, 0.36)
	s.molde.mudo += 1
	s.borrao(Vector2(0, y(0.6)), so * 0.95, alt * 0.55, esc(c, 0.85, 0.6))
	s.molde.mudo -= 1
	s.fecha()
	_reserva(0)
	_ilumina()


func _dir(l: float, ang: float) -> Vector2:
	return Vector2(l * sin(deg_to_rad(ang)), cos(deg_to_rad(ang)))


func _pernas() -> void:
	if s.molde:
		Membros.pernas(self)
		return
	if ro.has("moda"):
		Moda.pernas(self)
		return
	var tipo: String = ro.perna
	var qy := y(0.415)
	var coxa: float = lerpf(0.64, 0.66, fem) * (1.0 - 0.1 * p.idoso) * (1.0 - 0.22 * p.get("crianca", 0.0)) * (1.0 + 0.28 * gord + 0.14 * mus + 0.108*float(p.get("pernas",0)))
	var pele := s.linear(Vector2(-qu, 0), Vector2(qu, 0), [[0.0, r.pele], [1.0, r.sombra(0.35)]])
	var sapato := Color(ro.get("sapato", "1d1a19"))
	var salto: bool = fem > 0.5 and tipo in ["longa", "media", "franja", "lapis", "armada"]
	for l in [-1.0, 1.0]:
		var q: Array = pose.get("pe" if l < 0 else "pd", [3, 0])
		var a := Vector2(l * (qu - coxa * 0.98), qy)
		var b := a + _dir(l, q[0] - 3.4) * alt * 0.285
		var c := b + _dir(l, q[0] - 3.0 - q[1]) * alt * 0.245
		var linha := PackedVector2Array([a - Vector2(0, 0.25), a.lerp(b, 0.35), a.lerp(b, 0.72), b, b.lerp(c, 0.3), b.lerp(c, 0.7), c])
		var g := 1.0 + 0.16 * gord
		if tipo in ["short", "media", "franja", "lapis"]:
			s.forma(Svg.fita(linha, PackedFloat32Array([coxa * 2, coxa * 2, coxa * 1.62, 0.76 * g, 0.86 * g, 0.62 * g, 0.44])), pele)
			s.traco(Svg.curva(PackedVector2Array([b + Vector2(-0.2, -0.1), b + Vector2(0, 0.12), b + Vector2(0.2, -0.1)])), r.sombra(0.8, 0.35), 0.04)
		# Pé.
		var pe := c + Vector2(0, 0.12)
		var ponta := Vector2(pe.x + l * 0.3, tot - 1.0)
		if salto:
			s.pinta(Svg.curva(PackedVector2Array([pe + Vector2(-0.2, 0), pe + Vector2(0.2, 0), ponta + Vector2(0.14, -0.14), ponta + Vector2(0, 0.02), ponta + Vector2(-0.18, -0.12)]), true), Color(ro.get("sapato", c1.darkened(0.25).to_html(false))))
		else:
			s.forma(Svg.curva(PackedVector2Array([pe + Vector2(-0.24, -0.1), pe + Vector2(0.24, -0.1), Vector2(pe.x + 0.28 + l * 0.18, tot - 1.28), Vector2(pe.x + 0.32 + l * 0.26, tot - 1.03), Vector2(pe.x - 0.32 + l * 0.26, tot - 1.03), Vector2(pe.x - 0.28 + l * 0.1, tot - 1.28)]), true),
				s.linear(Vector2(0, tot - 1.7), Vector2(0, tot - 1.0), [[0.0, cla(sapato, 0.16)], [1.0, esc(sapato, 0.4)]]))
		if tipo in ["calca", "justa", "short"]:
			var w := PackedFloat32Array([coxa * 2.1, coxa * 2.12, coxa * 1.75, 0.98 * g, 0.94 * g, 0.84, 0.8]) if tipo != "justa" else PackedFloat32Array([coxa * 2, coxa * 2, coxa * 1.62, 0.78 * g, 0.88 * g, 0.64 * g, 0.48])
			var li := linha
			if tipo == "short":
				li = PackedVector2Array([linha[0], linha[1], a.lerp(b, 0.62), a.lerp(b, 0.86)]); w = PackedFloat32Array([coxa * 2.1, coxa * 2.2, coxa * 2.1, coxa * 2.1])
			var d := Svg.fita(li, w)
			s.forma(d, s.linear(a + Vector2(-0.7 * -luz * -1, 0), a + Vector2(0.7 * -luz, 0.2), [[0.0, cla(c2, 0.12)], [0.45, c2], [1.0, esc(c2, 0.42)]]))
			s.recorta(d)
			for i in 3:
				s.traco(Svg.curva(PackedVector2Array([b + Vector2(-0.45, -0.25 + i * 0.22), b + Vector2(0, -0.1 + i * 0.22), b + Vector2(0.45, -0.22 + i * 0.22)])), esc(c2, 0.55, 0.3), 0.04)
			s.fecha()
	if tipo in ["calca", "justa", "short"]:
		s.forma(Svg.reta([Vector2(-qu * 0.97, y(0.355)), Vector2(qu * 0.97, y(0.355)), Vector2(qu + 0.04, qy + 0.1), Vector2(qu * 0.9, qy + 0.5), Vector2(0.1, qy + 0.75), Vector2(-0.1, qy + 0.75), Vector2(-qu * 0.9, qy + 0.5), Vector2(-qu - 0.04, qy + 0.1)]), _pano(c2, qu))
		s.traco(Svg.curva(PackedVector2Array([Vector2(0, y(0.38)), Vector2(0.05, qy + 0.3), Vector2(0, qy + 0.75)])), esc(c2, 0.6, 0.6), 0.04)
	else:
		var cor := Color(ro.saia) if ro.has("saia") else (c2 if ro.t in ["blazer"] else c1)
		var fim: float = {"longa": 0.965, "media": 0.68, "franja": 0.62, "lapis": 0.68, "armada": 0.97}[tipo]
		var w: float = {"longa": 1.5, "media": 2.0, "franja": 1.45, "lapis": 0.92, "armada": 4.1}[tipo] * (1.0 + 0.12 * gord)
		var ini := y(0.285)
		var d := Svg.curva(PackedVector2Array([Vector2(-ci - 0.02, ini), Vector2(ci + 0.02, ini), Vector2(qu + (0.12 if tipo != "armada" else 1.2), y(0.4)), Vector2(lerpf(qu, w, 0.55 if tipo != "armada" else 0.85), y(lerpf(0.4, fim, 0.55))), Vector2(w, y(fim)), Vector2(w * 0.4, y(fim) + 0.16), Vector2(-w * 0.4, y(fim) + 0.12), Vector2(-w, y(fim)),
			Vector2(-lerpf(qu, w, 0.55 if tipo != "armada" else 0.85), y(lerpf(0.4, fim, 0.55))), Vector2(-qu - (0.12 if tipo != "armada" else 1.2), y(0.4))]), true, 0.14)
		s.forma(d, _pano(cor, w))
		s.recorta(d)
		_estampa(Rect2(-w, ini, w * 2, y(fim) - ini))
		for i in 9:
			var t := lerpf(-0.9, 0.9, i / 8.0)
			s.traco(Svg.curva(PackedVector2Array([Vector2(t * ci, y(0.31)), Vector2(t * lerpf(qu, w, 0.4), y(lerpf(0.4, fim, 0.4))), Vector2(t * w * 1.02, y(fim) + 0.1)])), esc(cor, 0.55, 0.34) if i % 2 else cla(cor, 0.4, 0.2), 0.08)
		s.fecha()
		_brilho(d, Rect2(-w, ini, w * 2, y(fim) - ini), ro.get("brilho", 0.0) * 0.7)
		if tipo == "franja":
			for i in 34:
				var x := lerpf(-w, w, i / 33.0)
				s.traco(Svg.reta([Vector2(x * 0.98, y(fim) - 0.1), Vector2(x * 1.03, y(fim) + 0.62)], false), cla(cor, 0.35), 0.035)


func _mao(p0: Vector2, dir: Vector2, l: float, punho: bool, palma := false) -> void:
	var n := Vector2(-dir.y, dir.x) * -l
	var q: float = lerpf(1.0, 0.86, fem) * (1.0 - 0.2 * p.get("crianca", 0.0))
	var cor := s.linear(p0 + n * 0.3, p0 - n * 0.3, [[0.0, r.pele], [1.0, r.sombra(0.35)]])
	if punho:
		var c := p0 + dir * 0.36 * q
		s.forma(Svg.curva(PackedVector2Array([p0 - n * 0.2 * q, c - n * 0.36 * q - dir * 0.05, c - n * 0.32 * q + dir * 0.32 * q, c + n * 0.28 * q + dir * 0.34 * q, c + n * 0.34 * q, p0 + n * 0.2 * q]), true), cor)
		for i in 3:
			var a := c - n * (0.18 - i * 0.18) * q + dir * 0.06
			s.traco(Svg.reta([a, a + dir * 0.24 * q], false), r.sombra(1.0, 0.45), 0.03)
		s.traco(Svg.curva(PackedVector2Array([c + n * 0.3 * q, c + n * 0.08 * q + dir * 0.1, c - n * 0.1 * q + dir * 0.02])), r.sombra(1.0, 0.5), 0.04)
		return
	var c := p0 + dir * 0.52 * q
	s.forma(Svg.curva(PackedVector2Array([p0 - n * 0.18 * q, c - n * 0.31 * q, c - n * 0.28 * q + dir * 0.18, c + n * 0.28 * q + dir * 0.18, c + n * 0.31 * q, p0 + n * 0.18 * q]), true), cor)
	for i in 4:
		var x := lerpf(-0.21, 0.21, i / 3.0) * q
		var abre := x * (0.9 if palma else 0.25)
		var comp: float = [0.62, 0.72, 0.68, 0.52][i] * q
		var a := c + n * x + dir * 0.1
		s.forma(Svg.fita(PackedVector2Array([a, a + (dir * 0.5 + n * abre * 0.5) * comp, a + (dir + n * abre) * comp]), PackedFloat32Array([0.16 * q, 0.15 * q, 0.1 * q])), cor)
		if i > 0:
			s.traco(Svg.reta([a - n * 0.075 * q + dir * 0.02, a - n * 0.075 * q + dir * 0.4 * comp], false), r.sombra(1.0, 0.4), 0.022)
	var pol := p0 + dir * 0.28 * q + n * 0.22 * q
	s.forma(Svg.fita(PackedVector2Array([pol, pol + dir * 0.28 * q + n * (0.3 if palma else 0.14) * q, pol + dir * 0.52 * q + n * (0.42 if palma else 0.12) * q]), PackedFloat32Array([0.2 * q, 0.17 * q, 0.1 * q])), cor)


## Braço nu: começa na cor exata do colo iluminado, para o ombro não virar emenda, e volta à pele do antebraço no cotovelo.
func _pele_braco(l: float, o: Vector2, b: Vector2) -> String:
	var t := Vector2(_colo.get_size())
	var soma := Vector3.ZERO
	var n := 0
	for i in 5:
		for j in 4:
			var q := (Vector2(l * (so - 0.62 + i * 0.05), 2.0 + j * 0.12) - COLO.position) / COLO.size * t
			if q.x < 0 or q.y < 0 or q.x >= t.x or q.y >= t.y: continue
			var c := _colo.get_pixelv(Vector2i(q))
			if c.a < 0.9: continue
			soma += Vector3(c.r, c.g, c.b)
			n += 1
	var base := pele if n == 0 else Color(soma.x / n, soma.y / n, soma.z / n)
	return s.linear(o + Vector2(0, -0.1), b, [[0.0, base], [0.55, base.lerp(pele, 0.35)], [1.0, pele.lerp(Fisico.sombra(pele, 0.3), 0.2 if l * luz > 0 else 0.8)]])


func _bracos() -> void:
	if s.molde:
		Membros.bracos(self)
		return
	var sem: bool = ro.t in ["gala", "vestido", "regata"]
	var curta: bool = ro.t in ["camiseta", "polo", "esporte", "sari"]
	var larga: bool = ro.t in ["quimono", "manto"]
	var pele_ := s.linear(Vector2(-so, 0), Vector2(so, 0), [[0.0, r.pele], [1.0, r.sombra(0.3)]])
	var fino_: float = (1.0 - 0.14 * p.idoso) * (1.0 - 0.14 * p.get("crianca", 0.0))
	var br := lerpf(0.345, 0.262, fem) * fino_ * (1.0 + 0.3 * gord + 0.35 * mus)
	var ante := lerpf(0.29, 0.22, fem) * fino_ * (1.0 + 0.2 * gord + 0.18 * mus)
	var pulso := lerpf(0.185, 0.145, fem)
	var manga := c1
	if ro.t == "colete":
		manga = c3
	elif ro.t == "armadura":
		manga = c2
	var folga: float = {"terno": 0.12, "smoking": 0.12, "blazer": 0.1, "sobretudo": 0.18, "couro": 0.15, "jaleco": 0.15, "moletom": 0.18, "espacial": 0.3, "quimono": 0.24, "farda": 0.1, "tatico": 0.08, "heroi": 0.0, "epoca": 0.14, "tunica": 0.18, "toga": 0.1}.get(ro.t, 0.08)
	if ro.has("moda"):
		if ro.moda == "varsity": manga = c3
		if ro.moda in ["capuz", "varsity", "bomber", "track"]: folga = 0.205
		if ro.moda == "canelado": folga = 0.035
	for l in [-1.0, 1.0]:
		var ang: Array = pose.get("be" if l < 0 else "bd", [9, 8])
		var o := Vector2(l * (so - br * 1.04 + (0.13 if ro.t in ["terno", "smoking", "blazer", "sobretudo", "farda"] and not ro.has("moda") else 0.0)), 2.12)   # a ombreira empurra a manga
		var b := o + _dir(l, ang[0]) * tot * 0.168
		var c := b + _dir(l, ang[0] - ang[1]) * tot * 0.148
		var topo := o - _dir(l, minf(ang[0], 60.0)) * br * 0.62
		var linha := PackedVector2Array([topo, o - _dir(l, ang[0]) * br * 0.3, o.lerp(b, 0.12), o.lerp(b, 0.45), b, b.lerp(c, 0.4), c])
		s.forma(Svg.fita(linha, PackedFloat32Array([br * 0.5, br * 1.6, br * 2.0, br * 2.0, ante * 1.9, ante * 2.05, pulso * 2])), _pele_braco(l, o, b) if sem and r.fino and _colo else pele_)
		_mao(c - (c - b).normalized() * 0.04, (c - b).normalized(), l, pose.get("punho", false), pose.get("palma", 0) == l)
		if sem:
			if ro.has("moda"): Moda.pulso(self, b, c, l, pulso)
			if ro.t == "regata":
				s.borrao(o.lerp(b, 0.4) + Vector2(l * 0.02, 0), br * 0.6, 0.5, r.claro(0.4, 0.25))
			continue
		var li := linha
		var f2 := folga * 2.0
		var w := PackedFloat32Array([br * 0.6, br * 1.7 + folga, br * 2.05 + f2, br * 2.05 + f2, ante * 2.0 + f2, ante * 2.0 + f2, pulso * 2 + folga * 1.6 + 0.08])
		li[0] = topo - _dir(l, minf(ang[0], 60.0)) * folga * 0.5
		if curta:
			li = PackedVector2Array([li[0], linha[1], linha[2], o.lerp(b, 0.4), o.lerp(b, 0.72)]); w = PackedFloat32Array([br * 0.6, br * 1.7 + 0.08, br * 2.05 + 0.14, br * 2.1 + 0.2, br * 2.0 + 0.3])
		elif larga:
			w = PackedFloat32Array([br * 0.6, br * 1.8 + 0.1, br * 2 + 0.3, br * 2 + 0.55, ante * 2 + 0.95, ante * 2 + 1.25, pulso * 2 + 1.35])
			li[6] = b.lerp(c, 0.94)
		else:
			li[6] = b.lerp(c, 0.97)
		var d := Svg.fita(li, w)
		var nrm := Vector2(1, 0) * (br + folga)
		s.forma(d, s.linear(o + nrm * luz, o - nrm * luz, [[0.0, cla(manga, 0.16)], [0.45, manga], [1.0, esc(manga, 0.4)]]))
		s.recorta(d)
		_estampa(Rect2(minf(o.x, minf(b.x, c.x)) - 0.6, minf(o.y, minf(b.y, c.y)) - 0.6, absf(o.x - b.x) + absf(b.x - c.x) + 1.3, tot * 0.33))
		if r.fino:
			_vincos("manga", Rect2(minf(o.x, minf(b.x, c.x)) - br - 0.3, minf(o.y, minf(b.y, c.y)) - 0.7, absf(o.x - b.x) + absf(b.x - c.x) + br * 2 + 0.6, maxf(absf(c.y - o.y), absf(b.y - o.y)) + 1.2), 0.13 if ro.has("moda") else 0.75)
		if ro.has("moda"): Moda.manga(self, o, b, c, l, manga, curta, li[-1], w[-1])
		if not curta and not r.fino:
			for i in 4:
				var q := b + (b - o).normalized() * (i - 1.6) * 0.22
				var t := (b - o).normalized().orthogonal() * (ante + folga)
				s.traco(Svg.curva(PackedVector2Array([q - t, q + (b - o).normalized() * 0.1, q + t])), esc(manga, 0.55, 0.32), 0.045)
		s.fecha()
		if curta and ro.has("moda"): Moda.pulso(self, b, c, l, pulso)
		if not r.fino: s.traco(d, esc(manga, 0.65, 0.4), 0.03)
		var fim := (c - b).normalized()
		if ro.t in ["terno", "smoking"]:
			var t := fim.orthogonal() * (pulso + 0.1)
			s.traco(Svg.reta([li[6] - t + fim * 0.03, li[6] + t + fim * 0.03], false), Color("f3f1ec"), 0.1)
		elif ro.t in ["armadura"]:
			s.forma(Svg.curva(PackedVector2Array([Vector2(l * (so - 0.72), 1.62), Vector2(l * (so + 0.1), 1.62), Vector2(l * (so + 0.4), 2.2), Vector2(l * (so + 0.2), 2.75), Vector2(l * (so - 0.55), 2.5)]), true), s.linear(Vector2(l * (so - 0.7), 1.6), Vector2(l * (so + 0.4), 2.7), [[0.0, cla(c1, 0.5)], [0.5, c1], [1.0, esc(c1, 0.5)]]))
			s.forma(Svg.fita(PackedVector2Array([b.lerp(c, 0.15), b.lerp(c, 0.5), b.lerp(c, 0.95)]), PackedFloat32Array([ante * 2.3, ante * 2.3, pulso * 2.7])), s.linear(b + Vector2(-0.4, 0), b + Vector2(0.4, 0), [[0.0, cla(c1, 0.4)], [0.5, c1], [1.0, esc(c1, 0.5)]]))
		elif ro.t == "heroi" or ro.t == "espacial":
			s.forma(Svg.fita(PackedVector2Array([b.lerp(c, 0.45), b.lerp(c, 0.75), b.lerp(c, 1.02)]), PackedFloat32Array([ante * 2.3 + folga, ante * 2.1 + folga, pulso * 2.6 + folga])), _pano(c3, 1.5))

## Enquadramentos prontos. busto: cartão; meio: cartaz; inteiro: ficha com régua.
static func quadro(tipo: String, tot_ := 15.4) -> Rect2:
	match tipo:
		"rosto": return Rect2(-1.35, -1.55, 2.7, 3.24)
		"cara": return Rect2(-1.12, -1.26, 2.24, 2.52)     # miniatura: só a cabeça, sem ar em volta
		"peito": return Rect2(-1.95, -1.32, 3.9, 3.6)      # miniatura deitada: cabeça, ombros e a gola da roupa
		"busto": return Rect2(-2.1, -1.75, 4.2, 5.04)
		"retrato": return Rect2(-1.66, -1.55, 3.32, 4.15)
		"cartao": return Rect2(-1.6, -1.45, 3.2, 4.5)   # com o nome por cima do peito
		"meio": return Rect2(-3.2, -1.8, 6.4, 9.0)
		"pescoco": return Rect2(-0.74, 0.62, 1.48, 1.6)       # do queixo à clavícula
		"colo": return Rect2(-1.42, -1.12, 2.84, 3.28)     # da testa ao peito: colar, lenço e tatuagem no pescoço
		"chapeu": return Rect2(-1.42, -1.92, 2.84, 3.26)   # com folga em cima para a cartola
		"roupa": return Rect2(-2.5, -1.3, 5.0, 6.9)       # miniatura em pé: da cabeça ao quadril, com a roupa inteira de cima
	return Rect2(-3.4, -1.9, 6.8, tot_ + 1.4)
