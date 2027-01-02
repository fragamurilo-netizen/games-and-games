extends RefCounted
## Saída do canto na luta 3D. Do sinal do árbitro até o alcance do outro o atleta anda como gente: um pé passa do outro,
## o tronco vai a prumo, as mãos descem um pouco e a guarda fecha no último apoio. O passo de guarda (`footwork_3d.gd`)
## é de quem já está perto; para atravessar a lona ele não acompanhava o corpo, e os dois pés ficavam atrás do quadril.
## O palco continua dono do caminho e da velocidade (`FightStage2D.out_left`). Daqui sai onde cada pé pisa: no chão ele
## não se mexe, e o último pouso de cada um já é o lugar dele na guarda. Bacia, tronco, braços e a inclinação dos pés vêm
## da caminhada gravada (Carnegie Mellon, ver tools/captura), no compasso desses passos.
## Devolve os pontos do corpo solto, que a gravação da luta guarda e a reprise repete.
## Prova: tools/andar_probe.gd -- --modo=canto.

const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")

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

## Caminhadas sem gingado: a luta já começou. Quem tem o pé leve anda na mais solta e o pesado, na mais calma.
const WALKS := ["calmo_firme", "confiante", "comum_firme"]
## Distâncias em pernas (coxa mais canela). De quanto em diante vale andar, e um passo natural.
const WORTH := 0.50
const STEP := 0.72
## Quanto o corpo anda com os dois pés no chão entre um passo e outro.
const BOTH := 0.15
## O primeiro pé é o de trás: sai quando o quadril chega a `OVER` do tornozelo da frente, ou a `PUSHED` da ponta do pé de
## trás, e no máximo `LATE` depois da largada. Quando sobraria um passo comprido demais (`ODD`) quem abre é o pé da frente,
## empurrado pela outra perna, e ele pousa `LUNGE` à frente do corpo.
const OVER := 0.14
const PUSHED := 0.42
const LATE := 0.20
const ODD := 0.20
const LUNGE := 0.42
## O pé pousa com o quadril um pouco atrás do meio das duas pontas: quem está embaixo dele é o tornozelo. No passo largo,
## menos: a perna da frente não alcançaria. E nunca depois de o quadril passar `PAST` da ponta do pé de apoio.
const AHEAD := 0.16
const PAST := 0.22
## Onde o quadril está, contado da ponta do pé de apoio, quando o outro pé passa por ele: uns 5 cm à frente do tornozelo.
const OVER_FOOT := -0.08
## Até onde a ponta do pé pousa à frente do quadril.
const FAR := 0.54
## O mesmo apoio duplo no ciclo gravado.
const LOADED := 0.11
## Segundos de um passo: o mais curto cresce com o tamanho dele, e nenhum pé fica no ar mais que `SLOW`.
const QUICK := Vector2(0.11, 0.17)
const SLOW := 0.62
## Altura da ponta do pé no meio do passo, em pernas.
const CLEAR := 0.050
## Sola no chão: altura da ponta e do tornozelo, em U, e a inclinação do pé, em radianos.
const TIP := 0.02
const ANKLE := 0.12
const FOOT := 0.55
const FLAT := 0.183
## Até onde o calcanhar sobe no fim do empurrão, em radianos.
const HEEL_UP := 1.0
## Largura da passada no meio do caminho, em relação à da guarda.
const NARROW := 0.62
## Até onde a perna estica, em pernas, quanto a bacia anda abaixo da gravada e quanto ela guarda da altura da guarda: quem
## luta baixo atravessa a lona um pouco mais baixo.
const REACH := 0.985
const LOW := 0.030
const CROUCH := 0.25
## Quanto o corpo anda até a caminhada começar, em pernas: o balanço de quem espera o sinal não é passo. Quem está no ar,
## quicando na guarda, pousa antes.
const STARTS := 0.03
## Pressa com que a bacia, o tronco e os braços acompanham o compasso dos pés, por segundo: o corpo tem massa.
const FOLLOW := 26.0
## Quanto o braço e o antebraço saem da guarda no meio do caminho: o cotovelo desce para o lado do corpo e balança com o
## passo, as mãos ficam prontas na altura do peito.
const ARMS := Vector2(0.80, 0.42)
## Quanto a guarda leva para assumir o corpo depois da chegada, ou quando um lance interrompe o caminho.
const SETTLE_S := 0.26
const BREAK_S := 0.16

## A caminhada é reta. Quando o atleta sai dela para o lado, ou a lona gira embaixo dos pés, um pé pisado fica a mais que isto do
## corpo, em pernas, e quem continua é a base de luta: daqui em diante a bacia teria de sentar para alcançar.
const ASTRAY := 0.40
const SUNK := 0.10

