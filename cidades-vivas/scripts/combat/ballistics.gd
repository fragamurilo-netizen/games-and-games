class_name Ballistics
extends RefCounted
## Tiro, golpe e explosão no mundo (GDD cap. 4.2, 16.5 e 47).
##
## Tiro: cada projétil (a espingarda solta vários) sai com a dispersão da arma, perde força com a
## distância e atravessa o que a penetração deixar (`resistencia` em data/weapons.json): vidro,
## madeira, drywall e lataria passam; motor, concreto e terra seguram. Quem está atrás de quem
## levou o tiro também pode ser atingido. Em pessoa, o acerto é testado contra os ossos
## (`Wounds.locate`), então a bala passa entre as pernas ou entre o braço e o corpo.
##
## Regra fixa: a bala, a lâmina e a explosão passam por quem o ActionGate protege (crianças e
## adolescentes), sem dano, sem sangue e sem desmembramento.

const MASK_SHOT := 1 | 2 | 4 | 32 | 64 | 128
const LAYER_ACTOR := 2
const LAYER_RAGDOLL := 128


## Dispara um aperto de gatilho (todos os projéteis). `actor` é quem atira para o ActionGate
## (Player, {"age": 30} para NPC/policial). Devolve {fim: ponto do primeiro projétil, acertos: [...]}.
static func fire(w: Weapon, shooter: Node3D, actor: Variant, from: Vector3, dir: Vector3, spread_deg: float, rng: RandomNumberGenerator, exclude: Array = []) -> Dictionary:
	var hits: Array = []
	var first_end := from + dir * w.reach()
	for i in w.pellets():
		var d := _spread_dir(dir, spread_deg * (1.0 if w.pellets() == 1 else 1.0), rng)
		var r := trace(shooter.get_world_3d(), from, d, w.reach(), w.penetration(), w.damage(), w.sever_power(),
				"contusao" if w.calibre() == "borracha_12" else "perfuracao",
				w.action(), actor, exclude, w.reach() * 0.5)
		if i == 0:
			first_end = r["fim"]
		hits.append_array(r["acertos"])
	if w.def.get("acao", "") == "explosao" and not hits.is_empty():
		# lança-granadas: a granada estoura onde bateu
		explode(shooter.get_world_3d(), hits[0]["ponto"], DB.weapons.get("granada", {}), actor, shooter)
	return {"fim": first_end, "acertos": hits}


static func _spread_dir(dir: Vector3, deg: float, rng: RandomNumberGenerator) -> Vector3:
	if deg <= 0.0:
		return dir.normalized()
	# distribuição mais densa no centro (soma de dois sorteios)
	var a := deg_to_rad(deg) * 0.5 * (rng.randf() + rng.randf()) * 0.5 * 2.0
	var phi := rng.randf() * TAU
	var x := dir.cross(Vector3.UP)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := x.cross(dir).normalized()
	return (dir.normalized() * cos(a) + (x * cos(phi) + y * sin(phi)) * sin(a)).normalized()


