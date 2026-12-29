class_name TvCam
extends Camera3D
## Câmera de transmissão: segue um ponto com suavidade, corta e treme. As provas pedem o enquadramento
## com to() e cut(); o jogador escolhe a vista (V ou a alavanca direita) e ela é aplicada por cima.
## Na vista "TV" a câmera trabalha como numa transmissão de verdade: fica mais longe com lente longa (o mesmo
## enquadramento, com a perspectiva achatada e o fundo desfocado) e, nas provas que pedem, fica presa a um ponto
## (tripé), girando e dando zoom para acompanhar, e troca de ponto com corte seco.

const MODES := ["TV", "Próxima", "Alta", "No atleta", "1ª pessoa", "Tática", "Lateral baixa", "Panorâmica"]
const FIRST := 4
static var steady := false
static var eye_angle := 76.0
static var track_ball := false
static var perto_k := 1.0            # opção: abertura da câmera de TV nos esportes de time
static var alto_k := 1.0             # opção: altura dela
var eyes: Callable
var subjective := false
var _subject := 0
var _eye_y := 0.0
var _feet := 0.0
var _tilt := 0.0
var _eye_yaw := 0.0
var _last_eye := Vector3.ZERO
static var mode := 0
static var shake_k := 1.0          # opção de acessibilidade: 0 tira o tremor
var sideline := false
var _wide: Array = []
var _play_pos := Vector3.ZERO
var _pace := Vector3.ZERO
var _focal_span := 0.0
var _ball := Vector3.ZERO
var _aspect := 16.0 / 9.0
var locked := false                # provas de mira mandam na câmera
var fechado := false               # plano fechado numa parada: vale o enquadramento pedido, sem tripé nem lateral
var follow: Callable               # devolve [posição, giro, distância, altura] do atleta, ou [] se não houver
var _yaw := 0.0
var tele := 1.0                    # quantas vezes mais longe que o pedido (a lente fecha na mesma medida)
var tripod := false                # presa a um ponto: gira e dá zoom; muda de ponto com corte
var live := true                   # falso na apresentação: aí vale o movimento pedido pela prova
var pan_max := 46.0                # graus que o tripé gira antes de passar para a câmera seguinte
var cuts := 0                      # quantos cortes já fez (para testes)
var _anchor := Vector3.ZERO
var _has_anchor := false
var _shot_t := 0.0
var _last_at := Vector3.ZERO
var _vel := Vector3.ZERO
var _race_offset := Vector3.ZERO
var _race_span := 1.0
var _snap := false
var _dt := -1.0

var pos := Vector3(0, 5, 10)
var at := Vector3.ZERO
var zoom := 40.0
var k := 5.0
var shake := 0.0
var _p := Vector3(0, 5, 10)
var _a := Vector3.ZERO
var _z := 40.0
var _t := 0.0
# a câmera tem peso: arranca e para devagar (mola sem balanço), com velocidade própria para o corpo, a mira e a lente
var _vp := Vector3.ZERO
var _va := Vector3.ZERO
var _vz := 0.0
var _diopters := 0.0
var _last_lens := Vector3.INF
var _last_target := Vector3.INF
var foco := -1.0                   # distância do ponto em foco; negativo usa a mira
var abertura := 1.0                # quanto a lente desfoca (0 tudo nítido)
var mao := 1.0                     # balanço do operador (0 tripé travado, 2 ou mais câmera na mão)
static var _noise: FastNoiseLite


func _init() -> void:
	near = 0.08
	far = 2200.0
	fov = 40.0
	attributes = CameraAttributesPractical.new()


func to(p: Vector3, look: Vector3, z := 40.0, speed := 5.0) -> void:
	pos = p
	at = look
	zoom = z
	k = speed


func cut(p: Vector3, look: Vector3, z := 40.0) -> void:
	to(p, look, z, k)
	_has_anchor = false
	_last_at = look
	_vel = Vector3.ZERO
	_dt = 0.0
	var v := _view()
	_p = v[0]
	_a = v[1]
	_z = v[2]
	_snap = true  # também sinaliza cortes explícitos ao gravador
	step(0.0)


