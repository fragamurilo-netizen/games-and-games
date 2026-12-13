class_name FightSkills
extends RefCounted
## Uma técnica usa três fundamentos. A ficha usa os valores em repouso e o motor
## recalcula com o fôlego, as lesões e o plano daquele instante. Não há nota salva.

const GROUPS := [
	["Trocação", ["jab", "serie", "contra", "chute", "esquiva"]],
	["Clinch e quedas", ["grade", "entrada", "emenda", "base"]],
	["Chão", ["controle", "levantar", "gnp", "encaixe", "escape"]],
]
const NAMES := {
	"jab": "Jab e distância", "serie": "Combinações", "contra": "Contragolpe",
	"chute": "Chute em movimento", "esquiva": "Defesa de socos",
	"grade": "Controle no clinch", "entrada": "Entrada nas pernas",
	"emenda": "Quedas em cadeia", "base": "Defesa da entrada",
	"controle": "Pressão por cima", "levantar": "Voltar em pé",
	"gnp": "Golpes por cima", "encaixe": "Encaixar a chave", "escape": "Escapar da chave",
}
const KEYS := {
	"jab": ["maos", "movimentacao", "velocidade"],
	"serie": ["maos", "velocidade", "cardio"],
	"contra": ["maos", "qi", "defesa"],
	"chute": ["chutes", "movimentacao", "velocidade"],
	"esquiva": ["defesa", "qi", "movimentacao"],
	"grade": ["clinch", "forca", "cardio"],
	"entrada": ["queda", "velocidade", "movimentacao"],
	"emenda": ["queda", "clinch", "cardio"],
	"base": ["def_queda", "movimentacao", "qi"],
	"controle": ["por_cima", "clinch", "forca"],
	"levantar": ["por_baixo", "movimentacao", "cardio"],
	"gnp": ["por_cima", "maos", "potencia"],
	"encaixe": ["finalizacao", "qi", "cardio"],
	"escape": ["def_finalizacao", "qi", "coracao"],
}


static func mix(main: float, support: float, extra: float) -> float:
	# Mesmo com preparo excelente, técnica ruim continua ruim.
	return main + clampf(0.25 * (support - main) + 0.15 * (extra - main), -8.0, 8.0)


static func rating(f: Fighter, id: String) -> float:
	var keys: Array = KEYS[id]
	return mix(f.a(keys[0]), f.a(keys[1]), f.a(keys[2]))
