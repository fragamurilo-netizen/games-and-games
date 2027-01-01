extends RefCounted
## Corpo firme. Último passo da pose de cada atleta na luta 3D, depois da captura, do contato, do chão e da
## separação dos corpos (`apart_3d.gd`). Olha o corpo que vai para a tela e tira o que um corpo de verdade não faz:
##   - teleporte: o ponto que num quadro anda mais do que gente consegue continua de onde estava, com a velocidade que
##     tinha, e a diferença some em décimos de segundo;
##   - quadril que estala: a bacia e o peito têm velocidade máxima de giro;
##   - osso que estica: coxa, canela, braço e antebraço ficam no comprimento do atleta. Quando a perna de apoio não
##     alcança, o calcanhar sobe com a ponta do pé no lugar, como em quem soca;
##   - joelho ao contrário e cotovelo que troca de lado num quadro: a dobra tem lado certo e gira com velocidade máxima;
##   - pé contrário: o pé não aponta para trás da canela nem, em pé, para trás da bacia;
##   - ponto abaixo da lona.
## Só mexe na pose mostrada. A conta parte da pose do lance a cada quadro, então a reprise passa pelo mesmo passo.
## Prova: tools/defeitos_probe.gd.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Biomech := preload("res://scripts/ui/fight2d/biomech_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO

## Pontos que carregam o corpo: bacia, pescoço, punhos e tornozelos. O resto sai deles.
const KEYS: Array[int] = [HIP, NECK, WR, WR + 1, AN, AN + 1]
## Velocidade máxima de cada um, em U por segundo (1 U = 21,5 cm): bacia a 6,5 m/s, punho e pé a 22 m/s.
const SPEED: Array[float] = [30.0, 36.0, 74.0, 74.0, 105.0, 105.0]
## Quanto a velocidade da bacia e do peito muda por segundo, em U/s² (6,5 e 10 vezes a gravidade): o que passar disso
## sai aos poucos, como sobra de salto.
const PUSH: Array[float] = [300.0, 460.0]
## Acima disto num quadro, em U, é corte de cena: a pose nova vale inteira.
const CUT := 2.6
## Segundos em que a sobra de um salto some.
const FADE := 0.085
## Giro máximo da bacia e do peito, em graus por segundo. Acima de `FLIP` graus num quadro o atleta virou de lado
## no desenho: vale a pose nova.
const TURN_PELVIS := 1000.0
const TURN_CHEST := 1300.0
const FLIP := 100.0
## Na reprise, quanto um osso pode passar dos limites depois de somada a correção da fita antes de ela ser descartada.
const PLAY_SLACK := 0.02
## Na reprise, quanto um cotovelo, punho, joelho ou tornozelo pode ficar abaixo da lona antes de a fita ser descartada, em U.
const PLAY_SUNK := 0.2
## Quanto dura a meia-volta de quem o palco vira de frente para trás num quadro, em segundos.
const TURN_S := 0.45
## Quanto o peito pode girar em relação à bacia, em graus. Passou disso a cintura parece quebrada.
const TWIST := 66.0
## Giro máximo do joelho e do cotovelo em volta do próprio membro, e do pé, em graus por segundo.
const POLE := 1500.0
const FOOT_TURN := 1500.0
## Quanto cada osso pode passar do comprimento do atleta, para mais ou para menos. A guarda em pé já usa uns 8% (coxa
## mais curta, canela mais longa) e ninguém vê; acima disso o osso estica na tela. No golpe que encosta, o membro que
## bate ganha a folga `REACH` para a luva e a canela chegarem ao alvo.
const STRETCH := 0.10
const REACH := 0.17
## O braço não cresce: quando o ombro ficou para trás, a mão chega um pouco menos longe.
const ARM_STRETCH := 0.003
## Até onde o calcanhar sobe para a perna de apoio alcançar, em graus.
const HEEL := 62.0
## Quanto a bacia chega para perto do pé de apoio que a perna não alcança, em cabeças.
const SINK := 0.45
## Quanto a perna de apoio ainda cede depois disso, para o pé não sair de onde pisou.
const PLANTED := 0.24
## Quanto o calcanhar levanta no meio do passo, em graus, quanto a bacia anda para o peso cair entre os pés, em U, e em
## quantos segundos.
const PEEL := 34.0
const BALANCE := 0.75
const BALANCE_S := 0.80
## Inércia do peito na guarda, em segundos.
const CHEST_S := 0.045
## Altura em que o joelho e o cotovelo descansam na lona, em cabeças.
const REST := 0.27
## O pé pode virar até aqui em relação à frente da canela e, em pé, à frente da bacia (graus).
const ANKLE_TWIST := 38.0
## Com a perna quase esticada a coxa inteira roda no quadril para acompanhar o pé; dobrada, só a canela gira um pouco.
const LEG_TWIST := 50.0
const SHIN_TWIST := 14.0
## Com o joelho dobrado a canela gira mais sobre a coxa.
const SHIN_BENT := 34.0
## Quanto o calcanhar sobe, em U, para o pé de quem está de joelhos caber entre a canela e a lona.
const HEEL_UP := 0.45
const HEEL_RISE := 5.0
## O quanto o tornozelo pode sair por segundo do lugar que a pose pediu, por conta do calcanhar e do pivô, em U.
const ASIDE_V := 12.0
## O cotovelo dobra até uns 154 graus: a mão não chega mais perto do ombro do que esta parte do braço. Passando por dentro
## do ombro, o cotovelo não teria para onde apontar e saltava para o outro lado.
const FOLD := 0.28
## Em quanto tempo o pé solto no ar se ajeita, com o corpo no chão.
const FOOT_CALM := 0.10
## Quanto o braço gira no ombro, em graus por segundo, fora de golpe.
const ARM_SWING := 1600.0
## O mesmo para a coxa no quadril, de quem está no chão.
const THIGH_SWING := 1000.0
## Quanto a mão dobrada gira em volta do ombro, em graus por segundo.
const FOLD_TURN := 900.0
const LEG_EASE := 14.0
## Quanto o pé passa da linha da canela para o lado da panturrilha (seno do ângulo).
const PLANTAR := 0.30
const HIP_TWIST := 76.0

## Ligado por padrão. As provas que comparam o antes e o depois desligam.
static var on := OS.get_environment("CAGEPULSE_SEM_FIRMAR") == ""


## A mão que passaria por dentro do ombro contorna por fora, a partir do lado em que estava (`had`, vista do ombro).
static func folded(had: Vector3, ask: Vector3, least: float, dt: float) -> Vector3:
	var way := ask.normalized() if ask.length() > 0.001 else had.normalized()
	if had.length() > 0.001:
		var bent := had.angle_to(way)
		var most := deg_to_rad(FOLD_TURN) * dt
		if bent > most:
			way = _swing(had.normalized(), way, (had.cross(way) if bent < 3.1 else had.cross(Vector3.UP)).normalized(), most)
	return way * least


static func _toward(a: Quaternion, b: Quaternion, most: float) -> Quaternion:
	var angle := a.angle_to(b)
	return b if angle <= most or angle < 0.0001 else a.slerp(b, most / angle)


## Gira `from` em direção a `to` em volta de `axis`, no máximo `most` radianos. Os dois já sem a parte ao longo do eixo.
static func _swing(from: Vector3, to: Vector3, axis: Vector3, most: float) -> Vector3:
	var angle := from.signed_angle_to(to, axis)
	if absf(angle) <= most:
		return to
	return from.rotated(axis, signf(angle) * most)


