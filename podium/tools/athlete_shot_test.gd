extends Node
## Verifica as bordas da câmera com e sem equipamento: bash tools/run.sh athlete_shot_test
## Fotos opcionais em --foto athlete_shot_test --out=/tmp/plano
const DT := 1.0 / 60.0
var errors := 0
var frames := 0
var out := ""


func _check(ok: bool, why: String) -> void:
	if not ok:
		if errors < 8:
			print("FALHA ", why)
		errors += 1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	seed(823)
	Save.dry = true
	AthleteBody.warm_up()
	Sport.draw_anim = true
	Diretor.force = true
	Hud.calm = false
	var h := Hud.new()
	add_child(h)
	h.hide()
	var s := Sport.new()
	add_child(s)
	var ev := Roster.event("100m_f")
	s.setup(ev, [Roster.person(ev, "BRA", 21), Roster.person(ev, "FRA", 12)], h, 17)
	if not out.is_empty():
		Stage.sky(s, "dia", 28.0)
		Stage.ground(s, "quadra_azul", Vector2(30, 26))
		Stage.stand(s, Vector3(12,0,-7), Vector3(-12,0,-7), 8, {"apoio": false})
	for i in 2:
		s.people[i].spec.altura = 1.54 if i == 0 else 1.94
		var a := Cast.make(s.people[i], ev.kit)
		s.add_child(a)
		s.ath.append(a)
		a.set_process(false)
		a.position.x = 0.61 - 1.22 * i
		a.play("parado", {"blend": 0.0})
	var w := s.ath[0]
	var d := s.cine
	d.tela.set_process(false)
	d._abre()
	for i in 113:
		d.hold(DT)
		if i == 89:
			_check(d._detail != null and d._detail.kind == "dupla", "abertura em duas raias")
			await _photo(d, "dupla")
		_bounds(d)
	s.portrait.stop()
	s.phase = "fim"
	s.results = [{"p": s.people[0]}, {"p": s.people[1]}]
	w.emote("torcida")
	d._vencedor()
	var rival := s.ath[1]
	var longe := rival.global_position.distance_to(w.global_position)
	for i in ceili(d.festa.dur / DT) + 4:
		d.hold(DT)
		_bounds(d)
		if i == 190:
			# o segundo colocado sai de longe e chega para cumprimentar
			var perto := rival.global_position.distance_to(w.global_position)
			_check(longe > 2.0 and perto > 0.6 and perto < 1.4, "rival cumprimenta na chegada")
		if i == 330:
			# o plano dos dois no cumprimento vem antes; o rosto de quem venceu, depois dele
			_check(d._detail != null and d._detail.kind == "reacao", "close na comemoração")
			await _photo(d, "reacao")
	_check(d.estado == "resultado", "tempo da vitória")
	w.emote_stop()
	s.ath[1].hide()
	s.ev = Roster.event("tenis_f")
	s.phase = "intro"
	Gear.to_hand(w, 1, Gear.racket("tenis", Hud.CORAL))
	d._abre()
	for i in 108:
		d.hold(DT)
		_bounds(d)
		if i == 91:
			_check(d._detail != null and d._detail.kind == "material", "material na mão")
			await _photo(d, "material")
	Hud.calm = true
	var detail := Diretor.AthleteShot.new()
	_check(not detail.begin(d, w, true, false, 1.0), "movimento reduzido")
	print("Cortes: %d quadros com detalhe, %d falhas" % [frames, errors])
	get_tree().quit(int(errors > 0))


func _bounds(d: Diretor) -> void:
	if d._detail == null:
		return
	var size := d.rcam.get_viewport().get_visible_rect().size
	for point in d._detail._points():
		var uv := d.rcam.unproject_position(point) / size
		_check(uv.x > 0.02 and uv.x < 0.98 and uv.y > 0.066 and uv.y < 0.89, d._detail.kind + " cortou " + str(uv))
	frames += 1


func _photo(d: Diretor, tag: String) -> void:
	if out.is_empty():
		return
	d.tela._process(0.40)
	d.tela.queue_redraw()
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "_" + tag + ".jpg", 0.95)
