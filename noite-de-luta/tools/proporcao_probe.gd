extends SceneTree
## Proporção de verdade entre a jaula, os atletas e quem trabalha na noite, na mesma régua (`ArenaBowl.METER`):
## godot --headless --path . --script res://tools/proporcao_probe.gd
## O octógono grande tem 30 pés entre painéis, a grade 1,75 m da lona ao topo e a passarela 1,20 m; cada corpo tem a
## altura da ficha dele, do calcanhar ao alto do crânio, e a cabeça o tamanho de uma cabeça de gente.
const M := ArenaBowl.METER
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHA: ", what)


## [altura, cabeça, peso da malha] em centímetros e quilos.
func measure(r: Rig2D) -> Vector3:
	var holder := Node3D.new()
	var d := HumanData.get_one()
	var b := Human3D.make(r, holder)
	var p := b.shape_pos
	var top := -INF
	for q: int in d.tris["head"]:
		var v: int = d.rpos[q]
		if d.pos[v].y > 7.0:
			top = maxf(top, p[v].y)
	var span := HumanPortrait.spans(d, p)
	var k := 100.0 / M
	var out := Vector3((top - b.sole) * k, (top - span.x + span.y) * k, HumanFit.volume(d, p) * pow(k, 3) / 1000.0)
	holder.free()
	return out


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await arena()
	athletes()
	staff()
	print("Proporção · %d verificações · %d falhas" % [checks, failures])
	quit(mini(failures, 1))


func arena() -> void:
	var w := WorldGenerator.generate(7)
	var pair: Array = w.fighters.values().slice(0, 2)
	for ring in [false, true]:
		var stage := FightStage2D.new()
		if ring:
			stage.setup_boxing(w, pair[0], pair[1])
		else:
			stage.setup(w, pair[0], pair[1])
		stage.set_process(false)
		var view := FightView3D.new()
		view.setup(stage)
		view.size = Vector2(576, 324)
		root.add_child(view)
		view.set_process(false)
		var wide: float = view._bowl.apothem * 2.0 / M
		if ring:
			check(wide > 4.9 and wide < 7.4, "ringue com %.2f m entre as cordas" % wide)
		else:
			check(absf(wide - 30.0 * 0.3048) < 0.03 or absf(wide - 25.0 * 0.3048) < 0.03, "octógono com %.2f m" % wide)
			var fence: float = (FightView3D.FENCE_H + 0.55) / M
			check(absf(fence - 1.753) < 0.02, "grade com %.2f m" % fence)
			check(absf(view._bowl.walkway / M - 1.22) < 0.05, "passarela com %.2f m" % (view._bowl.walkway / M))
			var gate := preload("res://scripts/ui/fight2d/cage_trim_3d.gd").GATE / M
			check(gate > 0.88 and gate < 1.05, "portão com %.2f m" % gate)
		check(absf(-view._bowl.ground / M - 1.2) < 0.06, "plataforma com %.2f m" % (-view._bowl.ground / M))
		# A escada inteira cabe entre o piso e a plataforma, com degrau de escada.
		var site := RingEntry.site(view._bowl.apothem, view._bowl.walkway, view._bowl.ground)
		var last := 0.0
		for k in range(1, RingEntry.TREADS + 2):
			var rise := (RingEntry.tread(site, k).y - RingEntry.tread(site, k - 1).y) / M
			check(rise > 0.15 and rise < 0.24, "degrau %d com %.0f cm" % [k, rise * 100.0])
			last += rise
		check(absf(last * M + view._bowl.ground) < 0.08, "a escada termina na plataforma")
		# O palco é filho da vista e sai junto com ela.
		view.queue_free()
		await process_frame


func athletes() -> void:
	var w := GameWorld.new()
	w.rng.seed = 7
	for div: String in ["M57", "M66", "M77", "M93", "M120", "F52", "F61"]:
		for n in 2:
			var f := FighterGenerator.make(w, div, 74.0, 0, false, ["BRA", "USA"][n])
			var got := measure(Rig2D.from_fighter(w, f, 1.0))
			check(absf(got.x / f.height_cm - 1.0) < 0.025, "%s de %d cm saiu com %.1f" % [div, f.height_cm, got.x])
			check(got.y > 19.5 and got.y < 25.0, "%s de %d cm com cabeça de %.1f cm" % [div, f.height_cm, got.y])


func staff() -> void:
	var seen := {"arbitro": [], "seguranca": []}
	for job: String in ["arbitro", "medico", "seguranca", "locutor", "tecnico", "promotor"]:
		for s in 5:
			var rng := RandomNumberGenerator.new()
			rng.seed = 500 + s * 7
			var r := Rig2D.referee(rng, true)
			if job != "arbitro":
				r.dress_staff(job)
			var tall := float(r.face.stature_cm)
			var kilos := float(r.face.weight_kg)
			var got := measure(r)
			var who := "%s %s" % [job, "mulher" if r.fem else "homem"]
			check(absf(got.x / tall - 1.0) < 0.025, "%s de %.0f cm saiu com %.1f" % [who, tall, got.x])
			check(got.y > 19.5 and got.y < 25.0, "%s com cabeça de %.1f cm" % [who, got.y])
			check(absf(got.z / kilos - 1.0) < 0.08, "%s de %.0f kg com corpo de %.0f" % [who, kilos, got.z])
			check(tall > (152.0 if r.fem else 163.0) and tall < (186.0 if r.fem else 204.0), "%s com %.0f cm" % [who, tall])
			if seen.has(job) and not r.fem:
				(seen[job] as Array).append(Vector2(tall, kilos))
	# O árbitro é um homem grande, mas não maior que os pesos-pesados que ele separa.
	for v: Vector2 in seen.arbitro:
		check(v.x > 172.0 and v.x < 196.0 and v.y > 76.0 and v.y < 116.0, "árbitro de %.0f cm e %.0f kg" % [v.x, v.y])
