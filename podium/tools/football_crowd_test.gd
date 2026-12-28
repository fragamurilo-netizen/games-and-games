extends Node
## bash tools/run.sh football_crowd_test
## Verifica o sinal e os materiais, sem depender da posição da câmera.

var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", label)


func _ready() -> void:
	var g := TeamSport.new()
	var density := Stage.publico
	Stage.publico = 1.0
	Sport.draw_anim = true
	g.people = [{"pais": "ARG"}, {"pais": "ESP"}, {"pais": "BRA", "eu": true}, {"pais": "FRA"}]
	g.me = 2
	g.foe = 3
	g.kind = "futebol"
	g.pitch = "campo"
	g.HL = 52.5
	g.rng.seed = 1234
	var random_state := g.rng.state
	var flag := StandardMaterial3D.new()
	var hand := ShaderMaterial.new()
	hand.shader = load("res://assets/shaders/bandeirinha.gdshader")
	Stage._visitor_flag(g, flag)
	Stage._visitor_flag(g, hand)
	_check(Stage.nations(g) == ["BRA", "FRA"], "veste o confronto, mesmo fora de ordem na chave")
	Stage._dress(Stage.nations(g))
	Stage.football_stands(g)
	var people := Stage._people()
	for pair: Array in people:
		var cloth: ShaderMaterial = pair[1]
		_check(cloth.get_shader_parameter("times") == 2, "duas torcidas por material")
	_check(flag.albedo_texture == Stage.flag_tex("FRA"), "bandeira inicial")
	g.foe = 1
	Stage.football_stands(g)
	_check(flag.albedo_texture == Stage.flag_tex("ESP") and hand.get_shader_parameter("tex") == flag.albedo_texture, "faixa e bandeira acompanham o novo adversário")
	g.crowd_reaction(Vector3.ZERO, 0.65, 0)
	_check(g._crowd_support == 0.55, "a torcida da casa comemora a defesa")
	g.crowd_reaction(Vector3.ZERO, 0.43, 1)
	_check(g._crowd_support == 0.55, "lance menor não interrompe a defesa")
	g.crowd_reaction(Vector3.BACK, 0.78)
	_check(g._crowd_support == 0.0, "a bola na trave mobiliza os dois lados")
	g.crowd_reaction(Vector3.BACK, 0.68, 1, true)
	_check(g._crowd_support == -1.0, "gol visitante prevalece sobre a trave")
	for pair: Array in people:
		var cloth: ShaderMaterial = pair[1]
		_check(cloth.get_shader_parameter("support") == -1.0, "setores recebem o sinal no gol")
	g.crowd_reaction(Vector3.FORWARD, 1.0, 0, true)
	_check(g._crowd_support == 1.0, "gol da casa")
	g.live = true
	g.st = "jogo"
	g.T_all = 100.0
	g.bp = Vector3.ZERO
	var low := g._football_level(g, 1.0, 0.32)
	g.bp.z = 44.0
	var near := g._football_level(g, 1.0, 0.32)
	g.tm = 97.0
	var late := g._football_level(g, 1.0, 0.32)
	_check(late > near and near > low, "a tensão aumenta no ataque e no fim de jogo empatado")
	var keeper := Mover.new(Athlete.new(), g.bp)
	keeper.data = {"s": 0, "gk": true, "caught": true}
	g.own = keeper
	_check(g._football_level(g, 1.0, 0.32) == low, "a tensão diminui depois do encaixe")
	g.st = "pen"
	_check(g._football_level(g, 1.0, 0.32) < low, "silêncio antes do pênalti")
	_check(g.rng.state == random_state, "a torcida não altera a simulação")
	Stage._dress([])
	_check(people[0][1].get_shader_parameter("support") == 0.0, "a prova seguinte não herda um gol")
	Stage.publico = density
	keeper.a.free()
	g.free()
	print("Torcida de campo · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))
