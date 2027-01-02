extends SceneTree
## godot --headless --path . -s res://tools/groom_3d_probe.gd
## Um adulto fictício. Não persiste preferências nem sorteia uma nova carreira.

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")

var failures := 0
var body_vertices := PackedInt32Array()
var lock_vertices := PackedInt32Array()
var blade_counts := PackedInt32Array()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr(label)


func _head(r: Rig2D, d: HumanData) -> PackedVector3Array:
	var p := d.pos.duplicate()
	HumanFit.face_details(r, d, p, d.joints.duplicate())
	return p


func _profile(r: Rig2D) -> void:
	var d := HumanData.get_one()
	var saved := r.face
	r.face = saved.duplicate()
	var neutral := _head(r, d)
	for key in ["chin_advance", "masseter", "malar_width", "arch_relief", "nose_root", "cheek_pad"]:
		r.face[key] = 0.0
		var low := _head(r, d)
		r.face[key] = 1.42
		var high := _head(r, d)
		var maximum := 0.0
		var affected := 0
		for i in low.size():
			var shift := low[i].distance_to(high[i])
			if shift > 0.0001:
				maximum = maxf(maximum, shift)
				affected += 1
				if d.pos[i].y < 5.91 or d.pos[i].x < 0.5:
					_check(false, key + " fora da região facial")
					break
		_check(maximum > 0.02 and maximum < 0.18 and affected > 8, "%s, %d vértices, %.5f dm" % [key, affected, maximum])
		r.face[key] = saved[key]
	r.face = saved
	_check(_head(r,d) == neutral, "O relevo de um atleta contaminou o seguinte")


func _fibers(r: Rig2D, level: int) -> void:
	AppSettings.fight_quality = level
	var holder := Node3D.new()
	var body := Human3D.make(r, holder)
	var dress := HumanDress.new(body, r)
	var scalp := body.head_mesh.mesh.surface_get_arrays(0)
	var shell := body.surface
	body_vertices.append(body.mesh_i.mesh.surface_get_array_len(0))
	_check(shell.get_shader_parameter("ultra_groom") == (level == Quality.ULTRA), "Detalhe da sobrancelha")
	_check(not body.hair_mats.is_empty(), "Atleta sem cabelo")
	for mat in body.hair_mats:
		if mat.shader != HumanStrands.SHADER:
			_check(mat.get_shader_parameter("detail_fibers") == (level >= Quality.HIGH), "Detalhe do material dos fios")
			_check(mat.get_shader_parameter("ultra_groom") == (level == Quality.ULTRA), "Feixes da raiz")
		for key in ["scalp_growth", "whorl", "beard_growth", "beard_cut", "beard_silver"]:
			_check(mat.get_shader_parameter(key) == shell.get_shader_parameter(key), "Divergência entre pele e fios em " + key)
	var gray: Vector3 = shell.get_shader_parameter("beard_silver")
	_check(gray.z > 0.9 and gray.y == 0.0, "Grisalho localizado no queixo")
	for beard in [false, true]:
		var label := "barba" if beard else "cabelo"
		var kind := HumanStrands.Kind.BEARD if beard else HumanStrands.Kind.HAIR
		var loose := body.strands != null and body.strands.has(kind)
		# Com fio de verdade não sobra camada pintada por baixo, que fazia touca; sem ele a camada tem de existir.
		var layer := dress.fibers(scalp, beard)
		_check(layer.is_empty() == loose, "Camada e fio ao mesmo tempo, ou nenhum dos dois, em " + label)
		_check(layer == dress.fibers(scalp, beard), "Malha variável no mesmo penteado")
		var count := 0
		if loose:
			var at := body.strands._kinds.find(kind)
			count = body.strands._counts[at] * HumanStrands.CHUNK
			var own: ShaderMaterial = body.strands.materials[at]
			_check(own.get_shader_parameter("girth") > 0.0029 and own.get_shader_parameter("girth") < 0.0095, "Grossura do fio")
			_check((own.get_shader_parameter("roots") as Texture2D).get_height() * 128 >= count, "Fio sem raiz")
		blade_counts.append(count)
		print("Perfil %d, %s, %d fios" % [level, label, count])
		_check(count <= (HumanStrands._full[kind] if count > 0 else 0), "Limite de fios em " + label)
		_check((count > 0) == (level >= Quality.BALANCED), "Perfil inadequado em " + label)
	# Mesmo rabo de cavalo nos quatro níveis. A malha da trança comprida
	# usa um material próprio e precisa respeitar a mesma preferência.
	var original := r.hair_shape
	r.hair_shape = original.duplicate()
	r.hair_shape.merge({"rows": 0, "bun": HairShape.BUN_TAIL, "strands": false}, true)
	var locks := HumanLocks.make(r, holder)
	var mat := locks.loose.material_override as ShaderMaterial
	_check(mat.get_shader_parameter("detail") == (level >= Quality.HIGH), "Detalhe do cabelo preso")
	_back(locks, r, mat)
	lock_vertices.append(locks.loose.mesh.surface_get_array_len(0))
	r.hair_shape = original
	holder.free()


