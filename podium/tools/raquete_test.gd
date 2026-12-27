extends Node
## Mede a batida do tênis, da mesa, do badminton e do squash no corpo de verdade: distância do centro das cordas até a bola, direção da face, velocidade da cabeça da
## raquete e quanto os pés escorregam. bash tools/run.sh raquete_test [--ev=tenis_m] [--sd=1,2] [--max=120]
const Bn := preload("res://scripts/athlete/bones.gd")
var _antes := [Vector3.ZERO, Vector3.ZERO]
var _bacia := [Vector3.ZERO, Vector3.ZERO]
var _saltos := 0                   # quadros em que a bacia anda mais de 25 cm durante o ponto
var _por := {}                   # escorregão do pé de apoio por situação
var _pior := 0.0


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Sport.draw_anim = true
	Cast.stub = true
	Athlete.lod = false
	var tudo := {}
	var pe := PackedFloat32Array()
	for sd in str(a.get("sd", "1")).split(","):
		_joga(str(a.get("ev", "tenis_m")), int(sd), float(a.get("max", 120.0)), tudo, pe)
	var ruim := 0
	var tot := 0
	for n: String in tudo:
		var L: Array = tudo[n]
		var d := PackedFloat32Array()
		var f := PackedFloat32Array()
		var v := PackedFloat32Array()
		for m: Array in L:
			d.append(m[0])
			f.append(m[1])
			v.append(m[2])
			tot += 1
			if float(m[0]) > 0.17:
				ruim += 1
		d.sort()
		f.sort()
		v.sort()
		var q := d.size() / 2
		print("%-16s %3d batidas · bola a %.3f m (pior %.2f) · face %2.0f° (pior %2.0f°) · cabeça %.0f m/s" % [n, d.size(), d[q], d[-1], f[q], f[-1], v[q]])
	pe.sort()
	print("pé de apoio: %.2f m/s no meio, %.2f m/s no pior 5%%" % [pe[pe.size() / 2], pe[int(pe.size() * 0.95)]])
	for chave: String in _por:
		var l: PackedFloat32Array = _por[chave]
		l.sort()
		print("  %-22s %5d quadros · %.2f no meio · %.2f no pior 5%%" % [chave, l.size(), l[l.size() / 2], l[int(l.size() * 0.95)]])
	print("bacia: %d saltos no ponto, maior passo de um quadro %.2f m" % [_saltos, _pior])
	print("RAQUETE: %d batidas, %d longe da bola %s" % [tot, ruim, "OK" if tot > 10 and ruim <= tot * 0.10 and _saltos == 0 else "FALHOU"])
	get_tree().quit()


static func cordas(at: Athlete, L: float) -> Array:
	var n: Node3D = at.get_meta("raquete")
	var suporte := (n.get_parent() as BoneAttachment3D)
	var x := at.bone_xf(suporte.bone_idx) * n.transform
	return [x * Vector3(0, L, 0), x.basis.z.normalized()]


func _joga(id: String, sd: int, ate: float, tudo: Dictionary, pe: PackedFloat32Array) -> void:
	seed(sd)
	var ev := Roster.event(id)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var tt := 0.0
	var rali := 0
	var pes := [[Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]]
	while tt < ate and not fim[0]:
		Ctl.poll()
		var r0: int = s.get("rally")
		s.step(1.0 / 60.0)
		for at: Athlete in [s.get("F")[0]["a"], s.get("F")[1]["a"]]:
			at.advance(1.0 / 60.0 * s.slow)
		tt += 1.0 / 60.0
		var F: Array = s.get("F")
		for i in 2:
			var at: Athlete = F[i]["a"]
			var c := cordas(at, float({"tenis": 0.40, "mesa": 0.12, "badminton": 0.52, "squash": 0.50}[s.get("kind")]))
			var h: int = s.get("hitter")
			rali = s.get("rally")
			if rali != r0 and rali > 0 and h == i:
				var hp: Vector3 = s.get("tr")[0]
				var nome: String = (F[i]["corpo"] as Tenista).n
				if not tudo.has(nome):
					tudo[nome] = []
				var vai: Vector3 = (s.get("tr")[4] - hp).normalized()
				var ang := rad_to_deg(acos(clampf(absf((c[1] as Vector3).dot(vai)), 0.0, 1.0)))
				var dist := (c[0] as Vector3).distance_to(hp)
				tudo[nome].append([dist, ang, (c[0] as Vector3).distance_to(_antes[i]) * 60.0])
				if dist > 0.17 and OS.has_environment("DBG"):
					var b: Tenista = F[i].get("corpo")
					print("  longe %.2f: %s %d modo %s bola %s local %s vel %.1f t=%.2f" % [dist, nome, i, b.modo if b else "", hp, at.to_local(hp), (F[i]["v"] as Vector3).length(), tt])
			_antes[i] = c[0]
			var bq := at.bone_pos(0)
			var anda := Vector2(bq.x - _bacia[i].x, bq.z - _bacia[i].z).length()
			_bacia[i] = bq
			if str(s.get("st")) == "rali" and tt > 1.0:
				_pior = maxf(_pior, anda)
				if anda > 0.25:
					_saltos += 1
					if OS.has_environment("DBG"):
						var bb: Tenista = F[i].get("corpo")
						print("  salto %.2f de %d modo %s golpe %s t=%.2f tb=%.3f" % [anda, i, bb.modo if bb else "", bb.n if bb else "", tt, float(s.get("tb"))])
			if str(s.get("st")) == "rali":
				# O pé rola do calcanhar à ponta: o tornozelo anda e a planta não. Escorrega só quando os dois andam.
				var ps := [at.bone_pos(Bn.PE_E), at.bone_pos(Bn.PE_D), at.bone_pos(Bn.DEDOS_PE_E), at.bone_pos(Bn.DEDOS_PE_D)]
				var m := 9.0
				for k in 4:
					m = minf(m, Vector2(ps[k].x - pes[i][k].x, ps[k].z - pes[i][k].z).length() * 60.0)
				pes[i] = ps
				if m < 8.0:
					pe.append(m)
					var corpo: Tenista = F[i].get("corpo")
					var chave := "%s %s" % [corpo.modo if corpo else "?", "parado" if (F[i]["v"] as Vector3).length() < 0.4 else ("anda" if (F[i]["v"] as Vector3).length() < 2.2 else "corre")]
					if not _por.has(chave):
						_por[chave] = PackedFloat32Array()
					_por[chave].append(m)
	s.queue_free()
	hud.queue_free()
