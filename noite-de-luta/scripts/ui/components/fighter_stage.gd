class_name FighterStage
extends Control
## Os bonecos da luta vivos fora do octógono: cada um na guarda da sua escola, a base balançando,
## os ombros subindo com a respiração e a piscada no tempo dele, debaixo do refletor. Serve à
## abertura do menu, ao cartaz da luta e à ficha do lutador. Com "Menos animação" fica parado.

## Altura de um lutador em pé, em U, com folga para o cabelo e a sombra.
const BODY_U := 8.8

var rigs: Array = []
## "guarda", "vitoria" ou "cansado", um por boneco.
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
var _phase: Array = []
var _tall := 0.0
var _in := 1.0


static func of(w: GameWorld, fighters: Array) -> FighterStage:
	var s := FighterStage.new()
	for i in fighters.size():
		s.add(Rig2D.from_fighter(w, fighters[i], 1.0 if i == 0 else -1.0))
	return s


## A equipe em fila, todos virados para o mesmo lado, cada um na sua guarda (o vestiário).
static func lineup(w: GameWorld, fighters: Array) -> FighterStage:
	var s := FighterStage.new()
	s.row = true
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
	_tall = 0.0


func _ready() -> void:
	_in = 0.0 if entry and Anim.on() else 1.0
	set_process(Anim.on())
	visibility_changed.connect(func(): set_process(Anim.on() and is_visible_in_tree()))


func _process(delta: float) -> void:
	_t += minf(delta, 0.1)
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
			_tall = maxf(_tall, -(j["head"] as Vector2).y + Rig2D.R_HEAD * r.height_k * 1.25)
	var head_room := 0.05
	var U := minf(size.y * (1.0 - head_room) / (_tall * crop + (0.35 if crop >= 1.0 else 0.0)), size.x / need_w)
	var ground := size.y * floor_ratio if floor_ratio > 0 else size.y * head_room + _tall * U
	var n := rigs.size()
	var xs: Array = []
	var come := 1.0 - _in
	come = come * come * come
	for i in n:
		var x := size.x * 0.5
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
	if light and cone:
		var k := 1.0 if n <= 2 else 2.0 / float(n)
		for i in n:
			_spot(float(xs[i]), ground, U, k)
	for i in n:
		var r: Rig2D = rigs[i]
		r.pose = _pose(i, r)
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
	var t := _t + float(_phase[i])
	var mood := String(moods[i])
	var breath := sin(t * (1.8 if mood != "cansado" else 3.6))
	# A inspiração expande primeiro as costelas, depois move os ombros.
	# Na recuperação a respiração encurta e o tronco se curva mais.
	var tired := mood == "cansado"
	var effort := 0.96 if tired else 0.53
	p["rib"] = breath * effort
	p["spine"] = (3.4 if tired else 1.6) * sin(t * (3.6 if tired else 1.8) - 0.37)
	p["cloth"] = 0.018 * sin(t * 3.6 - 0.41)
	var bp := fmod(t * 0.29 + float(i) * 0.41, 1.0)
	r.blink = 1.0 if bp < 0.045 or (bp > 0.55 and bp < 0.57 and int(t * 0.29) % 3 == 1) else 0.0
	r.gasp = (0.6 + 0.4 * breath) if mood == "cansado" else 0.0
	match mood:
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
	p["x"] = float(p["x"]) + 0.12 * sin(t * 1.4)
	return p
