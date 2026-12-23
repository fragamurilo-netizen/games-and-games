class_name Sessao
extends Node3D
## Uma sessão no pico: free surf, bateria, demonstração do menu ou replay. Junta mundo, gente,
## câmera, regra, gravação e tela.

signal terminou(resultado: Dictionary)
signal pediu(oque: String)          # "pausa", "usa", "foto"
signal onda_feita(r: Dictionary, valeu: bool)

var cfg := {}
var mundo: Mundo
var mar: Mar
var atletas: Array[Atleta] = []
var pilotos: Array = []             # Piloto ou null (jogador)
var eu: Surfista = null
var meu: Atleta = null
var meu_i := -1
var cam: Cinegrafista
var ctrl: Controle
var hud: Hud
var bateria: Bateria = null
var juiz: Juiz = null
var grava := Gravador.new()
var melhores: Array = []            # {g: Gravador, nota, nome, i}
var titulo := ""
var demo := false
var rep := {}                       # replay em andamento
var _camada: CanvasLayer
var _volta := {}                    # atleta -> segundos até voltar ao pico
var _lento := 1.0
var _lento_alvo := 1.0
var _t_onda := {}
var _dic := []
var _pausado := false
var _acel := false
var som: Som = null
var tubarao: Tubarao = null
var escola: Escola = null
var jipe: Jipe = null               # o que o jogador está dirigindo
var _pancada := 0.0
var _socorro := false               # mordido: quem leva é o resgate, não a volta automática ao pico
var cam_externa := Callable()       # provador do menu
var ultima := {}
var aula: Aula = null               # primeira aula do controle fácil, no free surf
var vida: Vida = null
var combo := 0                      # manobras emendadas na onda
var _t_combo := 0.0
var melhor_combo := 0
var rng := RandomNumberGenerator.new()


## cfg: modo (livre|bateria|demo), pico, cond, jogador (ficha), prancha, rivais [ids], tempo, titulo
func montar(c: Dictionary, conta := Callable()) -> void:
	cfg = c
	_pausado = true
	rng.randomize()
	demo = c.get("modo", "livre") == "demo"
	mundo = Mundo.new()
	add_child(mundo)
	var pico: Dictionary = c["pico"] if c["pico"] is Dictionary else Dados.pico(c["pico"])
	var cd: Dictionary = c.get("cond", {})
	if c.get("modo") == "bateria":
		cd["festa"] = true
	await mundo.montar(pico, cd, conta)
	mar = mundo.mar
	mar.set_process(false)
	titulo = str(c.get("titulo", pico.get("nome", "")))
	if c.get("modo") == "bateria":
		bateria = Bateria.new()
		bateria.total = float(c.get("tempo", 480.0))
		bateria.tempo = bateria.total
		bateria.nota_saiu.connect(_nota)
		bateria.aviso.connect(func(t: String) -> void: hud.avisar(t))
		bateria.acabou.connect(_fim_bateria)
	var cores := ["vermelho", "azul", "branco", "amarelo"]
	if c.has("jogador"):
		_entra(c["jogador"], c.get("prancha", (c["jogador"] as Dictionary).get("prancha", {})), cores[0], true)
	var k := 0
	for id: Variant in c.get("rivais", []):
		var f: Dictionary = id if id is Dictionary else Dados.surfista(id)
		if conta.is_valid():
			conta.call(0.80 + 0.035 * k)
			await get_tree().process_frame
		_entra(f, f.get("prancha", {}), cores[(atletas.size()) % 4], false, k)
		k += 1
	cam = Cinegrafista.new()
	add_child(cam)
	cam.ligar(mundo, meu if meu != null else atletas[0])
	cam.diretor = demo
	cam.modo = int(Perfil.d.get("camera", 0)) if not demo else Cinegrafista.CANAL
	if eu != null:
		ctrl = Controle.new()
		ctrl.s = eu
		ctrl.cam = cam
		trocar_controle()
		if bateria == null and not bool(c.get("escola", false)):
			aula = Aula.new()
			aula.passou.connect(func(_t: String) -> void: _toca("caixa"))
			aula.formou.connect(func() -> void:
				hud.avisar("Aula completa  +R$ %d" % Aula.PREMIO)
				_toca("conquista"))
		vida = Vida.new()
		mundo.add_child(vida)
		vida.montar(mundo, eu)
		vida.achou.connect(func(tx: String, v: int) -> void:
			hud.legenda("%s  +R$ %d" % [tx, v])
			_toca("conquista" if v > 90 else "caixa"))
		if float(pico.get("tubarao", 0.0)) > 0.0 and bool(Perfil.d.get("tubarao", true)):
			_poe_tubarao(pico)
	_camada = CanvasLayer.new()
	add_child(_camada)
	hud = Hud.new()
	_camada.add_child(hud)
	hud.ligar(self)
	hud._fade = 1.0
	hud.cortina(func() -> void: pass)
	hud.oculta = demo
	if bateria == null and juiz != null:
		juiz.manobra.connect(_manobra)
	elif bateria != null and meu_i >= 0:
		(bateria.gente[meu_i]["juiz"] as Juiz).manobra.connect(_manobra)
	if bool(c.get("escola", false)) and eu != null:
		escola = Escola.new()
		escola.ligar(self)
		trocar_controle()
		eu.assist = maxf(eu.assist, 0.95)
	if eu != null and not demo:
		_calmaria()
	_pausado = false


