extends SceneTree
## Cada atleta gerado tem uma pessoa só dele, do mesmo sexo e da mesma origem da ficha.
## godot --headless --path . --script res://tools/pessoas_probe.gd -- [--mundos=2027,41] [--anos=0]
const Cast := preload("res://scripts/generation/portrait_cast.gd")
const Person := preload("res://scripts/generation/person_cast.gd")
const People := preload("res://scripts/generation/person_bank.gd")

var _fail := 0


func _initialize() -> void:
	_run()
	quit(int(_fail > 0))


func _check(ok: bool, why: String) -> void:
	if not ok:
		_fail += 1
		push_error(why)


func _run() -> void:
	var seeds := "2027"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mundos="):
			seeds = a.substr(9)
	_check(People.ready(), "Banco de pessoas ausente")
	for s in seeds.split(","):
		var t := Time.get_ticks_msec()
		var w := WorldGenerator.generate(int(s))
		_audit(w, s, Time.get_ticks_msec() - t)
		_old_save(w)
		_long(w)


func _audit(w: GameWorld, tag: String, ms: int) -> void:
	var seen := {}
	var n := 0
	var same := 0
	var home := 0
	var kin := 0
	var blends := 0
	var tone := 0.0
	for f: Fighter in w.fighters.values():
		if not Cast._eligible(f):
			continue
		n += 1
		var code := int(f.look.get(Person.FIELD, -1))
		_check(code >= 0, "%s ficou sem pessoa" % f.display_name())
		if code < 0:
			continue
		var a := Person.first_of(code)
		var b := Person.second_of(code)
		var key := Vector2i(a, b)
		_check(not seen.has(key), "%s repete a pessoa de %s" % [f.display_name(), seen.get(key, "")])
		seen[key] = f.display_name()
		_check(People.has(a, f.is_female()), "Pessoa do outro sexo")
		var who: Dictionary = People.people[a]
		if b >= 0:
			blends += 1
		var eth := int(who.eth)
		same += int(eth == f.eth)
		kin += int(eth != f.eth and float((Person.KIN[f.eth] as Dictionary).get(eth, 0.0)) >= 0.75)
		home += int(String(who.nat) == f.nation)
		var face := FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look)
		tone += absf(Cast.Studio._luma(Cast.Studio.photo_skin(face.skin)) - Cast.Studio._luma(who.tom))
		_check(Person.cut_kind(face.style, bool(face.get("balding", false))) == String(who.corte) or face.get("balding", false) or String(who.corte) == "ralo", "Corte da ficha difere da foto: %s, %s" % [face.style, who.corte])
	print("%s: %d atletas em %d ms · origem igual %.1f%% · vizinha %.1f%% · outra %d · país igual %.1f%% · rostos de duas pessoas %d · tom ±%.3f" % [tag, n, ms, 100.0 * same / n, 100.0 * kin / n, n - same - kin, 100.0 * home / n, blends, tone / n])
	_check(same + kin == n, "Origem diferente da ficha")


## Save de antes da 4.22: sem o campo, todos recebem a sua pessoa ao abrir.
func _old_save(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		f.look.erase(Person.FIELD)
	w.remove_meta(Cast.KEY)
	var t := Time.get_ticks_msec()
	Cast.index_of(w)
	_audit(w, "save antigo", Time.get_ticks_msec() - t)


## Vinte anos de estreantes, sem ninguém sair do mundo: o banco acaba e as
## combinações começam. Ainda assim ninguém é igual a ninguém.
func _long(w: GameWorld) -> void:
	var t := Time.get_ticks_msec()
	var divs := []
	for f: Fighter in w.fighters.values():
		if f.division not in divs:
			divs.append(f.division)
	for i in 1000:
		var f := FighterGenerator.make(w, divs[i % divs.size()], 60)
		f.id = 500000 + i
		w.fighters[f.id] = f
		if not f.look.has(Person.FIELD):
			Cast.assign(w, f)
	_audit(w, "mais 1000 estreantes", Time.get_ticks_msec() - t)
