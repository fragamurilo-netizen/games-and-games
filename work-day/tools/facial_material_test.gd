extends Node
## Confere materiais e detalhes do maxilar no modelo de produção.
var failed := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failed += 1


func _ready() -> void:
	DB.use_company("agencia")
	HumanBuilder.warm_up()
	for material: String in ["character", "character_cards", "character_cards_soft", "character_cloth", "character_wear"]:
		var shader: Shader = load("res://assets/shaders/" + material + ".gdshader")
		_check(shader != null and shader.get_shader_uniform_list().size() > 0, "Material " + material)
	var props := {"sexo": "m", "idade": 44, "altura": 1.78, "nome": "Dário", "cabelo": "curto", "cabelo_cor": "#39261b",
		"barba_cor": "#462d18", "olhos_cor": "#507853", "blusa": "camisa", "calca": "calca_jeans"}
	var blank := HumanBuilder.build_arrays(props)
	var repeat := 0
	for kind: String in ["nenhuma", "rala", "bigode", "ancora", "cavanhaque", "costeletas", "cheia", "lenhador", "cheia"]:
		props.barba = kind
		var info := HumanBuilder.build_arrays(props)
		_check(info.surfaces.size() == blank.surfaces.size(), "Mesmas superfícies " + kind)
		_check(info.bones == blank.bones, "Mesmas articulações " + kind)
		var skin: Dictionary = info.surfaces[0]
		var a: Array = skin.arrays
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var color: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var count := 0
		var left := 0
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var eye := 0
		var valid := true
		for i in uv.size():
			if uv[i].x == MhBody.M_EYE:
				eye += 1
				valid = valid and color[i].is_equal_approx(Color("507853"))
			if uv[i].x == MhBody.M_SHORT_HAIR:
				count += 1
				if points[i].x < 0:
					left += 1
				valid = valid and normal[i].is_normalized()
		_check(valid and eye > 0, "Íris e normais " + kind)
		_check(count <= 620 * 3 and count % 3 == 0, "Orçamento geométrico " + kind)
		_check(count == 0 if kind in ["nenhuma", "rala"] else count > 0, "Fios " + kind)
		_check(not skin.lods.is_empty(), "Simplificação " + kind)
		var fine_only := true
		for lod: PackedInt32Array in skin.lods.values():
			for index: int in lod:
				if uv[index].x == MhBody.M_SHORT_HAIR:
					fine_only = false
					break
		_check(fine_only, "Fios só em close " + kind)
		if kind == "cheia":
			_check(left > count * 0.32 and left < count * 0.68, "Barba nos dois lados do rosto")
			if repeat != 0:
				_check(hash(a[Mesh.ARRAY_VERTEX]) == repeat, "Pelos determinísticos")
			repeat = hash(a[Mesh.ARRAY_VERTEX])
		print("FACE ", kind, " fios ", int(count / 3), " índices ", indices.size(), " LOD ", skin.lods.keys())
	props.barba = "nenhuma"
	for style: String in ["curto", "social", "risca_lateral", "militar", "franja", "degrade", "careca"]:
		props.cabelo = style
		var model := HumanBuilder.build_arrays(props)
		var skin: Array = model.surfaces[0].arrays
		var wear: Array = model.surfaces[1].arrays
		var crown := -INF
		var hair := -INF
		var points: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
		var shell: PackedVector3Array = wear[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = wear[Mesh.ARRAY_TEX_UV]
		for point: Vector3 in points:
			crown = maxf(crown, point.y)
		for i in shell.size():
			if uv[i].y == MhBody.HAIR_EDGE:
				hair = maxf(hair, shell[i].y)
		if style == "careca":
			_check(hair == -INF, "Sem camada de cabelo")
		else:
			_check(hair > crown + 0.0005, "Cobertura da coroa " + style)
	print("FACE_REPORT ", JSON.stringify({"failed": failed, "checks": checks}))
	get_tree().quit(1 if failed else 0)
