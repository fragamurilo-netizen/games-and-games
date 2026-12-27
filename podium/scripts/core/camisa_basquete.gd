class_name CamisaBasquete
extends RefCounted
## O uniforme de basquete de cada seleção: qual das cinco laterais (kit_basket.gdshaderinc), a largura do debrum e as cores
## de letra, tira e painel sobre a camisa da vez. Letras em bloco de cantos cortados, nome reto no peito e em arco nas costas.
## As cores seguem as seleções de verdade; escudo e fornecedor são os do jogo.

const LATERAIS := {-1: "Da seleção", 0: "Tira canelada", 1: "Faixas em curva", 2: "Lisa", 3: "Barra em onda", 4: "Painel cheio"}
const DEBRUM := [0.0190, 0.0165, 0.0105, 0.0125, 0.0140]

## Para cada cor de camisa da seleção (a primeira ou a segunda do país): lateral, camisa, tira, painel, debrum e letra.
const SELECOES := {
	"BRA": [[0, "#fdc413", "#1c46a8", "#0c7a3c", "#1c46a8", "#1c46a8"], [1, "#0a5b38", "#fbd02c", "#fbd02c", "#fbd02c", "#fbd02c"]],
	"AUS": [[2, "#fcc419", "#0b4a33", "#0b4a33", "#0b4a33", "#0b4a33"], [1, "#0b4a33", "#fcc419", "#fcc419", "#fcc419", "#fcc419"]],
	"USA": [[4, "#1b2a57", "#bf1230", "#f5f6f8", "#f5f6f8", "#f5f6f8"], [4, "#c3142d", "#1b2a57", "#f5f6f8", "#1b2a57", "#f5f6f8"]],
	"FRA": [[3, "#1d3a8c", "#12234f", "#d8232f", "#f5f6f8", "#f5f6f8"], [3, "#f3f4f6", "#1d3a8c", "#d8232f", "#1d3a8c", "#1d3a8c"]],
	"ESP": [[4, "#b8162b", "#f6bd1b", "#17233f", "#f6bd1b", "#f6bd1b"], [1, "#f6bd1b", "#b8162b", "#b8162b", "#b8162b", "#b8162b"]],
	"ARG": [[4, "#7db7e0", "#f5f6f8", "#1b3b6f", "#f5f6f8", "#1b3b6f"], [4, "#f5f6f8", "#7db7e0", "#1b3b6f", "#1b3b6f", "#1b3b6f"]],
	"CAN": [[3, "#c91b2b", "#17181c", "#f5f6f8", "#f5f6f8", "#f5f6f8"], [3, "#f5f6f8", "#c91b2b", "#17181c", "#c91b2b", "#c91b2b"]],
	"SRB": [[0, "#c0303b", "#16315e", "#f5f6f8", "#16315e", "#f5f6f8"], [0, "#16315e", "#c0303b", "#f5f6f8", "#c0303b", "#f5f6f8"]],
	"GER": [[4, "#f3f4f6", "#17181c", "#cf1f2b", "#17181c", "#17181c"], [4, "#17181c", "#cf1f2b", "#f2b632", "#f2b632", "#f5f6f8"]],
	"LTU": [[2, "#f7b51d", "#0c6143", "#b3282f", "#0c6143", "#0c6143"], [2, "#0c6143", "#f7b51d", "#b3282f", "#f7b51d", "#f7b51d"]],
	"SLO": [[3, "#f3f4f6", "#1a5fa8", "#dc2a32", "#1a5fa8", "#1a5fa8"], [3, "#1a5fa8", "#12407a", "#dc2a32", "#f5f6f8", "#f5f6f8"]],
	"JPN": [[2, "#f3f4f6", "#b9182f", "#1a1f36", "#b9182f", "#1a1f36"], [3, "#b9182f", "#1a1f36", "#f5f6f8", "#f5f6f8", "#f5f6f8"]],
	"CHN": [[1, "#c9182a", "#f8c927", "#f8c927", "#f8c927", "#f5f6f8"], [1, "#f8c927", "#c9182a", "#c9182a", "#c9182a", "#c9182a"]],
	"NGR": [[3, "#0c7f51", "#0a4a32", "#f5f6f8", "#f5f6f8", "#f5f6f8"], [3, "#f3f4f6", "#0c7f51", "#0a4a32", "#0c7f51", "#0c7f51"]],
	"GRE": [[0, "#1660ad", "#f5f6f8", "#123a70", "#f5f6f8", "#f5f6f8"], [0, "#f3f4f6", "#1660ad", "#123a70", "#1660ad", "#1660ad"]],
	"ITA": [[2, "#1c64b4", "#f5f6f8", "#0f7a45", "#f5f6f8", "#f5f6f8"], [2, "#f3f4f6", "#1c64b4", "#0f7a45", "#1c64b4", "#1c64b4"]],
	"PUR": [[4, "#d81e2c", "#1d49b8", "#f5f6f8", "#f5f6f8", "#f5f6f8"], [4, "#f3f4f6", "#d81e2c", "#1d49b8", "#1d49b8", "#1d49b8"]],
	"SSD": [[1, "#17181c", "#d0252d", "#0e7d3a", "#d0252d", "#f5f6f8"], [1, "#d0252d", "#17181c", "#0e7d3a", "#17181c", "#f5f6f8"]],
}