## Devolve verdadeiro quando a pose mostrada mudou. `cut`: a cena cortou neste quadro (reprise, round, anúncio).
## Os 17 pontos do corpo como estão na malha agora, no mundo. Vazio se o corpo ainda não tem os membros posados.
static func points(f: Dictionary) -> PackedVector3Array:
	var body: Human3D = f.body
	for s in 2:
		for part: int in [Body3D.P_UARM, Body3D.P_FARM, Body3D.P_THIGH, Body3D.P_SHIN, Body3D.P_FOOT]:
			if not body._limb.has(Body3D.side_bone(s, part)):
				return PackedVector3Array()
	var to_world: Transform3D = (f.root as Node3D).transform
	var raw := PackedVector3Array()
	raw.resize(LooseBody.COUNT)
	raw[HIP] = to_world * (body._world[Body3D.B_PELVIS] as Transform3D).origin
	raw[NECK] = to_world * (body._world[Body3D.B_CHEST] as Transform3D).origin
	raw[HEAD] = to_world * (body._world[Body3D.B_HEAD] as Transform3D).origin
	for s in 2:
		var arm: Array = body._limb[Body3D.side_bone(s, Body3D.P_UARM)]
		var fore: Array = body._limb[Body3D.side_bone(s, Body3D.P_FARM)]
		var thigh: Array = body._limb[Body3D.side_bone(s, Body3D.P_THIGH)]
		var foot: Array = body._limb[Body3D.side_bone(s, Body3D.P_FOOT)]
		raw[SH + s] = to_world * (arm[0] as Vector3)
		raw[EL + s] = to_world * (arm[1] as Vector3)
		raw[WR + s] = to_world * (fore[1] as Vector3)
		raw[HP + s] = to_world * (thigh[0] as Vector3)
		raw[KN + s] = to_world * (thigh[1] as Vector3)
		# O tornozelo da pose é o do pé: depois de `settle` a canela da malha termina na articulação, acima da sola.
		raw[AN + s] = to_world * (foot[0] as Vector3)
		raw[TO + s] = to_world * (foot[1] as Vector3)
	return raw


## O que este passo mudou neste quadro, para a fita da reprise: quanto cada ponto saiu da pose do lance e o giro
## a mais da bacia e do peito. Vazia quando a pose do lance foi ao ar como veio.
static func tape(f: Dictionary) -> PackedVector3Array:
	return f.get("steadied", PackedVector3Array())


## Na reprise a correção vem da fita: refeita, ela dependeria dos quadros anteriores e a pose sairia outra.
static func play(f: Dictionary, take: PackedVector3Array) -> bool:
	f.erase("steady")
	f.erase("steadied")
	var raw := points(f)
	if raw.is_empty() or take.size() < LooseBody.COUNT + 4:
		f.erase("shown")
		return false
	var body: Human3D = f.body
	var out := raw.duplicate()
	for n in LooseBody.COUNT:
		out[n] += take[n]
	# A fita só serve onde a pose da reprise é a da luta. Onde ela sai diferente (o corpo caído no nocaute, a câmera
	# lenta entre dois quadros), a correção somada esticava os ossos até o dobro: aí vale o que não depende da fita.
	var rig: Rig2D = f.rig
	var u := float(f.joints.U)
	var sizes: Array[float] = [rig.upper_arm * rig.reach_k * u, rig.forearm * rig.reach_k * u, rig.thigh_length * u, rig.shin_length * u]
	var ends: Array[int] = [SH, EL, WR, HP, KN, AN]
	for s in 2:
		for bone in 4:
			var from := ends[bone if bone < 2 else bone + 1] + s
			var to := ends[bone + 1 if bone < 2 else bone + 2] + s
			var length := out[from].distance_to(out[to]) / sizes[bone]
			if length < 1.0 - STRETCH - PLAY_SLACK or length > 1.0 + REACH + PLAY_SLACK:
				f.erase("shown")
				return false
		for joint: int in [EL, WR, KN, AN]:
			if out[joint + s].y < -PLAY_SUNK * u:
				f.erase("shown")
				return false
	var qp := (body._world[Body3D.B_PELVIS] as Transform3D).basis.get_rotation_quaternion()
	var qc := (body._world[Body3D.B_CHEST] as Transform3D).basis.get_rotation_quaternion()
	var dp := Quaternion(take[LooseBody.COUNT].x, take[LooseBody.COUNT].y, take[LooseBody.COUNT].z, take[LooseBody.COUNT + 1].x).normalized()
	var dc := Quaternion(take[LooseBody.COUNT + 2].x, take[LooseBody.COUNT + 2].y, take[LooseBody.COUNT + 2].z, take[LooseBody.COUNT + 3].x).normalized()
	# O giro da fita está no mundo: volta para o espaço do atleta, que pode estar girado (chute, queda).
	var turn := ((f.root as Node3D).transform as Transform3D).basis.get_rotation_quaternion()
	var qp_s := turn.inverse() * dp * turn * qp
	var qc_s := turn.inverse() * dc * turn * qc
	# A meia-volta vai na fita como ângulo: somada ponto a ponto, qualquer diferença da pose da reprise esticava os ossos.
	var angle := take[LooseBody.COUNT + 4].x if take.size() > LooseBody.COUNT + 4 else 0.0
	if angle != 0.0:
		var yaw := turn.inverse() * Quaternion(Vector3.UP, angle) * turn
		out = _spun(out, angle)
		qp_s = yaw * qp_s
		qc_s = yaw * qc_s
	f.shown = out
	_apply(f, body, ((f.root as Node3D).transform as Transform3D).affine_inverse(), raw, out, qp_s, qc_s)
	return true


## A pose girada em torno do eixo de pé que passa pela bacia.
static func _spun(p: PackedVector3Array, angle: float) -> PackedVector3Array:
	var out := p.duplicate()
	for n in LooseBody.COUNT:
		out[n] = p[HIP] + (p[n] - p[HIP]).rotated(Vector3.UP, angle)
	return out


## A correção entre dois quadros da fita, na câmera lenta da reprise. Quadro sem correção vale nenhuma.
static func between(a: PackedVector3Array, b: PackedVector3Array, f: float) -> PackedVector3Array:
	var least := LooseBody.COUNT + 4
	if a.size() < least and b.size() < least:
		return PackedVector3Array()
	var size := LooseBody.COUNT + 5
	var out := PackedVector3Array()
	out.resize(size)
	for n in size:
		# Sem correção, o ponto não sai do lugar e o giro é nenhum (w = 1). Fita antiga não traz a meia-volta.
		var none := Vector3(1.0, 0.0, 0.0) if n == LooseBody.COUNT + 1 or n == LooseBody.COUNT + 3 else Vector3.ZERO
		out[n] = (a[n] if a.size() > n and a.size() >= least else none).lerp(b[n] if b.size() > n and b.size() >= least else none, f)
	return out


## A mesma correção vista do outro lado do octógono (meia volta em torno do eixo de pé).
static func turned(take: PackedVector3Array) -> PackedVector3Array:
	if take.size() < LooseBody.COUNT + 4:
		return PackedVector3Array()
	# A meia-volta gira em torno do eixo de pé: do outro lado do octógono o ângulo é o mesmo.
	var out := take.duplicate()
	for n in LooseBody.COUNT:
		out[n] *= Vector3(-1, 1, -1)
	out[LooseBody.COUNT] *= Vector3(-1, 1, -1)
	out[LooseBody.COUNT + 2] *= Vector3(-1, 1, -1)
	return out