## Andando agora. Depois da chegada `_fade` ainda cede o corpo para a guarda.
var on := false
var _quit := false
var _seen := -9
var _fade := 0.0
var _rate := 1.0
var _wait := 0.0
var _clip := {}
## Quadro da gravação em que cada pé pousa (direito, esquerdo) e a inclinação dela com a sola no chão.
var _land := Vector2.ZERO
var _level := Vector2.ZERO
var _total := 0.0
## Passos que faltam (0 é o último, do pé da frente da guarda), o andamento do atual e se há pé no ar.
var _m := -1
var _q := 0.0
var _flying := false
var _count := 2
var _length := STEP
## Onde o quadril estava, contado da ponta do pé de apoio, quando o pé do passo atual saiu do chão.
var _lift := 0.0
## Quanto o corpo já tinha andado quando o último pé pousou, e há quanto tempo os dois estão no chão.
var _open := 0.0
var _both := 0.0
var _t := 0.0
## O mesmo quadro da gravação visto pelo corpo, sem os trancos do compasso dos pés, e a velocidade dele.
var _beat := Vector2.ZERO
var _right := false
var _drop := 0.0
## Por papel (0 é o pé de trás da guarda, 1 o da frente): onde a ponta do pé pisa, de onde saiu e para onde aponta.
var _spot := [Vector3.ZERO, Vector3.ZERO]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _goal := Vector3.ZERO
var _way := [Vector3.RIGHT, Vector3.RIGHT]
var _way_from := [Vector3.RIGHT, Vector3.RIGHT]
## Inclinação do pé e altura da ponta no quadro em que o atleta começou a andar.
var _tilt := [FLAT, FLAT]
var _high := [0.0, 0.0]
## A bacia na largada, contada do ponto da lona embaixo do atleta, a altura da guarda sem os solavancos dela e onde a bacia
## ficou no quadro anterior.
var _home := Vector3.ZERO
var _tall := 0.0
var _hip := Vector3.ZERO
## De onde ele largou e quanto já andou, em pernas, e a velocidade, em pernas por segundo. O alvo também anda: o que falta
## para chegar não diz isso.
var _origin := Vector3.ZERO
var _gone := 0.0
var _speed := 0.0
var _age := 0.0
## Sobra da caminhada sobre a guarda na hora em que ela acaba: pontos, linha da bacia e do peito, olhar e mãos.
var _over := PackedVector3Array()
var _bent := [Vector3.ZERO, Vector3.ZERO]
var _look := Vector3.ZERO
var _palms := Vector3.ZERO
## A ponta de cada pé como está na tela, com a altura.
var _shown := [Vector3.ZERO, Vector3.ZERO]


func reset() -> void:
	on = false
	_fade = 0.0
	_wait = 0.0
	_quit = false


## Ainda manda no corpo.
func live() -> bool:
	return on or _fade > 0.0


## A lona girou embaixo deles: o que está pisado vai junto.
func follow_mat(from: Vector2, to: Vector2) -> void:
	if not live():
		return
	var spin := Basis(Vector3.UP, from.x - to.x)
	_goal = FightStage2D.on_mat(_goal, from, to)
	_hip = FightStage2D.on_mat(_hip, from, to)
	_origin = FightStage2D.on_mat(_origin, from, to)
	for n in 2:
		_spot[n] = FightStage2D.on_mat(_spot[n], from, to)
		_from[n] = FightStage2D.on_mat(_from[n], from, to)
		_way[n] = spin * (_way[n] as Vector3)
		_way_from[n] = spin * (_way_from[n] as Vector3)


