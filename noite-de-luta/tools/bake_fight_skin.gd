extends SceneTree
## Gera os mapas de luz, brilho da pele e trama compartilhados por todos
## os atletas. Rodar com godot --headless --script res://tools/bake_fight_skin.gd
## ao alterar os perfis musculares. O jogo só lê o resultado.

const GLOSS_Y := 5 * 192
const FIBER_Y := GLOSS_Y
const SHADE_MAX := 1.32


func _initialize() -> void:
	var img := Image.create(896, GLOSS_Y + 256, false, Image.FORMAT_RGBA8)
	for part in 6:
		var fields := _torso_fields(part) if part < 4 else (ARM_RELIEF if part == 4 else LEG_RELIEF)
		var levels := _surface_shade(fields, img, part)
		for definition in 5:
			img.blit_rect(levels[definition], Rect2i(0, 0, 128, 192), Vector2i(128 * part, definition * 192))
	# Trama de sarja no espaço livre à direita das fibras do cabelo.
	# A luz das fibras e as pregas vêm da mesma peça em todas as poses.
	for v in 256:
		for u in 128:
			var across := float(u) / 127.0
			var along := float(v) / 255.0
			var weave := 0.10 * sin(1.55 * (u + v)) + 0.046 * cos(3.05 * u - v * 0.27)
			var wave := sin(19.5 * across + 3.3 * sin(3.1 * along) + 0.48 * sin(27.0 * along + 9.0 * across))
			var taper := smoothstep(0.02, 0.3, along) * (1.0 - smoothstep(0.8, 1.0, along))
			var fold := wave * (0.047 + 0.079 * taper) + weave
			var tone := Color("#DEDFF0") if fold >= 0.0 else Color("#0A0913")
			img.set_pixel(768 + u, FIBER_Y + v, Color(tone, absf(fold)))
	var status := img.save_png("res://assets/anatomy/fight_skin.png")
	if status != OK:
		push_error(error_string(status))
	quit(status)


## Relevo no espaço do próprio membro. Cada ventre tem um centro (x de
## trás para a frente e y da raiz até a ponta), dois raios, inclinação
## e altura. Os vales entre os ventres já saem na normal da superfície.
const ARM_RELIEF := [
	[0.12, 0.112, 0.76, 0.096, -0.36, 0.245], # deltoide
	[-0.39, 0.19, 0.36, 0.16, 0.62, 0.13],
	[0.38, 0.30, 0.45, 0.15, -0.34, 0.26], # bíceps
	[-0.36, 0.30, 0.43, 0.134, 0.76, 0.19], # tríceps
	[0.01, 0.406, 0.26, 0.088, -1.3, 0.115], # braquial
	[-0.33, 0.431, 0.225, 0.088, 0.3, 0.047],
	[-0.51, 0.515, 0.37, 0.042, -0.2, 0.084],
	[0.45, 0.503, 0.31, 0.022, -1.2, -0.046], # dobra anterior
	[0.39, 0.622, 0.33, 0.139, -1.65, 0.20], # braquiorradial
	[-0.18, 0.671, 0.41, 0.143, 0.47, 0.155],
	[0.12, 0.833, 0.19, 0.134, -1.3, 0.034],
]
const LEG_RELIEF := [
	[0.55, 0.285, 0.34, 0.18, -1.0, 0.17], # reto femoral
	[-0.03, 0.297, 0.5, 0.16, 0.95, 0.26], # vasto lateral
	[-0.56, 0.314, 0.35, 0.145, -0.6, 0.16],
	[0.39, 0.412, 0.32, 0.074, -0.7, 0.109], # vasto medial
	[-0.34, 0.433, 0.16, 0.081, -2.31, 0.038],
	[0.47, 0.495, 0.40, 0.044, -0.71, 0.142], # patela
	[0.11, 0.515, 0.19, 0.034, 0.15, -0.024],
	[0.59, 0.56, 0.24, 0.052, -0.5, 0.065],
	[0.31, 0.69, 0.29, 0.159, 0.63, 0.116], # tibial
	[-0.42, 0.642, 0.48, 0.103, 1.24, 0.216], # gastrocnêmio
	[-0.18, 0.723, 0.29, 0.103, -1.05, 0.08],
	[-0.29, 0.93, 0.3, 0.035, 0.0, 0.086],
]


