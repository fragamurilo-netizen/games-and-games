class_name CrowdPeople
extends RefCounted
## Torcida em 3D nas primeiras filas, nas mesas e na grade do corredor: gente com corpo, rosto e roupa do próprio jogo,
## que senta, bate palma, filma, pula, aponta e vaia no tempo da luta. As filas de trás continuam como figuras.
## Malhas, fotos e ações: `tools/corpo3d/assar_plateia.gd` e `montar_plateia.py`. Desenho: `crowd_people.gdshader`.

## Lugar: na cadeira (levanta quando a luta esquenta), em pé na grade, trabalhando na mesa.
enum Place { SEAT, RAIL, DESK }

const PHONE := ["res://data/corpo3d/plateia.bin", "res://assets/corpo3d/plateia.png"]
const SHIRTS := ["#17191E", "#7E1C28", "#C4C6CB", "#1D3152", "#26282E", "#525C67", "#22343F", "#8F7650", "#101114", "#39453A",
	"#D3CFC6", "#5E2542", "#1C2026", "#184754", "#43362B", "#2C2F37", "#B4B9C1", "#2A2D34", "#6E1F1F", "#DCDAD4", "#213A62",
	"#34373E", "#4F5660", "#7D5F2C", "#0F1013", "#1B1C20"]
const SUITS := ["#15171C", "#1B2233", "#23262D", "#2B2F37", "#1A1C22", "#343840", "#33262B"]
## Tudo que as figuras de trás recebem de luz e de reação vale aqui também.
const SHARED := [&"reaction", &"still", &"gap", &"star", &"star_tint", &"house", &"spill", &"boo", &"sweep_on", &"sweep", &"sweep_ink"]

static var _packs := {}

var nodes: Array[MultiMeshInstance3D] = []
var mat := ShaderMaterial.new()
var _lead: ShaderMaterial


## Malhas e texturas de um arquivo, montadas uma vez só. Vazio quando o arquivo falta: a torcida fica só com as figuras.
static func pack(fine: bool) -> Dictionary:
	var at: String = "arena/plateia" if fine and PcAssets.has("arena/plateia.bin") else ""
	if _packs.has(at):
		return _packs[at]
	var out := {}
	var data := PcAssets.bytes(at + ".bin") if at != "" else FileAccess.get_file_as_bytes(PHONE[0])
	if data.size() > 12 and data.slice(0, 4).get_string_from_ascii() == "PLT1":
		var head := data.decode_u32(4)
		var info: Dictionary = JSON.parse_string(data.slice(12, 12 + head).get_string_from_utf8())
		var raw := data.slice(12 + head).decompress(data.decode_u32(8), FileAccess.COMPRESSION_DEFLATE)
		# meshes[distância][pessoa], da malha de perto para a de longe.
		var meshes := []
		for k in (info.pessoas[0].malhas as Array).size():
			var level: Array[ArrayMesh] = []
			for who: Dictionary in info.pessoas:
				level.append(_mesh(raw, int(who.malhas[k].em), int(who.malhas[k].v), int(who.malhas[k].t)))
			meshes.append(level)
		var moves := Image.create_from_data(int(info.largura), int(info.linhas), false, Image.FORMAT_RGBAH, raw.slice(int(info.tabela)))
		out = {"meshes": meshes, "moves": ImageTexture.create_from_image(moves), "suits": info.pessoas.map(func(who: Dictionary) -> bool: return bool(who.get("terno", false))), "frames": float(info.quadros), "bones": float(info.ossos),
			"people": PcAssets.take(at + ".png", PHONE[1]) if at != "" else load(PHONE[1])}
	_packs[at] = out
	return out


static func _mesh(raw: PackedByteArray, at: int, count: int, tris: int) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = raw.slice(at, at + count * 12).to_vector3_array()
	at += count * 12
	arrays[Mesh.ARRAY_NORMAL] = raw.slice(at, at + count * 12).to_vector3_array()
	at += count * 12
	arrays[Mesh.ARRAY_TEX_UV] = raw.slice(at, at + count * 8).to_vector2_array()
	at += count * 8
	# Em ponto flutuante: no celular (GL) o formato de quatro bytes chega à placa só com o primeiro valor.
	for slot: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		var wide := PackedFloat32Array()
		wide.resize(count * 4)
		for i in count * 4:
			wide[i] = raw[at + i] * (1.0 if slot == Mesh.ARRAY_CUSTOM0 else 1.0 / 255.0)
		arrays[slot] = wide
		at += count * 4
	arrays[Mesh.ARRAY_INDEX] = raw.slice(at, at + tris * 12).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	# De braços para o alto e pulando a pessoa sai bastante da caixa dela.
	mesh.custom_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.5, 12.5, 6.0))
	return mesh


## `spots`: [lugar, giro (0 olha para +Z), escala, luz, tipo de lugar, malha (0 perto, 1 longe...)].
## `lead` é o material das figuras de trás. Com `shirts`, ninguém de terno: gente de academia, nestas cores.
static func make(parent: Node3D, spots: Array, lead: ShaderMaterial, fine: bool, tint: Color, rng: RandomNumberGenerator, shirts: Array = []) -> CrowdPeople:
	var kit := pack(fine)
	if kit.is_empty() or spots.is_empty():
		return null
	var c := CrowdPeople.new()
	c._lead = lead
	c.mat.shader = preload("res://scripts/ui/fight2d/crowd_people.gdshader")
	c.mat.set_shader_parameter(&"people", kit.people)
	c.mat.set_shader_parameter(&"moves", kit.moves)
	c.mat.set_shader_parameter(&"frames", kit.frames)
	c.mat.set_shader_parameter(&"bones", kit.bones)
	c.mat.set_shader_parameter(&"house_tint", tint)
	var meshes: Array = kit.meshes
	# Por pedaço da arena, para o que está atrás da câmera não ser desenhado.
	var groups := {}
	var last := -1
	for s: Array in spots:
		var p: Vector3 = s[0]
		var cast: int = meshes[0].size()
		var who := rng.randi() % cast
		if who == last:
			who = (who + 1 + rng.randi() % (cast - 1)) % cast
		while not shirts.is_empty() and kit.suits[who]:
			who = rng.randi() % cast
		last = who
		var key := Vector3i(floori(fposmod(atan2(p.z, p.x), TAU) / TAU * 3.999), who, mini(int(s[5]), meshes.size() - 1))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(s)
	for key: Vector3i in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[key.z][key.y]
		mm.instance_count = groups[key].size()
		var dyes: Array = SUITS if kit.suits[key.y] else (shirts if not shirts.is_empty() else SHIRTS)
		for i in mm.instance_count:
			var s: Array = groups[key][i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(s[1]) - PI * 0.5).scaled_local(Vector3.ONE * float(s[2])), s[0]))
			mm.set_instance_color(i, Color(Color(dyes[rng.randi() % dyes.size()]), float(s[3])))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), float(s[4])))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = c.mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		c.nodes.append(node)
	c.follow()
	return c


## Uma vez por quadro: a mesma luz, a mesma reação e a mesma vaia das figuras de trás.
func follow() -> void:
	for key: StringName in SHARED:
		var v: Variant = _lead.get_shader_parameter(key)
		if v != null and key != &"still":
			mat.set_shader_parameter(key, v)
