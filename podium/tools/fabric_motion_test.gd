extends Node
## Mede as partículas reais do uniforme contra a posição presa aos ossos.
## bash tools/run.sh --foto fabric_motion_test
const DT := 1.0 / 60.0
var failures := 0


func _ready() -> void:
	if RenderingServer.get_rendering_device() == null:
		print("A medição do tecido requer Vulkan.")
		get_tree().quit(2)
		return
	Gfx.level = Gfx.ALTA
	AthleteBody.warm_up()
	Athlete.lod = false
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	for id: String in ["fut_m", "basq_f"]:
		seed(78)
		Athlete.rv.seed = 78
		var ev := Roster.event(id)
		var a := Cast.make(Roster.person(ev, "BRA", 6), ev.kit, false, 6)
		add_child(a)
		a.set_process(false)
		camera.position = Vector3(0, 1, 5)
		await get_tree().process_frame
		if a.cloth.is_empty() or a.cloth.p.size() != 2:
			push_error("Uniforme ausente em " + id)
			get_tree().quit(1)
			return
		var samples := [_select(a, 0), _select(a, 1)]
		for i in 60:
			var heading := 1.12 * smoothstep(0.26, 0.67, i * DT)
			var speed := 7.5 * smoothstep(0.0, 0.22, i * DT) * (1.0 - smoothstep(0.68, 0.91, i * DT))
			a.rotation.y = heading
			a.position += a.basis.z * speed * DT
			a.run_at(speed)
			a.advance(DT)
			Cloth.tick()
			if i >= 5:
				for part in 2:
					_measure(a.cloth.p[part], samples[part])
		for part in 2:
			var data: Dictionary = samples[part]
			var count: int = data.count
			var mean: float = data.mean / maxi(count, 1)
			var rms := sqrt(data.steps / maxi(1, data.changes))
			print("%s %s · %d amostras, movimento %.2f mm, máximo %.2f mm, RMS/quadro %.2f mm, pico %.2f mm" % [
				id, "camisa" if part == 0 else "calção", count, mean * 1000, data.peak * 1000, rms * 1000, data.step * 1000])
			print("  Acima de 2 cm %d, deformados %d, ancoragem %.3f mm (%d), margem excedida %d" % [
				data.spikes, data.strain, data.anchor * 1000, data.anchors, data.bad])
			# A peça precisa oscilar sem sair da margem de contato.
			# O limite entre quadros é em relação ao molde já animado.
			if count < 120 or data.bad > 0 or data.anchor > 0.0001 or data.anchors == 0 or mean < 0.001:
				failures += 1
			if part == 0 and not bool(a.spec.por_dentro) and data.lift == 0:
				failures += 1
			if data.step > 0.035 or data.spikes > 0.035 * data.changes or data.strain < 0.10 * count:
				failures += 1
		a.free()
	print("Tecido em movimento · %d falhas" % failures)
	get_tree().quit(int(failures > 0))


func _select(a: Athlete, part: int) -> Dictionary:
	var piece: Dictionary = a.body.pieces[part]
	var rest: PackedFloat32Array = piece.sim.to_float32_array()
	var data := {"rest":rest, "idx":PackedInt32Array(), "prev":{}, "count":0, "mean":0.0,
		"spikes":0, "changes":0, "steps":0.0, "strain":0, "lift":0, "anchors":0, "bad":0, "peak":0.0, "anchor":0.0, "step":0.0}
	var mesh: Mesh = a.body.mesh.mesh
	for s in mesh.get_surface_count():
		if mesh.surface_get_material(s) != piece.mat:
			continue
		var buffers := mesh.surface_get_arrays(s)
		var c0: PackedFloat32Array = buffers[Mesh.ARRAY_CUSTOM0]
		var c1: PackedFloat32Array = buffers[Mesh.ARRAY_CUSTOM1]
		var hem := float(a.spec.barra)
		for j in range(0, c0.size(), 4):
			# Meça todas as âncoras, inclusive as sob o cós e na gola.
			if rest[j * 2 + 3] < 0.0005:
				data.idx.append(j / 4)
				continue
			var t := c1[j + 2]
			if part == 0:
				if c0[j + 2] > 0.25 or t > 0.88 or t < maxf(hem, float(a.spec.cintura) if a.spec.por_dentro else hem):
					continue
			elif c1[j + 1] > a.spec.perna or t > (float(a.spec.cintura) if a.spec.por_dentro else hem):
				continue
			data.idx.append(j / 4)
	return data


func _measure(piece: Dictionary, data: Dictionary) -> void:
	var pos := Cloth._rd.buffer_get_data(piece.own[1]).to_float32_array()
	var target := Cloth._rd.buffer_get_data(piece.own[4]).to_float32_array()
	var rest: PackedFloat32Array = data.rest
	for i: int in data.idx:
		var k := i * 8
		var j := i * 4
		var diff := Vector3(pos[j] - target[k], pos[j + 1] - target[k + 1], pos[j + 2] - target[k + 2])
		var normal := Vector3(target[k + 4], target[k + 5], target[k + 6])
		if not diff.is_finite() or not normal.is_finite() or not is_finite(pos[j + 3]) or absf(pos[j + 3] - 1.0) > 0.251:
			data.bad += 1
			continue
		var delta := diff.length()
		if rest[k + 3] < 0.0005:
			data.anchors += 1
			data.anchor = maxf(data.anchor, delta)
			continue
		var gap := rest[k + 7]
		# A aba que passa por cima da coxa usa a cápsula da perna.
		if gap < 0.985 and diff.dot(normal) < -0.25 * gap - 0.0001:
			data.bad += 1
		data.lift += int(target[k + 3] > 1.05)
		data.count += 1
		data.mean += delta
		data.peak = maxf(data.peak, delta)
		if data.prev.has(i):
			var change := diff.distance_to(data.prev[i])
			data.changes += 1
			data.steps += change * change
			data.spikes += int(change > 0.020)
			data.step = maxf(data.step, change)
		data.strain += int(absf(pos[j + 3] - 1.0) > 0.02)
		data.prev[i] = diff