func step(dt: float) -> void:
	_t += dt
	_dt = dt
	var previous := subjective
	subjective = false
	var v := _view()
	if previous and not subjective:
		_snap = true
		_subject = 0
	near = (0.18 + 0.18*_feet) if subjective else 0.08
	if _snap or dt <= 0.0 or subjective:
		# corte seco para a câmera seguinte
		if _snap:
			cuts += 1
		_snap = false
		_p = v[0]
		_a = v[1]
		_z = v[2]
		_vp = Vector3.ZERO
		_va = Vector3.ZERO
		_vz = 0.0
	else:
		# mola crítica com solução exata: não treme com quadro longo e atrasa o mesmo que a média simples de antes
		var w := 2.0 * k
		var e := exp(-w * dt)
		var xp: Vector3 = _p - v[0]
		var tp := (_vp + w * xp) * dt
		_vp = (_vp - w * tp) * e
		_p = v[0] + (xp + tp) * e
		var xa: Vector3 = _a - v[1]
		var ta := (_va + w * xa) * dt
		_va = (_va - w * ta) * e
		_a = v[1] + (xa + ta) * e
		var xz: float = _z - v[2]
		var tz := (_vz + w * xz) * dt
		_vz = (_vz - w * tz) * e
		_z = v[2] + (xz + tz) * e
	if sideline and mode == 0 and not locked:
		# Nos escanteios a bola fica mais perto da lente que o ponto de mira.
		# Projete após a mola, com folga para a bola inteira e a faixa de placar.
		# Só a abertura tem limite imediato. A volta à lente longa usa a mola.
		var local := Basis.looking_at(_a - _p).transposed() * (_ball - _p)
		var edge := maxf((absf(local.x)+0.24)/(_aspect*0.87), (absf(local.y)+0.24)/0.78)
		var required := rad_to_deg(2.0 * atan2(edge, maxf(0.1, -local.z)))
		if _z < required:
			_z = minf(110.0, required)
			_vz = maxf(0.0, _vz)
	place(_p, _a, _z, dt)


## Põe a câmera no lugar já com o balanço do operador, o tremor das pancadas e o foco. O diretor de replays usa direto.
func place(p: Vector3, a: Vector3, z: float, dt := 0.0) -> void:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.fractal_octaves = 3
		_noise.fractal_gain = 0.35
	shake = maxf(0.0, shake - dt * 1.8)
	var s := shake * shake * 0.25 * shake_k
	var o := Vector3(sin(_t * 47.0), sin(_t * 53.0 + 1.0), sin(_t * 41.0 + 2.0)) * s
	if p.distance_squared_to(a) > 0.0001:
		var up := Vector3.UP if absf((a - p).normalized().y) < 0.99 else Vector3.FORWARD
		look_at_from_position(p + o, a + o * 0.5, up)
		# o operador nunca fica perfeitamente parado: o balanço é uma fração do quadro, qualquer que seja a lente
		var g := deg_to_rad(z) * 0.011 * shake_k * mao
		rotate_object_local(Vector3.RIGHT, _noise.get_noise_2d(_t * 0.42, 3.0) * g)
		rotate_object_local(Vector3.UP, _noise.get_noise_2d(_t * 0.36, 40.0) * g)
		rotate_object_local(Vector3.FORWARD, _noise.get_noise_2d(_t * 0.30, 90.0) * g * 0.6)
	else:
		position = p + o
	fov = clampf(z, 1.0, 120.0)
	var subject := foco if foco > 0.0 else p.distance_to(a)
	var jump := dt <= 0.0 or p.distance_squared_to(_last_lens) > 4.0 or a.distance_squared_to(_last_target) > 4.0
	_last_lens = p
	_last_target = a
	_focus(subject, z, dt, jump)


