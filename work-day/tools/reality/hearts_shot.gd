extends "res://tools/reality/game_shot.gd"

const D = preload("res://scripts/reality/sim/defs.gd")


func _r_afetos() -> void:
	var s: RefCounted = g.s
	g.speed = 0
	for step in 300:
		if g.avatars[0].ready_body() and g.avatars[1].ready_body(): break
		await get_tree().process_frame
	var p: RefCounted = s.cast[0]
	var other: RefCounted = s.cast[1]
	other.loc = p.loc + Vector3.RIGHT
	other.room = p.room
	p.orientacao = "b"
	other.orientacao = "b"
	p.rel[1][D.ATRA] = 0.58
	other.rel[0][D.ATRA] = 0.58
	s.social.hearts.start(other, p, "interesse")
	if s.prompt.get("tipo") != "afetos":
		print("FALHA em iniciar a conversa")
		get_tree().quit(1)
		return
	await wait(0.6)
	await shot("decisao")
	g.hud.me._answer(0)
	g.speed = 0
	var c: Dictionary = s.convs[p.conv]
	s.now = c.lines[1].t + 0.37
	for actor: RefCounted in [p, other]:
		var st: Dictionary = g.stage.state(actor, g.avatars)
		st.warp = true
		g.avatars[actor.id].tick(st, 0.1, 0.1)
	await wait(1.1)
	await shot("resposta")
	s.now = c.t1
	s.social.finish(c)
	s.now += 1020.0
	s.strat.after_vote({1: 0}, true)
	g.hud.panels.person(1)
	g.hud.panels._view = "lacos"
	g.hud.panels._refill()
	if g.hud.panels._view == "lacos": print("FALHA em sigilo")
	g.hud.panels.close()
	g.hud.panels.person(0)
	g.hud.panels._view = "lacos"
	g.hud.panels._refill()
	await wait(0.7)
	await shot("registro")
	g.hud.panels.close()
	g.hud.me._heart_options(1)
	await wait(0.6)
	await shot("conversa")
	get_tree().quit()