## Um projétil. `falloff` = distância em que o dano começa a cair.
static func trace(world: World3D, from: Vector3, dir: Vector3, max_d: float, pen: float, dmg: float, sever: float,
		kind: String, action: String, actor: Variant, exclude: Array = [], falloff := 40.0) -> Dictionary:
	var space := world.direct_space_state
	var res: Dictionary = DB.arms.get("resistencia", {})
	var start := from
	var left := max_d
	var pen_left := pen
	var ex: Array = exclude.duplicate()
	var hits: Array = []
	var end := from + dir * max_d
	var travelled := 0.0
	for step in 10:
		if left <= 0.01:
			break
		var q := PhysicsRayQueryParameters3D.create(start, start + dir * left, MASK_SHOT)
		q.exclude = ex
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var p: Vector3 = hit["position"]
		var col: Object = hit["collider"]
		var seg := (p - start).length()
		travelled += seg
		left -= seg
		var dist_k := clampf(1.0 - (travelled - falloff) / maxf(falloff * 2.0, 1.0), 0.25, 1.0)
		var energy := clampf(pen_left / maxf(pen, 1.0), 0.3, 1.0) if pen > 0.0 else 1.0
		var d_now := dmg * dist_k * energy
		var mat := material_of(col, p, dir)
		var target := _actor_of(col)
		if target:
			var r := _hit_actor(target, col, p, dir, start, left + 0.001, d_now, sever * dist_k, kind, action, actor)
			if r.get("passou", false):
				ex.append((col as CollisionObject3D).get_rid())
				start = p + dir * 0.01
				continue
			hits.append(r)
			pen_left -= float(res.get("carne", 14)) * float(r.get("espessura", 1.0))
			ex.append((col as CollisionObject3D).get_rid())
			if r.has("ponto_saida"):
				p = r["ponto_saida"]
			if pen_left <= 0.0:
				end = p
				break
			start = p + dir * 0.02
			continue
		# objetos e mundo
		hits.append({"tipo": mat, "ponto": p, "normal": hit["normal"], "dano": d_now, "alvo": col})
		_hit_object(col, p, hit["normal"], dir, d_now, mat, actor)
		var cost := float(res.get(mat, 70))
		pen_left -= cost
		if pen_left <= 0.0:
			end = p
			break
		if GoreFx.current and mat != "vidro" and mat != "carne":
			GoreFx.current.bullet_hole(p, hit["normal"], mat)
		if col is CollisionObject3D and (col is Vehicle or col is Breakable or col is RigidBody3D):
			ex.append((col as CollisionObject3D).get_rid())
			start = p + dir * 0.02
		else:
			# parede: sai do outro lado (espessura típica do material)
			start = p + dir * (0.12 if mat in ["drywall", "madeira"] else 0.22)
			left -= 0.2
	return {"fim": end, "acertos": hits}


## Prévia sem efeito de um projétil (a mira usa): segue o mesmo caminho de `trace`, com a mesma
## penetração por material, mas não fere, não fura e passa por gente. Devolve {para: onde a bala
## para (Vector3.INF se chega a `max_d`), atravessa: [pontos onde passa por vidro, madeira, lataria]}.
static func preview(world: World3D, from: Vector3, dir: Vector3, max_d: float, pen: float, exclude: Array = []) -> Dictionary:
	var space := world.direct_space_state
	var res: Dictionary = DB.arms.get("resistencia", {})
	var start := from
	var left := max_d
	var pen_left := pen
	var ex: Array = exclude.duplicate()
	var through: Array = []
	for step in 10:
		if left <= 0.01:
			break
		var q := PhysicsRayQueryParameters3D.create(start, start + dir * left, MASK_SHOT)
		q.exclude = ex
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var p: Vector3 = hit["position"]
		var col: Object = hit["collider"]
		left -= (p - start).length()
		if _actor_of(col) != null or (col is RigidBody3D and (col as Node).is_in_group("partes_soltas")):
			ex.append((col as CollisionObject3D).get_rid())
			start = p + dir * 0.01
			continue
		var mat := material_of(col, p, dir)
		pen_left -= float(res.get(mat, 70))
		if pen_left <= 0.0:
			return {"para": p, "atravessa": through}
		through.append(p)
		if col is CollisionObject3D and (col is Vehicle or col is Breakable or col is RigidBody3D):
			ex.append((col as CollisionObject3D).get_rid())
			start = p + dir * 0.02
		else:
			start = p + dir * (0.12 if mat in ["drywall", "madeira"] else 0.22)
			left -= 0.2
	return {"para": Vector3.INF, "atravessa": through}


## Pessoa (NpcBody, Player, Cop) atrás de um colisor (cápsula ou osso do ragdoll).
static func _actor_of(col: Object) -> Node3D:
	if col == null:
		return null
	if col is NpcBody or col is Player or col is Cop:
		return col as Node3D
	if col is PhysicalBone3D:
		var n: Node = col as Node
		while n:
			if n is NpcBody or n is Cop or n is Player:
				return n as Node3D
			n = n.get_parent()
	return null