## O nome no peito, na língua da seleção, como nas camisas de verdade. Quem não está aqui usa o nome em português.
const PEITO := {"FRA": "FRANCE", "ESP": "ESPAÑA", "ITA": "ITALIA", "GER": "GERMANY", "JPN": "JAPAN", "CHN": "CHINA", "SRB": "SERBIA", "GRE": "HELLAS",
	"LTU": "LIETUVA", "SLO": "SLOVENIJA", "NGR": "NIGERIA", "CAN": "CANADA", "PUR": "PUERTO RICO", "SSD": "S. SUDAN", "USA": "USA", "GBR": "GREAT BRITAIN", "MEX": "MÉXICO",
	"DOM": "DOMINICANA", "CRO": "HRVATSKA", "LAT": "LATVIJA", "POL": "POLSKA", "CZE": "CZECHIA", "FIN": "FINLAND", "SWE": "SVERIGE", "NZL": "NEW ZEALAND", "KOR": "KOREA",
	"TUR": "TÜRKİYE", "SEN": "SENEGAL", "EGY": "EGYPT", "MNE": "CRNA GORA", "BEL": "BELGIUM", "HUN": "HUNGARY", "NED": "NEDERLAND", "PHI": "PILIPINAS", "VEN": "VENEZUELA", "URU": "URUGUAY"}


static func _luz(c: Color) -> float:
	return c.r * 0.30 + c.g * 0.59 + c.b * 0.11


## Primeira cor que se lê sobre a camisa, das do país para o branco e o azul-noite.
static func _legivel(a: Color, lista: Array[Color]) -> Color:
	for c in lista:
		if absf(_luz(c) - _luz(a)) > 0.30:
			return c
	return Color("#f5f6f8") if _luz(a) < 0.5 else Color("#16203a")


static func veste(k: Dictionary, cod: String, tons: Array[Color], lateral := -1) -> void:
	var a := tons[0]
	var linha: Array = []
	for i in 2:
		# a camisa trocada por causa do adversário sai da tabela e usa a regra geral
		if SELECOES.has(cod) and a.is_equal_approx(Person.col(cod, i)):
			linha = SELECOES[cod][i]
	var modelo: int
	if linha.is_empty():
		modelo = posmod(hash("quadra:" + cod), 5)
		var letra := _legivel(a, [tons[1], tons[2]])
		k.merge({"top_col": a, "bot_col": a, "top_col2": tons[1], "top_col3": letra if modelo == 0 and tons[2].is_equal_approx(a) else tons[2], "trim_col": _legivel(a, [tons[1], tons[2]]), "text_col": letra}, true)
	else:
		modelo = linha[0]
		k.merge({"top_col": Color(str(linha[1])), "bot_col": Color(str(linha[1])), "top_col2": Color(str(linha[2])), "top_col3": Color(str(linha[3])),
			"trim_col": Color(str(linha[4])), "text_col": Color(str(linha[5]))}, true)
	if lateral >= 0:
		modelo = lateral
	k["bot_col2"] = k["top_col3"] if modelo == 0 else k["top_col2"]
	k.merge({"basq": modelo, "trim_w": DEBRUM[modelo], "nome_arco": 1.1 if modelo == 4 else 0.0, "letra_bloco": true, "num_estilo": 1, "bot_pattern": 0,
		"glyphs": AthleteBody.glyphs(true)}, true)