## Um quadro do atleta `i` na vista. `goal` é a pose de guarda e `line`, a linha da bacia e do peito dela. O passo de
## guarda (`Capture`) recebe de volta os pés que estão na tela, e dali ele segue quando a caminhada termina.
func drive(view: FightView3D, f: Dictionary, i: int, goal: PackedVector3Array, line: Array, u: float) -> Dictionary:
	if view._tick - _seen > 1:
		reset()
	_seen = view._tick
	var left := view.brain.out_left(i)
	if left < 0.0 and not live():
		_wait = 0.0
		return {}
	var r: Rig2D = f.rig
	var south := (r.lead() == "n") == (r.dir > 0.0)
	var turn := FightView3D._facing(r, view.brain.rigs[1 - i])
	var spin := Basis(Vector3.UP, turn) * Basis(Capture.world(Vector3.RIGHT, r.dir, south), Vector3.UP, Capture.world(Vector3.BACK, r.dir, south))
	var base := Capture.base_of(r)
	var root := Vector3((r.joints(0.0, 0.0, 1.0).hip as Vector2).x, 0.0, float(r.pose.get("orbit", 0.0)) + float(r.pose.get("zz", 0.0)))
	var walking := on
	var seen: PackedVector3Array = f.get("shown", PackedVector3Array())
	var out := pose(goal, line, r, f.body, root, left, turn, spin, PackedVector3Array([Vector3(-0.46 * base.x, 0.0, 0.5 * base.y), Vector3(0.54 * base.x, 0.0, -0.5 * base.y)]), u, view._dt, seen, view.brain.setting_off())
	if walking:
		# Interrompido com um pé no alto, ele desce pelo passo de guarda.
		var feet: Capture.Footwork = view._capture._walk[i]
		if on or not _flying:
			feet.adopt(_spot[0], _spot[1], 0.45 * u)
		else:
			feet.adopt(_shown[0], _shown[1], 0.10 * u)
		feet.lift = [0.0, 0.0]
	return out


## `goal` é a pose de guarda deste quadro e `line` a linha da bacia e do peito dela; `root`, o ponto da lona embaixo do
## atleta; `left`, quanto falta para ele chegar, em U (negativo: ninguém está saindo do canto); `stance`, a base da guarda
## em pernas ([de trás, da frente]) nos eixos de `spin`; `seen`, o corpo que está na tela; `going`, se o sinal já acabou.
## Vazio quando a pose é só a da guarda.
func pose(goal: PackedVector3Array, line: Array, r: Rig2D, body: Human3D, root: Vector3, left: float, turn: float, spin: Basis, stance: PackedVector3Array, u: float, dt: float,
		seen := PackedVector3Array(), going := true) -> Dictionary:
	var legs := (r.thigh_length + r.shin_length) * u
	var south := (r.lead() == "n") == (r.dir > 0.0)
	var side := [1, 0] if south else [0, 1]
	left /= legs
	if left < WORTH:
		_quit = false
	if on and left < 0.0:
		# Um lance, a queda ou o corte da cena acabou com o caminho: a guarda assume de onde os pés estão.
		_stop(SETTLE_S if _m < 0 else BREAK_S)
	elif not on:
		if left < WORTH:
			_wait = 0.0
		else:
			# Enquanto o árbitro não libera ele espera em guarda. O passo começa de onde os pés estiverem na hora.
			_wait = maxf(_wait, left) if going else left
			var still := seen.size() != LooseBody.COUNT or minf(seen[TO].y, seen[TO + 1].y) < 0.06 * u
			if going and not _quit and left < _wait - (STARTS if still else 3.0 * STARTS):
				_start(seen if seen.size() == LooseBody.COUNT else goal, goal, r, root, _wait, left, stance, side, u)
	if on:
		var ahead := Vector3(r.dir, 0.0, 0.0)
		var gone := (root - _origin).dot(ahead) / legs
		if dt > 0.0:
			_speed = lerpf(_speed, maxf(0.0, (gone - _gone) / dt), 1.0 - exp(-dt * 20.0))
		_gone = gone
		_age += dt
		_walk(root + ahead * left * legs, ahead, left, goal, spin, stance, side, legs, dt)
		if on and _astray(root, ahead, legs):
			_stop(BREAK_S)
			_quit = true
	if on:
		var out := _body(goal, line, r, body, root, maxf(left, 0.0), turn, side, legs, u, dt)
		_keep(out, goal, line)
		return out
	_fade = maxf(0.0, _fade - dt * _rate)
	return _hand_over(goal, line, u) if _fade > 0.0 and _over.size() == LooseBody.COUNT else {}


## Um pé pisado ficou longe demais para o lado, ou a bacia já desce atrás dele?
func _astray(root: Vector3, ahead: Vector3, legs: float) -> bool:
	if _drop > SUNK * legs:
		return true
	var flying := (1 if _m % 2 == 0 else 0) if _flying else -1
	for n in 2:
		if n != flying and absf(((_spot[n] as Vector3) - root).dot(ahead.cross(Vector3.UP))) > ASTRAY * legs:
			return true
	return false


## O que a caminhada tem a mais que a guarda neste quadro: é isso que some aos poucos depois da chegada.
func _keep(out: Dictionary, goal: PackedVector3Array, line: Array) -> void:
	_over = (out.points as PackedVector3Array).duplicate()
	for k in LooseBody.COUNT:
		_over[k] -= goal[k]
	_bent = [(out.spine[0] as Vector3) - (line[0] as Vector3).normalized(), (out.spine[1] as Vector3) - (line[1] as Vector3).normalized()]
	_look = out.gaze
	_palms = out.palms


