extends RefCounted
## Último passo do braço e da perna que não estão batendo: nenhuma mão, cotovelo ou pé muda de velocidade mais depressa
## do que um músculo consegue. A pose do lance, a separação dos corpos e a pegada do clinch resolvem cada quadro
## sozinhas, e a emenda entre duas delas jogava a mão um palmo de um quadro para o outro. Aqui o membro segue o alvo com
## aceleração máxima e freia antes de chegar. Quem já se move dentro do limite passa sem alteração nem atraso.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
## Aceleração máxima em cabeças por segundo ao quadrado (1000 são perto de 22 g).
const HAND := 820.0
## Na troca de golpes a defesa pode ser mais brusca: a luva tem de chegar antes do soco.
const HAND_TRADE := 3200.0
## O braço que uma canela atropela vai na velocidade dela.
const HAND_SHOVED := 12000.0
const LEG := 900.0
## Distância máxima, em cabeças, entre o alvo e o que vai para a tela. Passou disso, a pose é outra cena.
const LOST := 4.2
## Tempo para o golpe ficar com o membro inteiro, em segundos.
const HAND_OVER := 0.045


## Um ponto que persegue `want`. `was` e `pace` são a posição e a velocidade do quadro anterior.
static func chase(was: Vector3, pace: Vector3, want: Vector3, aim_pace: Vector3, most: float, dt: float) -> Vector3:
	var gap := want - was
	var far := gap.length()
	var need := gap / dt
	if (need - pace).length() <= most * dt:
		return want
	# Velocidade de que ainda dá para frear até o alvo, somada à do próprio alvo.
	var swift := minf(far / dt, sqrt(2.0 * most * 0.72 * far))
	var go := gap.normalized() * swift + aim_pace * (1.0 - clampf(far * 0.8, 0.0, 1.0))
	return was + (pace + (go - pace).limit_length(most * dt)) * dt


## `at` traz ombro, cotovelo e punho (0 a 5) e quadril, joelho, tornozelo e ponta (6 a 13), no mundo. Devolve quais membros
## saíram do lugar, em bits. `memo` guarda o quadro anterior.
static func step(memo: Dictionary, at: PackedVector3Array, lengths: PackedFloat32Array, u: float, dt: float, tick: int,
		motion: Motion, dir: float, legs: bool, shoved := 0) -> int:
	var fresh := int(memo.get("tick", -9)) != tick - 1 or dt <= 0.0 or dt > 0.05
	var was: PackedVector3Array = memo.get("at", PackedVector3Array())
	var pace: PackedVector3Array = memo.get("pace", PackedVector3Array())
	var aim: PackedVector3Array = memo.get("aim", PackedVector3Array())
	fresh = fresh or was.size() != at.size() or was[0].distance_to(at[0]) > 1.5 * u
	var raw := at.duplicate()
	var left: PackedVector3Array = memo.get("left", PackedVector3Array())
	if left.size() != at.size():
		left.resize(at.size())
	var changed := 0
	var struck := 0
	if not fresh:
		var trade := 0.0 if motion == null else clampf(maxf(motion.exchange, maxf(motion.block, maxf(motion.recoil, maxf(motion.contact, motion.travel)))), 0.0, 1.0)
		for part in (4 if legs else 2):
			var arm := part < 2
			var b := part * 3 if arm else 6 + (part - 2) * 4
			if motion != null and motion.strike_side != "":
				var mine := (motion.strike_side == "n") == (dir > 0.0)
				if part % 2 == (0 if mine else 1) and arm == (motion.part in ["a", "e"]) and maxf(maxf(motion.windup, motion.recoil), maxf(motion.travel, motion.contact)) > 0.02:
					# O golpe assume o membro no meio do caminho: o atraso que sobrou some em poucos quadros, e não de uma vez.
					if _hand_over(left, at, b, arm, lengths, u, dt, 1.0 - clampf(motion.contact * 2.0, 0.0, 1.0)):
						changed |= 1 << part
					struck |= 1 << part
					continue
			if int(memo.get("struck", 0)) & (1 << part):
				# A luva ainda vinha depressa do golpe: herdar essa velocidade fazia a mão passar da guarda e voltar.
				continue
			var most := (HAND_SHOVED if shoved & (1 << part) else (lerpf(HAND, HAND_TRADE, trade) if arm else LEG)) * u
			# A mão é medida a partir do ombro; o pé, a partir da lona.
			var hold := at[b] - was[b] if arm else Vector3.ZERO
			var drift := (raw[b] - was[b]) / dt if arm else Vector3.ZERO
			var tip := chase(was[b + 2] + hold, pace[b + 2], at[b + 2], (raw[b + 2] - aim[b + 2]) / dt - drift, most, dt)
			var mid := chase(was[b + 1] + hold, pace[b + 1], at[b + 1], (raw[b + 1] - aim[b + 1]) / dt - drift, most, dt)
			if tip == at[b + 2] and mid == at[b + 1]:
				continue
			if tip.distance_to(at[b + 2]) > LOST * u:
				continue
			if arm:
				tip.y = maxf(tip.y, minf(at[b + 2].y, 0.18 * u))
			else:
				tip.y = maxf(tip.y, minf(at[b + 2].y, 0.07 * u))
			var got := Motion.solve(at[b], at[b + 1], tip, mid - (at[b] + tip) * 0.5, lengths[b], lengths[b + 1], 0.1, 1.0)
			if (got[0] as Vector3).y < minf(at[b + 1].y, 0.16 * u):
				continue
			if not arm:
				at[b + 3] += (got[1] as Vector3) - at[b + 2]
				at[b + 3].y = maxf(at[b + 3].y, 0.0)
			at[b + 1] = got[0]
			at[b + 2] = got[1]
			changed |= 1 << part
	var now := PackedVector3Array()
	now.resize(at.size())
	if not fresh:
		for part in 4:
			var arm := part < 2
			var b := part * 3 if arm else 6 + (part - 2) * 4
			for n in range(b, b + (3 if arm else 4)):
				now[n] = (at[n] - was[n] - (at[b] - was[b] if arm else Vector3.ZERO)) / dt
	for n in at.size():
		left[n] = at[n] - raw[n]
	memo.left = left
	memo.struck = struck
	memo.at = at.duplicate()
	memo.pace = now
	memo.aim = raw
	memo.tick = tick
	return changed


static func _hand_over(left: PackedVector3Array, at: PackedVector3Array, b: int, arm: bool, lengths: PackedFloat32Array, u: float, dt: float, room: float) -> bool:
	var keep := exp(-dt / HAND_OVER) * room
	var off := left[b + 2] * keep
	var bend := left[b + 1] * keep
	if off.length() < 0.004 * u and bend.length() < 0.004 * u:
		return false
	var got := Motion.solve(at[b], at[b + 1], at[b + 2] + off, at[b + 1] + bend - (at[b] + at[b + 2] + off) * 0.5, lengths[b], lengths[b + 1], 0.1, 1.0)
	if not arm:
		at[b + 3] += (got[1] as Vector3) - at[b + 2]
		at[b + 3].y = maxf(at[b + 3].y, 0.0)
	at[b + 1] = got[0]
	at[b + 2] = got[1]
	return true
