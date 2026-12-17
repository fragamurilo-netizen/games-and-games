extends SceneTree
## godot --headless --path . --script tools/content/fauna_textures.gd
## Ladrilhos sem emenda. R = luminosidade, G = relevo, B = pigmento das rosetas.
const SIZE := 512
const DIR := "res://assets/textures/fauna/"
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for kind: String in ["pelo", "cerdas", "rosetas", "penas", "placas", "escamas"]:
		rng.seed = 435
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		if kind in ["pelo", "cerdas", "rosetas"]:
			_fur(img, kind == "cerdas")
			if kind == "rosetas":
				_spots(img)
		else:
			_tiles(img, kind)
		if img.save_png(DIR + kind + ".png") != OK:
			quit(1)
			return
	quit()


func _fur(img: Image, coarse: bool) -> void:
	img.fill(Color(0.44, 0.38, 0.0))
	for i in (28000 if coarse else 58000):
		var x := rng.randf() * SIZE
		var y := rng.randf() * SIZE
		var slope := 0.32 + rng.randfn(0.0, 0.15) + sin(TAU * y / SIZE * 3.0) * 0.17
		var length := rng.randi_range(16, 42) if coarse else rng.randi_range(8, 23)
		var value := rng.randf_range(0.12, 0.88)
		for k in length:
			var t := float(k) / length
			var px := (int(x) + k) % SIZE
			var py := y + k * slope + 1.2 * t * t
			var c := Color(value * (0.8 + 0.4 * t), 0.25 + 0.48 * sin(PI * t), 0)
			for j in 2:
				var iy := posmod(floori(py) + j, SIZE)
				var strength := 1.0 - absf(py - floorf(py) - j)
				img.set_pixel(px, iy, img.get_pixel(px, iy).lerp(c, strength * (1.0 - t * t)))


func _spots(img: Image) -> void:
	for row in 5:
		for col in 5:
			var x := int((col + (row % 2) * 0.5) * SIZE / 5.0) + rng.randi_range(-12, 12)
			var y := int(row * SIZE / 5.0) + rng.randi_range(-10, 10)
			var scale := rng.randf_range(0.7, 1.1)
			var phase := rng.randf() * TAU
			for j in range(-48, 49):
				for i in range(-48, 49):
					var a := atan2(j, i) + phase
					var r := Vector2(i * 0.96, j * 1.11).length() / scale + rng.randfn(0.0, 0.9)
					var d := r - 27.0 - 4.0 * sin(a * 3.0) - 2.0 * sin(a * 5.0)
					var w := 7.0 + 5.0 * cos(4.0 * a) + 3.0 * sin(7.0 * a)
					var spot := 1.0 - smoothstep(w - 2.0, w + 1.0, absf(d))
					var px := posmod(x + i, SIZE)
					var py := posmod(y + j, SIZE)
					var c := img.get_pixel(px, py)
					c.b = maxf(c.b, maxf(spot, 1.0 - smoothstep(3.0, 7.0, r)))
					img.set_pixel(px, py, c)


func _tiles(img: Image, kind: String) -> void:
	var feather := kind == "penas"
	var shell := kind == "placas"
	for j in SIZE:
		for i in SIZE:
			var u := float(i) / SIZE
			var v := float(j) / SIZE
			var x := u * (5.0 if feather else 10.0) + 0.08 * sin(TAU * v * 3.0)
			var y := v * (12.0 if shell else 8.0) + 0.07 * cos(TAU * u * 5.0)
			var h := 0.0
			var tone := 0.0
			if feather:
				# Barbas oblíquas, haste e extremidade arredondada sobre a fileira seguinte.
				var cross := absf(fposmod(y + floorf(x) * 0.5, 1.0) - 0.5) * 2.0
				var tip := fposmod(x + cross * cross * 0.32, 1.0)
				var shaft := 1.0 - smoothstep(0.01, 0.065, cross)
				var barb := sin(112.0 * (x - cross * 0.27) + 2.0 * sin(cross * 4.0))
				h = 0.45 * tip + 0.26 * (1.0 - cross) + 0.11 * barb + 0.2 * shaft
				tone = 0.25 + 0.59 * h + 0.13 * shaft
			else:
				var a := absf(fposmod(x + floorf(y) * 0.5, 1.0) - 0.5) * 2.0
				var b := absf(fposmod(y, 1.0) - 0.5) * 2.0
				var edge := pow(pow(a, 4.0) + pow(b, 4.0), 0.25)
				h = 0.66 * (1.0 - smoothstep(0.68, 1.0, edge)) + 0.21 * (1.0 - b)
				if shell:
					h += 0.09 * cos(a * 19.0)
				tone = 0.14 + h * 0.53 + 0.12 * smoothstep(0.6, 0.86, edge)
			var grain := rng.randfn(0.0, 0.045)
			img.set_pixel(i, j, Color(tone + grain, h + grain, 0.0))
