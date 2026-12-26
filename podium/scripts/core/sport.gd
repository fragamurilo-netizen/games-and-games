class_name Sport
extends Node3D
## Base de todas as provas. Fluxo: load_all() monta o cenário e os atletas, depois step(dt) roda
## apresentação, disputa e resultado. O jogo ouve `finished` com a classificação.
##
## Cada esporte escreve: _casting() (uniformes), _setup() (cenário e lugar dos atletas), _play()
## (começo da disputa), _tick(dt), _hud(h), _bot(dt) (joga sozinho nos testes).

signal finished(results: Array)
## Contato ou esforço que se vê: chute, batida, largada, queda. Animação, som, areia e transmissão escutam aqui.
## i = índice em people, nome = o que foi, forca = 0 a 1, ponto = onde no mundo. Emita com gesto_em().
signal gesto(i: int, nome: String, forca: float, ponto: Vector3)

# Parciais acumuladas nos pontos de controle. A revanche só lê a tentativa anterior.
var attempt_splits := PackedFloat32Array()
var previous_splits := PackedFloat32Array()
var ev: Dictionary = {}            # prova (data/esportes.json)
var people: Array = []             # atletas; people[me] é o do jogador
var me := 0
var game_plan := 0.0               # -1 e +1 são as duas escolhas de técnica da prova, 0 preserva a regulagem original
var dif := 1                       # 0 fácil, 1 normal, 2 difícil
var rng := RandomNumberGenerator.new()
var cam: TvCam
var rain := 0.0
const Padding = preload("res://scripts/venue/mat_contact.gd")
var cushion: Padding
var _soaked := -1.0
var crowd_event := Vector4(0, -1, 0, 0)
var hud: Hud
var ath: Array[Athlete] = []
var phase := "intro"               # intro, play, fim
var t := 0.0                       # tempo desde o começo da disputa
var pt := 0.0                      # tempo na fase
var results: Array = []            # [{p, valor, txt}] do melhor para o pior
var hype := 0.25
var hype_base := 0.25
var intro_len := 6.0
var slow := 1.0                    # câmera lenta
var portrait := Portrait.new()
var report := EventReport.new()
var arte := Grafismo.new()         # cartões da transmissão durante a disputa
var cine: Diretor                  # abertura, replays e plano do vencedor (scripts/cine/diretor.gd)
var _done_sent := false
var _timers: Array = []
var _shk := 0.0
var _fid := false
var _dq_manual := false
var clima := {}                    # o dia da prova (Clima.hoje): temp, umid, vento, chuva, sol, alt, coberto
var etapa := {}                    # fase do torneio em disputa (Torneio.etapa); vazio no formato rápido
var decisivo := 0.0                # 0 a 1, posto pelo esporte: match point, última tentativa, últimos metros
var _fad := PackedFloat32Array()   # cansaço de cada um nesta prova
const TELE := {"race_track": 3.0, "fight": 1.25, "swim": 1.5, "sail": 1.25, "surf": 1.35, "skate": 1.35, "dirt": 1.4, "shooting": 1.0, "golf": 1.4}
const TRIPOD := ["race_track"]
var destaque := 0                      # atleta em destaque na apresentação (índice em people): a ficha na tela é a dele
var destaque_cam := false              # o jogador passou pelos atletas: a câmera vai até quem está em destaque


func setup(p_ev: Dictionary, p_people: Array, p_hud: Hud, sd := 0) -> void:
	if draw_anim:
		RenderingServer.global_shader_parameter_set("crowd_event", crowd_event)
	ev = p_ev
	people = p_people
	hud = p_hud
	if sd == 0:
		rng.randomize()
	else:
		rng.seed = sd
	clima = Clima.prova(ev, int(rng.seed))
	rain = FieldWeather.intensity(ev, rng.seed)
	_fad.resize(people.size())
	if draw_anim:
		RenderingServer.global_shader_parameter_set("stadium_rain", rain)
	for i in people.size():
		if people[i].get("eu", false):
			me = i
	cam = TvCam.new()
	add_child(cam)
	cam.make_current()
	cam.follow = _chase
	cam.eyes = _eyes
	cine = Diretor.new(self)
	add_child(cine)


## Uniforme de cada atleta: [[pessoa, tipo, fora?], ...]. Padrão: um corpo por pessoa.
func _casting() -> Array:
	var out: Array = []
	for p: Dictionary in people:
		out.append([p, str(ev.get("kit", "atletismo"))])
	return out


