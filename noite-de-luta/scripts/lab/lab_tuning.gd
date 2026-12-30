class_name LabTuning
extends RefCounted
## Ajustes do laboratório sobre a luta 3D: luz, pele, cabelo, roupa e imagem. Cada ajuste multiplica o
## valor que o jogo já escolheu (1 é o original), então continua valendo quando outra parte do jogo muda
## o valor de base. Com `on` falso nada é lido nem tocado: a luta corre como sempre.
## Nada daqui entra na simulação.

const FILE := "user://laboratorio.json"
## [chave, nome, alvo, propriedade ou uniforme, componente (-1 é o valor inteiro), máximo]
const LIGHT := [
	["sol", "Refletor principal", "_sun", "light_energy", -1, 2.5],
	["contraluz", "Contraluz", "_rim", "light_energy", -1, 4.0],
	["preenche", "Preenchimento", "_fill", "light_energy", -1, 4.0],
	["laterais", "Refletores laterais", "_lamps", "light_energy", -1, 4.0],
	["ambiente", "Luz ambiente", "_env", "ambient_light_energy", -1, 4.0],
	["sombra", "Força da sombra", "_sun", "shadow_opacity", -1, 1.5],
	["maciez", "Maciez da sombra", "_sun", "light_angular_distance", -1, 4.0],
	["exposicao", "Exposição", "_env", "tonemap_exposure", -1, 2.0],
	["contraste", "Contraste", "_env", "adjustment_contrast", -1, 1.5],
	["saturacao", "Saturação", "_env", "adjustment_saturation", -1, 2.0],
]
const SKIN := [
	["tom", "Claridade da pele", "surface", "tone", 3, 1.6],
	["definicao", "Definição muscular", "surface", "body_look", 0, 2.0],
	["veias", "Veias", "surface", "body_look", 1, 3.0],
	["pelos", "Pelos do corpo", "surface", "body_look", 2, 3.0],
	["abdome", "Relevo do abdome", "surface", "regional", 0, 2.0],
	["costas", "Relevo das costas", "surface", "regional", 1, 2.0],
	["bracos", "Relevo dos braços", "surface", "regional", 2, 2.0],
	["pernas", "Relevo das pernas", "surface", "regional", 3, 2.0],
	["cabelo", "Claridade do cabelo", "hair_mats", "tint", 3, 2.5],
]
const CLOTH := [
	["pregas", "Pregas do calção", "cloth_mat", "textile", 2, 2.5],
	["rigidez", "Rigidez do tecido", "cloth_mat", "textile", 0, 2.0],
	["lustro", "Lustro do tecido", "cloth_mat", "textile", 1, 4.0],
	["couro", "Claridade da luva", "glove_mat", "leather", 3, 3.0],
	["vinheta", "Escurecer as bordas", "_grade", "vignette", -1, 3.0],
	["nitidez", "Nitidez", "_grade", "sharp", -1, 3.0],
	["cor", "Cor de cinema", "_grade", "grade", -1, 1.5],
]

static var on := false
static var values := {}
## Mostra o original sem perder os ajustes (o botão de comparar).
static var bypass := false
static var _seen := {} # [objeto, propriedade, componente] -> [base, último valor escrito]


static func all() -> Array:
	return LIGHT + SKIN + CLOTH


static func amount(key: String) -> float:
	return 1.0 if bypass else float(values.get(key, 1.0))


static func put(key: String, v: float) -> void:
	if is_equal_approx(v, 1.0):
		values.erase(key)
	else:
		values[key] = v


static func reset_all() -> void:
	values = {}


static func forget() -> void:
	_seen = {}


static func store() -> bool:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"formato": 1, "nas_lutas": on, "valores": values}, "\t"))
	return true


static func restore() -> void:
	if not FileAccess.file_exists(FILE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not d is Dictionary:
		return
	values = {}
	var limits := {}
	for row: Array in all():
		limits[row[0]] = float(row[5])
	var kept: Variant = d.get("valores", {})
	if kept is Dictionary:
		for key: String in kept:
			if limits.has(key) and (kept[key] is float or kept[key] is int):
				values[key] = clampf(float(kept[key]), 0.0, limits[key])
	on = bool(d.get("nas_lutas", false))


## Um quadro. Chamado pela vista só com o laboratório ligado.
static func frame(view: FightView3D) -> void:
	for row: Array in LIGHT:
		_target(view.get(row[2]), row)
	for fig: Dictionary in view._figs:
		for row: Array in SKIN:
			_target(fig.body.get(row[2]), row)
		for row: Array in CLOTH.slice(0, 4):
			_target(fig.body.get(row[2]), row)
	for row: Array in CLOTH.slice(4):
		_target(view.get(row[2]), row)


static func _target(what: Variant, row: Array) -> void:
	if what is Array:
		for one: Variant in what:
			_target(one, row)
	elif what is Object and is_instance_valid(what):
		_scale(what, row)


## A base é o valor que o jogo escreveu. Se ele mudou desde a última passada, vira a base nova.
static func _scale(what: Object, row: Array) -> void:
	var k := amount(row[0])
	var id := [what.get_instance_id(), row[3], row[4]]
	var kept: Array = _seen.get(id, [])
	if kept.is_empty() and is_equal_approx(k, 1.0):
		return
	var mat := what as ShaderMaterial
	var now: Variant = mat.get_shader_parameter(row[3]) if mat != null else what.get(row[3])
	if now == null and mat != null and mat.shader != null:
		now = RenderingServer.shader_get_parameter_default(mat.shader.get_rid(), row[3])
	if now == null:
		return
	var read: Variant = _part(now, row[4])
	var base: Variant = read if kept.is_empty() or not _same(read, kept[1]) else kept[0]
	var goal: Variant = base * k
	if base is Color:
		goal = Color(base.r * k, base.g * k, base.b * k, base.a)
	_seen[id] = [base, goal]
	if _same(read, goal):
		return
	var out: Variant = goal
	if row[4] in [0, 1, 2, 3] and not now is Color and not now is float:
		out = now
		out[row[4]] = goal
	if mat != null:
		mat.set_shader_parameter(row[3], out)
	else:
		what.set(row[3], out)


## Cor inteira para os tons, um componente para os vetores, o próprio número no resto.
static func _part(v: Variant, at: int) -> Variant:
	if at < 0 or v is Color or v is float or v is int:
		return v
	return v[at]


static func _same(a: Variant, b: Variant) -> bool:
	if a is Color and b is Color:
		return a.is_equal_approx(b)
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) < 0.0001
	return false
