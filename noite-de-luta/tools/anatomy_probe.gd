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
		check(absf(m.crotch/m.heads-0.5)<0.001,"virilha fora da metade")
		check(m.neck>=0.12 and m.neck<=0.23,"pescoço fora de proporção")
		check(m.foot==1.0,"comprimento do pé")
		var span: float = m.socket_span+2*(m.upper_arm+m.forearm+m.hand)
		check(absf(span*m.unit_cm-f.reach_cm)<0.1,"envergadura não corresponde aos dados: "+f.last)
		var r := Rig2D.from_fighter(w,f,1)
		var stature := (r.torso_length+r.neck_length+1.0+r.thigh_length+r.shin_length+0.2)*r.height_k
		check(absf(stature/AthleteAnatomy.REFERENCE_HEADS*178-f.height_cm)<0.01,"altura do rig")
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
	print("ANATOMIA: 20 identidades, medidas físicas, equipamento, persistência e idade; falhas=",failures)
	quit(1 if failures else 0)