## `held`: os dois se seguram (clinch, queda, chão): o peso de um está no outro e o equilíbrio não é só dele.
static func settle(f: Dictionary, dt: float, tick: int, cut: bool, held := false) -> bool:
	var body: Human3D = f.body
	var rig: Rig2D = f.rig
	f.erase("steadied")
	var raw := points(f)
	if raw.is_empty():
		f.erase("steady")
		return false
	var to_world: Transform3D = (f.root as Node3D).transform
	var back := to_world.affine_inverse()
	var u := float(f.joints.U)
	var tp: Transform3D = body._world[Body3D.B_PELVIS]
	var tc: Transform3D = body._world[Body3D.B_CHEST]
	var qp := tp.basis.get_rotation_quaternion()
	var qc := tc.basis.get_rotation_quaternion()
	var st: Dictionary = f.get("steady", {})
	var fresh: bool = not on or cut or st.is_empty() or int(st.tick) != tick - 1 or dt <= 0.0001 or dt > 0.2
	if not fresh and raw[HIP].distance_to((st.raw as PackedVector3Array)[HIP]) > CUT * u:
		fresh = true
	if not on:
		f.erase("steady")
		f.shown = raw
		return false
	# --- Meia-volta: o palco vira o atleta de frente para trás num quadro só (o vencedor, depois do nocaute em pé).
	# A pose nova vale inteira, mas aparece girada de volta e desfaz o giro em `TURN_S`, em torno da bacia.
	var spin := 0.0
	var spin_t := 0.0
	var swapped := false
	if not fresh and st.has("dir"):
		spin = float(st.get("spin", 0.0))
		spin_t = float(st.get("spin_t", 0.0)) + dt
		if signf(float(st.dir)) != signf(rig.dir) and _stands(raw, u) and _stands(st.raw, u):
			var was_ahead := (to_world.basis * Basis(st.qp as Quaternion)).x
			var now_ahead := (to_world.basis * Basis(qp)).x
			was_ahead.y = 0.0
			now_ahead.y = 0.0
			if was_ahead.length() > 0.3 and now_ahead.length() > 0.3:
				var gone := now_ahead.signed_angle_to(was_ahead, Vector3.UP)
				if absf(gone) > deg_to_rad(FLIP):
					var left := spin * (1.0 - smoothstep(0.0, 1.0, spin_t / TURN_S))
					if absf(left) > 0.002:
						# Virou de novo no meio de uma meia-volta: a pose nova vale inteira e o que faltava entra no giro.
						spin = wrapf(gone + left, -PI, PI)
						fresh = true
					else:
						# O que o passo guardava do quadro anterior gira junto, para a pose seguir de onde estava: sem
						# isso as pernas, que trocam de lugar na virada, saltavam.
						spin = gone
						st = _turned_state(st, to_world, -gone)
						swapped = true
					spin_t = 0.0
	# --- Salto: cada ponto que carrega o corpo continua de onde estava.
	var off := PackedVector3Array()
	off.resize(KEYS.size())
	var pace := PackedVector3Array()
	pace.resize(KEYS.size())
	if not fresh:
		var was: PackedVector3Array = st.raw
		var had: PackedVector3Array = st.pace
		off = (st.off as PackedVector3Array).duplicate()
		var fade := exp(-dt / FADE)
		var hip_step := raw[HIP] - was[HIP]
		var hip_extra := Vector3.ZERO
		for k in KEYS.size():
			var n := KEYS[k]
			var step := raw[n] - was[n]
			var most := SPEED[k] * u * dt
			pace[k] = step / dt
			if swapped:
				# Na meia-volta as pernas e os braços trocam de lado: cada ponto segue de onde estava e chega aos poucos.
				off[k] -= step
				pace[k] = Vector3.ZERO
			elif step.length() > most:
				# Continua com a velocidade que tinha; o que o salto andou a mais vira sobra.
				var extra := (had[k] * dt).limit_length(most) - step
				off[k] += extra
				pace[k] = had[k]
				if k == 0:
					hip_extra = extra
			elif k < 2 and Biomech.on and (step - had[k] * dt).length() > PUSH[k] * u * dt * dt:
				# Massa não muda de velocidade num quadro: a bacia e o peito aceleram até onde o corpo consegue.
				var eased := had[k] * dt + (step - had[k] * dt).limit_length(PUSH[k] * u * dt * dt)
				off[k] += eased - step
				pace[k] = eased / dt
			elif k > 0 and hip_extra != Vector3.ZERO and (step - hip_step).length() < 0.6 * hip_step.length():
				# O corpo inteiro mudou de lugar: quem foi junto com a bacia volta junto com ela.
				off[k] += hip_extra
				pace[k] = had[k]
			off[k] *= fade
			if off[k].length() > CUT * u or off[k].length() < 0.0015 * u:
				off[k] = Vector3.ZERO
	# No instante do contato a mão e o pé estão no alvo: a sobra sai do caminho.
	var motion: Motion = f.get("motion")
	var touch := smoothstep(0.0, 1.0, motion.contact) if motion != null else 0.0
	var hitting := motion != null and motion.contact > 0.02
	# Quem bate chega ao alvo com o corpo inteiro: o atraso da bacia e do peito se desfaz durante a extensão, e não só na
	# mão, senão o braço teria de esticar para compensar.
	var sent := maxf(touch, smoothstep(0.35, 0.95, motion.travel)) if motion != null else 0.0
	var out := raw.duplicate()
	for k in KEYS.size():
		out[KEYS[k]] = raw[KEYS[k]] + off[k] * (1.0 - (sent if k < 2 else touch))
	var spine := raw[HIP].distance_to(raw[NECK])
	if out[NECK].distance_to(out[HIP]) > 0.001:
		out[NECK] = out[HIP] + out[HIP].direction_to(out[NECK]) * spine
	out[HEAD] = out[NECK] + (raw[HEAD] - raw[NECK])
	# --- Estalo: bacia e peito giram com velocidade máxima.
	var qp_s := qp
	var qc_s := qc
	# O atleta virou de lado no desenho (troca de base, giro, raspagem): a pose nova vale inteira.
	var turned := fresh
	if not fresh:
		if rad_to_deg((st.qp as Quaternion).angle_to(qp)) < FLIP:
			qp_s = _toward(st.qp, qp, deg_to_rad(TURN_PELVIS) * dt)
		else:
			turned = true
		if rad_to_deg((st.qc as Quaternion).angle_to(qc)) < FLIP:
			qc_s = _toward(st.qc, qc, deg_to_rad(TURN_CHEST) * dt)
		else:
			turned = true
	var upright := out[HIP].y > 2.2 * u and out[HIP].direction_to(out[NECK]).y > 0.55
	if Biomech.on and not turned and upright and not held and (motion == null or maxf(motion.windup, maxf(motion.travel, maxf(motion.contact, motion.recoil))) < 0.02):
		# O tronco tem inércia: na guarda ele não acompanha cada tranco da gravação.
		qc_s = (st.qc as Quaternion).slerp(qc_s, 1.0 - exp(-dt / CHEST_S))
	if upright:
		# A coluna torce até certo ponto: o que passa, a bacia acompanha e o peito devolve.
		var low := Basis(qp_s)
		var ahead := low.x
		var chest_way := Basis(qc_s).x.slide(low.y)
		if chest_way.length() > 0.3:
			var twist := ahead.signed_angle_to(chest_way.normalized(), low.y)
			var over := absf(twist) - deg_to_rad(TWIST)
			if over > 0.0:
				qp_s = Quaternion(low.y, signf(twist) * over * 0.6) * qp_s
				qc_s = Quaternion(low.y, -signf(twist) * over * 0.4) * qc_s
	var pelvis := to_world.basis * Basis(qp)
	var chest := to_world.basis * Basis(qc)
	var soles: Array[Vector3] = [raw[TO] - raw[AN], raw[TO + 1] - raw[AN + 1]]
	var pins: Array = []
	var lean: Vector3 = st.get("lean", Vector3.ZERO) if not fresh else Vector3.ZERO
	if Biomech.on:
		pins = _ground(f, st, fresh or turned or swapped, raw, out, soles, qp_s, pelvis, to_world, rig, motion, u, dt)
		var dizzy := maxf(float(rig.wince), 1.0 if rig.ko else 0.0)
		lean = _balance(lean, raw, out, pins, upright and not held, 1.0 - dizzy, motion, u, dt)
		var shift := lean * (1.0 - sent)
		out[HIP] += shift
		out[NECK] += shift
		out[HEAD] += shift
		for s in 2:
			var side := "n" if rig.dir * (1.0 if s == 0 else -1.0) > 0.0 else "f"
			out[WR + s] += shift * (1.0 - (touch if motion != null and motion.strike_side == side else 0.0))
	if upright:
		# Perna de apoio que não alcança o pé: antes de o pé sair de onde pisou, o calcanhar sobe e a bacia chega
		# mais perto dele. O soco que nasce do chão puxava a canela como elástico.
		var low := to_world.basis * Basis(qp_s)
		var sink := Vector3.ZERO
		for s in 2:
			var foot := soles[s]
			var toe := out[AN + s] + foot
			if toe.y > 0.14 * u or foot.length() < 0.2 * u:
				continue
			var hip := out[HIP] + low * (pelvis.inverse() * (raw[HP + s] - raw[HIP]))
			var reach := (rig.thigh_length + rig.shin_length) * u * (1.0 + STRETCH) * 0.998
			var near := Vector3(out[AN + s].x, maxf(out[AN + s].y, 0.0), out[AN + s].z)
			var heel := -foot
			var axis := heel.cross(hip - toe)
			if axis.length_squared() > 0.000001:
				near = toe + heel.rotated(axis.normalized(), minf(deg_to_rad(HEEL), heel.angle_to(hip - toe)))
			var gap := hip.distance_to(near) - reach
			if gap > 0.0:
				var chase := hip.direction_to(near) * gap
				if sent > 0.0 and pins.size() == 2:
					# Na chegada do golpe quem cede é o pé de trás, que arrasta na bola: puxar a bacia tiraria o punho do alvo.
					var drag := chase.slide(Vector3.UP) * sent
					out[AN + s] -= drag
					(pins[s] as Biomech.Foot).at -= drag
					chase *= 1.0 - sent
				sink += chase
		if sink != Vector3.ZERO:
			sink = sink.limit_length(SINK * u)
			out[HIP] += sink
			out[NECK] += sink
			out[HEAD] += sink
	var pelvis_s := to_world.basis * Basis(qp_s)
	var chest_s := to_world.basis * Basis(qc_s)
	var poles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var had_poles: Array = st.get("poles", []) if not fresh else []
	var had_feet: Array = st.get("feet", []) if not fresh else []
	var lifted := [false, false]
	var heels: Array[float] = [0.0, 0.0]
	var asides: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var arms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var elbows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var thighs: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var had_thighs: Array = st.get("thighs", []) if not fresh and not turned and not swapped else []
	var had_elbows: Array = st.get("elbows", []) if not fresh and not turned and not swapped else []
	var had_arms: Array = st.get("arms", []) if not fresh and not turned and not swapped else []
	_fitted = bool(f.get("locked", false))
	var had_aside: Array = st.get("asides", []) if not fresh and not turned and not swapped else []
	var had_heels: Array = st.get("heels", [0.0, 0.0]) if not fresh else []
	var pulls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for s in 2:
		var side := "n" if rig.dir * (1.0 if s == 0 else -1.0) > 0.0 else "f"
		var striking := hitting and motion.strike_side == side
		out[SH + s] = out[NECK] + chest_s * (chest.inverse() * (raw[SH + s] - raw[NECK]))
		out[HP + s] = out[HIP] + pelvis_s * (pelvis.inverse() * (raw[HP + s] - raw[HIP]))
		# --- Braço. Nem a mão nem o cotovelo entram na lona.
		out[WR + s].y = maxf(out[WR + s].y, 0.0)
		var upper := rig.upper_arm * rig.reach_k * u
		var fore := rig.forearm * rig.reach_k * u
		var had_pole: Vector3 = had_poles[s] if had_poles.size() == 4 and not turned else Vector3.ZERO
		var aim := Vector3.ZERO
		if Biomech.on and not bool(f.get("locked", false)):
			# O ombro e o cotovelo só vão até onde a junta deixa. A mão fica no alvo.
			var line := out[SH + s].direction_to(out[WR + s])
			var drawn := (raw[EL + s] - raw[SH + s]).slide(raw[SH + s].direction_to(raw[WR + s]))
			if drawn.length() > 0.06 * u and drawn.slide(line).length() > 0.02 * u:
				var way := drawn.slide(line).normalized()
				var inv := chest_s.transposed()
				var out_side := 1.0 if s == 0 else -1.0
				var mat := minf(maxf(raw[EL + s].y, 0.0), REST * u)
				# A mão que o ombro não alcança sai de trás do corpo aos poucos; a que bate fica no caminho do golpe.
				var pull := Vector3.ZERO
				if not striking:
					pull = Biomech.hand(inv, out[SH + s], out[WR + s], way, upper, fore, out_side, had_pole, mat, u) - out[WR + s]
				pulls[s] = (st.pulls[s] as Vector3).lerp(pull, 1.0 - exp(-dt / 0.06)) if not fresh and st.has("pulls") else pull
				out[WR + s] += pulls[s]
				line = out[SH + s].direction_to(out[WR + s])
				way = drawn.slide(line).normalized()
				aim = Biomech.elbow(inv, out[SH + s], out[WR + s], way, upper, fore, out_side, had_pole, mat)
				if aim != way and motion != null and motion.strike_side == side:
					# O caminho do golpe já foi resolvido até o alvo: mexer no cotovelo aqui tiraria o punho dele.
					aim = way.slerp(aim, 1.0 - sent) if way.dot(aim) > -0.98 else (way if sent > 0.5 else aim)
				if aim.is_equal_approx(way):
					aim = Vector3.ZERO
		if not striking and out[SH + s].distance_to(out[WR + s]) < FOLD * upper:
			out[WR + s] = out[SH + s] + folded(had_arms[s] if had_arms.size() == 2 else Vector3.ZERO, out[WR + s] - out[SH + s], FOLD * upper, dt)
			aim = Vector3.ZERO
		var arm := _limb(raw[SH + s], raw[EL + s], raw[WR + s], out[SH + s], out[WR + s], upper, fore,
			lerpf(ARM_STRETCH, REACH, smoothstep(0.12, 1.0, touch)) if striking and motion.part == "a" else ARM_STRETCH, had_pole, Vector3.ZERO, dt, u, true, aim)
		out[EL + s] = arm[0]
		out[WR + s] = arm[1]
		if not striking and had_elbows.size() == 2:
			# O braço gira no ombro até tantos graus por quadro. Com a mão junto do ombro o cotovelo podia aparecer do outro
			# lado do corpo de um quadro para o outro; a mão cede um pouco e volta para o alvo em seguida.
			var had_way: Vector3 = had_elbows[s]
			var bone := out[EL + s] - out[SH + s]
			var bent := had_way.angle_to(bone)
			var most := deg_to_rad(ARM_SWING) * dt
			if bent > most and bent < PI - 0.01:
				var fore_len := out[EL + s].distance_to(out[WR + s])
				out[EL + s] = out[SH + s] + had_way.normalized().slerp(bone.normalized(), most / bent) * bone.length()
				out[EL + s].y = maxf(out[EL + s].y, minf(maxf(raw[EL + s].y, 0.0), REST * u))
				out[WR + s] = out[EL + s] + out[EL + s].direction_to(out[WR + s]) * fore_len
				poles[s] = (out[EL + s] - out[SH + s]).slide(out[SH + s].direction_to(out[WR + s])).normalized()
		elbows[s] = out[EL + s] - out[SH + s]
		arms[s] = out[WR + s] - out[SH + s]
		poles[s] = arm[2]
		# --- Perna.
		var foot := soles[s]
		var thigh_len := rig.thigh_length * u
		var shin_len := rig.shin_length * u
		var slack := REACH if striking and motion.part in ["l", "k"] else STRETCH
		var hip := out[HP + s]
		var ankle := out[AN + s]
		var ankle_at := ankle
		var toe := ankle + foot
		ankle.y = maxf(ankle.y, 0.0)
		var reach := (thigh_len + shin_len) * (1.0 + slack) * 0.998
		if upright and hip.distance_to(ankle) > reach and toe.y < 0.14 * u and foot.length() > 0.2 * u:
			# A perna de apoio não alcança: a ponta do pé fica onde pisou e o calcanhar sobe.
			var heel := -foot
			var axis := heel.cross(hip - toe)
			if axis.length_squared() > 0.000001:
				axis = axis.normalized()
				var limit := minf(deg_to_rad(HEEL), heel.angle_to(hip - toe))
				for n in 7:
					ankle = toe + heel.rotated(axis, limit * float(n + 1) / 7.0)
					if hip.distance_to(ankle) <= reach:
						break
				lifted[s] = true
				# Ainda falta: o pé fica onde pisou e a perna cede o que resta, até um limite.
				slack = maxf(slack, minf(PLANTED, hip.distance_to(ankle) / (thigh_len + shin_len) - 0.998))
		var leg := _limb(raw[HP + s], raw[KN + s], raw[AN + s], hip, ankle, thigh_len, shin_len, slack, had_poles[2 + s] if had_poles.size() == 4 and not turned else Vector3.ZERO, pelvis_s.z, dt, u, true)
		out[KN + s] = leg[0]
		out[AN + s] = leg[1]
		poles[2 + s] = leg[2]
		if not upright and not striking and had_thighs.size() == 2:
			# Com o calcanhar junto da bacia a linha da perna vira de lado num instante, e o joelho dava a volta por cima do
			# corpo. No chão a coxa gira até tantos graus por quadro e a canela segue o joelho.
			var had_way: Vector3 = had_thighs[s]
			var bone := out[KN + s] - hip
			var bent := had_way.angle_to(bone)
			var most := deg_to_rad(THIGH_SWING) * dt
			if bent > most and bent < PI - 0.01:
				# O rumo certo é o da pose, que já veio freada: é para lá que a coxa gira, e não para onde o giro ia passar.
				var goal := raw[KN + s] - raw[HP + s]
				var far := had_way.angle_to(goal)
				var shin_now := out[KN + s].distance_to(out[AN + s])
				var tip := out[AN + s]
				out[KN + s] = hip + (goal.normalized() if far <= most or far > PI - 0.01 else had_way.normalized().slerp(goal.normalized(), most / far)) * bone.length()
				out[KN + s].y = maxf(out[KN + s].y, minf(maxf(raw[KN + s].y, 0.0), REST * u))
				out[AN + s] = out[KN + s] + out[KN + s].direction_to(tip) * shin_now
				out[AN + s].y = maxf(out[AN + s].y, 0.0)
				poles[2 + s] = (out[KN + s] - hip).slide(hip.direction_to(out[AN + s])).normalized()
				leg[2] = poles[2 + s]
				ankle_at = out[AN + s]
		thighs[s] = out[KN + s] - hip
		# --- Pé.
		var length := foot.length()
		var way := (toe - ankle).normalized() if lifted[s] else (foot / length if length > 0.0001 else pelvis_s.x)
		if not lifted[s] and length > 0.0001:
			var shin := out[KN + s].direction_to(out[AN + s])
			var face := (leg[2] as Vector3).slide(shin)
			var flat := way.slide(shin)
			if face.length() > 0.2:
				# O peito do pé estica até quase a linha da canela, não além: de joelhos, a ponta do pé não aponta para o alto.
				var beyond := way.dot(face.normalized()) + PLANTAR
				if beyond < 0.0:
					way = (way - face.normalized() * beyond).normalized()
					flat = way.slide(shin)
		if length > 0.0001:
			# Pé de curupira: a ponta não vira mais do que o quadril, o joelho e o tornozelo juntos deixam.
			var hint: Vector3 = to_world.basis * (body._limb[Body3D.side_bone(s, Body3D.P_SHIN)][2] as Vector3)
			var held_toe := out[AN + s] + way * length
			for n in 2:
				var turned_way := _foot_way(way, hint, raw, out, s, pelvis_s.x, upright and out[AN + s].y < 0.45 * u and raw[TO + s].y < 0.30 * u)
				if turned_way.is_equal_approx(way):
					break
				way = turned_way
				if not upright or held_toe.y > 0.14 * u:
					break
				# A ponta que está na lona não sai do lugar: quem gira em volta dela é o calcanhar, como num pivô.
				var pivot := _limb(raw[HP + s], raw[KN + s], raw[AN + s], hip, held_toe - way * length, thigh_len, shin_len, slack, leg[2], pelvis_s.z, dt, u, true)
				out[KN + s] = pivot[0]
				out[AN + s] = pivot[1]
				poles[2 + s] = pivot[2]
		# O que o calcanhar e o pivô tiram o tornozelo do lugar entra e sai aos poucos: ao passar de ajoelhado para em pé
		# essas regras ligam de um quadro para o outro, e o joelho saltava um palmo.
		var aside := out[AN + s] - ankle_at
		if had_aside.size() == 2 and not striking:
			var was_aside: Vector3 = had_aside[s]
			var eased := was_aside + (aside - was_aside).limit_length(ASIDE_V * u * dt)
			if eased.distance_squared_to(aside) > 0.000001 * u * u:
				aside = eased
				var calm := _limb(raw[HP + s], raw[KN + s], raw[AN + s], hip, ankle_at + aside, thigh_len, shin_len, slack, had_poles[2 + s] if had_poles.size() == 4 and not turned else Vector3.ZERO, pelvis_s.z, dt, u, true)
				out[KN + s] = calm[0]
				out[AN + s] = calm[1]
				poles[2 + s] = calm[2]
		asides[s] = aside
		feet[s] = way
		out[TO + s] = out[AN + s] + way * length
		if out[TO + s].y < 0.0:
			# A ponta do pé pousa na lona para o lado em que já apontava. Com o pé quase a prumo, só zerar a altura e
			# refazer o comprimento devolvia a ponta para baixo da lona.
			var drop := minf(maxf(out[AN + s].y, 0.0), length)
			var level := Vector3(way.x, 0.0, way.z)
			if level.length_squared() < 0.0001:
				level = Vector3(pelvis_s.x.x, 0.0, pelvis_s.x.z)
			out[TO + s] = out[AN + s] + level.normalized() * sqrt(maxf(0.0, length * length - drop * drop)) + Vector3.DOWN * drop
			var shin := out[KN + s].direction_to(out[AN + s])
			if absf(shin.y) < 0.8:
				# Com a perna deitada, achatar a ponta pode virar o pé em volta da canela: ele tomba para o lado que o tornozelo deixa.
				var hint: Vector3 = to_world.basis * (body._limb[Body3D.side_bone(s, Body3D.P_SHIN)][2] as Vector3)
				var side_way := _laid(way, _front(hint, raw, out, s, shin), out[HP + s].direction_to(out[KN + s]), shin, -maxf(out[AN + s].y, 0.0) / length)
				# Nenhum giro resolve (de joelhos, com a ponta embaixo): quem sobe é o calcanhar, e os dedos ficam na lona.
				# Ele sobe e desce aos poucos: caindo de um quadro para o outro, levava o joelho junto.
				var tip_way := side_way if side_way != Vector3.ZERO else way
				var lift := minf(-way.y * length - maxf(out[AN + s].y, 0.0), HEEL_UP * u) if side_way == Vector3.ZERO and not upright and way.y < 0.0 else 0.0
				if had_heels.size() == 2:
					lift = move_toward(float(had_heels[s]), lift, HEEL_RISE * u * dt)
				if side_way != Vector3.ZERO or lift > 0.0005 * u:
					if lift > 0.0005 * u:
						heels[s] = lift
						var up_ankle := Vector3(out[AN + s].x, maxf(out[AN + s].y, 0.0) + lift, out[AN + s].z)
						var heeled := _limb(raw[HP + s], raw[KN + s], raw[AN + s], hip, up_ankle, thigh_len, shin_len, slack, poles[2 + s], pelvis_s.z, dt, u, true)
						out[KN + s] = heeled[0]
						out[AN + s] = heeled[1]
						poles[2 + s] = heeled[2]
					out[TO + s] = out[AN + s] + tip_way * length
					out[TO + s].y = maxf(out[TO + s].y, 0.0)
			feet[s] = out[AN + s].direction_to(out[TO + s])
		# O pé vira até tantos graus por quadro. O freio é o último: antes do limite do tornozelo e da lona ele brigava com
		# os dois, e o pé de quem está de joelhos ia e voltava sem nunca assentar. Em pé, com a ponta na lona, o calcanhar
		# gira em volta dela, rápido como for: frear esse giro arrastaria a ponta.
		if had_feet.size() == 2 and (had_feet[s] as Vector3) != Vector3.ZERO and length > 0.0001 and (not upright or raw[TO + s].y > 0.03 * u):
			var before: Vector3 = had_feet[s]
			var now := out[AN + s].direction_to(out[TO + s])
			var bent := before.angle_to(now)
			var most := deg_to_rad(FOOT_TURN) * dt
			if _fitted and out[TO + s].y > 0.10 * u:
				# Pé solto no ar, no chão: ele se ajeita sem pressa. Entre dois giros que servem para o tornozelo ele ia e voltava.
				most = minf(most, maxf(bent * (1.0 - exp(-dt / FOOT_CALM)), deg_to_rad(0.2)))
			if bent > most and bent < PI - 0.01 and (not upright or bent < deg_to_rad(FLIP)):
				var slow := before.slerp(now, most / bent).normalized()
				var least := -clampf(out[AN + s].y / length, 0.0, 1.0)
				if slow.y < least:
					# Por baixo não dá: a ponta roda rente à lona.
					var flat := Vector2(before.x, before.z)
					var goal := Vector2(now.x, now.z)
					if flat.length() > 0.05 and goal.length() > 0.05:
						flat = flat.normalized().rotated(clampf(flat.angle_to(goal), -most, most)) * sqrt(maxf(0.0, 1.0 - least * least))
						slow = Vector3(flat.x, least, flat.y)
					else:
						slow = now
				out[TO + s] = out[AN + s] + slow * length
				feet[s] = slow
	var angle := spin * (1.0 - smoothstep(0.0, 1.0, spin_t / TURN_S)) if spin != 0.0 else 0.0
	if absf(angle) < 0.002:
		angle = 0.0
		spin = 0.0
	f.steady = {"tick": tick, "raw": raw, "pace": pace, "off": off, "qp": qp_s, "qc": qc_s, "poles": poles, "feet": feet, "heels": heels, "asides": asides, "arms": arms, "elbows": elbows, "thighs": thighs, "dir": rig.dir, "spin": spin, "spin_t": spin_t, "pins": pins, "lean": lean, "pulls": pulls}
	var moved := angle != 0.0 or qp_s.angle_to(qp) > 0.002 or qc_s.angle_to(qc) > 0.002
	if not moved:
		for n in LooseBody.COUNT:
			if out[n].distance_squared_to(raw[n]) > 0.00001 * u * u:
				moved = true
				break
	for s in 2:
		if not moved:
			# Nada saiu do lugar, mas a frente da perna ainda precisa acompanhar o pé.
			var hint: Vector3 = to_world.basis * (body._limb[Body3D.side_bone(s, Body3D.P_SHIN)][2] as Vector3)
			var shin := out[KN + s].direction_to(out[AN + s])
			moved = hint.slide(shin).angle_to(out[AN + s].direction_to(out[TO + s]).slide(shin)) > deg_to_rad(LEG_EASE + 1.0)
	if not moved:
		f.shown = out
		return false
	var took := PackedVector3Array()
	took.resize(LooseBody.COUNT + 5)
	for n in LooseBody.COUNT:
		took[n] = out[n] - raw[n]
	took[LooseBody.COUNT + 4] = Vector3(angle, 0.0, 0.0)
	# Na fita o giro vai no mundo: a reprise pode mostrar a luta do outro lado.
	var turn := to_world.basis.get_rotation_quaternion()
	var dp := turn * (qp_s * qp.inverse()) * turn.inverse()
	var dc := turn * (qc_s * qc.inverse()) * turn.inverse()
	took[LooseBody.COUNT] = Vector3(dp.x, dp.y, dp.z)
	took[LooseBody.COUNT + 1] = Vector3(dp.w, 0.0, 0.0)
	took[LooseBody.COUNT + 2] = Vector3(dc.x, dc.y, dc.z)
	took[LooseBody.COUNT + 3] = Vector3(dc.w, 0.0, 0.0)
	f.steadied = took
	if angle != 0.0:
		# A meia-volta entra por último e vai na fita como ângulo, e não ponto a ponto.
		var facing := to_world.basis.get_rotation_quaternion()
		var yaw := facing.inverse() * Quaternion(Vector3.UP, angle) * facing
		out = _spun(out, angle)
		qp_s = yaw * qp_s
		qc_s = yaw * qc_s
	f.shown = out
	_apply(f, body, back, raw, out, qp_s, qc_s)
	return true


