class_name FighterStage
extends Control
## Os bonecos da luta vivos fora do octógono: cada um na guarda da sua escola, a base balançando,
## os ombros subindo com a respiração e a piscada no tempo dele, debaixo do refletor. Serve à
## abertura do menu, ao cartaz da luta e à ficha do lutador. Com "Menos animação" fica parado.

## Altura de um lutador em pé, em U, com folga para o cabelo e a sombra.
const BODY_U := 8.8

var rigs: Array = []
## "guarda", "encarada", "vitoria" ou "cansado", um por boneco.
var moods: Array = []
## Quanto do corpo aparece, de cima para baixo: 1 inteiro, 0,62 da coxa para cima (cartaz).
var crop := 1.0
## Em cartazes com lona desenhada os pés assentam na borda inferior.
var floor_ratio := 0.0
## Distância entre as cinturas dos dois, em U (frente a frente: perto).
var gap := 4.4
## Refletor de cima e a poça de luz na lona.
var light := true
## O cone e a poça desenhados (só na noite). Nos menus fica a luz no corpo, sem o degradê no fundo.
var cone := true
var light_col := Color(1.0, 0.95, 0.86)
## Encolhe o boneco (U) para caber na largura: quantos U de largura a cena precisa.
var need_w := 8.2
## Entrada: cada um chega do seu lado até a marca, como na encarada da pesagem.
var entry := true
## Em fila (equipe), em vez de frente a frente.
var row := false
var _t := 0.0
var _step_dt := 0.0
var _phase: Array = []
var _tall := 0.0
var _solo_center := 0.0
var _solo_width := 0.0
var _in := 1.0
var _elapsed := 0.0
var _credit := 0.0
var _photos := false
var _world: GameWorld
var _cast: Array = []
var _profile := false


static func of(w: GameWorld, fighters: Array) -> FighterStage:
	var s := FighterStage.new()
	s._world = w
	s._cast = fighters
	if AppSettings.no_rigs:
		s._photos = true
		return s
	for i in fighters.size():
		s.add(Rig2D.from_fighter(w, fighters[i], 1.0 if i == 0 else -1.0))
	return s


## Na ficha, a faixa do punho pertence ao uniforme. A cor do córner
## só é definida na hora da luta. O espaço prevê a mão em movimento.
static func profile(w: GameWorld, f: Fighter) -> FighterStage:
	var stage := of(w, [f])
	stage._profile = true
	stage.cone = false
	stage.need_w = 3.92
	stage.floor_ratio = 0.977
	for r: Rig2D in stage.rigs:
		r.corner = r.trim
		r.pose = stage._pose(0, r)
	return stage


## A equipe em fila, todos virados para o mesmo lado, cada um na sua guarda (o vestiário).
static func lineup(w: GameWorld, fighters: Array) -> FighterStage:
	var s := FighterStage.new()
	s.row = true
	s._world = w
	s._cast = fighters
	if AppSettings.no_rigs:
		s._photos = true
		return s
	for f: Fighter in fighters:
		s.add(Rig2D.from_fighter(w, f, 1.0))
	s.need_w = 2.7 * float(maxi(2, fighters.size())) + 1.6
	return s


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func add(r: Rig2D, mood: String = "guarda") -> void:
	rigs.append(r)
	moods.append(mood)
	_phase.append(fmod(float(hash([r.face.get("hair_seed", 0), rigs.size()])) * 0.0001, TAU))
	r.pose = r.stance()
	# As solas ficam fixas durante a transferência do peso. O deslocamento
	# de entrada do cartaz é do quadro inteiro.
	r.plant = true
	r.reset_feet()
	_tall = 0.0


func _ready() -> void:
	if _photos:
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var px := 140
		for f: Fighter in _cast:
			if f == null:
				continue
			row.add_child(FightKit.cutout(_world, f, px))
		add_child(row)
		set_process(false)
		return
	_in = 0.0 if entry and Anim.on() else 1.0
	set_process(Anim.on())
	visibility_changed.connect(func(): set_process(Anim.on() and is_visible_in_tree()))


