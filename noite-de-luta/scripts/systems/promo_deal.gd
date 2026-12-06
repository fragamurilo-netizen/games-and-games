class_name PromoDeal
extends RefCounted
## Contratos com organizações (rascunho: completado na etapa das organizações).


static func insured(_w: GameWorld, _f: Fighter) -> bool:
	return false


## A organização rompe o contrato (antidoping grave, por exemplo).
static func rescind(_w: GameWorld, _f: Fighter, _why: String) -> void:
	pass


static func apply_choice(_w: GameWorld, _f: Fighter, _d: Dictionary, _i: int) -> String:
	return ""
