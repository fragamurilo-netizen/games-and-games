extends RefCounted
## Frase de armas: quem tem a prioridade no florete e no sabre, e por quê. Não sabe de corpo nem de tela, só da ordem das
## ações, como o árbitro. Quem começa o ataque manda; a parada passa a vez para a resposta; um ataque que termina sem
## chegar devolve a frase; a ponta em linha feita antes do ataque vale mais do que ele, até alguém bater na lâmina.

const PRAZO := 0.55                # segundos que a resposta tem para sair depois da parada

var dono := -1                     # 0, 1 ou ninguém
var por := ""                      # ataque, resposta ou linha
var desde := -10.0
var prazo := 0.0
var saiu := false                  # a resposta já partiu: não expira mais
var junto := false                 # ataques simultâneos
var outro := ""                    # o que fez quem não tem a prioridade: contra, remise ou ""


func zera() -> void:
	dono = -1
	por = ""
	saiu = false
	junto = false
	outro = ""


## i começou um ataque. folga: diferença de tempo em que dois ataques contam como um só.
func ataca(i: int, t: float, folga: float) -> void:
	if dono == 1 - i:
		if por == "ataque" and t - desde <= folga:
			junto = true
		else:
			outro = "remise" if por == "resposta" else "contra"
		return
	if dono == i and por == "resposta":
		saiu = true
		return
	dono = i
	por = "ataque"
	desde = t
	junto = false
	outro = ""


func parou(defensor: int) -> void:
	dono = defensor
	por = "resposta"
	prazo = PRAZO
	saiu = false
	junto = false
	outro = ""


func linha(i: int, t: float) -> void:
	if dono == -1:
		dono = i
		por = "linha"
		desde = t


## i terminou a ação sem tocar, ou recolheu o braço.
func acabou(i: int) -> void:
	if dono == i:
		zera()


func passa(dt: float) -> void:
	if por == "resposta" and not saiu:
		prazo -= dt
		if prazo <= 0.0:
			zera()


## luz: "" nada, "cor" no alvo, "branca" fora dele. Devolve [quem marca ou -1, a frase em uma linha].
func julga(luz: Array, nomes: Array) -> Array:
	var cor := [luz[0] == "cor", luz[1] == "cor"]
	var dupla: bool = luz[0] != "" and luz[1] != ""
	if not dupla:
		var i := 0 if luz[0] != "" else 1
		if not cor[i]:
			return [-1, "%s tocou fora do alvo: luz branca, sem ponto" % nomes[i]]
		return [i, _sozinho(i, nomes)]
	if junto:
		return [-1, "Ataques simultâneos: ninguém marca"]
	if dono == -1:
		return [-1, "Os dois sem prioridade: ninguém marca"]
	var d := dono
	var que: String = {"ataque": "Ataque", "resposta": "Parada e resposta", "linha": "Ponta em linha"}[por]
	if not cor[d]:
		return [-1, "%s de %s fora do alvo: a frase para, sem ponto" % [que, nomes[d]]]
	var fim: String = {"contra": "o contra-ataque", "remise": "a remise"}.get(outro, "o toque")
	return [d, "%s de %s vale; %s de %s chega sem prioridade" % [que, nomes[d], fim, nomes[1 - d]]]


func _sozinho(i: int, nomes: Array) -> String:
	if dono == i:
		return "%s de %s" % [{"ataque": "Ataque", "resposta": "Parada e resposta", "linha": "Ponta em linha"}[por], nomes[i]]
	if dono == 1 - i:
		return "%s de %s: o adversário não chegou" % [{"contra": "Contra-ataque", "remise": "Remise"}.get(outro, "Toque"), nomes[i]]
	return "Ataque de %s" % nomes[i]
