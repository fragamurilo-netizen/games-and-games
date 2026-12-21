class_name Crowd
extends RefCounted
## Gente que não se atravessa. Vale para quem está na tela (quem tem corpo):
##   · quem anda olha um pouco à frente e contorna quem está no caminho, pela direita como na
##     calçada (dois que vêm de frente desviam cada um para a sua direita), vira o ombro para
##     passar e ultrapassa quem vai mais devagar;
##   · quem cruza o caminho de outro: quem chega depois diminui o passo e deixa o outro passar;
##   · fila: quem vem atrás de alguém que parou espera em vez de entrar nele;
##   · ninguém fica em cima de ninguém: se dois chegam a se encostar, são afastados;
##   · encontrão de verdade (alguém correndo, ou dois que se cruzaram sem ver) faz os dois
##     perderem o passo: quem levou a pancada cambaleia, quem bateu recua o ombro. Cada um
##     responde do seu jeito (Mind): o educado pede desculpa, o outro aceita ou reclama.
## O jogador a pé conta como pessoa no caminho. O desvio é pequeno (a pessoa não sai da calçada
## nem atravessa parede) e ela volta sozinha para a rota dela.
## Saída para quem anda: `Person.pace` (parte de `Person.gait`, o passo próprio, e zera com
## `Person.halt`; multiplica o passo), `Person.dodge` (-1..1, o
## ombro) e `Person.bump`/`bump_side`/`bump_hard` (o corpo anima o encontrão).

const CELL := 2.4
const R_ADULT := 0.3
const R_CHILD := 0.22
const R_DOWN := 0.55           ## caído ou morto no chão: dá a volta
const SIDE_SPEED := 1.5        ## m/s de lado ao desviar (na rua)
const SIDE_INDOOR := 0.7       ## dentro de prédio
const PUSH_SPEED := 2.4        ## m/s máximos ao separar dois que se encostaram
const MAX_OFF := 1.3           ## quanto pode sair da linha da rota na rua (m)
const MAX_OFF_IN := 0.4        ## dentro de prédio (corredor, porta)
const HOLD := 0.55             ## s parado depois do encontrão
const YIELD_T := 1.8           ## s: cruzando, se o encontro é antes disso quem chega depois cede
const PACE_RATE := 3.0         ## quão rápido o passo muda (por s)
const VIEW_COS := 0.35         ## cosseno da metade do campo de visão para ceder a vez (~70°)

var stats := {"desvios": 0, "esbarroes": 0, "separados": 0, "cedeu": 0, "desculpas": 0, "reclamou": 0}
var _hold: Dictionary = {}     # id -> segundo em que solta
var _cool: Dictionary = {}     # id -> segundo a partir do qual pode esbarrar de novo
var _dodging: Dictionary = {}  # id -> true (para contar cada desvio uma vez)
var _yielding: Dictionary = {} # id -> true (para contar cada vez que cedeu)
var _clock := 0.0


static func radius(p: Person) -> float:
	if p.state == Person.DEAD or p.pose in ["caido", "caido_brucos", "morto", "morto_brucos"]:
		return R_DOWN
	return R_ADULT if p.age >= 13 else R_CHILD


static func _moving(p: Person) -> bool:
	return (p.state == Person.WALK or p.state == Person.FLEE) and p.path_i < p.path.size()


static func can_shift(p: Person) -> bool:
	## Parado em pé ao ar livre (pode dar um passo para o lado); sentado, deitado, usando um
	## móvel, nadando ou caído não sai do lugar.
	if p.state != Person.ACT and p.state != Person.IDLE and p.state != Person.WAIT:
		return false
	if p.seat > 0.0 or int(p.goal.get("obj", -1)) >= 0 or not p.swim.is_empty():
		return false
	return p.pose in ["em_pe", "celular", "escutar", "conversar", "em_pe_conversar", "em_pe_falando", "andar"]


static func _speed(p: Person) -> float:
	return (SimWorld.RUN if p.running else SimWorld.WALK) * p.pace if _moving(p) else 0.0


static func _fwd(p: Person) -> Vector3:
	return Vector3(sin(p.yaw), 0, cos(p.yaw))


