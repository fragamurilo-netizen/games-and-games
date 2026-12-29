extends RefCounted
## Ossos do corpo gerado (60). Os 19 primeiros são os de sempre (a animação, o ragdoll e quem lê
## os índices continuam iguais); depois vêm rosto (mandíbula, olhos, pálpebras, sobrancelhas, cantos
## da boca), dedos dos pés e as três falanges de cada dedo das mãos.
## Todo osso descansa sem giro (base identidade) e com a posição relativa ao pai.

enum { RAIZ, COLUNA, PEITO, PESCOCO, CABECA, OMBRO_E, BRACO_E, ANTEBRACO_E, MAO_E, OMBRO_D, BRACO_D, ANTEBRACO_D, MAO_D, COXA_E, CANELA_E, PE_E, COXA_D, CANELA_D, PE_D,
	MANDIBULA, OLHO_E, OLHO_D, PALPEBRA_E, PALPEBRA_D, SOBRANCELHA_E, SOBRANCELHA_D, BOCA_E, BOCA_D, DEDOS_PE_E, DEDOS_PE_D,
	DEDOS_E = 30, DEDOS_D = 45, TOTAL = 60 }

const FINGERS := ["polegar", "indicador", "medio", "anelar", "minimo"]

const MAIN := 19   # ossos do corpo (animação clássica)

const NAMES := [
	"raiz", "coluna", "peito", "pescoco", "cabeca", "ombro_e", "braco_e", "antebraco_e",
	"mao_e", "ombro_d", "braco_d", "antebraco_d", "mao_d", "coxa_e", "canela_e", "pe_e",
	"coxa_d", "canela_d", "pe_d", "mandibula", "olho_e", "olho_d", "palpebra_e", "palpebra_d",
	"sobrancelha_e", "sobrancelha_d", "boca_e", "boca_d", "dedos_pe_e", "dedos_pe_d", "polegar1_e", "polegar2_e",
	"polegar3_e", "indicador1_e", "indicador2_e", "indicador3_e", "medio1_e", "medio2_e", "medio3_e", "anelar1_e",
	"anelar2_e", "anelar3_e", "minimo1_e", "minimo2_e", "minimo3_e", "polegar1_d", "polegar2_d", "polegar3_d",
	"indicador1_d", "indicador2_d", "indicador3_d", "medio1_d", "medio2_d", "medio3_d", "anelar1_d", "anelar2_d",
	"anelar3_d", "minimo1_d", "minimo2_d", "minimo3_d",
]

const PARENTS := [
	-1, 0, 1, 2, 3, 2, 5, 6, 7, 2, 9, 10, 11, 0, 13, 14, 0, 16, 17, 4,
	4, 4, 4, 4, 4, 4, 4, 4, 15, 18, 8, 30, 31, 8, 33, 34, 8, 36, 37, 8,
	39, 40, 8, 42, 43, 12, 45, 46, 12, 48, 49, 12, 51, 52, 12, 54, 55, 12, 57, 58,
]


## Falange `seg` (0 a 2) do dedo `f` (0 polegar ... 4 mínimo) da mão do lado `s` (1 esquerda, -1 direita).
static func finger(s: int, f: int, seg: int) -> int:
	return (DEDOS_E if s == 1 else DEDOS_D) + f * 3 + seg