## Aplica o tipo de controle dos ajustes, também no meio da sessão.
func trocar_controle() -> void:
	if ctrl == null:
		return
	# a escola ensina o controle completo, qualquer que seja o ajuste
	ctrl.usar(1 if escola != null else clampi(int(Perfil.d.get("controle", 0)), 0, 2))
	if ctrl.facil != null:
		var i := meu_i
		ctrl.facil.piloto.pode_ir = func(o: Mar.Onda) -> bool: return bateria.pode(i, o) if bateria != null else _ninguem_nela(o)


func _ninguem_nela(o: Mar.Onda) -> bool:
	for a in atletas:
		if a != meu and a.s.onda == o and a.s.estado in [Surfista.SUBINDO, Surfista.SURFANDO, Surfista.VOANDO]:
			return false
	return true


## Ninguém chega ao pico com uma onda quebrando na cabeça: o mar anda até o próximo intervalo.
func _calmaria() -> void:
	var x := eu.pos.x
	for k in 240:
		var livre := true
		for o in mar.ondas:
			var falta := mar.quando(o, x, 0.0) - mar.t
			if falta < 9.0 and o.zc < mar.z_pico + 45.0:
				livre = false
		if livre:
			return
		mar.avancar(0.25)


## Corre o relógio sem desenhar até alguém estar na onda (o menu e as fotos abrem na ação).
func adiantar(max_s := 60.0, conta := Callable()) -> void:
	var t := 0.0
	var k := 0
	mundo.adiantando = true
	while t < max_s:
		_process(0.05)
		t += 0.05
		k += 1
		if conta.is_valid() and k % 60 == 0:
			conta.call(t / max_s)
			await get_tree().process_frame
		for a in atletas:
			if a.s.estado == Surfista.SURFANDO and a.s.t_estado > 0.4:
				cam.alvo = a
				cam.cortar(Cinegrafista.CANAL)
				mundo.adiantando = false
				return
	mundo.adiantando = false


func _entra(f: Dictionary, pr: Dictionary, cor: String, jogador: bool, linha := 0) -> void:
	var s := Surfista.new()
	add_child(s)
	s.id = atletas.size()
	s.humano = jogador
	s.montar(mar, f, pr)
	s.assist = 0.85
	s.dano.ligado = bool(Perfil.d.get("dano", true)) if jogador else false
	var ff := f.duplicate()
	if bateria != null:
		ff["blusa"] = "lycra_longa" if ff.get("sexo", "m") == "f" else "lycra"
		ff["cor_blusa"] = "#" + (Tema.CAMISAS[cor] as Color).to_html(false)
	var a := Atleta.new()
	add_child(a)
	a.montar(s, ff, pr)
	atletas.append(a)
	var i := atletas.size() - 1
	if jogador:
		eu = s
		meu = a
		meu_i = i
		pilotos.append(null)
	else:
		var p := Piloto.new()
		p.ligar(s, 7 + i * 13 + int(cfg.get("semente", 0)))
		p.linha = i % 3
		pilotos.append(p)
	if bateria != null:
		bateria.entrar(f, cor, s)
		bateria.gente[i]["piloto"] = pilotos[i]
		if not jogador:
			(pilotos[i] as Piloto).pode_ir = func(o: Mar.Onda) -> bool: return bateria.pode(i, o)
	elif jogador:
		juiz = Juiz.new()
		juiz.ligar(s)
	elif not jogador:
		(pilotos[i] as Piloto).pode_ir = func(o: Mar.Onda) -> bool: return _onda_livre(i, o)
	s.evento.connect(func(n: String, d: Dictionary) -> void: _evento(i, n, d))
	s.por(_lugar(i), Vector3(0, 0, -1), Surfista.SENTADO)
	if jogador and cfg.get("comeca", "") == "praia":
		var x := float(mar.lado) * 12.0
		s.por(Vector3(x, 0, mar.praia_z(x) + 14.0), Vector3(0, 0, -1), Surfista.TERRA)


