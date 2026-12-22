extends RefCounted
## Perfil lateral. Os pontos ficam na referência local. A distância entre
## o topo e o queixo define a escala. O eixo orelha–olho orienta o desenho
## mesmo se a foto estiver espelhada ou com a cabeça um pouco inclinada.
const LABELS := ["Eixo do olhar", "Altura", "Nariz", "Queixo", "Lábios", "Orelha"]
const HELP := [
	"Do centro do ouvido ao canto externo do olho. Se o atleta olha para a esquerda, inverta o perfil.",
	"Do topo do crânio até a base do queixo. Desconte o cabelo.",
	"Da raiz do nariz, entre os olhos, até a ponta do nariz.",
	"Da ponta do lábio inferior ao ponto mais avançado do queixo.",
	"Do alto do lábio superior à base do inferior, com a boca relaxada.",
	"Da borda superior da orelha à base do lóbulo.",
]
const SOURCE := {"orbit":0, "tip":2, "bridge":2, "chin":3, "lips":4, "ears":5}


static func guides(bounds: Rect2i) -> Array[Vector2]:
	var out: Array[Vector2] = []
	# Os marcadores iniciais são só uma régua para o ajuste manual.
	for v: Vector2 in [Vector2(.39,.39),Vector2(.64,.39),Vector2(.49,.05),Vector2(.66,.72),
			Vector2(.69,.385),Vector2(.768,.485),Vector2(.715,.597),Vector2(.69,.68),
			Vector2(.72,.552),Vector2(.71,.606),Vector2(.39,.307),Vector2(.39,.485)]:
		out.append(Vector2(bounds.position) + v * Vector2(bounds.size))
	return out


static func axes(p: Array[Vector2]) -> Array[Vector2]:
	var facing := (p[1] - p[0]).normalized()
	var down := Vector2(-facing.y, facing.x)
	if down.dot(p[3] - p[2]) < 0.0:
		down = -down
	return [facing, down]


static func issue(p: Array[Vector2]) -> String:
	var basis := axes(p)
	var h := (p[3] - p[2]).dot(basis[1])
	if h < 42.0 or p[0].distance_to(p[1]) / h < .15 or p[0].distance_to(p[1]) / h > .68:
		return "Confira o eixo do olhar e a altura da cabeça."
	var nose := (p[5] - p[4]) / h
	if nose.dot(basis[0]) < .02 or nose.dot(basis[0]) > .26 or nose.dot(basis[1]) < .04 or nose.dot(basis[1]) > .33:
		return "Confira a raiz e a ponta do nariz."
	for i in [3, 4, 5]:
		var length := (p[2*i+1] - p[2*i]).dot(basis[1]) / h
		if length < .012 or length > (.17 if i == 4 else .44):
			return "Confira os pontos de " + String(LABELS[i]).to_lower() + "."
	return ""


static func measure(p: Array[Vector2]) -> Dictionary:
	if issue(p) != "":
		return {}
	var basis := axes(p)
	var h := (p[3] - p[2]).dot(basis[1])
	var nose := (p[5] - p[4]) / h
	var chin := (p[7] - p[6]) / h
	var result := {
		"tip": (nose.dot(basis[0]) - .115) / .07,
		"bridge": (nose.dot(basis[1]) - .16) / .075,
		"chin": (chin.dot(basis[0]) + .035) / .085,
		"orbit": ((p[4] - p[1]).dot(basis[0]) / h - .07) / .055,
		"lips": ((p[9] - p[8]).dot(basis[1]) / h - .075) / .04,
		"ears": ((p[11] - p[10]).dot(basis[1]) / h - .27) / .10,
	}
	for k: String in result:
		result[k] = clampf(result[k], -1.0, 1.0)
	return result
