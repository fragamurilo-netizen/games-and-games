extends SceneTree
## godot --headless --path . --script res://tools/chutes_jogo_probe.gd
## Controle direto com atletas de mesma altura. Um passo do motor por
## comando. Comparam-se o mesmo lado e a mesma semente em cada cenário.
var a: Fighter
var b: Fighter
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			printerr(label)


func _bout(side: int, number: int, distance: float) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(a, b, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	e.dist = roundi(distance)
	e._pilot.distance = distance
	e._pilot._decide[1-side] = 10.
	return e


func _bands(side: int) -> void:
	var e := _bout(side, 111, 1.)
	var p := e._pilot
	var s := p._striking
	var count := 0
	for kind: String in e.STRIKES:
		if e.STRIKES[kind].skill != "chutes":
			continue
		count += 1
		var zone: String = e.STRIKES[kind].zone
		var best := 0.
		var last := 0.
		for point in 101:
			p.distance = .02 * point
			e.dist = roundi(p.distance)
			var q := s.quality_limit(e, side, kind, zone)
			_check(q >= .18 and q <= 1. and (point == 0 or absf(last-q)<.065), "Salto na faixa " + kind)
			last = q
			best = maxf(best,q)
		_check(best > .99, "Sem faixa plena " + kind)
	_check(count >= 50, "Repertório incompleto")
	# Da zona de fora: a perna alcança mais que a mão, e daqui só com o passo.
	p.distance = -.35
	e.dist = 0
	_check(s.short_of_target(e,side,"chute_alto") and not s.short_of_target(e,side,"chute_alto_passo"), "O passo não completou o alcance")
	_check(s.short_of_target(e,side,"chute_curto") and not s.short_of_target(e,side,"chute_lateral"), "Projeção da perna")
	p.distance = 2.
	e.dist = 2
	var short_kick := s.quality_limit(e,side,"chute_curto","legs")
	var spinning := s.quality_limit(e,side,"chute_rodado","head")
	_check(short_kick > .95 and spinning < .25, "Espaço para o giro")
	p.distance = .10
	e.dist = 0
	var stable := s.quality_limit(e,side,"chute_alto","head")
	e._unstable[side] = 1.
	var off := s.quality_limit(e,side,"chute_alto","head")
	_check(stable > off + .20, "Chute longo sem o pé firme")
	e._unstable[side] = 0.
	p.distance = 1.
	e.dist = 1
	p._step._ready = true
	p._step.facing[side] += .285
	_check(s.passed(e,side,"chute_frontal") and not s.passed(e,side,"chute_corpo"), "Saída da linha")
	_check(s.quality_limit(e,side,"chute_corpo","body") > .8, "A canela não varreu a saída")
	e.play_rules = false
	_check(not s.passed(e,side,"chute_frontal"),"Mudou a régua do painel clássico")
	print("Lado %d · %d chutes · na curta %.2f curto e %.2f rodado · alto com e sem apoio %.2f / %.2f" % [side,count,short_kick,spinning,stable,off])


func _attempts() -> void:
	var sums := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var counter := [0.,0.,0.]
	var same := 0
	var landed := Vector2i.ZERO
	var damage := Vector2.ZERO
	for n in 48:
		var side := n % 2
		# Mesma saída da linha de um frontal, mas o atleta tenta girar.
		# O ombro já passou e a perna precisa percorrer o arco inteiro.
		for k in 3:
			var e := _bout(side, 81+n, 1.)
			e._pilot._step._ready = true
			e._pilot._step.facing[side] += .70
			var kind: String = ["chute_frontal","chute_corpo","chute_giratorio"][k]
			e._pilot._act(e,side,kind)
			var window := float(e._pilot._counter[1-side])
			_check(e.s[side].total.sig_att == 1 and e.s[side].total.sig_land == 0 and e._contact == Vector3.ZERO, "Contato fora da linha " + kind)
			_check(window > e._pilot._shared and window < e.direct_ready(),"Tempo de resposta " + kind)
			counter[k] += window
			sums[k] += Vector3(e.direct_ready(),1.-float(e.s[side].st),float(e._unstable[side]))
		for k in 2:
			var e := _bout(side, 499+n, 1. if k==0 else 2.)
			e._pilot._act(e,side,"chute_corpo")
			landed[k] += int(e.s[side].total.sig_land)
			damage[k] += float(e.s[side].total.dmg)
		# O mesmo comando chega ao passo fixo em todas as telas.
		var expected := Vector3.ZERO
		for hz in [30,60,120]:
			var e := _bout(side, 389+n, 1.)
			for t in int(hz/30):
				e.direct_step(1./hz, Vector2.ZERO, "chute_baixo" if t == 0 else "")
			var sample := Vector3(e.direct_ready(),float(e.s[side].st),float(e.s[side].total.dmg))
			if hz == 30:
				expected = sample
			_check(e.s[side].total.sig_att == 1 and expected.is_equal_approx(sample),"O relógio mudou a resposta")
			same += 1
	for k in 3:
		sums[k] /= 48.
		counter[k] /= 48.
		print("%s no vazio · retorna %.3f s · gasto %.5f · desequilíbrio %.3f · janela %.3f s" % [["Frontal","Circular","Giratório"][k],sums[k].x,sums[k].y,sums[k].z,counter[k]])
		if k > 0:
			_check(sums[k].x > sums[k-1].x and sums[k].y > sums[k-1].y and sums[k].z > sums[k-1].z and counter[k] > counter[k-1], "Inércia no vazio")
	_check(landed.x > landed.y and damage.x > 1.35 * damage.y,"Faltou espaço e o chute ganhou força")
	print("Chute no corpo · 48 pares · média %d e curta %d acertos · dano total %.2f e %.2f · %d amostras a 30/60/120 Hz" % [landed.x,landed.y,damage.x,damage.y,same])


## Quem encontra o antebraço recebe impulso, mas não precisa frear
## todo o peso da perna. A defesa foi ordenada antes do golpe do rival.
func _blocked() -> void:
	var blocks := 0
	var saved := 0.
	for n in 32:
		var side := n % 2
		var i := 1-side
		var e := _bout(side, 912+n, 1.)
		e._pilot.guard = "guarda_baixa"
		e._pilot._act(e,i,"chute_corpo")
		if e._last_defense != "cover" or e.pos != "solto":
			continue
		var miss := _bout(side, 912+n, 1.)
		miss._pilot.guard = "guarda_baixa"
		miss._pilot._step._ready = true
		miss._pilot._step.facing[i] += .70
		miss._pilot._act(miss,i,"chute_corpo")
		_check(e._contact.y > 0. and miss._contact == Vector3.ZERO, "Recuo na cobertura")
		_check(e.s[i].st > miss.s[i].st and e.s[i].st < 1., "Gasto na cobertura")
		_check(e._pilot._cool[i] < miss._pilot._cool[i], "Frenagem após contato")
		_check(e.s[side].body == 0. and e.s[i].total.sig_land == 0, "Acerto na cobertura")
		blocks += 1
		saved += float(miss._pilot._cool[i]) - float(e._pilot._cool[i])
	_check(blocks > 12, "Sem amostra de bloqueios")
	print("Cobertura · %d pares · retorno %.3f s antes do mesmo chute no vazio" % [blocks, saved/maxi(1,blocks)])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 2901
	a = FighterGenerator.make(w,"M77",71,26,false,"BRA","kickboxing")
	b = FighterGenerator.make(w,"M77",71,26,false,"JPN","muay_thai")
	a.height_cm = 178
	b.height_cm = 178
	for side in 2:
		_bands(side)
	_attempts()
	_blocked()
	print("Chutes do modo Jogo · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures > 0))
