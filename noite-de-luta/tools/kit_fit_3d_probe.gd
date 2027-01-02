extends SceneTree
## godot --headless --script res://tools/kit_fit_3d_probe.gd
## Medidas do material que o jogo entrega à GPU. Amostra os dois extremos
## do ajuste, a ficha sem controles e o espaço para flexionar a perna.

const Pose := preload("res://scripts/ui/fight2d/faceoff_pose_3d.gd")
var errors := 0
var checks := 0
var fits := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if errors < 8:
			push_error(label)
		errors += 1


func _pattern(body: Human3D, r: Rig2D) -> void:
	var dress := HumanDress.new(body, r)
	var kind := "boxe" if r.boxing else r.kit_cut
	var previous_hem := 0.0
	for length: float in [0.82, 1.0, 1.12]:
		r.kit_length = length
		var old_ease := 0.0
		var hem := 0.0
		for fit: float in [0.65, 1.0, 1.30]:
			r.kit_fit = fit
			var mat := dress.cloth()
			var cut: Vector4 = mat.get_shader_parameter("cut")
			var band: float = mat.get_shader_parameter("band_width")
			_check(cut.is_finite() and cut.x > 0.29 and cut.x <= 0.951, "Barra fora da coxa em " + kind)
			# A bermuda larga de luta solta mais pano desde que as dobras vêm de simulação.
			_check(cut.y > old_ease and cut.y < 0.53, "Folga sem progressão em " + kind)
			_check(hem == 0.0 or is_equal_approx(cut.x, hem), "Folga alterou a altura em " + kind)
			# O cós desceu para o osso do quadril, como no calção de luta de verdade. A costura de baixo ainda
			# precisa ficar 4 cm acima da virilha, onde o pano se divide nas duas pernas.
			_check(band > 0.06 and band + cut.w < -0.080, "Cós deslocado em " + kind)
			_check(bool(mat.get_shader_parameter("boxing_kit")) == r.boxing, "Modalidade em " + kind)
			if r.boxing:
				_check(band >= 0.15 and cut.z == 0.0 and cut.x > 0.7, "Corte de boxe")
			var tight := kind in ["sunga", "vale"]
			_check((cut.y < 0.024) == tight, "Compressão confundida com tecido solto em " + kind)
			var vent := cut.z * (0.85 if cut.z > 0.1 else 0.35)
			var lift := 0.015 if tight else 0.104
			_check(cut.x - vent - lift > 0.15, "Fenda atingiu o quadril em " + kind)
			var lining := dress.lining_limits(cut)
			# No modelo duplo quem cobre a pele até embaixo é o forro, que passa da barra de fora.
			var edge := 0.486 - 4.181 * (HumanDress.liner_hem(cut) - 0.015 if kind == "duplo" else cut.x - vent - lift)
			_check(lining.x > lining.y and lining.x < 0.486 - 5.404 * cut.w, "Cós fora do abdome em " + kind)
			_check(lining.y < edge and lining.y + 0.5 > edge + 0.20, "Recuo da pele fora da barra em " + kind)
			# O fio do bordado não muda a circunferência do calção.
			r.kit_width = 1.22 if r.kit_width < 1.1 else 0.86
			_check(dress.shorts_cut().is_equal_approx(cut), "Bordado alterou o molde em " + kind)
			hem = cut.x
			old_ease = cut.y
			fits += 1
		_check(hem > previous_hem, "Comprimento sem progressão em " + kind)
		previous_hem = hem


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 16559
	for division: String in ["F57", "M93"]:
		var f := FighterGenerator.make(w, division, 71.0, 28, false, "BRA")
		f.look.erase("sh_length")
		f.look.erase("sh_fit")
		var r := Rig2D.from_fighter(w, f, 1.0)
		_check(r.kit_length == 1.0 and r.kit_fit == 1.0, "Ficha antiga")
		f.look.merge({"sh_length":0.88, "sh_fit":1.23}, true)
		r = Rig2D.from_fighter(w, f, 1.0)
		_check(is_equal_approx(r.kit_length, 0.88) and is_equal_approx(r.kit_fit, 1.23), "Leitura da ficha")
		var holder := Node3D.new()
		var b := Human3D.make(r, holder)
		Pose.pose(b, r, null, 0)
		var ring := b.cloth_mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = ring[Mesh.ARRAY_VERTEX]
		var tags: PackedFloat32Array = ring[Mesh.ARRAY_CUSTOM0]
		var counts := [0,0]
		for i in points.size():
			if tags[4*i] == 1.0 and tags[4*i+1] > 0.15 and tags[4*i+1] < 0.95:
				counts[int(tags[4*i+3] > 0)] += 1
				_check(points[i].is_finite(), "Vértice inválido")
		_check(counts.min() > 50, "Molde ausente em uma perna")
		r.kit_label = ""
		for kind: String in Wardrobe.CUT_IDS:
			r.kit_cut = kind
			_pattern(b, r)
		r.equip_boxer(f, false)
		_pattern(b, r)
		holder.free()
	print("Caimento 3D · %d moldes · %d verificações · %d erros" % [fits, checks, errors])
	quit(1 if errors else 0)
