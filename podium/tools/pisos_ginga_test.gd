extends Node
## Pisos do tênis e ginga do futsal: mesma batida nos três pisos, quem desliza e onde, e a barra que enche, vira embalo e zera.
## bash tools/run.sh pisos_ginga_test
var falhas := 0


func _ready() -> void:
	Sport.draw_anim = true
	Cast.stub = true
	Athlete.lod = false
	Save.dry = true
	_quique()
	for p in 3:
		_partida(["dura", "saibro", "grama"][p], p + 1)
	_ginga()
	print("Pisos do tênis e ginga · %d falhas" % falhas)
	get_tree().quit(int(falhas > 0))


func _espera(ok: bool, o_que: String) -> void:
	if not ok:
		falhas += 1
		print("  FALHA: " + o_que)


func _monta(id: String, sd := 1) -> Sport:
	var ev: Dictionary = Roster.event(id)
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s.set_meta("placar", hud)
	return s


func _fecha(s: Sport) -> void:
	(s.get_meta("placar") as Node).free()
	s.free()


## A mesma topspin nos três pisos: o saibro sobe mais e anda menos; a grama, o contrário.
func _quique() -> void:
	var alto := {}
	var veloz := {}
	for i in 3:
		Save.d["opcoes"]["piso_tenis"] = i + 1
		var s := _monta("tenis_m")
		var r := s as Object
		var soma_a := 0.0
		var soma_v := 0.0
		for k in 24:
			r.set("tr", PackedVector3Array())
			r.set("bn", [])
			r.set("_net_at", -1)
			var sp: Dictionary = r.K["tenis"]["top"]
			r.call("_ballistic", Vector3(0.0, 1.0, 11.5), Vector3(0.8, 0.034, -9.0), sp, 0.95)
			var tr: PackedVector3Array = r.get("tr")
			var n := int(r.get("bn")[0])
			var topo := 0.0
			for q in range(n, tr.size()):
				if q - n > 300:
					break
				topo = maxf(topo, tr[q].y)
			soma_a += topo
			soma_v += tr[n].distance_to(tr[n + 20]) / (20.0 * float(r.DT))
		alto[r.get("piso")] = soma_a / 24.0
		veloz[r.get("piso")] = soma_v / 24.0
		_fecha(s)
	print("  altura depois do quique (m): ", alto)
	print("  velocidade depois do quique (m/s): ", veloz)
	_espera(alto.size() == 3, "a opção não trocou o piso")
	_espera(float(alto["saibro"]) > float(alto["dura"]) + 0.05 and float(alto["dura"]) > float(alto["grama"]) + 0.05, "altura do quique fora de ordem")
	_espera(float(veloz["saibro"]) < float(veloz["dura"]) - 0.4 and float(veloz["dura"]) < float(veloz["grama"]) - 0.2, "velocidade do quique fora de ordem")


func _partida(piso: String, opcao: int) -> void:
	Save.d["opcoes"]["piso_tenis"] = opcao
	var s := _monta("tenis_m")
	Ctl.clear()
	Ctl.bot_on = true
	var preso := 0.0
	for i in 2:
		s.F[i]["desliza"] = 0.0
	for k in 60 * 80:
		s.advance(1.0 / 60.0, true)
		for i in 2:
			var f: Dictionary = s.F[i]
			preso = maxf(preso, float(f.get("desliza", 0.0)) * (0.0 if s.st == "rali" else 1.0))
			_espera((f["p"] as Vector3).is_finite(), "posição inválida no piso " + piso)
	var n := int((s.stat as Dictionary).get("desliza", 0))
	print("  %s: %d deslizadas em 80 s" % [piso, n])
	_espera(s.piso == piso, "piso errado: " + str(s.piso))
	_espera(n == 0 if piso == "dura" else n > 0, "deslizadas em " + piso)
	_espera(preso == 0.0, "deslizada continuou fora do rali em " + piso)
	_fecha(s)


func _ginga() -> void:
	var s := _monta("futsal_m") as TeamSport
	Ctl.clear()
	Ctl.bot_on = true
	for k in 60 * 12:
		s.advance(1.0 / 60.0, true)
	var g: Ginga = s.ginga
	_espera(g != null, "futsal sem ginga")
	if g != null:
		var st := s.st
		s.st = "jogo"
		g.perdeu(0)
		g.nivel[0] = 0.0
		g.embalo[0] = 0.0
		g.lance("roletas", 0)
		var um: float = g.nivel[0]
		_espera(um > 0.0, "drible não encheu a barra")
		g.nivel[0] = 0.0
		g.lance("roletas", 0)
		_espera(float(g.nivel[0]) < um, "repetir o mesmo drible rende igual")
		for q: String in ["canetas", "elastico", "chapeus", "calcanhar", "tabelas", "croquetas"]:
			g.lance(q, 0)
		_espera(float(g.embalo[0]) > 0.0, "barra cheia não virou embalo")
		g.passo(Ginga.DURA + 0.5)
		_espera(float(g.embalo[0]) <= 0.0, "o embalo não acabou")
		s.st = st
	_fecha(s)
