extends Node
## Integração em dois processos. Use --host ou --guest com o mesmo --port.
## A chave fixa só vale para este teste de retorno local.
const Link := preload("res://scripts/core/network_duel.gd")
var game: Node
var net: Link
var elapsed := 0.0
var sent := false
var host := false
var entered := false
var original := {}
var done_at := 0.0


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = false
	set_process(false)
	game = (load("res://scripts/core/game.gd") as Script).new()
	add_child(game)
	game.set_process(false)
	game.hud.set_process(false)
	game.online.open(game)
	original = Save.d.duplicate(true)
	net = game.online.net
	var args := OS.get_cmdline_user_args()
	host = args.has("--host")
	var port := 39762
	var key := "100m"
	for arg in args:
		if arg.begins_with("--port="):
			port = int(arg.get_slice("=",1))
		if arg.begins_with("--ev="):
			key = arg.get_slice("=",1)
	if host:
		net.create(Roster.event(key), "BRA", 0, 1, port, true)
		net.pin = "124835"
		print("SALA TESTE")
	else:
		net.join("127.0.0.1","124835",port)
	set_process(true)


func _process(dt: float) -> void:
	elapsed += dt
	if net.state == Link.State.LOBBY and not sent:
		net.confirm()
		sent = true
	if net.state == Link.State.PLAY and not entered and game.state == "prova":
		Sport.draw_anim = false
		entered = true
		Ctl.bot_on = true
		Ctl.bot_pad = not host
		Ctl.bot_gain = 9.0
	if net.state == Link.State.FINISH:
		Ctl.bot_on = false
	if net.match_data.complete():
		if done_at == 0.0:
			done_at = elapsed
			if not entered or game.state != "rede" or not Save.session_rules.is_empty() or original != Save.d:
				print("FALHA · estado local ou gravação de dados")
				get_tree().quit(1)
				return
			print("PLACAR REDE ", net.event.id, " ", net.draw_seed, " ", net.match_data.ledger, " vencedor ", net.match_data.winner)
		if elapsed - done_at > 0.75:
			get_tree().quit()
		else:
			net.tick(dt)
		return
	if elapsed > 210.0 or net.state == Link.State.LOST:
		print("FALHA · ", net.problem, " · ", net.state," · ",game.state)
		get_tree().quit(1)
		return
	game._process(1.0 / 60.0)