## Etiqueta do pico fora de bateria: um surfista por onda, e o jogador passa na frente se remar nela.
func _onda_livre(i: int, o: Mar.Onda) -> bool:
	for k in atletas.size():
		if k == i:
			continue
		var s := atletas[k].s
		if s.onda == o and s.estado in [Surfista.SUBINDO, Surfista.SURFANDO, Surfista.VOANDO]:
			return false
		if pilotos[k] != null:
			if (pilotos[k] as Piloto).alvo == o:
				return false
		elif ctrl != null and ctrl.facil != null and ctrl.facil.quer_onda and ctrl.facil.piloto.alvo == o:
			return false
		elif s.estado == Surfista.REMANDO and s.frente.z > 0.3 and s.cmd.remar > 0.3 and s.pos.z - o.zc > -3.0 and s.pos.z - o.zc < 26.0:
			return false
	return true


func _lugar(i: int) -> Vector3:
	var l := float(mar.lado)
	var x := (3.0 + i * 4.5) * l
	var z := mar.z_pico - mar.altura * 1.2 - 3.0 + mar.cb * absf(x) / float(mar.pico.get("corrida", 7.0)) * 0.6
	return Vector3(x, 0, z)


# ------------------------------------------------------------------ passo

func _process(d: float) -> void:
	if _pausado:
		return
	var real := d / maxf(Engine.time_scale, 0.05)
	_lento = lerpf(_lento, _lento_alvo, 1.0 - exp(-real * 9.0))
	if not rep.is_empty():
		_replay(d, real)
		return
	Engine.time_scale = _lento * (6.0 if _acel or _adianta() else 1.0) if _lento > 0.95 else _lento
	var n := clampi(ceili(d / 0.0105), 1, 12)
	var dt := d / n
	if ctrl != null:
		ctrl.passo(d)
	mar.foco = cam.alvo.s.pos if cam.alvo != null and not cam_externa.is_valid() else cam.global_position
	for i in n:
		mar.avancar(dt)
		if ctrl != null:
			ctrl.fino(dt)
		for k in atletas.size():
			var s := atletas[k].s
			if jipe != null and s == eu:
				continue
			if pilotos[k] != null:
				if s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO] or i == 0:
					(pilotos[k] as Piloto).passo(dt if n == 1 or s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO] else d)
			# sentado ou remando longe de onda não precisa de passo fino
			if s.estado in [Surfista.SENTADO, Surfista.TERRA, Surfista.NADANDO, Surfista.MERGULHO] or (s.estado == Surfista.REMANDO and s.onda == null):
				if i == 0:
					s.passo(minf(d, 0.05))
			else:
				s.passo(dt)
		if bateria != null:
			bateria.passo(dt)
		elif juiz != null:
			juiz.passo(dt)
	if jipe != null:
		_dirige(d)
	mundo.a_pe.clear()
	for a in atletas:
		if a.s.estado == Surfista.TERRA and a.carona == null:
			if mundo.cenario != null and a.s.pos.z > mundo.mar.praia_z(a.s.pos.x):
				var livre := mundo.cenario.fora(Vector2(a.s.pos.x, a.s.pos.z), 0.28)
				a.s.pos.x = livre.x; a.s.pos.z = livre.y
			mundo.a_pe.append(Vector2(a.s.pos.x, a.s.pos.z))
			mundo.pisam.append(Vector4(a.s.pos.x, a.s.pos.z, 0.42, 0.85))
	for k in atletas.size():
		atletas[k].passo(d)
	if _socorro:
		_volta.erase(meu_i)
	for k: int in _volta.keys():
		_volta[k] -= d
		if _volta[k] <= 0.0:
			_volta.erase(k)
			_leva(k)
	grava.gravar(d, mar, atletas)
	_embalo(d)
	if vida != null:
		vida.passo(d, cam.global_position)
	if aula != null:
		aula.passo(real, eu, ctrl.facil if ctrl != null else null)
	_camera_lenta()
	if cam_externa.is_valid():
		cam_externa.call(d)
	else:
		cam.passo(real if _lento < 0.9 else d)
	_ar(d)
	if tubarao != null and rep.is_empty():
		tubarao.passo(d)
	if escola != null:
		escola.passo(d)
	if demo and not cam_externa.is_valid():
		_demo()
	if som != null:
		som.passo(d)


## Pediu uma onda e ela ainda está longe: o relógio corre até ela chegar.
func _adianta() -> bool:
	if ctrl == null or ctrl.facil == null or tubarao != null and tubarao.estado != Tubarao.FORA:
		return false
	return ctrl.facil.quer_onda and eu.estado in [Surfista.SENTADO, Surfista.REMANDO] and ctrl.facil.falta() > 7.0


