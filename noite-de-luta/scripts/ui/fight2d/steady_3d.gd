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
const Joints := preload("res://scripts/ui/fight2d/joints_3d.gd")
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
## Frear é mais rápido que arrancar: a perna plantada e o atrito da lona seguram o corpo que já vinha andando.
const BRAKE := 1.4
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
## Em quanto tempo a bacia acompanha o tronco na guarda, em segundos.
const HIPS_S := 0.24
const LOOSE_HIPS := 0.5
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
const BALANCE_S := 0.75
const BALANCE_HIT := 0.26
## Inércia do peito na guarda, em segundos.
const CHEST_S := 0.045
## Ao girar, a cintura começa antes do tórax. O punho e o cotovelo
## terminam a volta em tempos próprios, medidos em segundos.
const HIP_S := 0.033
const GUARD_S := 0.046
const ELBOW_S := 0.040
const LOAD_S := 0.095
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
const LEG_EASE := 14.0
## Quanto o pé passa da linha da canela para o lado da panturrilha (seno do ângulo).
const PLANTAR := 0.30
const HIP_TWIST := 76.0
## Quanto a ponta do pé vira por segundo em torno do tornozelo, em graus.
const SOLE_TURN := 1100.0
## Troca de lado: quantos graus num quadro, e por quanto tempo o pé fica dando a volta.
const SOLE_FLIP := 60.0
const SOLE_S := 0.20
const SOLE_UP := 0.16

## Ligado por padrão. As provas que comparam o antes e o depois desligam.
static var on := OS.get_environment("CAGEPULSE_SEM_FIRMAR") == ""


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


