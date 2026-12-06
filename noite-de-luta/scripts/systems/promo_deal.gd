class_name PromoDeal
extends RefCounted
## Atalho para os contratos com organizações (a lógica está em Promotions).


## O seguro da organização paga o tratamento de quem é do elenco do UFC.
static func insured(w: GameWorld, f: Fighter) -> bool:
	return Promotions.ready(w) and Promotions.on_roster(w, f)


## A organização rompe o contrato (antidoping grave, por exemplo).
static func rescind(w: GameWorld, f: Fighter, why: String) -> void:
	Promotions.release(w, f, why)


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	return Promotions.apply_choice(w, f, d, i)