func specs() -> Array:
	var out: Array = []
	for c: Array in _casting():
		out.append(Cast.spec_of(c[0], Kits.make(c[1], c[0], c.size() > 2 and c[2])[0]))
	return out


## Monta tudo na cena (corpos já prontos em Cast).
func build() -> void:
	for c: Array in _casting():
		var a := Cast.make(c[0], c[1], c.size() > 2 and c[2])
		add_child(a)
		ath.append(a)
	_setup()
	# câmeras de transmissão: mais longe e com lente longa; nas corridas de pista, de pontos fixos com corte
	var sc := str(ev.get("script", ""))
	cam.tele = float(TELE.get(sc, 1.5))
	cam.tripod = sc in TRIPOD
	cam.live = false
	_intro_cam(0.0)
	cam.cut(cam.pos, cam.at, cam.zoom)


## Quem a câmera "No atleta" segue: [posição, giro, distância, altura].
func _chase() -> Array:
	if ath.is_empty() or phase == "intro":
		return []
	var a := A()
	return [a.global_position, a.global_rotation.y, 4.2, 2.3]


## A câmera de mira e as transições da direção têm prioridade.
func _eyes() -> Array:
	if phase != "play" or ath.is_empty() or me < 0 or me >= ath.size():
		return []
	var f := _chase()
	if f.size() != 4:
		return []
	var a := A()
	if not is_instance_valid(a) or not a.is_visible_in_tree():
		return []
	return [a, f[1], -0.20 if ev.get("script") in ["skate","dirt","race_pace"] else -0.095]


func _after_pose(_dt: float) -> void:
	pass


## Folga extra nas janelas de tempo (opção de acessibilidade).
static func ease_k() -> float:
	return [1.0, 1.35, 1.75][clampi(int(Save.opt("janela")), 0, 2)]


func P(i := -1) -> Dictionary:
	return people[me if i < 0 else i]


func A(i := -1) -> Athlete:
	return ath[me if i < 0 else i]


# ------------------------------------------------------------------ a escrever em cada esporte

func _setup() -> void:
	pass


func _play() -> void:
	pass


func _tick(_dt: float) -> void:
	pass


func interval_active() -> bool:
	return false


func _hud(_h: Hud) -> void:
	pass


func _bot(_dt: float) -> void:
	pass


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-14, -6, u), lerpf(6, 3, u), 14), Vector3(0, 1, 0), 45, 3.0)


## Linhas de explicação da prova, com teclas entre chaves.
func help() -> Array:
	return ev.get("ajuda", [])


# ------------------------------------------------------------------ laço

func _exit_tree() -> void:
	if rain > 0.0 and draw_anim:
		RenderingServer.global_shader_parameter_set("stadium_rain", 0.0)


func _weather() -> void:
	if rain <= 0.0:
		return
	Sfx.loop("chuva_campo", rain * 0.68, 0.93 + 0.1 * rain)
	var water := rain * (0.30 + 0.69 * (1.0 - exp(-(t+pt)*0.047)))
	if not draw_anim or water - _soaked < 0.015:
		return
	_soaked = water
	for a in ath:
		if is_instance_valid(a) and not a.body.is_empty():
			a.set_wetness(water)


