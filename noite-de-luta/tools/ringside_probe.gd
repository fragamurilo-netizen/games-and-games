extends SceneTree
## Verifica as entradas, o tempo de desistência e a geração regional sem carregar uma carreira.

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


func _initialize() -> void:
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