func _process(delta: float) -> void:
	# O cartaz não precisa disputar cada quadro com a rolagem. A apresentação
	# inicial continua na frequência da tela, e o palco de luta tem relógio próprio.
	if not get_viewport_rect().intersects(get_global_rect()):
		return
	_elapsed += delta
	const PERIOD := 1.0 / 30.0
	if _in >= 1.0 and _elapsed + _credit < PERIOD - 0.0001:
		return
	_credit = clampf(_elapsed + _credit - PERIOD, 0.0, PERIOD) if _in >= 1.0 and delta < PERIOD else 0.0
	_step_dt = minf(_elapsed, 0.1)
	_elapsed = 0.0
	_t += _step_dt
	_in = minf(1.0, _in + delta / 0.55)
	queue_redraw()


func _draw() -> void:
	if rigs.is_empty() or size.x < 4.0 or size.y < 4.0:
		return
	# Enquadra pelo mais alto deles na guarda: o alto da cabeça fica perto do topo da área e, com
	# `crop`, o resto do corpo some embaixo (cartaz do joelho para cima).
	if _tall <= 0.0:
		for r: Rig2D in rigs:
			var j := r.joints(0.0, 0.0, 1.0)
			# Na ficha o centro do quadril fica atrás do centro da silhueta.
			# Reserva espaço para a luva explorar a distância sem cortar os dedos.
			if rigs.size() == 1 and not row:
				var low := 0.0
				var high := 0.0
				for key: String in ["nl_an", "fl_an", "nl_toe", "fl_toe", "head", "na_wr", "fa_wr"]:
					var x := (j[key] as Vector2).x * r.dir
					low = minf(low, x - 0.38 * r.height_k)
					var margin := 1.05 if key.ends_with("wr") else 0.44
					if _profile and key.ends_with("wr"):
						var elbow: Vector2 = j[key.left(2) + "_el"]
						var fore := ((j[key] as Vector2) - elbow).normalized()
						margin = 0.37 + 0.51 * r.hand_size * maxf(0.0, fore.x * r.dir)
						if Anim.on():
							margin += 0.51
					high = maxf(high, x + margin * r.height_k)
				_solo_width = high - low
				_solo_center = (low + high) * 0.5 * r.dir
			_tall = maxf(_tall, -(j["head"] as Vector2).y + Rig2D.R_HEAD * r.height_k * 1.25)
	var head_room := 0.05
	var U := minf(size.y * (1.0 - head_room) / (_tall * crop + (0.35 if crop >= 1.0 else 0.0)), size.x / maxf(need_w, _solo_width))
	var ground := size.y * floor_ratio if floor_ratio > 0 else size.y * head_room + _tall * U
	var n := rigs.size()
	var xs: Array = []
	var come := 1.0 - _in
	come = come * come * come
	for i in n:
		var x := size.x * 0.5 - _solo_center * U
		if row:
			# Fila: espaçados por igual, entrando da esquerda um logo depois do outro.
			var ci := clampf(_in * 1.6 - float(i) * 0.12, 0.0, 1.0)
			x += (float(i) - float(n - 1) * 0.5) * 2.7 * U - pow(1.0 - ci, 3.0) * 5.0 * U
		elif n == 2:
			x += (gap * 0.5 * U + come * 3.2 * U) * (-1.0 if i == 0 else 1.0)
		xs.append(x)
	# A mesma luz de cima e o relevo da anatomia da luta (ver StageFX), sem o suor: fora da luta a
	# pele clara estourava no alto das costas.
	if AppSettings.cinema:
		if not (material is ShaderMaterial):
			material = StageFX.actors()
		var m := material as ShaderMaterial
		m.set_shader_parameter("ground_y", ground)
		m.set_shader_parameter("unit", U)
		m.set_shader_parameter("sweat", 0.0)
		m.set_shader_parameter("lift", 1.0)
		m.set_shader_parameter("falloff", 0.7 if light else 0.4)
	elif material != null:
		material = null
	for r: Rig2D in rigs:
		r.sculpt = material != null
	if light and cone:
		var k := 1.0 if n <= 2 else 2.0 / float(n)
		for i in n:
			_spot(float(xs[i]), ground, U, k)
	for i in n:
		var r: Rig2D = rigs[i]
		r.pose = _pose(i, r)
		r.secondary(_step_dt)
		r.draw(self, float(xs[i]), ground, U)