## O mesmo limite, só do tornozelo: `front` é a frente da canela já sem a parte ao longo dela.
static func ankle_way(way: Vector3, front: Vector3, thigh: Vector3, shin: Vector3) -> Vector3:
	var flat := way.slide(shin)
	if flat.length() > 0.3 and front.length() > 0.0001:
		var most := _foot_room(thigh, shin)
		var off := front.signed_angle_to(flat, shin)
		if absf(off) > most:
			return way.rotated(shin, signf(off) * most - off)
	return way


## Para onde o pé pode apontar: até `ANKLE_TWIST` da frente que a canela tem na malha, depois de a perna acompanhar o que
## consegue (`_fronts`), e até `HIP_TWIST` da frente da bacia no pé de apoio (`planted`).
static func _foot_way(way: Vector3, hint: Vector3, raw: PackedVector3Array, out: PackedVector3Array, s: int, ahead: Vector3, planted: bool) -> Vector3:
	var shin := out[KN + s].direction_to(out[AN + s])
	way = ankle_way(way, _front(hint, raw, out, s, shin), out[HP + s].direction_to(out[KN + s]), shin)
	if planted:
		var level := way * Vector3(1, 0, 1)
		ahead = ahead * Vector3(1, 0, 1)
		if level.length() > 0.3 and ahead.length() > 0.5:
			var turn := ahead.signed_angle_to(level, Vector3.UP)
			if absf(turn) > deg_to_rad(HIP_TWIST):
				# Com a canela deitada (o joelho ainda no chão, ou saindo dele) os dedos ficam para trás: é o peito do pé na
				# lona, não o pé virado. A regra entra conforme a canela sobe.
				way = way.rotated(Vector3.UP, (signf(turn) * deg_to_rad(HIP_TWIST) - turn) * smoothstep(0.45, 0.80, -shin.y))
	return way.normalized()