## Leva `out` para a pose `raw` na medida `w` sem encurtar osso nenhum: cada junta caminha, e braço e perna são dobrados de novo.
static func _hand_over(out: PackedVector3Array, raw: PackedVector3Array, w: float) -> void:
	var was := out.duplicate()
	out[HIP] = was[HIP].lerp(raw[HIP], w)
	for link: Array in [[HIP, NECK], [NECK, HEAD], [NECK, SH], [NECK, SH + 1], [HIP, HP], [HIP, HP + 1]]:
		var a: int = link[0]
		var b: int = link[1]
		var line := (was[b] - was[a]).lerp(raw[b] - raw[a], w)
		out[b] = out[a] + line.normalized() * lerpf(was[a].distance_to(was[b]), raw[a].distance_to(raw[b]), w)
	for s in 2:
		for chain: Array in [[SH + s, EL + s, WR + s], [HP + s, KN + s, AN + s]]:
			var a: int = chain[0]
			var b: int = chain[1]
			var c: int = chain[2]
			var tip := was[c].lerp(raw[c], w)
			var bend := (was[b] - (was[a] + was[c]) * 0.5).lerp(raw[b] - (raw[a] + raw[c]) * 0.5, w)
			var limb := Motion.solve(out[a], (out[a] + tip) * 0.5 + bend, tip, bend, lerpf(was[a].distance_to(was[b]), raw[a].distance_to(raw[b]), w),
				lerpf(was[b].distance_to(was[c]), raw[b].distance_to(raw[c]), w), 0.04, 1.0)
			out[b] = limb[0]
			out[c] = limb[1]
		var foot := (was[TO + s] - was[AN + s]).lerp(raw[TO + s] - raw[AN + s], w)
		out[TO + s] = out[AN + s] + foot.normalized() * lerpf(was[AN + s].distance_to(was[TO + s]), raw[AN + s].distance_to(raw[TO + s]), w)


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
static func settle(f: Dictionary, dt: float, tick: int, cut: bool, held := false, turn_phase := 0.0, support := Vector2.INF, heel_target := Vector3.INF) -> bool:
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
	# Golpe de corpo inteiro gravado: aquela pose já tem o peso, a torção e os apoios de um corpo de verdade. O que se corrige
	# aqui sai do caminho na medida em que ela entra, e volta do mesmo jeito.
	var real := clampf(float(f.get("real", 0.0)), 0.0, 1.0)
	# --- Meia-volta: o palco vira o atleta de frente para trás num quadro só (o vencedor, depois do nocaute em pé).
	# A pose nova vale inteira, mas aparece girada de volta e desfaz o giro em `TURN_S`, em torno da bacia.
	var spin := 0.0
	var spin_t := 0.0
	var swapped := false
	if not fresh and st.has("dir") and real < 0.5:
		spin = float(st.get("spin", 0.0))
		spin_t = float(st.get("spin_t", 0.0)) + dt
		if signf(float(st.dir)) != signf(rig.dir) and _stands(raw, u) and _stands(st.raw, u):
			# No golpe girado quem vira é a figura inteira, e no mesmo quadro o desenho troca de lado: a bacia continua de frente para
			# onde estava. Medir com o lugar da figura neste quadro via ali uma meia-volta que não houve e desfazia o giro já dado.
			var stood: Quaternion = st.get("facing", to_world.basis.get_rotation_quaternion())
			var swept := (to_world.basis.get_rotation_quaternion().inverse() * stood).normalized()
			if swept.get_angle() > 0.5:
				st = st.duplicate()
				st.qp = swept * (st.qp as Quaternion)
				st.qc = swept * (st.qc as Quaternion)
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
			var push := 0.0 if k > 1 else PUSH[k] * u * dt * dt * (BRAKE if step.length() < had[k].length() * dt else 1.0)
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
			elif k < 2 and Biomech.on and (step - had[k] * dt).length() > push:
				# Massa não muda de velocidade num quadro: a bacia e o peito aceleram até onde o corpo consegue.
				var eased := had[k] * dt + (step - had[k] * dt).limit_length(push)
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
	# O corpo solto já integra inércia, peso e batida em passos de 1/120 s.
	# Frear a bacia outra vez aqui fazia a pose ultrapassar a lona e voltar.
	if rig.ko:
		var limp := smoothstep(0.25, 0.90, float(rig.pose.get("fall_mix", 0.0)))
		off[0] *= 1.0 - limp
		off[1] *= 1.0 - limp
	var out := raw.duplicate()
	for k in KEYS.size():
		out[KEYS[k]] = raw[KEYS[k]] + off[k] * (1.0 - (sent if k < 2 else touch))
	# Na saída por dentro, a perna de apoio empurra o quadril na
	# direção do calcanhar. O pé plantado fica para a solução de apoio.
	var inside_kick := spin != 0.0 and (spin < 0.0) == rig.southpaw and (turn_phase > 0.0 or bool(st.get("inside_kick", false)))
	if inside_kick:
		var heel := AN if out[AN].y > out[AN + 1].y else AN + 1
		var drive := smoothstep(0.48, 0.72, spin_t / TURN_S) * (1.0 - smoothstep(0.84, 1.0, spin_t / TURN_S))
		var thrust := (out[heel] - out[HIP]).slide(Vector3.UP).normalized() * (0.15 * u * drive)
		out[HIP] += thrust
		out[heel] += thrust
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
	var free := Biomech.on and upright and not held and not rig.ko and rig.plant and not turned and not swapped and spin == 0.0 and not bool(f.get("locked", false))
	var calm := 0.0
	if free:
		calm = 1.0 - smoothstep(0.0, 0.35, float(rig.wince))
		if motion != null:
			calm *= 1.0 - maxf(motion.exchange, maxf(motion.through, motion.sprawl))
		# Soltar o giro aos poucos antes do golpe evita o estalo no
		# primeiro quadro de preparação. O pivô chega livre ao contato.
		var release := 1.0 if motion == null else 1.0 - smoothstep(0.0, 0.64, maxf(motion.windup, motion.travel))
		qp_s = qp_s.slerp(st.qp, calm * release * exp(-dt / HIP_S))
		qc_s = qc_s.slerp(st.qc, calm * release * exp(-dt / CHEST_S))
	elif Biomech.on and not turned and upright and not held and (motion == null or maxf(motion.windup, maxf(motion.travel, maxf(motion.contact, motion.recoil))) < 0.02):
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
	var qp_keep := qp_s
	var hips := Quaternion.IDENTITY
	if upright and Biomech.on:
		var hit := 0.0 if motion == null else clampf(maxf(motion.windup, maxf(motion.travel, maxf(motion.contact, motion.recoil))) * 1.6, 0.0, 1.0)
		var fix := Biomech.hips(Basis(qp_s), Basis(qc_s), back.basis * out[HIP].direction_to(out[NECK]), hit).get_rotation_quaternion() * qp_s.inverse()
		var loose := held and not bool(f.get("locked", false))
		if loose:
			# Na queda quem manda na bacia é a separação dos dois corpos: girá-la depois punha o pé dentro do outro.
			fix = Quaternion.IDENTITY.slerp(fix, LOOSE_HIPS)
		if not turned and st.has("hips"):
			# O tronco balança mais que a bacia: na guarda ela o segue com atraso; no golpe e no corpo a corpo, quase junto.
			fix = (st.hips as Quaternion).slerp(fix, 1.0 - exp(-dt / (0.05 if held else lerpf(HIPS_S, 0.05, hit))))
		hips = fix
		qp_s = (fix * qp_s).normalized()
	var pelvis := to_world.basis * Basis(qp)
	var chest := to_world.basis * Basis(qc)
	var soles: Array[Vector3] = [raw[TO] - raw[AN], raw[TO + 1] - raw[AN + 1]]
	var had_soles: Array = st.get("soles", []) if not (fresh or turned or swapped) else []
	var flips: Array[float] = [0.0, 0.0]
	if had_soles.size() == 2:
		for s in 2:
			flips[s] = maxf(0.0, float(st.flips[s]) - dt)
			if flips[s] <= 0.0 and _sole(had_soles[s], soles[s], deg_to_rad(SOLE_FLIP), u).is_equal_approx(soles[s]):
				continue
			if flips[s] <= 0.0:
				# A pose trocou a ponta do pé de lado (quem sai do joelho para o pé): ele sai da lona e dá a volta no ar.
				flips[s] = SOLE_S
				if (st.get("pins", []) as Array).size() == 2 and (st.pins[s] as Biomech.Foot).mode == Biomech.Foot.HELD:
					(st.pins[s] as Biomech.Foot).lift()
			soles[s] = _sole(had_soles[s], soles[s], deg_to_rad(SOLE_TURN) * dt, u)
	var kept_soles := soles.duplicate()
	var pins: Array = []
	var lean: Vector3 = st.get("lean", Vector3.ZERO) if not fresh else Vector3.ZERO
	var load := Vector3.ZERO
	var carried := 0.0
	var speed := 0.0
	var poised := 0.0
	var shoulder := Vector2.ZERO
	if Biomech.on:
		# Na entrada do pêndulo o peso muda de perna sem fase aérea.
		# A passada do último quadro livre pode ter levantado também
		# o pé que recebe o peso. Conservar a diferença de altura.
		if free and motion != null and motion.weave_guard > 0.001:
			var air := minf(out[AN].y + soles[0].y, out[AN+1].y + soles[1].y)
			if air > 0.0:
				for s in 2:
					out[AN+s].y -= minf(air, maxf(0.0, out[AN+s].y - 0.025 * u))
		pins = _ground(f, st, fresh or turned or swapped, raw, out, soles, qp_s, pelvis, to_world, rig, motion, u, dt)
		var dizzy := maxf(float(rig.wince), 1.0 if rig.ko else 0.0)
		lean = _balance(lean, raw, out, pins, upright and not held, 1.0 - dizzy, motion, u, dt)
		var shift := lean * (1.0 - sent)
		# Com os dois apoios, a bacia acompanha o soco sem largar o
		# contrapeso do pé traseiro. O punho no alvo não recebe o recuo.
		if free and motion != null and motion.part == "a":
			shift += lean.limit_length(.28 * u) * (.68 * sent)
		if free:
			load = _support(st.get("load", Vector3.ZERO), pins, out, dt, u)
			# A base já vem baixa da captura. Quando o atleta respira
			# na guarda, deixar o joelho de apoio destravar alguns graus.
			var ease := 1.0 if motion == null else 1.0 - maxf(motion.windup, maxf(motion.drive, motion.recoil))
			shift += (load + Vector3.UP * (0.042 * u * ease)) * calm * (1.0 - sent)
			# Só a altura é amortecida. No plano da lona a captura já
			# transporta a bacia entre os pés durante a passada.
			carried = (out[HIP] + shift).y
			if st.has("carried"):
				var last: float = st.carried
				var wanted := (carried - last) / dt
				var momentum: float = st.speed
				var spring := (momentum - wanted) * dt * exp(-dt / 0.022)
				spring = clampf(spring, -0.092 * u, 0.092 * u) * calm * (1.0 - sent)
				carried += spring
				shift.y += spring
				speed = (carried - last) / dt
		out[HIP] += shift
		out[NECK] += shift
		out[HEAD] += shift
		if free and motion != null and motion.upright > 0.0 and not AppSettings.reduce_motion:
			# Na troca, largar a inércia antes da saída do braço, da defesa
			# ou do impacto. A luva chega ao alvo pelas mãos da captura.
			var busy := maxf(maxf(motion.windup, motion.travel), maxf(motion.block, motion.evade_cover))
			busy = maxf(busy, maxf(motion.reaction, maxf(motion.recoil, motion.cover)))
			poised = calm * motion.upright * (1.0 - smoothstep(0.0, 0.44, busy)) * (1.0 - sent)
			if poised > 0.0:
				shift += _carry_guard(st, out, dt, u, poised)
				shoulder = _guard_load(st, out, pins, rig, motion, dt, u)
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
	var had_heels: Array = st.get("heels", [0.0, 0.0]) if not fresh else []
	var pulls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hands: Array[Vector3] = []
	var before_hands: Array = st.get("hands", []) if free else []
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
		# Inércia em relação à nuca. Uma passada transporta a guarda
		# inteira, mas a luva não salta ao trocar a captura pelo gesto.
		var guard := calm
		if motion != null:
			guard *= 1.0 - maxf(motion.block, motion.check_lift)
			if motion.strike_side == side:
				# O bíceps recolhe a mão ativamente no rebote. A luva só
				# volta a pesar quando o cotovelo já fechou na guarda.
				guard *= 1.0 - smoothstep(0.08, 0.68, motion.travel)
				if motion.part == "a" and not (motion.hook or motion.rising or motion.hammer):
					guard *= 1.0 - 0.83 * smoothstep(0.0, 0.56, motion.return_arc)
		if poised > 0.0:
			# O ombro da frente acompanha a mão que mede distância. Na
			# outra diagonal o cotovelo fecha e a luva cobre o maxilar.
			var lead := side == rig.lead()
			var arc := shoulder.x if lead else -shoulder.x
			var breath := shoulder.y * (0.039 if lead else 0.028)
			var forward := to_world.basis.x * rig.dir
			var push := forward * (0.067 if lead else 0.028) * arc
			var raise := Vector3.UP * (breath + (0.044 if lead else -0.027) * arc)
			out[SH + s] += (push + raise) * u * poised
			out[WR + s] += (push * (1.7 if lead else 0.5) + raise * 0.80) * u * poised
		if guard > 0.0 and before_hands.size() == 2:
			var behind := out[NECK] + Vector3(before_hands[s]) - out[WR + s]
			# Quem está armado conduz pela escápula e depois completa
			# o arco com o antebraço. A mão do queixo viaja menos.
			var dwell := GUARD_S + (0.024 if side == rig.lead() else 0.012) * poised
			out[WR + s] += behind.limit_length((0.65 + 0.24 * poised) * u) * guard * exp(-dt / dwell)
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
				var unfiltered := way
				if guard > 0.0 and had_pole != Vector3.ZERO:
					var prior := had_pole.slide(line)
					if prior.length() > 0.15 and prior.normalized().dot(way) > -0.85:
						way = way.slerp(prior.normalized(), guard * exp(-dt / (ELBOW_S + 0.019 * poised))).normalized()
				aim = Biomech.elbow(inv, out[SH + s], out[WR + s], way, upper, fore, out_side, had_pole, mat)
				if aim != way and motion != null and motion.strike_side == side:
					# O caminho do golpe já foi resolvido até o alvo: mexer no cotovelo aqui tiraria o punho dele.
					aim = way.slerp(aim, 1.0 - sent) if way.dot(aim) > -0.98 else (way if sent > 0.5 else aim)
				if aim.is_equal_approx(unfiltered):
					aim = Vector3.ZERO
		elif Biomech.on and not upright:
			# Na reposição de guarda o tronco ainda gira depois de a
			# pegada fechar. Rodar o cotovelo em torno do eixo do braço
			# sem mover a mão se o úmero estiver cruzando o peito.
			var outward := 1. if s == 0 else -1.
			var sh := out[SH+s]
			var wr := out[WR+s]
			var elbow := raw[EL+s] - raw[SH+s]
			if elbow.normalized().dot(chest_s.z)*outward < -.67:
				var pole := elbow.slide(sh.direction_to(wr))
				if pole.length() > .06*u:
					aim = Biomech.elbow(chest_s.transposed(),sh,wr,pole.normalized(),upper,fore,outward,had_pole,minf(.17*u,raw[EL+s].y))
		# A mão que equilibra o giro e a que estende o golpe podem
		# ultrapassar o alcance ao misturar a guarda com a captura.
		# A escápula acompanha a mão antes de resolver o cotovelo.
		var armed := free and motion != null and motion.part in ["a","l"]
		if armed:
			var reach := out[WR+s]-out[SH+s]
			var extra := clampf(reach.length()-(upper+fore)*.998,0.,.105*u)
			out[SH+s] += reach.normalized()*extra
		var flex := lerpf(ARM_STRETCH, REACH, smoothstep(0.12, 1.0, touch)) if striking and motion.part == "a" else ARM_STRETCH
		var arm := _limb(raw[SH + s], raw[EL + s], raw[WR + s], out[SH + s], out[WR + s], upper, fore,
			0. if armed else flex, had_pole, Vector3.ZERO, dt, u, true, aim)
		out[EL + s] = arm[0]
		out[WR + s] = arm[1]
		if free:
			hands.append(out[WR + s] - out[NECK])
		poles[s] = arm[2]
		# --- Perna.
		var foot := soles[s]
		var thigh_len := rig.thigh_length * u
		var shin_len := rig.shin_length * u
		var slack := REACH if striking and motion.part in ["l", "k"] else STRETCH
		var hip := out[HP + s]
		var ankle := out[AN + s]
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
			# Com a ponta do pé na lona o calcanhar gira em volta dela, rápido como for: frear esse giro arrastaria a ponta.
			if had_feet.size() == 2 and (had_feet[s] as Vector3) != Vector3.ZERO and raw[TO + s].y > 0.03 * u:
				var before: Vector3 = had_feet[s]
				var bent := before.angle_to(way)
				var most := deg_to_rad(FOOT_TURN) * dt
				if bent > most and bent < deg_to_rad(FLIP):
					way = before.slerp(way, most / bent).normalized()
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
				if side_way != Vector3.ZERO:
					out[TO + s] = out[AN + s] + side_way * length
				elif not upright and way.y < 0.0:
					# Nenhum giro resolve (de joelhos, com a ponta embaixo): quem sobe é o calcanhar, e os dedos ficam na lona.
					heels[s] = minf(-way.y * length - maxf(out[AN + s].y, 0.0), HEEL_UP * u)
					if had_heels.size() == 2:
						heels[s] = minf(heels[s], float(had_heels[s]) + HEEL_RISE * u * dt)
					var up_ankle := Vector3(out[AN + s].x, maxf(out[AN + s].y, 0.0) + heels[s], out[AN + s].z)
					var heeled := _limb(raw[HP + s], raw[KN + s], raw[AN + s], hip, up_ankle, thigh_len, shin_len, slack, poles[2 + s], pelvis_s.z, dt, u, true)
					out[KN + s] = heeled[0]
					out[AN + s] = heeled[1]
					poles[2 + s] = heeled[2]
					out[TO + s] = out[AN + s] + way * length
					out[TO + s].y = maxf(out[TO + s].y, 0.0)
			feet[s] = out[AN + s].direction_to(out[TO + s])
		# O limite da flexão plantar pode mudar a direção da sola mesmo
		# com o antepé travado. Girar o tornozelo sobre o ponto de apoio
		# e refazer o joelho em vez de arrastar os dedos de lado.
		if upright and rig.plant and pins.size() == 2 and (pins[s] as Biomech.Foot).mode == Biomech.Foot.HELD and toe.y <= 0.03*u:
			var slip := (out[TO+s]-toe).slide(Vector3.UP)
			if slip.length_squared() > 0.00001*u*u:
				var pivot := _limb(raw[HP+s],raw[KN+s],raw[AN+s],hip,out[AN+s]-slip,thigh_len,shin_len,slack,poles[2+s],pelvis_s.z,dt,u,true)
				out[TO+s] += pivot[1] - out[AN+s]
				out[KN+s] = pivot[0]
				out[AN+s] = pivot[1]
				poles[2+s] = pivot[2]
		# Repor o contato depois de erguer o calcanhar. A canela pode
		# deslizar ao longo da lona, sem encurtar a perna nem afundar o pé.
		if support[s] < .46 * u and support[s] < out[KN+s].y:
			const Mat := preload("res://scripts/ui/fight2d/mat_3d.gd")
			var pressure := 1.0 - smoothstep(.26,.46,support[s] / u)
			var joint := out[KN+s]
			var heel := out[AN+s]
			var down := minf(.135*u, joint.y-support[s]) * pressure
			var knee := Mat._on_mat(hip,joint,hip.distance_to(joint),joint.y-down)
			var foot_at := Mat._on_mat(knee,heel,joint.distance_to(heel),heel.y)
			out[KN+s] = knee
			out[AN+s] = foot_at
			out[TO+s] += foot_at - heel
			poles[2+s] = (knee-hip).slide(hip.direction_to(foot_at)).normalized()
		if had_feet.size() == 2 and not turned and not swapped and length > 0.0001 and out[HIP].y > 1.3 * u:
			# As regras acima escolhem um lado do pé; quando elas mudam de ideia, a ponta sai da lona e dá a volta.
			var kept: Vector3 = (had_feet[s] as Vector3) * u
			if flips[s] <= 0.0 and not _sole(kept, feet[s] * u, deg_to_rad(SOLE_FLIP), u).is_equal_approx(feet[s] * u):
				flips[s] = SOLE_S
			if flips[s] > 0.0:
				var last := _sole(kept, feet[s] * u, deg_to_rad(SOLE_TURN) * dt, u) / u
				var high := maxf(out[AN + s].y + last.y * length, SOLE_UP * u * sin(PI * flips[s] / SOLE_S))
				var rise := clampf((high - out[AN + s].y) / length, -0.95, 0.95)
				var level := Vector3(last.x, 0.0, last.z).normalized()
				feet[s] = level * sqrt(1.0 - rise * rise) + Vector3.UP * rise
				out[TO + s] = out[AN + s] + feet[s] * length
	# Se a perna de trás varre por fora, a meia-volta precisa terminar
	# junto com a extensão do calcanhar. Pelo lado de dentro o pé já
	# cruza a linha da guarda antes de o tronco completar o giro.
	if turn_phase > 0.0 and spin != 0.0:
		# Por dentro, o calcanhar segue à frente da bacia. Ao estender
		# a perna ainda faltam cerca de 20 graus de rotação. Medir pela
		# fase do golpe evita atrasar o pé em passos de tempo diferentes.
		var outside := (spin < 0.0) != rig.southpaw
		var travel := 1.0 if outside else 0.78
		spin_t = maxf(spin_t, turn_phase * travel * TURN_S)
	var angle := spin * (1.0 - smoothstep(0.0, 1.0, spin_t / TURN_S)) if spin != 0.0 else 0.0
	if absf(angle) < 0.002:
		angle = 0.0
		spin = 0.0
	if not fresh and motion != null and motion.part == "" and motion.leg_phase.y > 0. and f.has("shown"):
		if heel_target.is_finite():
			_back_kick(rig,motion,out,angle,u,heel_target)
		_spin_base(rig,motion,f.shown,out,angle,dt,u)
		_spin_return(rig,motion,f.shown,out,angle,dt,u)
	if real > 0.0:
		_hand_over(out, raw, real)
		for s in 2:
			feet[s] = (feet[s] as Vector3).slerp(raw[AN + s].direction_to(raw[TO + s]), real).normalized() if feet[s] != Vector3.ZERO else feet[s]
		qp_s = qp_s.slerp(qp, real)
		qc_s = qc_s.slerp(qc, real)
		if real > 0.98:
			qp_keep = qp
			hips = Quaternion.IDENTITY
			lean = Vector3.ZERO
			load = Vector3.ZERO
			for k in KEYS.size():
				off[k] = Vector3.ZERO
	f.steady = {"tick": tick, "raw": raw, "pace": pace, "off": off, "qp": qp_keep, "hips": hips, "qc": qc_s, "poles": poles, "feet": feet, "heels": heels, "dir": rig.dir, "spin": spin, "spin_t": spin_t, "facing": to_world.basis.get_rotation_quaternion(), "pins": pins, "soles": kept_soles, "flips": flips, "lean": lean, "pulls": pulls}
	if inside_kick:
		f.steady.inside_kick = true
	f.steady.hands = hands
	f.steady.load = load
	if free:
		f.steady.carried = carried
		f.steady.speed = speed
		f.steady.trunk = out[NECK] - out[HIP]
		f.steady.nape = out[HEAD] - out[NECK]
		f.steady.shoulder = shoulder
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


