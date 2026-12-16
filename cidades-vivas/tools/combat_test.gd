extends Node
## Armas, tiros, ferimentos e desmembramento (GDD cap. 4.2, 4.3, 4.5 e 16). Roda no CI, sem tela:
##   1. o catálogo tem 120 armas inventadas, cada uma com ação no ActionGate, calibre válido e
##      sem nome de fabricante ou modelo real; nenhuma arma pode atingir criança ou adolescente;
##   2. gatilho: semi solta um tiro por aperto, automático segura, rajada solta três; recarga
##      tira da reserva; arma travada não atira;
##   3. tiro num adulto acerta o osso certo, tira vida e espirra sangue; no adolescente e na
##      criança a bala passa reto (sem dano, sem sangue, sem ferimento);
##   4. desmembramento: espingarda de balote no antebraço separa o membro, o corpo ganha a tampa
##      e perde os triângulos, a parte vira objeto físico; facão no adolescente não faz nada;
##   5. penetração: 9 mm atravessa drywall e acerta quem está atrás; não atravessa concreto;
##   6. explosão fere o adulto perto e não toca a criança ao lado;
##   7. ferido grave cai e sangra em vez de morrer na hora; cada modelo de arma monta malha.
##   godot --headless --path . -- --tool=combat_test

const Bn = preload("res://scripts/actors/body/bones.gd")

var _fails := 0
var _yard: Node3D
var _sim: SimWorld


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	printerr("FALHA: " + msg)


