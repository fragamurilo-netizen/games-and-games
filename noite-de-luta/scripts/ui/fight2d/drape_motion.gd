extends RefCounted
## Rotação fora do plano da luta. Cabelo, nó e painéis recebem a mesma
## aceleração, mas têm comprimentos, atritos e pontos de apoio diferentes.
## Só os deslocamentos entram nos quadros. A reprise não integra molas.
const KEYS := ["lock_yaw","lock_follow","knot_roll","knot_lift","seam_nl","seam_fl","band_lag"]
const RATES := [19.1,13.8,28.4,32.0,24.8,24.8,34.0]
const LIMITS := [0.56,0.78,0.247,0.119,0.146,0.146,0.062]
const PANEL_LENGTH := {"board":1.39,"medio":1.09,"curto":0.84,"vale":0.93,"duplo":1.16,"fenda":0.97,"sunga":0.45,"thai":0.81}
var _q := PackedFloat32Array()
var _v := PackedFloat32Array()
var _goal := PackedFloat32Array()
var _z := 0.0
var _speed := 0.0
var _spin := 0.0
var _rise := 0.0
var _swing := Vector2.ZERO


func _init() -> void:
	_q.resize(KEYS.size())
	_v.resize(KEYS.size())
	_goal.resize(KEYS.size())


func reset(p: Dictionary, pivot: bool = false) -> void:
	_z = float(p.get("orbit",0.0))
	_speed = 0.0
	_spin = 0.0
	_rise = 0.0
	_swing = Vector2.ZERO
	if not pivot:
		_v.fill(0.0)
		_q.fill(0.0)
		return
	# No giro o eixo local troca de lado, mas o tecido conserva o
	# momento. Não confundir uma troca de base com um corte de cena.
	for data in [_q,_v]:
		var old: float = data[4]
		data[4] = data[5]
		data[5] = old
		for idx in [0,1,2]:
			data[idx] = -float(data[idx])


func step(dt: float, p: Dictionary, turn: float, twist: float, velocity: Vector2, accel: Vector2,
		legs: Vector2, elastic: float, hair: float, wet: float, pressed: float, standing: float, waist := Vector2.ZERO) -> void:
	var z := float(p.get("orbit",0.0))
	var side := clampf((z-_z)/dt,-7.0,7.0)
	_z = z
	var lateral := lerpf(_speed,side,1.0-exp(-24.0*dt))
	var thrust := clampf((lateral-_speed)/dt,-70.0,70.0)
	_speed = lateral
	var spin := lerpf(_spin,deg_to_rad(twist),1.0-exp(-22.0*dt))
	var torque := clampf((spin-_spin)/dt,-92.0,92.0)
	_spin = spin
	var landing := clampf((velocity.y-_rise)/dt,0.0,79.0) * smoothstep(0.19,2.05,-_rise)
	_rise = velocity.y
	var free := (1.0-pressed*0.81)*(1.0-0.32*wet)
	_goal[0] = clampf(-0.043*spin-0.0021*torque-0.0048*thrust-0.038*lateral,-0.59,0.59)*hair*free
	_goal[2] = clampf(-0.00038*turn-0.0013*accel.x-0.005*spin,-0.23,0.23)*free
	_goal[3] = clampf(-0.00137*accel.y-0.0022*landing-0.032*pressed,-0.12,0.098)
	var cloth_free := elastic*(0.34+0.66*standing)*(1.0-0.19*wet)
	for i in 2:
		var change := clampf((legs[i]-_swing[i])/dt,-90.0,90.0)
		var drag := (0.0077*spin+0.00081*torque)*(1 if i==0 else -1)
		var slit := float(p.get("vent_nl" if i==0 else "vent_fl",0.0))
		# O bordo interno acompanha a outra perna pela costura do
		# entrepernas. A aba externa sobe mais na perna que flexiona.
		var shear := 0.57 * (waist[i] - waist[1-i])
		_goal[i+4] = clampf(0.011*legs[i]+0.00061*change+drag-0.37*slit+0.00062*landing+shear,-0.154,0.154)*cloth_free
	_swing = legs
	# Soma das duas trações sobre a cintura. A transmissão é a mesma
	# na câmera oposta, inclusive ao recolher só uma das pernas.
	var draw := clampf(-0.37*(waist.x+waist.y),-0.048,0.048)
	_goal[6] = clampf(-0.006*spin-0.00049*accel.y-0.0004*landing+draw,-0.067,0.067)*cloth_free
	var n := clampi(ceili(dt*150.0),1,36)
	var h := dt/n
	for k in n:
		_goal[1] = 0.87*_q[0]-0.021*_v[0]-hair*free*(0.019*lateral+0.021*spin)
		for i in KEYS.size():
			var rate := float(RATES[i])*(1.0-0.13*wet)
			var drag := 0.51+0.19*wet+(0.31*pressed if i<4 else 0.27*(1.0-standing))
			# Amortecimento implícito. Quando o tensor chega ao limite
			# mecânico, uma colisão não acumula velocidade contra ele.
			var v := (_v[i]+h*rate*rate*(_goal[i]-_q[i]))/(1.0+h*2.0*rate*drag)
			var next := clampf(_q[i]+v*h,-LIMITS[i],LIMITS[i])
			_v[i] = (next-_q[i])/h
			_q[i] = next
	for i in KEYS.size():
		p[KEYS[i]] = _q[i]