## A meia-volta final roda a pose em torno da bacia. O antepé de base
## deve continuar no espaço da lona enquanto o calcanhar dá a volta.
## Resolver no espaço anterior à meia-volta mantém a correção na fita.
static func _spin_base(rig: Rig2D, motion: Motion, previous: PackedVector3Array, out: PackedVector3Array,
		angle: float, dt: float, u: float) -> void:
	var s := 1 if rig.southpaw else 0
	var phase := motion.leg_phase.x
	var at := motion.leg_phase.y
	var weight := smoothstep(0.,.106,phase)*(1.-smoothstep(.68,.998,phase))
	if weight < .001 or previous.size() < LooseBody.COUNT or out[HIP].y < 2.15*u:
		return
	var hip := out[HP+s]
	var foot := out[TO+s]-out[AN+s]
	var length := foot.length()
	var before := previous[TO+s]-previous[AN+s]
	if length < .25*u or before.length() < .25*u:
		return
	# A troca de lado do desenho no meio do giro não pode inverter o pé.
	# Distribuir as duas meias-voltas em torno do golpe, sem inverter o
	# sentido quando a ponta cruza o eixo da câmera.
	var dir := -rig.dir if phase>FightStage2D.SPIN_TURN.x and phase<FightStage2D.SPIN_TURN.y else rig.dir
	var turn := PI*(smoothstep(-.03,at,phase)+smoothstep(at,1.05,phase))
	var facing := Vector3.RIGHT*dir
	var forward := facing.rotated(Vector3.UP,turn*(1. if rig.southpaw else -1.))
	var sole := foot.rotated(Vector3.UP,angle).normalized()
	var plane := sole.slide(Vector3.UP).normalized()
	if plane.is_zero_approx():
		plane = forward
	var target := plane.rotated(Vector3.UP,plane.signed_angle_to(forward,Vector3.UP)*weight)
	var held := before.slide(Vector3.UP).normalized()
	if not held.is_zero_approx():
		var cap := deg_to_rad(760.)*dt
		target = held.rotated(Vector3.UP,clampf(held.signed_angle_to(target,Vector3.UP),-cap,cap))
	var tilt := lerpf(asin(clampf(-sole.y,-1.,1.)),deg_to_rad(24.),weight)
	var axis := (target*cos(tilt)+Vector3.DOWN*sin(tilt)).rotated(Vector3.UP,-angle)
	var ball := previous[TO+s]
	ball.y = 0.
	var mark := out[HIP]+(ball-out[HIP]).rotated(Vector3.UP,-angle)
	var goal := out[TO+s].lerp(mark,weight)-axis*length
	var old := (previous[KN+s]-previous[HP+s].lerp(previous[AN+s],.5)).rotated(Vector3.UP,-angle)
	var reach := hip.distance_to(goal)
	var span := (rig.thigh_length+rig.shin_length)*u
	var scale := clampf(reach*1.003/span,1.,1.+STRETCH)
	var knee := out[KN+s]-hip.lerp(out[AN+s],.5)
	var pole := knee.lerp(axis.slide(Vector3.UP)*u,.82*weight)
	pole = old.lerp(pole,.45)
	var leg := Motion.solve(hip,out[KN+s],goal,pole,rig.thigh_length*u*scale,rig.shin_length*u*scale,.12,1.)
	out[KN+s] = leg[0]
	out[AN+s] = leg[1]
	out[TO+s] = out[AN+s]+axis*length


