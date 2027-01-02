extends SceneTree
## A grade da frente some antes de cruzar os atletas (4.63): a câmera que segue a dupla recua para caber os dois e, com
## o celular em pé, ela passava da altura da grade sem sair de trás dela. A barra de cima ficava na cintura deles.
## Anda a saída do canto, o meio da lona e a beira da grade, com e sem controle direto, deitado e em pé, e confere
## no espaço se algum painel visível fica entre a lente e o corpo de alguém.
## godot --headless --path . --script res://tools/grade_na_frente_probe.gd
const RoundTV := preload("res://scripts/ui/fight2d/round_broadcast.gd")
const DT := 1.0 / 60.0
const SIZES := [Vector2(540, 1170), Vector2(390, 844), Vector2(844, 390), Vector2(1280, 720), Vector2(900, 900)]
var _checks := 0
var _failed := 0


func _initialize() -> void:
	AppSettings.fight_quality = 1
	AppSettings.cinema = true
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(text)


## Quantos pontos dos dois corpos a barra ou o arame de um painel visível tapa.
func _covered(view: FightView3D) -> int:
	var eye: Vector3 = view.on_canvas(view._cam.global_position)
	var n := 0
	for entry: Array in view._fence:
		if not (entry[0][0] as Node3D).visible or not (entry[0][0] as MeshInstance3D).mesh is QuadMesh:
			continue
		var out := (entry[1] as Vector3).normalized()
		var far := (entry[1] as Vector3).length()
		if eye.dot(out) <= far:
			continue
		var wide: float = ((entry[0][0] as MeshInstance3D).mesh as QuadMesh).size.x * 0.5
		for f: Dictionary in view._figs:
			for part: String in ["frame_head", "frame_hip", "nl_foot", "fl_foot"]:
				var to: Vector3 = view.on_canvas(f[part])
				var drop := eye.dot(out) - to.dot(out)
				if drop <= 0.001:
					continue
				var at := eye.lerp(to, (eye.dot(out) - far) / drop)
				if at.y > 0.0 and at.y < FightView3D.FENCE_H + 0.4 and absf((at - out * far).dot(out.cross(Vector3.UP))) < wide:
					n += 1
	return n


func _run() -> void:
	for size: Vector2 in SIZES:
		for direct: bool in [true, false]:
			var w := GameWorld.new()
			w.rng.seed = 5
			var stage := RoundTV.new()
			stage.setup(w, FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA"), FighterGenerator.make(w, "M77", 70.0, 0, false, "USA"))
			stage.intro = false
			stage.size = size
			var view := FightView3D.new()
			view.setup(stage)
			view.size = size
			root.add_child(view)
			await process_frame
			stage.set_process(false)
			view.set_process(false)
			var beat := {"r": 1, "t": 0.0, "type": "round", "side": -1, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 0, "n": 1}
			stage.add_beat(beat)
			if direct:
				stage.set_direct_state({"side": 0, "range": 0.0, "dist": 0, "pos": "solto", "guard": "", "space": 0.0, "lane": 0.0,
					"angle": 0.0, "move": "circular", "mover": 0, "cage": false, "stance": 0, "stances": [0, 1]})
			var worst := 0
			var high := 0.0
			for k in 300:
				# Os dois saem de bem longe, como no começo do round, e a dupla passeia até a beira da grade.
				stage._away = lerpf(FightStage2D.OUT, 0.0, smoothstep(40.0, 160.0, float(k)))
				stage._process(DT)
				view._process(DT)
				if k > 4 and view._scene == "luta" and view._shot != "grua" and view._figs.size() == 2 and view._figs[0].has("frame_hip"):
					worst = maxi(worst, _covered(view))
					high = maxf(high, view._cam_pos.y)
			print("%d×%d %s: %d pontos tapados, câmera até %.1f U" % [int(size.x), int(size.y), "no controle" if direct else "na TV", worst, high])
			_check(worst == 0, "grade na frente dos atletas em %s" % size)
			view.queue_free()
			await process_frame
	print("Grade na frente · %d verificações, %d falhas" % [_checks, _failed])
	quit(int(_failed > 0))