## A guarda já manda no corpo e nos pés; a diferença que a caminhada deixou se desfaz por cima dela, com os ossos do
## tamanho certo e a ponta do pé no mesmo caminho.
func _hand_over(goal: PackedVector3Array, line: Array, u: float) -> Dictionary:
	var w := smoothstep(0.0, 1.0, _fade)
	var out := goal.duplicate()
	for k in LooseBody.COUNT:
		out[k] += _over[k] * w
	# Com a bacia ainda alta a perna que segura o corpo não alcançaria o chão: quem desce é a bacia, e não o pé que sobe.
	var need := 0.0
	for s in 2:
		var ankle := out[TO + s] + out[TO + s].direction_to(out[AN + s]) * goal[TO + s].distance_to(goal[AN + s])
		var long := (goal[HP + s].distance_to(goal[KN + s]) + goal[KN + s].distance_to(goal[AN + s])) * 0.998
		var across := Vector2(ankle.x - out[HP + s].x, ankle.z - out[HP + s].z).length()
		var short := out[HP + s].y - ankle.y - sqrt(maxf(0.0, long * long - across * across))
		need = maxf(need, short * (1.0 - smoothstep(0.02, 0.14, goal[TO + s].y / u)))
	for k in LooseBody.COUNT:
		if k < AN:
			out[k].y -= need
	out[NECK] = out[HIP] + out[HIP].direction_to(out[NECK]) * goal[HIP].distance_to(goal[NECK])
	out[HEAD] = out[NECK] + out[NECK].direction_to(out[HEAD]) * goal[NECK].distance_to(goal[HEAD])
	for s in 2:
		out[EL + s] = out[SH + s] + out[SH + s].direction_to(out[EL + s]) * goal[SH + s].distance_to(goal[EL + s])
		out[WR + s] = out[EL + s] + out[EL + s].direction_to(out[WR + s]) * goal[EL + s].distance_to(goal[WR + s])
		out[AN + s] = out[TO + s] + out[TO + s].direction_to(out[AN + s]) * goal[TO + s].distance_to(goal[AN + s])
		var bent := Motion.solve(out[HP + s], out[KN + s], out[AN + s], out[KN + s] - (out[HP + s] + out[AN + s]) * 0.5, goal[HP + s].distance_to(goal[KN + s]), goal[KN + s].distance_to(goal[AN + s]), 0.1, 1.0)
		out[TO + s] += (bent[1] as Vector3) - out[AN + s]
		out[KN + s] = bent[0]
		out[AN + s] = bent[1]
	return {"points": out, "roll": 0.0, "gaze": _look * w, "spine": [(line[0] as Vector3).normalized() + (_bent[0] as Vector3) * w, (line[1] as Vector3).normalized() + (_bent[1] as Vector3) * w],
		"palms": Vector3(_palms.x, _palms.y, _palms.z * w)}


## `seen` são os pés que estão na tela: é deles que o primeiro passo sai.
func _start(seen: PackedVector3Array, goal: PackedVector3Array, r: Rig2D, root: Vector3, total: float, left: float, stance: PackedVector3Array, side: Array, u: float) -> void:
	var spring := float(r.manner.tempo) * float(r.manner.bounce)
	_clip = Capture.clip(WALKS[0 if spring < 0.82 else (2 if spring > 1.12 else 1)])
	if _clip.is_empty():
		_wait = 0.0
		return
	_read_cycle()
	on = true
	_fade = 1.0
	_wait = 0.0
	_total = total
	# O pé da frente da guarda pousa por último. Quem sai primeiro é o de trás, porque a base já é meio passo dado.
	_count = 2
	_length = total - (stance[1].x - stance[0].x)
	var best := absf(_length - STEP)
	for n in range(3, 9):
		var odd := n % 2 == 1
		var opens := maxf(stance[0].x - total * float(n - 2) / float(n - 1), LUNGE + 0.17 - total)
		var long := (stance[0].x - opens) / float(n - 2) if odd else (total - stance[1].x + stance[0].x) / float(n - 1)
		if absf(long - STEP) + (ODD if odd else 0.0) < best:
			best = absf(long - STEP) + (ODD if odd else 0.0)
			_count = n
			_length = long
	_right = side[1] == 0
	_m = _count - 1
	_q = 0.0
	_flying = false
	_open = 0.0
	_both = 1.0
	_drop = 0.0
	_t = _landed(_count)
	if _count % 2 == 1:
		# O pé da frente já está adiante do outro: ele entra na passada gravada com meio caminho andado.
		_t = lerpf(_t, _landed(_count - 1), 0.6)
	_beat = Vector2(_t, 0.0)
	_home = goal[HIP] - root
	_tall = goal[HIP].y
	_hip = goal[HIP]
	_origin = root
	_gone = 0.0
	_speed = 0.0
	_age = 0.0
	for n in 2:
		var s: int = side[n]
		var foot := seen[TO + s] - seen[AN + s]
		_spot[n] = Vector3(seen[TO + s].x, 0.0, seen[TO + s].z)
		_way[n] = Vector3(foot.x, 0.0, foot.z).normalized()
		_way_from[n] = _way[n]
		_tilt[n] = asin(clampf(-foot.normalized().y, -1.0, 1.0))
		_high[n] = seen[TO + s].y / u