static func _hit_actor(target: Node3D, col: Object, p: Vector3, dir: Vector3, start: Vector3, left: float, dmg: float, sever: float,
		kind: String, action: String, actor: Variant) -> Dictionary:
	# o ActionGate decide antes de tudo: a bala passa por criança e adolescente
	var person = target.get("person")
	if person is Person and not ActionGate.allows(action, actor, person):
		return {"passou": true}
	var body: Node3D = target.get("body")
	var sk: Skeleton3D = body.get_node_or_null("esqueleto") if body else null
	var H := float(target.get("head_h")) if target.get("head_h") != null else 1.72
	var hit := {}
	if col is PhysicalBone3D:
		var bi := (col as PhysicalBone3D).get_bone_id()
		hit = {"osso": bi, "regiao": Wounds.region_of(bi, 0.5, true), "ponto": p, "t": 0.0}
	elif sk:
		var wd: Wounds = Wounds.of(target) if person is Person else null
		hit = Wounds.locate(sk, start, dir, (p - start).length() + 1.2, H, wd.severed if wd else [])
		if hit.is_empty():
			return {"passou": true}
	else:
		hit = {"osso": 2, "regiao": "peito", "ponto": p}
	var bone := int(hit.get("osso", 2))
	var thick := 2.2 if bone in [0, 1, 2] else (1.4 if bone == 4 else 0.9)
	var out := {"tipo": "pessoa", "ponto": hit["ponto"], "regiao": hit["regiao"], "osso": bone, "alvo": target, "espessura": thick}
	if person is Person:
		var wd2 := Wounds.of(target)
		var was_alive := (person as Person).alive()
		var r := wd2.apply(hit, dmg, sever, kind, action, actor, start, dir)
		if r.get("bloqueado", false):
			return {"passou": true}
		out.merge(r)
		out["matou"] = was_alive and not (person as Person).alive()
		if target.has_method("on_hit_physics"):
			target.on_hit_physics(dmg, start, action, dir, hit)
		# ferimento de saída (do outro lado do corpo)
		if GoreFx.current and kind == "perfuracao" and sk:
			var ex_p: Vector3 = (hit["ponto"] as Vector3) + dir * (0.24 if thick > 2.0 else 0.09)
			out["ponto_saida"] = ex_p
			if dmg > 18.0 and ActionGate.allows("sangue_persistente", actor, person):
				GoreFx.current.wound(target, bone, ex_p, -dir, "perfuracao")
	elif target is Player:
		var reg: Dictionary = (DB.arms.get("regioes", {}) as Dictionary).get(String(hit["regiao"]), {})
		(target as Player).hurt(dmg * float(reg.get("dano", 1.0)) * 0.6, start)
		if GoreFx.current:
			GoreFx.current.spray(hit["ponto"], dir, dmg * 0.6, kind)
	elif target is Cop:
		var reg2: Dictionary = (DB.arms.get("regioes", {}) as Dictionary).get(String(hit["regiao"]), {})
		(target as Cop).hit(dmg * float(reg2.get("dano", 1.0)), start)
		if GoreFx.current:
			GoreFx.current.spray(hit["ponto"], dir, dmg, kind)
	return out


## Material do que foi atingido (para a penetração e o furo).
static func material_of(col: Object, p: Vector3, _dir: Vector3) -> String:
	if col == null:
		return "alvenaria"
	if col is Object and (col as Object).has_meta("material"):
		return String((col as Object).get_meta("material"))
	if col is Vehicle:
		var v := col as Vehicle
		var lp := v.global_transform.affine_inverse() * p
		var L := 4.2
		if v.get("length") != null:
			L = float(v.get("length"))
		if lp.z > L * 0.22 and lp.y < 1.1:
			return "motor"
		if absf(lp.x) > 0.6 and lp.y < 0.55:
			return "pneu" if absf(lp.z) > L * 0.28 else "porta_carro"
		return "porta_carro" if lp.y < 1.0 else "vidro"
	if col is Horse:
		return "carne"
	if col is Breakable:
		match (col as Breakable).mode:
			"vidro", "vitrine", "janela":
				return "vidro"
			"cerca", "madeira", "porta":
				return "madeira"
			_:
				return "metal"
	if col is PhysProp:
		return "madeira" if (col as PhysProp).kind == "leve" else "metal"
	if col is RigidBody3D:
		return "carne" if (col as Node).is_in_group("partes_soltas") else "metal"
	if col is StaticBody3D and (col as Node).name.to_lower().contains("terr"):
		return "terra"
	return "alvenaria"