## Manobras emendadas na mesma onda soltam a prancha: cada uma dá um pouco mais de velocidade.
func _embalo(d: float) -> void:
	if eu == null:
		return
	# perdeu a onda e foi parar no raso: volta de carona em vez de remar tudo de novo
	if ctrl != null and ctrl.facil != null and ctrl.facil.quer_onda and eu.estado == Surfista.REMANDO and eu.pos.z > mar.z_pico + 20.0 + mar.cb * absf(eu.pos.x) / 7.0 and not _volta.has(meu_i):
		_volta[meu_i] = 0.4
	_t_combo -= d
	if _t_combo <= 0.0 or not eu.estado in [Surfista.SURFANDO, Surfista.VOANDO]:
		combo = 0
	var alvo := clampf((combo - 1) * 0.25, 0.0, 1.0) if int(Perfil.d.get("controle", 0)) < 2 else 0.0
	eu.embalo = move_toward(eu.embalo, alvo, d * 0.6)


## Lente, chuva e a passagem para debaixo d'água seguem a câmera.
func _ar(d: float) -> void:
	var s := cam.alvo.s
	var perto := 0.0
	if cam.modo in [Cinegrafista.PRIMEIRA, Cinegrafista.PRANCHA, Cinegrafista.AGUA]:
		perto = 0.55 if s.no_tubo > 0.3 else (0.30 if s.estado == Surfista.SURFANDO else 0.18)
	mundo.tempo.escuro = clampf(1.0 - s.folego * 2.6, 0.0, 0.92) if cam.alvo == meu and s.estado in [Surfista.CAINDO, Surfista.MERGULHO] else move_toward(mundo.tempo.escuro, 0.0, d * 0.8)
	mundo.tempo.passo(d, cam, cam.submersa > 0.5, perto)
	for a in atletas:
		a.chuva = mundo.tempo.chuva


func _camera_lenta() -> void:
	_lento_alvo = 1.0
	if eu == null or not bool(Perfil.d.get("lenta_auto", true)) or demo:
		return
	# aéreo alto: segura o tempo no ponto mais alto
	if eu.estado == Surfista.VOANDO and eu.t_ar > 0.22 and absf(eu.vel.y) < 2.6 and eu.pos.y > eu.agua_y + 1.0:
		_lento_alvo = 0.38


func _demo() -> void:
	# a câmera procura quem está na onda
	var melhor: Atleta = cam.alvo
	for a in atletas:
		if a.s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO]:
			melhor = a
			break
	if melhor != cam.alvo and not (cam.alvo.s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO, Surfista.CAINDO]):
		cam.alvo = melhor
		cam.cortar(Cinegrafista.CANAL)


# ------------------------------------------------------------------ jipe

## Entra no jipe parado mais perto. A prancha vai para o teto.
func entrar_no_jipe() -> void:
	var j := _jipe_perto()
	if j == null or eu == null or eu.estado != Surfista.TERRA or jipe != null:
		return
	jipe = j
	j.modo = Jipe.JOGADOR
	eu.na_mao = true
	eu.longe = false
	eu.vel = Vector3.ZERO
	eu.t_estado = 0.0
	meu.carona = j
	cam.cortar()


## Desce pela porta do motorista. A prancha volta para a mão.
func sair_do_jipe() -> void:
	if jipe == null:
		return
	var j := jipe
	jipe = null
	j.modo = Jipe.PARADO
	j.acelera = 0.0; j.vira = 0.0
	meu.carona = null
	var q := j.porta()
	eu.por(Vector3(q.x, 0, q.z), Vector3(sin(j.rumo), 0, cos(j.rumo)), Surfista.TERRA)
	cam.cortar()


func _dirige(d: float) -> void:
	var t := eu.cmd.tela
	jipe.vira = -t.x
	jipe.acelera = t.y
	jipe.freio_mao = eu.cmd.subir
	jipe.passo(d)
	if jipe.pancada > _pancada + 0.05:
		cam.tremer(jipe.pancada)
		Controle.vibrar(jipe.pancada, jipe.pancada, 0.25)
		if som != null:
			som.em("impacto", jipe.pos, -8.0 + 8.0 * jipe.pancada, randf_range(0.7, 0.9), 6.0)
	_pancada = jipe.pancada
	eu.t_estado += d
	eu.pos = jipe.pos
	eu.vel = Vector3(jipe.vel.x, 0, jipe.vel.y)
	eu.frente = Vector3(sin(jipe.rumo), 0, cos(jipe.rumo))


func _jipe_perto() -> Jipe:
	if eu == null or mundo.cenario == null:
		return null
	for j in mundo.cenario.jipes:
		if j.modo == Jipe.PARADO and Vector2(j.pos.x - eu.pos.x, j.pos.z - eu.pos.z).length() < 3.0:
			return j
	return null