## A frente da canela na malha, sem a parte ao longo dela, depois de o joelho sair do lugar (como em `_apply`).
static func _front(hint: Vector3, raw: PackedVector3Array, out: PackedVector3Array, s: int, shin: Vector3) -> Vector3:
	var moved := (out[HP + s] + out[AN + s]) * 0.5 - out[KN + s] - (raw[HP + s] + raw[AN + s]) * 0.5 + raw[KN + s]
	return (hint - moved * 2.5).slide(shin)


## O pé da perna deitada, girado em volta da canela só até a ponta sair da lona (`least` é a descida que ainda cabe).
## Zero quando nenhum giro que o tornozelo deixa resolve.
static func _laid(way: Vector3, front: Vector3, thigh: Vector3, shin: Vector3, least: float) -> Vector3:
	if way.slide(shin).length() < 0.3 or front.length() < 0.0001:
		return Vector3.ZERO
	var most := _foot_room(thigh, shin)
	var off := front.signed_angle_to(way.slide(shin), shin)
	for n in range(1, 25):
		for sense: float in [1.0, -1.0]:
			var turn := sense * deg_to_rad(6.0) * n
			if absf(off + turn) > most + 0.001 or way.rotated(shin, turn).y < least:
				continue
			var short := turn - sense * deg_to_rad(6.0)
			for m in 5:
				var half := (short + turn) * 0.5
				if way.rotated(shin, half).y < least:
					short = half
				else:
					turn = half
			return way.rotated(shin, turn)
	return Vector3.ZERO


