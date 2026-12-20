extends SceneTree
## godot --headless --script res://tools/circuit_generation_probe.gd -- --mundos
## Sem a opção, só amostragem, repetição e isolamento dos perfis do circuito.
var failures := 0
var checks := 0
var signatures := 0
var builds := {}
var styles := {}
var weapons := {}
var pace := {}
var paths := {}
var nations := {}
var sums := {"new": 0, "teen": 0, "senior": 0, "losses": 0, "debut": 0, "ceiling": 0,
	"room": 0.0, "left": 0.0, "err": 0.0, "young_mass": 0.0, "adult_mass": 0.0}


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 9:
			printerr(label)


func _box(seed_v: int, mirror: bool) -> GameWorld:
	var w := GameWorld.new()
	w.seed = seed_v
	w.rng.seed = seed_v
	w.week = 52
	w.event_counters = {"_real": 1, "_ufc_full": 1}
	if mirror:
		w.event_counters["_mirror"] = 1
	return w


func _sample(d: Dictionary, i: int) -> void:
	var seed_v := 41209 + i * 35 + DataDB.divisions().find(d)
	var w := _box(seed_v, false)
	var replica := _box(seed_v, i % 2 == 1)
	var params := RandomNumberGenerator.new()
	params.seed = seed_v + 185
	var prospect := i % 3 != 0
	var age := clampi(roundi(params.randfn(21.8, 2.3)), 18, 29) if prospect else 28 + (i % 11)
	var grade := params.randf_range(37.0, 60.0) + clampf((age - 20) * 2.0, 0, 14)
	var f := FighterGenerator.make(w, d.id, grade, age, prospect)
	var twin := FighterGenerator.make(replica, d.id, grade, age, prospect)
	check(f.to_dict() == twin.to_dict() and w.rng.state == replica.rng.state, "Repetição em %d" % seed_v)
	var saved := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	check(f.attrs == saved.attrs and f.path == saved.path and saved.sig == f.sig, "Persistência")
	check(JSON.stringify(RealRep.of(f)) == JSON.stringify(RealRep.of(saved)), "Repertório no save")
	var rep := RealRep.of(f)
	check(f.look.treino.size() == 10 and PackedInt32Array(f.look.treino) == PackedInt32Array(saved.look.treino), "Estrutura conservada")
	var dims := VisualIdentity.resolve(f.face_seed,f.look)
	var reloaded := VisualIdentity.resolve(f.face_seed,saved.look)
	for key: String in ["shoulders", "wrists", "torso", "lats"]:
		check(is_equal_approx(dims[key],reloaded[key]), "Medidas depois do JSON")
	var adjusted := f.look.duplicate()
	adjusted.an_wrists = -0.65
	check(is_equal_approx(VisualIdentity.resolve(f.face_seed,adjusted).wrists,-0.65), "Edição manual de punho")
	builds[hash([dims.shoulders,dims.hips,dims.torso,dims.waist,dims.wrists])] = true
	var face := FaceGen.features(f.face_seed,f.eth,age,f.look)
	var bones := AthleteAnatomy.measure(face,f.height_cm,f.reach_cm)
	var span: float = (bones.socket_span + 2.0*(bones.upper_arm+bones.forearm+bones.hand))*bones.unit_cm
	check(absf(span-f.reach_cm)<0.01,"Envergadura em cm")
	check(f.look.get("body_h") == f.height_cm and is_equal_approx(float(f.look.get("body_kg")), f.natural_kg), "Medidas do rig")
	check(int(rep.get("treino", 0)) == 1 and RealRep.reading(f).is_empty(), "Origem dos números")
	var p := Archetype.profile(f)
	check(p.has("pace") and p.has("zone") and float(p.pace) >= 0.85 and float(p.pace) <= 1.15, "Ritmo do motor")
	check(RealRep.motion(f).size() == 4 and not RealWorld.is_real_fighter(f), "Identidade")
	check(f.reach_cm - f.height_cm >= -15 and f.reach_cm - f.height_cm <= 25, "Envergadura")
	check(f.natural_kg >= float(d.limit_kg) * 0.77 and f.natural_kg <= float(d.limit_kg) * 1.2, "Peso")
	check(f.level() <= f.potential + 0.001 and f.potential <= 97.001, "Teto")
	check(f.is_pro() != prospect and w.age_of(f) == age, "Idade e etapa")
	check(f.amateur.w + f.amateur.l <= 2 + (int(f.vida.get("estreia_mma", age)) - (17 if f.path.begins_with("prodigio:") else 18)) * 3, "Calendário amador")
	check(f.record.w == f.record.ko_w + f.record.sub_w + f.record.dec_w and f.record.l == f.record.ko_l + f.record.sub_l + f.record.dec_l, "Métodos")
	check(f.attrs.values().min() >= 18 and f.attrs.values().max() <= 99, "Faixa de atributos")
	if not prospect and i % 12 == 0:
		w.fighters[f.id] = f
		var archive := PastFights.of(w, f)
		check(archive.size() == f.fights(), "Número de combates anteriores")
		for j in archive.size():
			var match_row: Dictionary = archive[j]
			if match_row.res != "V" or match_row.method not in ["KO", "TKO", "FIN"]:
				continue
			var sample := {"method": match_row.method, "detail": ""}
			FighterGenerator.Circuit.finish_detail(saved, sample, j)
			if sample.detail != "":
				check(sample.detail == match_row.detail, "Memória da técnica após recarregar")
				signatures += 1
	sums.err += absf(float(f.level()) - grade)
	if prospect:
		sums.new += 1
		sums.ceiling += int(f.potential >= 85.0)
		sums.debut += int(f.amateur.w + f.amateur.l == 0)
		sums.losses += int(f.amateur.l > f.amateur.w)
		sums.room += f.potential - f.level()
	if age <= 20 and d.id != "M120":
		sums.teen += 1
		sums.young_mass += (f.natural_kg / float(d.limit_kg) - 1.0) * 100.0
	if age >= 30 and d.id != "M120":
		sums.senior += 1
		sums.adult_mass += (f.natural_kg / float(d.limit_kg) - 1.0) * 100.0
		sums.left += f.potential - f.level()
	styles[Archetype.of(f)] = true
	weapons[Signature.ensure(f)] = true
	pace[roundi(p.pace * 100.0)] = true
	paths[f.path.get_slice(":", 0)] = true
	nations[f.nation] = true


