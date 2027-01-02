extends RefCounted
## Cabelo comprido solto da luta 3D, mecha por mecha, pelas medidas do barbeiro (`HairShape.barber`).
## Cada mecha nasce no couro, corre por cima do crânio do próprio atleta para o lado da risca, cai com o peso dela e
## descansa no ombro: umas vêm para a frente, outras vão para as costas. A onda é da mecha inteira e cresce até a ponta; o
## cacho miúdo está desenhado na folha `mechas.png` (tools/corpo3d/assar_mechas.py). Contas em dm, a partir do meio do crânio.
const SHEET := "res://assets/corpo3d/mechas.png"
const SHEET_PC := "imagem/mechas.png"
const SHEET_LEN := 4.0
const WHORL := Vector3(-0.40, 0.86, 0.0)

## Tronco em volta do pescoço: altura (dm abaixo do meio do crânio), passo e meia largura da grade.
const DRAPE_TOP := -1.20
const DRAPE_STEP := 0.15
const DRAPE_ROWS := 26
const DRAPE_Z := 0.2
const DRAPE_COLS := 25

static var _trunk := PackedInt32Array()
static var _kept := {}
static var _lock := Mutex.new()


static func sheet() -> Texture2D:
	return PcAssets.take(SHEET_PC, SHEET)


## Frente e costas do tronco deste atleta em cada altura e largura, para a mecha descansar em cima dele.
static func drape(d: HumanData, p: PackedVector3Array, centre: Vector3, unit: float) -> Dictionary:
	_lock.lock()
	if _trunk.is_empty():
		var seen := {}
		for q in d.tris["body"]:
			var v: int = d.rpos[q]
			if seen.has(v):
				continue
			seen[v] = true
			var a := d.pos[v]
			if a.y > 2.3 and a.y < 6.4 and absf(a.z) < 2.3:
				_trunk.append(v)
	_lock.unlock()
	var n := DRAPE_ROWS * DRAPE_COLS
	var fore := PackedFloat32Array()
	var rear := PackedFloat32Array()
	fore.resize(n)
	rear.resize(n)
	fore.fill(-9.0)
	rear.fill(9.0)
	for v in _trunk:
		var q := (p[v] - centre) / unit
		var j := roundi((DRAPE_TOP - q.y) / DRAPE_STEP)
		var i := roundi(q.z / DRAPE_Z) + DRAPE_COLS / 2
		for dj in range(-1, 2):
			for di in range(-1, 2):
				if i + di < 0 or i + di >= DRAPE_COLS or j + dj < 0 or j + dj >= DRAPE_ROWS:
					continue
				var at := (j + dj) * DRAPE_COLS + i + di
				fore[at] = maxf(fore[at], q.x)
				rear[at] = minf(rear[at], q.x)
	# Média com os vizinhos da mesma altura: sem degrau de uma coluna para a outra.
	for g: PackedFloat32Array in [fore, rear]:
		var was := g.duplicate()
		for j in DRAPE_ROWS:
			for i in range(1, DRAPE_COLS - 1):
				var at := j * DRAPE_COLS + i
				if absf(was[at]) < 8.0 and absf(was[at - 1]) < 8.0 and absf(was[at + 1]) < 8.0:
					g[at] = was[at] * 0.5 + (was[at - 1] + was[at + 1]) * 0.25
	return {"frente": fore, "costas": rear}


static func _wall(g: PackedFloat32Array, y: float, z: float) -> float:
	var b := (DRAPE_TOP - y) / DRAPE_STEP
	var a := z / DRAPE_Z + DRAPE_COLS / 2
	if b < 0.0 or b >= DRAPE_ROWS - 1.001 or a < 0.0 or a >= DRAPE_COLS - 1.001:
		return 9.0
	var j := int(b)
	var i := int(a)
	var at := j * DRAPE_COLS + i
	if absf(g[at]) > 8.0 or absf(g[at + 1]) > 8.0 or absf(g[at + DRAPE_COLS]) > 8.0 or absf(g[at + DRAPE_COLS + 1]) > 8.0:
		return 9.0
	return lerpf(lerpf(g[at], g[at + 1], a - i), lerpf(g[at + DRAPE_COLS], g[at + DRAPE_COLS + 1], a - i), b - j)