## Os pés na lona (`Biomech.Foot`): tira de `out` o deslize e devolve o estado de cada pé. `soles` ganha o calcanhar que
## sobe no meio do passo. O pé que chuta e o corpo deitado ficam por conta da pose do lance.
static func _ground(_f: Dictionary, st: Dictionary, fresh: bool, raw: PackedVector3Array, out: PackedVector3Array, soles: Array[Vector3], qp: Quaternion,
		pelvis: Basis, to_world: Transform3D, rig: Rig2D, motion: Motion, u: float, dt: float) -> Array:
	var pins: Array = st.get("pins", [])
	var began := fresh or pins.size() != 2
	if began:
		pins = [Biomech.Foot.new(), Biomech.Foot.new()]
	var up := out[HIP].y > 1.55 * u and out[HIP].direction_to(out[NECK]).y > -0.15
	var goals: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var down: Array[bool] = [false, false]
	var tight: Array[bool] = [false, false]
	var turned := to_world.basis * Basis(qp)
	var legs := (rig.thigh_length + rig.shin_length) * u
	var busy := false
	var firm := false
	var landed := false
	for s in 2:
		var side := "n" if rig.dir * (1.0 if s == 0 else -1.0) > 0.0 else "f"
		var kicks := motion != null and motion.strike_side == side and motion.part in ["l", "k"]
		busy = busy or motion != null and motion.strike_side == side and maxf(motion.windup, maxf(motion.drive, motion.contact)) > 0.05
		landed = landed or motion != null and motion.strike_side == side and motion.contact > 0.02
		firm = firm or motion != null and motion.strike_side == side and (motion.contact > 0.05 or motion.travel > 0.45)
		goals[s] = out[AN + s] + soles[s]
		var ankle := out[AN + s].y
		down[s] = up and not kicks and goals[s].y < Biomech.GROUNDED * u and ankle > goals[s].y - 0.10 * u and ankle < 0.56 * u and out[HIP].y > ankle + 0.8 * u
		if began:
			(pins[s] as Biomech.Foot).start(goals[s], down[s])
		var hip := out[HIP] + turned * (pelvis.inverse() * (raw[HP + s] - raw[HIP]))
		tight[s] = hip.distance_to((pins[s] as Biomech.Foot).at - soles[s]) > legs * 1.05
	if began:
		return pins
	var spots := Biomech.feet(pins, goals, down, tight, busy, firm, dt, u, landed)
	for s in 2:
		var pin: Biomech.Foot = pins[s]
		if pin.peel > 0.0:
			var sole := soles[s]
			var flat := Vector3(sole.x, 0.0, sole.z)
			if flat.length_squared() > 0.0001:
				var most := deg_to_rad(PEEL) * pin.peel
				var pitch := asin(clampf(-sole.y / sole.length(), -1.0, 1.0))
				if pitch < most:
					soles[s] = (flat.normalized() * cos(most) + Vector3.DOWN * sin(most)) * sole.length()
		out[AN + s] = spots[s] - soles[s]
	return pins