## O chute de costas estende o calcanhar sob a guarda. O joelho
## aponta para a lona, e os dedos descem em vez de liderar o golpe.
static func _back_kick(rig: Rig2D, motion: Motion, out: PackedVector3Array,
		angle: float, u: float, target: Vector3) -> void:
	var t := motion.leg_phase.x-motion.leg_phase.y
	var weight := smoothstep(-.21,-.005,t)*(1.-smoothstep(.015,.225,t))
	if weight < .001:
		return
	var s := 0 if rig.southpaw else 1
	var hip := out[HP+s]
	var ankle := out[AN+s]
	var foot := out[TO+s]-ankle
	var aim := out[HIP]+(target-out[HIP]).rotated(Vector3.UP,-angle)
	var span := (rig.thigh_length+rig.shin_length)*u
	# Projetar a bacia sobre a base o que faltar para a extensão.
	# O pé plantado será resolvido em seguida no espaço da lona.
	var delta := aim-hip
	var along := sqrt(maxf(0.,pow(.987*span,2)-delta.y*delta.y))
	var flat := delta.slide(Vector3.UP)
	var advance := clampf(flat.length()-along,0.,.67*u)*weight
	var shift := (flat.normalized()*advance).rotated(Vector3.UP,angle)
	for j in LooseBody.COUNT:
		out[j] += shift
	aim = out[HIP]+(target-out[HIP]).rotated(Vector3.UP,-angle)
	hip = out[HP+s]
	ankle = out[AN+s]
	var axis := hip.direction_to(aim)
	var goal := hip+axis*minf(.987*span,hip.distance_to(aim))
	var pole := (out[KN+s]-hip.lerp(ankle,.5)).lerp(Vector3.DOWN*u,weight)
	var leg := Motion.solve(hip,out[KN+s],ankle.lerp(goal,weight),pole,rig.thigh_length*u,rig.shin_length*u,.12,1.)
	var down := (Vector3.DOWN.slide(axis)-.12*axis).normalized()
	var way := foot.normalized().slerp(down,weight)
	out[KN+s] = leg[0]
	out[AN+s] = leg[1]
	out[TO+s] = out[AN+s]+way*foot.length()