static func _hit_object(col: Object, p: Vector3, n: Vector3, dir: Vector3, dmg: float, mat: String, actor: Variant) -> void:
	var by_player := bool(ActionGate.who(actor)["player"])
	if col is Vehicle:
		var v := col as Vehicle
		v.health -= dmg * 0.25 * (2.0 if mat == "motor" else 1.0)
		v.damage_at(p, n, 1.0 + dmg * 0.03)
	elif col is Horse:
		(col as Horse).hurt(dmg, p - dir, by_player)
		if GoreFx.current:
			GoreFx.current.spray(p, dir, dmg * 0.3, "perfuracao")
	elif col is Breakable:
		(col as Breakable).hit(dmg, p - dir, by_player)
	elif col is PhysProp:
		(col as PhysProp).knock(dir * dmg * 0.12, p)
	elif col is RigidBody3D:
		(col as RigidBody3D).apply_impulse(dir * dmg * 0.05, p - (col as RigidBody3D).global_position)
		if (col as Node).is_in_group("partes_soltas") and GoreFx.current:
			GoreFx.current.spray(p, dir, dmg * 0.3, "perfuracao")
	elif col and col.has_method("hit"):
		col.call("hit", dmg, p - dir)


# ------------------------------------------------------------------ corpo a corpo

## Golpe com arma branca, contundente ou punho. Procura quem está no arco à frente e acerta o
## osso que a lâmina alcança (cabeça e braços num golpe alto, tronco num golpe reto).
static func melee(w: Weapon, attacker: Node3D, actor: Variant, rng: RandomNumberGenerator, candidates: Array) -> Dictionary:
	var fwd := attacker.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var reach := w.reach() + 0.35
	var best: Node3D = null
	var bd := reach
	for c: Node3D in candidates:
		if c == attacker or not is_instance_valid(c):
			continue
		var d := c.global_position - attacker.global_position
		d.y = 0.0
		if d.length() < bd and d.length() > 0.01 and d.normalized().dot(fwd) > 0.3:
			var person = c.get("person")
			if person is Person:
				if not ActionGate.allows(w.action(), actor, person):
					continue
				if not (person as Person).alive() and w.sever_power() <= 0.0:
					continue
			bd = d.length()
			best = c
	if best == null:
		return {}
	var golpe := String(w.def.get("golpe", "golpe"))
	var H := float(best.get("head_h")) if best.get("head_h") != null else 1.72
	var aim_h := rng.randf_range(0.55, 0.95) * H
	match golpe:
		"corte":
			aim_h = rng.randf_range(0.62, 0.98) * H
		"estocada":
			aim_h = rng.randf_range(0.5, 0.8) * H
		"serra":
			aim_h = rng.randf_range(0.35, 0.95) * H
	var person2 = best.get("person")
	if person2 is Person and not (person2 as Person).alive():
		aim_h = 0.12 * H    # corpo no chão
	var from := attacker.global_position + Vector3(0, aim_h, 0) - fwd * 0.2
	var target := best.global_position + Vector3(0, aim_h, 0)
	var rd = best.get("ragdoll")
	if rd and (rd as Ragdoll).active:
		var bones: Array = (rd as Ragdoll).bones.keys()
		var pb: PhysicalBone3D = (rd as Ragdoll).bones[bones[rng.randi() % bones.size()]]
		target = pb.global_position
		from = attacker.global_position + Vector3(0, 1.2, 0)
	var dir := (target - from).normalized()
	var body: Node3D = best.get("body")
	var sk: Skeleton3D = body.get_node_or_null("esqueleto") if body else null
	var hit := {}
	var wd: Wounds = Wounds.of(best) if person2 is Person else null
	if sk:
		hit = Wounds.locate(sk, from, dir, 3.0, H, wd.severed if wd else [])
		if hit.is_empty():
			# a lâmina pega o osso mais perto da linha do golpe
			hit = _nearest_bone(sk, target, H, wd)
	if hit.is_empty():
		hit = {"osso": 2, "regiao": "peito", "ponto": target}
	var kind := String(w.def.get("ferimento", "contusao"))
	var dmg := w.damage() * rng.randf_range(0.85, 1.15)
	var out := {"alvo": best, "ponto": hit["ponto"], "regiao": hit["regiao"], "osso": hit["osso"]}
	if person2 is Person:
		var r := wd.apply(hit, dmg, w.sever_power(), kind, w.action(), actor, from, dir)
		out.merge(r)
		if best.has_method("on_hit_physics") and not r.get("bloqueado", false):
			best.on_hit_physics(dmg, from, w.action(), dir, hit)
	elif best is Cop:
		(best as Cop).hit(dmg, attacker.global_position)
		if GoreFx.current and kind != "hematoma":
			GoreFx.current.spray(hit["ponto"], dir, dmg, kind)
	return out