## Quanto a bacia anda para o peso cair entre os pés. Entra e sai devagar: é o corpo se ajeitando, não um puxão.
static func _balance(was: Vector3, raw: PackedVector3Array, out: PackedVector3Array, pins: Array, alone: bool, sober: float, motion: Motion, u: float, dt: float) -> Vector3:
	var goal := Vector3.ZERO
	if alone and pins.size() == 2 and sober > 0.0:
		var one: Biomech.Foot = pins[0]
		var two: Biomech.Foot = pins[1]
		if one.mode != Biomech.Foot.FREE and two.mode != Biomech.Foot.FREE:
			var center := Biomech.mass_center(raw) + out[HIP] - raw[HIP]
			var hit := 0.0 if motion == null else clampf(maxf(motion.drive, motion.contact), 0.0, 1.0)
			var a := one.at.lerp(out[AN], 0.5)
			var b := two.at.lerp(out[AN + 1], 0.5)
			goal = Biomech.balance(center, a, b, lerpf(0.52, 0.95, hit), 0.50 * u) * sober
	return was.lerp(goal.limit_length(BALANCE * u), 1.0 - exp(-dt / BALANCE_S))


## O que o passo guardou do quadro anterior, girado em torno da bacia: é a mesma pose vista depois da meia-volta.
static func _turned_state(st: Dictionary, to_world: Transform3D, angle: float) -> Dictionary:
	var out := st.duplicate()
	var raw: PackedVector3Array = (st.raw as PackedVector3Array).duplicate()
	var off: PackedVector3Array = (st.off as PackedVector3Array).duplicate()
	var pace: PackedVector3Array = (st.pace as PackedVector3Array).duplicate()
	var pivot := raw[HIP] + off[0]
	for n in raw.size():
		raw[n] = pivot + (raw[n] - pivot).rotated(Vector3.UP, angle)
	for k in off.size():
		off[k] = off[k].rotated(Vector3.UP, angle)
		pace[k] = pace[k].rotated(Vector3.UP, angle)
	var facing := to_world.basis.get_rotation_quaternion()
	var yaw := facing.inverse() * Quaternion(Vector3.UP, angle) * facing
	out.raw = raw
	out.off = off
	out.pace = pace
	out.qp = yaw * (st.qp as Quaternion)
	out.qc = yaw * (st.qc as Quaternion)
	for key: String in ["poles", "feet"]:
		var kept: Array = []
		for v: Vector3 in (st.get(key, []) as Array):
			kept.append(v.rotated(Vector3.UP, angle))
		out[key] = kept
	return out


## De pé, com o tronco para cima.
static func _stands(p: PackedVector3Array, u: float) -> bool:
	return p[HIP].y > 2.2 * u and p[HIP].direction_to(p[NECK]).y > 0.55


## No chão e no clinch o encaixe já freou os membros e abriu espaço entre os corpos: mais atraso aqui os punha de volta
## dentro do outro.
static var _fitted := false


## Um membro de dois ossos: da raiz ao fim, com o comprimento do atleta e a dobra para o lado certo.
## Devolve [meio, fim, direção da dobra]. `side`: o eixo dos quadris, de onde sai a frente do joelho (zero no braço).
static func _limb(root0: Vector3, mid0: Vector3, tip0: Vector3, root: Vector3, tip: Vector3, a: float, b: float, slack: float, before: Vector3, side: Vector3, dt: float, u: float, floor := false, aim := Vector3.ZERO) -> Array:
	var la := root0.distance_to(mid0)
	var lb := mid0.distance_to(tip0)
	# A folga do golpe é para alcançar: encolher, nem quem bate encolhe.
	var ta := clampf(la, a * (1.0 - STRETCH), a * (1.0 + slack))
	var tb := clampf(lb, b * (1.0 - STRETCH), b * (1.0 + slack))
	# Com os ossos acertados o membro pode ficar curto para o alvo: antes de tirar a mão ou o pé do lugar, cada
	# osso cresce até onde pode, primeiro o que estava mais encolhido e depois os dois por igual. Dar tudo a um só fazia o
	# joelho ir e voltar a cada quadro quando os dois estavam quase iguais.
	var need := root.distance_to(tip) * 1.002
	if need > ta + tb:
		var even := need / (a + b)
		if a * even < ta:
			tb = need - ta
		elif b * even < tb:
			ta = need - tb
		else:
			ta = a * even
			tb = b * even
		if ta > a * (1.0 + slack):
			ta = a * (1.0 + slack)
			tb = need - ta
		if tb > b * (1.0 + slack):
			tb = b * (1.0 + slack)
			ta = clampf(need - tb, ta, a * (1.0 + slack))
	var line0 := root0.direction_to(tip0)
	var pole := (mid0 - root0).slide(line0)
	var bent := pole.length() > 0.10 * u
	var line := root.direction_to(tip)
	var wrong := 0.0
	if side != Vector3.ZERO and bent:
		# Joelho ao contrário: a canela dobra para a frente da coxa. A frente da coxa sai do eixo dos quadris.
		var thigh := root0.direction_to(mid0)
		var shin := mid0.direction_to(tip0)
		var flex := thigh.angle_to(shin)
		if flex > deg_to_rad(18.0) and absf(thigh.dot(side)) < 0.85:
			var ahead := side.slide(thigh).normalized().cross(thigh)
			# Aos poucos, e não de uma vez: no limiar, o joelho pulava entre as duas respostas a cada quadro.
			wrong = smoothstep(0.02, 0.30, shin.slide(thigh).normalized().dot(ahead)) * smoothstep(deg_to_rad(18.0), deg_to_rad(28.0), flex)
	# Para onde o joelho deve apontar, visto da linha do quadril ao tornozelo.
	var front := side.slide(line).normalized().cross(line) if side != Vector3.ZERO and absf(line.dot(side)) < 0.85 else Vector3.ZERO
	if front == Vector3.ZERO:
		wrong = 0.0
	var want := pole.normalized() if bent else Vector3.ZERO
	if wrong > 0.0:
		var own := want.slide(line).normalized()
		want = _swing(own, front, line, own.angle_to(front) * wrong) if own != Vector3.ZERO else front
	# A dobra que a junta deixa, quando a da pose não serve.
	if aim != Vector3.ZERO:
		want = aim
	if want != Vector3.ZERO:
		want = want.slide(line)
		want = want.normalized() if want.length() > 0.001 else Vector3.ZERO
	var shown := want
	# Quase esticado, o membro mal diz para que lado dobra: aí a dobra muda devagar, e o joelho em pé não fica procurando.
	var rate := deg_to_rad(POLE) * dt * lerpf(1.0 if _fitted else 0.12, 1.0, smoothstep(0.10 * u, 0.40 * u, pole.length()))
	if before != Vector3.ZERO:
		var kept := before.slide(line)
		if kept.length() > 0.001:
			kept = kept.normalized()
			if want == Vector3.ZERO:
				# Membro esticado não diz para onde dobra: vale o lado em que estava.
				shown = kept
			else:
				shown = _swing(kept, want, line, rate)
	if shown == Vector3.ZERO:
		shown = line.cross(Vector3.UP if absf(line.y) < 0.9 else Vector3.RIGHT).normalized()
	if floor:
		# Com a lona por perto a dobra só vai até o joelho encostar nela, e troca de lado por cima. O pedido que passaria
		# por baixo para no contato: antes ele descia 25 graus, voltava em degraus e o joelho tremia sem parar.
		var up := Vector3.UP.slide(line)
		if up.length() > 0.05:
			var top := up.normalized()
			var high: Vector3 = Motion.solve(root, root + line * ta + top * 0.1 * u, tip, top, ta, tb, 0.04, 1.0)[0]
			var center := root + line * (high - root).dot(line)
			var tall := (high - center).length() * up.length()
			var rise := (minf(maxf(mid0.y, 0.0), REST * u) - center.y) / maxf(tall, 0.0001)
			if rise > -1.0:
				var most := acos(clampf(rise, -1.0, 1.0))
				var across := line.cross(top)
				var ask := want if want != Vector3.ZERO else shown
				var goal := atan2(ask.dot(across), ask.dot(top))
				var turn := clampf(goal, -most, most)
				var kept := before.slide(line)
				if before != Vector3.ZERO and kept.length() > 0.001:
					turn = move_toward(clampf(atan2(kept.dot(across), kept.dot(top)), -most, most), turn, rate)
				shown = ask if absf(turn - goal) < 0.0005 else top * cos(turn) + across * sin(turn)
	var same := aim == Vector3.ZERO and not (floor and mid0.y < 0.0) and wrong <= 0.0 and (shown == want or want == Vector3.ZERO and before == Vector3.ZERO) and absf(ta - la) < 0.0005 * u and absf(tb - lb) < 0.0005 * u and root.distance_squared_to(root0) < 0.000001 * u * u and tip.distance_squared_to(tip0) < 0.000001 * u * u
	if same:
		return [mid0, tip0, shown]
	var solved := Motion.solve(root, root + line * ta + shown * 0.1 * u, tip, shown, ta, tb, 0.04, 1.0)
	# Joelho e cotovelo têm espessura: de joelhos a junta descansa um pouco acima da lona. Se a pose do lance já a
	# trazia mais baixa, vale a altura dela.
	var ground := minf(maxf(mid0.y, 0.0), REST * u) if floor else 0.0
	if floor and (solved[0] as Vector3).y < ground:
		# A dobra já girou em volta da perna até onde dava; se nem no alto ela sai da lona, o joelho encosta.
		solved[0] = Vector3((solved[0] as Vector3).x, ground, (solved[0] as Vector3).z)
	return [solved[0], solved[1], shown]