func _stop(seconds: float) -> void:
	on = false
	_rate = 1.0 / seconds


## Onde a passada recorta o ciclo: cada pé pousa quando está mais à frente do outro.
func _read_cycle() -> void:
	var best := Vector2(-INF, -INF)
	for t in int(_clip.n):
		var p := Capture.read(_clip, t, true, 20)
		var gap := p[Capture.R_ANKLE].x - p[Capture.L_ANKLE].x
		if gap > best.x:
			best.x = gap
			_land.x = t
		if -gap > best.y:
			best.y = -gap
			_land.y = t
	_level = Vector2(_pitch(Capture.R_FOOT, _land.x + 0.25 * float(_clip.n)), _pitch(Capture.L_FOOT, _land.y + 0.25 * float(_clip.n)))


## Quanto o pé gravado aponta para baixo, em radianos: perto de zero no pouso do calcanhar, mais de um na saída da ponta.
func _pitch(part: int, t: float) -> float:
	return asin(clampf(-Capture.read(_clip, t, true, 20)[part].normalized().y, -1.0, 1.0))


## Quadro da gravação, sem dar a volta, em que o passo `m` pousa.
func _landed(m: int) -> float:
	var n := float(_clip.n)
	var front := _land.x if _right else _land.y
	var back := _land.y if _right else _land.x
	var out := front
	for k in m:
		out -= fposmod((front - back) if k % 2 == 0 else (back - front), n)
	return out


## Onde a ponta do pé do passo `m` pousa, em pernas, contando do ponto de chegada. O passo `_count` é o pé de apoio do
## primeiro, antes de sair do lugar.
func _mark(m: int, stance: PackedVector3Array) -> float:
	if m == 0:
		return stance[1].x
	return stance[0].x - (_length * float(m - 1) if m < _count or _count % 2 == 0 else _total)


## Onde o quadril está, contado da ponta do pé de apoio, quando o outro pousa `long` à frente dela.
func _lands(long: float) -> float:
	return minf(0.5 * long - AHEAD + 0.35 * maxf(0.0, long - 0.70), PAST)


