class_name Doping
extends RefCounted
## Antidoping (rascunho: completado na etapa do antidoping).


static func free_week(w: GameWorld, f: Fighter) -> int:
	return w.week + int(f.dope.get("left", 0))


static func apply_choice(_w: GameWorld, _f: Fighter, _d: Dictionary, _i: int) -> String:
	return ""
