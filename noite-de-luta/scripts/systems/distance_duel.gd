extends RefCounted
## Ensaio reproduzível fora dos espaços de carreira. Só fixa a ficha e os
## planos de abertura. Cada ação e a própria duração saem do motor normal.
const Night := preload("res://scripts/systems/fight_night.gd")
const SEED := 412

static func create() -> GameWorld:
	var w := Night.create(0, 1, SEED)
	var a := FighterGenerator.make(w, "M77", 74, 27, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74, 28, false, "USA")
	a.first = "Caio"
	a.last = "Lessa"
	a.nickname = ""
	a.base = "kickboxing"
	a.height_cm = 188
	a.reach_cm = 196
	a.natural_kg = 82.0
	a.southpaw = true
	b.first = "Ian"
	b.last = "Brook"
	b.nickname = ""
	b.base = "wrestling"
	b.height_cm = 171
	b.reach_cm = 174
	b.natural_kg = 84.0
	b.southpaw = false
	VisualIdentity.sync(a)
	VisualIdentity.sync(b)
	Night.replace_pair(w, w.bouts.values()[0], [a, b], 3)
	return w


static func prepare(e: FightEngine) -> void:
	for side in 2:
		var opening: Dictionary = e.plans[side].duplicate()
		opening.distancia = side * 2
		opening.postura = side * 2
		opening.jogo = side * 2
		e.set_plan(side, opening)