## O mesmo lugar, só que mais para fora se há onda para quebrar ali nos próximos segundos.
func _fora_da_quebra(p: Vector3) -> Vector3:
	for recuo in [0.0, 5.0, 10.0, 15.0, 20.0]:
		var q := p - Vector3(0, 0, recuo)
		var livre := true
		for o in mar.ondas:
			var cruza := mar.t + (q.z - o.zc) / mar.cb      # quando a crista passa por ele
			if cruza > mar.t - 1.5 and cruza < mar.t + 7.0 and cruza > mar.quando(o, q.x, -0.6):
				livre = false
		if livre:
			return q
	return p - Vector3(0, 0, 20.0)


func _leva(k: int) -> void:
	var a := atletas[k]
	if a == meu:
		sair_do_jipe()
	var f := func() -> void:
		a.s.carona(_lugar(k) if a != meu else _fora_da_quebra(_lugar(k)))
		if pilotos[k] != null:
			(pilotos[k] as Piloto).alvo = null
		if a.s.dano.quebrada or a.s.dano.solta:
			a.s.dano.reparar(int(a.s.prancha.get("n_quilhas", 3)))
		if cam.alvo == a:
			cam.cortar()
	if a == meu:
		hud.cortina(f)
	else:
		f.call()


func voltar_ao_pico() -> void:
	if meu_i >= 0 and eu.estado in [Surfista.REMANDO, Surfista.SENTADO, Surfista.NADANDO, Surfista.MERGULHO, Surfista.TERRA]:
		_volta.erase(meu_i)
		_leva(meu_i)


# ------------------------------------------------------------------ eventos

func _evento(i: int, n: String, d: Dictionary) -> void:
	var a := atletas[i]
	if i == meu_i and aula != null:
		aula.evento(n)
	match n:
		"em_pe":
			_t_onda[i] = mar.t - 2.6
		"fim":
			_guarda(i, false)
			if i != meu_i or (escola.traz() if escola != null else bool(Perfil.d.get("volta_auto", true))):
				_volta[i] = 2.6
		"caiu":
			a.leque.jato(a.s.pos + Vector3(0, 0.2, 0), 1.0)
			if cam.alvo == a:
				cam.tremer(clampf(float(d["forca"]) * 0.8, 0.2, 1.0))
			if i == meu_i:
				Controle.vibrar(0.5, clampf(float(d["forca"]), 0.3, 1.0), 0.45)
				_fala_do_dano(d.get("dano", {}))
			_guarda(i, true)
		"voltou":
			if i != meu_i or (escola.traz() if escola != null else bool(Perfil.d.get("volta_auto", true))):
				_volta[i] = 1.2 if i != meu_i else 0.5
		"largou":
			_volta.erase(i)
		"decola":
			if i == meu_i:
				grava.marcos.append({"t": mar.t, "nome": "aereo"})
		"tubo_entra":
			grava.marcos.append({"t": mar.t, "nome": "tubo"})
			if i == meu_i:
				Controle.vibrar(0.25, 0.0, 0.3)
		"aereo", "tubo_sai":
			if pilotos[i] != null and float(d.get("tempo", 0.0)) > 1.2:
				_comemora(i, 0.9)
		"mergulhou", "emergiu":
			a.leque.jato(a.s.pos, 0.6)
	if som != null:
		som.evento(i, n, d)


# ------------------------------------------------------------------ tubarão

func _poe_tubarao(pico: Dictionary) -> void:
	tubarao = Tubarao.new()
	mundo.add_child(tubarao)
	tubarao.alvo = eu
	tubarao.montar(mar, pico)
	tubarao.apareceu.connect(func() -> void:
		hud.avisar("Tubarão na água. Pare de remar ou saia numa onda")
		if bateria != null and bateria.ativa:
			bateria.parada = true
		_toca("sirene")
		_toca("tubarao"))
	tubarao.investiu.connect(func() -> void:
		hud.avisar("Ele vem vindo")
		_toca("tubarao")
		Controle.vibrar(0.6, 0.2, 0.8))
	tubarao.levou_soco.connect(func() -> void:
		hud.avisar("Soco no focinho. Ele foi embora")
		_toca("impacto")
		cam.tremer(0.6)
		Controle.vibrar(0.8, 1.0, 0.3)
		mar_calmo()
		pediu.emit("soco"))
	tubarao.foi_embora.connect(func() -> void:
		hud.avisar("O tubarão foi embora")
		mar_calmo())
	tubarao.mordeu.connect(_mordida)


func _toca(n: String) -> void:
	if som != null:
		som.toca(n)


## Mar liberado: a bateria volta a contar.
func mar_calmo() -> void:
	if bateria != null and bateria.parada:
		bateria.parada = false
		hud.legenda("Mar liberado. A bateria continua")