## Na saída em família, o passo inicial é o mesmo. Se uma travessia ou um desvio
## separou o grupo, quem abriu distância reduz o ritmo e quem ficou atrás aperta
## um pouco o passo. Não muda o caminho, a preferência do carro nem a reação ao perigo.
## Chamado junto com os encontros (duas vezes por segundo, só na tela).
func regroup(people: Array) -> void:
	var parties: Dictionary = {}
	for p: Person in people:
		if p.state != Person.WALK or p.goal.get("act") != "ir":
			continue
		var place: Dictionary = p.goal.get("place", {})
		if not place.get("junto", false) or not place.has("grupo") or not place.has("passo"):
			continue
		p.gait = float(place.passo)
		if p.running or p.fear > 0.25 or Intent.in_crossing(p):
			continue
		var key := int(place.grupo)
		if not parties.has(key):
			parties[key] = []
		(parties[key] as Array).append(p)
	for party: Array in parties.values():
		if party.size() < 2:
			continue
		var center := Vector3.ZERO
		for p: Person in party:
			center += p.pos
		center /= float(party.size())
		for p: Person in party:
			var offset := p.pos - center
			if p.halt or offset.length_squared() > 64.0:
				continue
			var lead := offset.dot(_fwd(p))
			var strength := clampf((absf(lead) - 0.45) / 1.2, 0.0, 1.0)
			p.gait *= 1.0 + strength * (-0.27 if lead > 0.0 else 0.10)