## Um corte ou salto no replay pede foco imediato. Durante a tomada,
## acompanhar em dioptrias impede que a respiração do atleta faça pulsar a lente.
func _focus(subject: float, angle: float, dt: float, jump: bool) -> void:
	var ca := attributes as CameraAttributesPractical
	if ca == null:
		return
	var cue := foco > 0.0
	var active := Stage.quality >= 1 and not subjective and (cue or not locked) and abertura > 0.0
	var target := 1.0 / maxf(0.35, subject)
	if jump or _diopters <= 0.0 or absf(target - _diopters) > target * 0.38:
		_diopters = target
	else:
		_diopters = lerpf(_diopters, target, 1.0 - exp(-dt * (14.0 if cue else 9.0)))
	var d := 1.0 / _diopters
	# No jogo ao vivo a bola e os companheiros precisam continuar legíveis.
	var tele := 1.0 - smoothstep(10.0, 34.0 if cue else 26.0, angle)
	var amount := minf(0.14, tele * abertura * (0.095 if cue else 0.054))
	var on := active and amount > 0.002
	ca.dof_blur_far_enabled = on
	ca.dof_blur_near_enabled = on and cue and Gfx.at(Gfx.ALTA) and d > 1.3 and not steady
	if not on:
		return
	var clear := maxf(0.52, d * 0.14)
	ca.dof_blur_far_distance = maxf(subject + 0.35, d + clear) if cue else d * 1.9 + 4.0
	ca.dof_blur_far_transition = maxf(1.85, 0.88 * d) if cue else d * 2.2 + 6.0
	ca.dof_blur_amount = amount
	if ca.dof_blur_near_enabled:
		ca.dof_blur_near_distance = maxf(0.1, minf(d, subject) - clear * 1.4)
		ca.dof_blur_near_transition = maxf(0.55, d * 0.40)


## O ataque cruza a tela da esquerda para a direita. A direção de quem
## joga acompanha o plano horizontal da lente, inclusive no canto do campo.
func field_dir(dir: Vector2) -> Vector3:
	if (not sideline and not subjective) or Ctl.bot_on:
		return Vector3(dir.x, 0, -dir.y)
	var right := Vector3(basis.x.x, 0, basis.x.z).normalized()
	return right * dir.x + Vector3.UP.cross(right) * dir.y


