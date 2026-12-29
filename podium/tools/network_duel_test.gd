extends Node
## Duas pilhas ENet independentes limitadas à interface de retorno local.
const Link := preload("res://scripts/core/network_duel.gd")
var a := Link.new()
var b := Link.new()
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FALHA · ", label)
		failures += 1


func _until(condition: Callable) -> bool:
	var end := Time.get_ticks_msec() + 4000
	while not condition.call() and Time.get_ticks_msec() < end:
		a.tick(0.01)
		b.tick(0.01)
		OS.delay_msec(2)
	return condition.call()


func _ready() -> void:
	Save.dry = true
	var prev_weather := FieldWeather.mode
	var prev_grass := Grass.mowing
	Save.set_session({"clima":2,"gramado":1,"edicao":0})
	check(FieldWeather.mode == 2 and Grass.mowing == 1,"superfície da sala")
	Save.end_session()
	check(FieldWeather.mode == prev_weather and Grass.mowing == prev_grass,"restauração da superfície")
	for id in ["100m","fut_m"]:
		var ev := Roster.event(id)
		var port := 34000 + OS.get_process_id() % 20000
		check(a.create(ev, "BRA", 1, 2, port, true), "criar sala")
		check(b.join("127.0.0.1", a.pin, port), "conectar")
		if not _until(func() -> bool: return b.state == Link.State.LOBBY):
			check(false, "sala %d %d · %s · %s" % [a.state,b.state,a.problem,b.problem])
			break
		check(b.event.id == id and b.level == 2 and b.country == "BRA", "condições")
		for n in 3:
			b.confirm()
			check(_until(func() -> bool: return a.rival_ready), "confirmação do convidado")
			check(not a.launch and not b.launch, "sem largada unilateral")
			a.confirm()
			if not _until(func() -> bool: return a.launch and b.launch):
				check(false,"partida")
				break
			check(a.draw_seed == b.draw_seed and a.round_id == n + 1,"sorteio comum")
			a.loaded()
			check(_until(func() -> bool: return b.rival_loaded), "PC mais lento ainda montando")
			check(a.state == Link.State.HOLD, "barreira na largada")
			b.loaded()
			check(_until(func() -> bool: return a.state == Link.State.PLAY and b.state == Link.State.PLAY), "ambos carregados")
			a.pulse("score", 2, 1)
			check(_until(func() -> bool: return b.remote_info == "2 × 1"), "placar em tempo real")
			b._receive("RESULT|0|1|1|0|0|30".split("|"))
			b._receive(("RESULT|%d|1|1|inf|0|30" % b.round_id).split("|"))
			check(b.match_data.ledger[0].is_empty(),"resultado antigo ou inválido")
			var fast := {"p":{"eu":true}, "txt":"10,01", "valor":10.01}
			var slow := [{"p":{"eu":false}},{"p":{"eu":true}, "txt":"10,33", "valor":10.33}]
			if n == 2:
				b.finish([],[])
				a.finish([{"p":{"eu":true},"txt":"" if id == "100m" else "DQ","valor":0.0}],[])
				check(_until(func() -> bool: return a.match_data.complete() and b.match_data.complete()),"ausência ou tentativa sem marca")
				check(a.match_data.winner == -1 and b.match_data.winner == -1,"empate sem resultado")
				continue
			if n == 0:
				a.finish([fast],[])
			else:
				b.finish([fast],[])
			check(_until(func() -> bool: return (b if n == 0 else a).remote_info == "concluiu"), "ordem de chegada")
			(b if n == 0 else a).finish(slow,[])
			check(_until(func() -> bool: return a.match_data.complete() and b.match_data.complete()), "resultado em ambos")
			check(a.match_data.winner == n and b.match_data.winner == n, "vitória coincide")
		check(a.match_data.points == Vector2i(1,1) and b.match_data.points == Vector2i(1,1), "revanche")
		b.close()
		check(_until(func() -> bool: return a.state == Link.State.LOST), "saída remota")
		check(a.match_data.complete() and a.match_data.points == Vector2i(1,1),"placar após saída do rival")
		a.close()
	a.close()
	b.close()
	print("Duelo em rede · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))
