extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var w := GameWorld.new()
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://imagens/1.15.0/atletas.json"))
	for entry: Dictionary in roster:
		var f := Fighter.from_dict(entry)
		var stored := JSON.stringify(f.look)
		var state := w.rng.state
		var face := FaceGen.features(f.face_seed,f.eth,w.age_of(f),f.look)
		var m := AthleteAnatomy.measure(face,f.height_cm,f.reach_cm)
		check(m.heads>=7.0 and m.heads<=7.5,"altura em cabeças")
		# Só o tronco neutro divide a estatura ao meio. Um tronco mais
		# longo desloca o quadril para baixo e encurta as pernas.
		var proportion: float = m.crotch / m.heads
		check(absf(proportion - 0.5) <= 0.03, "proporção do tronco fora da faixa")
		check(absf(m.crotch - m.heads * 0.5 - (face.anatomy.torso - 1.0) * 1.65) < 0.001, "quadril não acompanhou o tronco")
		check(m.neck>=0.12 and m.neck<=0.23,"pescoço fora de proporção")
		check(m.foot==1.0,"comprimento do pé")
		var span: float = m.socket_span+2*(m.upper_arm+m.forearm+m.hand)
		check(absf(span*m.unit_cm-f.reach_cm)<0.1,"envergadura não corresponde aos dados: "+f.last)
		var r := Rig2D.from_fighter(w,f,1)
		check_movement(r)
		var stature := (r.torso_length+r.thigh_length+r.shin_length+float(AthleteAnatomy.CROWN[1 if r.fem else 0]))*r.height_k
		check(absf(stature*AthleteAnatomy.CM-f.height_cm)<0.01,"altura do rig")
		var kit := Wardrobe.fight_kit(w,f)
		check(r.shorts==kit.color and r.trim==kit.trim,"equipamentos divergentes")
		check(JSON.stringify(f.look)==stored,"desenho alterou dados salvos")
		check(w.rng.state==state,"render gastou RNG da carreira")
	# A massa afeta todos os volumes; os dois sexos usam bases distintas.
	for fem: bool in [false,true]:
		var look := {"body_h":178,"body_kg":60,"ms":0.65,"bf":0.18,"fem":int(fem)}
		var lean := AthleteAnatomy.measure(FaceGen.features(712,1,28,look),178,180)
		look.body_kg=110
		var heavy := AthleteAnatomy.measure(FaceGen.features(712,1,28,look),178,180)
		for key: String in ["chest","waist","hips","arm","thigh","calf","neck"]:
			check(float(heavy.volumes[key])>float(lean.volumes[key]),"massa não chegou em "+key)
		check(is_equal_approx(lean.heads,heavy.heads),"peso alongou o esqueleto")
	# Composição não deve saltar de atlético para 60% de gordura só pela idade.
	var young := Fighter.from_dict(roster[0])
	var older := Fighter.from_dict(roster[0])
	young.birth_year = 2027-32
	older.birth_year = 2027-60
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 761
	b.seed = 761
	FighterGenerator.physique(young,a)
	FighterGenerator.physique(older,b)
	check(absf(float(older.look.bf)-float(young.look.bf))<=0.11,"gordura desproporcional ao envelhecimento")
	check(a.state==b.state,"correção de idade mudou sequência de sorteio")
	print("ANATOMIA: %d identidades, articulações espelhadas, medidas físicas, equipamento, persistência e idade; falhas=" % roster.size(),failures)
	quit(1 if failures else 0)


## Cotovelo e joelho fecham em lados opostos. Girar a guarda ou trocar
## de córner deve espelhar as duas bordas sem mudar o comprimento do osso.
func check_movement(r: Rig2D) -> void:
	r._prep()
	for arm: bool in [true, false]:
		var profile := r._arm_p if arm else r._leg_p
		var first := Rig2D.L_UARM if arm else Rig2D.L_THIGH
		var second := Rig2D.L_FARM if arm else Rig2D.L_SHIN
		var joint := Vector2.DOWN * (r.upper_arm if arm else r.thigh_length)
		var radius := r.forearm if arm else r.shin_length
		for degrees in [0, 24, 60, 90, 116, 138]:
			for near: bool in [true, false]:
				var forward := PackedVector2Array()
				for facing: float in [1.0, -1.0]:
					r.dir = facing
					var angle := deg_to_rad(degrees) * facing * (-1.0 if arm else 1.0)
					var tip := joint + Vector2.DOWN.rotated(angle) * radius
					r._limb_rows(Vector2.ZERO, joint, tip, profile, first, second, 1.0, r.skin, near)
					check(r._at(0.0, 0.0).length() < 0.002, "raiz do membro deslocada")
					check(r._at(first + second, 0.0).distance_to(tip) < 0.002, "extremidade deslocada")
					var valid := true
					for i in r._tt.size():
						var span := r._fr[i] + r._bk[i]
						var point := r._cs[i] + r._ns[i] * r._fr[i]
						var back := r._cs[i] - r._ns[i] * r._bk[i]
						valid = valid and point.is_finite() and back.is_finite() and span > 0.0
						if facing > 0.0:
							forward.append(point)
							forward.append(back)
						else:
							valid = valid and forward[2*i].distance_to(Vector2(-point.x,point.y)) < 0.001
							valid = valid and forward[2*i+1].distance_to(Vector2(-back.x,back.y)) < 0.001
					check(valid, "contorno inválido ou assimétrico em %d graus" % degrees)
	r.dir = 1.0