## O esterno percorre a projeção frontal, 3/4, lateral e dorsal. Os
## músculos deslizam sob o braço no giro, sem a sombra de uma axila fixa.
static func _torso_fields(part: int) -> Array:
	var field := []
	var sternum := 0.09 + 0.565 * part
	var back := sternum - 1.81
	for side: float in [-1.0, 1.0]:
		if sternum < 1.16 or (side < 0.0 and part == 2):
			var pec := sternum + 0.386 * side
			field.append([pec, 0.259, 0.348, 0.13, -side * 0.44, 0.144])
			field.append([pec + side * 0.049, 0.355, 0.32, 0.082, -side * 0.51, 0.059])
			field.append([pec - side * 0.04, 0.101, 0.39, 0.027, -side * 4.7, 0.023])
			if sternum < 1.15:
				field.append([sternum + side * 0.49, 0.714, 0.223, 0.209, -side * 0.85, 0.081])
				field.append([sternum + side * 0.206, 0.826, 0.224, 0.152, -side * 0.22, 0.036])
				for rib in 3:
					field.append([sternum + side * (0.174 - rib * 0.01), 0.481 + rib * 0.125, 0.165, 0.072, side * 0.21, 0.039 - rib * 0.003])
					field.append([sternum + side * (0.54 + rib * 0.052), 0.454 + rib * 0.074, 0.189, 0.044, -side * 2.7, 0.026])
		if back > -1.15 or (side > 0.0 and part == 1):
			var blade := back + side * 0.42
			field.append([back + 0.224 * side, 0.117, 0.289, 0.228, side * 1.042, 0.122])
			field.append([blade + 0.027 * side, 0.229, 0.315, 0.159, -0.39 * side, 0.147])
			field.append([blade + 0.118 * side, 0.499, 0.311, 0.224, -1.029 * side, 0.155])
			field.append([back + 0.158 * side, 0.649, 0.182, 0.317, -0.203 * side, 0.076])
			field.append([blade, 0.826, 0.246, 0.186, 0.31 * side, 0.065])
	if part in [1, 2]:
		field.append([0.03, 0.342, 0.325, 0.163, -0.932, -0.062])
	return field


## Mesma superfície para luz difusa e especular. A área molhada fica num
## rodapé de 112 px da textura, compartilhado com todas as faixas de massa.
## Quatro direções por membro evitam um brilho fixo quando o braço gira.
const GLOSS_DIR := [
	Vector3(0.47, 0.0, 0.883), Vector3(0.0, 0.47, 0.883),
	Vector3(-0.47, 0.0, 0.883), Vector3(0.0, -0.47, 0.883)
]


static func _surface_shade(fields: Array, atlas: Image, part: int) -> Array[Image]:
	var levels: Array[Image] = []
	for level in 5:
		levels.append(Image.create(64, 112, false, Image.FORMAT_RGBA8))
	var torso := part < 4
	var tile := part if torso else 4 + (part - 4) * 4
	var deep := 0.389 if torso else 0.128
	var light_dir := Vector3(0.14, -0.73, 0.67)
	var noise := RandomNumberGenerator.new()
	noise.seed = 643 + part
	for y in 112:
		var v := (y + 0.5) / 112.0
		for x in 64:
			var u := (x + 0.5) / 32.0 - 1.0
			var du := 0.0
			var dv := 0.0
			for field: Array in fields:
				var dy := v - float(field[1])
				var ay := dy / float(field[3])
				if absf(ay) > 2.55:
					continue
				var ax := (u - float(field[0]) - dy * float(field[4])) / float(field[2])
				if absf(ax) > 2.55:
					continue
				var height := 2.0 * float(field[5]) * exp(-ax * ax - ay * ay)
				du += height * ax / float(field[2])
				dv += height * (ay / float(field[3]) - ax * float(field[4]) / float(field[2]))
			var nz := sqrt(1.0 - u * u)
			var grain := noise.randf() - 0.5
			var rim := smoothstep(0.74, 1.0, absf(u)) * (0.273 if u < 0.0 else 0.14)
			var sphere := Vector3(u * 0.82, 0.0, nz)
			var relief := Vector3(du * 0.76, dv * deep, 0.0)
			var normal := (sphere + relief).normalized()
			var sparkle := pow(noise.randf(), 18.0) * 0.47
			for facing in (1 if torso else 4):
				var half_light: Vector3 = Vector3(0.15, -0.418, 0.896) if torso else GLOSS_DIR[facing]
				var d := maxf(normal.dot(half_light), 0.0)
				var lobe := 0.38 * pow(d, 19) + (0.47 + grain * 0.48) * pow(d, 64)
				lobe += sparkle * smoothstep(0.61, 0.97, d)
				atlas.set_pixel((tile + facing) * 64 + x, GLOSS_Y + y, Color(1.0, 0.968, 0.901, minf(1.0, lobe)))
			for level in 5:
				var strength := 0.295 + 0.241 * level
				normal = (sphere + relief * strength).normalized()
				var light := normal.dot(light_dir)
				var spec := pow(maxf(0.0, normal.dot(Vector3(0.115, -0.39, 0.913))), 24.0)
				var lum := 0.426 + 0.787 * light + 0.09 * spec + rim + grain * 0.048
				var warm := maxf(0.0, 1.0 - lum)
				levels[level].set_pixel(x, y, Color(lum + warm * 0.132, lum, lum - warm * 0.065, SHADE_MAX) / SHADE_MAX)
	for img in levels:
		img.resize(128, 192, Image.INTERPOLATE_CUBIC)
	return levels
