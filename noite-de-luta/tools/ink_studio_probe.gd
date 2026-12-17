extends SceneTree
## Exercita o catálogo sem depender de uma GPU nem do sorteio da carreira.
var errors := 0


func _check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		errors += 1


func _initialize() -> void:
	call_deferred("_run")


func _textiles() -> void:
	_check(Wardrobe.FABRICS.size() == Wardrobe.MATERIALS.size(), "Material sem propriedades")
	var amplitudes := {}
	for fabric in Wardrobe.FABRICS.size():
		var actor := Rig2D.new()
		actor.kit_cut = "curto"
		actor.kit_fabric = fabric
		var peak := 0.0
		var friction := Wardrobe.surface_friction(fabric)
		_check(friction > 0.0 and friction < 1.0, "Atrito da lona fora da faixa")
		for i in 120:
			var t := i / 60.0
			var swing := smoothstep(0.0, 0.21, t) * (1.0 - smoothstep(0.22, 0.48, t))
			actor.pose = {"nl_h": 76.0 * swing}
			actor.secondary(1.0 / 60.0)
			peak = maxf(peak, absf(actor.pose.vent_nl))
		_check(peak > 0.001 and absf(actor.pose.vent_nl) < 0.0005, "Bainha sem resposta ou sem repouso")
		amplitudes[fabric] = peak
	_check(amplitudes[1] > amplitudes[5] and amplitudes[4] > amplitudes[3], "Compressão não conteve o movimento")


func _wrap() -> void:
	var rig := Rig2D.new()
	var contour := PackedVector2Array([Vector2(-0.6, -1.0), Vector2(0.66,0.0), Vector2(0.76,1.0)])
	var cache := {}
	var frame := Transform2D(Vector2.RIGHT * 10.0, Vector2.DOWN * 10.0, Vector2(0,10))
	for i in 7:
		rig._row(Vector2(0.0, i * 10.0 / 3.0), Vector2.RIGHT, 10.0 - i * 0.6, 10.0, Color.WHITE, i / 3.0)
	var first := rig._skin_wrap(cache, contour, frame, 1.0, 0.0, 1.0, 1.0)
	var second := rig._skin_wrap(cache, contour, frame, 1.0, 0.0, 1.0, 1.0)
	_check(first == second and rig._ink_warps == 1, "A tinta parada foi recalculada")
	rig._fr[3] *= 1.28
	var flex := rig._skin_wrap(cache, contour, frame, 1.0, 0.0, 1.0, 1.0)
	_check(flex[0] == first[0] and flex[1].x > first[1].x and flex[2] == first[2], "Tinta solta do bíceps")