func _mordida() -> void:
	_socorro = true
	var perna := "perna_e" if rng.randf() < 0.5 else "perna_d"
	eu.dano.sofrer(perna, 0.45)
	eu.dano.sangrando = 1.0 if eu.dano.ligado else 0.0
	eu.cair("tubarao")
	if eu.dano.ligado:
		eu.dano.prancha = maxf(eu.dano.prancha - 0.5, 0.0)
	cam.tremer(1.0)
	Controle.vibrar(1.0, 1.0, 0.9)
	_toca("impacto")
	_toca("estala")
	hud.avisar("Mordida: %s" % Dano.NOME[perna])
	get_tree().create_timer(3.4).timeout.connect(func() -> void:
		if eu == null:
			return
		_volta.erase(meu_i)
		_socorro = false
		if bateria != null:
			_leva(meu_i)
		else:
			hud.cortina(func() -> void:
				var x := float(mar.lado) * -14.0
				_volta.erase(meu_i)
				eu.por(Vector3(x, 0, mar.praia_z(x) + 9.0), Vector3(0, 0, 1), Surfista.TERRA)
				cam.cortar())
		hud.legenda("O resgate tirou você da água. Trate o corte no quiosque" if bateria == null else "O resgate devolveu você ao pico")
		mar_calmo())


func _comemora(i: int, atraso := 0.0) -> void:
	var q := int((atletas[i].ficha.get("estilo", {}) as Dictionary).get("comemora", 1))
	if q > 0:
		get_tree().create_timer(atraso).timeout.connect(func() -> void:
			atletas[i].anima.comemora = q
			atletas[i].anima.t_come = 0.0)


func festejar(q: int) -> void:
	if meu != null:
		meu.anima.comemora = q
		meu.anima.t_come = 0.0


func _fala_do_dano(d: Dictionary) -> void:
	if d.is_empty():
		return
	if str(d.get("prancha", "")) != "":
		hud.avisar("Sua prancha %s" % d["prancha"] if not str(d["prancha"]).begins_with("a ") else "A cordinha arrebentou")
	elif d.get("corte", false):
		hud.avisar("Corte: %s. Cuidado com o sangue na água" % Dano.NOME[d["parte"]])
	elif str(d.get("parte", "")) != "":
		hud.avisar("Pancada: %s" % Dano.NOME[d["parte"]])


func _manobra(m: Dictionary) -> void:
	combo = combo + 1 if _t_combo > 0.0 else 1
	_t_combo = 5.0
	melhor_combo = maxi(melhor_combo, combo)
	if aula != null and not str(m["nome"]) in ["cavada", "drop no crítico"]:
		aula.fez("manobra")
	hud.manobra(m)
	if escola != null:
		escola.manobra(m)
	Controle.vibrar(0.15, clampf(float(m["valor"]) / 6.0, 0.1, 0.8), 0.16)
	if som != null:
		som.manobra(m)


## Fecha o recorte da onda para o replay e os melhores momentos.
func _guarda(i: int, queda: bool) -> void:
	if not _t_onda.has(i):
		return
	var t0: float = _t_onda[i]
	_t_onda.erase(i)
	var fim := 1.4 if not queda else 2.6
	get_tree().create_timer(fim).timeout.connect(func() -> void:
		var g := grava.recorte(t0, mar.t)
		if g.quadros.size() < 10:
			return
		var nota := 0.0
		var j: Juiz = bateria.gente[i]["juiz"] if bateria != null else (juiz if i == meu_i else null)
		if j != null:
			nota = j.nota_bruta(not queda)
		var r := {"g": g, "nota": nota, "i": i, "nome": str(atletas[i].ficha.get("nome", "")), "queda": queda}
		if i == meu_i:
			ultima = r
		if not demo:
			melhores.append(r)
			melhores.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["nota"] > y["nota"])
			if melhores.size() > 6:
				melhores.pop_back())
	if bateria == null and i == meu_i and juiz != null:
		var r2 := juiz.nota_final(not queda)
		hud.nota(r2, str(atletas[i].ficha.get("nome", "")), Tema.CORAL, true)
		r2["queda"] = queda
		r2["altura"] = juiz.altura
		onda_feita.emit(r2, true)
		if float(r2["nota"]) >= 7.5 and not queda:
			_comemora(i, 0.3)


func _nota(i: int, r: Dictionary) -> void:
	var p: Dictionary = bateria.gente[i]
	hud.nota(r, str(p["nome"]), Tema.CAMISAS[p["cor"]], i == meu_i)
	if i == meu_i:
		r["altura"] = (p["juiz"] as Juiz).altura
		onda_feita.emit(r, r["valeu"])
	if float(r["nota"]) >= 7.0 and not r["queda"]:
		_comemora(i, 0.3)
	if som != null:
		som.nota(i, r)


func _fim_bateria() -> void:
	hud.avisar("Fim da bateria")
	if som != null:
		som.toca("sirene")
	get_tree().create_timer(6.5).timeout.connect(func() -> void:
		terminou.emit({"bateria": bateria, "melhores": melhores, "meu": meu_i}))


