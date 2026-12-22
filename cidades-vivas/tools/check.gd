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
	_check_action_gate()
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
			await _check_collision(cid, res)
			_check_traffic(cid, res, holder)
			_check_people(cid, res)
			holder.queue_free()
	if _fails > 0:
		printerr("%d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("tudo certo")
		get_tree().quit(0)


## Colisão em tudo (GDD cap. 1.6): percorre cada andar de cada prédio. Todo chão de cômodo
## tem piso sólido embaixo; toda parede, janela, vitrine, muro e grade barra quem tenta
## atravessar; toda coisa quebrável e todo objeto solto tem corpo.
func _check_collision(cid: String, res: CityBuilder.Result) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	var floors_ok := 0
	var walls_ok := 0
	var holes: Array = []
	for b: Building in res.buildings:
		var pl: Plan = b.plan
		for fi in pl.floors.size():
			var y := pl.floor_y(fi)
			for z in pl.d:
				for x in pl.w:
					var k := pl.kind(fi, x, z)
					var c := pl.cell_center(x, z)
					if k == Plan.ROOM:
						var from := b.to_global(c + Vector3(0, y + 1.2, 0))
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.7, 0), 1))
						if hit:
							floors_ok += 1
						else:
							holes.append("%s andar %d (%d,%d): sem piso" % [b.display_name, fi, x, z])
					elif k in [Plan.WALL, Plan.WINDOW, Plan.VITRINE, Plan.MURO, Plan.GRADE, Plan.BASC]:
						# atravessa a parede na perpendicular, na altura do peito (muro: da cintura)
						var along_x := pl.is_wallish(fi, x - 1, z) or pl.is_wallish(fi, x + 1, z)
						var along_z := pl.is_wallish(fi, x, z - 1) or pl.is_wallish(fi, x, z + 1)
						var dirs: Array = []
						if along_x or not along_z:
							dirs.append(Vector3.BACK)
						if along_z or not along_x:
							dirs.append(Vector3.RIGHT)
						var hh := 0.45 if k == Plan.MURO else 1.0
						var blocked := false
						for dv: Vector3 in dirs:
							var a := b.to_global(c - dv * 0.6 + Vector3(0, y + hh, 0))
							var e := b.to_global(c + dv * 0.6 + Vector3(0, y + hh, 0))
							if space.intersect_ray(PhysicsRayQueryParameters3D.create(a, e, 1)) or space.intersect_ray(PhysicsRayQueryParameters3D.create(e, a, 1)):
								blocked = true
								break
						if blocked:
							walls_ok += 1
						else:
							holes.append("%s andar %d (%d,%d): %s sem colisão" % [b.display_name, fi, x, z, ["", "", "parede", "", "janela", "vitrine", "muro", "", "", "grade"][k]])
	var bk_ok := 0
	for bk: Breakable in res.breakables:
		if bk.get_child_count() > 0 and bk.collision_layer & 1:
			bk_ok += 1
		else:
			holes.append("quebrável %s sem colisão" % bk.obj_id)
	for b: Building in res.buildings:
		bk_ok += b.breakables.size()
	print("colisão %s: %d pisos, %d paredes/janelas/vitrines/muros, %d quebráveis, %d buracos" % [cid, floors_ok, walls_ok, bk_ok, holes.size()])
	var kinds_n := {}
	for h: String in holes:
		var kk := h.get_slice(": ", h.get_slice_count(": ") - 1)
		kinds_n[kk] = int(kinds_n.get(kk, 0)) + 1
	if not holes.is_empty():
		print("  buracos por tipo: ", kinds_n)
	for i in mini(holes.size(), 15):
		_fail("%s: %s" % [cid, holes[i]])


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
	_check_harm_in_sim(cid, sim)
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


# ------------------------------------------------------------------ ActionGate (GDD cap. 7.5)

func _person(age: int) -> Person:
	var p := Person.new()
	p.age = age
	return p