## A câmera principal fica na lateral, acima dos bancos. Ela abre para
## receber o passe antes da bola e fecha aos poucos na disputa perto da meta.
## As cobranças e comemorações usam os planos dedicados da modalidade.
func broadcast(s: Node, dt: float) -> void:
	var before := sideline
	sideline = mode == 0 and live and not locked and not fechado and s.phase == "play" and s.live and s.st in ["jogo", "parada"]
	if before != sideline:
		_snap = true
	if not sideline:
		return
	_ball = s.bp
	var length := float(s.HL)
	var width := float(s.HW)
	var basket := str(s.ev["script"]) == "basket"
	var half := basket and bool(s.half)
	var campo: bool = str(s.ev["script"]) == "team" and s.kind == "futebol" and s.pitch == "campo"
	var f: Vector3 = s.own.p if s.own != null else s.bp
	f.y = 0.0
	var velocity := (f - _play_pos) / maxf(dt, 0.001)
	var discontinuity := not before or f.distance_to(_play_pos) > length * 0.47
	_play_pos = f
	_pace = Vector3.ZERO if discontinuity else _pace.lerp(velocity.limit_length(24.0), 1.0 - exp(-dt * 6.2))
	var forward := (_pace * 0.36).limit_length(length * 0.14)
	var interest := f + forward
	if s.rcv != null and s.own == null:
		interest = interest.lerp(s.rcv.p, 0.26)
	if s.ctl != null:
		interest = interest.lerp(s.ctl.p, 0.17)
	var home := -length * 0.50 if half else 0.0
	var end := -length * 0.31 if half else length * 0.73
	var near_touch := smoothstep(width * 0.55, width, f.x)
	var reach := length * (0.73 + 0.14 * near_touch)
	var z := clampf(interest.z, -reach, end if half else reach)
	var x := clampf(interest.x * (0.69 + 0.17 * near_touch), -width * 0.65, width * 0.86)
	var target := Vector3(x, 1.32 if basket else 0.65, z)
	# Num campo de 68 m a conta pela largura punha a câmera dentro da arquibancada: ela para na plataforma, à frente do anel
	var mount := Vector3(minf(width * 1.51 + 5.0, width + 18.4), minf(width * 0.64 + (2.7 if basket else 4.9), 17.6), home + (z-home) * (0.46 if campo else 0.21))
	# Limites da lente em metros de jogo. Uma tela 4:3 também precisa
	# enquadrar o recebedor, sem obrigar o jogador a passar às cegas.
	var aspect := get_viewport().get_visible_rect().size.aspect() if is_inside_tree() else 16.0 / 9.0
	_aspect = maxf(aspect, 0.1)
	var span := clampf(length * 0.54, 7.8, 23.0) + width * 0.26
	if campo:
		# futebol de 11: cerca de 34 m de lado a lado, com quem recebe sempre dentro. Mais baixa e mais perto, a câmera mostra
		# o atleta com um oitavo da altura da tela e deixa a arquibancada aparecer atrás do lance
		span = 18.4
		mount.y = 14.8             # baixa como a câmera principal de um estádio: vê-se o corpo, não o alto da cabeça
	var curta: bool = not basket and "pitch" in s and str(s.pitch) in ["futsal", "areia"]
	if curta:
		# salão e areia: câmera de beira de quadra, mais baixa e mais perto, para ler o drible e o pé na bola
		mount.x = width * 1.36 + 3.6
		mount.y = width * 0.50 + 2.9
		span = 9.8 if s.pitch == "futsal" else 10.8
	span += _pace.length() * (0.11 if basket else 0.18)
	if s.ctl != null:
		span = maxf(span, absf(s.ctl.p.z - z) * 2.55 / maxf(1.2, aspect))
	if basket:
		# meia quadra de ponta a ponta no quadro, com os atletas em torno de um quinto da altura da tela
		span = maxf(span, 9.8 if half else 10.3)
	span *= perto_k
	mount.y = maxf(3.2, mount.y * alto_k)
	if basket:
		# A linha de visão até a reposição (65 cm fora da lateral)
		# precisa passar por cima do placar e da primeira fila. A borda
		# interna do placar fica em HW+2,2 no 3×3 e HW+2,8 no 5×5.
		# Ao baixar a plataforma, aproximá-la antes de calcular a lente.
		var setback := 0.54 if half else 0.60
		mount.x = minf(mount.x, width + 0.65 + mount.y * setback)
	if discontinuity:
		_focal_span = span
		_snap = true
	_focal_span = lerpf(_focal_span, span, 1.0 - exp(-dt * (5.0 if span > _focal_span else 1.6)))
	var lens := 2.0 * atan(_focal_span * 0.5 * maxf(1.0, 1.60 / maxf(aspect, 1.0)) / mount.distance_to(target))
	_wide = [mount, target, rad_to_deg(lens)]
	k = 6.8 if basket else 5.2