# ------------------------------------------------------------------ dicas na tela

func dicas() -> Array:
	if eu == null:
		return []
	var s := eu
	if tubarao != null and tubarao.estado == Tubarao.INVESTE:
		return [["usa", "Soco no focinho", tubarao.dist < 5.2]]
	if jipe != null:
		if s.t_estado < 9.0:
			return [["cima", "Acelerar"], ["baixo", "Frear e ré"], ["levanta", "Freio de mão"], ["usa", "Descer"]]
		return [["usa", "Descer do jipe"]] if jipe.vel.length() < 0.5 else []
	match s.estado:
		Surfista.TERRA:
			var l := perto_de()
			if l != "":
				return [["usa", {"loja": "Entrar na surf shop", "quiosque": "Pedir no quiosque", "salva_vidas": "Perguntar do mar", "jipe": "Dirigir o jipe"}[l], true]]
			if s.na_mao and s.agua_y - mar.chao(s.pos.x, s.pos.z) > 0.25:
				return [["cima", "Entre no mar"]]
			if not s.na_mao and s.pode_montar():
				return [["senta", "Pegar a prancha"]]
			return [["tubo", "Correr"], ["senta", "Deixar a prancha"], ["festa", "Comemorar"]] if s.t_estado < 8.0 and s.na_mao else []
		Surfista.SENTADO when ctrl != null and ctrl.facil != null:
			if _adianta():
				return [["fura", "Mergulhar"]]
			if ctrl.facil.quer_onda:
				return []
			return [["levanta", "Pegar a próxima onda", true], ["fura", "Mergulhar"]] + ([["replay", "Replay"]] if not ultima.is_empty() else [])
		Surfista.SENTADO:
			return [["cima", "Remar"], ["replay", "Replay"]] if not ultima.is_empty() else [["cima", "Remar"], ["usa", "Acelerar o tempo"]]
		Surfista.REMANDO:
			if s.pegou():
				return [["levanta", "Fique em pé", true]]
			if ctrl != null and ctrl.facil != null:
				return [] if ctrl.facil.quer_onda else [["levanta", "Pegar a próxima onda", true], ["fura", "Mergulhar"]]
			for o in mar.ondas:
				var d := s.pos.z - o.zc
				if d > 0.0 and d < 9.0 and s.frente.z < 0.0 and mar.estado(o, s.pos.x).p > -0.4:
					return [["fura", "Furar a onda", true]]
				if d > 6.0 and d < 34.0 and o.serie and s.frente.z < 0.5:
					return [["esq", "Vire para a praia"], ["cima", "e reme"]]
			if s.pos.z > mar.z_pico + 24.0:
				return [["usa", "Voltar ao pico de jet-ski"]]
		Surfista.NADANDO:
			return [["fura", "Mergulhar"], ["usa", "Subir na prancha" if s.pode_montar() else "Voltar ao pico"]]
		Surfista.MERGULHO:
			if vida != null and vida.perto != "":
				return [["usa", vida.perto, true]]
			return [["cima", "Nadar para onde olha"], ["levanta", "Subir"], ["fura", "Descer"], ["tubo", "Rápido"]] if s.t_estado < 9.0 or s.folego < 0.35 else []
		Surfista.SURFANDO:
			if ctrl != null and ctrl.facil != null:
				return [["cima", "Subir"], ["baixo", "Descer"], ["levanta", "Manobra (segure: aéreo)"], ["tubo", "Tubo"]] if s.t_estado < 5.0 and int(Perfil.d.get("ondas", 0)) < 8 else []
			if s.t_estado < 3.0 and int(Perfil.d.get("ondas", 0)) < 6:
				return [["tubo", "Entubar"], ["levanta", "Saltar"]]
	return []


