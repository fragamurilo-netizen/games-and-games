class_name BikeRide
extends RefCounted
## Bicicleta de verdade (GDD cap. 10 "bicicleta que cansa", 15 e 17). Quem anda é a perna:
##   · potência do ciclista (passeio ~210 W, forte/em pé ~720 W) contra a gravidade da ladeira,
##     o rolamento do pneu (asfalto quase nada, terra pesa, areia fofa quase não deixa andar) e o
##     ar (cresce com o quadrado da velocidade). No plano dá ~25 km/h passeando; na subida a
##     velocidade cai e na descida passa disso sem pedalar;
##   · marchas automáticas pela cadência (~85 rpm, ~100 em pé); o pedivela gira com a perna e
##     fica parado na banguela;
##   · fôlego (o mesmo do nado): acima do limiar gasta, abaixo recupera; cansado, a força cai;
##   · curva: esterço que diminui com a velocidade, inclinação para dentro pela aceleração
##     lateral; passou da aderência do chão, a roda escorrega e o ciclista cai;
##   · freio limitado pelo atrito do chão; devagar demais sem pedalar, põe o pé no chão;
##   · pulo (bunny hop) para subir meio-fio e passar buraco; batida forte joga o ciclista longe.
## Parâmetros em data/rides.json ("bicicleta"). A queda é lida pelo jogador em `fall`.

const G := 9.8

var v: Vehicle
var c: Dictionary = {}
var rider_mass := 75.0
var ratios: Array = []
var stamina := 1.0            # 0..1 (o jogador sincroniza com Swimmer.stamina)
var power := 0.0              # W na pedalada
var cadence := 0.0            # rpm
var gear := 0
var crank := 0.0              # rad
var lean := 0.0               # rad, + = esquerda
var standing := false
var foot_down := true
var fall := ""                # motivo da queda neste quadro ("" = nenhuma)
var fall_speed := 0.0         # velocidade na hora da queda (m/s)
var hits := 0
var _shift_t := 0.0


func setup(vehicle: Vehicle) -> void:
	v = vehicle
	c = DB.rides.get("bicicleta", {})
	rider_mass = float(c.get("massa_ciclista", 75.0))
	ratios = v.def.get("marchas", c.get("marchas", [1.0, 1.5, 2.0, 2.5]))
	gear = 0


func mass() -> float:
	return v.mass + rider_mass


func _f(k: String, d: float) -> float:
	return float(v.def.get(k, c.get(k, d)))


func gear_label() -> String:
	return "%dª" % (gear + 1)