## Na segunda troca de lado o desenho espelha a perna no ar. Seguir
## a última trajetória exibida no espaço da jaula, voltando ao espaço
## da pose só para gravar a correção junto à meia-volta na fita.
static func _spin_return(rig: Rig2D, motion: Motion, previous: PackedVector3Array, out: PackedVector3Array,
		angle: float, dt: float, u: float) -> void:
	var phase := motion.leg_phase.x
	if phase < FightStage2D.SPIN_TURN.y or previous.size() < LooseBody.COUNT or out[HIP].y < 2.15*u:
		return
	var s := 0 if rig.southpaw else 1
	var hip := out[HP+s]
	var ankle := out[AN+s]
	var toe := out[TO+s]
	var length := ankle.distance_to(toe)
	var before := out[HIP]+(previous[AN+s]-previous[HIP]).rotated(Vector3.UP,-angle)
	var cap := 30.*u*dt
	var goal := before+(ankle-before).limit_length(cap)
	var old := previous[AN+s].direction_to(previous[TO+s]).rotated(Vector3.UP,-angle)
	var way := ankle.direction_to(toe)
	var turn := old.angle_to(way)
	if turn > 17.*dt:
		way = old.slerp(way,17.*dt/turn).normalized()
	if goal.is_equal_approx(ankle) and way.is_equal_approx(ankle.direction_to(toe)):
		return
	var prior := (previous[KN+s]-previous[HP+s].lerp(previous[AN+s],.5)).rotated(Vector3.UP,-angle)
	var pole := out[KN+s]-hip.lerp(ankle,.5)
	pole = prior.lerp(pole,clampf(dt*21.,.15,.83))
	goal.y = maxf(goal.y,maxf(0.,-way.y*length))
	var leg := Motion.solve(hip,out[KN+s],goal,pole,rig.thigh_length*u,rig.shin_length*u,.29,1.)
	out[KN+s] = leg[0]
	out[AN+s] = leg[1]
	out[TO+s] = out[AN+s]+way*length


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
				way = way.rotated(Vector3.UP, signf(turn) * deg_to_rad(HIP_TWIST) - turn)
	return way.normalized()