## Cone do refletor caindo de cima em cada um e a poça de luz na lona.
func _spot(x: float, ground: float, U: float, k: float = 1.0) -> void:
	# O cone nasce do escuro (sem quina no alto da área), clareia no meio e assenta na lona.
	var c0 := Color(light_col, 0.0)
	var c1 := Color(light_col, 0.12 * k)
	var c2 := Color(light_col, 0.045 * k)
	var w0 := U * 0.9
	var w1 := U * 2.6
	var ym := ground * 0.4
	var wm := lerpf(w0, w1, 0.4)
	draw_polygon(PackedVector2Array([Vector2(x - w0, 0.0), Vector2(x + w0, 0.0), Vector2(x + wm, ym), Vector2(x - wm, ym)]),
		PackedColorArray([c0, c0, c1, c1]))
	draw_polygon(PackedVector2Array([Vector2(x - wm, ym), Vector2(x + wm, ym), Vector2(x + w1, ground), Vector2(x - w1, ground)]),
		PackedColorArray([c1, c1, c2, c2]))
	var pool := PackedVector2Array()
	var cols := PackedColorArray()
	pool.append(Vector2(x, ground))
	cols.append(Color(light_col, 0.24 * minf(1.0, k * 1.5)))
	for q in 25:
		var a := TAU * float(q) / 24.0
		pool.append(Vector2(x + cos(a) * U * 2.9, ground + sin(a) * U * 0.5))
		cols.append(Color(light_col, 0.0))
	var fan := PackedInt32Array()
	for q in 24:
		fan.append_array([0, q + 1, q + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), fan, pool, cols)