func _isolation() -> void:
	var w := _box(241, false)
	w.week = 0
	var source := []
	for mark: String in ["real", "espelho", "ed", "retired", "rep", "eligible"]:
		var f := FighterGenerator.make(w, "F61", 64.0, 29)
		check(not f.vida.has("rep"), "Vaga de importação")
		if mark == "ed":
			f.look.ed = 1
		elif mark == "retired":
			f.retired = true
		elif mark == "rep":
			f.vida.rep = {"sig": "jab"}
		elif mark != "eligible":
			f.vida[mark] = 1
		w.fighters[f.id] = f
		if mark != "eligible":
			source.append(JSON.stringify(f.to_dict()))
	var state := w.rng.state
	FighterGenerator.Circuit.opening(w)
	for i in source.size():
		check(JSON.stringify(w.fighters.values()[i].to_dict()) == source[i], "Perfil reservado %d" % i)
	var fresh: Fighter = w.fighters.values().back()
	var after := JSON.stringify(fresh.to_dict())
	FighterGenerator.Circuit.opening(w)
	check(w.rng.state == state and fresh.vida.has("rep") and JSON.stringify(fresh.to_dict()) == after, "Abertura isolada e idempotente")
	w.event_counters.clear()
	var old := FighterGenerator.make(w, "M70", 45.0, 19, true)
	check(RealRep.of(old).is_empty(), "Geração clássica")


func _worlds() -> void:
	var prior := {}
	var state := 0
	AppSettings.real_ufc = true
	for mirror in [false, true]:
		MirrorWorld.pending = mirror
		RealWorld.pending = true
		var w := WorldGenerator.generate(5731)
		var athletes := {}
		var real := 0
		var amateurs := 0
		for f: Fighter in w.fighters.values():
			var trained := int(RealRep.of(f).get("treino", 0)) == 1
			if RealWorld.is_real_fighter(f) or f.vida.has("espelho"):
				real += int(RealWorld.is_real_fighter(f))
				check(not trained, "Ficha publicada recebeu perfil gerado")
			elif not f.retired:
				check(trained, "Faltou perfil de circuito em %d" % f.id)
				check(f.look.get("body_h") == f.height_cm and is_equal_approx(float(f.look.get("body_kg")), f.natural_kg), "Medidas da abertura")
				amateurs += int(not f.is_pro())
				athletes[f.id] = [f.attrs, f.record, f.potential, f.reach_cm, f.height_cm, f.amateur, RealRep.of(f)]
		if mirror:
			check(athletes == prior and w.rng.state == state, "Paridade esportiva real/espelho")
		else:
			prior = athletes
			state = w.rng.state
		check(athletes.size() > 50 and amateurs >= 40 and real >= 1000, "Cobertura do mundo")
		print("Espelho=", mirror, " publicados=", real, " amadores=", amateurs, " profissionais fictícios=", athletes.size() - amateurs)


func _initialize() -> void:
	_isolation()
	var n := 0
	for d: Dictionary in DataDB.divisions():
		for i in 120:
			_sample(d, i)
			n += 1
	var young: float = sums.young_mass / sums.teen
	var older: float = sums.adult_mass / sums.senior
	var prospects: float = sums.room / sums.new
	var veterans: float = sums.left / sums.senior
	var talent: float = sums.ceiling * 100.0 / sums.new
	check(young < older and veterans < prospects, "Gradientes de idade")
	check(sums.debut > 10 and sums.losses > 30, "Diversidade amadora")
	check(talent > 3.0 and talent < 17.0 and sums.err / n < 0.65, "Distribuição do nível e teto")
	check(styles.size() >= 10 and weapons.size() >= 20 and pace.size() > 18 and paths.size() >= 7, "Variedade esportiva")
	check(signatures > 20, "Técnica no histórico regional")
	print("Combinações corporais na amostra ",builds.size())
	check(builds.size()>1400,"Repetição de medidas")
	print("Desfechos regionais com a técnica de formação ", signatures)
	print("N=%d | países=%d | trajetórias=%d | estilos=%d | assinaturas=%d | ritmos=%d" % [n, nations.size(), paths.size(), styles.size(), weapons.size(), pace.size()])
	print("%d prospectos, %d estreantes, %d com saldo negativo. Potencial 85+ %.2f%%, erro médio %.3f" % [sums.new, sums.debut, sums.losses, talent, sums.err / n])
	print("Margem prospectos/veteranos %.2f / %.2f. Peso acima do limite até 20 / 30+ anos %.2f%% / %.2f%%" % [prospects, veterans, young, older])
	if "--mundos" in OS.get_cmdline_user_args():
		_worlds()
	print("Circuito · %d verificações, %d falhas" % [checks, failures])
	quit(int(failures > 0))
