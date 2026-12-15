extends SceneTree
## Verifica as entradas, o tempo de desistência e a geração regional sem carregar uma carreira.

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


func _initialize() -> void:
	_ceremony()
	var gestures := {}
	for key: String in Walkout.STYLES:
		if key == "equipe":
			continue
		var sty: Dictionary = Walkout.STYLES[key]
		for frame in range(0, int(Walkout.WALK_S * 60), 3):
			var t := float(frame) / 60.0
			var ph := PI * float(sty.f) * Walkout.stride_time(t)
			var pose := Walkout.pose_at(ph, sty, key, t)
			for axis in ["nl_h", "fl_h", "na_s", "fa_s", "na_e", "fa_e", "head", "torso"]:
				check(pose.has(axis) and is_finite(pose[axis]), key + " " + axis)
			if frame == 204:
				gestures[Vector4(pose.na_s, pose.fa_s, pose.na_e, pose.fa_e)] = true
	check(gestures.size() == Walkout.STYLES.size() - 1, "gestos distintos no corredor")
	for i in 3:
		check(FightStage2D._tap_distance(i * 0.18 + 0.08) > 0.2, "mão levantada")
		check(is_zero_approx(FightStage2D._tap_distance(i * 0.18 + 0.14)), "batida")
	check(is_zero_approx(FightStage2D._tap_distance(0.61)), "sem quarta batida")
	var rng := RandomNumberGenerator.new()
	rng.seed = 250
	var used := {}
	var people := {}
	var expected := {}
	for region in ["br", "rio", "mx", "us", "pe", "co", "cl", "dag", "chech", "vn", "jp", "kr", "cn", "pt"]:
		for i in 64:
			var n := NameGenerator.generate(rng, region, used, i % 2 == 1)
			var full := String(n.first) + " " + String(n.last)
			var key := NameGenerator._key(full)
			check(n.first != "" and n.last != "" and key != "", region + " nome vazio")
			check(not people.has(key), region + " nome repetido " + full)
			people[key] = true
			# O índice guarda a grafia original e a forma sem acentos para cada pessoa.
			expected[full] = true
			expected[key] = true
			check(used.has(full) and used.has(key) and used.size() == expected.size(), region + " índice de " + full)
			if region == "vn":
				check(n.family_first, "sobrenome vietnamita")
	print("Entradas ", gestures.size(), ", nomes ", people.size(), ", falhas ", failures)
	quit(int(failures > 0))


func _ceremony() -> void:
	var world := GameWorld.new()
	world.rng.seed = 53
	var a := FighterGenerator.make(world, "F57", 72.0, 26, false, "BRA")
	var b := FighterGenerator.make(world, "F57", 70.0, 27, false, "CAN")
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	var state := world.rng.state
	var walk := Walkout.new(stage)
	walk.tick(0.2)
	walk.finish()
	for i in 2:
		check(stage.rigs[i].outfit != "walk", "restauração do uniforme")
		stage._winner = i
		stage._method = "DEC"
		for frame in range(145):
			stage._ann = frame / 60.0
			var poses: Array = stage._end_pose(stage.st)[0]
			for p: Dictionary in poses:
				check(p.na_s < 45.0 and p.fa_s < 45.0, "comemoração antes da leitura")
		stage._ann = -1.0
		stage._method = "KO"
		stage._fall = {"end":0.84, "i":1 - i}
		stage._end_t = 0.88
		check(stage._celebration_time() < 0.0, "comemoração durante a queda")
		stage._follow = 2
		stage._end_t = stage._follow_end() - 0.06
		check(stage._celebration_time() < 0.0, "comemoração antes da intervenção")
		stage._follow = 0
		stage._fall = {}
	var gestures := {}
	for style in ["", "frio", "humilde", "guerra", "show"]:
		var pose := FightStage2D._salute(style, 1.16, false, false)
		gestures[Vector4(pose.na_s, pose.na_e, pose.fa_s, pose.fa_e)] = true
		check(FightStage2D._salute(style, 1.16, true, false) != FightStage2D._salute(style, 1.16, true, true), "conquista e defesa")
	check(gestures.size() == 5, "saudações distintas na vitória")
	check(world.rng.state == state, "apresentação alterou a semente da carreira")
	stage.free()
	print("Cerimônia nos dois cantos · ", gestures.size(), " saudações")
