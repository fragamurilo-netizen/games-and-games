class_name Mente
extends Rival
## Rival das provas em que cada um executa sozinho (tiro, arco, golfe). Ao que Rival já sabe, soma o tamanho do erro da
## mão e o peso do momento. A dificuldade entra só no nível: leitura, reação, escolha e constância. O corpo é o da ficha.


func _init(person := {}, dif := 1, match_seed := 1) -> void:
	super(person, clampf(float(person.get("forca", 0.6)) + float([-0.20, 0.0, 0.16][clampi(dif, 0, 2)]), 0.08, 1.0), match_seed)


## Desvio da execução. base: o de um atleta de elite descansado; tired 0..1.
func sigma(base: float, tired := 0.0) -> float:
	return base * lerpf(2.5, 1.0, level) * lerpf(1.25, 0.85, trait_of("tecnica")) * (1.0 + 0.9 * nerves()) * (1.0 + 0.7 * tired)


## diff: placar em unidades do esporte (1 = um tiro bom); left: parte da prova que falta; big: final ou corte.
static func pressure(diff: float, left: float, big := false) -> float:
	return clampf(exp(-absf(diff) * 0.55) * lerpf(1.0, 0.15, clampf(left, 0.0, 1.0)) + (0.15 if big else 0.0), 0.0, 1.0)