# Guarda inclinada de uma luta F57. Antes o centro da trança atravessava
# o centro das esferas de colisão e os dois lados saíam pelo peito.
func _back(locks: HumanLocks, r: Rig2D, mat: ShaderMaterial) -> void:
	var neck := Vector3(-1.729, 4.879, -.149)
	var hip := Vector3(-2.037, 3.755, -.25)
	var head := Vector3(-1.240, 5.233, -.094)
	var fw := Vector3(.931, -.363, .045).normalized()
	var up := Vector3(.363, .932, .017).slide(fw).normalized()
	var original := Vector4.ZERO
	for angle: float in [0., .79, -1.46, 2.07, 0.]:
		var basis := Basis(Vector3.BACK, angle)
		locks.pose(r, basis*head, basis*fw, basis*up, 1.016, basis*neck, basis*hip)
		var plane: Vector4 = mat.get_shader_parameter("back_plane")
		var back := Vector3(plane.x,plane.y,plane.z)
		var pin := locks.loose.transform.origin
		_check(is_equal_approx(back.length(),1.) and back.dot(basis*fw) < -.65, "Trança projetada para a frente")
		_check(absf(back.dot(basis*(neck-hip))) < .0001, "Plano inclinado sobre o torso")
		_check(is_equal_approx(plane.w,back.dot(pin-basis*neck)), "A presilha saiu da nuca")
		if angle == 0.:
			_check(original == Vector4.ZERO or original == plane, "A reprise mudou o contato da trança")
			original = plane


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 21
	var f := FighterGenerator.make(w, "M77", 72.0, 28, false, "BRA")
	f.look.merge({"hs": 18, "bd": 3, "beard_silver": 2}, true)
	const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
	_check(Studio._studio_rig(w,f,0).corner == UIColors.CORNER_RED,"Fita vermelha")
	_check(Studio._studio_rig(w,f,1).corner == UIColors.CORNER_BLUE,"Fita azul")
	var r := Rig2D.from_fighter(w, f, 1.0)
	var initial := w.rng.state
	_profile(r)
	AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
	for level in [Quality.PERFORMANCE, Quality.BALANCED, Quality.HIGH, Quality.ULTRA]:
		_fibers(r, level)
	print("Vértices de corpo ", body_vertices, ", cabelo preso ", lock_vertices)
	_check(body_vertices[0] == body_vertices[1] and body_vertices[1] < body_vertices[2] and body_vertices[2] == body_vertices[3], "Refinamento do corpo por nível")
	_check(lock_vertices[0] == lock_vertices[1] and lock_vertices[1] < lock_vertices[2] and lock_vertices[2] < lock_vertices[3], "Detalhe do rabo de cavalo por nível")
	_check(blade_counts.size() == 8 and blade_counts[4] < blade_counts[6] and blade_counts[5] < blade_counts[7], "Mais fios no Ultra")
	_check(initial == w.rng.state, "Sorteio indevido na carreira")
	print("Relevo e fios 3D, falhas ", failures)
	quit(1 if failures else 0)
