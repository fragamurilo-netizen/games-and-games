extends SceneTree
## godot --headless --path . --script res://tools/peso_clinch_probe.gd
## Acompanhamento da ponta dos pés no clinch e do centro da cabeça ao pendular.
const J := preload("res://scripts/ui/fight2d/steady_3d.gd")
var errors := 0
var samples := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		if errors <= 8:
			printerr(label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 1
	var w := GameWorld.new()
	w.rng.seed = 905
	var a := FighterGenerator.make(w, "M77", 74.0, 28, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 76.0, 29, false, "USA")
	a.base = "boxe"
	b.base = "wrestling"
	a.southpaw = false
	b.southpaw = true
	var st := FightStage2D.new()
	st.setup(w,a,b)
	st.intro = false
	st.size = Vector2(640,360)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(640, 360)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	for hz: int in [30,60]:
		for i in 2:
			_weave(st, view, i, hz)
	st.set_direct_state({})
	_hold(st,view,0,30,"cintura")
	_hold(st,view,1,60,"nuca")
	_check(samples >= 780, "Amostragem incompleta")
	_exchange(st, view)
	view.queue_free()
	await process_frame
	print("Peso no clinch e pêndulo · %d quadros · %d falhas" % [samples, errors])
	quit(int(errors > 0))


func _frame(st: FightStage2D, view: FightView3D, hz: int) -> void:
	st._process(1.0/hz)
	view._process(1.0/hz)
	samples += 1


func _weave(st: FightStage2D, view: FightView3D, who: int, hz: int) -> void:
	var state := {"side":who, "range":1.2, "dist":1, "pos":"solto", "guard":"", "space":0.0, "lane":0.0, "angle":0.0, "move":"", "mover":0, "cage":false, "stance":who, "stances":[0,1]}
	st.set_direct_state(state)
	for i in hz:
		_frame(st,view,hz)
	var fig: Dictionary = view._figs[who]
	var u := float(fig.joints.U)
	var start := J.points(fig)
	var drop := 0.0
	var across := Vector2.ZERO
	var close := 0.0
	var reach := 0.0
	var feet := 0.0
	for i in ceili(hz * 0.34):
		state.weave = maxf(0.001, i / (hz * 0.34))
		state.guard = "esquiva"
		st.set_direct_state(state)
		_frame(st,view,hz)
		var body := J.points(fig)
		var head := (body[J.HEAD] - start[J.HEAD])/u
		drop = maxf(drop,-head.y)
		close = maxf(close, head.x * (-1.0 if who == 1 else 1.0))
		across.x = minf(across.x,head.z)
		across.y = maxf(across.y,head.z)
		feet = maxf(feet,minf(body[J.TO].y,body[J.TO+1].y)/u)
		if state.weave > 0.28 and state.weave < 0.77:
			for s in 2:
				reach = maxf(reach,body[J.WR+s].distance_to(body[J.HEAD])/u)
	_check(drop > 0.49 and drop < 1.12, "Mergulho curto ou excessivo")
	_check(close > 0.14, "O pêndulo recuou em vez de entrar")
	_check(across.x < -0.11 and across.y > 0.11 and across.y - across.x > 0.76, "O crânio não cruzou o eixo")
	_check(reach < 1.15, "Luva soltou durante a esquiva")
	print("Pêndulo %d Hz · lado %d · mergulho %.1f cm · avanço %.1f cm · lateral %.1f a %.1f cm · guarda %.2f U · pés %.2f U" % [hz,who,drop*21.5,close*21.5,across.x*21.5,across.y*21.5,reach,feet])


func _hold(st: FightStage2D,view: FightView3D,who: int,hz: int,grip: String) -> void:
	var beat := {"type":"clinch","side":who,"pos":"clinch","control":who,"top":-1,"dist":1,"r":1,"t":2.0,"grip":grip,"cage":false,"plum":grip=="nuca","g":""}
	st.add_beat(beat)
	var total := 0
	var skid := 0.0
	var dragging := 0.0
	var shifts := 0
	var floating := 0.0
	var high := 0.0
	var reach := 0.0
	var gap := 0.0
	var before := [PackedVector3Array(),PackedVector3Array()]
	for i in hz*6:
		_frame(st,view,hz)
		if view._tie.weight < 0.999 or i < hz:
			continue
		for side in 2:
			var u: float = view._tie._build[side].u
			var p := J.points(view._figs[side])
			var old: PackedVector3Array = before[side]
			before[side] = p
			if old.is_empty():
				continue
			total += 1
			var min_slide := INF
			var both := INF
			for foot in 2:
				var toe := p[J.TO+foot]
				var prev := old[J.TO+foot]
				var slide := toe.slide(Vector3.UP).distance_to(prev.slide(Vector3.UP))/u
				min_slide = minf(min_slide,slide)
				both = minf(both, toe.y/u)
				if maxf(toe.y,prev.y)<0.04*u:
					dragging += slide
				if toe.y>0.07*u and prev.y<=0.07*u:
					shifts += 1
				high = maxf(high,toe.y/u)
				var leg: PackedFloat32Array = view._tie._build[side].leg
				reach = maxf(reach,absf(p[J.HP+foot].distance_to(p[J.KN+foot])-leg[0])/u)
				reach = maxf(reach,absf(p[J.KN+foot].distance_to(p[J.AN+foot])-leg[1])/u)
				gap = maxf(gap,slide)
			skid += min_slide
			floating = maxf(floating,both)
	_check(total>=6*hz,"Clinch interrompido")
	_check(skid * hz * 21.5 / maxi(total, 1) < 1.50, "Os dois apoios deslizaram juntos")
	_check(floating < 0.03, "Clinch sem contato com a lona")
	_check(high > 0.10 and high < 0.32 and shifts > 2, "Faltou alternar o passo")
	_check(reach < 0.012, "Passada esticou a perna")
	_check(gap < 0.50, "Pé saltou na troca de pegada")
	print("Clinch %s %d Hz · %d apoios · deriva do melhor pé %.2f cm/s · arrasto %.2f cm/s · %d passos · altura %.2f U · flutuação %.3f U · erro perna %.4f U · salto %.3f U" % [grip,hz,total,skid*hz*21.5/maxi(total,1),dragging*hz*21.5/maxi(total,1),shifts,high,floating,reach,gap])

## A nuca e o controle geral podem pertencer a atletas diferentes.
## Os testes usam os pontos do esqueleto que efetivamente chegaram à tela.
func _exchange(st: FightStage2D, view: FightView3D) -> void:
	var moves := [
		{"type":"clinch", "side":0, "control":1, "grip":"esgrima", "ok":true},
		{"type":"golpe", "side":0, "control":1, "grip":"esgrima", "k":"uppercut", "z":"head", "inside":true, "hit":false, "def":"block"},
		{"type":"clinch", "side":0, "control":0, "grip":"cintura", "ok":true, "switch":true, "inside":true, "tie_turn":1.0},
		{"type":"clinch", "side":1, "control":0, "grip":"nuca", "ok":true, "plum":true, "plum_side":1},
		{"type":"golpe", "side":1, "control":0, "grip":"nuca", "k":"joelhada_puxada", "z":"body", "hit":true, "plum":true, "plum_side":1}]
	var angle := 0.0
	var block := INF
	var touch := INF
	var peak := 0.0
	var active := false
	var u: float = view._tie._build[0].u
	for beat: Dictionary in moves:
		beat.merge({"pos":"clinch", "r":1, "t":4.0, "g":"", "top":-1, "dist":1, "cage":false})
		st.add_beat(beat)
		var began := false
		var yaw: float = view._tie._yaw
		for frame in 90:
			_frame(st, view, 60)
			if st._act.get("type", "") != beat.type:
				if began:
					break
				continue
			began = true
			var a := J.points(view._figs[0])
			var b := J.points(view._figs[1])
			if beat.has("switch"):
				angle = maxf(angle, absf(wrapf(view._tie._yaw-yaw, -PI/2.0, PI/2.0)))
			if beat.has("plum_side"):
				_check(st._plum == 1 and st._tie_owner == 0, "O dono da grade roubou o colar")
				if view._tie._name == "nuca":
					active = true
					touch = minf(touch, maxf(b[J.WR].distance_to(a[J.HEAD]), b[J.WR+1].distance_to(a[J.HEAD]))/u)
			if beat.get("def") == "block":
				block = minf(block, minf(b[J.WR].distance_to(b[J.HEAD]), b[J.WR+1].distance_to(b[J.HEAD]))/u)
			if beat.get("k") == "joelhada_puxada":
				peak = maxf(peak, maxf(b[J.KN].y,b[J.KN+1].y)/u)
			_check(a[J.HEAD].distance_to(b[J.HEAD]) > 0.67*u, "Choque de cabeças no clinch")
		_check(began, "Lance de clinch não começou")
		for frame in 22:
			_frame(st, view, 60)
	_check(active and touch < 1.42, "O colar não encaixou na nuca")
	_check(angle > 0.18, "Faltou girar na inversão")
	_check(block < 1.20, "A luva não chegou à guarda")
	_check(peak > 3.1, "O joelho não subiu")
	print("Disputa de braço · giro %.1f° · bloqueio %.2f U · mãos na nuca %.2f U · joelho %.2f U" % [rad_to_deg(angle),block,touch,peak])