## Pose do momento: a guarda da escola com a vida por cima.
func _pose(i: int, r: Rig2D) -> Dictionary:
	var p := r.stance()
	var t := _t * float(r.manner.get("tempo", 1.0)) + float(_phase[i])
	var mood := String(moods[i])
	var breath := sin(t * (1.8 if mood != "cansado" else 3.6))
	# A inspiração expande primeiro as costelas, depois move os ombros.
	# Na recuperação a respiração encurta e o tronco se curva mais.
	var tired := mood == "cansado"
	var effort := 0.96 if tired else 0.53
	p["rib"] = breath * effort
	p["spine"] = (3.4 if tired else 1.6) * sin(t * (3.6 if tired else 1.8) - 0.37)
	p["cloth"] = 0.018 * sin(t * 3.6 - 0.41)
	var bp := fposmod(t * 0.29 + float(i) * 0.41, 1.0)
	var blink := bp < 0.045 or (bp > 0.55 and bp < 0.57 and int(t * 0.29) % 3 == 1)
	r.blink = 1.0 if blink and Anim.on() else 0.0
	r.gasp = (0.6 + 0.4 * breath) if mood == "cansado" else 0.0
	match mood:
		"encarada":
			# Tronco mais ereto do que na luta, um punho alto, o outro na altura
			# do peito. Quem está mais baixo olha para cima na linha dos olhos.
			var other: Rig2D = rigs[1 - i] if rigs.size() == 2 else r
			var gaze := clampf((r.height_k - other.height_k) * 54.0, -9.0, 9.0)
			var tilt := float(r.manner.get("read", 0.0))
			var high := r.lead() + "a"
			var low := r.rear() + "a"
			p.merge({"torso": 3.0 + tilt * 2.0 - breath, "head": gaze - 2.5 + 0.5 * breath,
				"tw": 16.0 + 3.0 * tilt, "crouch": 0.06, "x": 0.04 * breath}, true)
			p[high + "_s"] = 36.0 + 6.0 * tilt + breath
			p[high + "_e"] = 119.0 + 4.0 * tilt
			p[low + "_s"] = 15.0 - 5.0 * tilt
			p[low + "_e"] = 105.0 + 8.0 * tilt + 2.0 * breath
			return p
		"vitoria":
			# Os dois braços para cima, o queixo erguido e um pulinho de quem ganhou.
			var hop := maxf(0.0, sin(t * 4.2))
			p.merge({"na_s": 162.0 + 6.0 * sin(t * 2.1), "na_e": 22.0, "fa_s": 152.0 + 6.0 * sin(t * 2.1 + 1.0), "fa_e": 30.0,
				"torso": -6.0, "head": -16.0 + 3.0 * breath, "crouch": 0.04 + 0.05 * (1.0 - hop), "y": 0.05 * hop}, true)
			return p
		"cansado":
			for side: String in ["na", "fa"]:
				p[side + "_s"] = float(p[side + "_s"]) - 26.0
				p[side + "_e"] = float(p[side + "_e"]) - 22.0
			p["torso"] = float(p["torso"]) + 8.0 + 3.0 * breath
			p["head"] = float(p["head"]) + 8.0
	# Base viva: balança nos joelhos, a cabeça não para, os ombros sobem com a respiração.
	var bn := float(r.manner.get("bounce", 1.0))
	var sw := float(r.manner.get("sway", 1.0))
	p["crouch"] = float(p["crouch"]) + 0.05 * bn * sin(t * 5.2)
	p["head"] = float(p["head"]) + 3.0 * sw * sin(t * 2.3) + 0.8 * breath
	p["torso"] = float(p["torso"]) + 2.0 * sw * sin(t * 2.3 + 0.6) - 1.0 * breath
	var lead := 1.0 if r.lead() == "n" else -1.0
	var sway := (1.0 if tired else 2.7) * sw * sin(t * 1.4 + 0.5)
	p["tw"] = float(p.get("tw", 0.0)) + sway
	p["na_s"] = float(p["na_s"]) + 1.6 * breath + sway * lead
	p["fa_s"] = float(p["fa_s"]) + 1.6 * breath - sway * lead
	# Sondagem curta e retorno. Punho, tronco e quadril não invertem
	# no mesmo instante. A outra mão continua junto ao queixo.
	var cycle := posmod(floori(t / 4.3), 3)
	var phase := fposmod(t, 4.3)
	var probe := smoothstep(0.4, 0.72, phase) * (1.0 - smoothstep(0.79, 1.27, phase))
	var dip := smoothstep(2.2, 2.48, phase) * (1.0 - smoothstep(2.5, 2.98, phase))
	if cycle == 1:
		# Dupla finta curta seguida de um recuo discreto.
		probe = 0.62 * probe + 0.83 * smoothstep(1.08, 1.29, phase) * (1.0 - smoothstep(1.33, 1.74, phase))
		dip *= 0.42
	elif cycle == 2 and not tired:
		# Protege a têmpora enquanto rola o ombro da frente.
		probe *= 0.18
		p[r.rear() + "a_s"] += 10.0 * dip
		p[r.rear() + "a_e"] += 7.0 * dip
		p.tw += 11.0 * dip
	var change := 0.6 + 0.4 * float(r.manner.get("level_change", 0.0))
	var front := r.lead() + "a"
	var back := r.rear() + "a"
	if _profile and mood == "guarda":
		# Queixo junto ao ombro, olhar horizontal. Na base de boxe
		# os cotovelos recuam para as costelas. No wrestling e no
		# judô a palma fica pronta para a pegada.
		var school := r.family()
		var compact := school in ["boxe", "dutch", "kick", "kyokushin"]
		var grip := school in ["wrestler", "greco", "judo", "sambo", "bjj", "sumo"]
		var reach := float(r.manner.get("range", 0.0))
		var tuck := (0.83 - 0.16 * reach) if compact else 0.24
		p[front + "_s"] -= 7.2 * tuck
		p[front + "_e"] = minf(143.0, p[front + "_e"] + 13.8 * tuck)
		p[back + "_s"] += 2.4 * tuck
		p[back + "_e"] = minf(143.0, p[back + "_e"] - 5.1 * tuck)
		p.tw += 7.1 * tuck
		p.torso -= 3.7 * tuck
		p.head -= 1.42 * (float(p.torso) + 0.5 * float(p.head) - (7.0 if compact else 5.0))
		var lead_hand := Vector3(0.69 if grip else 0.071 + 0.31 * probe, 0.13 if grip else 0.0, 0.0)
		var rear_hand := Vector3(0.46 if grip else 0.052, 0.0, 0.0)
		r.hand_near = lead_hand if front == "na" else rear_hand
		r.hand_far = rear_hand if front == "na" else lead_hand
		r.guard_load = 0.35 + 0.29 * tuck + 0.15 * dip
		r.effort = 0.26 + 0.094 * probe
	if not tired:
		var length := (0.78 + float(r.manner.get("range", 0.0)) * 0.22) * probe
		p[front + "_s"] += 13.0 * length
		p[front + "_e"] = maxf(25.0, p[front + "_e"] - 29.0 * length)
		p[back + "_s"] += 4.5 * dip
		p.tw -= 6.0 * length
		p.torso += 5.0 * change * dip + 1.6 * length
		p.head -= 3.4 * change * dip
		p.crouch += 0.18 * change * dip
		p.x += 0.09 * length - 0.08 * dip
	p.x += (0.045 if tired else 0.115) * sin(t * 1.4)
	return p