func _unhandled_input(e: InputEvent) -> void:
	Controle.observar(e)
	if ctrl != null:
		ctrl.mouse(e)
	if not rep.is_empty():
		if e.is_action_pressed("replay") or e.is_action_pressed("pausa") or e.is_action_pressed("fura"):
			parar_replay()
		elif e.is_action_pressed("camera"):
			rep["dir"] = false
			cam.diretor = false
			cam.proxima()
		elif Controle.apertou(e, "tubo"):
			rep["lento"] = not bool(rep.get("lento", false))
		return
	if demo or eu == null:
		return
	if e.is_action_pressed("pausa"):
		pediu.emit("pausa")
	elif e.is_action_pressed("camera"):
		cam.proxima()
		Perfil.d["camera"] = cam.modo
		hud.legenda("Câmera: %s" % Cinegrafista.NOMES[cam.modo])
	elif jipe != null:
		if e.is_action_pressed("usa"):
			if jipe.vel.length() < 3.0:
				sair_do_jipe()
			else:
				hud.legenda("Pare o jipe para descer")
		elif e.is_action_pressed("foto"):
			pediu.emit("foto")
	elif e.is_action_pressed("replay") and not ultima.is_empty() and eu.estado in [Surfista.SENTADO, Surfista.REMANDO, Surfista.NADANDO, Surfista.TERRA]:
		tocar_replay(ultima["g"], Callable(), int(ultima.get("i", -1)))
	elif e.is_action_pressed("festa"):
		festejar(1 + rng.randi() % 6)
	elif e.is_action_pressed("usa"):
		if tubarao != null and tubarao.estado == Tubarao.INVESTE:
			if not tubarao.soco():
				hud.legenda("Cedo demais. Espere ele chegar perto")
		elif eu.estado == Surfista.MERGULHO and vida != null and vida.perto != "":
			vida.pegar()
		elif eu.estado == Surfista.NADANDO and eu.pode_montar():
			eu.montar_de_novo()
			cam.cortar()
		elif eu.estado == Surfista.SENTADO:
			_acel = true
		elif eu.estado in [Surfista.REMANDO, Surfista.NADANDO] and (eu.longe or absf(eu.pos.z - _lugar(0).z) > 14.0):
			voltar_ao_pico()
		else:
			pediu.emit("usa")
	elif e.is_action_pressed("senta") and eu.estado == Surfista.TERRA:
		eu.soltar_na_areia()
	elif e.is_action_released("usa"):
		_acel = false
	elif e.is_action_pressed("foto"):
		pediu.emit("foto")


# ------------------------------------------------------------------ replay

## `quem` = surfista da onda gravada (-1 mantém o que a câmera já seguia).
func tocar_replay(g: Gravador, ao_fim := Callable(), quem := -1) -> void:
	if g.quadros.size() < 4 or not rep.is_empty():
		return
	Engine.time_scale = 1.0
	var antes := Gravador.Quadro.new()
	antes.t = mar.t
	antes.ondas = mar.ondas.duplicate()
	for a in atletas:
		antes.gente.append(Gravador.fotografa(a))
	rep = {"g": g, "t": g.quadros[0].t, "antes": antes, "modo": cam.modo, "fim": ao_fim, "alvo": cam.alvo, "dir": true, "lento": false}
	if quem >= 0 and quem < atletas.size():
		cam.alvo = atletas[quem]
	cam.diretor = true
	cam.cortar(Cinegrafista.CANAL)
	hud.replay = true


func _replay(d: float, real: float) -> void:
	var g: Gravador = rep["g"]
	var v := 1.0
	for m: Dictionary in g.marcos:
		var q := float(rep["t"]) - float(m["t"])
		if q > -0.15 and q < 1.0:
			v = 0.30
	if rep["lento"]:
		v = 0.25
	Engine.time_scale = lerpf(Engine.time_scale, v, 1.0 - exp(-real * 8.0))
	hud.replay_lento = Engine.time_scale < 0.7
	rep["t"] += d
	mar.foco = cam.alvo.s.pos
	g.ir(rep["t"], d, mar, atletas)
	cam.passo(real)
	_ar(d)
	if som != null:
		som.passo(d)
	if float(rep["t"]) >= g.quadros[g.quadros.size() - 1].t - 0.05:
		parar_replay()


func parar_replay() -> void:
	if rep.is_empty():
		return
	var a: Gravador.Quadro = rep["antes"]
	var fim: Callable = rep["fim"]
	mar.ir_para(a.t, a.ondas)
	for i in atletas.size():
		Gravador.aplica(atletas[i], a.gente[i], a.gente[i], 0.0, 0.001, mar)
	cam.alvo = rep["alvo"]
	cam.diretor = demo
	cam.cortar(rep["modo"])
	rep = {}
	Engine.time_scale = 1.0
	hud.replay = false
	if fim.is_valid():
		fim.call()


func pausar(p: bool) -> void:
	_pausado = p
	get_tree().paused = false
	Engine.time_scale = 1.0
	for e in mundo.spray.emis:
		e.speed_scale = 0.0 if p else 1.0
	hud.visible = not p           # placar, avisos e dicas não disputam lugar com o menu por cima


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Lugar da ilha ao alcance da mão (loja, quiosque, salva-vidas), ou "".
func perto_de() -> String:
	if eu == null or eu.estado != Surfista.TERRA or mundo.cenario == null or jipe != null:
		return ""
	if _jipe_perto() != null:
		return "jipe"
	for k: String in mundo.cenario.lugares:
		var p: Vector3 = mundo.cenario.lugares[k]
		if Vector2(p.x - eu.pos.x, p.z - eu.pos.z).length() < 4.2:
			return k
	return ""
