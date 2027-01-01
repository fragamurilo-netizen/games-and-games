extends SceneTree
## godot --headless --path . --script res://tools/contato_real_probe.gd
## Contato do modo Jogo. Repetir o mesmo lance com a mesma semente,
## alternando canto, distância ou velocidade sem mudar o golpe escolhido.
const PAIRS := 64
const DT := 1.0 / 30.0
var _red: Fighter
var _blue: Fighter
var _checks := 0
var _failures := 0


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		if _failures <= 5:
			printerr(label)


func _fight(n: int, range_t: float, closing := 0.0) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2900 + n
	var e := FightEngine.new()
	e.setup(_red, _blue, 1, false, rng, {"narrate":false, "rules":{"elbows":true, "cage":n % 4 < 2}})
	e.begin_round()
	e.set_control(n % 2)
	e._pilot.distance = range_t
	e.dist = roundi(range_t)
	var floor_step := e._pilot._step
	var gap := floor_step.metres(range_t)
	floor_step.advance_floor(e, DT, Vector2.ZERO, gap + closing * DT, -1)
	floor_step.advance_floor(e, DT, Vector2.ZERO, gap, -1)
	return e


## A faixa média vai de 1,07 a 0,73 m. Na borda de fora, um golpe
## curto no vazio não pode pressionar a guarda, causar dano ou preparar série.
func _reach() -> void:
	for kind: String in ["cotovelada", "joelhada", "gancho", "uppercut"]:
		var distant := 0
		var contacts := 0
		var inside := 0
		for n in PAIRS:
			var i := (n / 2) % 2
			var far := _fight(n, 0.52)
			far._pilot._act(far, i, kind)
			distant += int(far.s[i].total.sig_land)
			contacts += int(not far._contact.is_zero_approx())
			_expect(far.s[i].total.sig_att == 1 and far._last_defense == "back" and far.s[i].total.dmg == 0.0, kind + " longo")
			_expect(far.s[1 - i].guard_load == 0.0 and far._pilot._striking._history[i].is_empty(), kind + " no vazio")
			var near := _fight(n, 1.87)
			near._pilot._act(near, i, kind)
			inside += int(near.s[i].total.sig_land)
		_expect(distant == 0 and contacts == 0 and inside > 0, kind + " requer distância")
		print("%s · %d tentativas por faixa · acertos a 1,06 m %d · contatos com impulso %d · acertos a 0,60 m %d" % [kind, PAIRS, distant, contacts, inside])


func _approach() -> void:
	var total := Vector3.ZERO
	var hits := 0
	for n in PAIRS:
		var i := (n / 2) % 2
		var damage := Vector3.ZERO
		var impulse := Vector3.ZERO
		for k in 3:
			var e := _fight(n, 1.0, 0.60 * (k - 1))
			e._strike(i, 0, false, "direto", -1, "head")
			damage[k] = e.s[i].total.dmg
			impulse[k] = e._contact.x
		if damage.y > 0.0:
			hits += 1
			total += damage
			_expect(damage.x < damage.y and damage.y < damage.z, "Transferência no encontro")
			_expect(impulse.x < impulse.y and impulse.y < impulse.z, "Impulso acompanha a transferência")
		else:
			_expect(damage.is_zero_approx(), "Velocidade não inventa um acerto")
	_expect(hits > 0, "Amostra com contato")
	print("Direto · %d acertos pareados · dano médio em afastamento, repouso e aproximação %s" % [hits, total / maxf(1, hits)])


func _glances() -> void:
	var landed := Vector3i.ZERO
	var grazes := Vector3i.ZERO
	for n in PAIRS:
		var i := (n / 2) % 2
		for k in 3:
			var e := _fight(n, 0.16 if k == 0 else 1.0)
			if k != 0:
				# A mão reta cobre 14,5 cm de desvio. Comparar uma saída
				# que deixa a borda ao alcance e outra já fora da linha.
				e._pilot._step.facing[i] += asin((0.141 if k == 1 else 0.16) / 0.9)
			e._strike(i, 0, false, "direto", -1, "head")
			landed[k] += int(e.s[i].total.sig_land)
			grazes[k] += int(e.s[i].total.glance)
			if k == 2:
				_expect(e._contact.is_zero_approx() and e._last_defense == "slip", "Fora da linha da reta")
			elif e.s[i].total.sig_land > 0:
				_expect(e._impact_kind == "glance", "A ponta da luva não transfere o golpe limpo")
	_expect(landed.x > 0 and landed.y > 0 and landed.z == 0 and landed == grazes, "Raspão também nas estatísticas")
	print("No limite de alcance, no limite lateral e fora da linha · acertos %s · raspões %s" % [landed, grazes])


func _mechanics() -> void:
	for i in 2:
		var e := _fight(i, 1.0)
		var strike := e._pilot._striking
		var before := e.rng.state
		var j := 1 - i
		var full := strike.transfer(e, j, "direto")
		e._pilot.guard = "guarda"
		var fresh := strike.transfer(e, j, "direto")
		e.s[i].guard_load = 0.90
		var tired := strike.transfer(e, j, "direto")
		_expect(fresh < tired and tired < full, "A guarda cansada absorve menos")
		e._pilot.guard = "guarda_baixa"
		_expect(is_equal_approx(strike.transfer(e, j, "direto"), full), "A guarda baixa não cobre a cabeça")
		e.s[i].guard_load = 0.0
		var low := strike.transfer(e, j, "direto_corpo")
		e._pilot.guard = ""
		_expect(low < strike.transfer(e, j, "direto_corpo"), "A guarda baixa cobre as costelas")
		var floor_step := e._pilot._step
		floor_step.floor_speed.assign([Vector2.RIGHT, Vector2.RIGHT])
		_expect(is_equal_approx(strike.transfer(e, j, "direto"), full), "Translação conjunta")
		floor_step.floor_speed.assign([Vector2.UP, Vector2.DOWN])
		_expect(is_equal_approx(strike.transfer(e, j, "direto"), full), "Movimento perpendicular")
		var hook := strike.transfer(e, j, "gancho")
		e._pilot.distance = 2.0
		e.dist = 2
		_expect(strike.transfer(e, j, "direto") < full and strike.transfer(e, j, "gancho") >= hook, "Mão curta na curta distância")
		e._pilot.distance = 0.0
		e.dist = 0
		_expect(strike.short_of_target(e, j, "direto") and not strike.short_of_target(e, j, "direto_passo"), "O passo alonga a reta")
		_expect(before == e.rng.state, "A consulta não sorteia")
		print("Canto %d · transferência da reta livre %.3f, guarda alta %.3f, guarda cansada %.3f" % [i, full, fresh, tired])


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 140
	_red = FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA", "boxe")
	_blue = FighterGenerator.make(w, "M77", 74.0, 27, false, "USA", "muay_thai")
	for fighter: Fighter in [_red, _blue]:
		fighter.height_cm = 178
		fighter.reach_cm = 181
	_reach()
	_approach()
	_glances()
	_mechanics()
	print("Contato real · %d verificações · %d falhas" % [_checks, _failures])
	quit(int(_failures > 0))