## Coordenadas do molde 3D em unidades do corpo, antes do giro da coxa.
static func panel(p: Dictionary, leg: String) -> Vector4:
	var slide := float(p.get("front_slip_"+leg,0.0))+float(p.get("back_slip_"+leg,0.0))
	var lift := float(p.get("hem_"+leg,0.0))+float(p.get("cloth_lift",0.0))-0.42*slide
	var vent := float(p.get("vent_"+leg,0.0))
	var wave := float(p.get("seam_"+leg,0.0))
	var curl := float(p.get("curl_"+leg,0.0))
	var gap := float(p.get("front_gap_"+leg,0.0))+float(p.get("back_gap_"+leg,0.0))
	var ripple := float(p.get("ripple_"+leg,0.0))
	var skew := 0.53*wave+0.31*vent-0.37*curl
	return Vector4(clampf(lift,-0.066,0.145),clampf(skew,-0.114,0.114),
		clampf(0.21*gap+0.76*float(p.get("pocket_"+leg,0.0)),0.0,0.083),
		clampf(0.52*ripple+0.19*wave+0.14*curl,-0.052,0.052))


## A frente pode encostar na coxa enquanto as costas continuam o giro.
## A média usada para a bolsa de ar perde esse movimento em oposição.
## Ler os pontos das tiras já gravados, inclusive em câmera lenta.
static func strips(p: Dictionary, leg: String) -> Vector4:
	var front := float(p.get("front_gap_"+leg,0.0))
	var back := float(p.get("back_gap_"+leg,0.0))
	var slope := 0.5*(float(p.get("front_slip_"+leg,0.0))-float(p.get("back_slip_"+leg,0.0)))
	var dart := float(p.get("dart_"+leg,0.0))
	return Vector4(clampf(front,-0.14,0.14),clampf(back,-0.14,0.14),
		clampf(slope,-0.092,0.092),clampf(dart,-0.17,0.17))


static func leg_axis(p: Dictionary, leg: String, center: Vector3, knee: Vector3) -> Vector4:
	var down := center.direction_to(knee)
	return Vector4(down.x,down.y,down.z,clampf(float(p.get("fold_"+leg,0.0))+float(p.get("seam_"+leg,0.0))*0.37,-0.148,0.148))


static func crown(mat: ShaderMaterial, r: Rig2D, scale: float, height: float, fw: Vector3, up: Vector3) -> void:
	if r.bald or r.hair_shape.get("buzz",false):
		return
	var bend := float(r.pose.get("crown_lag",0.0))
	var lift := float(r.pose.get("crown_lift",0.0))
	var roll := float(r.pose.get("lock_yaw",0.0))*r.crown_flex
	var offset := (fw*bend*0.46+up*lift*0.39+fw.cross(up)*roll*0.165)*scale
	var value := Vector4(offset.x,offset.y,offset.z,height)
	mat.set_shader_parameter("crown_move",value)
	if mat.next_pass is ShaderMaterial:
		(mat.next_pass as ShaderMaterial).set_shader_parameter("crown_move",value)


static func bind_panels(mat: ShaderMaterial, r: Rig2D, scale: float, a: Vector4, b: Vector4, up: Vector3) -> void:
	var length := float(PANEL_LENGTH.get(r.kit_cut,1.04))
	var p: Dictionary = r.pose
	var shape := Vector4(scale,length,float(p.get("band_lag",0.0)),float(p.get("strap",0.0))+0.63*float(p.get("band_pull",0.0)))
	var tension := Vector4(up.x,up.y,up.z,float(p.get("strap_rear",0.0))+0.63*float(p.get("band_pull",0.0)))
	var front := panel(p,"nl" if r.dir>0 else "fl")
	var back := panel(p,"fl" if r.dir>0 else "nl")
	var trunks := not r.boxing and r.outfit == ""
	var a_edges := strips(p,"nl" if r.dir>0 else "fl") if trunks else Vector4.ZERO
	var b_edges := strips(p,"fl" if r.dir>0 else "nl") if trunks else Vector4.ZERO
	# A passagem de contorno recebe exatamente a mesma bainha.
	var pass_mat := mat
	while pass_mat != null:
		pass_mat.set_shader_parameter("panel_shape",shape)
		pass_mat.set_shader_parameter("top_pull",tension)
		pass_mat.set_shader_parameter("cloth_a",front)
		pass_mat.set_shader_parameter("cloth_b",back)
		if trunks:
			pass_mat.set_shader_parameter("strip_a",a_edges)
			pass_mat.set_shader_parameter("strip_b",b_edges)
		pass_mat.set_shader_parameter("axis_a",a)
		pass_mat.set_shader_parameter("axis_b",b)
		pass_mat = pass_mat.next_pass as ShaderMaterial
