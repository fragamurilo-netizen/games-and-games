extends SceneTree
## godot --headless -s res://tools/technique_probe.gd -- [--spatial] [--hz=60]
## Percorre a mesma lista que o jogador. Confere o instante de impacto,
## os dois lados do palco, a integridade da pose e a conclusão das sequências.
const Book := preload("res://scripts/ui/fight2d/technique_library.gd")
var frames := 0
var hits := 0
var failures := 0
var stage: FightStage2D
var view: FightView3D
var dt := 1.0 / 30.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			printerr(msg)


func _step() -> void:
	stage._process(dt)
	if view != null:
		view._process(dt)
	frames += 1


func _run() -> void:
	var spatial := "--spatial" in OS.get_cmdline_user_args()
	if "--hz=60" in OS.get_cmdline_user_args():
		dt = 1.0 / 60.0
	var w := GameWorld.new()
	w.rng.seed = 117
	var a := FighterGenerator.make(w,"M77",74,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",72,29,false,"USA")
	a.southpaw = false
	b.southpaw = true
	var state := w.rng.state
	var total := 0
	var strikes := {}
	for family: String in Book.GROUPS:
		var items := Book.items(family)
		for row: Array in items:
			var key := String(row[0])
			var side := (total % 2) if not spatial else 1 - (total % 2)
			var events := Book.sequence(family,key,side)
			var strike: bool = events[0].type == "golpe"
			if strike:
				strikes[key] = true
			stage = FightStage2D.new()
			stage.setup(w,a,b)
			stage.size = Vector2(640,360)
			stage.intro = false
			stage.archive_clip = true
			stage.time_scale = AppSettings.FIGHT_MOTION[0]
			if spatial:
				view = FightView3D.new()
				view.setup(stage)
				view.size = stage.size
				root.add_child(view)
				view.set_process(false)
				stage.set_process(false)
			for n in roundi(0.28 / dt):
				_step()
			var contact := false
			for action: Dictionary in events:
				stage.add_beat(action)
				for n in roundi(5.0 / dt):
					_step()
					if stage.idle():
						break
					if strike and not stage._act.is_empty() and is_equal_approx(float(stage._act.p),FightStage2D._contact_time(key)):
						contact = stage._strike_tip(side,key).is_finite()
					for i in 2:
						if spatial:
							var bones: PackedVector3Array = view._figs[i].spots[0]
							for bone in bones:
								_check(bone.is_finite(),key)
						else:
							var joints: Dictionary = stage.rigs[i].joints(0,0,1)
							for bone in ["head","hip","na_wr","fa_wr","nl_an","fl_an"]:
								_check(Vector2(joints[bone]).is_finite(),key)
				_check(stage.idle(),"Não terminou " + key)
			if contact:
				hits += 1
			_check(not strike or contact,"Faltou contato " + key)
			total += 1
			if spatial:
				view.free()
			else:
				stage.free()
		print(family," ",items.size()," · ",frames," quadros")
	_check(state == w.rng.state, "Alterou o gerador do mundo")
	_check(strikes.size() == FightEngine.STRIKES.size(), "Catálogo incompleto")
	print("Palco %s · %d Hz · %d sequências · %d impactos marcados · %d quadros · %d falhas" % ["3D" if spatial else "2D",roundi(1/dt),total,hits,frames,failures])
	quit(int(failures>0))
