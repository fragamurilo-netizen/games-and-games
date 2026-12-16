extends Node
## Verificação rápida (roda no CI): carrega todos os scripts, confere os dados (plantas, móveis,
## superfícies, empregos, cidades) e monta a cidade inteira sem tela.
## godot --headless --path . -- --tool=check

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	printerr("FALHA: " + msg)


func _run() -> void:
	for e in DB.errors:
		_fail("dados: " + e)
	_check_scripts("res://scripts")
	_check_scripts("res://tools")
	_check_data()
	var only_data := "--so-dados" in OS.get_cmdline_user_args()
	if not only_data:
		for cid in DB.cities:
			var holder := Node3D.new()
			add_child(holder)
			var t0 := Time.get_ticks_msec()
			var res := CityBuilder.build(DB.cities[cid], holder)
			print("cidade %s montada em %d ms" % [cid, Time.get_ticks_msec() - t0])
			if res.net.entries.is_empty() or res.net.exits.is_empty():
				_fail("%s: rede viária sem entradas/saídas" % cid)
			for ln in res.bus_lines:
				if (ln["path"] as Array).is_empty():
					_fail("%s: linha de ônibus %s sem caminho" % [cid, ln["id"]])
				for st in ln["stops"]:
					if int(st["edge"]) < 0:
						_fail("%s: ponto %s fora da rota" % [cid, st["name"]])
			for b: Building in res.buildings:
				if b.entrance_world == Vector3.ZERO:
					_fail("%s: prédio %s sem entrada" % [cid, b.name])
			_check_traffic(cid, res, holder)
			_check_people(cid, res)
			holder.queue_free()
	if _fails > 0:
		printerr("%d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("tudo certo")
		get_tree().quit(0)


func _check_traffic(cid: String, res: CityBuilder.Result, holder: Node3D) -> void:
	## Simula 3 minutos de trânsito: ônibus têm de parar nos pontos e o trânsito não pode travar.
	var tr := Traffic.new()
	holder.add_child(tr)
	tr.setup(res)
	tr.focus = Vector3(0, 0, 1e6)
	var stops := [0]
	tr.bus_at_stop.connect(func(_b: Vehicle, _s: Dictionary) -> void: stops[0] += 1)
	for i in 180 * 20:
		tr._physics_process(0.05)
	var stuck := 0
	for c: Traffic.Car in tr.cars:
		if c.stopped_t > 30.0:
			stuck += 1
	print("trânsito %s: %d veículos, %d presos, %d paradas de ônibus" % [cid, tr.cars.size(), stuck, stops[0]])
	if stops[0] == 0 and not res.bus_lines.is_empty():
		_fail("%s: nenhum ônibus parou no ponto em 3 min" % cid)
	if stuck > tr.cars.size() / 4:
		_fail("%s: trânsito travado (%d presos)" % [cid, stuck])


func _check_people(cid: String, res: CityBuilder.Result) -> void:
	## Gera os moradores e vive 3 horas: precisa haver famílias, gente trabalhando e caminhos.
	var nav := Nav.new()
	nav.build(res)
	var sim := SimWorld.new()
	add_child(sim)
	Clock.paused = true
	sim.setup(res, nav)
	if sim.people.size() < 20 or sim.households.is_empty():
		_fail("%s: população pequena demais (%d)" % [cid, sim.people.size()])
	var hours := 3.0
	for i in int(hours * 60.0 / 0.5):
		Clock.advance(0.5)
		sim._process(0.5)
	var acting := 0
	for p: Person in sim.people:
		if p.state == Person.ACT or p.state == Person.AWAY or p.state == Person.WAIT:
			acting += 1
	print("moradores %s: %d pessoas, %d casas, %d ocupadas depois de %d h" % [cid, sim.people.size(), sim.households.size(), acting, int(hours)])
	if acting < sim.people.size() / 3:
		_fail("%s: moradores parados demais (%d de %d fazendo algo)" % [cid, acting, sim.people.size()])
	sim.queue_free()
	Clock.paused = false


func _check_scripts(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			var s: Script = load(dir + "/" + f)
			if s == null or not s.can_instantiate() and not (s as GDScript).is_tool() and s.get_instance_base_type() == "":
				_fail("script não carrega: %s/%s" % [dir, f])
	for sub in d.get_directories():
		_check_scripts(dir + "/" + sub)


func _check_data() -> void:
	for oid in DB.objects:
		var o: Dictionary = DB.objects[oid]
		for a in o.get("atividades", []):
			if not DB.activities.has(a):
				_fail("objeto %s: atividade desconhecida %s" % [oid, a])
	for bid in DB.buildings:
		var def: Dictionary = DB.buildings[bid]
		var p := Plan.from_def(def)
		for e in p.errors:
			_fail("prédio %s: %s" % [bid, e])
		for ch in def.get("mobilia", {}):
			var m: Dictionary = def["mobilia"][ch]
			if not DB.objects.has(m.get("obj", "")):
				_fail("prédio %s: móvel desconhecido %s" % [bid, m.get("obj", "")])
		for e in def.get("mobilia_extra", []):
			if not DB.objects.has(e.get("obj", "")):
				_fail("prédio %s: móvel desconhecido %s" % [bid, e.get("obj", "")])
		for j in def.get("empregos", []):
			if not DB.jobs.has(j.get("job", "")):
				_fail("prédio %s: emprego desconhecido %s" % [bid, j.get("job", "")])
		for k in ["parede", "base", "telhado", "caixilho", "porta"]:
			var v: Variant = def.get("fachada", {}).get(k, null)
			if v is String and not (v as String).begins_with("#") and not DB.surfaces.has(v):
				_fail("prédio %s: superfície desconhecida %s" % [bid, v])
		for ch in def.get("comodos", {}):
			var rd: Dictionary = def["comodos"][ch]
			for k in ["piso", "parede"]:
				var v: Variant = rd.get(k, null)
				if v is String and not (v as String).begins_with("#") and not DB.surfaces.has(v):
					_fail("prédio %s cômodo %s: superfície desconhecida %s" % [bid, ch, v])
	for cid in DB.cities:
		var c: Dictionary = DB.cities[cid]
		for lot in c.get("lotes", []):
			if not DB.buildings.has(lot.get("predio", "")):
				_fail("cidade %s: prédio desconhecido %s" % [cid, lot.get("predio", "")])
			var par: Variant = lot.get("fachada", {}).get("parede", null)
			if par is String and not DB.surfaces.has(par):
				_fail("cidade %s: superfície desconhecida %s" % [cid, par])
		for o in c.get("objetos", []):
			if not DB.objects.has(o.get("obj", "")):
				_fail("cidade %s: objeto desconhecido %s" % [cid, o.get("obj", "")])
		for q in c.get("quadras", []):
			for k in ["miolo", "piso_calcada", "piso_caminho"]:
				var v: String = q.get(k, "")
				if v != "" and not DB.surfaces.has(v):
					_fail("cidade %s quadra %s: superfície desconhecida %s" % [cid, q["id"], v])
	for jid in DB.jobs:
		var j: Dictionary = DB.jobs[jid]
		for a in j.get("atividades", []):
			if not DB.activities.has(a):
				_fail("emprego %s: atividade desconhecida %s" % [jid, a])
