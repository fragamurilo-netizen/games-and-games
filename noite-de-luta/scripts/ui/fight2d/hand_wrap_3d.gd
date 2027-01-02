extends RefCounted
## Bandagem: tira de algodão que dá a volta no punho, cruza o dorso da mão e fecha nos nós, com o velcro no punho. O pano sai da
## pele da própria mão e acompanha os dedos. Quem treina sem luva está de bandagem; quem vai bater veste a luva por cima.

const MATERIAL := preload("res://scripts/ui/fight2d/boxing_kit_3d.gdshader")
const WRAP := 7
## Cores de academia: cru, branco, preto, vermelho, azul e amarelo.
const CLOTHS := ["#D9D0BC", "#E6E3DA", "#1C1D21", "#A3161B", "#1F3F86", "#C9A227"]


static func colour(r: Rig2D) -> Color:
	return Color(CLOTHS[[0, 0, 1, 1, 2, 2, 3, 4, 5][absi(hash([int(r.face.get("seed", 0)), "bandagem"])) % 9]])


static func wear(body: Human3D, r: Rig2D, tint := Color(0, 0, 0, 0)) -> MeshInstance3D:
	var d := HumanData.get_one()
	var skin := body._surface(d, "body", body.shape_pos, body._normals_of(d, body.shape_pos, ["body"]))
	var arr := HumanDress.new(body, r).mitts(skin, d, false)
	var palm: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var hem: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv := PackedVector2Array()
	var tag := PackedVector2Array()
	for i in hem.size():
		# Volta em torno da mão e caminho do antebraço aos nós, em decímetros do molde.
		uv.append(Vector2(palm[i * 4], palm[i * 4 + 2]))
		tag.append(Vector2(WRAP, clampf(palm[i * 4 + 3], -1.2, 1.4)))
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = tag
	# A beira dos dedos e a do antebraço, para a tira acabar em linha reta.
	var edge := PackedColorArray()
	for i in hem.size():
		edge.append(Color(clampf(hem[i].x * 2.0 + 0.5, 0.0, 1.0), 0, 0))
	arr[Mesh.ARRAY_COLOR] = edge
	var m := ArrayMesh.new()
	body._layer(m, arr, [])
	var mat := ShaderMaterial.new()
	mat.shader = MATERIAL
	var c := tint if tint.a > 0.5 else colour(r)
	mat.set_shader_parameter("leather", c)
	mat.set_shader_parameter("panel", c.darkened(0.55) if c.get_luminance() > 0.35 else Color("#55585F"))
	mat.set_shader_parameter("thread", Color("#E9E5DA") if c.get_luminance() < 0.5 else Color("#2A2B30"))
	var mi := body._instance(m, mat)
	mi.name = "Bandagem"
	return mi