func _run() -> void:
	_textiles()
	_wrap()
	var editor := load("res://scripts/ui/screens/look_screen.gd") as GDScript
	var screen = editor.new()
	var combinations := 0
	var motifs := {}
	var slots := {}
	for zone: String in InkStudio.ZONES:
		for side: float in [-1.0, 1.0]:
			var key := InkStudio.slot(zone, side)
			if slots.has(key):
				continue
			slots[key] = true
			for m: String in InkStudio.available(zone):
				var pc := InkStudio.piece(zone, side, {"m":m}, 1717, 26)
				var art := RigInk.motif(pc)
				var prep := RigInk.prepare(art, pc.fade, 0.44)
				var drawing := RigInk.bake(prep, 24.0, pc.z)
				_check(drawing.get("p", []).size() == drawing.get("m", []).size(), "Cores e malha em %s / %s" % [key, m])
				_check(not drawing.is_empty(), "Peça vazia em %s / %s" % [key, m])
				for pt: Vector2 in drawing.get("p", []):
					if not pt.is_finite():
						_check(false, "Coordenada inválida em %s / %s" % [key, m])
						break
				combinations += 1
				motifs[m] = true
	_check(motifs.size() == InkStudio.NAMES.size(), "Catálogo incompleto")
	for m: String in InkStudio.NAMES:
		for finish in range(1,4):
			var pc := InkStudio.piece("delt", 1, {"m":m,"finish":finish,"turn":2}, 1717, 26)
			var mesh := RigInk.bake(RigInk.prepare(RigInk.motif(pc), pc.fade, 0.44), 33.0, pc.z)
			_check(not mesh.is_empty() and mesh.p.size() == mesh.m.size(), "Acabamento %d de %s" % [finish,m])
	for id: String in InkStudio.FLASH:
		var spec := InkStudio.clean({"delt_l":{"m":id, "flip":true}})
		var mirrored := InkStudio.piece("delt",1.0,spec.delt_l,9925,26)
		var inverted := InkArt.motif(mirrored)
		mirrored.flip = false
		var normal := InkArt.motif(mirrored)
		_check(not normal.is_empty() and inverted.size() == normal.size() and inverted != normal, "Orientação em " + id)
	var bad := InkStudio.clean({"unknown":{"m":"rose"}, "calf_r":{"m":"inexistente"}, "delt_l":{"m":"koi", "size":200, "tone":-1}, "neck_l":5})
	_check(bad.size() == 1 and bad.delt_l.size == 2 and bad.delt_l.tone == 0, "Validação de dados externos")
	var w := GameWorld.new()
	w.rng.seed = 185
	var bodies := 0
	for division: String in ["M77", "F57"]:
		var f := FighterGenerator.make(w, division, 72.0, 0, false, "BRA")
		var age := w.age_of(f)
		var state := w.rng.state
		var original := f.look.duplicate(true)
		for preset: String in editor.FRAMES:
			f.look = original.duplicate(true)
			for power: int in [50, 75, 100]:
				var axes: Dictionary = editor.frame_values(preset, power)
				for axis: String in axes:
					f.look["an_" + axis] = axes[axis]
				# Passa pelo mesmo arredondamento da carreira e pelo JSON.
				screen._f = Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
				screen._build_power = 0
				_check(screen._current_frame() == preset and screen._build_power == power,
					"%s perdeu a intensidade de %d%% ao carregar" % [preset, power])
				screen._f.look.an_torso += 0.01
				_check(screen._current_frame() == "", preset + " ignorou o ajuste do tronco")
			var values: Dictionary = editor.frame_values(preset)
			for axis: String in values:
				f.look["an_" + axis] = values[axis]
			f.look.merge({"tt":0, "semente":91832, "chest_hair":0.62, "ink":{
				"neck_r":{"m":"star"}, "delt_l":{"m":"honeycomb", "size":1, "flip":true, "tone":7, "turn":2, "wear":2, "finish":2},
				"forearm_r":{"m":"peony"}, "thigh_l":{"m":"wolf"}, "calf_r":{"m":"koi"}}}, true)
			var row := {}
			RosterLook.write(row, f)
			var copy := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
			copy.look.erase("ink")
			RosterLook.apply(JSON.parse_string(JSON.stringify(row)), copy)
			var face := FaceGen.features(f.face_seed, f.eth, age, f.look)
			var other := FaceGen.features(copy.face_seed, copy.eth, age, copy.look)
			var expected := RigInk.for_face(face)
			_check(other.ink_options.delt_l.flip and other.ink_options.delt_l.finish == 2 and other.ink_options.delt_l.turn == 2 and other.ink_options.delt_l.wear == 2 and other.ink_options.delt_l.tone == 7, "Inclinação, desgaste e pigmento da tinta")
			_check(expected.size() == 5 and expected == RigInk.for_face(other), preset + " perdeu tatuagens no elenco")
			_check(face.anatomy == other.anatomy, preset + " perdeu proporções no elenco")
			var measures := AthleteAnatomy.measure(face, f.height_cm, f.reach_cm)
			var span: float = measures.socket_span + 2.0 * (measures.hand + measures.upper_arm + measures.forearm)
			_check(absf(span * measures.unit_cm - f.reach_cm) < 0.1, preset + " mudou a envergadura")
			var rig := Rig2D.from_fighter(w, copy, 1.0)
			rig._ink_ready()
			_check(expected == rig._inks, preset + " diverge na luta")
			_check(w.rng.state == state, "O desenho consumiu o sorteio da carreira")
			bodies += 1
	screen.free()
	print("Estúdio · %d motivos, %d posições, %d combinações, %d físicos, %d falhas" % [motifs.size(), slots.size(), combinations, bodies, errors])
	quit(1 if errors else 0)