static func _nearest_bone(sk: Skeleton3D, at: Vector3, H: float, wd: Wounds) -> Dictionary:
	var best := {}
	var bd := 0.6
	for bone: int in Wounds.SEGS:
		if wd and wd.is_severed(bone):
			continue
		var p := (sk.global_transform * sk.get_bone_global_pose(bone)).origin
		var d := p.distance_to(at)
		if d < bd:
			bd = d
			best = {"osso": bone, "regiao": Wounds.region_of(bone, 0.5, true), "ponto": p}
	return best


# ------------------------------------------------------------------ explosão

## Explosão (granada, dinamite, botijão, carga): dano que cai com a distância e com obstáculo no
## caminho, membros arrancados perto do centro, objetos e carros jogados longe, vidro quebrado.
static func explode(world: World3D, at: Vector3, def: Dictionary, actor: Variant, source: Node3D = null) -> Array:
	var radius := float(def.get("raio", 6.0))
	var dmg := float(def.get("dano", 120.0))
	var sever := float(def.get("corte", 1.5))
	var space := world.direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.collision_mask = MASK_SHOT
	var seen := {}
	var out: Array = []
	for r: Dictionary in space.intersect_shape(q, 256):
		var col: Object = r["collider"]
		var target := _actor_of(col)
		var key: Object = target if target else col
		if seen.has(key):
			continue
		seen[key] = true
		var node := key as Node3D
		if node == null:
			continue
		var c := node.global_position + (Vector3(0, 1.0, 0) if target else Vector3.ZERO)
		var dist := c.distance_to(at)
		var k := clampf(1.0 - dist / radius, 0.0, 1.0)
		k *= k
		# obstáculo no caminho segura parte da onda
		var lq := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, c, 1)
		if not space.intersect_ray(lq).is_empty():
			k *= 0.35
		if k <= 0.01:
			continue
		var dir := (c - at).normalized()
		if target:
			var person = target.get("person")
			if person is Person:
				if not ActionGate.allows("explosao", actor, person):
					continue
				var wd := Wounds.of(target)
				var body: Node3D = target.get("body")
				var sk: Skeleton3D = body.get_node_or_null("esqueleto") if body else null
				# a onda pega o corpo todo; perto, arranca membros
				var hit := {"osso": 2, "regiao": "peito", "ponto": c}
				var r2 := wd.apply(hit, dmg * k, 0.0, "explosao", "explosao", actor, at, dir)
				if sk and k > 0.25:
					var limbs: Array = Wounds.CUTS.keys()
					limbs.shuffle()
					for i in mini(int(k * 5.0), limbs.size()):
						var cb: int = limbs[i]
						if wd.is_severed(cb):
							continue
						var lp := (sk.global_transform * sk.get_bone_global_pose(cb)).origin
						wd.apply({"osso": cb, "regiao": Wounds.CUTS[cb], "ponto": lp}, dmg * k * 0.5, sever, "explosao", "explosao", actor, at, (lp - at).normalized())
				if target.has_method("on_hit_physics"):
					target.on_hit_physics(dmg * k, at, "explosao", dir * (1.0 + k * 4.0), hit)
				out.append({"alvo": target, "dano": dmg * k, "res": r2})
			elif target is Player:
				(target as Player).hurt(dmg * k * 0.7, at)
			elif target is Cop:
				(target as Cop).hit(dmg * k, at)
		elif col is Vehicle:
			(col as Vehicle).health -= dmg * k * 0.6
			(col as Vehicle).damage_at(at, -dir, 2.0 + k * 6.0)
		elif col is Horse:
			(col as Horse).hurt(dmg * k, at, bool(ActionGate.who(actor)["player"]))
		elif col is Breakable:
			(col as Breakable).hit(dmg * k * 2.0, at, bool(ActionGate.who(actor)["player"]))
		elif col is PhysProp:
			(col as PhysProp).knock(dir * dmg * k * 0.6, at)
		elif col is RigidBody3D:
			(col as RigidBody3D).apply_central_impulse(dir * dmg * k * 0.08)
	if GoreFx.current:
		GoreFx.current.explosion(at, radius)
	return out