func step(dt: float) -> void:
	_weather()
	if cine.hold(dt):
		return
	dt *= slow
	pt += dt
	if Ctl.hit("cam") and not cam.locked:
		TvCam.mode = (TvCam.mode + 1) % TvCam.MODES.size()
		Save.d["opcoes"]["cam"] = TvCam.mode
		Save.write()
		hud.pop("CÂMERA: " + str(TvCam.MODES[TvCam.mode]).to_upper(), Hud.WHITE)
	if phase == "intro":
		if not _fid and pt > 0.05:
			# quem espera em pé não fica parado igual estátua: cada um tem o seu jeito
			_fid = true
			for a in ath:
				if a.mode == 0 and Athlete.STAND.has(a.clip) and not a.reacting():
					a.fidget()
		var dsp := int(Ctl.hit("right")) - int(Ctl.hit("left"))
		if dsp != 0 and people.size() > 1 and not Ctl.bot_on:
			destaque = wrapi(destaque + dsp, 0, people.size())
			destaque_cam = true
			_dq_manual = true
			Sfx.play("ui_move")
		elif not _dq_manual and not Ctl.bot_on and people.size() > 1 and pt > intro_len + 0.6:
			# como na TV: depois da vista geral, a apresentação passa por cada atleta
			destaque = int((pt - intro_len - 0.6) / 3.6) % people.size()
			destaque_cam = true
		var close := destaque_cam or (pt > 1.60 and not Ctl.bot_on)
		var sa := portrait.athlete(self, destaque) if close else null
		if sa != null:
			portrait.present(self, cam, sa, pt, dt, true)
		else:
			var leaving := portrait.subject != null
			portrait.stop()
			_intro_cam(0.35 if Hud.calm else clampf(pt / intro_len, 0, 1))
			if leaving:
				cam.cut(cam.pos, cam.at, cam.zoom)
		if (pt > 0.4 and (Ctl.hit("a") or Ctl.hit("ok"))) or (Ctl.bot_on and pt > 0.5):
			start_play()
	elif phase == "play" and interval_active():
		# O relógio da transmissão continua. As jogadas agendadas esperam o retorno.
		_tick(dt)
	elif phase == "play":
		t += dt
		if Ctl.bot_on:
			_bot(dt)
		for i in range(_timers.size() - 1, -1, -1):
			_timers[i][0] -= dt
			if _timers[i][0] <= 0.0:
				var f: Callable = _timers[i][1]
				_timers.remove_at(i)
				f.call()
		_tick(dt)
		report.sample(self)
		if draw_anim:
			arte.step(self, dt)
	elif phase == "fim":
		_after(dt)
	hype = move_toward(hype, hype_base, dt * 0.16)
	if draw_anim and crowd_event.y >= 0.0:
		crowd_event.y += dt
		if crowd_event.y > 3.0:
			crowd_event = Vector4(0, -1, 0, 0)
		RenderingServer.global_shader_parameter_set("crowd_event", crowd_event)
	Stage.hype(clampf(hype, 0, 1))
	Sfx.crowd(0.35 + 0.65 * clampf(hype, 0, 1))
	Sfx.prova(self, dt)
	# toda pancada que treme a câmera também treme o controle
	if cam.shake > _shk + 0.02:
		Ctl.rumble(cam.shake * 0.8, minf(cam.shake * 1.8, 1.0), 0.12 + cam.shake * 0.35)
	_shk = cam.shake
	if ev.get("script") in ["team", "basket"]:
		cam.broadcast(self, dt)
	if TvCam.mode != TvCam.FIRST or not visible_anim():
		cam.step(dt)
	if not visible_anim():
		return
	for a in ath:
		a.set_process(false)
		if a.visible:
			a.tick(dt)
	_after_pose(dt)
	if cushion != null:
		cushion.step(ath,dt)
	if TvCam.mode == TvCam.FIRST:
		cam.step(dt)
	cine.record(dt)


## A transmissão está cobrindo o placar?
func no_ar() -> bool:
	return cine.no_ar()


static var draw_anim := true
static func visible_anim() -> bool:
	return draw_anim


func start_play() -> void:
	portrait.stop()
	phase = "play"
	pt = 0.0
	t = 0.0
	destaque_cam = false
	cam.live = true
	for a in ath:
		a.emote_stop()
	Ctl.poll()
	_play()


## Anota o instante de um lance no teste (RASTRO=1), para escolher as fotos.
func note(m: String) -> void:
	if OS.has_environment("RASTRO"):
		print("  t=%.2f %s" % [t, m])


func after(sec: float, f: Callable) -> void:
	_timers.append([sec, f])


func crowd_reaction(point: Vector3, strength: float) -> void:
	if not draw_anim or (crowd_event.y < 0.46 and crowd_event.w > strength):
		return
	crowd_event = Vector4(point.x, 0, point.z, clampf(strength, 0, 1))


func cheer(v := 0.8) -> void:
	if v >= 0.50 and cam != null:
		crowd_reaction(cam.at, v)
	if v >= 1.0:
		Ctl.rumble(0.5, 0.35, 0.45)
	hype = maxf(hype, v)
	Sfx.cheer(v)
	cine.moment(v)


## Índice de uma pessoa em people, pela identidade. Não use people.find(p): ele compara os dicionários campo a
## campo, e na campanha as pessoas guardam resultados que apontam de volta para elas (a comparação não termina).
func index_of(p: Dictionary) -> int:
	for i in people.size():
		if is_same(people[i], p):
			return i
	return -1


