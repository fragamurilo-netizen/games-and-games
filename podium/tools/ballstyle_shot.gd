extends Node
## bash tools/run.sh --foto ballstyle_shot --out=/tmp [--q=2] [--red]
## A falta é encenada. Arbitragem, câmera, gesto, letreiro e cobrança são os da partida.
const DT := 1.0 / 30.0
var out := "user://"
var bad := 0
var s := TeamSport.new()
var hud := Hud.new()


func _ready() -> void:
	var quality := 2
	var red := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--q="):
			quality = int(arg.get_slice("=", 1))
		if arg == "--red":
			red = true
	Save.dry = true
	Save.d.opcoes.cortes = true
	Save.d.opcoes.vantagem = false
	Save.d.opcoes.cartoes = 0
	Gfx.apply(quality)
	TvCam.mode = 0
	Sport.draw_anim = true
	seed(44)
	var ev := Roster.event("fut_m")
	add_child(s)
	add_child(hud)
	s.set_process(false)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 3), hud, 79)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s.cine.cala = true
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	for i in 8:
		_frame()
	s.st = "jogo"
	s.fixo = 0.0
	s.t = 24.0
	s.tm = s.T_reg * 0.31
	var a: Mover = s.M[1][3]
	var b: Mover = s.M[0][9]
	var d := Vector3(0, 0, s.dz(0))
	b.p = d * (s.HL - 10.0) + Vector3.RIGHT * 1.7
	b.yaw = atan2(d.x, d.z)
	b.v = d * 2.5
	a.p = b.p - d * 0.56
	a.v = d * 9.5
	a.data.infractions = 2
	if red:
		a.data.amarelo = true
	s.bp = b.p + d * 0.4 + Vector3.UP * float(s.C.R)
	s.gain(b)
	s.juizes.centro.p = b.p - d * 6.0 + Vector3.RIGHT * 4.0
	s._foul(a, b, true)
	if s.booking.is_empty() or s.kick.tipo != "penalti":
		push_error("Falhou a montagem do pênalti com cartão.")
		get_tree().quit(1)
		return
	for i in 300:
		_frame()
		if i == 29:
			await _snap("vermelho" if red else "amarelo")
			if not s.corte.no_ar() or not is_instance_valid(s.card_prop) or not s.card_prop.visible or not s.cam.is_position_in_frustum(s.card_prop.global_position):
				bad += 1
		if s.st == "jogo" and s.fixo > 0.0:
			await _snap("penalti")
			break
	if s.st != "jogo" or s.own == null or s.card_prop.visible or not s.cam.is_position_in_frustum(s.bp) or not s._penalty_clear():
		bad += 1
	print("Arbitragem em imagem · %d falhas" % bad)
	get_tree().quit(int(bad > 0))


func _frame() -> void:
	s.step(DT)
	hud._process(DT)


func _snap(label: String) -> void:
	for k in 4:
		hud.queue_redraw()
		await get_tree().process_frame
	var path := out.path_join(label + ".jpg")
	var im := get_viewport().get_texture().get_image()
	if im.save_jpg(path, 0.96) != OK:
		bad += 1
	print("%s t=%.2f corte=%s tipo=%s" % [path, s.st_t, s.corte.rotulo, s.kick.tipo])
