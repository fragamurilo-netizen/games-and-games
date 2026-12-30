extends RefCounted
## Recorte de apresentação das crônicas. O documento do mundo real permanece
## intacto ao trocar de carreira e os IDs das súmulas continuam válidos.
const PERIODS := {
	1993:["Os torneios de uma noite", "Oito atletas disputavam o título na mesma noite. A primeira geração mostrou quanto uma finalização podia pesar contra rivais maiores."],
	1997:["Regras em construção", "As transmissões perderam espaço. As categorias de peso, as luvas e os rounds começaram a dar forma ao esporte."],
	2001:["Regras unificadas", "A nova direção levou o esporte às comissões atléticas. Com regulamento comum, as arenas voltaram a receber grandes disputas."],
	2005:["A virada na televisão", "A final de uma competição de novatos levou o MMA a milhões de casas. Vieram as primeiras estrelas das grandes noites pagas."],
	2011:["Um esporte global", "As disputas chegaram à televisão aberta e nasceram as primeiras categorias femininas da liga. Os campeões passaram a defender seus cinturões em vários continentes."],
	2016:["A busca por dois cinturões", "O primeiro título simultâneo em duas categorias mudou as ambições de uma geração. Os testes antidoping passaram a acontecer também fora das competições."],
	2020:["Arenas sem público", "As arquibancadas ficaram vazias e as equipes viajaram para uma ilha. Sem a torcida, dava para ouvir os técnicos do lado oposto."],
	2023:["Uma nova geração", "Novos campeões tomaram as categorias mais disputadas. As ligas rivais trouxeram novos desafios para a próxima temporada."]
}

# Nas crônicas antigas há menções abreviadas que não existem no elenco.
# edicao_loja: inicio
const SHORT := {
	"Pantoja":"Alexandre Pantoja", "Cruz":"Dominick Cruz", "McGregor":"Conor McGregor",
	"Topuria":"Ilia Topuria", "St-Pierre":"Georges St-Pierre", "Rousey":"Ronda Rousey",
	"Royce":"Royce Gracie", "Fedor":"Fedor Emelianenko", "Ken":"Ken Shamrock",
	"Khabib":"Khabib Nurmagomedov", "Takayama":"Yoshihiro Takayama",
	"Shogun":"Maurício Rua", "Hélio Gracie":"Hélio Gracie"
}
# edicao_loja: fim
static var _terms: RegEx


static func text(line: String) -> String:
	if line == "":
		return ""
	var masked := MirrorWorld.mask(line)
	if SHORT.is_empty():
		return masked
	if _terms == null:
		_terms = RegEx.create_from_string("\\b(?:\\Q" + "\\E|\\Q".join(SHORT.keys()) + "\\E)\\b")
	var parts := PackedStringArray()
	var offset := 0
	for hit: RegExMatch in _terms.search_all(masked):
		var full := String(SHORT[hit.get_string()])
		var name := MirrorWorld.athlete(full)
		if name == full:
			name = I18n.t("um veterano")
		parts.append(masked.substr(offset, hit.get_start() - offset))
		parts.append(name)
		offset = hit.get_end()
	if offset > 0:
		masked = "".join(parts) + masked.substr(offset)
	return masked.replace("Zuffa", I18n.t("direção")).replace("WSOF", I18n.t("liga anterior"))


static func periods(source: Array) -> Array:
	var out := []
	for original: Dictionary in source:
		var period: Array = PERIODS[int(original.de)]
		out.append({"de":original.de, "ate":original.ate, "nome":I18n.t(period[0]), "texto":I18n.t(period[1])})
	return out


static func organization(source: Dictionary) -> Dictionary:
	return {"fundacao":source.fundacao, "pres_de":source.pres_de, "presidente":MirrorWorld.athlete(source.presidente),
		"fundador":"%s e %s" % [MirrorWorld.athlete("Art Davie"), MirrorWorld.athlete("Rorion Gracie")],
		"donos":I18n.t("grupo de investidores desde 2001"),
		"texto":I18n.t("A primeira edição reuniu oito lutadores de estilos diferentes em Denver. Em 2001, a nova direção adotou regras unificadas. Hoje a liga recebe campeões de todo o mundo.")}