## Encerra a disputa. rows do melhor para o pior: {p, valor, txt}.
func finish(rows: Array, wait := 2.5) -> void:
	if phase == "fim":
		return
	results = rows
	phase = "fim"
	pt = 0.0
	slow = 1.0
	set_meta("espera", wait)
	# nas provas individuais, quem está em pé ou andando reage ao próprio resultado
	if ath.size() == people.size():
		for k in rows.size():
			var i := index_of(rows[k]["p"])
			# no caiaque cross quem é eliminado sai da cena junto com o barco: atleta que já não existe não reage
			if i >= 0 and is_instance_valid(ath[i]) and not ath[i].reacting() and ath[i].can_react():
				ath[i].celebrate(k + 1, rows.size(), effort())


## Atleta que representa people[i] na cena (o primeiro da equipe, nas provas de time e nos revezamentos).
func athlete_of(i: int) -> Athlete:
	if ath.is_empty() or i < 0 or i >= people.size():
		return null
	if ath.size() == people.size():
		return ath[i]
	if ath.size() % people.size() == 0:
		return ath[i * (ath.size() / people.size())]
	return null


## Cansaço que a prova deixa (0 tiro curto .. 1 prova de fundo): dita a respiração e as reações do fim.
func effort() -> float:
	return float({"fundo": 0.95, "nado": 0.7, "luta": 0.7, "equipe": 0.6, "forca": 0.5, "veloz": 0.45}.get(str(ev.get("corpo", "")), 0.4))


func _after(_dt: float) -> void:
	if not _done_sent and pt > float(get_meta("espera", 2.5)) and not cine.closing():
		_done_sent = true
		finished.emit(results)


## Ordena linhas por valor. low = menor vence.
static func rank(rows: Array, low := false) -> Array:
	var r := rows.duplicate()
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["valor"]) < float(b["valor"]) if low else float(a["valor"]) > float(b["valor"]))
	return r


static func fmt_time(s: float, dec := 2) -> String:
	if s < 60.0:
		return (("%." + str(dec) + "f") % s).replace(".", ",")
	var m := int(s / 60.0)
	if m >= 60:
		return "%d:%02d:%02d" % [m / 60, m % 60, int(s) % 60]
	return (("%d:%0" + str(3 + dec) + "." + str(dec) + "f") % [m, s - m * 60.0]).replace(".", ",") if dec > 0 else "%d:%02d" % [m, int(s) % 60]


static func num(v: float, dec := 2) -> String:
	return (("%." + str(dec) + "f") % v).replace(".", ",")


## Força de um rival nesta prova (0..1), já com a dificuldade.
func power(i: int) -> float:
	return clampf(float(people[i]["forca"]) + [-0.12, 0.0, 0.1][dif], 0.15, 1.1)


## Valor pela dificuldade (fácil, normal, difícil).
func byd(a: float, b: float, c: float) -> float:
	return a if dif == 0 else (b if dif == 1 else c)


# ------------------------------------------------------------------ atributos, cansaço e decisão (ver CONTRATOS.md)

## Domínio de um atributo da modalidade por people[i], 0 a 1, já com o dia, o cansaço desta prova e a dificuldade (só nos rivais).
func dom(i: int, k: String) -> float:
	var x := Atributos.v(people[i], k)
	if i != me:
		x += [-0.12, 0.0, 0.1][dif]
	if Atributos.grupo(k) in ["F", "T"]:
		x -= 0.16 * fadiga(i)
	return clampf(x, 0.05, 1.1)


## O mesmo em volta de 1: dom_k(i, "saque", 0.05) vai de 0,95 a 1,05. A média do elenco não muda.
func dom_k(i: int, k: String, faixa := 0.06) -> float:
	return Atributos.k(people[i], k, faixa)


## Cansaço de people[i] nesta prova, somado ao que ele trouxe das fases anteriores (0 inteiro, 1 esgotado).
func fadiga(i: int) -> float:
	var c: Dictionary = people[i].get("cond", {})
	return clampf((_fad[i] if i < _fad.size() else 0.0) + float(c.get("fadiga", 0.0)), 0.0, 1.0)


## Gasta (ou devolve, com valor negativo) fôlego. dur 0 a 1: o quanto a prova é longa, para o calor pesar.
func gasta(i: int, quanto: float, dur := 0.5) -> void:
	if i >= _fad.size():
		_fad.resize(i + 1)
	if quanto > 0.0:
		quanto *= Clima.cansa(dur, dom(i, "calor") if (people[i].get("atr", {}) as Dictionary).has("calor") else 0.6)
	_fad[i] = clampf(_fad[i] + quanto, 0.0, 1.0)