## Um quadro de pedalada. thr/brk 0..1, steer -1..1 (+ = esquerda), jump = apertou o pulo,
## sprint = pedalar em pé.
func drive(delta: float, thr: float, brk: float, steer_in: float, jump: bool, sprint: bool) -> void:
	fall = ""
	var m := mass()
	var air := v._vy != 0.0
	var spd := absf(v.speed)
	var surf := v.chassis.surface
	var crr := float((c.get("rolamento", {}) as Dictionary).get(surf, 0.01)) * float(v.def.get("rolamento_mult", 1.0))
	var slope := sin(v.chassis.ground_pitch) if v.chassis.has_ground else 0.0
	standing = sprint and thr > 0.05 and stamina > 0.05
	# potência da perna, que cai com o cansaço
	var pmax := _f("potencia_forte_w", 720.0) if standing else _f("potencia_passeio_w", 210.0)
	var tired := 0.3 + 0.7 * smoothstep(0.0, 0.35, stamina)
	power = thr * pmax * tired if not air else 0.0
	var f_drive := minf(power / maxf(spd, 1.2), _f("forca_max_n", 520.0) * (1.35 if standing else 1.0))
	f_drive = minf(f_drive, v.chassis.grip * m * G * 0.6)   # a roda de trás tem ~60% do peso
	var cda := float(v.def.get("cda", c.get("cda_em_pe" if standing else "cda_sentado", 0.48)))
	var acc := f_drive / m - (G * slope if not air else 0.0) - 0.6 * cda * v.speed * absf(v.speed) / m
	v.speed += acc * delta
	if not air:
		var brake_a := brk * _f("freio_g", 0.62) * G * minf(v.chassis.grip, 1.0)
		v.speed = move_toward(v.speed, 0.0, (crr * G + v.chassis.rolling * 0.15 + brake_a) * delta)
	v.speed = clampf(v.speed, -2.5, 25.0)
	v.set_brake(brk > 0.1)
	# fôlego: acima do limiar gasta, abaixo recupera
	var lim := _f("limiar_w", 170.0)
	if power > lim:
		stamina -= (power - lim) / 1000.0 * _f("gasto_por_kj", 0.04) * delta
	else:
		stamina += _f("volta_folego_s", 0.06) * (1.0 - power / lim) * delta
	stamina = clampf(stamina, 0.0, 1.0)
	_gears(delta, thr)
	# direção: esterço menor em velocidade; a bicicleta deita para dentro da curva
	var st_max := lerpf(_f("esterco_max", 0.72), _f("esterco_rapido", 0.12), clampf(spd / 9.0, 0.0, 1.0))
	v.steer = move_toward(v.steer, steer_in * st_max, delta * 3.0)
	var L := maxf(v.chassis.wheelbase(), 0.8)
	var yaw_rate := v.speed * tan(v.steer) / L
	var a_lat := v.speed * yaw_rate
	lean = lerpf(lean, atan(a_lat / G), clampf(delta * 7.0, 0.0, 1.0))
	if not air and absf(a_lat) > _f("derrapa_g", 0.92) * G * v.chassis.grip and spd > 2.0:
		fall = "derrapou"
	v.rotate_y(yaw_rate * delta)
	# anda, bate, segue o chão
	var fwd := v.global_transform.basis.z
	v.velocity = fwd * v.speed
	var before := v.global_position
	var pre := v.velocity
	v.move_and_slide()
	var nv := v._resolve_hits(pre)
	var lost := (pre - nv).length()
	v.speed = nv.dot(fwd)
	v.velocity = nv
	if lost > _f("queda_batida_ms", 2.6):
		fall = "bateu"
		hits += 1
	v.chassis.sample(delta)
	v._follow_ground(delta)
	if Ocean.current:
		v.speed *= Ocean.current.car_step(v, delta)
	if jump and not air and spd > 0.6:
		v.hop(_f("pulo_ms", 2.5))
	fall_speed = maxf(spd, pre.length())
	foot_down = spd < _f("pe_no_chao_ms", 0.8) and thr < 0.05
	_visual(delta, (v.global_position - before).dot(fwd))


func _gears(delta: float, thr: float) -> void:
	## Troca automática pela cadência; a perna gira o pedivela só quando pedala.
	var R := _f("roda_m", 0.34)
	var rps := absf(v.speed) / (TAU * R)
	if thr > 0.05:
		var target := _f("cadencia_forte_rpm", 102.0) if standing else _f("cadencia_alvo_rpm", 85.0)
		_shift_t -= delta
		if _shift_t <= 0.0:
			var best := gear
			var bd := INF
			for i in ratios.size():
				var cad := rps / float(ratios[i]) * 60.0
				var d := absf(cad - target)
				if d < bd:
					bd = d
					best = i
			if best != gear:
				gear = clampi(gear + signi(best - gear), 0, ratios.size() - 1)
				_shift_t = 0.35
		cadence = maxf(rps / float(ratios[gear]) * 60.0, 35.0 * thr)
		crank += cadence / 60.0 * TAU * delta
	else:
		cadence = 0.0


func _visual(delta: float, moved: float) -> void:
	v.spin_wheels(moved)
	if v.parts.crank:
		v.parts.crank.rotation.x = crank
	if v.parts.bars:
		v.parts.bars.rotation.y = v.steer * 0.9
	v.chassis.spring(delta)
	v.parts.root.position.y = v.chassis.heave
	var tilt := -lean
	if foot_down:
		tilt = -0.12   # apoiada no pé direito
	v.parts.root.rotation.z = lerpf(v.parts.root.rotation.z, tilt, clampf(delta * 8.0, 0.0, 1.0))
	v.parts.root.rotation.x = -v.chassis.pitch


## Pose do ciclista para o animador.
func rider_pose() -> String:
	if foot_down:
		return "bike_parado"
	if cadence <= 0.0:
		return "pedalar"
	return "pedalar_em_pe" if standing else "pedalar"
