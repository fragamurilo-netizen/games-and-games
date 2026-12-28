extends RefCounted
## Interseção contínua entre bola e defensor. A referência móvel considera
## a velocidade de ambos. A malha e a frequência do LOD não entram na conta.
## A fração entre 0 e 1 fica em w. INF sinaliza que a bola passa livre.

static func _entry(p: Vector3, delta: Vector3, radius: float) -> float:
	var approach := p.dot(delta)
	if approach >= 0.0:
		return INF
	var gap := p.length_squared() - radius * radius
	if gap <= 0.0:
		return 0.0
	var speed_sq := delta.length_squared()
	var disc := approach * approach - speed_sq * gap
	if disc <= 0.0:
		return INF
	var u := gap / (-approach + sqrt(disc))
	return u if u <= 1.0 else INF


static func _capsule(p: Vector3, delta: Vector3, low: float, high: float, radius: float) -> float:
	var t := _entry(Vector3(p.x, 0, p.z), Vector3(delta.x, 0, delta.z), radius)
	if is_finite(t) and p.y + t * delta.y >= low and p.y + t * delta.y <= high:
		return t
	return minf(_entry(p - Vector3.UP * low, delta, radius), _entry(p - Vector3.UP * high, delta, radius))


static func sweep(p: Vector3, delta: Vector3, height: float, yaw: float, radius: float, ready: float) -> Vector4:
	var k := height / 1.80
	var low := 0.91 * k
	var high := 1.43 * k
	var t := _capsule(p, delta, low, high, radius + 0.17 * k)
	var axis := Vector3.ZERO
	var head := _entry(p - Vector3.UP * (height - 0.12), delta, radius + 0.12 * k)
	if head < t:
		t = head
		low = height - 0.12
		high = low
	if minf(p.y, p.y + delta.y) < 1.15 * k:
		# O pé aberto intercepta um passe lateral. De costas, vale apenas
		# o volume da perna, sem esticar a chuteira para trás.
		var offset := Vector3(cos(yaw), 0, -sin(yaw)) * k * (0.135 + 0.055 * ready)
		for side in 2:
			var leg := offset if side == 0 else -offset
			var at := _capsule(p - leg, delta, 0.10 * k, 0.90 * k, radius + k * 0.085)
			if at < t:
				t = at
				low = 0.10 * k
				high = 0.90 * k
				axis = leg
	if not is_finite(t):
		return Vector4.INF
	var point := p + delta * t
	axis.y = clampf(point.y, low, high)
	var n := (point - axis).normalized()
	if n.dot(delta) >= 0.0:
		return Vector4.INF
	return Vector4(n.x, n.y, n.z, t)


static func rebound(incoming: Vector3, player: Vector3, normal: Vector3, ready: float, wet: float) -> Vector3:
	var relative := incoming - player
	var restitution := lerpf(0.42, 0.24, ready)
	var skid := lerpf(0.79, 0.58, ready) + wet * 0.08
	var reflected := relative.slide(normal) * skid - normal * relative.dot(normal) * restitution
	return (player + reflected).limit_length(incoming.length() * 0.92 + player.length() * 0.25)


static func intercept(s: TeamSport, start: Vector3, dt: float) -> bool:
	if s.last == null or s.bv.length_squared() < 81.0:
		return false
	var best := Vector4.INF
	var blocker: Mover = null
	var control := 0.0
	var travel := s.bp - start
	var range_sq := pow(0.55 + travel.length() + dt * 11.0, 2)
	for m: Mover in s.M[1 - int(s.last.data.s)]:
		if m.data.gk or m.data.has("fora") or m.data.has("deslize") or m._fall_t >= 0.0 or float(m.data.stun) > 0.0:
			continue
		var p := start - m.p
		if p.x * p.x + p.z * p.z > range_sq:
			continue
		p.y -= m.y
		var delta := travel - m.v * dt
		var facing := Vector3(sin(m.yaw), 0, cos(m.yaw))
		var ready := smoothstep(-0.25, 0.90, -facing.dot(delta.normalized())) * s.action_skill(m, "desarme")
		var height := float(m.a.info.get("spec", {}).get("altura", 1.80))
		var hit := sweep(p, delta, height, m.yaw, float(s.C.R), ready)
		if hit.w < best.w:
			best = hit
			blocker = m
			control = ready
	if blocker == null:
		return false
	var at := start + travel * best.w
	if absf(at.x) > s.HW + float(s.C.R) or absf(at.z) > s.HL + float(s.C.R):
		return false
	var normal := Vector3(best.x, best.y, best.z)
	var relative := s.bv - blocker.v
	s.bp = at
	if s.shot.is_empty() and control > 0.30 and relative.length() < 11.5 + control * 6.0 - s.rain * 2.0 and at.y < 1.38:
		s._take(blocker)
		return true
	var previous := s.shot
	var shooter := s.last
	if previous.has("read"):
		# Se o defensor está atrás do goleiro, as luvas têm a primeira
		# chance. Só avança o relógio até o contato resolvido neste passo.
		var elapsed := dt * best.w
		previous.t += elapsed
		if s._keeper_contact(start, elapsed):
			s._save()
			return true
	s.bv = rebound(s.bv, blocker.v, normal, control, s.rain)
	s.bspin = (s.bspin * 0.26 + normal.cross(relative) * (0.45 / float(s.C.R))).limit_length(82.0)
	s.bp += normal * 0.003
	s.bp.y = maxf(s.bp.y, float(s.C.R))
	s.last = blocker
	s.lock = 0.20
	s.flutua = {}
	s.rcv = null
	s.shot = {}
	s.path_t = 0.0
	blocker.contact(-normal * minf(2.0, absf(relative.dot(normal)) * 0.075), clampf(at.y / 1.65, 0.15, 1.0), 0.24)
	s._stat("desvios", int(blocker.data.s))
	Sfx.em("quique", at, 0.65, 0.88)
	if not previous.is_empty():
		s._read_deflection(int(blocker.data.s), previous, shooter)
		if blocker.data.s == 0:
			s.hud.pop("BLOQUEIO!", Hud.TEAL)
	return true