## Últimos metros de pista e piscina. Uma raia livre permite fechar
## a lente. Numa disputa apertada o operador inclui as raias vizinhas
## e conserva o atleta do jogador no centro útil. Sem cortar a ação.
func finish_line(s: Node, dt: float, pool: bool) -> void:
	var active := mode == 0 and live and not locked and not fechado and not Hud.calm and not steady
	if not active or s.phase != "play" or s.state != ("prova" if pool else "corrida") or (not pool and s.pf_t > 0.0):
		_race_offset = Vector3.ZERO
		_race_span = 1.0
		return
	var rows: Array = s.run
	var me := int(s.me)
	if me < 0 or me >= rows.size():
		return
	var runner: Dictionary = rows[me]
	var distance := float(runner.s)
	var left := (float(s.total) if pool else float(s.dist)) - distance
	var range_m := 11.0 if pool else 23.0
	var closing := 1.0 - smoothstep(1.0, range_m, left)
	var shift := Vector3.ZERO
	var span := 1.0
	if closing > 0.0 and float(runner.done) < 0.0:
		var center := float(runner.lane)
		var total := 0.0
		var axis := Vector3.BACK if pool else (s._pos(me, distance) as Transform3D).basis.x
		for i in rows.size():
			if i == me:
				continue
			var row: Dictionary = rows[i]
			var lanes := absf(center - float(row.lane))
			var gap := absf(distance - float(row.s))
			var proximity := (1.0 - smoothstep(1.0, 3.0, lanes)) * (1.0 - smoothstep(0.15, 1.25 if pool else 2.8, gap))
			if proximity <= 0.0 or bool(row.get("dq", false)) or str(row.get("dsq", "")) != "":
				continue
			var lateral := float(s._lane_z(i) - s._lane_z(me)) if pool else (center - float(row.lane)) * Venues.LANE
			shift += axis * lateral * proximity
			total += proximity
		shift *= closing * 0.32 / maxf(1.0, total)
		span += closing * lerpf(-0.13, 0.10, smoothstep(0.0, 1.35, total))
	var response := 1.0 - exp(-dt * 5.5)
	_race_offset = _race_offset.lerp(shift, response)
	_race_span = lerpf(_race_span, span, response)


## A vista "TV": de mais longe, com lente longa; com tripé, de um ponto fixo.
func _tv(dt: float) -> Array:
	if sideline:
		return _wide
	var kt := maxf(tele, 1.0)
	var d := pos - at
	var p := at + d * kt
	var z := rad_to_deg(2.0 * atan(tan(deg_to_rad(zoom) * 0.5) / kt))
	if not tripod or not live:
		_has_anchor = false
		return [p, at + _race_offset, z * _race_span]
	var jump := at.distance_to(_last_at)
	if dt > 0.0:
		if jump < 2.5:
			_vel = _vel.lerp((at - _last_at) / dt, 1.0 - exp(-5.0 * dt))
		else:
			_vel = Vector3.ZERO
		_last_at = at
	_shot_t += dt
	var need := not _has_anchor or jump > 6.0
	if _has_anchor:
		var d1 := _anchor - at
		var ang := rad_to_deg(d.angle_to(d1))
		var ratio := d1.length() / maxf(d.length() * kt, 0.01)
		if (ang > pan_max or ratio > 2.3 or ratio < 0.5) and _shot_t > 1.8:
			need = true
		if ang > 75.0 or ratio > 3.5 or ratio < 0.3:
			need = true
	if need:
		# a câmera seguinte fica adiante do movimento, para o plano durar: o atleta vem, passa e vai embora
		var lead := Vector3(_vel.x, 0, _vel.z) * 3.2
		var far_max := d.length() * kt * 1.75
		_anchor = p + lead
		if (_anchor - at).length() > far_max:
			_anchor = at + (_anchor - at).normalized() * far_max
		_anchor.y = maxf(p.y, 0.5)
		_snap = _has_anchor or _shot_t > 0.5
		_has_anchor = true
		_shot_t = 0.0
	var dn := (_anchor - at).length()
	var zz := clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(zoom) * 0.5) * d.length() / maxf(dn, 0.1))), 4.0, 70.0)
	# o operador deixa espaço na frente de quem corre
	return [_anchor, at + _vel * 0.12 + _race_offset, zz * _race_span]


