extends SceneTree
## Nomes gerados, circulação de escolas e integridade de países e sobrenomes.
## godot --headless --path . --script res://tools/nomes_mma_probe.gd

const PER_NATION := 80
var failures := 0
var accepted := {}
var seen := {}
var schools := {}
var imported := 0
var samples := 0
var conflicts := 0


func check(ok: bool, msg: String) -> void:
	if ok:
		return
	failures += 1
	if failures < 12:
		printerr("Falha em ", msg)


func _forms() -> void:
	for pair in [["pl","Kowalski","Kowalska"], ["cz","Vaněk","Vaňková"], ["cz","Šimko","Šimková"],
			["ru","Ivanov","Ivanova"], ["is","Gunnarsson","Gunnarsdóttir"], ["lt","Kazlauskas","Kazlauskaitė"]]:
		check(NameGenerator.feminine_surname(pair[1],pair[0]) == pair[2], pair[2])
	check(NameGenerator._key("Nguyễn Thị Phương") == "nguyen thi phuong", "acentuação vietnamita")
	check(NameGenerator._key("Márcio Gonçalves") == "marcio goncalves", "acentuação em português")
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	for c in ["kr", "cn", "vn", "hu"]:
		var nm := NameGenerator.generate(rng, c, {}, true)
		check(nm.family_first, "ordem em " + c)
	check(NameGenerator._is_famous("Anderson", "Silva", "da Silva"), "nome conhecido com partícula")
	check(NameGenerator._is_famous("Luísa", "Assunção", "Assunção", {"luisa assuncao":true}), "variante sem acento")
	# Um conflito força nova tentativa sem gastar o sorteio da carreira.
	rng.seed = 27129
	var first := NameGenerator.generate(rng, "br", {})
	var state := rng.state
	rng.seed = 27129
	var next := NameGenerator.generate(rng, "br", {first.first + " " + first.last:true})
	check(next != first and state == rng.state, "nova tentativa isolada")


func _nation(code: String, rng: RandomNumberGenerator) -> void:
	var data := DataDB.nation(code)
	check(not data.is_empty() and not DataDB.origins(code).is_empty(), "origem " + code)
	var league := Promotions.circuit_of_nation(code)
	check(FighterGenerator.CIRCUIT_SCHOOLS.has(league), "circuito " + code)
	if not schools.has(league):
		schools[league] = {}
	var names := []
	for i in PER_NATION:
		var fem := i % 2 == 1
		var origin := NameGenerator.pick_origin(rng,code,fem)
		var entry := NameGenerator.generate(rng, origin.c, accepted, fem)
		var f := Fighter.new()
		samples += 1
		f.id = samples
		f.first = entry.first
		f.last = entry.last
		f.family_first = entry.family_first
		f.nation = code
		var full := f.display_name()
		var key := NameGenerator._key(full)
		check(not f.first.is_empty() and not f.last.is_empty() and not full.contains("  "), "nome vazio em " + code)
		if seen.has(key):
			conflicts += 1
			check(false, "colisão " + full)
		seen[key] = true
		check(not NameGenerator._is_famous(f.first,entry.main,f.last), "nome conhecido " + full)
		# A sentinela identifica a fonte do sorteio mesmo se uma escola
		# estiver no circuito e no país de origem ao mesmo tempo.
		var style := FighterGenerator._circuit_school(f, "", rng.randi())
		if not style.is_empty():
			imported += 1
			check(Styles.bases().has(style), "escola ausente " + style)
			schools[league][style] = true
		if i < 2:
			names.append(full)
	print("%s · %s · %s" % [code,names[0],names[1]])


func _initialize() -> void:
	NameGenerator.reference = false
	_forms()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2712027
	for country: String in DataDB.fight_nations():
		_nation(country,rng)
	for league: String in schools:
		check(schools[league].size() >= 3, "variedade no circuito " + league)
	print("Países %d · amostras %d · colisões %d · circuitos %d · intercâmbio %.2f%%" % [
		DataDB.fight_nations().size(),samples,conflicts,schools.size(),100.0 * imported / samples])
	check(imported > samples * 0.165 and imported < samples * 0.215, "frequência de intercâmbio")
	print("Falhas ", failures)
	quit(int(failures > 0))