func _check_action_gate() -> void:
	## Tenta toda ação do catálogo com toda idade de 0 a 17, como alvo e como ator, contra
	## adulto, jogador e adolescente. Qualquer ação proibida que passar falha o CI.
	var n_tests := 0
	var bad := 0
	for aid in DB.actions:
		for c in ActionGate.categories(aid):
			if c in ActionGate.BANNED:
				_fail("ActionGate: ação %s tem categoria proibida %s" % [aid, c])
			elif not c in ActionGate.KNOWN:
				_fail("ActionGate: ação %s tem categoria desconhecida %s" % [aid, c])
	for iid in DB.items:
		var a: String = DB.items[iid].get("acao", "")
		if a != "" and not DB.actions.has(a):
			_fail("item %s: ação desconhecida %s" % [iid, a])
		if DB.items[iid].get("tipo", "") == "arma" and a == "":
			_fail("item %s: arma sem ação para o ActionGate" % iid)
	var adult := _person(30)
	var player := {"age": 31, "player": true}
	var actors: Array = [adult, player, null]
	for minor_age in range(0, 18):
		var m := _person(minor_age)
		var is_child := minor_age <= ActionGate.CHILD_MAX
		for aid in DB.actions:
			var cats := ActionGate.categories(aid)
			var allowed_for_child := cats.all(func(c: String) -> bool: return c in ActionGate.CHILD_OK)
			var teen_never := cats.any(func(c: String) -> bool: return c in ActionGate.TEEN_NEVER)
			for ctx: Dictionary in [{}, {"consentimento": true}]:
				for actor: Variant in actors + [_person(15), _person(minor_age)]:
					for pair: Array in [[actor, m], [m, actor]]:
						n_tests += 1
						var ok := ActionGate.allows(aid, pair[0], pair[1], ctx)
						if not ok:
							continue
						var why := ""
						if is_child and not allowed_for_child:
							why = "criança"
						elif not is_child and teen_never:
							why = "adolescente"
						elif "romance_jovem" in cats:
							var ia := ActionGate.who(pair[0])
							var it := ActionGate.who(pair[1])
							if ia["player"] or it["player"] or ActionGate.band(int(ia["age"])) != "adolescente" or ActionGate.band(int(it["age"])) != "adolescente":
								why = "namoro jovem fora de adolescentes"
						if why != "":
							bad += 1
							if bad <= 10:
								_fail("ActionGate deixou passar %s (%s) com idade %d" % [aid, why, minor_age])
	# o que tem de continuar funcionando
	var teen_a := _person(15)
	var teen_b := _person(16)
	var expect := [
		["soco", adult, _person(30), {}, true],
		["tiro", player, _person(40), {}, true],
		["soco", player, teen_a, {}, true],
		["assalto", player, teen_a, {}, true],
		["assalto", player, _person(9), {}, false],
		["tiro", player, teen_a, {}, false],
		["namoro_jovem", teen_a, teen_b, {}, true],
		["namoro_jovem", teen_b, _person(13), {}, false],
		["namoro_jovem", player, teen_a, {}, false],
		["intimidade", adult, _person(28), {"consentimento": true}, true],
		["intimidade", adult, _person(28), {}, false],
		["acao_que_nao_existe", adult, _person(28), {}, false],
	]
	for e: Array in expect:
		n_tests += 1
		if ActionGate.allows(e[0], e[1], e[2], e[3]) != bool(e[4]):
			_fail("ActionGate: %s deveria %s" % [e[0], "passar" if e[4] else "ser barrado"])
	print("ActionGate: %d tentativas, %d ações no catálogo" % [n_tests, DB.actions.size()])


func _check_harm_in_sim(cid: String, sim: SimWorld) -> void:
	## Bate, atira, atropela e tenta matar crianças e adolescentes de verdade na simulação.
	var child: Person = null
	var teen: Person = null
	var grown: Person = null
	for p: Person in sim.people:
		if child == null and p.age <= ActionGate.CHILD_MAX:
			child = p
		elif teen == null and p.age > ActionGate.CHILD_MAX and p.age < ActionGate.ADULT_MIN:
			teen = p
		elif grown == null and p.is_adult():
			grown = p
	if child == null or teen == null:
		# cidade sem adolescente gerado: testa com um morador emprestado
		var donor: Person = sim.people[0]
		if teen == null:
			teen = donor
			teen.age = 15
		if child == null:
			child = sim.people[1]
			child.age = 8
	for action in ["soco", "golpe_arma", "tiro", "atropelamento", "explosao", "fogo", "matar"]:
		for i in 20:
			sim.hurt(child, 500.0, child.pos + Vector3.ONE, true, action)
			sim.hurt(teen, 500.0, teen.pos + Vector3.ONE, i % 2 == 0, action)
		sim.kill(child)
		sim.kill(teen, false)
	if not child.alive() or child.health < 100.0:
		_fail("%s: criança ferida ou morta (vida %.0f)" % [cid, child.health])
	if not teen.alive() or teen.health < 1.0:
		_fail("%s: adolescente morreu" % cid)
	if teen.goal.get("act", "") != "nocaute":
		_fail("%s: adolescente não caiu nocauteado depois da briga" % cid)
	if grown:
		sim.hurt(grown, 500.0, grown.pos + Vector3.ONE, true, "tiro")
		if grown.alive():
			_fail("%s: dano em adulto não funciona" % cid)
	print("proteção por idade %s: criança %.0f de vida, adolescente %s" % [cid, child.health, teen.label])
