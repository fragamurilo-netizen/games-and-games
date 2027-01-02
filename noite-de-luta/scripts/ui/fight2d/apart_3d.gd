extends RefCounted
## Nenhum corpo atravessa o outro. Depois que os dois atletas já têm a pose do quadro, este passo olha o
## volume de verdade de cada um (medido na malha do próprio atleta) e separa o que se cruzou: primeiro
## os troncos, depois braços e pernas, que dobram pela junta sem mudar de comprimento.
## Só mexe na pose mostrada. No corpo a corpo a correção tem uma velocidade máxima, para a perna que
## precisa contornar o outro corpo não pular de um lado para o outro; em pé ela é exata a cada quadro.

const PASSES := 5
## De quantas em quantas passadas a lista do que está perto é refeita, e a folga dela em U.
const SCAN := 4
const NEAR := 0.45
## Quanto a carne cede num contato, em U (menos de 1 cm).
const PRESS := 0.035
## Quanto o tronco pode sair do lugar num quadro, em U.
const TRUNK_ROOM := 1.1
## Velocidade máxima da correção no corpo a corpo, em U por segundo.
const EASE := 22.0
## Aceleração máxima do tronco que se afasta do outro, em U/s².
const HEAVE := 120.0
const HEAVE_DEEP := 1400.0
## A mesma, com os dois na lona: ali a separação só arruma o encaixe e não pode aparecer como tranco.
const SETTLE := 70.0
const ANKLE := 0.95
## Quanto a canela pode passar para a frente da linha da coxa (seno do ângulo): o joelho quase não estica além de reto.
const KNEE_OVER := 0.06
## Altura mínima de cada junta sobre a lona, em U: a correção nunca empurra o corpo para baixo do chão.
const FLOOR := [0.0, 0.20, 0.15, 0.0, 0.20, 0.15, 0.0, 0.28, 0.36, 0.12, 0.0, 0.28, 0.36, 0.12]

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Strike := preload("res://scripts/ui/fight2d/strike_contact_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/limb_flow_3d.gd")
const Biomech := preload("res://scripts/ui/fight2d/biomech_3d.gd")
const Joints := preload("res://scripts/ui/fight2d/joints_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Hide := preload("res://scripts/ui/fight2d/hide_3d.gd")
## A junta do corpo solto que corresponde a cada junta daqui.
const WHERE := [3, 5, 7, 4, 6, 8, 9, 11, 13, 15, 10, 12, 14, 16]
const ROOTS := [0, 3, 6, 10]
## Amostras ao longo de cada osso: [osso, posição].
const ARM_MARKS := [[0, 0.32], [0, 0.65], [0, 1.0], [1, 0.45], [1, 0.85], [2, 1.0], [2, 2.0]]
const LEG_MARKS := [[0, 0.40], [0, 0.72], [0, 1.0], [1, 0.33], [1, 0.66], [1, 0.95], [2, 0.0], [2, 0.5], [2, 1.0], [2, 1.38]]


## Volume de um atleta em repouso: tronco e cabeça em elipsoides, membros em raios por osso.
class Volumes:
	extends RefCounted
	## [osso, centro no molde, semieixos]
	var blobs: Array[Array] = []
	## Por membro (braço, perna): raio em cada marca.
	var arm := PackedFloat32Array()
	var leg := PackedFloat32Array()
	## Do punho ao meio da mão, e do tornozelo à sola.
	var palm := 0.3
	var span := 4.0
	## A pele de cada parte, para o golpe parar nela.
	var hide: Hide

	func _init(body: Human3D) -> void:
		var d := HumanData.get_one()
		var trunk := {}
		var limb := {}
		var seen := {}
		for key: String in ["body", "head"]:
			var range_v: Array = d.info.parts[key]
			for i in range(int(range_v[0]), int(range_v[1]), 2):
				var q := d.rpos[i]
				if seen.has(q):
					continue
				seen[q] = true
				var best := q * 4
				for k in 4:
					if d.weights[q * 4 + k] > d.weights[best]:
						best = q * 4 + k
				var bone := d.bones[best]
				var at := body.shape_pos[q]
				if bone in [Body3D.B_PELVIS, Human3D.B_WAIST, Human3D.B_SPINE, Body3D.B_CHEST, Body3D.B_HEAD]:
					if not trunk.has(bone):
						trunk[bone] = PackedVector3Array()
					trunk[bone].append(at)
				elif bone == Body3D.side_bone(0, Body3D.P_UARM) or bone == Human3D.B_UTW or bone == Body3D.side_bone(0, Body3D.P_FARM) or bone == Human3D.B_FTW \
						or bone == Human3D.B_HAND or bone >= Human3D.B_FING and bone < Human3D.B_FING + 15 or bone == Body3D.side_bone(0, Body3D.P_THIGH) \
						or bone == Body3D.side_bone(0, Body3D.P_SHIN) or bone == Body3D.side_bone(0, Body3D.P_FOOT) or bone == Human3D.B_BALL:
					var part := 2
					if bone == Body3D.side_bone(0, Body3D.P_UARM) or bone == Human3D.B_UTW:
						part = 0
					elif bone == Body3D.side_bone(0, Body3D.P_FARM) or bone == Human3D.B_FTW:
						part = 1
					elif bone == Body3D.side_bone(0, Body3D.P_THIGH):
						part = 10
					elif bone == Body3D.side_bone(0, Body3D.P_SHIN):
						part = 11
					elif bone == Body3D.side_bone(0, Body3D.P_FOOT) or bone == Human3D.B_BALL:
						part = 12
					if not limb.has(part):
						limb[part] = PackedVector3Array()
					limb[part].append(at)
		var skin := trunk.duplicate()
		skin[Body3D.side_bone(0, Body3D.P_UARM)] = limb.get(0, PackedVector3Array())
		skin[Body3D.side_bone(0, Body3D.P_FARM)] = limb.get(1, PackedVector3Array())
		skin[Body3D.side_bone(0, Body3D.P_THIGH)] = limb.get(10, PackedVector3Array())
		skin[Body3D.side_bone(0, Body3D.P_SHIN)] = limb.get(11, PackedVector3Array())
		# As costelas de baixo dobram com as costas e com o peito: valem nos dois.
		if trunk.has(Body3D.B_CHEST) and trunk.has(Human3D.B_SPINE):
			skin[Body3D.B_CHEST] = (trunk[Body3D.B_CHEST] as PackedVector3Array) + (trunk[Human3D.B_SPINE] as PackedVector3Array)
		hide = Hide.new(body, skin)
		for bone: int in trunk:
			if bone != Body3D.B_CHEST:
				_fit(bone, trunk[bone])
				continue
			# A caixa torácica é larga até embaixo: uma peça para o peito e outra para as costelas.
			var middle := Vector3.ZERO
			for p: Vector3 in trunk[bone]:
				middle += p
			middle /= (trunk[bone] as PackedVector3Array).size()
			var top := PackedVector3Array()
			var ribs := PackedVector3Array()
			for p: Vector3 in trunk[bone]:
				if p.y > middle.y - 0.15:
					top.append(p)
				if p.y < middle.y + 0.15:
					ribs.append(p)
			_fit(bone, top)
			_fit(bone, ribs)
		var j := body.joint_pos
		var wrist: Vector3 = j["l-hand"]
		var knuckle: Vector3 = j["l-finger-3-1"]
		palm = wrist.distance_to(knuckle) * 0.75
		var arms := [[j["l-shoulder"], j["l-elbow"]], [j["l-elbow"], wrist], [wrist, wrist + wrist.direction_to(knuckle) * palm]]
		var toe: Vector3 = j["l-foot-1"]
		var ankle: Vector3 = j["l-ankle"]
		var legs := [[j["l-upper-leg"], j["l-knee"]], [j["l-knee"], ankle], [Vector3(ankle.x, body.sole, ankle.z), Vector3(toe.x, body.sole, toe.z)]]
		for mark: Array in ARM_MARKS:
			arm.append(_girth(limb.get(mark[0], PackedVector3Array()), arms[mark[0]], mark[1]))
		for mark: Array in LEG_MARKS:
			leg.append(_girth(limb.get(10 + mark[0], PackedVector3Array()), legs[mark[0]], mark[1]))

	## Raio da carne em volta do osso, na altura `k`.
	func _girth(points: PackedVector3Array, line: Array, k: float) -> float:
		k = minf(k, 1.0)
		var a: Vector3 = line[0]
		var axis: Vector3 = (line[1] as Vector3) - a
		var l := axis.length()
		axis /= l
		var found := PackedFloat32Array()
		for p in points:
			var along := (p - a).dot(axis)
			if absf(along - k * l) < 0.14 * l:
				found.append((p - a - axis * along).length())
		if found.is_empty():
			return 0.15
		found.sort()
		return found[int(found.size() * 0.65)]

	func _fit(bone: int, points: PackedVector3Array) -> void:
		var axes: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
		for p in points:
			for n in 3:
				axes[n].append(p[n])
		var low := Vector3.ZERO
		var high := Vector3.ZERO
		for n in 3:
			axes[n].sort()
			low[n] = axes[n][int(axes[n].size() * 0.02)]
			high[n] = axes[n][int(axes[n].size() * 0.98) - 1]
		var mid := (low + high) * 0.5
		var semi := (high - low) * 0.5
		if bone == Body3D.B_HEAD:
			blobs.append([bone, mid, semi * Vector3(1.0, 1.05, 1.0)])
			return
		# O tronco é um cilindro achatado: cada fatia avança um pouco sobre a vizinha.
		blobs.append([bone, mid, semi * Vector3(1.04, 1.45, 1.04)])


static func volumes_of(f: Dictionary) -> Volumes:
	var body: Human3D = f.body
	if f.get("volumes_of") != body:
		f.volumes_of = body
		f.volumes = Volumes.new(body)
	return f.volumes


## Um atleta dentro da conta: juntas no mundo e os elipsoides do tronco já na pose.
class Fighter3:
	extends RefCounted
	var f: Dictionary
	var body: Human3D
	var vol: Volumes
	var to_world: Transform3D
	var u := 1.0
	## 0 a 2 braço esquerdo, 3 a 5 direito, 6 a 9 perna esquerda, 10 a 13 direita.
	var at := PackedVector3Array()
	var was := PackedVector3Array()
	var give := PackedFloat32Array()
	var low := PackedFloat32Array()
	var lengths := PackedFloat32Array()
	var frames: Array[Transform3D] = []
	var backs: Array[Transform3D] = []
	## Rumo de cada mão a partir do punho, com o tanto que os dedos abertos alcançam.
	var hands: Array[Vector3] = []
	var open := PackedFloat32Array()
	## O que está perto o bastante para se tocar, refeito a cada poucas passadas: [membro, marca, elipsoides].
	var close: Array[Array] = []
	var shift := Vector3.ZERO
	var core := Vector3.ZERO
	var moved := false
	## Deitado na lona, com o outro por cima.
	var lies := false
	## Distância do centro até a tela, zero sem grade: junto dela o joelho não estica a perna.
	var wall := 0.0
	## A perna do chute gravado vem com o corpo atrás: diante de um braço, é ele que sai da frente ou fica prensado.
	var ram := Vector2(-1, 0)
	## Os braços que essa perna empurrou neste quadro, em bits: quem é atropelado não escolhe a própria aceleração.
	var shoved := 0

	func _init(fig: Dictionary, volumes: Volumes) -> void:
		f = fig
		body = f.body
		vol = volumes
		u = float(f.joints.U)
		ram = f.get("ram", Vector2(-1, 0))
		to_world = (f.root as Node3D).transform
		for s in 2:
			var up: Array = body._limb[Body3D.side_bone(s, Body3D.P_UARM)]
			var low: Array = body._limb[Body3D.side_bone(s, Body3D.P_FARM)]
			at.append_array([to_world * (up[0] as Vector3), to_world * (up[1] as Vector3), to_world * (low[1] as Vector3)])
		for s in 2:
			var up: Array = body._limb[Body3D.side_bone(s, Body3D.P_THIGH)]
			var foot: Array = body._limb[Body3D.side_bone(s, Body3D.P_FOOT)]
			at.append_array([to_world * (up[0] as Vector3), to_world * (up[1] as Vector3), to_world * (foot[0] as Vector3), to_world * (foot[1] as Vector3)])
			hands.append(to_world.basis * (body._world[Human3D.B_HAND + s] as Transform3D).basis.y.normalized())
			open.append(lerpf(1.25, 2.1, clampf(float(body._hand[s][1]) * 1.6, 0.0, 1.0)))
		was = at.duplicate()
		for n in at.size():
			# Junta que a pose do lance já põe mais perto da lona continua onde estava.
			# Perna no ar pode descer até a carne encostar; a que está de apoio não afunda.
			var rest: bool = was[n].y < (FLOOR[n] + 0.12) * u
			if n in [7, 11]:
				# Joelho só é apoio com o quadril em cima dele; de costas no chão ele está solto.
				rest = rest and was[n - 1].y > was[n].y + 0.55 * u
			low.append(minf(was[n].y, FLOOR[n] * u if rest else 0.12 * u))
		give.resize(at.size())
		for n in at.size():
			give[n] = 1.0
		for n in [0, 3, 6, 10]:
			give[n] = 0.0
		for n in [8, 9, 12, 13]:
			# O pé que está com o peso na lona quase não sai do lugar.
			give[n] = lerpf(0.12, 1.0, smoothstep(0.10, 0.60, at[n].y / u))
		# O soco já chega na pele do alvo pela conta dele: a mão que bate não sai do caminho, quem cede é o braço do outro.
		var motion: RefCounted = f.get("motion")
		if motion != null and motion.part == "a":
			var fist := 0 if (motion.strike_side == "n") == (body.rig.dir > 0.0) else 3
			var firm := maxf(smoothstep(0.0, 0.25, maxf(motion.travel, motion.contact)), float(f.get("firm", 0.0)))
			give[fist + 1] = 1.0 - firm
			give[fist + 2] = 1.0 - firm
		lengths.resize(at.size())
		for n in at.size() - 1:
			lengths[n] = at[n].distance_to(at[n + 1])
		for blob: Array in vol.blobs:
			var t: Transform3D = to_world * body.block(blob[0])
			var semi: Vector3 = blob[2]
			frames.append(t * Transform3D(Basis.from_scale(semi), blob[1]))
			backs.append(frames[-1].affine_inverse())
			core += frames[-1].origin
		core /= vol.blobs.size()
		lies = bool(f.get("lands", false)) and core.y < 1.0 * u

	func carry(by: Vector3) -> void:
		var to := (shift + by).limit_length(TRUNK_ROOM * u)
		if lies:
			to.y = maxf(to.y, 0.0)
		var left := to - shift
		if left.length_squared() < 0.00000001:
			return
		shift += left
		moved = true
		core += left
		for n in frames.size():
			frames[n].origin += left
			backs[n].origin -= backs[n].basis * left
		for n in at.size():
			# Os pés apoiados ficam; o resto vai com o tronco.
			at[n] += left * (1.0 if n < 6 or n in [6, 7, 10, 11] else give[n])


## `figs` são os dois atletas já com a pose do quadro. `amount` some quando a pose do chão assume.
## `trunk` diz se os troncos também podem se afastar (clinch e queda) ou só braços e pernas.
## `dt` e `tick` servem só para a correção não mudar depressa demais.
## `fence` é a distância do centro até a tela e o número de painéis; zero sem grade.
static func solve(figs: Array, amount: float, trunk: bool, dt: float, tick: int, fence := Vector2.ZERO) -> int:
	var owed := false
	var saved := []
	for f: Dictionary in figs:
		saved.append(f.get("parted") if int(f.get("parted_tick", -2)) == tick - 1 else null)
		f.erase("parted")
		var last: Dictionary = f.get("parting", {})
		if not last.is_empty() and int(last.tick) != tick - 1:
			f.erase("parting")
		owed = owed or f.has("parting")
	if amount <= 0.0 and not owed:
		return 0
	var hips := []
	for f: Dictionary in figs:
		hips.append((f.root as Node3D).transform * ((f.body as Human3D)._world[Body3D.B_PELVIS] as Transform3D).origin)
	var near: Vector3 = (hips[0] as Vector3) - (hips[1] as Vector3)
	if near.length() > 7.5 * maxf(float(figs[0].joints.U), float(figs[1].joints.U)) and not owed:
		return 0
	var pair: Array[Fighter3] = [Fighter3.new(figs[0], volumes_of(figs[0])), Fighter3.new(figs[1], volumes_of(figs[1]))]
	if fence.y > 0.0:
		for s in pair:
			s.wall = fence.x
	if not trunk:
		# Em pé a sola plantada não desliza: quem abre espaço é o resto da perna.
		for s in pair:
			for n in [8, 9, 12, 13]:
				s.give[n] = smoothstep(0.0, 1.0, (s.give[n] - 0.12) / 0.88)
	# Com a pose do chão inteira a conta não vale nada (`amount` zero): só a correção antiga ainda sai aos poucos.
	var works := amount > 0.0
	if trunk and works:
		for n in 3:
			if not _trunks(pair[0], pair[1]):
				break
	var touches := 0
	var warm := false
	if trunk and works:
		for i in 2:
			warm = _resume(pair[i]) or warm
	elif works and dt > 0.0 and dt < 0.10:
		var keep := exp(-dt / 0.041)
		# Uma canela pode passar de um lado para o outro do cotovelo
		# na pose de origem. Começar pela defesa já encostada à canela,
		# deixando o novo contato e o comprimento do braço decidirem o fim.
		for i in 2:
			var hit: Motion = pair[1 - i].f.get("motion")
			if saved[i] == null or hit == null or hit.part not in ["l", "k"] or hit.zone != "body":
				continue
			var was: PackedVector3Array = saved[i]
			if was.size() < 7:
				continue
			for n: int in [1, 2, 4, 5]:
				pair[i].at[n] += was[n + 1] * keep
			pair[i].moved = true
			_straight(pair[i])
	var links: Array[Vector4i] = []
	for n in (PASSES if works else 0):
		var found := 0
		if warm and n < PASSES - 3:
			for i in 2:
				_pull(pair[i])
		if trunk and n % 2 == 1:
			_trunks(pair[0], pair[1])
		for i in 2:
			if n % SCAN == 0:
				_scan(pair[i], pair[1 - i])
			found += _limbs(pair[i], pair[1 - i], trunk)
		if n % SCAN == 0:
			links = _links(pair[0], pair[1])
		found += _crossings(pair[0], pair[1], links, trunk)
		if found == 0 and not (warm and n < PASSES - 3):
			break
		touches += found
		for i in 2:
			if pair[i].moved:
				_bones(pair[i])
	if fence.y > 0.0:
		_keep_inside(pair, fence)
	for i in 2:
		_ease(pair[i], amount, trunk, dt, tick)
	for i in 2:
		if works and not trunk:
			_surface(pair[i], pair[1 - i])
		elif works and float(pair[i].f.get("wrap_hip", 0.0)) > 0.0:
			_grip(pair[i], pair[1 - i])
		# Na queda quem manda é o encosto dos dois corpos: o membro freado ficava dentro do peito do outro.
		if works and (not trunk or bool(pair[i].f.get("locked", false))):
			_flow(pair[i], trunk, dt, tick)
	if fence.y > 0.0 and trunk:
		_hold_inside(pair, fence)
	for i in 2:
		if pair[i].moved:
			_apply(pair[i])
			pair[i].f.parted_tick = tick
			touches += 1
	return touches


## Em uma entrada defendida, a bacia sai da linha depois que a mão já
## buscou a perna. Envolver a coxa por fora da bacia na posição final.
static func _grip(me: Fighter3, foe: Fighter3) -> void:
	var hip := foe.to_world * (foe.body._world[Body3D.B_PELVIS] as Transform3D).origin + foe.shift
	var pad := 0.43 * foe.u + 0.40 * me.u
	for i: int in [0, 3]:
		var wrist := me.at[i + 2]
		var gap := wrist.z - hip.z
		if absf(gap) >= pad or absf(gap) < 0.15 * me.u:
			continue
		# Medir o alcance no plano da entrada. A distância em profundidade
		# já entra na folga e não deve afastar o punho do alvo uma segunda vez.
		var along := Vector2(wrist.x - hip.x, wrist.y - hip.y).length()
		var near := 1.0 - smoothstep(0.95, 1.42, along / foe.u)
		var carry := minf(me.vol.palm, pad - absf(gap)) * near * float(me.f.wrap_hip)
		if carry < 0.001:
			continue
		var target := wrist + Vector3.BACK * signf(gap) * carry
		# Com o braço já estendido, ceder no avanço para ainda conseguir
		# contornar a coxa sem que a IK puxe a mão de volta para dentro.
		var reach := 0.998 * (me.lengths[i] + me.lengths[i + 1])
		var depth := target.z - me.at[i].z
		var room := sqrt(maxf(0.0, reach * reach - depth * depth))
		var plane := (target - me.at[i]).slide(Vector3.BACK).limit_length(room)
		target = me.at[i] + plane + Vector3.BACK * depth
		var joint := Motion.solve(me.at[i], me.at[i + 1], target, me.at[i + 1] - me.at[i].lerp(wrist, 0.5),
			me.lengths[i], me.lengths[i + 1], 0.16, 1.0)
		me.at[i + 1] = joint[0]
		me.at[i + 2] = joint[1]
		_record(me, i, 2)


## Mão, cotovelo e pé não mudam de velocidade num estalo. A correção vai na fita junto com as outras.
static func _flow(me: Fighter3, legs: bool, dt: float, tick: int) -> void:
	if not me.f.has("flow"):
		me.f.flow = {}
	var bits := Flow.step(me.f.flow, me.at, me.lengths, me.u, dt, tick, me.f.get("motion"), me.body.rig.dir, legs, me.shoved)
	for part in 4:
		if bits & (1 << part):
			_record(me, part * 3 if part < 2 else 6 + (part - 2) * 4, 2 if part < 2 else 3)


static func _record(me: Fighter3, i: int, count: int) -> void:
	me.moved = true
	var kept: PackedVector3Array = me.f.get("parted", PackedVector3Array())
	if kept.is_empty():
		kept.resize(me.at.size() + 1)
	for k in range(i + 1, i + 1 + count):
		kept[k + 1] = me.at[k] - me.was[k]
	me.f.parted = kept


## A inércia da guarda e a separação dos corpos mudam o alvo depois
## da primeira solução do golpe. Fechar somente a folga de contato,
## na normal da superfície que foi para a tela, e registrar na fita.
static func _surface(me: Fighter3, foe: Fighter3) -> void:
	var m: Motion = me.f.get("motion")
	if m == null or m.contact < 0.42 or not (m.landed or m.blocked):
		return
	var r: Rig2D = me.body.rig
	var kick := m.part == "l" and m.straight_kick and m.zone == "head" and m.landed
	if not kick and (m.part != "a" or m.zone not in ["head", "body"] or m.technique in ["jab_ombro", "jab_peito"]):
		return
	var side := 0 if (m.strike_side == "n") == (r.dir > 0.0) else 1
	var i := 6 + side * 4 if kick else side * 3
	var a := me.at[i]
	var b := me.at[i + 1]
	var c := me.at[i + 2]
	var pad := 0.0 if kick else Strike._padding(r, m.strike_side, me.u)
	var tip := c.lerp(me.at[i + 3], 0.72) if kick else c + b.direction_to(c) * pad
	var head := foe.to_world * (foe.body._world[Body3D.B_HEAD] as Transform3D).origin + foe.shift
	var target := head
	var radius := 0.422 * foe.u
	if kick:
		radius += 0.091 * me.u
	elif m.blocked:
		var guard: Rig2D = foe.body.rig
		var j := 0 if (guard.lead() == "n") == (guard.dir > 0.0) else 3
		var elbow := foe.at[j + 1]
		var wrist := foe.at[j + 2]
		var palm := wrist + elbow.direction_to(wrist) * (0.393 if r.boxing else 0.323) * foe.u
		target = Geometry3D.get_closest_point_to_segment(tip, elbow, palm)
		radius = (0.256 if m.zone == "head" else 0.217) * foe.u
		if r.boxing:
			radius += 0.045 * foe.u * (1.0 - smoothstep(0.0, 0.51, target.distance_to(palm) / foe.u))
	elif m.zone == "body":
		var neck := (foe.body._world[Body3D.B_CHEST] as Transform3D).origin
		var hip := (foe.body._world[Body3D.B_PELVIS] as Transform3D).origin
		target = foe.to_world * neck.lerp(hip, 0.45) + foe.shift
		radius = 0.536 * foe.u
	var gap := tip.distance_to(target) - radius
	# Fora de alcance, não atrair o adversário nem inventar uma extensão.
	if absf(gap) <= 0.016 * foe.u or absf(gap) > 0.31 * foe.u:
		return
	var load := smoothstep(0.42, 1.0, m.contact)
	var delta := tip.direction_to(target) * clampf(gap, -0.14 * me.u, 0.16 * me.u) * load
	var aim := (c if kick else tip) + delta
	var joint := Motion.solve(a, b, aim, b - a.lerp(c, 0.5), me.lengths[i], me.lengths[i + 1] + pad, 0.16, 1.0)
	var hinge: Vector3 = joint[0]
	var end := hinge + hinge.direction_to(joint[1]) * me.lengths[i + 1]
	# Se a junta já estava no limite, a correção não deve deslocar a
	# luva para mais longe. No chute, a ponta gira em torno do tornozelo.
	var foot := Vector3.ZERO
	var landed: Vector3 = joint[1]
	if kick:
		foot = end + end.direction_to(tip + delta) * me.lengths[i + 2]
		landed = end.lerp(foot, 0.72)
	if absf(landed.distance_to(target) - radius) >= absf(gap) or b.distance_to(hinge) > 0.28 * me.u:
		return
	me.at[i + 1] = hinge
	me.at[i + 2] = end
	if kick:
		me.at[i + 3] = foot
	_record(me, i, 3 if kick else 2)


## Separar os dois encostados na grade não empurra ninguém pela tela: o que passaria volta com os dois juntos.
## O que a pose do lance já encosta na tela continua como estava.
static func _keep_inside(pair: Array[Fighter3], fence: Vector2) -> void:
	if not pair[0].moved and not pair[1].moved:
		return
	var reach := fence.x - 3.0 * maxf(pair[0].u, pair[1].u)
	if maxf(pair[0].core.length(), pair[1].core.length()) < reach:
		return
	for k in int(fence.y):
		var angle := TAU * k / fence.y
		var n := Vector3(sin(angle), 0.0, cos(angle))
		if maxf(pair[0].core.dot(n), pair[1].core.dot(n)) < reach:
			continue
		var over := 0.0
		for s in pair:
			var spots: Array = s.f.get("spots", [])
			if spots.is_empty():
				continue
			var points: PackedVector3Array = spots[0]
			for j in 3:
				var skin := LooseBody.RADIUS[j] * s.u
				var plain := (s.to_world * points[j]).dot(n) + skin - fence.x
				over = maxf(over, plain + s.shift.dot(n) - maxf(0.0, plain))
			for j in s.at.size():
				var skin := LooseBody.RADIUS[WHERE[j]] * s.u
				var had := maxf(0.0, s.was[j].dot(n) + skin - fence.x)
				var now := s.at[j].dot(n) + (s.shift.dot(n) if j in ROOTS and s.at[j] == s.was[j] else 0.0)
				over = maxf(over, now + skin - fence.x - had)
		if over <= 0.0:
			continue
		for s in pair:
			s.shift -= n * over
			s.core -= n * over
			s.moved = true
			for j in s.at.size():
				s.at[j] -= n * over


## Agarrados na grade, nada dos dois passa da tela no quadro que vai ao ar: a dupla volta junta, sem soltar a pegada. Fica fora
## da conta que amacia a separação, porque o corpo já chega à tela na velocidade dele.
static func _hold_inside(pair: Array[Fighter3], fence: Vector2) -> void:
	var reach := fence.x - 4.0 * maxf(pair[0].u, pair[1].u)
	if maxf(pair[0].core.length(), pair[1].core.length()) < reach:
		return
	for k in int(fence.y):
		var angle := TAU * k / fence.y
		var n := Vector3(sin(angle), 0.0, cos(angle))
		if maxf(pair[0].core.dot(n), pair[1].core.dot(n)) < reach:
			continue
		var over := 0.0
		for s in pair:
			var spots: Array = s.f.get("spots", [])
			if spots.is_empty():
				return
			for j in 3:
				over = maxf(over, (s.to_world * (spots[0][j] as Vector3) + s.shift).dot(n) + LooseBody.RADIUS[j] * s.u - fence.x)
			for j in s.at.size():
				over = maxf(over, s.at[j].dot(n) + LooseBody.RADIUS[WHERE[j]] * s.u - fence.x)
		if over <= 0.0:
			continue
		for s in pair:
			s.shift -= n * over
			s.core -= n * over
			s.moved = true
			var kept := PackedVector3Array([s.shift])
			for j in s.at.size():
				s.at[j] -= n * over
				kept.append(s.at[j] - s.was[j])
			s.f.parted = kept


## A correção que foi ao ar neste quadro, para a fita da reprise: o tronco e depois cada junta. Vazia sem correção.
static func tape(f: Dictionary) -> PackedVector3Array:
	return f.get("parted", PackedVector3Array())


## Na reprise a correção vem da fita: refeita, ela dependeria dos quadros anteriores e a pose sairia outra.
static func play(figs: Array, takes: Array) -> int:
	var moved := 0
	for i in 2:
		var take: PackedVector3Array = takes[i]
		figs[i].erase("parting")
		if take.is_empty():
			continue
		var s := Fighter3.new(figs[i], volumes_of(figs[i]))
		if take.size() != s.at.size() + 1:
			continue
		s.shift = take[0]
		for n in s.at.size():
			s.at[n] = s.was[n] + (s.shift if n in ROOTS else take[n + 1])
		_straight(s, true)
		_apply(s)
		moved += 1
	return moved


## No corpo a corpo a conta parte de onde o corpo estava no quadro anterior, e não da pose do lance: assim a
## perna que estava de um lado do tronco contorna por esse lado, em vez de aparecer do outro.
static func _resume(s: Fighter3) -> bool:
	var last: Dictionary = s.f.get("parting", {})
	if last.is_empty():
		return false
	s.carry(last.shift)
	var by: PackedVector3Array = last.by
	for n in s.at.size():
		if n not in ROOTS:
			s.at[n] = s.was[n] + by[n]
	_straight(s)
	s.moved = true
	return true


## Volta aos poucos para a pose do lance; quem impede de atravessar são os contatos de cada passada.
static func _pull(s: Fighter3) -> void:
	s.carry(-s.shift * 0.35)
	for n in s.at.size():
		if n not in ROOTS:
			s.at[n] += ((s.was[n] - s.at[n]) * 0.5).limit_length(0.16 * s.u)


## A correção pronta para mostrar: com o peso do momento e sem pular de um quadro para o outro.
static func _ease(s: Fighter3, amount: float, trunk: bool, dt: float, tick: int) -> void:
	var last: Dictionary = s.f.get("parting", {})
	if last.is_empty() and bool(s.f.get("lands", false)):
		# Os dois acabam de ir para a lona depois de um knockdown: o espaço entre eles abre a partir daqui, e não num quadro.
		var none := PackedVector3Array()
		none.resize(s.at.size())
		last = {"tick": tick - 1, "by": none, "shift": Vector3.ZERO}
	if not s.moved and last.is_empty():
		if trunk:
			var none := PackedVector3Array()
			none.resize(s.at.size())
			s.f.parting = {"tick": tick, "by": none, "shift": Vector3.ZERO}
		return
	s.shift *= amount
	var by := PackedVector3Array()
	for n in s.at.size():
		by.append((s.at[n] - s.was[n]) * amount)
	var left := 0.0
	var pace := Vector3.ZERO
	if not last.is_empty():
		var most := EASE * s.u * dt
		var had: PackedVector3Array = last.by
		s.shift = (last.shift as Vector3) + (s.shift - (last.shift as Vector3)).limit_length(most)
		if trunk and dt > 0.0 and (bool(s.f.get("tie_feet", false)) or bool(s.f.get("lands", false))):
			# Agarrados em pé. O tronco tem massa: a separação ganha e perde velocidade aos poucos, e a mão e o joelho vão junto com ele.
			var before: Vector3 = last.get("pace", Vector3.ZERO)
			var asked: Vector3 = s.shift
			pace = (asked - (last.shift as Vector3)) / dt
			# Encosto de leve entra macio. Corpo que já afundou no outro sai depressa.
			var lag := asked.distance_to((last.shift as Vector3) + before * dt) / s.u
			var heave := SETTLE if bool(s.f.get("lands", false)) else lerpf(HEAVE, HEAVE_DEEP, smoothstep(0.07, 0.22, lag))
			if bool(s.f.get("lands", false)):
				# Freia a tempo de parar no lugar: sem isso o corpo passava dele e voltava balançando.
				var way := asked - (last.shift as Vector3)
				pace = way.limit_length(minf(way.length(), 0.8 * sqrt(2.0 * heave * s.u * way.length()) * dt)) / dt
			pace = before + (pace - before).limit_length(heave * s.u * dt)
			s.shift = ((last.shift as Vector3) + pace * dt).limit_length(TRUNK_ROOM * s.u)
			for n in by.size():
				if n < 8 or n in [10, 11]:
					by[n] += s.shift - asked
		left = s.shift.length()
		for n in by.size():
			by[n] = had[n] + (by[n] - had[n]).limit_length(most)
			left = maxf(left, by[n].length())
	if amount <= 0.0 and left <= 0.0 and bool(s.f.get("locked", false)):
		s.f.parting = {"tick": tick, "by": by, "shift": s.shift, "pace": pace}
		s.moved = false
		return
	for n in by.size():
		s.at[n] = s.was[n] + by[n]
	for part in 4:
		s.at[part * 3 if part < 2 else 6 + (part - 2) * 4] = s.was[part * 3 if part < 2 else 6 + (part - 2) * 4] + s.shift
	var kept := PackedVector3Array([s.shift])
	kept.append_array(by)
	s.f.parted = kept
	_straight(s)
	s.moved = true
	if trunk or left > 0.002 * s.u:
		s.f.parting = {"tick": tick, "by": by, "shift": s.shift, "pace": pace}
	else:
		s.f.erase("parting")


## Fundura de um ponto com raio `r` no elipsoide, e a saída mais curta. Zero de fundura: fora.
static func _depth(frame: Transform3D, back: Transform3D, point: Vector3, r: float, out: Array) -> float:
	var q := back * point
	var s := q.length()
	if s > 2.4:
		return 0.0
	if s < 0.02:
		return 0.0
	# O gradiente do elipsoide aponta para a pele mais próxima.
	var slope := back.basis.transposed() * (q / s)
	var steep := slope.length()
	var deep := (1.0 - s) / steep + r
	if deep <= 0.0:
		return 0.0
	out[0] = slope / steep
	return deep


## Onde está cada marca do membro, já com a mão e o pé no lugar da carne.
static func _mark(me: Fighter3, part: int, m: int) -> Vector3:
	if part < 2:
		var base := part * 3
		if m >= 5:
			return me.at[base + 2] + me.hands[part] * me.vol.palm * (0.8 if m == 5 else me.open[part])
		return me.at[base + int(ARM_MARKS[m][0])].lerp(me.at[base + int(ARM_MARKS[m][0]) + 1], ARM_MARKS[m][1])
	var a: int = 6 + (part - 2) * 4 + int(LEG_MARKS[m][0])
	var t: float = LEG_MARKS[m][1]
	var point := me.at[a] + (me.at[a + 1] - me.at[a]) * t
	if m >= 6:
		# O pé tem a carne toda acima da sola.
		point += me.at[a].direction_to(me.at[a - 1]) * _girth_of(me, part, m)
	return point


static func _girth_of(me: Fighter3, part: int, m: int) -> float:
	if part < 2:
		# A ponta dos dedos é fina.
		return (0.10 * me.u if m == 6 else me.vol.arm[m]) - PRESS * me.u
	if m >= 6:
		return (0.13 if m < 9 else 0.09) * me.u - PRESS * 0.5 * me.u
	return me.vol.leg[m] - PRESS * me.u


## Lista o que está perto do tronco do outro, para as passadas seguintes não olharem o corpo todo.
static func _scan(me: Fighter3, foe: Fighter3) -> void:
	me.close.clear()
	var way := [Vector3.ZERO]
	for part in 4:
		var base := part * 3 if part < 2 else 6 + (part - 2) * 4
		if me.at[base].distance_to(foe.core) > me.lengths[base] + me.lengths[base + 1] + me.u + 2.4 * foe.u:
			continue
		for m in (ARM_MARKS.size() if part < 2 else LEG_MARKS.size()):
			var point := _mark(me, part, m)
			if point.distance_to(foe.core) > 2.9 * foe.u:
				continue
			var r := _girth_of(me, part, m) + NEAR * me.u
			var blobs := PackedInt32Array()
			for n in foe.frames.size():
				if _depth(foe.frames[n], foe.backs[n], point, r, way) > 0.0:
					blobs.append(n)
			if not blobs.is_empty():
				me.close.append([part, m, blobs])


static func _limbs(me: Fighter3, foe: Fighter3, trunk: bool) -> int:
	var hits := 0
	var way := [Vector3.ZERO]
	for entry in me.close:
		var part: int = entry[0]
		var m: int = entry[1]
		var arm := part < 2
		var mark: Array = ARM_MARKS[m] if arm else LEG_MARKS[m]
		var base := part * 3 if arm else 6 + (part - 2) * 4
		var a: int = base + int(mark[0])
		var hand := arm and m >= 5
		var point := _mark(me, part, m)
		var r := _girth_of(me, part, m)
		for n: int in entry[2]:
			var deep := _depth(foe.frames[n], foe.backs[n], point, r, way)
			if deep <= 0.0005:
				continue
			hits += 1
			var dir: Vector3 = way[0]
			if trunk:
				# No corpo a corpo o tronco também cede um pouco.
				foe.carry(-dir * deep * 0.15)
				me.carry(dir * deep * 0.15)
				deep *= 0.85
			if hand:
				if me.give[base + 2] > 0.0:
					me.moved = true
					me.at[base + 2] += dir * deep * me.give[base + 2]
					me.at[base + 1] += dir * deep * 0.25 * me.give[base + 1]
				continue
			var k := minf(mark[1], 1.0)
			var wa := (1.0 - k) * me.give[a]
			var wb := k * me.give[a + 1]
			var total := (1.0 - k) * wa + k * wb
			if total < 0.03:
				continue
			me.moved = true
			var push := dir * minf(deep / total, 1.2 * me.u)
			me.at[a] += push * wa
			me.at[a + 1] += push * wb
	return hits


## O osso de um membro do começo ao fim, com a mão, os dedos do pé e o peito do pé.
static func _bar(s: Fighter3, limb: int, bone: int) -> Array[Vector3]:
	var a := (limb * 3 if limb < 2 else 6 + (limb - 2) * 4) + bone
	var from := s.at[a]
	var to := s.at[a + 1]
	if limb < 2 and bone == 1:
		to += s.hands[limb] * s.vol.palm * s.open[limb]
	elif bone == 2:
		to += (to - from) * 0.38
		from += from.direction_to(s.at[a + 1]) * 0.20 * s.u
	return [from, to]


## Pares de ossos dos dois atletas perto o bastante para se tocar: [membro, osso, membro, osso].
static func _links(one: Fighter3, two: Fighter3) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	var bars := []
	for q in 4:
		for n in (2 if q < 2 else 3):
			bars.append([q, n, _bar(two, q, n)])
	for p in 4:
		for m in (2 if p < 2 else 3):
			var bar := _bar(one, p, m)
			var mid := (bar[0] + bar[1]) * 0.5
			var half := bar[0].distance_to(bar[1]) * 0.5
			for other: Array in bars:
				var b0: Vector3 = other[2][0]
				var b1: Vector3 = other[2][1]
				if mid.distance_to((b0 + b1) * 0.5) > half + b0.distance_to(b1) * 0.5 + 1.1 * one.u:
					continue
				var close := Geometry3D.get_closest_points_between_segments(bar[0], bar[1], b0, b1)
				if close[0].distance_to(close[1]) < 1.05 * one.u:
					out.append(Vector4i(p, m, other[0], other[1]))
	return out


## Braço com braço, perna com perna e braço com perna.
static func _crossings(one: Fighter3, two: Fighter3, links: Array[Vector4i], trunk: bool) -> int:
	var hits := 0
	var apart := (one.core - two.core).normalized()
	for link in links:
		var p := link.x
		var m := link.y
		var q := link.z
		var n := link.w
		var a := (p * 3 if p < 2 else 6 + (p - 2) * 4) + m
		var b := (q * 3 if q < 2 else 6 + (q - 2) * 4) + n
		var first := _bar(one, p, m)
		var second := _bar(two, q, n)
		var close := Geometry3D.get_closest_points_between_segments(first[0], first[1], second[0], second[1])
		var line := close[0] - close[1]
		var gap := line.length()
		if gap > 0.9 * one.u:
			continue
		var s := clampf(first[0].distance_to(close[0]) / maxf(0.001, one.lengths[a]), 0.0, 1.0)
		var t := clampf(second[0].distance_to(close[1]) / maxf(0.001, two.lengths[b]), 0.0, 1.0)
		var room := _thick(one, p, m, s) + _thick(two, q, n, t) - PRESS * (one.u + two.u)
		if gap >= room:
			continue
		# Eixos quase cruzados não dizem o lado: cada um volta para o próprio corpo.
		var dir := (line + apart * 0.22 * room).normalized()
		var deep := room - gap
		var ka := _yield_of(one, p, q, n, t)
		var kb := _yield_of(two, q, p, m, s)
		var wa0 := (1.0 - s) * one.give[a] * ka
		var wa1 := s * one.give[a + 1] * ka
		var wb0 := (1.0 - t) * two.give[b] * kb
		var wb1 := t * two.give[b + 1] * kb
		var total := (1.0 - s) * wa0 + s * wa1 + (1.0 - t) * wb0 + t * wb1
		if total < 0.05:
			continue
		hits += 1
		if trunk:
			one.carry(dir * deep * 0.12)
			two.carry(-dir * deep * 0.12)
			deep *= 0.88
		var push := dir * minf(deep / total, 0.8 * one.u)
		one.at[a] += push * wa0
		one.at[a + 1] += push * wa1
		two.at[b] -= push * wb0
		two.at[b + 1] -= push * wb1
		one.moved = true
		two.moved = true
		if kb < 0.9:
			one.shoved |= 1 << p
		if ka < 0.9:
			two.shoved |= 1 << q
	return hits


## Quanto o membro `limb` cede para o osso `bone` do membro `other` do adversário, tocado na altura `k` dele. Perto do ombro o
## braço não tem para onde ir: ali é a perna que para.
static func _yield_of(s: Fighter3, limb: int, other: int, bone: int, k: float) -> float:
	if other >= 2 or s.ram.x < 0.0 or limb != 2 + int(s.ram.x):
		return 1.0
	return lerpf(1.0, 0.16, s.ram.y * (smoothstep(0.30, 0.75, k) if bone == 0 else 1.0))


## Raio da carne numa altura do osso.
static func _thick(s: Fighter3, limb: int, bone: int, k: float) -> float:
	if limb < 2:
		return lerpf(s.vol.arm[0], s.vol.arm[2], k) if bone == 0 else lerpf(s.vol.arm[2], s.vol.arm[4], k)
	if bone == 2:
		return 0.15 * s.u
	return lerpf(s.vol.leg[0], s.vol.leg[2], k) if bone == 0 else lerpf(s.vol.leg[3], s.vol.leg[5], k)


## Tronco com tronco: cada par de elipsoides se afasta metade para cada lado.
static func _trunks(one: Fighter3, two: Fighter3) -> bool:
	var any := false
	for a in one.frames.size():
		for b in two.frames.size():
			var line := one.frames[a].origin - two.frames[b].origin
			var gap := line.length()
			if gap > 2.2 * one.u:
				continue
			var dir := (line + (one.core - two.core) * 0.35).normalized()
			# Alcance de cada elipsoide nesse rumo.
			var ra := (one.frames[a].basis.transposed() * dir).length()
			var rb := (two.frames[b].basis.transposed() * dir).length()
			var deep := ra + rb - PRESS * 2.0 * one.u - line.dot(dir)
			if deep <= 0.001:
				continue
			any = true
			var up := dir * deep * 0.5
			var down := -up
			if one.lies or two.lies:
				# Quem já está deitado não afunda na lona: o que ele desceria sobe no corpo de quem está por cima.
				var rest := maxf(0.0, -down.y) if two.lies else 0.0
				var sunk := maxf(0.0, -up.y) if one.lies else 0.0
				up.y += rest + sunk
				down.y += rest + sunk
			one.carry(up)
			two.carry(down)
	return any


## Cada osso volta ao comprimento dele, a partir do ombro e do quadril.
static func _bones(s: Fighter3) -> void:
	for part in 4:
		var base := part * 3 if part < 2 else 6 + (part - 2) * 4
		var last := 2 if part < 2 else 3
		for turn in 2:
			for n in last:
				var a := base + n
				var line := s.at[a + 1] - s.at[a]
				var l := line.length()
				if l < 0.0001:
					continue
				var wa := s.give[a]
				var wb := s.give[a + 1]
				var fix := line * ((l - s.lengths[a]) / l / maxf(0.001, wa + wb))
				s.at[a] += fix * wa
				s.at[a + 1] -= fix * wb
	_straight(s)


static func _straight(s: Fighter3, taped := false) -> void:
	# O eixo dos quadris diz para que lado o joelho dobra.
	var side := (s.to_world.basis * (s.body._world[Body3D.B_PELVIS] as Transform3D).basis).z.normalized()
	for part in 4:
		var base := part * 3 if part < 2 else 6 + (part - 2) * 4
		for a in range(base, base + (2 if part < 2 else 3)):
			var bone := s.at[a + 1] - s.at[a]
			var first := s.was[a].direction_to(s.was[a + 1])
			# Junta espremida contra a de cima não diz mais o rumo do osso: vale o da pose do lance.
			bone += first * maxf(0.0, s.lengths[a] - bone.length()) * 0.4
			var way := bone.normalized() if bone.length_squared() > 0.000001 else first
			if part >= 2 and a == base + 1:
				# O joelho é dobradiça: empurrada pelo corpo do outro, a canela estica até a linha da coxa e para ali.
				# Sem isto ela passava para a frente da coxa e a perna dobrava ao contrário por alguns quadros.
				var thigh := s.at[a - 1].direction_to(s.at[a])
				# Encostado na grade a perna fica como estava: esticada, levaria o pé para o outro lado da tela.
				if absf(thigh.dot(side)) < 0.85 and (s.wall <= 0.0 or s.core.length() < s.wall - 3.0 * s.u):
					var ahead := side.slide(thigh).normalized().cross(thigh)
					var over := way.dot(ahead) - KNEE_OVER
					if over > 0.0 and first.dot(ahead) < way.dot(ahead):
						way = (way - ahead * over).normalized()
			if a == base + 2:
				# O tornozelo tem limite: o pé acompanha a pose do lance até uns 55 graus.
				var bent := way.angle_to(first)
				# Com os dedos na lona ele quase não vira: é o apoio de quem está de joelho ou entrando na queda.
				var most := lerpf(0.25, ANKLE, smoothstep(0.10, 0.60, s.was[a + 1].y / s.u))
				if bent > most:
					way = first.slerp(way, most / bent) if bent < 3.0 else first
			var least := (s.low[a + 1] - s.at[a].y) / maxf(0.0001, s.lengths[a])
			if way.y < least:
				var flat := Vector2(way.x, way.z)
				if flat.length_squared() < 0.000001:
					flat = Vector2(first.x, first.z)
				least = clampf(least, -1.0, 1.0)
				flat = flat.normalized() * sqrt(1.0 - least * least)
				way = Vector3(flat.x, least, flat.y)
			s.at[a + 1] = s.at[a] + way * s.lengths[a]
	# A fita já traz o cotovelo que foi ao ar: conferido de novo, ele saía do lugar na reprise.
	if not taped and Biomech.on and not bool(s.f.get("locked", false)):
		_arms(s)


## Empurrado pelo corpo do outro, o cotovelo sai para o lado que o ombro deixa, e não para trás das costas. A mão fica
## onde a separação a pôs.
static func _arms(s: Fighter3) -> void:
	var inv := (s.to_world.basis * (s.body._world[Body3D.B_CHEST] as Transform3D).basis).orthonormalized().transposed()
	var motion: RefCounted = s.f.get("motion")
	for part in 2:
		if motion != null and maxf(motion.travel, motion.contact) > 0.5 and motion.part in ["a", "e"] and part == (0 if (motion.strike_side == "n") == (s.body.rig.dir > 0.0) else 1):
			continue
		var base := part * 3
		var sh := s.at[base]
		var el := s.at[base + 1]
		var wr := s.at[base + 2]
		var side := 1.0 if part == 0 else -1.0
		var over := Biomech.strain(inv, sh, el, wr, side)
		if over <= 0.0:
			continue
		var line := sh.direction_to(wr)
		var out := (el - sh).slide(line)
		if out.length() < 0.10 * s.u:
			continue
		var way := Biomech.elbow(inv, sh, wr, out.normalized(), s.lengths[base], s.lengths[base + 1], side, Vector3.ZERO, s.low[base + 1])
		s.at[base + 1] = sh + line * (el - sh).dot(line) + way * out.length()


static func _apply(s: Fighter3) -> void:
	var body := s.body
	var back := s.to_world.affine_inverse()
	var off := back.basis * s.shift
	var p := PackedVector3Array()
	var from := PackedVector3Array()
	for n in s.at.size():
		from.append(back * s.was[n])
		p.append(back * s.at[n])
	if off != Vector3.ZERO:
		for bone in [Body3D.B_PELVIS, Body3D.B_CHEST, Body3D.B_HEAD]:
			var t: Transform3D = body._world[bone]
			t.origin += off
			body._world[bone] = t
			body._bone(bone, t.origin, t.basis)
	for part in 4:
		var arm := part < 2
		var side := part % 2
		var base := part * 3 if arm else 6 + (part - 2) * 4
		var first := Body3D.side_bone(side, Body3D.P_UARM if arm else Body3D.P_THIGH)
		# A dobradiça acompanha o joelho ou o cotovelo que saiu do lugar.
		var ways := Joints.carried([body._limb[first][2], body._limb[first + 1][2]], from.slice(base, base + 3), p.slice(base, base + 3))
		var moved := (p[base + 1] * 2.0 - p[base] - p[base + 2]).distance_squared_to(from[base + 1] * 2.0 - from[base] - from[base + 2])
		if not arm and moved > 0.0000001:
			# A perna que saiu do lugar vira a canela; o pé vai junto até onde o tornozelo deixa.
			var shin := p[base + 1].direction_to(p[base + 2])
			var foot := p[base + 3] - p[base + 2]
			var way := Steady.ankle_way(foot.normalized(), ways[1].slide(shin), p[base].direction_to(p[base + 1]), shin) * foot.length()
			var toe := p[base + 2] + way
			# Girando, a ponta não entra na lona.
			toe.y += maxf(0.0, minf(0.0, (s.to_world * p[base + 3]).y) - (s.to_world * toe).y)
			p[base + 3] = toe
			ways = Steady._fronts(ways[0], ways[1], p[base], p[base + 1], p[base + 2], toe)
		for n in 2:
			body.pose_limb(first + n, p[base + n], p[base + n + 1], ways[n], body._limb[first + n][3])
		if not arm:
			body.pose_foot(side, p[base + 2], p[base + 3])
	var kept: Array = s.f.settled
	body.settle((kept[0] as Vector3) + off if kept[0] != Vector3.INF else kept[0], kept[1])
	body.bound()
	var spots: Array = s.f.get("spots", [])
	if spots.size() == 3:
		var now: PackedVector3Array = (spots[0] as PackedVector3Array).duplicate()
		for n in 3:
			now[n] += off
		for k in 2:
			now[3 + k] = p[k * 3]
			now[5 + k] = p[k * 3 + 1]
			now[7 + k] = p[k * 3 + 2]
			now[9 + k] = p[6 + k * 4]
			now[11 + k] = p[7 + k * 4]
			now[13 + k] = p[8 + k * 4]
			now[15 + k] = p[9 + k * 4]
		s.f.spots[0] = now
	s.f.frame_hip += off
	s.f.frame_head += off
	s.f.apart = off