## Onde o cabelo começa em volta da cabeça. Na testa vale a linha da própria pessoa (`line`, em dm do molde): a raiz pintada no
## couro acaba ali, e a mecha tem de nascer junto com ela.
static func _edge(az: float, line: float) -> float:
	var a := absf(az)
	var old := HumanLocks._hairline(az) - 0.11 * smoothstep(1.9, 1.2, a) - 0.05 * smoothstep(0.5, 0.9, a) * smoothstep(1.5, 1.1, a)
	return lerpf(asin(clampf((line - 7.53) / 0.97, 0.35, 0.80)), old, smoothstep(0.35, 0.95, a))


## De que lado da testa o rosto fica livre: largura mínima (dm) da mecha da frente naquela altura.
static func _face(y: float) -> float:
	if y > 0.15:
		return lerpf(0.64, 0.30, clampf((y - 0.15) / 0.45, 0.0, 1.0))
	if y > -0.45:
		return lerpf(0.71, 0.64, (y + 0.45) / 0.60)
	return lerpf(0.50, 0.71, clampf((y + 1.60) / 1.15, 0.0, 1.0))


## Põe as mechas em `to` (as listas de `HumanLocks`). `level`: 0 leve, 1 normal, 2 ultra.
static func grow(to: HumanLocks, solto: Dictionary, seed_v: int, level: int) -> void:
	var cut: Dictionary = solto.corte
	var cask: Dictionary = solto.casco
	var key := hash([cut, seed_v, level, cask.grade, cask.un])
	_lock.lock()
	var ready: Array = _kept.get(key, [])
	_lock.unlock()
	if ready.is_empty():
		_grow(to, cut, cask, solto.get("tronco", {}), seed_v, level)
		_lock.lock()
		if _kept.size() > 6:
			_kept.erase(_kept.keys()[0])
		_kept[key] = to.taken()
		_lock.unlock()
	else:
		to.give(ready)


