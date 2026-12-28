extends Node
## Quadras, lugares e telas de antes da partida: monta cada quadra e cada lugar, joga alguns segundos com o robô e confere que
## tudo o que muda a partida está na tela de antes dela, nunca nas opções da pausa. Confere também o mapa-múndi.
## bash tools/run.sh lugares_test [--f=telas,basquete,tenis]
const JOGO := preload("res://scripts/core/game.gd")
var n := 0
var ruim := 0


func _ve(ok: bool, o: String) -> void:
	n += 1
	if not ok:
		ruim += 1
		print("FALHA ", o)


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = false
	var so := []
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--f="):
			so = q.substr(4).split(",")
	var ids := {}
	for e: Dictionary in DB.sports:
		var f := Lugares.familia(e)
		if not ids.has(f):
			ids[f] = e
	for f: String in Lugares.QUADRAS:
		_ve(ids.has(f), "nenhuma prova usa as quadras de " + f)
		_ve((Lugares.QUADRAS[f] as Array).size() >= 4, "poucas quadras em " + f)
	if so.is_empty() or "telas" in so:
		await _telas()
		_mapa()
	for f: String in ids:
		if Lugares.locais(f).is_empty() or not so.is_empty() and not f in so:
			continue
		var q: int = (Lugares.QUADRAS.get(f, []) as Array).size()
		var l := Lugares.locais(f).size()
		# cada quadra uma vez e cada lugar uma vez, em pares diferentes
		for i in maxi(q, l):
			await _monta(ids[f], f, i % maxi(1, q), i % l)
	print("Quadras e lugares: %d verificações, %d falhas" % [n, ruim])
	get_tree().quit(int(ruim > 0))


func _monta(e: Dictionary, f: String, q: int, l: int) -> void:
	Save.d["opcoes"]["quadra"] = {f: q}
	Save.d["opcoes"]["local"] = {f: l}
	seed(3)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % e["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(e, Roster.make(e, "BRA", 1), hud, 80)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	for i in 240:
		s.step(1.0 / 60.0)
	_ve(s.t > 1.0 and is_finite(s.cam.position.length()), "%s na quadra %d, lugar %d: parou em %.2f s" % [f, q, l, s.t])
	_ve(Lugares.quadra(f) == q and Lugares.local(f) == l, "a escolha de %s ficou guardada" % f)
	s.queue_free()
	hud.queue_free()
	await get_tree().process_frame


func _telas() -> void:
	var fora := {}
	for o: Array in JOGO.OPTS:
		fora[o[1]] = true
	for o: Array in JOGO.PARTIDA:
		_ve(not fora.has(o[1]), "%s ainda aparece nas opções da pausa" % o[0])
		_ve(Save.d["opcoes"].has(o[1]), "%s sem valor de fábrica" % o[0])
	var g: Node = JOGO.new()
	get_tree().root.add_child.call_deferred(g)
	for i in 3:
		await get_tree().process_frame
	g.set_process(false)
	g.new_games("BRA")
	var vistas := {}
	for e: Dictionary in DB.sports:
		for m: String in ["livre", "jogos", "carreira"]:
			g.partida.abre(g, e, m)
			var pg: Array = g.partida.paginas(g)
			_ve(pg.has(0), "%s sem a página da partida (%s)" % [e["id"], m])
			for p: int in pg:
				for li: Array in g.partida.linhas(g, p):
					_ve(li.size() >= 3 and str(li[0]) != "" and str(li[2]) != "", "linha vazia em %s, página %d, %s" % [e["id"], p, m])
					if li.size() > 1:
						vistas[li[1]] = true
	for o: Array in JOGO.PARTIDA:
		_ve(vistas.has(o[1]), "%s não aparece antes de partida nenhuma" % o[0])
	g.queue_free()


func _mapa() -> void:
	var d := MapaMundi.dados()
	_ve(MapaMundi.regioes().size() == 5, "cinco regiões")
	var soma := 0
	for r in 5:
		soma += MapaMundi.da_regiao(r).size()
	_ve(soma == DB.ordem.size(), "toda delegação em uma região")
	for p: Dictionary in DB.ordem:
		var c := str(p["cod"])
		_ve((d["paises"] as Dictionary).has(c), "%s fora do mapa" % c)
		_ve(MapaMundi.centro(c) != Vector2.ZERO, "%s sem posição no mapa" % c)