## `people`: quem está na tela. `player_pos`: Vector3.INF se o jogador não está a pé.
func step(delta: float, people: Array, player_pos: Vector3, life: Node) -> void:
	_clock += delta
	var grid: Dictionary = {}
	for p: Person in people:
		var k := Vector2i(floori(p.pos.x / CELL), floori(p.pos.z / CELL))
		if not grid.has(k):
			grid[k] = []
		(grid[k] as Array).append(p)
	for p: Person in people:
		if p.state == Person.DEAD or not p.ride.is_empty():
			p.dodge = 0.0
			p.pace = 1.0
			continue
		var moving := _moving(p)
		if not moving and not can_shift(p):
			p.dodge = 0.0
			p.pace = 1.0
			continue
		# perdeu o passo no encontrão: fica um instante no lugar
		var held := _clock < float(_hold.get(p.id, 0.0))
		if not held:
			_hold.erase(p.id)
		var spd := (SimWorld.RUN if p.running else SimWorld.WALK) if moving else 0.0
		var fwd := _fwd(p)
		var right := LaneNet.right_of(fwd)
		var rp := radius(p)
		var look := 1.3 + spd * 0.9
		var steer := 0.0
		var pace := 0.0 if held or p.halt else clampf(p.gait, 0.5, 1.3)
		var yielding := false
		var push := Vector3.ZERO
		var k0 := Vector2i(floori(p.pos.x / CELL), floori(p.pos.z / CELL))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for q: Person in grid.get(k0 + Vector2i(dx, dz), []):
					if q == p or not q.ride.is_empty() or absf(q.pos.y - p.pos.y) > 1.2 or q.bid != p.bid:
						continue
					var rel := q.pos - p.pos
					rel.y = 0.0
					var dist := rel.length()
					var rsum := rp + radius(q)
					var q_moving := _moving(q)
					if dist < rsum:
						push += _separate(p, q, rel, dist, rsum, right, moving, q_moving, life)
						continue
					if not moving or held:
						continue
					var ahead := rel.dot(fwd)
					var lat := rel.dot(right)
					var qf := _fwd(q)
					var facing := qf.dot(fwd)
					# cruzando: quem chega depois ao ponto de encontro diminui e deixa passar
					# (só vê quem está à frente: quem vem pelo lado, de fora da vista, pega de surpresa)
					if q_moving and facing > -0.5 and facing < 0.6 and dist < look + 1.5 and ahead > dist * VIEW_COS:
						var v := fwd * spd - qf * _speed(q)
						var vv := v.length_squared()
						if vv > 0.01:
							var tc := rel.dot(v) / vv
							var miss := (rel - v * tc).length()
							if tc > 0.0 and tc < YIELD_T and miss < rsum + 0.2:
								var mine := ahead                  # quão à frente o outro está de mim
								var theirs := (-rel).dot(qf)       # quão à frente eu estou dele
								var i_yield := mine > theirs or (absf(mine - theirs) < 0.15 and p.id > q.id)
								if p.running and not q.running:
									i_yield = false                # quem corre não espera (pode dar encontrão)
								elif q.running and not p.running:
									i_yield = true
								if i_yield and not p.running:
									pace = minf(pace, clampf((tc - 0.35) / YIELD_T, 0.0, 1.0))
									yielding = true
								continue
					if ahead <= 0.0 or ahead > look or absf(lat) > rsum + 0.3:
						continue
					var same_way := q_moving and facing > 0.6
					if same_way:
						if q.halt and Intent.in_crossing(q) and absf(lat) < rsum + 0.12:
							# Preserva espaço na fila e arranca gradualmente quando o da frente sai.
							pace = minf(pace, smoothstep(rsum + 0.15, rsum + 1.3, ahead))
							yielding = true
							continue
						# vai atrás: ultrapassa se está mais rápido e tem espaço, senão acompanha
						var qs := _speed(q)
						if qs >= spd * p.pace - 0.05 and not (p.running and not q.running):
							continue
						if ahead < rsum + 0.5 and not p.running:
							pace = minf(pace, qs / maxf(spd, 0.1))
							continue
					elif not q_moving and ahead < rsum + 0.35 and absf(lat) < rsum * 0.6:
						pace = minf(pace, 0.35)            # parado bem na frente: diminui enquanto contorna
					# de frente: cada um para a sua direita; senão, pelo lado que já está mais livre
					var side := 1.0
					if lat > 0.12 and not (q_moving and facing < -0.3 and lat < 0.3):
						side = -1.0
					steer += side * (1.0 - ahead / look) * (1.6 if q.state == Person.DEAD else 1.0)
		if player_pos != Vector3.INF and absf(player_pos.y - p.pos.y) < 1.2:
			var rel := player_pos - p.pos
			rel.y = 0.0
			var dist := rel.length()
			if dist < rp + 0.32 and dist > 0.01:
				push += -rel / dist * (rp + 0.32 - dist)     # o jogador não é empurrado; a pessoa sai
			elif moving and not held:
				var ahead := rel.dot(fwd)
				var lat := rel.dot(right)
				if ahead > 0.0 and ahead < look and absf(lat) < rp + 0.6:
					steer += (1.0 if lat <= 0.12 else -1.0) * (1.0 - ahead / look)
		if p.halt:
			# A fila pode se abrir para os lados, sem empurrar quem aguarda para a rua.
			steer = 0.0
			push -= fwd * maxf(0.0, push.dot(fwd))
		steer = clampf(steer, -1.0, 1.0)
		p.dodge = steer if moving and not held else 0.0
		p.pace = move_toward(p.pace, pace, PACE_RATE * delta) if not held else 0.0
		if absf(steer) > 0.25:
			if not _dodging.has(p.id):
				_dodging[p.id] = true
				stats["desvios"] += 1
		else:
			_dodging.erase(p.id)
		if yielding:
			if not _yielding.has(p.id):
				_yielding[p.id] = true
				stats["cedeu"] += 1
		else:
			_yielding.erase(p.id)
		var indoor := p.bid >= 0
		var move := right * steer * (SIDE_INDOOR if indoor else SIDE_SPEED) * delta
		if push.length_squared() > 0.0:
			move += push.limit_length(PUSH_SPEED * delta)
		if move.length_squared() > 0.0:
			p.pos += move
			if moving:
				_keep_on_route(p, MAX_OFF_IN if indoor else MAX_OFF)


static func _keep_on_route(p: Person, max_off: float) -> void:
	## Não deixa o desvio levar a pessoa para fora da calçada ou para dentro da parede: fica a no
	## máximo `max_off` da linha entre o último ponto da rota e o próximo.
	if p.path_i <= 0 or p.path_i >= p.path.size():
		return
	var a := p.path[p.path_i - 1]
	var b := p.path[p.path_i]
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.pos.x - a.x, p.pos.z - a.z)
	var l2 := ab.length_squared()
	var t := clampf(ap.dot(ab) / l2, 0.0, 1.0) if l2 > 0.0001 else 0.0
	var c := Vector2(a.x, a.z) + ab * t
	var off := Vector2(p.pos.x, p.pos.z) - c
	if off.length() > max_off:
		off = off.normalized() * max_off
		p.pos.x = c.x + off.x
		p.pos.z = c.y + off.y