func _run() -> void:
	_catalog_test()
	_trigger_test()
	_mesh_test()
	for cid in DB.cities:
		var holder := Node3D.new()
		add_child(holder)
		var res := CityBuilder.build(DB.cities[cid], holder)
		var nav := Nav.new()
		nav.build(res)
		_sim = SimWorld.new()
		add_child(_sim)
		Clock.paused = true
		_sim.setup(res, nav)
		holder.visible = false
		holder.position = Vector3(0, -500, 0)
		break
	var armed := 0
	for p: Person in _sim.people:
		if p.weapon != "":
			armed += 1
			if not p.is_adult():
				_fail("menor armado: %s, %d anos" % [p.first, p.age])
			if not DB.weapons.has(p.weapon):
				_fail("arma de morador desconhecida: %s" % p.weapon)
	print("moradores armados: %d de %d" % [armed, _sim.people.size()])
	var gore := GoreFx.new()
	add_child(gore)
	_yard = Node3D.new()
	_yard.position = Vector3(3000, 0, 3000)
	add_child(_yard)
	var floor_b := StaticBody3D.new()
	floor_b.collision_layer = 1
	var fs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(80, 1, 80)
	fs.shape = bx
	fs.position = Vector3(0, -0.5, 0)
	floor_b.add_child(fs)
	_yard.add_child(floor_b)
	await get_tree().physics_frame
	_swap_test()
	await _shot_test()
	await _dismember_test()
	await _penetration_test()
	await _explosion_test()
	if _fails > 0:
		printerr("%d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("armas ok")
		get_tree().quit(0)


# ------------------------------------------------------------------ catálogo

func _catalog_test() -> void:
	var n := DB.weapons.size()
	print("catálogo: %d armas, %d calibres" % [n, DB.calibres.size()])
	if n < 120:
		_fail("o catálogo tem %d armas (meta: 120)" % n)
	var real := RegEx.create_from_string("(?i)\\b(taurus|glock|beretta|imbel|cbc|rossi|colt|remington|kalashnikov|ak-?47|ar-?15|m16|m4|uzi|fal|parafal|smith|wesson|ruger|winchester|mossberg|benelli|heckler|sig|walther|barrett|dragunov|mauser|browning|steyr|famas|galil|tavor)\\b")
	var names := {}
	var teen := {"age": 15}
	var child := {"age": 8}
	var adult := {"age": 30}
	for wid: String in DB.weapons:
		var w: Dictionary = DB.weapons[wid]
		var nome := String(w.get("nome", ""))
		if nome == "" or names.has(nome):
			_fail("arma %s sem nome ou com nome repetido" % wid)
		names[nome] = true
		if real.search(nome + " " + String(w.get("fabricante", ""))):
			_fail("arma %s usa nome de arma ou fabricante real: %s" % [wid, nome])
		var act := String(w.get("acao", ""))
		if not DB.actions.has(act):
			_fail("arma %s com ação desconhecida (%s)" % [wid, act])
			continue
		if w.get("classe", "") == "fogo" and not DB.calibres.has(String(w.get("calibre", ""))):
			_fail("arma %s com calibre desconhecido" % wid)
		# algema é contenção (o policial algema quem prende), não ferimento
		if w.get("classe", "") != "contencao" and (ActionGate.allows(act, adult, teen) or ActionGate.allows(act, adult, child)):
			_fail("arma %s pode atingir menor (ação %s)" % [wid, act])
	for a in ["desmembrar", "sangue_persistente"]:
		if ActionGate.allows(a, adult, teen) or ActionGate.allows(a, adult, child) or ActionGate.allows(a, {"player": true, "age": 31}, teen):
			_fail("%s liberado para menor" % a)
		if not ActionGate.allows(a, adult, {"age": 25}):
			_fail("%s bloqueado para adulto" % a)


func _trigger_test() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var p := Weapon.make("pst_tapajos_t9", rng)
	p.def = p.def.duplicate()
	p.def["chance_trava"] = 0.0
	var shots := 0
	for i in 30:
		var r := p.pull(true, rng)       # segurando o gatilho
		p.tick(0.02)
		if r == 1:
			shots += 1
	if shots != 1:
		_fail("pistola semi soltou %d tiros segurando o gatilho" % shots)
	var f := Weapon.make("fz_guapore_a556", rng)
	f.def = f.def.duplicate()
	f.def["chance_trava"] = 0.0
	while f.mode() != "auto":
		f.next_mode()
	shots = 0
	for i in 60:
		if f.pull(true, rng) == 1:
			shots += 1
		f.tick(1.0 / 60.0)
	if shots < 8:
		_fail("fuzil no automático soltou só %d tiros em 1 s" % shots)
	while f.mode() != "rajada3":
		f.next_mode()
	f.mag = 30
	f.pull(false, rng)
	shots = 0
	for i in 60:
		if f.pull(i < 3, rng) == 1:
			shots += 1
		f.tick(1.0 / 60.0)
	if shots != 3:
		_fail("rajada soltou %d tiros (esperado 3)" % shots)
	f.mag = 2
	var t := f.start_reload(100)
	if t <= 0.0:
		_fail("recarga não começou")
	f.tick(t + 0.1)
	var used := f.finish_reload(100)
	if used != 28 or f.mag != 30:
		_fail("recarga usou %d e deixou %d no carregador" % [used, f.mag])
	f.jammed = true
	f.cool = 0.0
	f.pull(false, rng)
	if f.pull(true, rng) != -1:
		_fail("arma travada atirou")
	print("gatilho: semi, automático, rajada, recarga e trava ok")


func _mesh_test() -> void:
	var empty := 0
	for wid: String in DB.weapons:
		var m := WeaponMesh.build(DB.weapons[wid])
		if m == null or m.get_surface_count() == 0:
			empty += 1
			_fail("arma %s sem modelo" % wid)
	print("modelos: %d armas montadas" % (DB.weapons.size() - empty))


# ------------------------------------------------------------------ corpo

func _pick(adult_ok: bool, teen_ok: bool, child_ok: bool, skip: Array) -> Person:
	for p: Person in _sim.people:
		if p in skip or not p.alive():
			continue
		var b := ActionGate.band(p.age)
		if b == "adulto" and adult_ok or b == "adolescente" and teen_ok or b == "crianca" and child_ok:
			return p
	return null


func _npc(who: Person, local: Vector3) -> NpcBody:
	who.pos = _yard.position + local
	who.state = Person.IDLE
	who.goal = {}
	who.yaw = PI      # de frente para -Z (para quem atira de lá)
	who.health = 100.0
	var nb := NpcBody.new()
	_yard.add_child(nb)
	nb.setup(who, _sim)
	nb.global_position = who.pos
	nb.rotation.y = PI
	nb.anim.set_pose("em_pe", 0.01)
	nb.anim.update(0.016)
	nb.set_process(false)
	return nb


## Troca de arma em sequência não pode deixar a anterior presa na mão.
func _swap_test() -> void:
	var nb := _npc(_pick(true, false, false, []), Vector3(0, 0, -30))
	var sk: Skeleton3D = nb.body.get_node("esqueleto")
	for wid in ["pst_tapajos_t9", "fz_guapore_a556", "facao", "machado"]:
		HeldWeapon.equip(nb.body, DB.weapons[wid])
	var n := 0
	for c in sk.get_children():
		if c is HeldWeapon:
			n += 1
	if n != 1:
		_fail("troca de arma deixou %d armas na mão" % n)
	nb.queue_free()


func _shot_test() -> void:
	var adult := _pick(true, false, false, [])
	var teen := _pick(false, true, false, [])
	var child := _pick(false, false, true, [])
	if adult == null or teen == null or child == null:
		_fail("faltou adulto, adolescente ou criança na cidade")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var shooter := Node3D.new()
	_yard.add_child(shooter)
	var gun := Weapon.make("pst_tapajos_t9", rng)
	var drops0 := GoreFx.current._drops.size()
	for who: Person in [adult, teen, child]:
		var x := {adult: 0.0, teen: 4.0, child: 8.0}[who] as float
		var nb := _npc(who, Vector3(x, 0, 0))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var from := _yard.position + Vector3(x, nb.head_h * 0.72, -6)
		var to := nb.global_position + Vector3(0, nb.head_h * 0.72, 0)
		var h0 := who.health
		var r := Ballistics.fire(gun, shooter, {"age": 30}, from, (to - from).normalized(), 0.0, rng)
		var hit_person := false
		for h: Dictionary in r["acertos"]:
			if h.get("tipo", "") == "pessoa" and h.get("alvo") == nb:
				hit_person = true
				print("%s (%d anos): acertou %s (osso %s), perdeu %.0f" % [who.first, who.age, h.get("regiao", "?"), Bn.NAMES[int(h.get("osso", 0))], h0 - who.health])
		if who == adult:
			if not hit_person:
				_fail("o tiro no peito do adulto não acertou")
			if who.health >= h0:
				_fail("o adulto baleado não perdeu vida")
			if GoreFx.current._drops.size() <= drops0:
				_fail("o tiro no adulto não espirrou sangue")
		else:
			if hit_person or who.health < h0:
				_fail("%d anos: a bala atingiu um menor" % who.age)
			if nb.has_meta("dano") and ((nb.get_meta("dano") as Wounds).wounds.size() > 0 or (nb.get_meta("dano") as Wounds).bleed > 0.0):
				_fail("%d anos: ficou ferimento num menor" % who.age)
		nb.queue_free()
	await get_tree().physics_frame


func _dismember_test() -> void:
	var adult := _pick(true, false, false, [])
	var teen := _pick(false, true, false, [])
	adult.health = 100.0
	var nb := _npc(adult, Vector3(0, 0, 12))
	await get_tree().physics_frame
	var mi: MeshInstance3D = nb.body.get_node("esqueleto/malha")
	var tris0 := _tris(mi.mesh)
	var sk: Skeleton3D = nb.body.get_node("esqueleto")
	var wd := Wounds.of(nb)
	var at := (sk.global_transform * sk.get_bone_global_pose(Bn.ANTEBRACO_D)).origin
	var hit := {"osso": Bn.ANTEBRACO_D, "regiao": "antebraco", "ponto": at}
	var cal: Dictionary = DB.calibres["12_balote"]
	var r := wd.apply(hit, float(cal["dano"]), float(cal["corte"]), "perfuracao", "tiro", {"age": 30}, at + Vector3(0, 0, -3), Vector3(0, 0, 1))
	await get_tree().physics_frame
	var tris1 := _tris(mi.mesh)
	var has_cap := false
	for s in mi.mesh.get_surface_count():
		if (mi.mesh as ArrayMesh).surface_get_name(s) == "tampa":
			has_cap = true
	var pieces := get_tree().get_nodes_in_group("partes_soltas")
	print("desmembramento: %s; triângulos %d -> %d; tampa=%s; partes soltas=%d" % [r.get("separou", "nada"), tris0, tris1, has_cap, pieces.size()])
	if not r.has("separou"):
		_fail("balote de perto no antebraço não separou o membro")
	if tris1 >= tris0:
		_fail("o corpo não perdeu os triângulos do membro")
	if not has_cap:
		_fail("o toco ficou sem tampa")
	if pieces.is_empty():
		_fail("a parte separada não virou objeto físico")
	else:
		var pm: MeshInstance3D = (pieces[0] as Node).get_node("malha")
		var bb := pm.get_aabb()
		print("parte solta: %.2f x %.2f x %.2f m, %.1f kg" % [bb.size.x, bb.size.y, bb.size.z, (pieces[0] as RigidBody3D).mass])
		if _tris(pm.mesh) < 50 or bb.size.length() < 0.1 or bb.size.length() > 1.2:
			_fail("a parte solta não tem o tamanho de um antebraço")
	if wd.bleed < 1.0:
		_fail("o toco não sangra")
	# o corpo refeito continua sem o membro
	nb._apply_body(HumanBuilder.build(adult.current_looks()))
	var mi2: MeshInstance3D = nb.body.get_node("esqueleto/malha")
	if _tris(mi2.mesh) >= tris0:
		_fail("o corpo refeito voltou com o membro")
	# adolescente: facão não faz nada
	teen.health = 100.0
	var nt := _npc(teen, Vector3(3, 0, 12))
	await get_tree().physics_frame
	var att := Node3D.new()
	_yard.add_child(att)
	att.global_position = nt.global_position + Vector3(0, 0, -0.9)
	att.look_at(nt.global_position + Vector3(0, 0, 0), Vector3.UP, true)
	var rng := RandomNumberGenerator.new()
	var fac := Weapon.make("facao", rng)
	var mr := Ballistics.melee(fac, att, {"age": 30}, rng, [nt])
	var tt := _tris((nt.body.get_node("esqueleto/malha") as MeshInstance3D).mesh)
	var sev := Wounds.of(nt).apply({"osso": Bn.BRACO_D, "regiao": "braco", "ponto": nt.global_position + Vector3(0, 1.3, 0)}, 500.0, 3.0, "corte", "golpe_arma", {"age": 30}, att.global_position, Vector3(0, 0, 1))
	if teen.health < 100.0 or not mr.is_empty() and not mr.get("bloqueado", false) or sev.has("separou"):
		_fail("o facão feriu o adolescente")
	if _tris((nt.body.get_node("esqueleto/malha") as MeshInstance3D).mesh) != tt:
		_fail("a malha do adolescente foi cortada")
	print("adolescente: facão bloqueado (vida %.0f)" % teen.health)
	nb.queue_free()
	nt.queue_free()
	await get_tree().physics_frame


func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		if (m as ArrayMesh).surface_get_name(s) == "tampa":
			continue
		var a := m.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _wall(local: Vector3, mat: String) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.collision_layer = 1
	w.set_meta("material", mat)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(3, 3, 0.12 if mat == "drywall" else 0.2)
	cs.shape = b
	w.add_child(cs)
	_yard.add_child(w)
	w.global_position = _yard.position + local
	return w


func _penetration_test() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shooter := Node3D.new()
	_yard.add_child(shooter)
	var gun := Weapon.make("pst_tapajos_t9", rng)
	var res := {}
	for mat in ["drywall", "concreto"]:
		var x := 20.0 if mat == "drywall" else 26.0
		var who := _pick(true, false, false, [])
		who.health = 100.0
		who.state = Person.IDLE
		var nb := _npc(who, Vector3(x, 0, 0))
		var wall := _wall(Vector3(x, 1.5, -1.5), mat)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var from := _yard.position + Vector3(x, nb.head_h * 0.72, -6)
		var to := nb.global_position + Vector3(0, nb.head_h * 0.72, 0)
		var r := Ballistics.fire(gun, shooter, {"age": 30}, from, (to - from).normalized(), 0.0, rng)
		var got := false
		for h: Dictionary in r["acertos"]:
			if h.get("alvo") == nb:
				got = true
		res[mat] = got
		nb.queue_free()
		wall.queue_free()
		await get_tree().physics_frame
	print("penetração 9 mm: drywall %s, concreto %s" % ["atravessou" if res["drywall"] else "segurou", "atravessou" if res["concreto"] else "segurou"])
	if not res["drywall"]:
		_fail("9 mm não atravessou o drywall")
	if res["concreto"]:
		_fail("9 mm atravessou o concreto")


func _explosion_test() -> void:
	var adult := _pick(true, false, false, [])
	var child := _pick(false, false, true, [])
	adult.health = 100.0
	child.health = 100.0
	adult.state = Person.IDLE
	child.state = Person.IDLE
	var na := _npc(adult, Vector3(40, 0, 0))
	var nc := _npc(child, Vector3(41.2, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var g: Dictionary = DB.weapons["granada"]
	Ballistics.explode(_yard.get_world_3d(), _yard.position + Vector3(40.6, 0.1, 1.5), g, {"age": 30})
	print("granada: adulto com %.0f de vida (%s), criança com %.0f" % [adult.health, adult.label, child.health])
	if adult.health >= 100.0 and adult.alive():
		_fail("a explosão não feriu o adulto perto")
	if child.health < 100.0:
		_fail("a explosão feriu a criança")
	if nc.has_meta("dano") and (nc.get_meta("dano") as Wounds).severed.size() > 0:
		_fail("a explosão arrancou membro da criança")
	# ferido grave: sangra em vez de morrer na hora (com tiro no tronco que mataria)
	var w2 := _pick(true, false, false, [adult])
	w2.state = Person.IDLE
	var nw := _npc(w2, Vector3(50, 0, 0))
	w2.health = 30.0
	await get_tree().physics_frame
	var wd := Wounds.of(nw)
	var sk: Skeleton3D = nw.body.get_node("esqueleto")
	var at := (sk.global_transform * sk.get_bone_global_pose(Bn.COLUNA)).origin
	wd.apply({"osso": Bn.COLUNA, "regiao": "abdomen", "ponto": at}, 40.0, 0.0, "perfuracao", "tiro", {"age": 30}, at + Vector3(0, 0, -4), Vector3(0, 0, 1))
	print("ferido grave: vivo=%s, %s, sangrando %.2f/s" % [w2.alive(), w2.label, wd.bleed])
	if not w2.alive() or w2.goal.get("act", "") != "ferido_grave":
		_fail("tiro no abdômen que zeraria a vida matou na hora (devia cair ferido)")
	var t := 0.0
	while w2.alive() and t < 600.0:
		wd.tick(0.5)
		t += 0.5
	if w2.alive():
		_fail("o ferido grave não morreu de hemorragia em 10 min sem socorro")
	else:
		print("morreu de hemorragia em %.0f s" % t)
