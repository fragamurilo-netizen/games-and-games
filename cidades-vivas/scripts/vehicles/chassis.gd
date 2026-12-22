class_name Chassis
extends RefCounted
## Suspensão e pneus do veículo dirigido (GDD cap. 12.2):
##   · suspensão por raio em cada roda: cada pneu acompanha o chão (meio-fio, lombada, rampa,
##     buraco) e a carroceria vem atrás numa mola com amortecedor (sobe, desce, balança e
##     assenta), inclinando para a frente, para trás e para os lados conforme as rodas;
##   · pneus com aderência que satura (curva de "fórmula mágica"): até o limite o carro vai
##     para onde o volante manda; passou do limite a frente escorrega (sai de frente) ou a
##     traseira solta (freio de mão, curva rápida demais) e o carro derrapa de verdade;
##   · tração e freio limitados pelo atrito do chão: no asfalto quase tudo, na areia e na
##     lama a roda patina, o carro afunda um pouco, perde velocidade e levanta poeira.
## O chão vem do Terrain (data/config.json, "chao"). A água fica com o Ocean (cap. 12.5).

const G := 9.8
const SUBSTEPS := 6
const TIRE_B := 9.0       # rigidez da curva do pneu (por radiano)
const TIRE_C := 1.75      # forma da curva (pico perto de 8 graus de deriva)

var v: Vehicle
var holders: Array = []          # Node3D de cada roda
var rest: Array = []             # posição de repouso de cada roda (no visual)
var is_front: Array = []
var offsets: Array = []          # quanto o chão está acima (+) ou abaixo (-) do carro em cada roda
var a := 1.3                     # centro de massa até o eixo da frente
var b := 1.3                     # centro de massa até o eixo de trás
var track := 1.5
var cg_h := 0.55
var heave := 0.0
var _heave_v := 0.0
var pitch := 0.0                 # + = frente mais alta
var _pitch_v := 0.0
var roll := 0.0                  # + = lado esquerdo mais alto
var _roll_v := 0.0
var grip := 1.0                  # atrito médio sob as rodas
var _surface_grip := 1.0          # atrito em baixa velocidade
var _paved := 0.0                # fração de pneus em pavimento
var _longitudinal := 0.0          # aceleração efetiva pelos pneus, sem peso e rolamento
var rolling := 0.0               # resistência extra do chão (m/s²)
var sink := 0.0                  # quanto as rodas afundam
var surface := "pavimento"
var v_lat := 0.0                 # velocidade lateral (m/s, + = esquerda)
var yaw_rate := 0.0              # rad/s
var wheelspin := 0.0             # 0..1 (patinando)
var sliding := 0.0               # 0..1 (pneus além do limite)
var fixed_ground: Dictionary = {}   # força um tipo de chão (testes); vazio = lê do Terrain
var has_ground := false          # alguma roda achou chão no último sample
var ground_y := 0.0              # altura do chão no centro (média das rodas, pesada pelos eixos)
var ground_pitch := 0.0          # inclinação do chão entre os eixos (+ = frente mais alta)
var ground_roll := 0.0           # inclinação entre os lados (+ = esquerda mais alta)
var _sprays: Array[GPUParticles3D] = []
var _spray_kind := ""
var _sample_t := 0.0
var _sample_origin := Vector3.INF


func setup(vehicle: Vehicle) -> void:
	v = vehicle
	var zs: Array = []
	for w: Node3D in v.parts.wheels:
		var h := w.get_parent() as Node3D
		holders.append(h)
		rest.append(h.position)
		is_front.append(h in v.parts.front_wheels)
		offsets.append(0.0)
		zs.append(h.position.z)
	if zs.size() >= 2:
		var zf: float = zs.max()
		var zr: float = zs.min()
		a = maxf(zf, 0.1)
		b = maxf(-zr, 0.1)
	track = maxf(v.width - 0.26, 0.3)
	cg_h = float(v.def.get("alt", 1.45)) * 0.38
	if v.two_wheels():
		track = 0.2


func wheelbase() -> float:
	return a + b