func _separate(p: Person, q: Person, rel: Vector3, dist: float, rsum: float, right: Vector3, moving: bool, q_moving: bool, life: Node) -> Vector3:
	## Dois se encostaram: afasta (metade cada um se os dois podem se mexer) e, se foi com força,
	## vira encontrão.
	var away := -rel / dist if dist > 0.02 else (right if p.id < q.id else -right)
	var q_can := q.state != Person.DEAD and (q_moving or can_shift(q))
	var sep := (rsum - dist) * (0.5 if q_can else 1.0)
	stats["separados"] += 1
	if q.state == Person.DEAD or not (moving or q_moving):
		return away * sep
	# encontrão: alguém vinha correndo, ou os dois vinham de frente ou se cruzando sem ver
	var fp := _fwd(p)
	var fq := _fwd(q)
	var hard := (moving and p.running) or (q_moving and q.running) or (moving and q_moving and fp.dot(fq) < 0.3 and dist < rsum * 0.8)
	if hard and _clock >= float(_cool.get(p.id, 0.0)) and _clock >= float(_cool.get(q.id, 0.0)):
		_bump(p, q, moving, q_moving, life)
	return away * sep


func _bump(p: Person, q: Person, p_moving: bool, q_moving: bool, life: Node) -> void:
	_cool[p.id] = _clock + 2.5
	_cool[q.id] = _clock + 2.5
	stats["esbarroes"] += 1
	# quem bateu: quem vinha correndo, ou quem vinha mais rápido na direção do outro
	var rel := q.pos - p.pos
	rel.y = 0.0
	var p_in := maxf(_fwd(p).dot(rel.normalized()), 0.0) * _speed(p)
	var q_in := maxf(_fwd(q).dot(-rel.normalized()), 0.0) * _speed(q)
	var hitter := p if p_in >= q_in else q
	var hit := q if hitter == p else p
	var hard := hitter.running and _moving(hitter)
	for a: Person in [p, q]:
		var b: Person = q if a == p else p
		var to_b := b.pos - a.pos
		to_b.y = 0.0
		# +1: o outro veio pela esquerda (+X da pessoa); -1: pela direita
		a.bump_side = -1.0 if to_b.dot(LaneNet.right_of(_fwd(a))) > 0.0 else 1.0
		a.bump_hard = hard and a == hit
		a.bump += 1
		# quem foge em pânico não para; os outros perdem o passo por um instante
		if a.state != Person.FLEE:
			_hold[a.id] = _clock + (HOLD * 1.6 if a.bump_hard else HOLD)
	if life == null:
		return
	_talk(hitter, hit, hard, life)


func _talk(hitter: Person, hit: Person, hard: bool, life: Node) -> void:
	## Cada um do seu jeito: o educado pede desculpa; quem levou aceita ou reclama.
	var sim: SimWorld = life.world_of(hit)
	var polite := 0.5
	var mild := 0.5
	if hitter.age >= 6 and hitter.state != Person.FLEE:
		polite = life.mind(hitter).axis("amabilidade") - (0.25 if hard else 0.0)
	if hit.age >= 6:
		var mh: Mind = life.mind(hit)
		mild = mh.axis("amabilidade") - mh.axis("neuroticismo") * 0.5 + 0.25
		if hard:
			mh.feel("raiva", 0.15)
			mh.remember(Clock.minutes, "esbarrao", "Levou um encontrão de %s" % hitter.display_name(), 0.15, -0.3, hitter.id, hit.pos)
	var sorry := polite > 0.45 and hitter.age >= 6 and hitter.state != Person.FLEE
	if sorry:
		stats["desculpas"] += 1
		if hitter.line == "":
			hitter.say(sim._line("esbarrao_desculpa"), 2.2)
	if hit.age < 6 or hit.state == Person.FLEE:
		return
	var text := ""
	if sorry and mild > 0.35 and not hard:
		text = sim._line("esbarrao_tudo_bem")
	elif not sorry or mild < 0.5 or hard:
		text = sim._line("esbarrao")
		stats["reclamou"] += 1
	if text != "":
		# responde um instante depois de ouvir a desculpa (ou do susto)
		life._say_later(hit, text, 0.7 if sorry else 0.25)
