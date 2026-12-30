extends SceneTree
## As fichas e as sementes independem da duração da luta. Rode o mesmo arquivo
## na versão anterior com --base para registrar a amostra sem exigir os novos sinais.
## godot --headless -s res://tools/fight_continuity_probe.gd -- --n=120
var failures := 0
var counts := {}
var outcomes := {}
var cost := 0.0
var seconds := 0.0
var comparisons := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		return
	failures += 1
	if failures <= 6:
		printerr(label)


func _count(k: String) -> void:
	counts[k] = 1 + int(counts.get(k, 0))


func _inspect(e: FightEngine, legacy: bool) -> void:
	var previous := -1.0
	var previous_r := 0
	var lock := -1.0
	var landed := [0, 0]
	var attempts := [0, 0]
	for b: Dictionary in e.beats:
		var typ: String = b.type
		var i: int = b.side
		if previous_r != b.r:
			lock = -1.0
			previous_r = b.r
			previous = -1.0
		_check(b.t >= previous and b.t <= FightEngine.ROUND_S, "Tempo inválido")
		previous = b.t
		if b.pos == "chao" and (b.top not in [0, 1] or b.g.is_empty()):
			_count("chao_sem_dono")
			_check(legacy, "Posição indefinida em " + typ)
		match typ:
			"golpe", "gnp":
				attempts[i] += 1
				landed[i] += int(b.hit)
				_count("tentativas")
				_count(b.impact_kind)
				if b.get("ctr", false):
					_count("respostas")
					if b.hit:
						_count("respostas_certas")
				if b.has("anticipate"):
					_count("previsoes")
					var prediction := "confirmadas" if b.anticipate == b.z else "surpresas"
					_count(prediction)
					if b.hit:
						_count(prediction + "_com_acerto")
					_check(b.commitment > 0.0 and b.commitment <= 1.0, "Excesso de compromisso")
				if not b.hit:
					if b.work[1 - i] > 0.0:
						_count("defesa_com_custo")
					cost += b.work[1 - i]
					if b.impact_kind == "miss":
						_check(b.impulse == 0.0 and b.recoil == 0.0 and not b.has("dmg"), "Erro com impacto")
			"clinch":
				if b.grip == "esgrima":
					_count("esgrima")
					_check(i != b.control and b.has("ok"), "Troca antes do giro")
				if b.get("switch", false):
					_count("inversoes")
			"disputa":
				if b.attempt == "prender":
					_count("quebra_de_postura")
					_check(i != b.top and b.has("partial"), "Disputa sem dono ou resultado")
			"fin":
				if b.lock:
					lock = b.t
					_count("encaixes")
			"aperta":
				_count("ajustes")
				if lock == b.t:
					_count("instantaneos")
				_check(legacy or (lock >= 0.0 and b.t > lock), "Aperto fora de tempo")
				if not legacy:
					_check(b.tension == float(b.n) / b.of and absf(b.leverage) <= 0.81, "Alavanca fora da faixa")
					_check(b.response in ["", "ponte", "apertar", "escapar"], "Resposta fora do repertório")
				if b.n == 1:
					seconds += b.t - lock
				if not String(b.get("response", "")).is_empty():
					_count(b.response)
				lock = b.t
			"escapa":
				lock = -1.0
	for i in 2:
		if attempts[i] != e.s[i].total.sig_att or landed[i] != e.s[i].total.sig_land:
			_count("estatistica_divergente")
			_check(legacy, "Golpe registrado sem evento")
	if e.result.method == "FIN":
		_check(legacy or lock == e.result.time, "Relógio da finalização")


func _fight(fa: Fighter, fb: Fighter, k: int, live: bool) -> FightEngine:
	var dice := RandomNumberGenerator.new()
	dice.seed = 91440 + k
	var e := FightEngine.new()
	e.setup(fa, fb, 3, false, dice, {"ko":DataDB.division(fa.division).ko,
			"narrate":live, "capture":live, "adjustments":true, "diagnostics":false})
	e.run_all()
	return e


## A mesma entrada deixa pistas. Mudar o segundo golpe tem de enganar o
## observador antes que ele reaprenda o padrão, sem consultar o sorteio.
func _pair(e: Variant, target: String) -> float:
	_check(e._anticipate(1, 0, false, "jab", "head") == 0.0, "Previu o início da série")
	return e._anticipate(1, 1, false, "direto", target)


func _adapt(e: Variant, a: Fighter, b: Fighter) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	e.setup(a, b, 3, false, r, {"adjustments":true})
	e.begin_round()
	var state := r.state
	for n in 2:
		_check(_pair(e, "head") == 0.0, "Adivinhou com menos de duas observações")
	for n in 5:
		_pair(e, "head")
	var expected := _pair(e, "head")
	e.s[1].effort = 1.0
	var tired := _pair(e, "head")
	e.s[1].effort = 0.0
	var surprise := _pair(e, "body")
	_check(expected < tired and tired <= 0.0, "Fadiga não afetou a antecipação")
	_check(surprise > 0.0 and e._anticipated == "head", "Usou o alvo futuro para se defender")
	for n in 7:
		_pair(e, "body")
	_check(_pair(e, "body") < 0.0 and e._anticipated == "body", "Não reaprendeu a série")
	_check(e._anticipate(1, 1, true, "direto", "body") == 0.0, "Resposta tratada como continuação")
	_check(e.weapons[0].follows.is_empty() and r.state == state, "Leitura vazou entre lados ou mexeu na sorte")
	e.set_control(1)
	_check(_pair(e, "body") == 0.0, "Leitura automática pelo jogador")
	e.setup(a, b, 3, false, r, {"adjustments":true})
	_check(e.weapons[1].follows.is_empty(), "Memória da luta anterior")
	print("Variação na precisão antes do sorteio em p.p. · previsível %+.2f · defesa cansada %+.2f · surpresa %+.2f" % [
			100.0 * expected, 100.0 * tired, 100.0 * surprise])


func _initialize() -> void:
	var n := 120
	var legacy := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = int(arg.substr(4))
		if arg == "--base":
			legacy = true
	var w := GameWorld.new()
	w.rng.seed = 91440
	var divs := DataDB.divisions()
	for k in n:
		var div := String(divs[k % divs.size()].id)
		var a := FighterGenerator.make(w, div, 67.0)
		var b := FighterGenerator.make(w, div, 67.0)
		if k == 0 and not legacy:
			_adapt(FightEngine.new(), a, b)
		var e := _fight(a, b, k, true)
		_inspect(e, legacy)
		var fast := _fight(a, b, k, false)
		comparisons += 1
		_check(e.rng.state == fast.rng.state and e.result == fast.result and e.round_stats == fast.round_stats,
				"Divergência com transmissão na luta %d" % k)
		var method := String(e.result.method)
		outcomes[method] = 1 + int(outcomes.get(method, 0))
	if n >= 120 and not legacy:
		for key in ["previsoes", "surpresas", "esgrima", "quebra_de_postura", "ajustes", "respostas_certas"]:
			_check(counts.get(key, 0) > 0, "Amostra não cobre " + key)
	print("CONTINUIDADE ",JSON.stringify({"versao":ProjectSettings.get_setting("application/config/version"),
			"pares":comparisons, "desfechos":outcomes, "eventos":counts, "gasto_ao_defender":cost,
			"segundos_ate_primeiro_ajuste":seconds, "falhas":failures}))
	quit(int(failures != 0))