func _walk(goal_at: Vector3, ahead: Vector3, left: float, goal: PackedVector3Array, spin: Basis, stance: PackedVector3Array, side: Array, legs: float, dt: float) -> void:
	var n := float(_clip.n)
	if _m < 0:
		# Os dois pés já estão no lugar da guarda: a sola do último assenta e o corpo termina de chegar em cima deles. Se a
		# luta já o levou para mais perto ou para trás, dali em diante é o passo de guarda.
		_both += dt
		_t = minf(_t + dt * 60.0, _landed(0) + 0.10 * n)
		var body_at := goal_at - ahead * left * legs
		if left < 0.02 or ((_spot[1] as Vector3) - body_at).dot(ahead) / legs - stance[1].x < 0.02 or _both > 0.5:
			_stop(SETTLE_S)
		return
	var first := _m == _count - 1
	var role := 1 if _m % 2 == 0 else 0
	# Onde a passada gravada está quando o pé de apoio recebe o peso e quando o outro sai do chão.
	var took := _landed(_m + 1)
	var leaves := took + LOADED * n
	if first and role == 1:
		took = lerpf(took, _landed(_m), 0.6)
		leaves = took
	# Tudo daqui em diante se mede da ponta do pé que está no chão: ele é o que não muda de lugar.
	var body_at := (goal_at - ahead * left * legs).dot(ahead) / legs
	if not _flying:
		_both += dt
		var rear := body_at - (_spot[role] as Vector3).dot(ahead) / legs
		var ready := 0.0
		if first:
			var hip := _hip.dot(ahead) / legs
			var ankle := (_spot[1] as Vector3).dot(ahead) / legs - 0.15
			ready = 1.0 if role == 1 else maxf(_gone / LATE, maxf(inverse_lerp(OVER + 0.12, OVER, ankle - hip), inverse_lerp(PUSHED - 0.12, PUSHED, hip - (_spot[0] as Vector3).dot(ahead) / legs)))
		else:
			ready = maxf((_gone - _open) / (BOTH * clampf(_length / STEP, 0.5, 1.2)), inverse_lerp(PUSHED - 0.12, PUSHED, rear))
		ready = clampf(ready, 0.0, 1.0)
		_t = minf(_t + dt * 150.0, maxf(_t, lerpf(took, leaves, ready)))
		if ready < 1.0 or _both < 0.05:
			return
		_flying = true
		_lift = body_at - (_spot[1 - role] as Vector3).dot(ahead) / legs
		_q = 0.0
		_from[role] = _spot[role]
		_way_from[0] = _way[0]
		_way_from[1] = _way[1]
	var s: int = side[role]
	var mark := goal_at + ahead * _mark(_m, stance) * legs + Vector3(0, 0, (spin * Vector3(0, 0, stance[role].z)).z * legs * NARROW)
	if _m < 2:
		mark = goal_at + spin * stance[role] * legs
	var stood := (_spot[1 - role] as Vector3).dot(ahead) / legs
	var long := mark.dot(ahead) / legs - stood
	var lands := maxf(_lands(long), _lift + 0.10)
	# Se o corpo demora, o pé pousa mais perto dele, e não com a perna esticada à frente.
	var comes := minf(lands, body_at - stood + _speed * SLOW * (1.0 - _q))
	mark -= ahead * maxf(0.0, long - comes - FAR) * legs
	mark.y = 0.0
	if _q > 0.72:
		# No fim do passo o pé já escolheu onde pisar.
		mark = _goal
	_goal = mark
	var span := (_from[role] as Vector3).distance_to(mark) / legs
	_q = minf(1.0, clampf(inverse_lerp(_lift, lands, body_at - stood), _q + dt / SLOW, _q + dt / (QUICK.x + QUICK.y * span)))
	_t = minf(_t + dt * 150.0, lerpf(leaves, _landed(_m), _q))
	# A ponta sai devagar, passa depressa pela outra perna e freia antes de pousar, como na gravação. Ela cruza o pé de
	# apoio junto com o quadril: depois disso o corpo estaria caindo para a frente.
	var cross := clampf(inverse_lerp(_lift, lands, OVER_FOOT), 0.34, 0.5)
	_spot[role] = (_from[role] as Vector3).lerp(mark, smoothstep(0.0, 1.0, pow(_q, log(0.5) / log(cross))))
	var guard := goal[TO + s] - goal[AN + s]
	var toward := Vector3(guard.x, 0.0, guard.z).normalized()
	if _m > 0:
		# No caminho a ponta do pé abre uns dez graus para fora.
		toward = ahead.rotated(Vector3.UP, (-0.19 if s == 0 else 0.19))
	_way[role] = _turned(_way_from[role], toward, smoothstep(0.05, 0.95, _q))
	if _m == 0:
		# O pé de trás gira na ponta até o ângulo da guarda enquanto o outro dá o último passo.
		var rear: int = side[0]
		var base := goal[TO + rear] - goal[AN + rear]
		_way[0] = _turned(_way_from[0], Vector3(base.x, 0.0, base.z).normalized(), smoothstep(0.35, 1.0, _q))
	if _q >= 1.0:
		_flying = false
		_open = _gone
		_both = 0.0
		_m -= 1


## Do rumo `a` para o `b`, no plano da lona.
static func _turned(a: Vector3, b: Vector3, w: float) -> Vector3:
	if b.length_squared() < 0.5:
		return a
	return a.rotated(Vector3.UP, a.signed_angle_to(b, Vector3.UP) * w)


static func _slerp(a: Vector3, b: Vector3, w: float) -> Vector3:
	a = a.normalized()
	b = b.normalized()
	return a if w <= 0.0 else a.slerp(b, w).normalized()


