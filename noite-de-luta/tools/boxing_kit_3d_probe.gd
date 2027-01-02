extends SceneTree
## godot --headless --script res://tools/boxing_kit_3d_probe.gd
## Confere o equipamento de dois atletas adultos fictícios, na luta e no traje de entrada.

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var errors := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func _gear(b: Human3D, r: Rig2D) -> void:
	var gear := b.skel.get_node_or_null("Boxe") as MeshInstance3D
	_check(gear != null, "Faltou o conjunto de boxe")
	if gear == null:
		return
	_check(gear.skin == b.cloth_mesh.skin, "Peças sem articulação no esqueleto do atleta")
	var arr := gear.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var tags: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var used := {}
	var pieces := {}
	var valid := true
	for i in points.size():
		var total := 0.0
		for j in range(i * 4, i * 4 + 4):
			total += weights[j]
			if weights[j] > .01:
				used[bones[j]] = true
		valid = valid and absf(total - 1.0) < .001 and points[i].is_finite()
		pieces[roundi(tags[i].x)] = true
	_check(valid and points.size() > 1000, "Vértices ou pesos inválidos")
	# Desde a 4.41.0 o pugilista entra de luva calçada: sapatilha, sola, cano e luva valem na luta e na entrada.
	_check(pieces.size() == 4, "Peça ausente")
	_check(arr[Mesh.ARRAY_INDEX].size() / 3 <= 2 * 6000 + 2 * 2200, "Malha pesada: %d triângulos" % (arr[Mesh.ARRAY_INDEX].size() / 3))
	for s in 2:
		_check(used.has(Body3D.side_bone(s, Body3D.P_SHIN)), "Cano sem apoio")
		_check(used.has(Body3D.side_bone(s, Body3D.P_FOOT)) and used.has(Human3D.B_BALL + s), "Sola rígida")
		_check(used.has(Human3D.B_HAND + s), "Articulação das luvas")
	_check(b.glove_mat.get_shader_parameter("boot") == r.boxing_boot, "Bota perdeu a cor escolhida")
	_check(b.glove_mat.get_shader_parameter("leather") == r.glove, "Cor da luva")
	var tape: Color = b.glove_mat.get_shader_parameter("tape")
	_check(Vector3(tape.r - r.glove.r, tape.g - r.glove.g, tape.b - r.glove.b).length() > 0.3, "Fita some na luva")
	_check(r.glove_oz == (8 if r.fem else 10) and not r.glove_strap, "Luva profissional fora do peso: %d onças" % r.glove_oz)


## Capacete só no amador e no sparring, leve, preso à cabeça e sem tapar os olhos.
func _headgear(w: GameWorld, f: Fighter) -> void:
	for bout: String in ["pro", "amador", "treino"]:
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.equip_boxer(f, false, bout)
		var holder := Node3D.new()
		var b := Human3D.make(r, holder)
		Studio._stand(b, r)
		var gear := b.skel.find_child("Capacete", true, false) as MeshInstance3D
		_check((gear != null) == (bout != "pro"), "Capacete errado no %s" % bout)
		_check(r.glove_strap == (bout != "pro"), "Fecho da luva errado no %s" % bout)
		if gear:
			var arr := gear.mesh.surface_get_arrays(0)
			var tris: int = arr[Mesh.ARRAY_INDEX].size() / 3
			_check(tris > 800 and tris <= 4000, "Capacete com %d triângulos" % tris)
			var d := HumanData.get_one()
			var skull := 0.0
			for q in d.tris["head"]:
				skull = maxf(skull, b.shape_pos[d.rpos[q]].y)
			var covered := 0
			var sound := true
			var eye := Vector3(-INF, 0.0, 0.0)
			for q in d.tris["eyes"]:
				eye.x = maxf(eye.x, b.shape_pos[d.rpos[q]].x)
				eye.y += b.shape_pos[d.rpos[q]].y / d.tris["eyes"].size()
			for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
				sound = sound and p.is_finite() and p.y < skull + 0.6 * b.unit
				if p.x > eye.x - 0.1 * b.unit and absf(p.y - eye.y) < 0.13 * b.unit and absf(p.z) < 0.42 * b.unit:
					covered += 1
			_check(sound, "Capacete fora da cabeça")
			_check(covered == 0, "Capacete na frente dos olhos (altura %.2f): %d pontos" % [eye.y / b.unit, covered])
		holder.free()


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 655
	for division: String in ["F57", "M93"]:
		var f := FighterGenerator.make(w, division, 76.0, 28, false, "BRA")
		_headgear(w, f)
		var r := Rig2D.from_fighter(w, f, 1.0)
		var mma_indices := 0
		var boxing_indices := 0
		for mode: String in ["mma", "boxe", "walk"]:
			if mode == "boxe":
				r.equip_boxer(f, division == "M93")
				r.boxing_boot = Color("#934A6C")
			elif mode == "walk":
				r.outfit = "walk"
			r.kit_panel = 3 if r.fem else 2
			r.kit_piping = 3
			var holder := Node3D.new()
			var b := Human3D.make(r, holder)
			Studio._stand(b, r)
			var indices: int = b.mesh_i.mesh.surface_get_array_index_len(0)
			if mode == "mma":
				mma_indices = indices
				_check(not b.skel.has_node("Boxe"), "MMA com botas de boxe")
				_check(b.glove_mat.get_shader_parameter("strap_c") == r.corner, "Fita de MMA")
			else:
				_gear(b, r)
				if mode == "boxe":
					boxing_indices = indices
				else:
					_check(boxing_indices == indices and indices < mma_indices, "Luvas e botas cobrem a malha interna")
				# Nenhum ponto do tronco ou coxa pode sumir junto com a mão e o pé.
				var skin: Array = b.mesh_i.mesh.surface_get_arrays(0)
				var vertices: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
				var visible := {}
				var toes_hidden := true
				for ix in skin[Mesh.ARRAY_INDEX]:
					visible[ix] = true
					toes_hidden = toes_hidden and vertices[ix].y > b.sole + .05
				var intact := true
				for ix in vertices.size():
					var v := vertices[ix]
					if absf(v.z) < 1.4 and v.y > b.sole + .6 and v.y < 1.3:
						intact = intact and visible.has(ix)
				_check(intact and toes_hidden, "Cobertura do corpo e biqueira")
			if mode != "walk":
				_check(b.cloth_mat.get_shader_parameter("panel") == r.kit_panel, "Painel do calção")
				_check(b.cloth_mat.get_shader_parameter("piping") == r.piping_color(), "Cor do acabamento")
				_check(b.cloth_mat.get_shader_parameter("boxing_kit") == r.boxing, "Cós trocado")
				var top: Vector4 = b.cloth_mat.get_shader_parameter("upper")
				_check((top.x > 0.0) == r.fem, "Top do conjunto")
			holder.free()
	print("Equipamento 3D — %d verificações, %d erros" % [checks, errors])
	quit(1 if errors else 0)
