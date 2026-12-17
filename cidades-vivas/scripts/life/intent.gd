class_name Intent
extends RefCounted
## Decisão curta do pedestre na faixa. Entrar e sair usam limiares diferentes,
## senão a pessoa fica alternando entre esperar e atravessar na borda.


static func wait_for_car(already: bool, ahead_m: float, lateral_m: float) -> bool:
	if ahead_m < 0.0:
		return false
	if already:
		return ahead_m < 16.0 and lateral_m < 4.2
	return ahead_m < 11.0 and lateral_m < 3.4
