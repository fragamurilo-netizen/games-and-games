extends RefCounted
## O torneio de boxe na forma que a chave impressa (BracketView) lê.

const NAMES := {8: ["Quartas de final", "Semifinais", "Final"], 4: ["Semifinais", "Final"]}

var state := {}
var world: GameWorld
var _names: Array = []


func _init(w: GameWorld, cup: Dictionary, mine: int) -> void:
	world = w
	_names = NAMES[int(cup.size)]
	var stages := []
	for stage: Array in cup.stages:
		stages.append(stage.map(func(m: Dictionary) -> Dictionary:
			var out := {"a": int(m.a), "b": int(m.b), "how": String(m.how)}
			if int(m.w) != 0:
				out["w"] = int(m.w)
			return out))
	state = {"stages": stages, "cards": range(int(cup.size)), "me": mine}


func stage_total() -> int:
	return _names.size()


func stage() -> int:
	return (state.stages as Array).size() - 1


func finished() -> bool:
	return stage() == _names.size() - 1 and (state.stages[-1][0] as Dictionary).has("w")


func stage_name(s: int) -> String:
	return I18n.t(String(_names[s]))


func fighter(id: int) -> Fighter:
	return world.fighter(id)
