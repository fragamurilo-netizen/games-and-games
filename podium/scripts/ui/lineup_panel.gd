extends RefCounted
## Leitura da escalação de campo. A nota é a mesma usada pelo seletor
## de melhor time. A prioridade do banco também considera o vigor atual.

const SHAPES := {
	"4-3-3": ["Pontas abertos", "Dois meias apoiam os pontas. O volante protege a saída."],
	"4-4-2": ["Duas linhas de quatro", "Os meias fecham os lados e a dupla de ataque divide a área."],
	"4-2-3-1": ["Meia entre as linhas", "Dois volantes protegem a defesa. O meia procura o centroavante."],
	"3-5-2": ["Alas nos corredores", "Os alas dão largura e três zagueiros sustentam o avanço."],
	"5-4-1": ["Cobertura defensiva", "Cinco atrás. Os meias precisam encostar no atacante na saída."]
}
const ROLES := {
	"GOL": ["Goleiro", "Protege a meta e inicia a saída."],
	"ZAG": ["Zagueiro", "Fecha o centro e cobre a última linha."],
	"LE": ["Lateral esquerdo", "Apoia por fora e cobre a esquerda."],
	"LD": ["Lateral direito", "Apoia por fora e cobre a direita."],
	"VOL": ["Volante", "Protege a zaga e oferece o passe de volta."],
	"MC": ["Meia central", "Aproxima os setores e gira o jogo."],
	"MEI": ["Meia ofensivo", "Recebe entre as linhas e aciona a área."],
	"ME": ["Meia esquerdo", "Fecha a esquerda e apoia o ataque."],
	"MD": ["Meia direito", "Fecha a direita e apoia o ataque."],
	"ALE": ["Ala esquerdo", "Dá largura e recompõe pela esquerda."],
	"ALD": ["Ala direito", "Dá largura e recompõe pela direita."],
	"PE": ["Ponta esquerdo", "Abre o campo e ataca a diagonal."],
	"PD": ["Ponta direito", "Abre o campo e ataca a diagonal."],
	"CA": ["Centroavante", "Ataca as costas da defesa e finaliza."]
}
const NATURAL := {"goleiro": "Gol", "defensor": "Zaga", "lateral": "Lateral", "meio": "Meio", "atacante": "Ataque"}


static func bench(match_: TeamSport, shape: String, roster: Array, slot: int) -> Array:
	var choices := []
	var total: int = match_.M[0].size()
	if slot < 0 or slot >= total:
		return choices
	var role := Escalacao.funcao(match_.ev, shape, slot)
	for i in range(total, roster.size()):
		if match_.trocas.reason(slot, i, roster) != "":
			continue
		var candidate: Dictionary = roster[i]
		var gas := match_.folego_de(candidate)
		var rating := Escalacao.nota(candidate, role)
		var fit := str(candidate.get("funcao", "")) == role
		var score := rating + 12.0 * (gas - 1.0) + (3.0 if fit else 0.0)
		choices.append({"index": i, "rating": rating, "gas": gas, "score": score, "fit": fit})
	choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.score > b.score if a.score != b.score else a.index < b.index)
	return choices


## Da esquerda para a direita, quem ficaria na vaga depois da troca e
## quem a ocupa agora. A comparação independe da ordem dos dois cliques.
static func preview(selected: int, marked: int, starters: int) -> Vector3i:
	if marked < 0 or marked == selected:
		return Vector3i(selected, -1, selected if selected < starters else -1)
	if marked >= starters and selected < starters:
		return Vector3i(marked, selected, selected)
	return Vector3i(selected, marked, marked if marked < starters else -1)


static func shape_header(h: Hud, formation: String, x: float, width: float) -> void:
	if not SHAPES.has(formation):
		return
	var labels: Array = SHAPES[formation]
	h.text(Vector2(x, 71), formation + "   /   " + str(labels[0]), 26, Hud.TEAL, "destaque", -1, 0, width)
	h.text(Vector2(x, 105), str(labels[1]), 20, Hud.WHITE, "texto_forte", -1, 0, width)


static func gas_color(gas: float) -> Color:
	return Hud.TEAL if gas > 0.6 else (Hud.GOLD if gas > 0.35 else Hud.CORAL)


static func natural(p: Dictionary) -> String:
	return str(NATURAL.get(p.get("funcao", ""), "Linha"))


static func describe(ev: Dictionary, shape: String, candidate: Dictionary, slot: int) -> Array:
	if slot < 0:
		return ["Reserva   ·   " + natural(candidate), "Marque um titular para comparar a vaga."]
	var code := Escalacao.vaga(ev, shape, slot)
	var job: Array = ROLES.get(code, [code, ""])
	var fit := str(candidate.get("funcao", "")) == Escalacao.funcao(ev, shape, slot)
	return [str(job[0]) + ("   ·   Natural" if fit else "   ·   Adaptação"), job[1]]
