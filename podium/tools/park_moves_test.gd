extends Node
## Inicia no mesmo ponto da pista, varia o controle no ar e acompanha até o pouso.
## bash tools/run.sh --foto park_moves_test --out=/tmp/pista
const Motion := preload("res://tools/tranco_test.gd")
const STICK := {"":Vector2.ZERO,"l":Vector2.LEFT,"r":Vector2.RIGHT,"u":Vector2.DOWN,"d":Vector2.UP}
var prefix := ""
var bad := 0
var count := 0
var checks := 0


func _ready() -> void:
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--out="):
			prefix = opt.substr(6)
	RenderingServer.render_loop_enabled = false
	var photo := not prefix.is_empty()
	Stage.quality = 2
	Sport.draw_anim = photo
	Cast.stub = not photo
	var event := Roster.event("skate_park_f")
	var s := SkateRun.new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(event, Roster.make(event, "BRA", 5), hud, 82)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s._begin(0)
	_supports(s)
	_deck_probe()
	_trucks(s)
	hud.hide()
	Ctl.clear()
	Ctl.bot_on = true
	for fps: int in [30, 60, 120]:
		var dt := 1.0 / fps
		for i in 11:
			var is_grab := i >= 5 and i < 10
			var key: String = STICK.keys()[i % 5]
			var label := str(SkateRun.EXT_GRABS[key]) if is_grab else str(Manobras.flip(SkateRun.TECLAS[key + "+"][0], SkateRun.TECLAS[key + "+"][1])[0])
			s._begin(0)
			s.p = Vector3(2, 0, 4 if i < 10 else 9)
			s.v = Vector3(0, 0, 5)
			s.charge = 1.0
			if photo and fps == 60:
				for j in 14:
					s._place(dt)
					s.A().advance(dt)
			s._launch(true)
			for j in 2 * fps:
				if s.mode != "ar":
					break
				Ctl.bot_dir = STICK[key] if j == 0 else Vector2.ZERO
				if i == 10:
					Ctl.bot_dir = Vector2.LEFT if s.mt < 0.41 else Vector2.ZERO
				Ctl.bot_btn = {"l":true, "x":j==0 and not is_grab and i<10, "y":is_grab and s.mt < 0.58}
				Ctl.poll(dt)
				s.mt += dt
				s._air(dt)
				s._place(dt)
				if photo and fps == 60:
					s.A().advance(dt)
					if j == (19 if is_grab else 12):
						s.cam.place(s.p + Vector3(3.45,0.93,1.72), s.p + Vector3.UP * 0.73, 28)
						for k in 2:
							await get_tree().process_frame
							RenderingServer.force_draw(false)
						get_viewport().get_texture().get_image().save_jpg(prefix+"_%02d.jpg"%i,0.95)
			count += 1
			var landed := s.mode == "chao" and s.board.transform.is_finite() and s.p.is_finite() and s.rebound > 0.0
			var correct := s.used.has(label) if i<10 else (s.switch and (s.used.has("180") or s.used.has("FS 180") or s.used.has("BS 180")) and s.n.y < 1.0)
			if not landed or not correct:
				print("FALHOU ",fps," Hz ",i," ",s.moves," ",s.mode," ",s.p," ",s.n)
				bad += 1
	Ctl.clear()
	print("Skate · %d verificações de contato" % checks)
	print("Skate · %d pousos · %d falhas" % [count,bad])
	get_tree().quit(1 if bad else 0)


## O eixo, a sola e o quadro usam referenciais diferentes no chicote.
## Confira também a transição para os pedais nivelados sem saltar de fase.
func _supports(s: SkateRun) -> void:
	var a := s.A()
	for kind: String in Gear.BIKES:
		var bike := Gear.bike(kind)
		add_child(bike)
		for j in 24:
			var ph := float(j) / 24.0
			var frame := Basis(Vector3.BACK, 0.31 * sin(TAU * ph))
			var rig := SkateRun.Rider.cycle(a, ph, kind, 0.6, 0.4, frame)
			Gear.spin(bike, kind, 1.0, ph)
			for side in 2:
				var foot := "fl" if side == 0 else "fr"
				var plate: Node3D = bike.get_node("ApoioE" if side == 0 else "ApoioD")
				var contact := frame * (plate.transform * (Vector3.UP * 0.009))
				var sole: Vector3 = rig[foot] + frame * plate.basis * SkateRun.Rider.contact(a, side)
				if sole.distance_to(contact) > 0.0001 or plate.basis.y.y < 0.94:
					bad += 1
					print("FALHOU apoio ", kind, " fase ", ph)
			var aligned := SkateRun.Rider.coast(ph, 1.0 / 60.0)
			if absf(ph - aligned) > 0.025:
				bad += 1
		bike.free()


## Uma curva em rampa muda a posição e os três eixos da madeira.
## Só o deslocamento extra do calçado deve aparecer no instrumento.
func _deck_probe() -> void:
	var board := Transform3D(Basis.from_euler(Vector3(0.31, 1.2, -0.18)), Vector3(12, 2, -7))
	var ankle := Transform3D(Basis(Vector3.UP, 1.2), Vector3(-0.04, 0.19, 0.18))
	var home := Motion.deck_contact(Transform3D.IDENTITY, ankle, 0.08, 1.0)
	var fixed := Motion.deck_contact(board, board * ankle, 0.08, 1.0)
	var drift := Motion.deck_contact(board, board * ankle.translated(Vector3.BACK * 0.02), 0.08, 1.0)
	var air := Motion.deck_contact(board, board * ankle.translated(Vector3.UP * 0.16), 0.08, 1.0)
	if not home.is_finite() or fixed.distance_to(home) > 0.00001 or absf(drift.distance_to(home) - 0.02) > 0.00001 or air != Vector3.INF:
		bad += 1
		print("FALHOU medição do apoio no shape")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHOU ", label)