## Quem fica para trás na passada sobe na ponta do pé: o calcanhar levanta até a perna alcançar, em vez de a bacia
## afundar atrás dele. É assim que a perna empurra o corpo.
static func _push_off(hip: Vector3, toe: Vector3, sole: Vector3, reach: float, u: float) -> Vector3:
	var flat := Vector3(sole.x, 0.0, sole.z)
	if flat.length_squared() < 0.0001 or hip.distance_to(toe + sole * FOOT * u) <= reach:
		return sole
	flat = flat.normalized()
	var low := asin(clampf(sole.y, 0.0, 1.0))
	for n in 5:
		low = minf(low + 0.2, HEEL_UP)
		sole = flat * cos(low) + Vector3.UP * sin(low)
		if hip.distance_to(toe + sole * FOOT * u) <= reach:
			break
	return sole


func _body(goal: PackedVector3Array, line: Array, r: Rig2D, body: Human3D, root: Vector3, left: float, turn: float, side: Array, legs: float, u: float, dt: float) -> Dictionary:
	var at := func(v: Vector3) -> Vector3: return Capture.world(v, r.dir, false, turn)
	var pull := (_t - _beat.x) * FOLLOW * FOLLOW - 2.0 * FOLLOW * _beat.y
	_beat.y += pull * dt
	_beat.x += _beat.y * dt
	var now := Capture.read(_clip, _beat.x, true, 20)
	var gone := _gone
	# O corpo sai da guarda nos primeiros centímetros, ou enquanto pega impulso, e volta a ela nos últimos.
	var w := smoothstep(0.0, 0.20, maxf(gone, 0.5 * _age)) * smoothstep(0.02, 0.32, left)
	var loose := smoothstep(0.03, 0.34, gone) * smoothstep(0.12, 0.72, left)
	# A bacia de quem anda gira uns 4 graus para cada lado; a gravação dessas passadas exagera um pouco.
	var guard_pelvis := LooseBody._basis(line[0], goal[HP] - goal[HP + 1])
	var guard_chest := LooseBody._basis(line[1], goal[SH] - goal[SH + 1])
	var walk_pelvis := Capture.frame(at.call(now[Capture.HIP_F].lerp(Vector3.RIGHT, 0.22)), at.call(now[Capture.HIP_U].lerp(Vector3.UP, 0.22)))
	var walk_chest := Capture.frame(at.call(now[Capture.CHEST_F]), at.call(now[Capture.CHEST_U]))
	var pelvis := Basis(guard_pelvis.get_rotation_quaternion().slerp(walk_pelvis.get_rotation_quaternion(), w))
	var chest := Basis(guard_chest.get_rotation_quaternion().slerp(walk_chest.get_rotation_quaternion(), w))
	# O que a bacia adianta e atrasa em cada passo, medido contra um andar sem balanço nenhum.
	var sway := Capture.advance(_clip, _beat.x) - float(_clip.stride) * fposmod(_beat.x, float(_clip.n)) / float(_clip.n)
	var hip: Vector3 = root + at.call(Vector3(sway, 0.0, now[Capture.HIP].z * 0.8) * legs)
	hip.y = ANKLE * u + (now[Capture.HIP].y - 0.165 - LOW) * legs
	_tall = lerpf(_tall, goal[HIP].y, 1.0 - exp(-dt * 6.0))
	hip.y -= maxf(0.0, hip.y - _tall) * CROUCH
	# Sai de onde a bacia estava na largada e chega onde a guarda a quer.
	hip = (root + _home).lerp(hip, smoothstep(0.0, 0.32, gone))
	hip = goal[HIP].lerp(hip, smoothstep(0.0, 0.30, left))
	# --- Pés: a ponta pisa onde foi decidido; a inclinação é a da gravação.
	var soles := [Vector3.ZERO, Vector3.ZERO]
	var tips := [Vector3.ZERO, Vector3.ZERO]
	var half := goal[HP].distance_to(goal[HP + 1]) * 0.5
	var flying := (1 if _m % 2 == 0 else 0) if _flying else -1
	var need := 0.0
	var begun := smoothstep(0.0, 0.12, _age)
	for n in 2:
		var s: int = side[n]
		var pitch := _pitch(Capture.R_FOOT if s == 0 else Capture.L_FOOT, _t) - (_level.x if s == 0 else _level.y) + FLAT
		if _m == _count - 1 and n == _m % 2:
			# Quem segura o corpo na largada já estava pisado: ali não há calcanhar chegando antes da ponta.
			pitch = maxf(pitch, FLAT)
		pitch = lerpf(_tilt[n], clampf(pitch, -0.22, 1.35), begun)
		var tip: Vector3 = _spot[n]
		# Com o calcanhar pousado e a ponta no ar quem está no chão é o calcanhar.
		tip.y = lerpf(_high[n], maxf(TIP, ANKLE - sin(pitch) * FOOT), begun) * u
		if n == flying:
			tip.y += CLEAR * legs * sin(PI * pow(_q, 0.85))
		var sole := -(_way[n] as Vector3) * cos(pitch) + Vector3.UP * sin(pitch)
		var joint := hip + pelvis.z * half * (1.0 if s == 0 else -1.0)
		var behind := (tip - hip).dot(at.call(Vector3.RIGHT)) < 0.0
		if behind:
			sole = _push_off(joint, tip, sole, legs * REACH, u)
		var ankle := tip + sole * FOOT * u
		var across := Vector2(ankle.x - joint.x, ankle.z - joint.z).length()
		var short := joint.y - ankle.y - sqrt(maxf(0.0, legs * legs * REACH * REACH - across * across))
		# A perna no ar não puxa a bacia: o pé é que vem atrás dela. Só no fim do passo o corpo desce para ele pousar.
		need = maxf(need, short * (1.0 if n != flying else smoothstep(0.55, 0.95, _q)))
		tips[n] = tip
		soles[n] = sole
		_shown[n] = tip
	# Onde a perna não alcança o pé pisado quem desce é a bacia, sem degrau.
	_drop = maxf(lerpf(_drop, need, 1.0 - exp(-dt * 16.0)), need - 0.03 * legs)
	hip.y -= _drop
	if flying >= 0:
		var joint := hip + pelvis.z * half * (1.0 if int(side[flying]) == 0 else -1.0)
		var ankle: Vector3 = tips[flying] + (soles[flying] as Vector3) * FOOT * u
		tips[flying] += joint + (ankle - joint).limit_length(legs * REACH) - ankle
		_shown[flying] = tips[flying]
	var out := PackedVector3Array()
	out.resize(LooseBody.COUNT)
	out[HIP] = hip
	_hip = hip
	var spine := _slerp(goal[NECK] - goal[HIP], at.call(now[Capture.NECK]), w)
	out[NECK] = hip + spine * goal[HIP].distance_to(goal[NECK])
	var crown: Vector3 = (at.call(now[Capture.HEAD_U].lerp(Vector3.UP, 0.4)) as Vector3).normalized()
	out[HEAD] = out[NECK] + _slerp(goal[HEAD] - goal[NECK], crown + at.call(Vector3.RIGHT) * 0.24, w) * goal[NECK].distance_to(goal[HEAD])
	var eased := chest * guard_chest.transposed()
	var arm := [r.upper_arm * r.reach_k * u, r.forearm * r.reach_k * u]
	var leg := [r.thigh_length * u, r.shin_length * u]
	for n in 2:
		var s: int = side[n]
		var flank := 1.0 if s == 0 else -1.0
		var s0 := out[NECK] + chest * body.shoulder_offset(s, u)
		# Quem tem dorsal e peito largos anda com o braço mais afastado.
		var upper: Vector3 = at.call(now[Capture.R_UP if s == 0 else Capture.L_UP] + Vector3(0, 0, flank * (0.05 + 0.10 * clampf(r.chest_k - 0.9, 0.0, 0.5))))
		var fore: Vector3 = at.call(now[Capture.R_FORE if s == 0 else Capture.L_FORE])
		var el := s0 + _slerp(eased * (goal[EL + s] - goal[SH + s]), upper, loose * ARMS.x) * float(arm[0])
		out[SH + s] = s0
		out[EL + s] = el
		out[WR + s] = el + _slerp(eased * (goal[WR + s] - goal[EL + s]), fore, loose * ARMS.y) * float(arm[1])
		var h0 := hip + pelvis.z * half * flank
		var ankle: Vector3 = tips[n] + soles[n] * FOOT * u
		var kn: Vector3 = h0 + at.call(now[Capture.R_THIGH if s == 0 else Capture.L_THIGH]) * float(leg[0])
		# O joelho dobra para onde a bacia e o pé apontam.
		var front := (pelvis.x + (_way[n] as Vector3)).normalized()
		var bent := Motion.solve(h0, kn, ankle, kn - (h0 + ankle) * 0.5 + front * 0.6 * u, leg[0], leg[1], 0.1, 1.0)
		out[HP + s] = h0
		out[KN + s] = bent[0]
		out[AN + s] = bent[1]
		out[TO + s] = bent[1] + (tips[n] as Vector3) - ankle
	var sight: Vector3 = (at.call(Vector3.RIGHT) - Vector3.UP * 0.10).normalized()
	return {"points": out, "roll": 0.0, "gaze": sight * w, "spine": [pelvis.y, chest.y], "palms": Vector3(0.34, 0.34, 0.5 * loose)}