## Para onde olham a frente da coxa e a da canela na malha, depois de acompanharem o pé: quem vira o pé vira a perna.
static func _fronts(thigh_front: Vector3, shin_front: Vector3, hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3) -> Array[Vector3]:
	var thigh := hip.direction_to(knee)
	var shin := knee.direction_to(ankle)
	var flat := ankle.direction_to(toe).slide(shin)
	var front := shin_front.slide(shin)
	# Sem a parte ao longo do osso: a canela da malha ainda muda um pouco de rumo depois (`Human3D.settle`), e uma frente
	# quase paralela a ela dava meia-volta com essa mudança.
	if thigh_front.slide(thigh).length() > 0.0001:
		thigh_front = thigh_front.slide(thigh)
	if front.length() < 0.0001:
		return [thigh_front, shin_front]
	if flat.length() < 0.3:
		return [thigh_front, front]
	var off := front.signed_angle_to(flat, shin)
	var free := _loose_leg(thigh, shin)
	var give := clampf(absf(off) - deg_to_rad(LEG_EASE), 0.0, deg_to_rad(LEG_TWIST) * free)
	var rest := clampf(absf(off) - give - deg_to_rad(LEG_EASE), 0.0, deg_to_rad(lerpf(SHIN_BENT, SHIN_TWIST, free)))
	return [thigh_front.rotated(thigh, signf(off) * give * 0.8), front.rotated(shin, signf(off) * (give + rest))]


## Quanto a ponta do pé vira para cada lado da frente do joelho, em radianos: tornozelo, canela e quadril somados.
static func _foot_room(thigh: Vector3, shin: Vector3) -> float:
	var free := _loose_leg(thigh, shin)
	return deg_to_rad(ANKLE_TWIST + lerpf(SHIN_BENT, SHIN_TWIST, free) + LEG_TWIST * free)


## 1 com a perna quase esticada, 0 com o joelho dobrado.
static func _loose_leg(thigh: Vector3, shin: Vector3) -> float:
	return 1.0 - smoothstep(deg_to_rad(14.0), deg_to_rad(46.0), thigh.angle_to(shin))


## Veste a malha com a pose firmada, como `Apart._apply`: troncos, membros, coluna, mãos e caixa.
static func _apply(f: Dictionary, body: Human3D, back: Transform3D, raw: PackedVector3Array, out: PackedVector3Array, qp: Quaternion, qc: Quaternion) -> void:
	var from := PackedVector3Array()
	var p := PackedVector3Array()
	for n in LooseBody.COUNT:
		from.append(back * raw[n])
		p.append(back * out[n])
	var tp: Transform3D = body._world[Body3D.B_PELVIS]
	var tc: Transform3D = body._world[Body3D.B_CHEST]
	var th: Transform3D = body._world[Body3D.B_HEAD]
	body.pose_block(Body3D.B_PELVIS, p[HIP], Basis(qp), tp.basis.get_scale())
	body.pose_block(Body3D.B_CHEST, p[NECK], Basis(qc), tc.basis.get_scale())
	# A cabeça acompanha o peito quando ele gira muito (a meia-volta): sem isso ela olhava para trás durante o giro.
	var head_turn := qc * tc.basis.get_rotation_quaternion().inverse()
	var much := smoothstep(deg_to_rad(15.0), deg_to_rad(40.0), head_turn.get_angle())
	body.pose_block(Body3D.B_HEAD, p[HEAD], Basis(Quaternion.IDENTITY.slerp(head_turn, much) * th.basis.get_rotation_quaternion()), th.basis.get_scale())
	for s in 2:
		for arm: bool in [true, false]:
			var first := Body3D.side_bone(s, Body3D.P_UARM if arm else Body3D.P_THIGH)
			var a := (SH if arm else HP) + s
			var m := (EL if arm else KN) + s
			var e := (WR if arm else AN) + s
			# A dobradiça acompanha o joelho ou o cotovelo que saiu do lugar.
			var had := (from[a] + from[e]) * 0.5 - from[m]
			var has := (p[a] + p[e]) * 0.5 - p[m]
			var turn := (has - had) * (4.0 if arm else -2.5)
			var upper: Array = body._limb[first]
			var lower: Array = body._limb[first + 1]
			var one := (upper[2] as Vector3) + turn
			var two := (lower[2] as Vector3) + turn
			if not arm:
				var ways := _fronts(one, two, p[a], p[m], p[e], p[TO + s])
				one = ways[0]
				two = ways[1]
			body.pose_limb(first, p[a], p[m], one, upper[3])
			body.pose_limb(first + 1, p[m], p[e], two, lower[3])
			if not arm:
				body.pose_foot(s, p[e], p[TO + s])
	var hip_off := p[HIP] - from[HIP]
	var head_off := p[HEAD] - from[HEAD]
	var kept: Array = f.get("settled", [Vector3.INF, p[HEAD] + th.basis.x * 30.0])
	body.settle((kept[0] as Vector3) + hip_off if kept[0] != Vector3.INF else kept[0], kept[1])
	body.bound()
	var spots: Array = f.get("spots", [])
	if spots.size() == 3:
		f.spots[0] = p
	if f.has("frame_hip"):
		f.frame_hip += hip_off
	if f.has("frame_head"):
		f.frame_head += head_off
	if head_off.length_squared() > 0.000001 and f.get("locks") != null and f.has("locks_pose"):
		var k: Array = f.locks_pose
		f.locks.pose(f.rig, (k[0] as Vector3) + head_off, k[1], k[2], k[3], (k[4] as Vector3) + head_off, (k[5] as Vector3) + hip_off)