## A frente da canela na malha, sem a parte ao longo dela, depois de o joelho sair do lugar (como em `_apply`).
static func _front(hint: Vector3, raw: PackedVector3Array, out: PackedVector3Array, s: int, shin: Vector3) -> Vector3:
	var had := PackedVector3Array([raw[HP + s], raw[KN + s], raw[AN + s]])
	return Joints.carried([hint, hint], had, PackedVector3Array([out[HP + s], out[KN + s], out[AN + s]]))[1].slide(shin)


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
	# O passo do clinch já alterna o apoio dos dois pés no espaço da arena.
	# Aplicar depois a passada livre soltava os dois calcanhares ao mesmo tempo.
	var began := fresh or pins.size() != 2
	if began:
		pins = [Biomech.Foot.new(), Biomech.Foot.new()]
	began = began or bool(_f.get("tie_feet", false))
	var up := out[HIP].y > 1.55 * u and out[HIP].direction_to(out[NECK]).y > -0.15
	var goals: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var down: Array[bool] = [false, false]
	var tight: Array[bool] = [false, false]
	var turned := to_world.basis * Basis(qp)
	var legs := (rig.thigh_length + rig.shin_length) * u
	var busy := false
	var firm := false
	var kick := false
	for s in 2:
		var side := "n" if rig.dir * (1.0 if s == 0 else -1.0) > 0.0 else "f"
		var kicks := motion != null and motion.strike_side == side and motion.part in ["l", "k"]
		if kicks and motion.part == "l":
			# Antes da impulsão e no pouso, o pé que chuta também pode
			# prender na lona. A altura da sola decide quando ele sai.
			kicks = motion.drive > 0.0 or motion.contact > 0.0
		kick = kick or kicks
		busy = busy or motion != null and motion.strike_side == side and maxf(motion.windup, maxf(motion.drive, motion.contact)) > 0.05
		firm = firm or motion != null and motion.strike_side == side and (motion.contact > 0.05 or motion.travel > 0.45)
		goals[s] = out[AN + s] + soles[s]
		var ankle := out[AN + s].y
		# Quem se levanta já pisa com a ponta enquanto o joelho ainda está baixo: a sola chega depois, no mesmo lugar.
		var rising := 0.0 if motion != null and motion.strike_side != "" else 1.0 - smoothstep(0.76, 0.84, out[HIP].y / legs)
		down[s] = up and not kicks and goals[s].y < lerpf(Biomech.GROUNDED, 0.27, rising) * u and ankle > goals[s].y - 0.10 * u and ankle < 0.56 * u and out[HIP].y > ankle + 0.8 * u
		if began:
			(pins[s] as Biomech.Foot).start(goals[s], down[s])
		var hip := out[HIP] + turned * (pelvis.inverse() * (raw[HP + s] - raw[HIP]))
		tight[s] = hip.distance_to((pins[s] as Biomech.Foot).at - soles[s]) > legs * 1.05
	# Só recompor a base quando a canela que bateu começar a descer.
	# A perna de apoio não pode iniciar um passo com a outra no alto.
	if motion != null and motion.part == "l" and motion.technique not in FightStage2D.SPINS and motion.technique != "chute_frontal_salto":
		var phase := motion.leg_phase
		firm = firm or (phase.x >= phase.y*.75 and phase.x < lerpf(phase.y,1.,.61))
	if began:
		return pins
	var pull: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	if up and (down[0] or down[1]) and (motion == null or motion.part not in ["l", "k"]):
		pull = _narrow(goals, pins, down, tight, out[HIP], legs, busy, firm)
	for s in 2:
		# Qual pé cede muda de um quadro para o outro, quando um deles toca ou deixa a lona: a correção entra e sai aos poucos.
		var pin: Biomech.Foot = pins[s]
		pin.pull = pin.pull.lerp(pull[s], 1.0 - exp(-dt / PULL_S))
		goals[s] += pin.pull
	var spots := Biomech.feet(pins, goals, down, tight, busy, firm, dt, u, kick)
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


