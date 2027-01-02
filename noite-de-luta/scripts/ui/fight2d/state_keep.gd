extends RefCounted
## Guarda tudo o que o palco e a vista 3D sabem da luta parada e devolve depois, no mesmo lugar: posições, molas,
## passos e poses de apoio. O replay da pausa usa os mesmos corpos da luta ao vivo, e quem volta dela tem de
## encontrar o golpe no ponto em que o deixou. Anda pelas variáveis dos scripts de `fight2d`, então um ajudante
## novo entra sozinho. Listas e dicionários voltam por dentro, e quem aponta para eles continua apontando.

const HOME := "res://scripts/ui/fight2d/"
const DEEP := 9
## A arena, a torcida, a imagem e a própria gravação não mudam com o replay, ou são refeitas a cada quadro.
const SCENERY := ["arena_bowl.gd", "crowd_people.gd", "arena_render.gd", "arena_load_3d.gd", "arena_grade.gd", "fight_tape.gd", "canvas_art.gd",
	"venue_design.gd", "arena_effects_3d.gd", "fight_quality.gd", "state_keep.gd"]
const SKIP := [&"_hist", &"tape", &"clips", &"_album", &"_pending", &"_sounds", &"_reel_tape", &"_meshes", &"_cast", &"_flags", &"_fence", &"brain", &"stage", &"view"]
## Só a casca: o que está dentro é grande e ninguém muda.
const FLAT := [&"replay", &"_best", &"_hl_pending"]

static var _names := {}
var _objects: Array = []
var _bags: Array = []
var _met := {}


func take(things: Array) -> void:
	for thing: Object in things:
		_object(thing, 0)


func give_back() -> void:
	for one: Array in _objects:
		var o: Object = instance_from_id(one[0])
		if o == null:
			continue
		var held: Dictionary = one[1]
		for key: StringName in held:
			o.set(key, _own(held[key]))
	for bag: Array in _bags:
		if bag[0] is Dictionary:
			var d: Dictionary = bag[0]
			d.clear()
			for key: Variant in bag[1]:
				d[key] = _own(bag[1][key])
		else:
			var a: Array = bag[0]
			a.resize((bag[1] as Array).size())
			for i in a.size():
				a[i] = _own(bag[1][i])


static func _packed(v: Variant) -> bool:
	return typeof(v) >= TYPE_PACKED_BYTE_ARRAY


## Lista compacta também é passada por referência: sai sempre uma cópia.
static func _own(v: Variant) -> Variant:
	return v.duplicate() if _packed(v) else v


static func _vars(script: Script) -> Array:
	if not _names.has(script):
		var out: Array = []
		for p: Dictionary in script.get_script_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not StringName(p.name) in SKIP:
				out.append(StringName(p.name))
		_names[script] = out
	return _names[script]


func _object(o: Object, deep: int) -> void:
	if o == null or _met.has(o.get_instance_id()):
		return
	var script: Script = o.get_script()
	if script == null or not script.resource_path.begins_with(HOME) or script.resource_path.get_file() in SCENERY:
		return
	# De nó só entram os que foram pedidos: os corpos e a arena se refazem a partir das poses.
	if o is Node and deep > 0:
		return
	_met[o.get_instance_id()] = true
	var held := {}
	_objects.append([o.get_instance_id(), held])
	for key: StringName in _vars(script):
		var v: Variant = o.get(key)
		held[key] = _own(v)
		_value(v, deep + 1, key in FLAT)


func _value(v: Variant, deep: int, flat := false) -> void:
	if deep > DEEP:
		return
	if v is Array or v is Dictionary:
		if v.is_read_only():
			return
		var copy: Variant = v.duplicate()
		_bags.append([v, copy])
		if flat:
			return
		if v is Array:
			for i in (v as Array).size():
				var it: Variant = v[i]
				if _packed(it):
					copy[i] = it.duplicate()
				else:
					_value(it, deep + 1)
		else:
			for key: Variant in v:
				var it: Variant = v[key]
				if _packed(it):
					copy[key] = it.duplicate()
				else:
					_value(it, deep + 1)
	elif v is Object and is_instance_valid(v):
		_object(v, deep + 1)