## Pressão sobre people[i], 0 a 1: fase, momento decisivo e torcida contra. A experiência e a frieza seguram.
func pressao(i: int) -> float:
	var c: Dictionary = people[i].get("cond", {})
	var fase := float(etapa.get("peso", 0.6))
	return clampf(fase * (0.35 + 0.65 * decisivo) * (1.15 - 0.45 * float(c.get("experiencia", 0.5))), 0.0, 1.0)


## Multiplicador da execução sob pressão (0,88 a 1,03). Quem é frio perde pouco; quem gosta do palco até cresce.
func nervo(i: int) -> float:
	var f := dom(i, "frieza")
	return clampf(1.0 - pressao(i) * lerpf(0.14, -0.03, clampf(f, 0.0, 1.0)), 0.86, 1.04)


## Tudo que a IA de people[i] precisa pesar, num dicionário só. contexto: o que só o esporte sabe, por exemplo
## {"placar": 1.0 ganhando .. -1.0 perdendo, "resta": 1.0 começo .. 0.0 fim, "aperto": 0..1, "piso": "saibro"}.
func decide(i: int, contexto := {}) -> Dictionary:
	var e := Atributos.estilo(people[i])
	var c: Dictionary = people[i].get("cond", {})
	var placar := clampf(float(contexto.get("placar", 0.0)), -1.0, 1.0)
	var resta := clampf(float(contexto.get("resta", 1.0)), 0.0, 1.0)
	var urgente := (1.0 - resta) * maxf(0.0, -placar)              # perdendo e com pouco tempo: arrisca
	var segura := (1.0 - resta) * maxf(0.0, placar) * (0.4 + 0.6 * float(e["fecha"]))
	var pr := pressao(i)
	return {
		"agr": clampf(float(e["agr"]) + 0.45 * urgente - 0.40 * segura - 0.25 * fadiga(i), 0.0, 1.0),
		"risco": clampf(float(e["risco"]) + 0.50 * urgente - 0.45 * segura + 0.12 * (float(c.get("confianca", 0.55)) - 0.55), 0.0, 1.0),
		"ritmo": clampf(float(e["ritmo"]) - 0.35 * fadiga(i) - 0.10 * (Clima.cansa(1.0) - 1.0), 0.0, 1.0),
		"ler": clampf(0.45 * float(e["ler"]) + 0.55 * dom(i, "leitura") + 0.10 * (float(c.get("experiencia", 0.5)) - 0.5), 0.0, 1.0),
		"var": clampf(float(e["var"]) * (1.0 + 0.5 * pr) * (1.0 + 0.4 * fadiga(i)), 0.0, 1.2),
		"fecha": clampf(float(e["fecha"]) + 0.3 * segura - 0.3 * urgente, 0.0, 1.0),
		"nervo": nervo(i), "pressao": pr, "fadiga": fadiga(i), "placar": placar, "resta": resta, "aperto": float(contexto.get("aperto", 0.0)),
		"pega": Clima.pega(str(contexto["piso"])) if contexto.has("piso") else 1.0, "vento": float(clima.get("vento", 0.0)), "chuva": float(clima.get("chuva", 0.0)),
	}


## Vale a pena tentar? certo = chance de dar certo (0 a 1); ganho e custo na mesma moeda (pontos, metros). d = decide(i).
## Devolve de -1 a 1; acima de 0, tenta. O risco do atleta decide quanto ele aceita apostar contra a conta.
static func vale(d: Dictionary, certo: float, ganho: float, custo: float) -> float:
	var conta := certo * ganho - (1.0 - certo) * custo
	return clampf(conta / maxf(ganho + custo, 0.001) + 0.55 * (float(d["risco"]) - 0.48), -1.0, 1.0)


## Avisa um contato ou esforço que se vê (animação, areia, som e transmissão escutam). Só com imagem.
func gesto_em(i: int, nome: String, forca := 0.6, ponto := Vector3.INF) -> void:
	if not draw_anim:
		return
	if ponto == Vector3.INF:
		var a := athlete_of(i)
		ponto = a.global_position if a != null and a.is_inside_tree() else Vector3.ZERO
	gesto.emit(i, nome, clampf(forca, 0.0, 1.0), ponto)