## Base de gente: o passo que a pose pede mais aberto que isto pousa mais perto da bacia, e a base que ficou aberta demais
## (o rival que recuou, o soco que foi longe) se recompõe com o pé que está mais longe do peso, quase sempre o de trás.
static func _narrow(goals: Array[Vector3], pins: Array, down: Array[bool], tight: Array[bool], hip: Vector3, legs: float, busy: bool, firm: bool) -> Array[Vector3]:
	var pull: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var most := legs * float(BASE_MOST[1 if busy else 0])
	var gap := (goals[1] - goals[0]) * Vector3(1, 0, 1)
	var wide := gap.length()
	var under := hip * Vector3(1, 0, 1)
	if wide > most:
		var far := [(goals[0] * Vector3(1, 0, 1)).distance_to(under), (goals[1] * Vector3(1, 0, 1)).distance_to(under)]
		# Cada pé cede na medida do quanto está longe do peso.
		var share := clampf((float(far[0]) - float(far[1])) / (wide * 0.5) * 0.5 + 0.5, 0.0, 1.0)
		if down[0] != down[1]:
			# O pé no ar é que volta para baixo do corpo: pendurado lá atrás ele não sustenta ninguém.
			share = 0.0 if down[0] else 1.0
		var line := gap / wide
		pull[0] = line * (wide - most) * share
		pull[1] = -line * (wide - most) * (1.0 - share)
	if firm:
		return pull
	var one: Biomech.Foot = pins[0]
	var two: Biomech.Foot = pins[1]
	if one.mode == Biomech.Foot.HELD and two.mode == Biomech.Foot.HELD and (two.at - one.at).slide(Vector3.UP).length() > most + legs * BASE_SLACK:
		tight[0 if one.at.slide(Vector3.UP).distance_to(under) > two.at.slide(Vector3.UP).distance_to(under) else 1] = true
	return pull


## Abertura da base de tornozelo a tornozelo, em pernas: na guarda e no golpe. A folga antes de um passo só para fechá-la.
const BASE_MOST := [0.80, 0.94]
const BASE_SLACK := 0.06
const PULL_S := 0.07


## Uma emenda de capturas pode trocar a inclinação do tronco em um
## quadro. A coluna e depois a nuca absorvem o desvio em relação à
## bacia, mantendo os dois comprimentos e a passada no mesmo lugar.
static func _carry_guard(st: Dictionary, out: PackedVector3Array, dt: float, u: float, weight: float) -> Vector3:
	if not st.has("trunk"):
		return Vector3.ZERO
	var trunk := out[NECK] - out[HIP]
	var nape := out[HEAD] - out[NECK]
	var aim := trunk + (Vector3(st.trunk) - trunk).limit_length(0.24 * u) * weight * exp(-dt / 0.034)
	var look := nape + (Vector3(st.nape) - nape).limit_length(0.10 * u) * weight * exp(-dt / 0.026)
	var shift := aim.normalized() * trunk.length() - trunk
	out[NECK] += shift
	out[HEAD] = out[NECK] + look.normalized() * nape.length()
	return shift


## Quanto do peso chegou à perna da frente. A pressão e a sondagem
## preparam o ombro sem repetir uma animação a cada passo. O atleta
## de mão longa mede mais. Cansaço e guarda pesada limitam o alcance.
static func _guard_load(st: Dictionary, out: PackedVector3Array, pins: Array, rig: Rig2D, motion: Motion, dt: float, u: float) -> Vector2:
	var front := 0 if (rig.lead() == "n") == (rig.dir > 0.0) else 1
	var a := out[AN + front]
	var b := out[AN + 1 - front]
	var line := (a - b).slide(Vector3.UP)
	var weight := (out[HIP] - a.lerp(b, 0.5)).dot(line) / maxf(line.length_squared(), 0.36 * u * u)
	var support := clampf(weight * 2.8, -1.0, 1.0)
	var lead: Biomech.Foot = pins[front]
	var rear: Biomech.Foot = pins[1 - front]
	var lift := clampf((rear.at.y - lead.at.y) / (0.16 * u), -1.0, 1.0)
	var range_hand := 1.0 + 0.33 * float(rig.manner.get("range", 0.0))
	var fatigue := 1.0 - 0.54 * clampf(rig.guard_load + rig.winded, 0.0, 1.0)
	var move := (0.59 * support + 0.34 * lift + 0.84 * motion.survey.x) * range_hand * fatigue
	var target := Vector2(clampf(move, -0.8, 1.0), clampf(float(rig.pose.get("rib", 0.0)), -1.0, 1.0))
	var prior: Vector2 = st.get("shoulder", Vector2.ZERO)
	return prior.lerp(target, 1.0 - exp(-dt / (0.082 * clampf(rig.inertia, 0.75, 1.3))))


## Quando uma perna sai da lona, o quadril viaja na direção do apoio
## restante. Flexionar o joelho carregado evita suspender o corpo inteiro.
static func _support(was: Vector3, pins: Array, out: PackedVector3Array, dt: float, u: float) -> Vector3:
	var aim := Vector3.ZERO
	for s in 2:
		var foot: Biomech.Foot = pins[s]
		var other: Biomech.Foot = pins[1 - s]
		if foot.mode != Biomech.Foot.HELD or other.mode == Biomech.Foot.HELD:
			continue
		var rise := smoothstep(0.01, 0.23, other.at.y / u)
		var support := foot.at.lerp(out[AN + s], 0.55)
		var over := (support - out[HIP]).slide(Vector3.UP).limit_length(1.6 * u)
		aim = (over * 0.017 + Vector3.DOWN * 0.022 * u) * rise
	return was.lerp(aim, 1.0 - exp(-dt / LOAD_S))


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
			var punch := motion != null and motion.part == "a"
			goal = Biomech.balance(center, a, b, lerpf(0.52, .80 if punch else .95, hit), (.30 if punch else .38) * u) * sober
	# Na guarda o corpo se ajeita devagar; no golpe o peso vai junto com ele.
	var effort := 0.0 if motion == null else clampf(maxf(motion.windup, maxf(motion.travel, maxf(motion.contact, motion.recoil))) * 1.6, 0.0, 1.0)
	return was.lerp(goal.limit_length(BALANCE * u), 1.0 - exp(-dt / lerpf(BALANCE_S, .104 if motion != null and motion.part == "a" else BALANCE_HIT, effort)))


## O pé não troca de lado num quadro: quem sai do joelho para o pé vira a ponta para a frente passando pelo lado.
static func _sole(was: Vector3, now: Vector3, most: float, u: float) -> Vector3:
	var a := Vector3(was.x, 0.0, was.z)
	var b := Vector3(now.x, 0.0, now.z)
	if a.length() < 0.25 * u or b.length() < 0.25 * u:
		return now
	var gap := a.signed_angle_to(b, Vector3.UP)
	if absf(gap) <= most:
		return now
	return now.rotated(Vector3.UP, signf(gap) * most - gap)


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
	if st.has("hips"):
		out.hips = yaw * (st.hips as Quaternion) * yaw.inverse()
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


