extends Node
## bash tools/run.sh reading_test
## Repete os mesmos lances, com a mesma semente, mudando só o que o
## adversário já viu e o placar. Exercita as decisões usadas nas partidas.

const Reader := preload("res://scripts/sports/rival.gd")
const Racket := preload("res://scripts/sports/racket.gd")
const Fight := preload("res://scripts/sports/fight.gd")
const Grapple := preload("res://scripts/sports/grapple.gd")
const Fencing := preload("res://scripts/sports/fencing.gd")

var failures := 0
var checks := 0
var scout := {}


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", label)


func _ready() -> void:
	var styles := {}
	for i in 160:
		var person := {"semente": i, "traco": "focado"}
		var style := Reader.style_of(person)
		styles[style] = true
		if style == "estrategista":
			scout = person
	_check(styles.size() == 7 and not scout.is_empty(), "variedade dos perfis")
	_memory()
	for kind: String in Racket.D:
		_court(kind)
	_ring()
	_mat()
	_blade()
	print("LEITURA · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _memory() -> void:
	var a := Reader.new(scout, 0.85, 17)
	var b := Reader.new(scout, 0.85, 17)
	_check(a.key == Reader.new(scout, 0.1, 75).key, "perfil independente do torneio e dificuldade")
	for profile: String in Reader.PROFILE:
		_check(Reader.style_of({"estilo": profile}) == Reader.PROFILE[profile], "estilo da ficha " + profile)
	var alerts := Reader.new({"estilo": "tecnico", "forca_base": 0.7, "atr": {"leitura": 0.83, "frieza": 0.58}}, 0.7)
	_check(alerts.trait_of("adapta") > 0.80 and alerts.trait_of("frieza") < 0.5 and alerts.level == 0.7, "especialidade sem alterar a força geral")
	var stable := true
	for i in 100:
		var options := {"short": 0.35, "deep": 0.43}
		stable = stable and a.choose(options) == b.choose(options) and a.react() == b.react()
	_check(stable, "sorteio reproduzível")
	a.saw("left")
	_check(a.expects("left") == 0.0, "sem previsão depois de uma amostra")
	for i in 8:
		a.saw("left")
	var confidence := a.expects("left")
	for i in 10:
		a.saw("lob", "shot")
	_check(confidence > 0.65 and a.expects("left") == confidence, "memórias independentes")
	for i in 9:
		a.saw("right")
	_check(a.bias("left", "right") < -0.45, "inversão de hábito")
	a.forget(0.20)
	_check(a.expects("right") < 0.01, "intervalo reduz a confiança")
	b.situation(0.0, 1.0)
	var start := b.read()
	b.situation(0.0, 0.0, true)
	_check(b.read() < start, "pressão reduz a leitura")
	b.situation(1.0, 0.0)
	var safe := b.urgency
	b.situation(-1.0, 0.0)
	_check(safe < 0.0 and b.urgency > 0.0, "busca a virada ou protege o placar")


func _court(kind: String) -> void:
	var r := Racket.new()
	r.kind = kind
	r.c = Racket.D[kind]
	r.TY = 0.76 if kind == "mesa" else 0.0
	r.reader = Reader.new(scout, 0.86, 17)
	r.fmt_n = 11
	r.pts2 = [0, 0]
	r._read_score()
	var p := Vector3(r.c.hw * 0.76, r.TY + 0.03, -r.c.hl * (0.84 if kind == "squash" else 0.22))
	var q := Vector3(-p.x, p.y, -r.c.hl - p.z)
	var uncertain := true
	for i in 3:
		uncertain = uncertain and r._observe_shot(p, "curta", 0.86) == 0.0
	_check(uncertain, kind + " só as bolas anteriores formam a previsão")
	for i in 5:
		r._observe_shot(p, "curta", 0.86)
	var early := r._observe_shot(p, "curta", 0.86)
	var wrong := r._observe_shot(q, "fundo", 0.86)
	_check(early < -0.02 and wrong > 0.02, kind + " contrapé com custo real")
	var count := r.reader.evidence("side")
	r._observe_shot(p * 3.0, "fora", 0.86)
	_check(r.reader.evidence("side") == count, kind + " bola fora não ensina")
	for i in 16:
		r._observe_shot(p if i % 2 == 0 else q, "curta" if i % 2 == 0 else "fundo", 0.86)
	_check(r.guard_zone.is_zero_approx() and absf(r.reader.bias("right", "left", "side")) < 0.02, kind + " desfaz a aposta")
	r.pts2 = [1, 10]
	r._read_score()
	var safe := r._risk_shift()
	r.pts2.reverse()
	r._read_score()
	_check(safe < 0.0 and r._risk_shift() > 0.0, kind + " pressão muda o risco")
	print("%s · repetiu %.1f ms · trocou %+.1f ms" % [kind, early * 1000.0, wrong * 1000.0])
	r.free()


func _ring() -> void:
	var f := Fight.new()
	f.reader = Reader.new(scout, 0.9, 23)
	f.people = [{"forca": 0.8}, {"forca": 0.8}]
	var player := {"st":"golpe", "t":0.0, "visible_at":0.13, "low":true, "k":"a", "hit":false, "pos":Vector3.ZERO, "gd":true, "gl":false}
	var foe := {"st":"livre", "sta":80.0, "hp":90.0, "think":0.6, "gdt":0.0, "rope":0, "plan":"", "pos":Vector3.RIGHT}
	f.F = [player, foe]
	f.rng.seed = 9
	f._ai(1.0 / 60.0)
	_check(not player.has("visto") and not foe.gd and f.reader.evidence("attack") == 0.0, "não lê o botão")
	player.t = 0.14
	f._ai(1.0 / 60.0)
	_check(player.has("visto") and f.reader.evidence("attack") == 0.0, "reação somente após a preparação")
	var blind := f._low_guard()
	var body := f._body_chance()
	for i in 7:
		# Fora de alcance. O adversário viu o gesto mesmo sem contato.
		f._impact(0, Fight.BOX.a, 3.0)
		f._impact(1, Fight.BOX.b, 3.0)
	var learned := f._low_guard()
	_check(learned > blind + 0.25 and f._body_chance() > body + 0.25, "baixa a guarda e ataca o corpo")
	player.low = false
	for i in 9:
		f._impact(0, Fight.BOX.a, 3.0)
	_check(f._low_guard() < blind, "uma nova sequência muda a defesa")
	_check(f._corner_plan({"hp":35.0,"sta":90.0}) == "recuperar", "prioridade do corner ao lutador machucado")
	f.tkd = true
	f.reader = Reader.new(scout, 0.9, 23)
	player.k = "x"
	player.up = true
	for i in 6:
		f._impact(0, Fight.TKD.x, 3.0)
	_check(f.reader.bias("x","y","move") > 0.5 and f.reader.expects("high","target") > 0.6, "taekwondo distingue giro alto")
	print("Boxe · chance de guarda baixa %.0f%% → %.0f%%" % [100.0 * blind, 100.0 * learned])
	f.free()


func _mat() -> void:
	var g := Grapple.new()
	g.reader = Reader.new(scout, 0.85, 81)
	for i in 8:
		g.reader.saw("left")
	var delay := g._grip_delay("left")
	_check(delay > 0.45 and delay < 0.80 and g._grip_delay("right") == 1.0, "judô aprende o lado sem eliminar a reação")
	g.golden = true
	g._read_mat()
	_check(g._grip_delay("left") > delay, "pressão do golden score")
	g.judo = false
	g.golden = false
	g.clock = 2.0
	g.pts = [5, 2]
	g._read_mat()
	_check(g.reader.urgency > 0.5, "luta livre busca a virada")
	g.free()


func _blade() -> void:
	var s := Fencing.new()
	s.reader = Reader.new(scout, 0.90, 74)
	var samples := 1000
	var hits := [0, 0, 0]
	for j in 3:
		s.rng.seed = 44
		for i in samples:
			if s._guard_line(-1 if j == 2 else 1, 0.74) == 1:
				hits[j] += 1
		if j == 0:
			for i in 8:
				s.reader.saw("1", "line")
	_check(hits[1] > hits[0] and hits[1] < samples and hits[2] > 50, "esgrima aprende a linha alta e fica vulnerável à finta")
	print("Esgrima · %d leituras altas em %d antes, %d depois e %d falsas após a troca" % [hits[0], samples, hits[1], hits[2]])
	# O avanço até a extremidade leva mais tempo para desfazer do que
	# uma troca no centro. O apito precisa esperar a caminhada de volta.
	for state: String in ["toque", "pausa"]:
		for rate: int in [30, 60, 120]:
			s.st = state
			s.st_t = 0.0
			s.F.clear()
			for x: float in [-7.45, -6.3]:
				s.F.append({"x": x, "v": -1.0, "st": "livre", "t": 0.0, "ph": 0.0,
					"resp": 0.0, "cool": 0.0, "k": 0.0, "mv": -1.0})
			var dt := 1.0 / rate
			var peak := 0.0
			while not s._on_marks() and s.st_t < 6.0:
				s.st_t += dt
				var before := Vector2(s.F[0].x, s.F[1].x)
				for i in 2:
					s._move(i, dt)
				var delta := (Vector2(s.F[0].x, s.F[1].x) - before).abs()
				peak = maxf(peak, maxf(delta.x, delta.y) / dt)
			_check(s._on_marks() and s.st_t > 2.6 and peak <= 2.51, "volta à guarda em %s a %d Hz" % [state, rate])
	s.free()