## Lê o chão debaixo de cada roda (raio para baixo, a partir do vão livre da carroceria já
## inclinada) e o tipo de piso. Também acha a altura e a inclinação do chão para o carro seguir.
func sample(delta: float) -> void:
	if holders.is_empty() or v.is_boat():
		has_ground = false
		return
	var space := v.get_world_3d().direct_space_state
	var basis := v.global_transform.basis * v.tilt_basis()
	var origin := v.global_position
	var y0 := origin.y
	var reach_up := v.clearance + 0.05
	var reach_down := 1.0 if v.is_light() else 0.30
	var sum_f := 0.0
	var sum_r := 0.0
	var n_f := 0
	var n_r := 0
	var sum_l := 0.0
	var sum_rt := 0.0
	var n_l := 0
	var n_rt := 0
	for i in holders.size():
		var r: Vector3 = rest[i]
		var mount := origin + basis * Vector3(r.x, 0.0, r.z)
		# Uma roda além da cabeceira pode estar pendurada sobre o barranco.
		# O raio de queda no centro do veículo procura o chão mais fundo.
		# Aqui só o curso real da suspensão pode apoiar cada roda.
		var q := PhysicsRayQueryParameters3D.create(mount + Vector3(0, reach_up, 0), mount + Vector3(0, -reach_down, 0), 1)
		q.exclude = [v.get_rid()]
		var hit := space.intersect_ray(q)
		var off := -0.3
		if hit:
			var hy := (hit["position"] as Vector3).y
			off = clampf(hy - y0, -0.8, 0.8)
			if is_front[i]:
				sum_f += hy
				n_f += 1
			else:
				sum_r += hy
				n_r += 1
			if r.x > 0.0:
				sum_l += hy
				n_l += 1
			elif r.x < 0.0:
				sum_rt += hy
				n_rt += 1
		offsets[i] = off
	has_ground = n_f + n_r > 0
	if has_ground:
		var L := maxf(a + b, 0.5)
		if n_f > 0 and n_r > 0:
			var f := sum_f / n_f
			var rr := sum_r / n_r
			ground_y = (f * b + rr * a) / L
			ground_pitch = clampf(atan2(f - rr, L), -0.6, 0.6)
		else:
			ground_y = (sum_f + sum_r) / (n_f + n_r)
			ground_pitch = 0.0
		if n_l > 0 and n_rt > 0 and not v.two_wheels():
			ground_roll = clampf(atan2(sum_l / n_l - sum_rt / n_rt, maxf(track, 0.3)), -0.5, 0.5)
		else:
			ground_roll = 0.0
	_sample_t -= delta
	if not fixed_ground.is_empty():
		_surface_grip = float(fixed_ground.get("atrito", 1.0))
		rolling = float(fixed_ground.get("rolamento", 0.0))
		sink = float(fixed_ground.get("afunda", 0.0))
		surface = String(fixed_ground.get("tipo", "pavimento"))
		_paved = 1.0 if surface == "pavimento" else 0.0
	elif _sample_t <= 0.0 or origin.distance_squared_to(_sample_origin) > 1.0:
		_sample_origin = origin
		_sample_t = 0.15
		var gr := 0.0
		var rl := 0.0
		var sk := 0.0
		var paved := 0.0
		var weakest := INF
		for i in holders.size():
			var r: Vector3 = rest[i]
			var wheel := origin + basis * Vector3(r.x, 0.0, r.z)
			wheel.y = y0 + float(offsets[i])
			var gd := Terrain.ground_at(wheel)
			var mu := float(gd.get("atrito", 1.0))
			gr += mu
			rl += float(gd.get("rolamento", 0.0))
			sk += float(gd.get("afunda", 0.0))
			if gd.tipo == "pavimento":
				paved += 1.0
			if mu < weakest:
				weakest = mu
				surface = String(gd.get("tipo", "pavimento"))
		_surface_grip = gr / holders.size()
		rolling = rl / holders.size()
		sink = sk / holders.size()
		_paved = paved / holders.size()
	# Quanto mais água acumulada na pista, menor a aderência em alta velocidade.
	# Usa o mesmo reservatório das poças do shader. A poça drena após a chuva.
	var water := Weather.current.puddles if Weather.current else 0.0
	var lift := smoothstep(14.0, 33.0, absf(v.speed)) * water * _paved
	grip = _surface_grip * (1.0 - 0.35 * lift)


