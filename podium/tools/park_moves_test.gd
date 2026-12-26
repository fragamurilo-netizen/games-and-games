extends Node
## Inicia no mesmo ponto da pista, varia o controle no ar e acompanha até o pouso.
## bash tools/run.sh --foto park_moves_test --out=/tmp/pista
const STICK := {"":Vector2.ZERO,"l":Vector2.LEFT,"r":Vector2.RIGHT,"u":Vector2.DOWN,"d":Vector2.UP}
var prefix := ""
var bad := 0
var count := 0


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
	hud.hide()
	Ctl.clear()
	Ctl.bot_on = true
	for fps: int in [30, 60, 120]:
		var dt := 1.0 / fps
		for i in 11:
			var is_grab := i >= 5 and i < 10
			var key: String = STICK.keys()[i % 5]
			var label := str(SkateRun.EXT_GRABS[key] if is_grab else SkateRun.TECH[key][0])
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
			var correct := s.used.has(label) if i<10 else (s.switch and s.used.has("180") and s.n.y < 1.0)
			if not landed or not correct:
				print("FALHOU ",fps," Hz ",i," ",s.moves," ",s.mode," ",s.p," ",s.n)
				bad += 1
	Ctl.clear()
	print("Skate · %d pousos · %d falhas" % [count,bad])
	get_tree().quit(1 if bad else 0)