## O impulso só existe durante o apoio. O tornozelo é verificado depois de
## transformar o alvo de volta à pista, também com a base trocada após o 180.
func _stroke(s: SkateRun, hz: int, reverse: bool) -> void:
	s._begin(0)
	s.corpo = Skatista.new()
	s.switch = reverse
	s.p = Vector3(1, 0, 4)
	s.v = Vector3.BACK * 3.4
	s._place(0.0)
	var dt := 1.0 / hz
	var ankle := "fr" if reverse else "fl"
	var speed := 3.4
	var first := Vector3.INF
	var error := 0.0
	var samples := 0
	var active := true
	for j in hz:
		var gain := s.trucks.push(speed, speed if samples > 0 and s.trucks.stroke < 0.0 else 6.4, true, dt)
		speed += gain
		s.v = Vector3.BACK * speed
		s.p += s.v * dt
		s._place(dt)
		if not Sport.draw_anim:
			s._skate_pose(s.A(), dt)
		var phase := s.trucks.stroke
		var planted := phase >= SkateRun.Trucks.DRIVE_IN and phase <= SkateRun.Trucks.DRIVE_OUT
		if not planted and gain > 0.0:
			active = false
		if planted:
			var pos: Vector3 = s.A().transform * s.A().rig[ankle]
			if not first.is_finite():
				first = pos
			error = maxf(error, first.distance_to(pos))
			samples += 1
	_check(active and speed > 4.0, "impulso durante o contato a %d Hz" % hz)
	_check(error < 0.003 and samples >= 3, "sola fixa a %d Hz, base trocada %s, erro %.4f m" % [hz, reverse, error])
	_check(s.corpo.rema < 0.0 and is_zero_approx(s.push_weight), "terminou a remada")


func _trucks(s: SkateRun) -> void:
	var track := Pista.new(Rect2(-8, -8, 16, 16))
	track.perfil(1, -3, 3, [Vector2(0, 0), Vector2(4, 1)])
	track.caixa(4, 7, 0, 1, 0.36)
	track.fecha()
	var trucks := SkateRun.Trucks.new()
	trucks.sample(track, Vector3.ZERO, 0.0)
	_check(trucks.touching == 4 and trucks.height > 0.02 and trucks.normal.z < -0.08, "eixo da frente já na rampa")
	trucks.sample(track, Vector3(0, 0, 2), 0.54)
	var normal := Vector3(0.0, 1.0, -0.25).normalized()
	_check(normal.dot(trucks.normal) > 0.9999 and absf(trucks.height - 0.5) < 0.001, "quatro rodas sobre o plano inclinado")
	trucks.sample(track, Vector3(5, 0, -0.125), 0.0)
	_check(trucks.blocked and trucks.touching == 2 and trucks.height < 0.001, "o eixo para na parede antes do corpo")
	var slow := trucks.carve(3.0, 1.0, 0.0, 0.1)
	var turn := trucks.turn_rate
	var fast := trucks.carve(10.0, 1.0, 0.0, 0.1)
	_check(trucks.turn_rate < turn and fast < slow and trucks.slip > 0.1, "curva acima da aderência")
	trucks.roll(6.0, true, -1, 0.01)
	_check(trucks.wheel_speed.x > trucks.wheel_speed.y, "a roda externa percorre o arco maior")
	var initial := trucks.wheel_speed.x
	trucks.roll(0.0, false, -1, 0.05)
	_check(trucks.wheel_speed.x > 0.8 * initial and trucks.wheel_speed.x < initial, "inércia no voo")
	trucks.roll(2.0, true, 1, 0.05)
	_check(trucks.wheel_speed.x > trucks.wheel_speed.z, "o eixo levantado gira livre")
	for hz: int in [30, 60, 120]:
		for reverse: bool in [false, true]:
			_stroke(s, hz, reverse)
			for nose: bool in [false, true]:
				s.man = {"t": 0.4, "bal": 0.0, "nose": nose}
				var deck := s.corpo.tabua(s, Basis.IDENTITY)
				var sign_z := 1.0 if nose != reverse else -1.0
				var axle := Vector3.BACK * (sign_z * SkateRun.Trucks.AXLE)
				_check(absf((deck * axle).y - s.p.y) < 0.001 and (deck * (-axle)).y > s.p.y + 0.08, "empinada sobre o eixo escolhido")
		s._begin(0)
		s.p = Vector3(0, 0, 4.0)
		s.v = Vector3.BACK * 4.5
		s._place(0.0)
		s._wipe("TESTE")
		# Queda de uma borda de 40 cm, com o shape solto.
		s.board_p.y = 0.4
		var dt := 1.0 / hz
		var descent := false
		var rebound := false
		var peak := 0.0
		for i in 2 * hz:
			var before := s.board_p
			s.mt += dt
			s._loose_board(dt)
			s._place(dt)
			peak = maxf(peak, s.board_p.distance_to(before))
			descent = descent or s.board_v.y < -0.2
			rebound = rebound or (descent and s.board_v.y > 0.1 and s.mt < 0.80)
		print("queda ", hz, " Hz · pico ", peak, " m · quique ", rebound, " · distância ", s.board_p.distance_to(s.p))
		_check(rebound and peak < 8.0 * dt and s.board_p.distance_to(s.p) < 0.001, "queda, quique e recuperação a %d Hz" % hz)
	s.corpo = Skatista.new()
	s._begin(0)