## Limita o quanto a velocidade pode mudar neste quadro pelo atrito do chão (tração e
## freio). Devolve a velocidade possível e marca se a roda patinou.
func traction(old_speed: float, new_speed: float, throttle: float, delta: float, hold := false) -> float:
	var dv := new_speed - old_speed
	var accelerating := (throttle > 0.0 or new_speed < 0.0) and absf(new_speed) > absf(old_speed)
	var grade := ground_pitch if has_ground else 0.0
	var lim := grip * G * cos(grade) * (0.8 if accelerating else 1.0) * delta
	wheelspin = lerpf(wheelspin, 0.0, clampf(delta * 4.0, 0.0, 1.0))
	if absf(dv) > lim:
		if accelerating:
			wheelspin = clampf((absf(dv) - lim) / maxf(absf(dv), 0.001), 0.0, 1.0)
		dv = signf(dv) * lim
	_longitudinal = dv / maxf(delta, 0.0001)
	# O peso ao longo da rampa não consome aderência como uma força do motor.
	# Segurar o pedal ou o freio de mão mantém a posição se os pneus aguentam.
	var downhill := -G * sin(grade) * delta
	if hold and absf(old_speed + dv) < 0.02:
		return move_toward(downhill, 0.0, lim)
	var s := old_speed + dv + downhill
	if not accelerating and absf(s) <= lim and new_speed == 0.0:
		return 0.0
	# Na lama a resistência vem da deformação do solo com o giro, não de
	# uma força constante que impedia até arrancar em marcha lenta.
	if rolling > 0.0:
		s = move_toward(s, 0.0, rolling * delta * smoothstep(0.0, 4.0, absf(s)))
	return s


## Modelo de bicicleta com pneus que saturam. Devolve [lateral, giro, longitudinal].
func lateral(speed: float, steer: float, accel: float, handbrake: bool, delta: float) -> Array:
	var m := v.mass
	var vx := speed
	var L := a + b
	var inertia := m * (a * a + b * b) * 0.55
	var weight := m * G * cos(ground_pitch)
	var transfer := accel + G * sin(ground_pitch)
	var nf := clampf(weight * b / L - m * transfer * cg_h / L, weight * 0.15, weight * 0.85)
	var nr := weight - nf
	# Elipse de atrito. A frenagem deixa uma pequena reserva para o volante.
	var demand := absf(_longitudinal) / maxf(grip * G, 0.01)
	var reserve := sqrt(maxf(0.09, 1.0 - demand * demand))
	var mu_f := grip * (1.0 if handbrake else reserve)
	var mu_r := grip * (0.42 if handbrake else reserve)
	var cs := cos(steer)
	var sn := sin(steer)
	var h := delta / SUBSTEPS
	var slide := 0.0
	for k in SUBSTEPS:
		var af := steer - atan2(v_lat + yaw_rate * a, maxf(vx, 0.5))
		var ar := -atan2(v_lat - yaw_rate * b, maxf(vx, 0.5))
		var ff := mu_f * nf * sin(TIRE_C * atan(TIRE_B * af))
		var fr := mu_r * nr * sin(TIRE_C * atan(TIRE_B * ar))
		vx -= ff * sn / m * h
		v_lat += (ff * cs + fr) / m * h
		yaw_rate += (a * ff * cs - b * fr) / inertia * h
		# A direção muda junto com a base do carro. Rodar só a componente
		# lateral criava energia em toda derrapagem, sobretudo de freio de mão.
		var turn := yaw_rate * h
		var x := vx * cos(turn) + v_lat * sin(turn)
		v_lat = v_lat * cos(turn) - vx * sin(turn)
		vx = x
		slide = maxf(slide, maxf(absf(af), absf(ar)))
	sliding = clampf((slide - 0.14) / 0.25, 0.0, 1.0)
	return [v_lat, yaw_rate, vx]


## Pancada vertical na mola (aterrissagem, buraco): m/s para baixo.
func bump(vel: float) -> void:
	_heave_v += vel