static func _grow(to: HumanLocks, cut: Dictionary, cask: Dictionary, trunk: Dictionary, seed_v: int, level: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var un: float = cask.un
	var centre: Vector3 = cask.centro
	var ring := float(cut.onda)
	var curls := ring > 0.0 and ring <= 25.0
	var full := clampf(float(cut.volume) / 3.0, 0.7, 1.6)
	var count := int([92, 205, 330][level] * (1.12 if curls else 1.0))
	var rows := int([13, 21, 28][level])
	var half := float([0.150, 0.108, 0.086][level]) * (1.55 if curls else 1.0)
	var from := float(cut.de)
	var parting := clampf(float(cut.risca), -0.4, 0.4)
	var tucked := bool(cut.orelha)
	var loose := float(cut.solta)
	# Black power: cada mecha crespa fica em pé, para fora do couro, e quase não cai.
	var puff := float(cut.get("arma", 0.0)) > 0.5
	if puff:
		count = int(count * 1.5)
		rows = maxi(7, rows / 2)
	var vol := float(cut.volume) * 0.1
	var vol_side := float(cut.volume_lado) * 0.1
	var pitch := 0.62 if curls else (ring * 0.034 if ring > 0.0 else 1.9)
	var amp := 0.050 if curls else (ring * 0.0027 if ring > 0.0 else 0.020)
	# A mecha vizinha ondula junto: a onda é do tufo, não do fio.
	var waves := PackedFloat32Array()
	for i in 64:
		waves.append(rng.randf() * TAU)
	var low_sin := sin(-0.36)
	var line_y := float(cut.get("testa", 8.02))
	# Risca arrumada: as raízes encostam nela e a mecha já nasce por cima do couro, que ali aparecia como uma mancha.
	var neat := cut.has("alto")
	var tight := 0.35 if neat else 1.0
	var clear := 0.045 if neat else 0.0
	var placed := 0
	var k := 0
	while placed < count and k < count * 6:
		k += 1
		var on_part := (k % 5 == 0 or (k % 5 == 3 and cut.has("alto"))) and from <= 0.0
		var on_line := k % 5 == 2 and from <= 0.0
		var az: float
		var el: float
		if on_line:
			# A beira da testa e da têmpora: são estas que emolduram o rosto.
			az = lerpf(-1.55, 1.55, fposmod(0.5 + k * 0.5698403, 1.0))
			el = _edge(az, line_y) + 0.13 * rng.randf()
		elif on_part:
			# A risca é o que se vê de cima e de frente: mais raízes ao longo dela.
			var t := rng.randf()
			var x := lerpf(float(cut.get("alto", 0.74)), -0.45, t)
			var z := sin(parting * 1.6) * smoothstep(-0.5, 0.6, x) * 0.8 + rng.randf_range(-0.10, 0.10) * tight
			az = atan2(z, x)
			el = acos(clampf(Vector2(x, z).length() / 0.98, 0.0, 1.0))
		else:
			el = asin(lerpf(low_sin, 0.995, fposmod(0.5 + k * 0.7548777, 1.0)))
			az = wrapf((fposmod(0.5 + k * 0.5698403, 1.0) + rng.randf() * 0.02) * TAU, -PI, PI)
		if el < _edge(az, line_y) or absf(az) < from:
			continue
		placed += 1
		var luck := rng.randf()
		var out := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
		var q := out * (HumanPortrait.cask_at(cask, az, el) / un + 0.005 + clear)
		var line := sin(parting * 1.6) * smoothstep(-0.5, 0.6, q.x) * 0.8
		var side := 1.0 if q.z >= line else -1.0
		var rank := clampf((sin(el) - low_sin) / (1.0 - low_sin), 0.0, 1.0)
		# As de cima passam por fora das de baixo.
		var over := clampf(0.10 + 0.72 * rank + 0.28 * (luck - 0.35), 0.06, 1.0)
		var behind := smoothstep(0.20, -0.30, q.x)
		var away := q - WHORL
		away = (away - out * away.dot(out)).normalized()
		var across := Vector3(-0.06, 0.0, side)
		if absf(az) > 0.75 and el < 0.55:
			# Têmpora: nasce para trás e cai por cima da orelha.
			across = Vector3(-0.10, -0.60, 0.45 * side)
		var way := across.lerp(away, behind).normalized()
		if cut.franja == "cheia" and absf(az) < 0.85 and el > 0.5:
			way = Vector3(1.0, 0.0, 0.25 * signf(q.z) + 0.3 * (luck - 0.5))
		elif cut.franja == "lateral" and absf(az) < 0.95 and el > 0.5:
			way = Vector3(0.75, 0.0, 0.9)
		if q.distance_to(WHORL) < 0.30:
			# No redemoinho não há direção: dali o cabelo vai para trás e para o lado.
			way = Vector3(-0.7, 0.0, 0.55 * side)
		way = (way + out * lerpf(0.42, 0.12, rank)).normalized()
		var crown := 0.0
		if puff:
			# Sobe até a copa e deita nela: é o que deixa o contorno redondo, e não espetado.
			way = out.cross(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5)).normalized()
			crown = vol * (0.45 + 0.55 * sqrt(rng.randf())) * lerpf(0.55, 1.0, smoothstep(-0.55, 0.25, el)) * lerpf(1.0, 0.72, smoothstep(0.55, 0.95, q.x))
		# Comprimento de verdade, da raiz à ponta. Camada: a de cima é mais curta.
		var a0 := absf(az)
		var long := lerpf(lerpf(float(cut.frente), float(cut.lado), smoothstep(0.55, 1.10, a0)), float(cut.nuca), smoothstep(1.75, 2.45, a0)) * 0.1
		long *= 1.0 - 0.22 * clampf(float(cut.camadas), 0.0, 1.4) * rank * (0.5 + luck)
		long *= 1.0 + rng.randf_range(-0.10, 0.06) * (0.5 + loose)
		var bangs: bool = cut.franja in ["cheia", "lateral"] and absf(az) < 0.85 and el > 0.5
		if bangs:
			long = float(cut.frente) * 0.1 * rng.randf_range(0.92, 1.05)
		var wisp := rng.randf()
		var fore := INF
		var path := PackedVector3Array([q])
		var run := 0.0
		for j in range(1, rows):
			# Passo curto no crânio, comprido onde ela só cai.
			var v := float(j) / (rows - 1)
			var next := long * (0.72 * v + 0.28 * v * v)
			var ds := next - run
			run = next
			# Solto do crânio o fio não guarda o embalo: pende a prumo em um ou dois centímetros.
			var sag := (0.34 + 1.9 * smoothstep(0.35, -0.15, q.y)) * ds / 0.2
			if puff:
				var tip := (out + way * 0.62 * v * v).normalized()
				q = tip * (HumanPortrait.cask_at(cask, atan2(tip.z, tip.x), maxf(asin(tip.y), -0.42)) / un + crown * sin(minf(1.0, v * 1.5) * PI * 0.5))
				path.append(q)
				continue
			way = (way + Vector3.DOWN * sag).normalized()
			var was := q
			q += way * ds
			var far := maxf(q.length(), 0.01)
			var e := asin(clampf(q.y / far, -1.0, 1.0))
			var a := atan2(q.z, q.x)
			if q.y > -0.95:
				var room := lerpf(vol_side, vol * lerpf(1.0, 0.62, smoothstep(0.9, 1.4, e)), smoothstep(0.10, 1.0, e)) * over * smoothstep(0.0, lerpf(0.5, 1.15, rank), run)
				# Na testa o volume é menor: a mecha sai rente e abre para o lado.
				room *= lerpf(1.0, 0.55, smoothstep(0.35, 0.75, q.x) * smoothstep(1.2, 0.5, e))
				var ear := 0.17 * smoothstep(1.18, 1.48, absf(a)) * smoothstep(2.25, 1.95, absf(a)) * smoothstep(0.62, 0.10, e) * smoothstep(-1.0, -0.75, e)
				if tucked and absf(a) > 0.75 and absf(a) < 1.9 and e < 0.35:
					# Passa por trás da orelha.
					a = move_toward(a, 2.0 * side, ds * 2.2)
					ear = 0.0
				var wall := HumanPortrait.cask_at(cask, a, maxf(e, -0.42)) / un + maxf(0.022 + 0.03 * luck, room) + ear + clear
				if e < -0.42:
					# Abaixo da orelha o crânio fecha e a mecha já está solta: ela desce a prumo, no volume da lateral.
					wall = minf(wall, far + 0.02)
				if far < wall or (e > 0.25 and far > wall + 0.03):
					q *= (wall if far < wall else lerpf(far, wall, 0.5)) / far
				if tucked and absf(a) > 0.75 and absf(a) < 1.95 and e < 0.35:
					var flat := Vector2(q.x, q.z).length()
					q.x = cos(a) * flat
					q.z = sin(a) * flat
			if q.x > 0.18 and not bangs:
				# O rosto fica à mostra: quem nasce na testa abre para o lado antes de descer.
				var free := _face(q.y) + 0.10 * wisp * smoothstep(0.2, -0.4, q.y)
				if absf(q.z) < free and q.y > -1.75:
					q.z = move_toward(q.z, side * free, maxf(ds * 0.95, 0.06))
			if q.y < -0.95 and not trunk.is_empty():
				if fore == INF:
					# A mecha da frente da orelha vem para o peito, as outras vão para as costas.
					fore = 1.0 if absf(atan2(q.z, q.x + 0.10)) < 1.48 + 0.34 * (wisp - 0.5) else -1.0
				var chest := _wall(trunk.frente, q.y, q.z)
				var spine := _wall(trunk.costas, q.y, q.z)
				var gap := 0.035 + 0.10 * over * full
				if chest < 8.0 and spine < 8.0:
					if fore > 0.0 and q.x < chest + gap:
						q.x = move_toward(q.x, chest + gap, maxf(ds * 1.6, 0.16))
					elif fore < 0.0 and q.x > spine - gap:
						q.x = move_toward(q.x, spine - gap, maxf(ds * 1.6, 0.16))
			way = (q - was).normalized() if q.distance_squared_to(was) > 1e-8 else way
			path.append(q)
		# Onda do tufo, com a fase de quem cai ao lado.
		var end := path[rows - 1]
		var mid := path[int(rows * 0.45)]
		var turn := fposmod(atan2(mid.z, mid.x) / TAU, 1.0) * 17.0
		var tuft := int(turn) + (23 if over > 0.55 else 0)
		var phase := lerpf(waves[tuft], waves[tuft + 1], smoothstep(0.25, 0.75, turn - floorf(turn))) + (luck - 0.5) * (1.6 if curls else 0.45)
		var size := amp * rng.randf_range(0.75, 1.2)
		var column := 0
		if curls:
			column = (4 if ring > 20.0 else (5 if ring > 12.0 else 6)) if wisp < 0.86 else 7
		else:
			column = 0 if wisp < 0.42 else (1 if wisp < 0.80 else 2)
		var spine_at := Vector3(-0.08, 0.0, 0.0)
		var shaped := []
		var outs := []
		run = 0.0
		for j in rows:
			if j > 0:
				run += path[j].distance_to(path[j - 1])
			var at := path[j]
			var along := (path[mini(rows - 1, j + 1)] - path[maxi(0, j - 1)]).normalized()
			var face := at - Vector3(spine_at.x, minf(at.y, 0.0), 0.0)
			face = (face - along * face.dot(along))
			face = face.normalized() if face.length_squared() > 1e-6 else Vector3.UP
			var sidew := along.cross(face)
			var th := phase + TAU * run / pitch
			var grown := smoothstep(0.35, 1.5, run) * (0.62 + 0.38 * run / long)
			at += (sidew * cos(th) + face * (0.55 * sin(th) + 0.25)) * size * grown
			if curls:
				# O cacho arma: longe do couro cada mecha vai para um canto.
				at += (sidew * (luck - 0.5) * 0.34 + face * (wisp - 0.3) * 0.26) * smoothstep(0.3, 1.6, run) * (0.25 if puff else 1.0)
			shaped.append(centre + at * un)
			outs.append(face.rotated(along, (0.42 if curls else 0.26) * sin(th + 0.8) * grown + (luck - 0.5) * 0.4))
		var wide := half * (1.9 if puff else 1.0) * rng.randf_range(0.80, 1.18) * (0.78 if bangs else 1.0)
		var depth := clampf(0.42 + 0.60 * over, 0.45, 1.0)
		to.lay(shaped, outs, wide * un, (column + 0.04 + 0.92 * rng.randf()) / 8.0, depth, long, SHEET_LEN, level == 0)
		# Fios que escapam da mecha desfazem a beira do cabelo.
		if level > 0 and not bangs and rank > 0.35 and rng.randf() < (0.16 if level == 1 else 0.30):
			for j in rows:
				var v := float(j) / (rows - 1)
				shaped[j] += (outs[j] as Vector3) * un * sin(PI * minf(1.0, v * 1.2)) * lerpf(0.03, 0.13, luck)
			to.lay(shaped, outs, 0.085 * un, ((7 if curls else 3) + 0.04 + 0.92 * rng.randf()) / 8.0, 1.0, long, SHEET_LEN, true)