## Enquadramento pedido pela prova, visto do jeito que o jogador escolheu.
func _view() -> Array:
	if locked or fechado:
		return [pos, at, zoom]
	if mode == 0:
		return _tv(get_process_delta_time() if _dt < 0.0 else _dt)
	var d := pos - at
	var L := d.length()
	if mode == FIRST and live and eyes.is_valid():
		var sight: Array = eyes.call()
		if sight.size() in [3,4]:
			return _first(sight)
	if mode in [6, 7]:
		# Conserva o lado da TV para que uma troca de lente não inverta o controle.
		var horizontal := Vector3(d.x, 0.0, d.z)
		var axis := horizontal.normalized() if horizontal.length_squared() > 0.001 else Vector3.BACK
		if mode == 6:
			var lens := at + axis * maxf(2.4, L * 0.91)
			lens.y = maxf(1.08, at.y + clampf(d.y * 0.28, 0.24, 3.6))
			return [lens, at, clampf(zoom * 1.07, 34.0, 59.0)]
		var high := at + axis * (horizontal.length() * 1.08 + 0.45)
		high.y = at.y + maxf(1.6, maxf(d.y, 0.0) * 1.08 + L * 0.16)
		return [high, at, clampf(zoom * 1.18, 43.0, 65.0)]
	if mode == 5:
		# Sem girar os eixos de controle, abrir o jogo até o lado oposto.
		var rear := Vector3(d.x, 0, d.z).normalized()
		if rear.length_squared() < 0.01:
			rear = Vector3.BACK
		return [at + rear * (0.62 * L + 0.5) + Vector3.UP * (1.06 * L + 3.0), at, clampf(zoom * 1.16, 38.0, 62.0)]
	if mode == 3 and follow.is_valid():
		var f: Array = follow.call()
		if f.size() == 4:
			_yaw = lerp_angle(_yaw, float(f[1]), 1.0-exp(-4.0*_dt))
			var fw := Vector3(sin(_yaw), 0, cos(_yaw))
			var c: Vector3 = f[0]
			return [c - fw * float(f[2]) + Vector3.UP * float(f[3]), c + fw * 5.0 + Vector3.UP * float(f[3]) * 0.42, 52.0]
	if mode == 2:
		return [at + Vector3(d.x * 0.78, maxf(d.y, 0.0) + L * 0.55 + 0.5, d.z * 0.78), at, zoom]
	return [at + d * 0.64 + Vector3(0, 0.15, 0), at, zoom]


## Mantém o horizonte nivelado. O deslocamento horizontal segue a cabeça
## sem a mola da TV, que deixaria a lente atrás da nuca numa arrancada.
func _first(sight: Array) -> Array:
	var a: Athlete = sight[0]
	var head := a.bone_pos(Athlete.Bn.CABECA)
	if not head.is_finite() or head.distance_squared_to(a.global_position) > 7.0:
		head = a.global_position + Vector3.UP * (a.height() * 0.92)
	var id := a.get_instance_id()
	var jump := id != _subject or head.distance_squared_to(_last_eye) > 4.0
	_subject = id
	_last_eye = head
	var dt := clampf(_dt,0.0,0.10)
	var desired := float(sight[1])
	var yaw_alpha := 1.0 if jump else 1.0-exp(-dt*(5.0 if steady else 10.5))
	_eye_yaw = lerp_angle(_eye_yaw, desired, yaw_alpha)
	_tilt = lerpf(_tilt, float(sight[2]), yaw_alpha)
	var fw := Vector3(sin(_eye_yaw),0,cos(_eye_yaw))
	var max_lag := 0.11 if steady else 0.061
	_eye_y = lerpf(_eye_y, head.y, 1.0 if jump else 1.0-exp(-dt*(6.0 if steady else 16.0)))
	_eye_y = clampf(_eye_y, head.y-max_lag, head.y+max_lag)
	var lens := Vector3(head.x, _eye_y+0.052, head.z) + fw*0.095
	# Na condução o peito avança sobre a bola. Limitar quanto a lente se
	# adianta com a cabeça e abrir o ângulo aos poucos para ver pé e meta.
	var feet := 1.0 if sight.size() == 4 and sight[3] else 0.0
	_feet = lerpf(_feet,feet,1.0 if jump else 1.0-exp(-dt*7.0))
	var lead := (lens-a.global_position).dot(fw)
	lens += fw * (maxf(0.407,lead-0.06)-lead) * _feet
	var angle := lerpf(eye_angle, 111.0+(eye_angle-76.0)*0.54, _feet)
	subjective = true
	return [lens, lens + (fw*cos(_tilt) + Vector3.UP*sin(_tilt))*6.0, angle]