## Um membro de dois ossos: da raiz ao fim, com o comprimento do atleta e a dobra para o lado certo.
## Devolve [meio, fim, direção da dobra]. `side`: o eixo dos quadris, de onde sai a frente do joelho (zero no braço).
static func _limb(root0: Vector3, mid0: Vector3, tip0: Vector3, root: Vector3, tip: Vector3, a: float, b: float, slack: float, before: Vector3, side: Vector3, dt: float, u: float, floor := false, aim := Vector3.ZERO) -> Array:
	var la := root0.distance_to(mid0)
	var lb := mid0.distance_to(tip0)
	# A folga do golpe é para alcançar: encolher, nem quem bate encolhe.
	var ta := a if slack == 0. else clampf(la, a * (1.0 - STRETCH), a * (1.0 + slack))
	var tb := b if slack == 0. else clampf(lb, b * (1.0 - STRETCH), b * (1.0 + slack))
	# Com os ossos acertados o membro pode ficar curto para o alvo: antes de tirar a mão ou o pé do lugar, cada
	# osso cresce até onde pode, primeiro o que estava mais encolhido.
	var short := root.distance_to(tip) * 1.002 - (ta + tb)
	if short > 0.0:
		var room_a := maxf(0.0, a * (1.0 + slack) - ta)
		var room_b := maxf(0.0, b * (1.0 + slack) - tb)
		var first := minf(short, room_a) if ta / a <= tb / b else minf(short, room_b)
		if ta / a <= tb / b:
			ta += first
			tb += minf(short - first, room_b)
		else:
			tb += first
			ta += minf(short - first, room_a)
	var line0 := root0.direction_to(tip0)
	var pole := (mid0 - root0).slide(line0)
	var bent := pole.length() > 0.10 * u
	var line := root.direction_to(tip)
	var wrong := false
	if side != Vector3.ZERO and bent:
		# Joelho ao contrário: a canela dobra para a frente da coxa. A frente da coxa sai do eixo dos quadris.
		var thigh := root0.direction_to(mid0)
		var shin := mid0.direction_to(tip0)
		var flex := thigh.angle_to(shin)
		if flex > deg_to_rad(18.0) and absf(thigh.dot(side)) < 0.85:
			var ahead := side.slide(thigh).normalized().cross(thigh)
			if shin.slide(thigh).normalized().dot(ahead) > 0.15:
				wrong = true
	# Para onde o joelho deve apontar, visto da linha do quadril ao tornozelo.
	var front := side.slide(line).normalized().cross(line) if side != Vector3.ZERO and absf(line.dot(side)) < 0.85 else Vector3.ZERO
	if front == Vector3.ZERO:
		wrong = false
	var want := front if wrong else (pole.normalized() if bent else Vector3.ZERO)
	# A dobra que a junta deixa, quando a da pose não serve.
	if aim != Vector3.ZERO:
		want = aim
	if want != Vector3.ZERO:
		want = want.slide(line)
		want = want.normalized() if want.length() > 0.001 else Vector3.ZERO
	var shown := want
	if before != Vector3.ZERO:
		var kept := before.slide(line)
		if kept.length() > 0.001:
			kept = kept.normalized()
			if want == Vector3.ZERO:
				# Membro esticado não diz para onde dobra: vale o lado em que estava.
				shown = kept
			else:
				shown = _swing(kept, want, line, deg_to_rad(POLE) * dt)
	var same := aim == Vector3.ZERO and not (floor and mid0.y < 0.0) and not wrong and shown == want and absf(ta - la) < 0.0005 * u and absf(tb - lb) < 0.0005 * u and root.distance_squared_to(root0) < 0.000001 * u * u and tip.distance_squared_to(tip0) < 0.000001 * u * u
	if same:
		return [mid0, tip0, shown]
	if shown == Vector3.ZERO:
		shown = line.cross(Vector3.UP if absf(line.y) < 0.9 else Vector3.RIGHT).normalized()
	var solved := Motion.solve(root, root + line * ta + shown * 0.1 * u, tip, shown, ta, tb, 0.04, 1.0)
	# Joelho e cotovelo têm espessura: de joelhos a junta descansa um pouco acima da lona. Se a pose do lance já a
	# trazia mais baixa, vale a altura dela.
	var ground := minf(maxf(mid0.y, 0.0), REST * u) if floor else 0.0
	if floor and (solved[0] as Vector3).y < ground:
		# O joelho não entra na lona nem encurta a coxa: a dobra gira em volta da perna até ele sair.
		var up := Vector3.UP.slide(line)
		if up.length() > 0.05:
			var most := shown.angle_to(up.normalized())
			var axis := shown.cross(up)
			if axis.length() > 0.0001:
				axis = axis.normalized()
				for n in 8:
					var tilted := shown.rotated(axis, most * float(n + 1) / 8.0)
					solved = Motion.solve(root, root + line * ta + tilted * 0.1 * u, tip, tilted, ta, tb, 0.04, 1.0)
					if (solved[0] as Vector3).y >= ground:
						shown = tilted
						break
		if (solved[0] as Vector3).y < ground:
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
	var skull := Basis(Quaternion.IDENTITY.slerp(head_turn, much) * th.basis.get_rotation_quaternion())
	if Biomech.on:
		skull = Biomech.nape(Basis(qc), skull)
	body.pose_block(Body3D.B_HEAD, p[HEAD], skull, th.basis.get_scale())
	if f.has("frame_face"):
		f.frame_face = skull.x
	for s in 2:
		for arm: bool in [true, false]:
			var first := Body3D.side_bone(s, Body3D.P_UARM if arm else Body3D.P_THIGH)
			var a := (SH if arm else HP) + s
			var m := (EL if arm else KN) + s
			var e := (WR if arm else AN) + s
			var upper: Array = body._limb[first]
			var lower: Array = body._limb[first + 1]
			# A dobradiça acompanha o joelho ou o cotovelo que saiu do lugar.
			var fronts := Joints.carried([upper[2], lower[2]], PackedVector3Array([from[a], from[m], from[e]]), PackedVector3Array([p[a], p[m], p[e]]))
			var one := fronts[0]
			var two := fronts[1]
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