## Mola e amortecedor da carroceria; rodas acompanham o chão. Chamado depois de andar.
func spring(delta: float) -> void:
	if holders.is_empty() or v.is_boat():
		return
	var f := 0.0
	var r := 0.0
	var l := 0.0
	var rt := 0.0
	var nf := 0
	var nr := 0
	var nl := 0
	var nrt := 0
	for i in holders.size():
		var o: float = offsets[i]
		if is_front[i]:
			f += o
			nf += 1
		else:
			r += o
			nr += 1
		if (rest[i] as Vector3).x > 0.0:
			l += o
			nl += 1
		elif (rest[i] as Vector3).x < 0.0:
			rt += o
			nrt += 1
	f /= maxf(nf, 1)
	r /= maxf(nr, 1)
	var heave_t := (f * b + r * a) / (a + b) - sink
	var pitch_t := atan2(f - r, a + b)
	var roll_t := 0.0
	if nl > 0 and nrt > 0 and not v.two_wheels():
		roll_t = atan2(l / nl - rt / nrt, track)
	var sub := 3
	var h := delta / sub
	for k in sub:
		_heave_v += (220.0 * (heave_t - heave) - 2.0 * 0.45 * 14.8 * _heave_v) * h
		heave += _heave_v * h
		_pitch_v += (140.0 * (pitch_t - pitch) - 2.0 * 0.5 * 11.8 * _pitch_v) * h
		pitch += _pitch_v * h
		_roll_v += (140.0 * (roll_t - roll) - 2.0 * 0.5 * 11.8 * _roll_v) * h
		roll += _roll_v * h
	heave = clampf(heave, -0.35, 0.45)
	pitch = clampf(pitch, -0.35, 0.35)
	roll = clampf(roll, -0.3, 0.3)
	# cada roda encosta no seu chão (o pneu é rápido; a carroceria é que vem atrás)
	for i in holders.size():
		var rp: Vector3 = rest[i]
		var body_here := heave + tan(pitch) * rp.z + tan(roll) * rp.x
		var hd := holders[i] as Node3D
		hd.position.y = rp.y + clampf(float(offsets[i]) - sink * 0.5 - body_here, -0.16, 0.16)
	_update_spray()


func stop_spray() -> void:
	for emitter in _sprays:
		emitter.emitting = false


func _update_spray() -> void:
	var wet := Weather.current.puddles if Weather.current else 0.0
	var water := surface == "pavimento" and wet > 0.13 and absf(v.speed) > 5.0
	var loose := surface in ["areia", "terra", "lama"] and (absf(v.speed) > 3.0 or wheelspin > 0.2)
	if not has_ground or not (water or loose) or v._vy != 0.0:
		stop_spray()
		return
	if _sprays.is_empty():
		_make_spray()
	var particles := _sprays[0].process_material as ParticleProcessMaterial
	var kind := "agua" if water else surface
	if kind != _spray_kind:
		_spray_kind = kind
		var heavy := water or kind == "lama"
		particles.gravity = Vector3.DOWN * (7.8 if heavy else 0.85)
		particles.scale_min = 0.35 if heavy else 1.1
		particles.scale_max = 1.2 if heavy else 2.6
		particles.color = Color(0.72, 0.79, 0.85, 0.52) if water else (Color(0.38, 0.26, 0.15, 0.7) if heavy else Color(0.79, 0.71, 0.54, 0.35))
	particles.direction = Vector3(0, 0.65, 1.0 if v.speed < 0.0 else -1.0)
	var flow := smoothstep(2.0, 17.0, absf(v.speed)) * (wet if water else 1.0)
	for emitter in _sprays:
		emitter.amount_ratio = clampf(maxf(flow, wheelspin), 0.15, 1.0)
		emitter.emitting = true


## Um emissor em cada pneu traseiro. Partilham a mesma malha, material e
## orçamento de partículas. A poeira fica para trás quando o carro vira.
func _make_spray() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.65, -1)
	pm.spread = 36.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 3.4
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var age := GradientTexture1D.new()
	age.gradient = fade
	pm.color_ramp = age
	var spot := GradientTexture2D.new()
	spot.gradient = fade
	spot.width = 32
	spot.height = 32
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = spot
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.4, 0.4)
	mesh.material = mat
	for side: float in [0.0] if v.two_wheels() else [-1.0, 1.0]:
		var emitter := GPUParticles3D.new()
		emitter.amount = 30
		emitter.lifetime = 0.82
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emitter.process_material = pm
		emitter.draw_pass_1 = mesh
		emitter.position = Vector3(side * track * 0.5, 0.12, -b - 0.12)
		v.add_child(emitter)
		_sprays.append(emitter)
