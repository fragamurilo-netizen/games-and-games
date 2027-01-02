extends SceneTree
## godot --headless --path . --script res://tools/athlete_generation_probe.gd
const People := preload("res://scripts/generation/name_people.gd")
const Catalog := preload("res://scripts/generation/scout_catalog.gd")
var failures := 0
var checked := 0


func _check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		failures += 1
		if failures <= 6:
			printerr("Falha em ", what)


func _names() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9221
	var tables := DataDB._load("res://data/names/circuit_names.json")
	var used := {}
	var displayed := {}
	for nation: String in tables:
		var row: Dictionary = tables[nation]
		var local := [0, 0]
		# Mundo novo usa a lista do próprio país (gente.json), nunca a geral da língua.
		var key := People.key_of(nation, row.culture)
		_check(key.begins_with(nation) or nation == "IND", "sem lista própria em " + nation)
		var own := {false: {}, true: {}}
		for g: Dictionary in People.data()[key]:
			for field: String in g:
				if g[field] is String and field.trim_prefix("c")[0] in ["m", "f"]:
					for cell: String in String(g[field]).split(","):
						own[field.trim_prefix("c")[0] == "f"][cell.left(cell.rfind(":"))] = true
		for i in 120:
			var fem := i % 2 == 1
			var item := NameGenerator.generate(rng, row.culture, used, fem, null, nation)
			var full := "%s %s" % ([item.last, item.first] if item.family_first else [item.first, item.last])
			var normalized := NameGenerator._key(full)
			_check(not displayed.has(normalized) and normalized != "", full)
			displayed[normalized] = true
			_check(not NameGenerator._is_famous(item.first, item.main, item.last), full)
			_check(bool(item.family_first) == (nation == "TPE"), full)
			if own[fem].has(item.first):
				local[i % 2] += 1
		_check(local.min() > 50, "listas locais em " + nation)
	print("%d nomes em %d listas regionais" % [displayed.size(), tables.size()])


func _drafts() -> void:
	var w := GameWorld.new()
	w.week = 101
	w.rng.seed = 1298
	var state := w.rng.state
	var paths := {}
	for school: String in ["wrestling", "judo", "muay_thai", "boxe", "bjj", "mma", "catch"]:
		for i in 48:
			var age := 18 + i % 19
			var beginner := i % 5 == 0
			var country := "THA" if school == "muay_thai" else "USA"
			var draft := Catalog.prepare(w, "M70" if i % 2 else "F57", 70, age, beginner, 28617 + i, country, school)
			var f := draft.fighter(draft.next_id)
			var formation := FighterGenerator.formation(f)
			var kind := String(Trajetoria.of(f)[0])
			paths[kind] = true
			_check(f.base == school and f.base != f.base2 and w.age_of(f) == age, "escola e idade")
			_check(f.is_pro() != beginner and not formation.is_empty(), formation)
			_check(kind != "universitario" or (school == "wrestling" and age >= 22), formation)
			_check(kind != "faixa_preta" or (school == "bjj" and age >= 21), formation)
			_check(kind != "estadio" or (school == "muay_thai" and age >= 20), formation)
			_check(int(f.amateur.w) + int(f.amateur.l) <= 2 + (age - (17 if kind == "prodigio" else 18)) * 3, "cartel amador")
			_check(f.record.w == f.record.ko_w + f.record.sub_w + f.record.dec_w, "métodos")
			var copy := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
			_check(formation == FighterGenerator.formation(copy) and copy.attrs == f.attrs, "persistência")
			if not beginner:
				var list := PastFights.of(draft, f)
				var first := int(list.front().week)
				var last := int(list.back().week)
				_check(first >= PastFights.first_week(f, 18) and last <= w.week, "datas de " + f.display_name())
				_check(list.size() == f.fights(), "histórico")
				for j in range(1, list.size()):
					_check(int(list[j].week) > int(list[j-1].week), "ordem das lutas")
	_check(w.rng.state == state and w.fighters.is_empty() and w.next_id == 1, "rascunho alterou o mundo")
	_check(paths.size() >= 6, "variedade de carreiras")
	print("336 fichas no editor, %d trajetórias" % paths.size())


func _initialize() -> void:
	NameGenerator.reference = false
	_names()
	_drafts()
	print("%d verificações, %d falhas" % [checked, failures])
	quit(int(failures > 0))
