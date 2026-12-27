extends RefCounted
## Geometria e posicionamento das reposições de campo, salão e praia.
## A bola vai ao local da cobrança. Só há reposicionamento instantâneo no
## corte para o início de cada tempo ou na volta ao centro depois de um gol.


static func reset(s: TeamSport) -> void:
	s.bspin = Vector3.ZERO
	s.dead_t = 0.0
	s.safe = 0.0
	s.charge = -1.0
	s.lock = 0.0
	s.path_t = 0.0
	s.chase = [null, null]
	s.first_order.clear()
	for player: Mover in s.all:
		if player.data.has("caught") or player.k_spd == 0.0:
			player.release()
		for state in ["caught", "cut", "barr", "batida", "mira", "recebe", "first_touch", "mata", "enfiada"]:
			player.data.erase(state)


static func center(s: TeamSport) -> void:
	var side: int = s.kick.s
	var taker: Mover = s.kick.m
	var field := s.pitch == "campo"
	var radius := 9.15 if field else (3.0 if s.pitch == "futsal" else 5.0)
	var support: Mover = s.M[side][6 if field else 2]
	if support == taker or support.data.has("fora"):
		support = s._nearest(side, Vector3.ZERO, taker)
	var places := {}
	for player: Mover in s.all:
		if player.data.has("fora"):
			continue
		var sign_z := -s.dz(int(player.data.s))
		if player == taker:
			player.p = Vector3(-sign_z * 0.18, 0, sign_z * 0.53)
		elif player == support:
			player.p = Vector3(-sign_z * (4.8 if field else 2.65), 0, sign_z * (2.35 if field else 1.0))
		else:
			# O último atacante da defesa não pode ocupar o círculo central.
			if player.data.s != side and player.p.length() < radius + 0.35:
				player.p.z = sign_z * (radius + 0.35)
			if player.data.gk:
				player.p.z = sign_z * (s.HL - (3.6 if field else 1.65))
		player.go(player.p)
		player.face = Vector3.ZERO
		if player != taker:
			places[player] = player.p
	s.kick["lug"] = places
	s.kick["support"] = support


static func goal_kick(s: TeamSport, side: int, exit_x: float) -> Vector3:
	var wide := 5.5 if s.pitch == "campo" else 1.5
	var depth := 5.25 if s.pitch == "campo" else (3.8 if s.pitch == "areia" else 2.6)
	return Vector3(clampf(exit_x, -wide, wide), 0.0, -s.dz(side) * (s.HL - depth))


## Os zagueiros se abrem dos dois lados da área e o volante oferece a
## primeira saída central. Na lateral, um apoio curto e outro pela linha.
static func outlets(s: TeamSport) -> Dictionary:
	var side: int = s.kick.s
	var taker: Mover = s.kick.m
	var pos: Vector3 = s.kick.pos
	var forward := Vector3(0, 0, s.dz(side))
	var field := s.pitch == "campo"
	var places := {}
	if s.kick.tipo == "tiro":
		for k in 2:
			var back: Mover = s.M[side][k + 2]
			if not back.data.has("fora"):
				var spot := Vector3((-1.0 if k == 0 else 1.0) * (14.0 if field else s.HW * 0.58), 0, pos.z)
				places[back] = spot + forward * (5.6 if field else 3.8)
		var pivot: Mover = s.M[side][5 if field else 1]
		if not pivot.data.has("fora"):
			places[pivot] = pos + forward * (16.0 if field else 6.4)
	elif s.kick.tipo == "lateral":
		var inward := Vector3(-signf(pos.x), 0, 0)
		var short_target := pos + inward * (5.5 if field else 2.8) - forward * (4.0 if field else 2.1)
		var line_target := pos + inward * (2.7 if field else 1.9) + forward * (10.5 if field else 5.7)
		for target: Vector3 in [short_target, line_target]:
			# Junto à bandeira, em vez de pedir a bola atrás da rede, entra por dentro.
			if absf(target.z) > s.HL - 0.9:
				target.z = signf(target.z) * (s.HL - 1.6)
				target += inward * (5.4 if field else 2.3)
			var best: Mover
			var gap := INF
			for player: Mover in s.M[side]:
				if player == taker or player.data.gk or player.data.has("fora") or places.has(player):
					continue
				var d := player.dist(target)
				if d < gap:
					best = player
					gap = d
			if best != null:
				places[best] = target
	return places


## A barreira e os marcadores recuam correndo, nunca por correção de
## posição. Também vale para o defensor controlado antes do toque.
static func clear_space(s: TeamSport) -> void:
	var side: int = s.kick.s
	var pos: Vector3 = s.kick.pos
	var action: String = s.kick.tipo
	var minimum := 5.0
	if s.pitch == "campo":
		minimum = 2.0 if action == "lateral" else 9.15
	elif s.pitch == "futsal" and action == "saida":
		minimum = 3.0
	for rival: Mover in s.M[1 - side]:
		if rival.data.gk or rival.data.has("fora"):
			continue
		if action == "tiro":
			var goal := s.goal_of(1 - side)
			if s._box(rival.goal, goal.z) or s._box(rival.p, goal.z):
				var depth := 16.95 if s.pitch == "campo" else (9.4 if s.pitch == "areia" else 6.4)
				var to := rival.goal
				to.z = s.dz(side) * (depth - s.HL)
				rival.go(to, float(s.C.sprint))
			continue
		if rival.data.get("barr", false):
			continue
		if rival.dist(pos) < minimum or rival.goal.distance_to(pos) < minimum:
			var dir := (rival.p - pos).slide(Vector3.UP).normalized()
			if dir.is_zero_approx():
				dir = Vector3(0, 0, s.dz(side))
			var target := pos + dir * (minimum + 0.38)
			if absf(target.x) > s.HW - 0.45 or absf(target.z) > s.HL - 0.45:
				target = pos + pos.direction_to(Vector3.ZERO) * (minimum + 0.38)
			rival.go(target, float(s.C.sprint))


## O centro da bola passa de trás da cabeça à frente das mãos.
## O mesmo arco vale quando o esqueleto não foi atualizado neste quadro.
static func throw_position(taker: Mover, left: float) -> Vector3:
	var elapsed := smoothstep(0.0, 0.17, 0.17 - left)
	var scale := clampf(taker.a.hip_h / 0.95, 0.86, 1.16)
	var local := Vector3(0, lerpf(1.78, 1.92, elapsed) + 0.08 * sin(PI * elapsed), lerpf(-0.16, 0.36, elapsed))
	return taker.p + Basis(Vector3.UP, taker.yaw) * local * scale
