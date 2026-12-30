extends Node
## O jogo: estados, navegação, campanha dos Jogos Mundiais, provas e cerimônia do pódio.
## O desenho das telas fica em scripts/ui (TelasInicio, TelasJogos, TelasProvas) e o cenário dos menus em Studio.

const DAYS := 12
enum Format { STANDARD, TRAINING, ELITE, SERIES, LOCAL }
var series := preload("res://scripts/core/rivalry.gd").new()
const FORMATS := ["Competição", "Treino", "Elite", "Rivalidade", "Duelo local"]
var local_match := preload("res://scripts/core/local_match.gd").new()
var online := preload("res://scripts/ui/online_room.gd").new()
var committee := preload("res://scripts/ui/committee_room.gd").new()
var _open_committee := false
var book := preload("res://scripts/ui/athlete_book.gd").new()
const LocalBoard := preload("res://scripts/ui/local_board.gd")
var format := Format.STANDARD
var lesson := -1                   # só no treino, o guia congela a prova no ponto da dúvida
var new_gold := false
var _last_plan := 0.0
var plan_bests := {}              # só nesta série de revanches
var _mixed_plan := false

var editor := AthleteEditor.new()
var hud: Hud
var sport: Sport
var ev: Dictionary = {}
var base_ev: Dictionary = {}       # a prova como está no programa, sem a fase do momento
var _rola := 0                     # primeira linha visível nas grades longas
var route: Percurso                # o caminho até a final; nulo na final direta e nos confrontos
var people: Array = []
var state := "titulo"
var sel := 0
var sel2 := 0
var scroll := 0
var t := 0.0
var back: Node3D                   # cenário do fundo: Studio nos menus, estádio na cerimônia
var back_cam: TvCam
var back_ath: Array = []
var job := -1
var results: Array = []
var mode := "livre"                # livre ou jogos
var paused := false
var show_group := false
var show_matchup := false
var vida_saldo := {}               # o que a última prova valeu para a carreira
var show_career := false          # terceira página do cartão: a carreira do atleta em destaque
const Scouting := preload("res://scripts/ui/scouting.gd")
var grade: ColorRect
var _grade_profile := -1
var _grade_calm := false
var filt: ColorRect
var _said := ""
var _pod_shot := -1
var _regras := false              # a lista de provas mostra o regulamento no lugar dos controles
var show_fps := false              # F3
var psel := 0
var show_time := false            # escalação aberta na pausa
var partida := TelasPartida.new() # montagem da prova livre
var flash_rec := false
var attempt := 1
var report_page := -1
var report_sheet := 0
var interview := preload("res://scripts/ui/athlete_interview.gd").new()
var previous := ""
var _reference := PackedFloat32Array()
var _draw_seed := 0
var _sport_seed := 0
var _country := ""
var fade := 0.0
var _next: Callable
var _mouse := Vector2.ZERO
var _clicked := false
var _wheel := 0
var _hover := ""
var _lift: Array = []              # bandeiras subindo na cerimônia
var filter := "Todos"
var pcol := 1                      # coluna da tela de controles: 0 teclado, 1 controle
var ctab := 0                      # aba da carreira: medalhas, recordes, campanhas
var in_pause := false              # opções abertas no meio de uma prova
var notice := ""                   # aviso de controle ligado ou desligado
var notice_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(Sfx.new())
	add_child(Gfx.new())
	Save.read()
	Save.conhece_placa()
	grade = Gfx.broadcast_grade()
	grade.visible = false
	add_child(grade)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.sport = self
	layer.add_child(hud)
	AthleteBody.warm_up()
	Clips.load_all()
	_backdrop()
	var fl := CanvasLayer.new()
	fl.layer = 10
	add_child(fl)
	filt = ColorRect.new()
	filt.set_anchors_preset(Control.PRESET_FULL_RECT)
	filt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = load("res://assets/shaders/daltonismo.gdshader")
	filt.material = fm
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	filt.add_child(copy)
	copy.show_behind_parent = true
	fl.add_child(filt)
	_access()
	_menu_sound()
	Ctl.carrega_mapas()
	Input.joy_connection_changed.connect(_joy)
	if not Input.get_connected_joypads().is_empty():
		# controle já ligado ao abrir: os textos saem com os botões dele até alguém tocar no teclado ou no mouse
		Ctl.ligou(Input.get_connected_joypads()[0])


## Filtro de cores e tamanho da interface, conforme as opções de acessibilidade.
func _access() -> void:
	filt.visible = int(Save.opt("cores")) > 0
	(filt.material as ShaderMaterial).set_shader_parameter("tipo", int(Save.opt("cores")))


## Controle ligado ou desligado no meio do jogo: avisa e pausa a prova se era o que estava em uso.
func _joy(d: int, on: bool) -> void:
	notice = "Controle ligado: " + Input.get_joy_name(d) if on else "Controle desligado"
	notice_t = 3.5
	if on:
		if not Ctl.pad or not Ctl.dev in Input.get_connected_joypads():
			Ctl.ligou(d)
	elif d == Ctl.dev:
		Ctl.release()
		var l := Input.get_connected_joypads()
		if not l.is_empty():
			Ctl.dev = l[0]
		if Ctl.pad and state == "prova" and sport != null and not paused:
			lesson = -1
			show_group = false
			paused = true
			psel = 0


func _input(e: InputEvent) -> void:
	if state == "atlas" and book.sheet.keyboard.key_input(e):
		return
	if state == "rede" and online.editing >= 0:
		var field := online.editing
		if online.key_input(e):
			if online.editing < 0:
				sel = field + 1
			return
	if state == "atletas" and editor.key_input(e):
		return
	Ctl.feed(e)
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_F3:
		show_fps = not show_fps
		Gfx.show_monitor(show_fps, get_viewport())
	if e is InputEventMouseMotion:
		_mouse = _to_hud((e as InputEventMouseMotion).position)
	elif e is InputEventMouseButton and e.is_pressed():
		var b := (e as InputEventMouseButton).button_index
		_mouse = _to_hud((e as InputEventMouseButton).position)
		if b == MOUSE_BUTTON_LEFT:
			_clicked = true
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel += 1
		elif b == MOUSE_BUTTON_WHEEL_UP:
			_wheel -= 1


func _to_hud(p: Vector2) -> Vector2:
	return p


# ------------------------------------------------------------------ campanha

func games() -> Dictionary:
	return Save.d["jogos"]


func day_events(day: int) -> Array:
	var out: Array = []
	for i in DB.sports.size():
		if DB.sports[i].get("script") != "winter" and _day_of(i) == day:
			out.append(DB.sports[i])
	return out


static func _day_of(i: int) -> int:
	# espalha cada esporte por vários dias
	return (i * 7 + i / 12) % DAYS


func new_games(cod: String) -> void:
	Save.d["jogos"] = {"pais": cod, "sd": randi() % 100000 + 1, "dia": 0, "res": {}}
	Save.write()


func medals() -> Array:
	var m := {}
	for id: String in games().get("res", {}):
		var r: Array = games()["res"][id]["podio"]
		for k in r.size():
			if not m.has(r[k]):
				m[r[k]] = [0, 0, 0]
			m[r[k]][mini(k, 2)] += 1
	var rows: Array = []
	for c: String in m:
		rows.append([c, m[c][0], m[c][1], m[c][2]])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		if a[1] != b[1]: return a[1] > b[1]
		if a[2] != b[2]: return a[2] > b[2]
		if a[3] != b[3]: return a[3] > b[3]
		return a[0] < b[0])
	return rows


func store(e: Dictionary, rows: Array, played: bool) -> void:
	var pod: Array = []
	var pos := 0
	# judô, luta, taekwondo e boxe entregam dois bronzes
	var medalhas := 4 if int(Regulamento.torneio(e).get("bronzes", 1)) == 2 else 3
	for i in rows.size():
		if i < medalhas:
			pod.append(rows[i]["p"]["pais"])
		if rows[i]["p"]["eu"]:
			pos = i + 1
	games()["res"][e["id"]] = {"podio": pod, "pos": pos, "jogou": played}


func end_day() -> void:
	for e: Dictionary in day_events(int(games()["dia"])):
		if not games()["res"].has(e["id"]):
			store(e, Roster.simulate(Roster.Committee.scheduled(games(),e), int(games()["sd"]), games()["pais"]), false)
	games()["dia"] = int(games()["dia"]) + 1
	Save.write()


# ------------------------------------------------------------------ cenário de fundo

var _scene := 0                     # troca a cada cenário: o que terminar de montar tarde demais é descartado


func _clear_scene() -> void:
	interview.close()
	for n: Node in [back, sport]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	back = null
	sport = null
	back_ath = []
	_lift = []
	_scene += 1
	Sfx.stop_loops()
	Engine.time_scale = 1.0


func _backdrop() -> void:
	_clear_scene()
	Sport.draw_anim = true
	var st := Studio.new()
	back = st
	add_child(st)
	back_cam = st.cam
	st.cast_trio(str(games().get("pais", "BRA")))


## O que o estúdio mostra em cada tela: quem está em cena, a cor da luz e o enquadramento.
func _studio(st: Studio, dt: float) -> void:
	st.lit = 0.0 if state == "titulo" and t < 2.2 else (0.35 if state == "titulo" else 1.0)
	st.editing = state == "atletas" or (state == "atlas" and book.sheet.active)
	st.tint = Brand.GOLD
	var sway := 0.0 if Hud.calm else 1.0
	var o := Vector3(sin(t * 0.21) * 0.16, sin(t * 0.17) * 0.05, 0) * sway
	var wide := clampf(hud.W / maxf(1.0, hud.H) / 1.778, 0.72, 1.35)      # em tela estreita, o atleta chega mais perto do menu
	var view := [Vector3(-0.5, 1.15, 6.9) + o, Vector3(-1.62 * wide, 1.20, 0), 33.0]
	var hero := [Vector3(-0.6, 1.25, 5.3) + o, Vector3(-0.30 * wide, 1.00, 0), 29.0]
	match state:
		"atletas":
			view = editor.preview(st, hud, dt)
		"comite":
			view = committee.preview(st,hud)
		"atlas":
			book.preview(st)
			if book.sheet.active:
				view = book.sheet.framing(st,hud,sel)
			else:
				var h := st.hero.height() if st.hero != null else 1.78
				var portrait: bool = book.pose == 1
				var half_body: bool = book.pose in [2,3]
				var span := h * (0.39 if portrait else (0.78 if half_body else 1.48))
				var y := h * (0.865 if portrait else (0.715 if half_body else 0.565))
				var focus := -0.366 * span * hud.W / maxf(1.0,hud.H)
				var distance := 2.7 if portrait else 5.4
				view = [Vector3(focus-0.13,y+(0.21 if portrait else (0.38 if half_body else 0.19)),distance)+o*0.30,Vector3(focus,y,0),rad_to_deg(2.0*atan(span/(distance*2.0)))]
		"titulo":
			st.show_trio()
			view = [Vector3(0, 0.75, 7.6 - 0.5 * smoothstep(0.0, 6.0, t)) + o, Vector3(0, 2.05, 0), 38.0]
		"lista", "vez":
			var l := list()
			if sel < l.size():
				var e: Dictionary = l[sel]
				_hero_for(st, e, str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA"))), 7)
			view = hero
		"vida_nova":
			var q := TelasVida.prova(self)
			_hero_for(st, q, TelasVida.nova["pais"], 7)
			view = hero
		"vida", "vida_treino", "vida_evento", "vida_tempo":
			_hero_vida(st)
			view = hero
		"programa":
			var es := day_events(int(games().get("dia", 0)))
			if sel < es.size():
				_hero_for(st, Roster.Committee.scheduled(games(),es[sel]), str(games()["pais"]), int(games()["sd"]))
			view = hero
		"partida", "escalacao":
			var q: Dictionary = partida.ev
			if partida.modo == "carreira":
				_hero_vida(st)
			else:
				_hero_for(st, q, partida.meu(self), int(games()["sd"]) if partida.modo == "jogos" else Escalacao.MUNDO)
			view = hero
		"pais", "pais_livre", "pais_partida", "pais_vida":
			if sel < DB.ordem.size():
				var cod := str(DB.ordem[sel]["cod"])
				var melhores := DB.provas_fortes(cod, 0.0)
				var e: Dictionary = melhores[0][1] if not melhores.is_empty() and float(melhores[0][0]) > 0.0 else Roster.event("100m")
				_hero_for(st, e, cod, 7)
			view = [Vector3(-0.9, 1.25, 4.9) + o, Vector3(-1.30 * wide, 0.86, 0), 29.0]
		"menu":
			st.show_trio()
			var drift := clampf((sel-4)*0.11,-0.38,0.42)*sway
			view[0] += Vector3(drift,-0.03,0.25)
			view[1] += Vector3(-0.10+drift*0.24,-0.04,0)
		_:
			st.show_trio()
	st.step(dt, view)


## O atleta da carreira, com o uniforme da prova dele.
func _hero_vida(st: Studio) -> void:
	var v := VidaAtleta.atual
	if v == null:
		return
	var q := v.ev()
	st.tint = Brand.place(str(q["esporte"]))
	var key := "vida|%s|%s|%s|%d" % [q["id"], v.d["pais"], Person.full(v.d["p"]), v.idade()]
	if st._want != key:
		var p := v.pessoa()
		p["eu"] = false
		st.show_hero(key, p, str(q.get("kit", "atletismo")))


func _hero_for(st: Studio, e: Dictionary, cod: String, sd: int) -> void:
	st.tint = Brand.place(str(e["esporte"]))
	var key := "%s|%s|%d|%s" % [e["id"], cod, sd, e.get("plan",{})]
	if st._want != key:
		var p := Roster.entrant(e, cod, sd)
		PlayerLooks.apply_to(p)
		p["eu"] = false
		st.show_hero(key, p, str(e.get("kit", "atletismo")))


# ------------------------------------------------------------------ provas

func local_duel() -> bool:
	return mode == "livre" and format == Format.LOCAL


func rivalry() -> bool:
	return mode == "livre" and format == Format.SERIES


func training() -> bool:
	return mode == "livre" and format == Format.TRAINING


func elite() -> bool:
	return mode == "livre" and format == Format.ELITE


func difficulty() -> int:
	if training():
		return 0
	return 2 if elite() else int(Save.opt("dif"))


func pace() -> float:
	var saved := float(Save.opt("ritmo"))
	return minf(saved, 0.75) if training() else saved


## O guia usa os mesmos comandos da prova, com os botões escolhidos pelo jogador.
func guide_available() -> bool:
	return training() and sport.phase == "play" and not sport.no_ar() and not ev["ajuda"].is_empty()


## Um botão remapeado continua a comandar a prova. A pausa sempre dá acesso.
func guide_shortcut() -> bool:
	if Ctl.pad:
		return JOY_BUTTON_BACK not in Ctl.pads.values()
	for codes: Array in Ctl.keys.values():
		if KEY_TAB in codes:
			return false
	return true


func _guide() -> bool:
	if not guide_available():
		return false
	var shortcut := Ctl.hit("guide") and guide_shortcut()
	if lesson < 0:
		if not shortcut:
			return false
		lesson = 0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Ctl.release()
		Sfx.play("ui_move")
		return true
	_mouse_scan()
	if shortcut or Ctl.hit("ok") or Ctl.hit("back") or Ctl.hit("start") or (_clicked and _hover == "retomar"):
		lesson = -1
		_grab_mouse()
		Ctl.release()
		Sfx.play("ui_ok")
	else:
		var step := int(Ctl.hit("right") or (_clicked and _hover == "seguinte")) - int(Ctl.hit("left") or (_clicked and _hover == "anterior"))
		if step != 0:
			lesson = posmod(lesson + step, ev["ajuda"].size())
			Sfx.play("ui_move")
	return true


## O caminho completo, da primeira fase à final, vale nos Jogos, na carreira e na prova livre padrão.
func full_route(m: String) -> bool:
	if m == "carreira":
		return int(Save.opt("percurso")) == 0 and VidaAtleta.atual.completo()
	if m == "livre" and format == Format.STANDARD and partida.unico(base_ev):
		return false
	return int(Save.opt("percurso")) == 0 and (m != "livre" or format == Format.STANDARD)


## Quem compete: na carreira, a turma daquele ano; fora dela, o elenco da edição com o atleta escolhido pelo jogador.
func _escala() -> void:
	if mode == "carreira":
		people = VidaAtleta.atual.elenco(ev, int(ev.get("n", 8)))
		return
	var livre := mode == "livre" and format == Format.STANDARD
	people = Roster.make(ev, _country, _draw_seed, {}, partida.rival(self) if livre else "")
	PlayerLooks.apply_to(people[0])
	if livre:
		partida.veste(self, people)


func open_event(e: Dictionary, m: String) -> void:
	VidaAtleta.jogando = m == "carreira"
	if m == "carreira":
		format = Format.STANDARD
	Regulamento.pela_opcao(0 if m == "carreira" else int(Save.opt("edicao")))
	if m == "jogos":
		e = Roster.Committee.scheduled(games(),e)
	base_ev = e
	ev = Tournament.configure(e) if full_route(m) else e
	if m == "livre" and format == Format.STANDARD and partida.unico(e):
		# jogo único contra a seleção escolhida
		ev = e.duplicate(true)
		ev["amistoso"] = true
		ev["n"] = 2
	route = null
	mode = m
	var cod := str(games().get("pais", "BRA")) if m == "jogos" else str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA")))
	attempt = 1
	previous = ""
	_reference = PackedFloat32Array()
	_last_plan = 0.0
	plan_bests.clear()
	if m == "carreira":
		cod = str(VidaAtleta.atual.d["pais"])
	_country = cod
	_draw_seed = int(games()["sd"]) if m == "jogos" else (Escalacao.MUNDO if m == "livre" and format == Format.STANDARD else randi() % 100000)
	_sport_seed = 0 if m == "jogos" else randi_range(1, 2147483647)
	_escala()
	if rivalry():
		series.begin(people)
	if local_duel():
		local_match.begin(ev,people,difficulty(),pace())
		state = "vez"
		t = 0.0
		Ctl.release()
		Hud.speak("Duelo local. J%d começa. Uma tentativa por pessoa." % (local_match.turn+1))
		return
	if full_route(m) and not ev.has("pools") and not ev.has("chave"):
		var p := Percurso.new()
		if p.comeca(e, cod, _draw_seed):
			for s: Array in p.series:
				for q: Dictionary in s:
					if q.get("eu", false) and m != "carreira":
						PlayerLooks.apply_to(q)
			route = p
			_open_route()
			return
	_start_round()


## Tela do caminho: séries, quem passa e o que vem depois.
func _open_route() -> void:
	state = "caminho"
	t = 0.0
	sel = maxi(route.minha, 0)
	Ctl.release()
	Hud.speak("%s. %s. %s." % [base_ev["prova"], route.fase()[0], route.regra()])


func _run_route() -> void:
	ev = route.prova()
	people = route.elenco()
	attempt = 1
	_reference = PackedFloat32Array()
	_sport_seed = 0 if mode == "jogos" else randi_range(1, 2147483647)
	_start_round()


## Fim de uma série. As marcas da fase contam para o recorde pessoal; medalha só na final.
func _route_result(rows: Array) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.stop_loops()
	var last := route.final()
	flash_rec = false
	for r: Dictionary in rows:
		if r["p"].get("eu", false):
			flash_rec = Save.record(base_ev, r)
	_marcas(rows)
	route.registra(rows)
	if last:
		var again := flash_rec
		_on_finished(route.classificacao())
		flash_rec = flash_rec or again
		return
	results = route.tabela
	report_page = -1
	state = "fase"
	t = 0.0
	Sfx.play("recorde" if flash_rec else "ui_ok")


## Recordes mundial, dos Jogos e nacional batidos na prova que acabou de ser disputada. Treino e duelo local não contam.
var quedas := []

func _marcas(rows: Array) -> void:
	quedas = []
	if training() or local_duel() or sport == null or not base_ev.has("rm"):
		return
	var na_edicao := mode != "carreira" or str(VidaAtleta.atual.agora()["tipo"]) == "J"
	var s := sport
	quedas = Recordes.confere(base_ev, rows, na_edicao, func(p: Dictionary) -> bool: return s.vale_recorde(s.index_of(p)), Historico.ANO)
	if not quedas.is_empty():
		Save.write()


## Eliminado: as fases que faltam são calculadas e a classificação geral aparece.
func _finish_route() -> void:
	hud.clear_msgs()
	_on_finished(route.completa())


func _start_round() -> void:
	Sfx.play("ui_ok")
	_go(func() -> void:
		_clear_scene()
		state = "carrega"
		_load_event())


## Mesma seleção de atletas e mesmo sorteio da prova. Refaz os dados
## porque algumas modalidades alteram a lista durante as classificatórias.
func _rematch() -> void:
	if rivalry() and series.complete():
		open_event(ev, "livre")
		return
	if route != null:
		_go(func() -> void:
			hud.clear_msgs()
			_backdrop()
			open_event(base_ev, "livre"))
		return
	for i in results.size():
		var row: Dictionary = results[i]
		if row["p"]["eu"]:
			previous = "%dº lugar" % (i + 1)
			if ev.has("rm") and not str(row["txt"]).is_empty():
				previous += "  ·  " + str(row["txt"])
			break
	_last_plan = sport.game_plan
	_reference = sport.attempt_splits.duplicate()
	attempt += 1
	Sfx.play("ui_ok")
	_go(func() -> void:
		hud.clear_msgs()
		_clear_scene()
		_escala()
		if rivalry():
			_sport_seed = series.prepare(people, _sport_seed)
		state = "carrega"
		_load_event())


func _load_event() -> void:
	Cast.trim()
	if mode != "online" and ev.has("rm"):
		ev = Recordes.vigentes(ev)
	Sport.draw_anim = true
	Sfx.music("")
	if local_duel():
		people = local_match.roster.duplicate(true)
	var level := local_match.difficulty if local_duel() else difficulty()
	var s := await Mount.event(ev, people, hud, level, _sport_seed)
	s.previous_splits = _reference
	s.game_plan = _last_plan
	_mixed_plan = false
	add_child(s)
	s.finished.connect(_on_finished)
	sport = s
	show_matchup = false
	show_career = false
	state = "espera" if mode == "online" else "prova"
	if mode == "online":
		online.net.loaded()
	paused = false
	lesson = -1
	t = 0.0
	Ctl.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Uma marca só pertence a um plano se ele valeu do início ao fim.
## Nos confrontos vale a colocação. O treino não grava nada em disco.
func _compare_plan(row: Dictionary, rank: int) -> void:
	if mode != "livre" or _mixed_plan or sport == null or str(row["txt"]) in ["sem marca", "sem tempo", "DQ", "DESCL."]:
		return
	var key := int(sport.game_plan)
	var score := float(rank)
	var mark := "%dº lugar" % rank
	if ev.has("rm"):
		if not Save.valid_mark(row):
			return
		score = float(row["valor"]) * (1.0 if ev.get("menor", false) else -1.0)
		mark = str(row["txt"])
	if not plan_bests.has(key) or score < float(plan_bests[key]["score"]):
		plan_bests[key] = {"score": score, "txt": mark}


func _on_finished(rows: Array) -> void:
	interview.close()
	if mode == "online":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		online.finish(self, rows)
		return
	if route != null and not route.acabou:
		_route_result(rows)
		return
	if route != null:
		ev = base_ev
	results = rows
	if rivalry():
		series.record(rows)
		if series.points.x == 2:
			Save.d["series"][ev["id"]] = int(Save.d["series"].get(ev["id"], 0)) + 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	flash_rec = false
	new_gold = false
	if local_duel():
		local_match.record(rows,sport.report.games if sport != null else [])
		report_page = -1
		state = "resultado"
		t = 0.0
		Sfx.stop_loops()
		Sfx.play("ui_ok")
		Hud.speak(local_match.announcement())
		return
	var pos := 0
	for i in rows.size():
		if rows[i]["p"]["eu"]:
			pos = i + 1
			_compare_plan(rows[i], pos)
			flash_rec = not training() and Save.record(ev, rows[i])
	if route == null:
		_marcas(rows)
	if mode == "jogos":
		store(ev, rows, true)
	vida_saldo = {}
	if pos > 0 and not training() and str(rows[pos - 1]["txt"]) not in ["sem marca", "sem tempo", "DQ", "DESCL."]:
		var id := str(ev["id"])
		Save.d["total"][id] = mini(pos, int(Save.d["total"].get(id, 99)))
		if elite() and pos == 1 and not Save.d["elite"].has(id):
			Save.d["elite"][id] = true
			new_gold = true
		Save.write()
	if mode == "carreira":
		vida_saldo = VidaAtleta.atual.registra(rows)
		VidaAtleta.jogando = false
	report_page = -1
	state = "resultado"
	t = 0.0
	Sfx.stop_loops()
	if flash_rec:
		Sfx.play("recorde")


func _ceremony() -> void:
	_clear_scene()
	state = "carrega"
	Mount.progress = 0.0
	var w := Node3D.new()
	await Mount.run(func() -> void: _podium_scene(w))
	state = "cerimonia"
	t = 0.0
	_pod_shot = -1
	if has_meta("foto"):
		remove_meta("foto")
	add_child(w)
	Stage.hype(0.75)
	Sfx.crowd(0.6)
	Sfx.vinheta("medalhas")
	Sfx.music("cerimonia")
	Sfx.I.locutor.podio(results)


## Palco, medalhistas, bandeiras e voluntários da cerimônia, montados fora da árvore.
func _podium_scene(w: Node3D) -> void:
	back = w
	Venues.athletics(back, "noite")
	back_cam = TvCam.new()
	back.add_child(back_cam)
	back_cam.make_current()
	var o := POD
	Podium.build(back, o, str(ev.get("prova", "")).to_upper() if not ev.is_empty() else "")
	var ps := results.slice(0, 3)
	var sp: Array = []
	for r: Dictionary in ps:
		sp.append(Cast.spec_of(r["p"], _pod_kit(r["p"])[0]))
	for i in mini(3, ps.size()):
		var a := Athlete.create(sp[i], _pod_kit(ps[i]["p"])[1])
		back.add_child(a)
		a.position = Podium.spot(o, i)
		a.info = ps[i]["p"]
		a.play("parado")
		a.expr = {"sorriso": 1.0 if i == 0 else 0.7, "boca": 0.25 if i == 0 else 0.1, "testa": 0.3}
		a.emote_seq(_pod_fila(ps[i]["p"], i), true)
		back_ath.append(a)
		var m := Build.new()
		var chest: Vector3 = a.gp[2]
		var hu := a.height() / 1.75
		var y := a.height() * 0.70 - chest.y
		var zc := 0.200 * hu - chest.z          # o peito esculpido e o agasalho são mais cheios que o corpo antigo
		# fita larga que desce dos ombros em V e medalha com aro, relevo e argola
		m.color(Color("#2457c8"), 0.85)
		for s: float in [-1.0, 1.0]:
			var top := Vector3(0.085 * s * hu, y + 0.30 * hu, 0.02 * hu - chest.z)
			var mid := Vector3(0.075 * s * hu, y + 0.20 * hu, zc * 0.86)
			var low := Vector3(0.012 * s * hu, y + 0.035 * hu, zc + 0.022)
			for q: Array in [[top, mid], [mid, low]]:
				var d: Vector3 = ((q[1] as Vector3) - (q[0] as Vector3))
				var sd := d.cross(Vector3(0, 0, 1)).normalized() * 0.013
				m.quad((q[0] as Vector3) - sd, (q[0] as Vector3) + sd, (q[1] as Vector3) + sd, (q[1] as Vector3) - sd)
				m.quad((q[0] as Vector3) + sd, (q[0] as Vector3) - sd, (q[1] as Vector3) - sd, (q[1] as Vector3) + sd)
		var mc: Color = [Hud.GOLD, Hud.SILVER, Hud.BRONZE][i]
		m.color(mc, 0.22)
		m.ring(Vector3(0, y + 0.028 * hu, zc + 0.024), 0.011, 0.003, Vector3(0, 0, 1), 10, 5)
		m.at(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, y - 0.035 * hu, zc + 0.034)))
		m.lathe(Vector3.ZERO, [[0.0, -0.006], [0.050, -0.006], [0.056, -0.002], [0.056, 0.002], [0.050, 0.006], [0.040, 0.004], [0.036, 0.007], [0.0, 0.008]], 28)
		m.color(mc.lightened(0.25), 0.18)
		m.lathe(Vector3.ZERO, [[0.0, 0.008], [0.018, 0.008], [0.018, 0.0105], [0.0, 0.0105]], 5)
		a.attach(2, m.node())
		var f := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.2, 1.65)
		qm.subdivide_width = 8
		f.mesh = qm
		var fm := ShaderMaterial.new()
		fm.shader = load("res://assets/shaders/flag.gdshader")
		fm.set_shader_parameter("tex", Stage.flag_tex(ps[i]["p"]["pais"]))
		f.material_override = fm
		back.add_child(f)
		f.position = o + Vector3(Podium.X[i] * 1.75, 4.95, -5.5)
		_lift.append([f, [7.2, 6.5, 6.0][i]])
	# quem entrega as medalhas: dois voluntários ao lado da mesa e do outro lado do palco, aplaudindo
	for k in 2:
		var vp: Dictionary = Roster.make(ev if not ev.is_empty() else Roster.event("100m"), str(ps[0]["p"]["pais"]), 61 + k * 7)[0]
		var v := Cast.make(vp, "arbitro")
		back.add_child(v)
		v.position = o + Vector3([-3.9, 4.2][k], Podium.FLOOR, [0.0, -0.2][k])
		v.rotation.y = [0.5, -0.5][k]
		v.play("parado")
		v.expr = {"sorriso": 0.6}
		v.emote_seq([["aplauso", 3.0], ["", 2.0 + k], ["aplauso", 2.6], ["quadril", 3.0]], true)
		back_ath.append(v)
	if ps.size() == 3:
		back_ath[0].glance_at(back_ath[1], 1.25)
		back_ath[1].glance_at(back_ath[0], 1.55)
		back_ath[2].glance_at(back_ath[0], 1.90)
	# Pê e Régis fazem a festa nas pontas do palco
	for m in Mascote.dupla(back, o + Vector3(0.1, Podium.FLOOR, 1.5), o + Vector3(0.1, Podium.FLOOR, 12.0), 28, 9.4):
		m.faz("festa", 5.0)
	Fx.confetti(back, o + Vector3(0, 6.5, 0.5))
	back_cam.cut(o + Vector3(-4.6, 1.5, 9.5), o + Vector3(0, 1.5, 0), 34)


const POD := Vector3(10, 0, 24)
const POD_T := [0.0, 3.4, 6.0, 8.6, 12.0, 18.6]


## O que cada medalhista faz na cerimônia. O gesto mais pessoal cai no plano em que a câmera está nele (bronze 3,4 s, prata 6 s,
## ouro 8,6 s); aos 12 s as bandeiras sobem, e o costume do país volta depois da foto dos três.
func _pod_fila(p: Dictionary, i: int) -> Array:
	var rg := RandomNumberGenerator.new()
	rg.seed = int(p.get("visual", p.get("semente", 7))) + 5 + i
	var tr := str(p.get("traco", "calmo"))
	var cod := str(p.get("pais", ""))
	var meu: Array = {
		"showman": ["beijo", "biceps", "ouvido"], "brincalhao": ["danca", "beijo", "dedo"], "emotivo": ["rosto", "chora", "beijo"],
		"explosivo": ["punho", "bracos", "escudo"], "timido": ["medalha", "boca", "chora"], "focado": ["medalha", "punho", "escudo"],
		"frio": ["medalha", "aceno", "punho"]}.get(tr, ["aceno", "medalha", "beijo"])
	var gesto := str(meu[rg.randi() % meu.size()])
	var costume := Tradicoes.gesto(cod, tr, rg)
	var hino := ["hino", 6.7] if i == 0 or rg.randf() < 0.35 else ["", 6.7]
	var volta: Array = costume if not costume.is_empty() else ["aceno", 2.6]
	match i:
		0:
			return [["aceno", 3.0], ["aplauso", 5.0], ["bracos" if gesto != "bracos" else "punho", 1.7], [gesto, 2.2], hino, ["", 5.8], volta, ["medalha", 3.0], ["aceno", 3.0]]
		1:
			return [["aplauso", 3.0], ["medalha", 2.7], [gesto, 2.7], ["aplauso", 3.5], hino, ["", 5.8], volta, ["aplauso", 2.4], ["aceno", 2.6]]
	return [["aplauso", 3.0], [gesto, 2.9], ["medalha", 2.2], ["aplauso", 3.8], hino, ["", 5.8], volta, ["aceno", 2.4], ["aplauso", 2.6]]


## Depois das bandeiras, prata e bronze sobem ao degrau do ouro e os três se abraçam para a foto.
func _pod_foto() -> void:
	if results.size() < 3 or back_ath.size() < 3 or t < POD_T[5]:
		return
	var d: float = t - POD_T[5]
	var tres := back_ath.slice(0, 3)
	for a: Athlete in tres:
		if not is_instance_valid(a):
			return
	if not has_meta("foto"):
		set_meta("foto", true)
		for i in [1, 2]:
			var a: Athlete = back_ath[i]
			a.position = Podium.spot(POD, 0) + Vector3(0.50 * signf(Podium.X[i]), 0, 0.02)
			a.rotation.y = -0.13 * signf(Podium.X[i])
			a.feel("feliz", 0.9, 5.0)
		(back_ath[0] as Athlete).feel("feliz", 1.0, 5.0)
	var w := smoothstep(0.0, 0.5, d) * (1.0 - smoothstep(5.0, 5.6, d))
	if w > 0.0:
		Encontro.trio(tres, w)
	elif d > 5.6 and has_meta("foto") and get_meta("foto"):
		set_meta("foto", false)
		for a: Athlete in tres:
			a.ik.clear()
			a.layers.clear()

## A câmera segue o locutor: conjunto, bronze, prata, ouro, as bandeiras subindo e o plano final.
func _pod_cam() -> void:
	var o := POD
	var T := POD_T
	var shot := 0
	while shot < 5 and t >= float(T[shot + 1]):
		shot += 1
	var u := clampf((t - float(T[shot])) / ((float(T[shot + 1]) - float(T[shot])) if shot < 5 else 8.0), 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, u)
	var p := Vector3.ZERO
	var l := Vector3.ZERO
	var z := 34.0
	# O corte da cerimônia independe da câmera escolhida para a partida.
	# Mantenha rosto, mãos em movimento e medalha no mesmo campo nítido.
	back_cam.locked = true
	back_cam.abertura = 0.0
	match shot:
		0:
			p = o + Vector3(lerpf(-5.4, -3.2, e), lerpf(2.6, 1.5, e), lerpf(11.0, 8.6, e))
			l = o + Vector3(0, 1.5, 0)
		1, 2, 3:
			# A altura real mantém a medalha acima do placar e dá espaço ao gesto.
			var i := 3 - shot
			if i < back_ath.size():
				var height := clampf((back_ath[i] as Athlete).height(), 1.35, 2.35)
				l = Podium.spot(o, i) + Vector3(0, 0.82 * height, 0.06)
				p = l + Vector3(lerpf(1.5, 0.7, e) * (-1.0 if i == 2 else 1.0), lerpf(-0.25, 0.05, e), lerpf(5.4, 4.5, e))
				z = rad_to_deg(2.0 * atan(0.09 * height))
			else:
				p = o + Vector3(lerpf(-2.4, 2.4, u), 2.0, 6.4)
				l = o + Vector3(0, 1.72, 0)
		4:
			p = o + Vector3(lerpf(1.8, 0.6, u), 1.3, 10.5)
			l = o + Vector3(0, lerpf(4.6, 5.9, e), -5.5)
			z = 30.0
		_:
			p = o + Vector3(lerpf(3.4, 1.2, e), lerpf(1.3, 1.7, e), lerpf(8.4, 7.2, e))
			l = o + Vector3(0, 1.7, 0)
			z = 36.0
	back_cam.foco = p.distance_to(l)
	back_cam.mao = 0.0 if TvCam.steady else 0.8
	if shot != _pod_shot:
		_pod_shot = shot
		back_cam.cut(p, l, z)
	else:
		back_cam.to(p, l, z, 3.0)


func _pod_kit(p: Dictionary) -> Array:
	var k := Kits.make("mira", p)
	k[1]["top_sleeve"] = 0.95
	k[1]["bot_col"] = Person.col(p["pais"], 2).lerp(Color("#1c2438"), 0.6)
	return k


# ------------------------------------------------------------------ laço

func _go(f: Callable) -> void:
	fade = 0.001
	_next = f


func _exit_tree() -> void:
	online.net.close()
	Save.end_session()
	interview.close()
	Mount.finish()
	Sfx.cala()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	t += dt
	if _grade_profile != Gfx.profile or _grade_calm != Hud.calm:
		_grade_profile = Gfx.profile
		_grade_calm = Hud.calm
		Gfx.update_grade(grade.material as ShaderMaterial)
		(grade.material as ShaderMaterial).set_shader_parameter("grao", 0.0 if _grade_calm else 1.0)
	grade.visible = Gfx.profile != 3 and Gfx.at(Gfx.ALTA) and state in ["prova","resultado","cerimonia","atletas"] and not get_viewport().disable_3d
	notice_t = maxf(0.0, notice_t - dt)
	var big := float(Save.opt("texto"))
	if not is_equal_approx(get_tree().root.content_scale_factor, big):
		get_tree().root.content_scale_factor = big
	if Ctl.pad and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif not Ctl.pad and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if fade > 0.0:
		fade += dt * 4.5
		if fade >= 1.0:
			fade = -1.0
			_next.call()
	elif fade < 0.0:
		fade = minf(0.0, fade + dt * 3.0)
	if online.net.link != null or mode == "online":
		online.update(self, dt)
	Ctl.set_layout(sport.comando() if state == "prova" and sport != null and not sport.no_ar() else "")
	if state == "prova" and sport != null:
		Ctl.poll(dt, paused)
		if not paused and not sport.interval_active() and _guide():
			_clicked = false
			_wheel = 0
			return
		if Ctl.hit("start"):
			paused = not paused
			show_group = false
			show_time = false
			psel = 0
			if not paused:
				Ctl.release()
			Sfx.play("ui_ok")
			if paused:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				_grab_mouse()
		elif paused:
			_pause_menu()
		elif sport != null:
			var before := sport.phase == "intro"
			if before and not sport.no_ar():
				_mouse_scan()
				if _matchup_input():
					_clicked = false
					_wheel = 0
					return
				if _change_plan("up", "down") and _clicked:
					# O clique também aciona o botão principal. Não dê a largada.
					_clicked = false
					_wheel = 0
					return
			var plan_before := sport.game_plan
			var rate := local_match.pace if local_duel() else pace()
			sport.advance(dt * (rate if sport.phase == "play" else float(Save.opt("ritmo"))))
			if sport.game_plan != plan_before:
				_mixed_plan = true
			if before and sport.phase == "play":
				_grab_mouse()
	else:
		if state != "carrega":
			Ctl.poll(dt, true)
		_menus(dt)
	_clicked = false
	_wheel = 0


## A comparação prende a câmera no rival enquanto se lê o cartão.
## Consome o clique para que o botão principal não inicie a disputa.
func _matchup_input() -> bool:
	if people.size() < 2:
		return false
	var toggle := (Ctl.hit("guide") and guide_shortcut()) or (_clicked and _hover == "matchup")
	if not toggle and (not show_matchup or not _clicked or _hover not in ["match_prev", "match_next"]):
		return false
	var i: int = Scouting.opponent(people, sport.destaque)
	if i < 0:
		return false
	if toggle:
		# ficha, frente a frente, carreira e de volta à ficha
		var estava := show_matchup
		show_matchup = not show_matchup and not show_career
		show_career = estava
		_said = ""
	else:
		var step := 1 if _hover == "match_next" else -1
		i = wrapi(i + step, 0, people.size())
		if i == sport.me:
			i = wrapi(i + step, 0, people.size())
	sport.destaque = i
	sport.destaque_cam = true
	sport._dq_manual = true
	sport.focus_rivals = show_matchup
	Sfx.play("ui_move")
	return true


func live_plan() -> bool:
	# Ajustes táticos durante o jogo. Equipamento e técnica de uma
	# tentativa individual ficam definidos até a próxima apresentação.
	return sport.phase == "play" and not sport.no_ar() and ev["script"] in [
		"team", "basket", "rugby", "flag", "racket", "volley", "cricket",
		"baseball", "fight", "grapple", "fencing", "race_pace", "race_run", "boat_race"]


func _change_plan(prev: String, next: String) -> bool:
	_mouse_scan()
	var diff := int(Ctl.hit(next) or (_clicked and _hover == "plan_right")) - int(Ctl.hit(prev) or (_clicked and _hover == "plan_left"))
	if diff == 0:
		return false
	if sport.phase == "play":
		_mixed_plan = true
	sport.game_plan = wrapi(int(sport.game_plan) + diff, -1, 2)
	Sfx.play("ui_move")
	Hud.speak("Plano de prova. %s. %s" % TelasProvas.choice(ev, sport.game_plan))
	return true


func _pause_menu() -> void:
	if show_time:
		_mouse_scan()
		if partida.passo_escala(self):
			show_time = false
		return
	if sport is Duel and sport.cup != null and (Ctl.hit("guide") or (_clicked and _hover == "grupo")):
		show_group = not show_group
		Sfx.play("ui_move")
		Hud.speak("Classificação do grupo" if show_group else "Como jogar")
		return
	if live_plan() and _change_plan("left", "right"):
		return
	var opcoes := TelasProvas.pausa_opcoes(self)
	psel = _nav(opcoes.size(), psel)
	if Ctl.hit("back") and not Ctl.hit("start"):
		paused = false
		_grab_mouse()
		Ctl.release()
	elif _ok("p"):
		paused = false
		match str(opcoes[psel][2]):
			"segue":
				_grab_mouse()
				Ctl.release()
			"escala":
				paused = true
				show_time = true
				partida.abre_no_jogo(self, sport as TeamSport)
			"recomeca": _go(func() -> void:
				_last_plan = sport.game_plan
				_clear_scene()
				state = "carrega"
				_load_event())
			"opcoes":
				paused = true
				in_pause = true
				_open("opcoes")
			"sair_rede": online._leave(self)
			"sai": _go(func() -> void:
				hud.clear_msgs()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				state = "programa" if mode == "jogos" else ("vida" if mode == "carreira" else "lista")
				_backdrop()
				_menu_sound())
			"guia":
				lesson = 0
				psel = 0
				Ctl.release()


func _grab_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ev.get("mouse", false) and sport.phase == "play" else Input.MOUSE_MODE_VISIBLE


func _menu_sound() -> void:
	Sfx.music("tema")
	Sfx.crowd(0.08)


## Sai das opções: volta para o menu ou para a prova pausada.
func _leave_opts() -> void:
	if in_pause:
		in_pause = false
		state = "prova"
		t = 0.0
		paused = true
		psel = maxi(0, TelasProvas.pausa_opcoes(self).find_custom(func(o: Array) -> bool: return o[2] == "opcoes"))
	else:
		_open("menu")
		sel = TelasInicio.lugar(self, "opcoes")


var _rep := 0.0
func _nav(n: int, cur: int, cols := 1) -> int:
	var c := cur
	_rep -= minf(get_process_delta_time(), 0.05)
	var mv := Vector2i.ZERO
	for k: Array in [["up", 0, -1], ["down", 0, 1], ["left", -1, 0], ["right", 1, 0]]:
		if Ctl.hit(k[0]):
			mv = Vector2i(k[1], k[2])
			_rep = 0.4
		elif Ctl.held(k[0]) and _rep <= 0.0:
			mv = Vector2i(k[1], k[2])
			_rep = 0.09
	if mv.y != 0:
		c += mv.y * cols
	if mv.x != 0 and cols > 1:
		c += mv.x
	if n <= 0:
		return 0
	if c < 0:
		c = cur if cols > 1 else n - 1
	elif c >= n:
		c = cur if cols > 1 else 0
	if _hover.is_valid_int() and int(_hover) < n and _hover_new:
		c = int(_hover)
	if c != cur:
		Sfx.play("ui_move")
	return c


var _hover_new := false
func _ok(_ctx := "") -> bool:
	if Ctl.hit("ok") or (_clicked and _hover != ""):
		Sfx.play("ui_ok")
		return true
	return false


func _back() -> bool:
	if Ctl.hit("back") or (Ctl.hit("ok") == false and _clicked and _hover == "voltar"):
		Sfx.play("ui_volta")
		return true
	return false


func _mouse_scan() -> void:
	var h := ""
	for c: Array in hud.clickables:
		if (c[0] as Rect2).has_point(_mouse):
			h = str(c[1])
	_hover_new = h != _hover
	_hover = h


func list() -> Array:
	if filter == "Todos":
		return DB.sports
	return DB.sports.filter(func(e: Dictionary) -> bool: return e["esporte"] == filter)


func _menus(dt: float) -> void:
	_mouse_scan()
	if back_cam != null and is_instance_valid(back_cam):
		if state == "cerimonia":
			_pod_cam()
			_pod_foto()
			for i in _lift.size():
				var f: Node3D = _lift[i][0]
				f.position.y = lerpf(4.95, float(_lift[i][1]), smoothstep(11.8, 18.2, t))
			back_cam.step(dt)
		elif back is Studio:
			_studio(back, dt)
	match state:
		"titulo":
			if t > 0.6 and (_ok() or _clicked or Ctl.hit("start")):
				state = "menu"
				sel = 0
				t = 0.0
		"menu":
			sel = _nav(TelasInicio.items(self).size(), sel)
			if _ok():
				match str(TelasInicio.items(self)[sel][3]):
					"comite":
						if games().is_empty():
							_open_committee = true
							_open("pais")
						else:
							committee.open(self)
					"jogos":
						_open_committee = false
						if games().is_empty():
							_open("pais")
						else:
							_open("programa")
					"vida":
						_open("vida" if VidaAtleta.carrega() != null else "vida_nova")
					"livre":
						if format == Format.LOCAL:
							format = Format.STANDARD
						_open("lista")
					"atletas":
						editor.open(str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA"))))
						_open("atletas")
					"recordes": _open("recordes")
					"opcoes": _open("opcoes")
					"rede": online.open(self)
					"atlas": book.open(self)
					"local":
						format = Format.LOCAL
						local_match.reset()
						_open("lista")
					"sair":
						Sfx.cala()
						get_tree().quit()
		"rede", "espera":
			if fade <= 0.0:
				online.tick_menu(self,dt)
		"comite":
			committee.tick(self,dt)
		"atlas":
			book.tick_menu(self,dt)
		"vida_nova", "vida", "vida_treino", "vida_evento", "vida_tempo":
			_vida(dt)
		"vez":
			if fade == 0.0 and t > 0.25:
				if _back():
					if sport != null:
						_leave_event()
					else:
						_open("lista")
				elif _ok():
					_start_round()
		"atletas":
			if editor.navigate(self, dt):
				_open("menu")
				sel = TelasInicio.lugar(self, "atletas")
		"partida": partida.passo(self)
		"escalacao": partida.passo_escala(self)
		"pais", "pais_livre", "pais_partida", "pais_vida":
			TelasPais.passo(self)
			if state == "pais_vida" and (_back() or _ok()):
				if not Ctl.hit("back"):
					TelasVida.nova["pais"] = str(DB.ordem[sel]["cod"])
				_open("vida_nova")
				sel = 2
				return
			if state == "pais_partida" and (_back() or _ok()):
				if Ctl.hit("back"):
					partida.volta(self)
				else:
					partida.escolheu(self, str(DB.ordem[sel]["cod"]))
				return
			if _back():
				_open("menu" if state == "pais" else "lista")
			elif _ok():
				var cod := str(DB.ordem[sel]["cod"])
				if state == "pais":
					new_games(cod)
					if _open_committee:
						committee.open(self)
						_open_committee = false
					else:
						_open("programa")
					_backdrop()
				else:
					Save.d["opcoes"]["pais_livre"] = cod
					Save.write()
					_open("lista")
		"programa":
			if int(games()["dia"]) >= DAYS:
				_open("final")
				return
			var es := day_events(int(games()["dia"]))
			sel = _nav(es.size() + 2, sel)
			if Ctl.hit("guide") or (_clicked and _hover == "comite"):
				committee.open(self)
				return
			if _back():
				_open("menu")
			elif _ok():
				if sel < es.size():
					if not games()["res"].has(es[sel]["id"]):
						partida.abre(self, es[sel], "jogos")
					else:
						Sfx.play("erro")
				elif sel == es.size():
					end_day()
					_open("quadro")
				else:
					_open("quadro_livre")
		"quadro", "quadro_livre":
			if _ok() or _back() or (_clicked and t > 0.4):
				_open("programa")
		"final":
			if _ok() or _back():
				_archive()
				Save.d["jogos"] = {}
				Save.write()
				_open("menu")
		"lista":
			var l := list()
			sel = _nav(l.size(), sel)
			# ombros pulam uma tela de provas
			var page := (int(Ctl.hit("r")) - int(Ctl.hit("l"))) * 8
			if page != 0:
				Sfx.play("ui_move")
			sel = clampi(sel + _wheel + page, 0, l.size() - 1)
			var hop := int(Ctl.hit("right") or (_clicked and _hover == "prox")) - int(Ctl.hit("left") or (_clicked and _hover == "ant"))
			if hop != 0 or (_clicked and _hover.begins_with("esp:")):
				var fs := filters()
				filter = fs[posmod(fs.find(filter) + hop, fs.size())] if hop != 0 else _hover.substr(4)
				sel = 0
				_clicked = false
				Sfx.play("ui_move")
				l = list()
			if Ctl.hit("guide") or (_clicked and _hover == "formato"):
				format = (format + 1) % FORMATS.size() as Format
				Sfx.play("ui_move")
				if format == Format.LOCAL:
					local_match.reset()
				Hud.speak(FORMATS[format])
				return
			if Ctl.hit("y"):
				_regras = not _regras
				Sfx.play("ui_move")
			if Ctl.hit("x"):
				_open("pais_livre")
			elif _back():
				_open("menu")
			elif _ok():
				if _hover == "pais" and _clicked:
					_open("pais_livre")
				else:
					partida.abre(self, l[sel])
		"recordes":
			var hop := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if hop != 0 or (_clicked and _hover.begins_with("aba")):
				ctab = posmod(ctab + hop, TelasJogos.TABS.size()) if hop != 0 else int(_hover.substr(3))
				sel = 0
				t = 0.0
				Sfx.play("ui_move")
			var n: int = [0, record_list().size(), Save.d["historico"].get("lista", []).size()][ctab]
			sel = clampi(_nav(n, sel) + _wheel * 2, 0, maxi(0, n - 1))
			if _back():
				_open("menu")
				sel = TelasInicio.lugar(self, "recordes")
		"opcoes", "acesso":
			var L: Array = OPTS if state == "opcoes" else ACCESS
			var bt: Array = ["controles", "acesso", "creditos", "padrao", "sai"] if state == "opcoes" else ["padrao", "opcoes"]
			var jump := int(Ctl.hit("r")) - int(Ctl.hit("l"))
			if jump != 0 or (_clicked and _hover.begins_with("sec")):
				sel = _opt_section(L, jump, int(_hover.substr(3)) if jump == 0 else -1)
				Sfx.play("ui_move")
			if _clicked and _hover.begins_with("val") and sel < L.size() and L[sel][2] in ["l", "b"]:
				var now := int(Save.opt(L[sel][1]))
				if int(_hover.substr(3)) != now:
					_opt(L[sel], int(_hover.substr(3)) - now)
			sel = _nav(L.size() + bt.size(), sel)
			var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if _clicked and _hover == "op_anterior":
				d = -1
			if _clicked and _hover.is_valid_int():
				d = 1
				sel = int(_hover)
			var to := ""
			if sel >= L.size():
				if _ok():
					to = bt[sel - L.size()]
				elif _back():
					to = bt[-1]
			elif d != 0 or Ctl.hit("ok"):
				_opt(L[sel], d if d != 0 else 1)
			elif _back():
				to = bt[-1]
			if to == "padrao":
				for o: Array in L:
					Save.d["opcoes"][o[1]] = Save.padrao[o[1]]
				Save.apply()
				Save.write()
				_access()
				Sfx.play("ui_ok")
				_said = ""
			elif to == "sai":
				_leave_opts()
			elif to != "":
				_open(to)
		"controles":
			_controls()
		"creditos":
			if _ok() or _back() or (_clicked and t > 0.4):
				_open("opcoes")
		"caminho":
			if t < 0.25 or fade > 0.0:
				return
			var turn := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if turn != 0 and route.series.size() > 1:
				sel = posmod(sel + turn, route.series.size())
				Sfx.play("ui_move")
			elif _clicked and _hover.begins_with("serie"):
				sel = int(_hover.substr(5))
			elif _back():
				_leave_event()
			elif Ctl.hit("x") or (_clicked and _hover == "simular"):
				Sfx.play("ui_ok")
				_route_result([])
			elif _ok():
				if route.minha < 0:
					_route_result([])
				else:
					_run_route()
		"fase":
			if t > 0.8 and fade <= 0.0 and (_ok() or _clicked):
				if route.eliminado:
					_finish_route()
				else:
					_go(func() -> void:
						hud.clear_msgs()
						_backdrop()
						_open_route())
		"resultado":
			if t <= 0.8 or fade > 0.0:
				return
			if interview.active:
				interview.step(self,dt)
				return
			if not local_duel() and sport != null and report_page < 0 and (Ctl.hit("y") or (_clicked and _hover == "entrevista")):
				if interview.open(self):
					hud.clear_msgs()
					Locutor.bridge("interview_gold" if not results.is_empty() and results[0]["p"].get("eu",false) else "interview")
					Sfx.play("ui_ok")
				return
			if sport != null and (Ctl.hit("guide") or (_clicked and _hover == "numeros")):
				report_sheet = 0
				report_page = maxi(0,sport.report.games.size()-1) if report_page < 0 else -1
				if report_page >= 0 and not sport.report.games.is_empty():
					Locutor.bridge("analysis")
				Sfx.play("ui_move")
			elif report_page >= 0:
				var step := int(Ctl.hit("right") or (_clicked and _hover == "mais")) - int(Ctl.hit("left") or (_clicked and _hover == "menos"))
				if _back() or Ctl.hit("ok"):
					report_page = -1
				elif step != 0 and sport.report.games.size() > 1:
					report_page = posmod(report_page + step, sport.report.games.size())
					report_sheet = 0
					Sfx.play("ui_move")
				else:
					var scroll := signi(_wheel) + int(Ctl.hit("down") or (_clicked and _hover == "stat_next")) - int(Ctl.hit("up") or (_clicked and _hover == "stat_prev"))
					if scroll != 0:
						var pages := TelasJogos.sheet_count(TelasJogos.report_rows(self).size(), hud.H)
						if pages > 1:
							report_sheet = posmod(report_sheet + signi(scroll), pages)
							Hud.speak("Estatísticas. Página %d de %d." % [report_sheet+1,pages])
							Sfx.play("ui_move")
			elif local_duel():
				if _back():
					local_match.reset()
					format = Format.STANDARD
					_leave_event()
				elif local_match.complete() and (Ctl.hit("retry") or (_clicked and _hover == "revanche")):
					_go(func() -> void:
						_backdrop()
						open_event(ev,"livre"))
				elif _ok():
					if local_match.take_over():
						_last_plan = 0.0
						hud.clear_msgs()
						_start_round()
					else:
						_leave_event()
			elif mode == "livre" and (Ctl.hit("retry") or (_clicked and _hover == "revanche")):
				_rematch()
			elif _ok() or _clicked:
				var pos := 99
				for i in results.size():
					if results[i]["p"]["eu"]:
						pos = i
				if pos < 3:
					_go(_ceremony)
				else:
					_leave_event()
		"cerimonia":
			if t > 1.5 and (_ok() or _clicked or _back()):
				_leave_event()


## Telas do modo carreira.
func _vida(dt: float) -> void:
	TelasVida.aviso_t = maxf(0.0, TelasVida.aviso_t - dt)
	var v := VidaAtleta.atual
	match state:
		"vida_nova":
			var l := TelasVida.linhas(self)
			sel = _nav(l.size(), sel)
			var lado := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if _back():
				_open("menu")
				sel = TelasInicio.lugar(self, "vida")
			elif lado != 0:
				TelasVida.muda(self, sel, lado)
				Sfx.play("ui_move")
			elif _clicked and _hover == "mais":
				TelasVida.muda(self, sel, 1)
				Sfx.play("ui_move")
			elif _ok():
				if sel == 2:
					_open("pais_vida")
				elif sel < l.size() - 1:
					TelasVida.muda(self, sel, 1)
					Sfx.play("ui_move")
				else:
					TelasVida.comeca(self)
					Sfx.play("ui_ok")
					_open("vida")
		"vida":
			var a := TelasVida.acoes(v)
			sel = _nav(a.size(), mini(sel, a.size() - 1))
			if _back():
				_open("menu")
				sel = TelasInicio.lugar(self, "vida")
			elif _ok():
				match str(a[sel][1]):
					"compete": partida.abre(self, v.ev(), "carreira")
					"treino": _open("vida_treino")
					"tempo":
						_open("vida_tempo")
						_rola = 9999
					"pula":
						v.pula()
						Sfx.play("ui_ok")
						_open("vida_evento" if not v.evento().is_empty() else "vida")
					"encerra":
						# pede duas vezes: a despedida não tem volta
						if TelasVida.aviso_t > 0.0 and TelasVida.aviso.begins_with("Confirme"):
							v.encerra()
							TelasVida.aviso_t = 0.0
							_open("vida")
						else:
							TelasVida.aviso = "Confirme mais uma vez para encerrar a carreira."
							TelasVida.aviso_t = 4.0
					"nova": _open("vida_nova")
					_:
						_open("menu")
						sel = TelasInicio.lugar(self, "vida")
		"vida_treino":
			sel = _nav(VidaAtleta.TREINOS.size(), sel)
			if _back() or int(v.d["blocos"]) <= 0:
				var fica := TelasVida.aviso_t
				_open("vida")
				TelasVida.aviso_t = fica
			elif _ok():
				TelasVida.aviso = v.treina(sel)
				TelasVida.aviso_t = 4.5
				Hud.speak(TelasVida.aviso)
				Sfx.play("ui_ok")
		"vida_evento":
			var e := v.evento()
			if e.is_empty():
				_open("vida")
				return
			sel = _nav((e[2] as Array).size(), sel)
			if t > 0.4 and _ok():
				TelasVida.aviso = v.responde(sel)
				Hud.speak(TelasVida.aviso)
				Sfx.play("ui_ok")
				_open("vida")
				TelasVida.aviso_t = 5.0
		"vida_tempo":
			_rola += int(Ctl.hit("down")) - int(Ctl.hit("up")) + _wheel * 2
			if _back() or _ok():
				_open("vida")


func _leave_event() -> void:
	if not base_ev.is_empty():
		ev = base_ev
	_go(func() -> void:
		hud.clear_msgs()
		if mode == "carreira":
			VidaAtleta.jogando = false
			_open("vida_evento" if not VidaAtleta.atual.evento().is_empty() else "vida")
		else:
			_open("programa" if mode == "jogos" else "lista")
		_backdrop()
		_menu_sound())


func _open(s: String) -> void:
	state = s
	if s == "menu":
		VidaAtleta.sai()          # fora da carreira, o ano volta a ser 2028
	sel = 0
	t = 0.0
	_hover = ""
	if s == "lista" and not ev.is_empty():
		sel = maxi(0, list().find(base_ev if ev.has("fase") or ev.has("pools") or ev.has("chave") else ev))
	elif s == "pais_partida":
		sel = maxi(0, DB.ordem.find(DB.country(partida.meu(self) if partida.alvo == "meu" else partida.rival(self))))
	elif s == "pais_vida":
		sel = maxi(0, DB.ordem.find(DB.country(str(TelasVida.nova["pais"]))))
	elif s in ["pais", "pais_livre"]:
		var atual := str(Save.d["opcoes"].get("pais_livre", games().get("pais", "BRA")))
		sel = maxi(0, DB.ordem.find(DB.country(atual)))


## Guarda o resultado da campanha que terminou, para a tela de carreira.
func _archive() -> void:
	var mine := str(games().get("pais", ""))
	var l := medals()
	var row := {"pais": mine, "pos": 0, "medalhas": [0, 0, 0], "jogadas": 0}
	for i in l.size():
		if l[i][0] == mine:
			row["pos"] = i + 1
			row["medalhas"] = [l[i][1], l[i][2], l[i][3]]
	for id: String in games().get("res", {}):
		if games()["res"][id]["jogou"]:
			row["jogadas"] = int(row["jogadas"]) + 1
	var h: Array = Save.d["historico"].get("lista", [])
	h.append(row)
	Save.d["historico"]["lista"] = h.slice(-40)


## Provas que têm recorde medido.
func record_list() -> Array:
	return DB.sports.filter(func(e: Dictionary) -> bool: return e.has("rm"))


func filters() -> Array:
	var f: Array = ["Todos"]
	for e: Dictionary in DB.sports:
		if not (e["esporte"] in f):
			f.append(e["esporte"])
	return f


## [nome, chave, tipo, valores, seção, explicação]. Tipos: l lista de nomes, n lista de números, b sim ou não, v volume, m sensibilidade.
const OPTS := [
	["Resposta do analógico", "curva", "l", Ctl.CURVES, "Jogo", "Progressiva dá precisão perto do centro. Rápida facilita arrancadas e gestos curtos."],
	["Câmera", "cam", "l", TvCam.MODES, "Jogo", "Vista usada durante a disputa. Também dá para trocar no meio da prova."],
	["Lente em 1ª pessoa", "fov_pov", "l", ["Fechada", "Natural", "Ampla"], "Jogo", "Quanto da cena aparece na visão pelos olhos do atleta. A mira de precisão usa a lente própria da prova."],
	["Sensibilidade do mouse", "mouse", "m", [], "Jogo", "Velocidade da mira nas provas de pontaria."],
	["Replays e aberturas", "replay", "l", ["Todos", "Só no fim", "Desligados"], "Transmissão", "Abertura da prova, repetição dos lances e plano do vencedor. Tudo pode ser pulado com o botão de confirmar."],
	["Distância da câmera de TV", "tv_dist", "l", ["Perto", "Normal", "Longe"], "Transmissão", "Quanto do campo ou da quadra cabe na imagem nos esportes de time."],
	["Altura da câmera de TV", "tv_alt", "l", ["Baixa", "Normal", "Alta"], "Transmissão", "Baixa mostra os corpos e a torcida; alta mostra melhor os espaços."],
	["Caminho da bola no replay", "rastro", "b", [], "Transmissão", "A repetição desenha por onde a bola passou e mostra velocidade, distância, ângulo ou altura do lance."],
	["Planos fechados nas paradas", "cortes", "b", [], "Transmissão", "Nos esportes de time, a câmera mostra de perto quem errou, quem fez ou sofreu a falta, o goleiro e o técnico enquanto a bola não volta."],
	["Comemoração do gol", "festa", "l", ["Completa", "Curta"], "Transmissão", "Completa: o artilheiro corre, faz a festa dele e recebe o abraço do time. O botão de confirmar pula."],
	["Comandos na tela", "dicas", "l", ["Sempre", "Automático", "Nunca"], "Placar", "No automático, a linha de comandos se recolhe depois de alguns segundos e volta quando o comando muda."],
	["Classificação na prova", "quadro", "l", ["Completa", "Três primeiros e você", "Escondida"], "Placar", "Quanto da lista de posições fica na tela durante a disputa."],
	["Quem recebe o passe", "alvo_passe", "b", [], "Placar", "Marca o companheiro que vai receber na direção apontada. No futebol, avisa quando ele está impedido."],
	["Mapa do campo", "radar", "b", [], "Placar", "Posição de todos os atletas, embaixo da tela, nos esportes de time."],
	["Fundo das placas", "placas", "n", [0.92, 1.0, 0.75, 0.55], "Placar", "Opacidade do fundo atrás dos textos do placar."],
	["Tela cheia", "full", "b", [], "Tela", "Usa a resolução do monitor. Para saída 4K, ajuste o monitor para 3840 × 2160 no sistema."],
	["Tamanho da janela", "janela_px", "l", Gfx.WINDOW_NAMES, "Tela", "Em janela, o tamanho respeita o espaço útil do monitor. Livre permite arrastar as bordas."],
	["Limite de quadros", "limite", "l", ["Sem limite", "30", "60", "90", "120", "144", "240"], "Tela", "Limita a taxa de quadros do jogo. Um limite menor reduz a carga da placa e o consumo de energia."],
	["Sincronia vertical", "sinc", "l", ["Livre, sem rasgar", "Presa à tela", "Desligada"], "Tela", "Presa à tela acompanha o monitor. Livre prioriza o quadro mais recente quando o driver permite. Desligada pode cortar a imagem."],
	["Resolução automática", "fps", "l", Gfx.FPS_NAMES, "Tela", "Se a GPU não atingir a meta, reduz a escala da cena. O placar mantém a resolução de saída. F3 mostra os tempos."],
	["Escala mínima", "escala_min", "l", Gfx.MIN_NAMES, "Tela", "Limita a redução automática. Uma escala mínima alta preserva detalhes e pode impedir que a GPU alcance a meta."],
	["Qualidade gráfica", "quality", "l", Gfx.NAMES, "Imagem", "Define luz, sombras, público e detalhes. Ajustes individuais têm preferência sobre o perfil."],
	["Reconstrução 3D", "reconstrucao", "l", Gfx.EDGES, "Imagem", "Espacial usa o AA escolhido abaixo. TAA e FSR 2 combinam quadros. Superamostragem usa até quatro vezes os pixels, com teto de 4K."],
	["Antisserrilhado espacial", "msaa", "l", Gfx.SAMPLE_NAMES, "Imagem", "FXAA é leve. SMAA preserva mais detalhes. MSAA suaviza a geometria e exige mais memória, sobretudo em 4K."],
	["Escala 3D", "escala_3d", "l", Gfx.SCALE_NAMES, "Imagem", "Define a resolução interna ou o teto da escala automática. Use Espacial, TAA ou FSR 2 Ajustável para escolher."],
	["Nitidez do FSR", "nitidez_fsr", "l", Gfx.SHARP_NAMES, "Imagem", "Ajusta o reforço de detalhes no FSR 2 e na ampliação espacial por FSR. Reduza se houver halos nas bordas."],
	["Filtro de texturas", "anisotropia", "l", Gfx.FILTER_NAMES, "Imagem", "Preserva detalhes em pisos vistos de lado. Níveis altos usam mais banda da GPU."],
	["Distância de detalhe", "detalhe_3d", "l", Gfx.DETAIL_NAMES, "Imagem", "Mantém malhas detalhadas do público e dos equipamentos até a distância escolhida. Longe exige mais da GPU."],
	["Sombras", "sombra", "l", Gfx.SHADOWS, "Imagem", "Controla a resolução e a suavidade das sombras. Ultra exige mais GPU e memória de vídeo."],
	["Luz indireta", "luz", "l", Gfx.LIGHTS, "Imagem", "Global (SDFGI) calcula a luz refletida nas superfícies ao ar livre e exige uma GPU potente. Vale na próxima prova."],
	["Reflexos", "reflexo", "l", Gfx.MIRRORS, "Imagem", "Reflete atletas e cenário no piso polido, nas poças e na água. Vale na próxima prova."],
	["Névoa com luz", "ar", "l", Gfx.AIRS, "Imagem", "Feixes de luz no ginásio e bruma ao ar livre. Vale na próxima prova."],
	["Perfil de cor", "perfil_cor", "l", Gfx.GRADES, "Imagem", "Na qualidade Alta ou superior, ajusta o tom da cena sem alterar o placar. Sem filtro desativa a etapa final."],
	["Desfoque de movimento", "borrao", "l", Borrao.NAMES, "Imagem", "Suave imita uma câmera de TV. Cinema alonga o rastro. Funciona a partir da qualidade Alta."],
	["Chamadas da arena", "arena", "b", [], "Som", "Acrescenta avisos do sistema de som local nas pausas da narração."],
	["Volume dos efeitos", "fx", "v", [], "Som", "Bola, apito, passos e batidas."],
	["Música do menu", "trilha", "l", Sfx.SOUNDTRACK, "Som", "Alterne entre as três faixas ou ouça apenas a sua favorita."],
	["Volume da música", "music", "v", [], "Som", "Tema dos menus, cerimônia e provas com música."],
	["Volume da torcida", "crowd", "v", [], "Som", "Ambiente das arquibancadas e reações do público."],
	["Volume do locutor", "locutor", "v", [], "Som", "Voz que apresenta a prova, os lances e a cerimônia."]]
## O que se decide antes de entrar em cena: aparece na montagem da partida (TelasPartida), nunca na pausa. Mesmo formato de OPTS.
const PARTIDA := [
	["Dificuldade", "dif", "l", ["Fácil", "Normal", "Difícil"], "Jogo", "Força dos adversários e folga nos acertos."],
	["Duração das partidas", "dur", "l", ["Curta", "Normal", "Longa", "Regulamentar"], "Jogo", "Regulamentar usa minutos reais nos coletivos e sets completos no vôlei e nas raquetes. Na neve, soma duas descidas, exceto no super-G e na descida livre. Nas demais provas usa a duração longa."],
	["Caminho da competição", "percurso", "l", ["Completo", "Só as últimas fases"], "Jogo", "Completo começa na primeira fase, como no programa oficial: séries, repescagem, grupos, oitavas, quartas, semifinal e final. Dá para simular uma série."],
	["Regras de qual edição", "edicao", "l", ["Jogos Mundiais 2028", "Paris 2024", "Tóquio 2020", "Rio 2016", "Londres 2012", "Pequim 2008"], "Jogo", "Muda grupos, chaves, repescagem e pontuação. Em 2028 o badminton vai a 15 e o futebol feminino tem 16 seleções; em 2024 o judô não tem yuko; em 2008 a primeira largada queimada adverte todos. A carreira usa sempre 2028."],
	["Sede da arena", "sede_3d", "l", Lugares.ARENAS, "Jogo", "Arquitetura e ambiente da competição. A quadra, o horário e as regras continuam independentes."],
	["Clima em campo", "clima", "l", FieldWeather.OPTIONS, "Jogo", "Futebol, rúgbi, flag, hóquei e lacrosse. No futebol, muda também a aderência e o quique."],
	["Gramado", "gramado", "l", Grass.MOWING, "Jogo", "No futebol, gramado baixo acelera a bola. O natural amortece o quique."],
	["Horário do futebol", "hora", "l", ["Da partida", "Sorteado", "Dia", "Tarde", "Noite"], "Jogo", "Luz do estádio. Da partida segue a tabela da competição."],
	["Piso do tênis", "piso_tenis", "l", ["Da prova", "Quadra dura", "Saibro", "Grama", "Sorteado"], "Jogo", "Muda o quique, a velocidade da bola e a corrida. No saibro o atleta desliza; na grama a bola fica baixa. Da prova: masculino na dura, feminino no saibro."],
	["Impedimento", "imped", "b", [], "Jogo", "Futebol de campo. O lance ajustado vai para o vídeo se sair gol."],
	["Lei da vantagem", "vantagem", "b", [], "Jogo", "Futebol de campo. O jogo segue depois da falta quando a bola sobra para o time que sofreu."],
	["Cartões", "cartoes", "l", ["Juiz rigoroso", "Normal", "Só falta dura", "Sem cartões"], "Jogo", "Com que frequência a falta vira cartão amarelo no futebol. O segundo expulsa."],
	["Público", "publico", "l", ["Casa cheia", "Normal", "Meia casa", "Portões fechados"], "Jogo", "Quanta gente há nas arquibancadas. Menos público também alivia a placa de vídeo."]]

const ACCESS := [
	["Perfil", "ajuda", "l", Ctl.GUIDES, "Assistências", "Acessível oferece mais ajuda. Competitivo mantém os controles originais. Simulação pede mais precisão. Ajustes individuais têm prioridade."],
	["Posicionamento", "aux_pos", "l", Ctl.LEVELS, "Assistências", "Define quanto o atleta acompanha a bola na lateral da quadra nos jogos de raquete."],
	["Correção do passe", "aux_dir", "l", Ctl.LEVELS, "Assistências", "Ao apontar o passe, mais ajuda favorece companheiros livres. Menos ajuda segue de perto o ângulo indicado."],
	["Execução de gestos", "aux_exec", "l", Ctl.LEVELS, "Assistências", "Aumente para iniciar dribles e manobras com movimentos menores do analógico direito."],
	["Tempo de reação", "aux_tempo", "l", Ctl.LEVELS, "Assistências", "Ajusta a margem para acertar a batida e encaixar ações. A janela ampliada continua disponível."],
	["Equilíbrio", "aux_eq", "l", Ctl.LEVELS, "Assistências", "Quanto o atleta corrige a inclinação no manual e no trilho do skate ou recupera o equilíbrio no surfe."],
	["Ritmo com um botão", "ritmo_unico", "b", [], "Ajuda para jogar", "Nas sequências alternadas, marque o ritmo com o mesmo botão. A largada e os movimentos especiais mantêm seus comandos."],
	["Velocidade do jogo", "ritmo", "n", [1.0, 0.85, 0.7, 0.55], "Ajuda para jogar", "Deixa a disputa inteira mais lenta, sem mudar marcas nem regras."],
	["Tempo para apertar", "janela", "l", ["Normal", "Maior", "Bem maior"], "Ajuda para jogar", "Aumenta a folga nos comandos que pedem a hora certa."],
	["Arrancar", "alterna", "l", ["Segurar o botão", "Apertar uma vez"], "Ajuda para jogar", "Troca o botão segurado por um toque que liga e desliga."],
	["Correr sozinho", "corre", "b", [], "Ajuda para jogar", "O atleta corre sempre que a direção está no máximo."],
	["Tamanho da interface", "texto", "n", [1.0, 1.15, 1.3], "Ver e ouvir", "Aumenta letras, ícones e placas em todas as telas."],
	["Alto contraste", "contraste", "b", [], "Ver e ouvir", "Placas sem transparência e letras com contorno forte."],
	["Cores para daltonismo", "cores", "l", ["Desligado", "Protanopia", "Deuteranopia", "Tritanopia"], "Ver e ouvir", "Desloca as cores que se confundem para tons que você distingue."],
	["Menus sem movimento", "calmo", "b", [], "Ver e ouvir", "Tira as entradas, os deslizes e o balanço da câmera nos menus."],
	["Estabilizar a câmera", "estavel", "b", [], "Ver e ouvir", "Reduz a oscilação da cabeça, suaviza os giros e desliga o tremor da câmera."],
	["Destacar a bola", "bola_visivel", "b", [], "Ver e ouvir", "Desenha um aro de alto contraste na bola e uma seta quando sai da tela em jogos de equipe."],
	["Tremor da câmera", "tremor", "v", [], "Ver e ouvir", "Balanço da câmera nas batidas e quedas. Zero desliga."],
	["Legendas dos sons", "legenda", "b", [], "Ver e ouvir", "Mostra em texto os sons que importam, como apito, trave e tiro de largada."],
	["Ler menus e avisos em voz alta", "voz", "b", [], "Ver e ouvir", "Usa a voz do sistema para ler a opção escolhida e os avisos da prova."]]


## Seções da lista, na ordem em que aparecem.
static func opt_sections(L: Array) -> Array:
	var out: Array = []
	for o: Array in L:
		if not o[4] in out:
			out.append(o[4])
	return out


## Primeira linha da seção vizinha (jump) ou da escolhida (at).
func _opt_section(L: Array, jump: int, at: int) -> int:
	var names := opt_sections(L)
	var now := names.find(L[mini(sel, L.size() - 1)][4])
	var want: String = names[at if at >= 0 else posmod(now + jump, names.size())]
	for i in L.size():
		if L[i][4] == want:
			return i
	return sel


func _opt(o: Array, d: int) -> void:
	var v: Variant = Save.opt(o[1])
	match o[2]:
		"l":
			var n := posmod(int(v) + d, (o[3] as Array).size())
			v = n == 1 if v is bool else n
		"n":
			var i := 0
			for k in (o[3] as Array).size():
				if absf(float(o[3][k]) - float(v)) < 0.01:
					i = k
			v = o[3][posmod(i + d, (o[3] as Array).size())]
		"b": v = not bool(v)
		"v":
			v = float(v) + d * 0.1
			v = 0.0 if float(v) > 1.05 else clampf(float(v), 0.0, 1.0)
		"m":
			v = float(v) + d * 0.1
			v = 0.3 if float(v) > 2.05 else clampf(float(v), 0.3, 2.0)
	Save.d["opcoes"][o[1]] = v
	if o[1] == "trilha":
		Sfx.refresh_menu()
	Save.apply()
	Save.write()
	_access()
	Sfx.play("ui_ok")
	_said = ""


static func opt_text(o: Array) -> String:
	var v: Variant = Save.opt(o[1])
	match o[1]:
		"janela_px":
			if bool(Save.opt("full")):
				return "Tela cheia"
		"msaa":
			if Gfx.reconstruction != 0:
				return "Suspenso pelo TAA" if Gfx.reconstruction in [1, Gfx.SUPERSAMPLE] else "Suspenso pelo FSR 2"
		"escala_3d":
			if Gfx.reconstruction in Gfx.FIXED_SCALES:
				return "Até %d%%" % roundi(100.0 * Gfx.max_scale())
		"escala_min":
			if Gfx.target <= 0:
				return "Escala fixa"
			return "%d%%" % roundi(100.0 * Gfx.min_scale(Gfx.max_scale()))
		"fps":
			if Gfx.reconstruction in [Gfx.FSR_NATIVE, Gfx.FSR_FAST]:
				return "Escala fixa"
		"reconstrucao":
			if int(v) != 0 and RenderingServer.get_current_rendering_method() != "forward_plus":
				return "Requer Forward+"
	match o[2]:
		"l": return o[3][clampi(int(v), 0, o[3].size() - 1)]
		"b": return "Sim" if v else "Não"
	return "%d%%" % int(round(float(v) * 100))


# ------------------------------------------------------------------ telas

var _load_k := 0.0                  # barra do carregamento, alisada


func _hud(h: Hud) -> void:
	# Reserve o letreiro de nomes, o placar do intervalo e os controles de replay.
	if state == "prova" and sport != null:
		if sport.no_ar():
			h.caption_y = h.H * 0.938 - (114.0 if sport.cine.estado == "replay" else 285.0)
		elif sport.interval_active():
			h.caption_y = h.H - 66.0
	elif state == "resultado" and interview.active:
		h.caption_y = 4.0
	match state:
		"titulo": TelasInicio.title(self, h)
		"menu": TelasInicio.menu(self, h)
		"rede", "espera": online.draw(self,h)
		"comite": committee.draw(self,h)
		"atlas": book.draw(self,h)
		"atletas": editor.draw(h)
		"pais", "pais_livre", "pais_partida", "pais_vida": TelasPais.desenha(self, h)
		"partida": partida.desenha(self, h)
		"escalacao": partida.desenha_escala(self, h)
		"programa": TelasJogos.program(self, h)
		"quadro", "quadro_livre", "final": TelasJogos.table(self, h)
		"lista": TelasProvas.list(self, h)
		"vida_nova": TelasVida.criar(self, h)
		"vida": TelasVida.painel(self, h)
		"vida_treino": TelasVida.treino(self, h)
		"vida_tempo": TelasVida.tempo(self, h)
		"vida_evento":
			TelasVida.painel(self, h)
			h.clickables.clear()
			TelasVida.evento(self, h)
		"vez": LocalBoard.ready(self,h)
		"caminho": TelasPercurso.caminho(self, h)
		"fase": TelasPercurso.fase(self, h)
		"recordes": TelasJogos.career(self, h)
		"opcoes": TelasInicio.options(self, h, "Opções", "opcoes", OPTS, ["Controles e botões", "Acessibilidade", "Créditos", "Restaurar padrão", "Voltar"])
		"acesso": TelasInicio.options(self, h, "Acessibilidade", "acesso", ACCESS, ["Restaurar padrão", "Voltar"])
		"creditos": TelasInicio.credits(self, h)
		"controles": TelasInicio.pads(self, h)
		"carrega": TelasProvas.loading(self, h)
		"prova":
			if paused and show_time:
				partida.desenha_escala(self, h)
			elif paused:
				TelasProvas.pause(self, h)
			elif lesson >= 0:
				TelasProvas.guide(self, h)
			elif sport != null and not sport.no_ar():
				sport._hud(h)
				sport.arte.draw(sport, h)
				if sport.phase == "intro":
					TelasProvas.intro(self, h)
		"resultado":
			if interview.active:
				interview.draw(h)
			elif report_page >= 0 and sport != null:
				TelasJogos.report(self, h)
			elif local_duel():
				LocalBoard.draw(self,h)
			else:
				TelasJogos.result(self, h)
				TelasVida.saldo(h, vida_saldo if mode == "carreira" else {})
		"cerimonia": TelasJogos.podium(self, h)
	h.al = 1.0
	if mode == "online" and state == "prova" and not paused:
		online.draw_live(h)
	if notice_t > 0.0:
		var nw := h.text_w(notice, 24, "texto_forte") + 100
		var k := Hud.ease_out(clampf(minf(notice_t, 3.5 - notice_t) * 4.0, 0, 1))
		var y := -64 + 88 * k
		h._box(Rect2(h.W * 0.5 - nw * 0.5, y, nw, 54), Hud.CHALK, 0, 24, 0, 0)
		h.icon("jogo", Vector2(h.W * 0.5 - nw * 0.5 + 36, y + 27), 30, Hud.NAVY)
		h.text(Vector2(h.W * 0.5 - nw * 0.5 + 66, y + 28), notice, 24, Hud.NAVY, "texto_forte", -1)
	if show_fps:
		var pixels := Vector2i(Vector2(get_tree().root.size) * Gfx.scale)
		var display := "Podium %s  ·  %d fps  ·  %s  ·  %s  ·  3D %d × %d (%d%%)" % [
			ProjectSettings.get_setting("application/config/version"), Engine.get_frames_per_second(),
			RenderingServer.get_video_adapter_name(), Gfx.NAMES[Gfx.level], pixels.x, pixels.y, roundi(Gfx.scale * 100)]
		h.text(Vector2(h.W - 24, 26), display, 20, Hud.WHITE, "texto_forte", 1, 5, h.W - 48)
		if Gfx.stats != "":
			h.text(Vector2(h.W - 24, 52), Gfx.stats, 18, Hud.WHITE, "texto_forte", 1, 5)
	if fade != 0.0:
		Ui.wipe(h, fade)


static var _rules := {}
## Texto de regulamento por esporte: [como é na competição oficial, o que este jogo encurta].
static func rules() -> Dictionary:
	if _rules.is_empty():
		var f := FileAccess.open("res://data/regras.json", FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_rules = v
	return _rules


static func mark(e: Dictionary, v: float) -> String:
	if e.get("un", "") == "s":
		return Sport.fmt_time(v) + (" s" if v < 60 else "")
	return Sport.num(v, int(e.get("dec", 2))) + " " + str(e.get("un", ""))


## Textos de ajuda numa caixa: a letra diminui até tudo caber em `room` de altura. O tamanho achado fica guardado.
var _fit := {}
func _help_box(h: Hud, p: Vector2, lines: Array, w: float, room: float, event := {}) -> void:
	var previous_layout := Ctl.layout
	if not event.is_empty():
		Ctl.layout = Ctl.perfil_de(str(event.get("p",{}).get("tipo","")))
	var buttons := str(Ctl.pads) + str(Ctl.icons) + Ctl.layout if Ctl.pad else str(Ctl.keys)
	var id := "%d %d %.1f %s %s" % [w, room, h.text_w("M", 22.0, "texto"), "|".join(lines), buttons]
	if not _fit.has(id):
		var sz := 23.0
		var tall := INF
		while tall > room and sz > 13.0:
			sz -= 1.0
			tall = -sz * 0.55
			for q: String in lines:
				_ajuda_perfil(q, event)
				tall += _help_line(h, Vector2.ZERO, q, w, sz, false) + sz * 0.55
		_fit[id] = sz
	var k: float = _fit[id]
	var y := 0.0
	for q: String in lines:
		_ajuda_perfil(q, event)
		y += _help_line(h, p + Vector2(0, y), q, w, k) + k * 0.55
	Ctl.layout = previous_layout


## A linha que fala da defesa mostra os botões de quem está sem a bola.
func _ajuda_perfil(linha: String, event: Dictionary) -> void:
	var e := event if not event.is_empty() else ev
	var tipo := Ctl.perfil_de(str(e.get("p", {}).get("tipo", "")))
	Ctl.layout = tipo + "_def" if (linha.begins_with("Sem a bola") or linha.begins_with("Defesa:")) and Ctl.SPORT_PAD.has(tipo + "_def") else tipo


## Linha de ajuda com teclas no meio do texto e quebra de linha. Devolve a altura.
func _help_line(h: Hud, p: Vector2, s: String, w: float, sz := 22.0, draw := true) -> float:
	var x := 0.0
	var y := 14.0
	var step := 34.0 if sz >= 22.0 else sz + 8.0
	var ks := 28.0 * minf(1.0, (sz + 2.0) / 24.0)
	for part in s.replace("{", " {").replace("}", "} ").split(" ", false):
		if part.begins_with("{"):
			var b := part.substr(1, part.length() - 2)
			var kw := h.key_w(b, ks)
			if x + kw > w:
				x = 0
				y += step
			if draw:
				h.key(p + Vector2(x, y), b, ks)
			x += kw + 7
		else:
			var tw := h.text_w(part + " ", sz, "texto")
			if x + tw > w:
				x = 0
				y += step
			if draw:
				h.text(p + Vector2(x, y), part, sz, Hud.WHITE, "texto", -1)
			x += tw
	return y + minf(16.0, sz * 0.73)


## Créditos e licenças do que o jogo usa. O texto completo fica em CREDITOS.md.
const CREDITS := [
	["Podium", "Jogo independente feito no Godot Engine, de licença MIT. Jogos Mundiais 2028."],
	["Corpos, cabelos e roupas de base", "MakeHuman e MPFB 2, ativos em CC0 1.0."],
	["Movimentos", "CMU Graphics Lab Motion Capture Database, de uso livre, e Universal Animation Library, de Quaternius, em CC0 1.0."],
	["Bandeiras", "flag-icons, de Panayiotis Lipiridis, licença MIT."],
	["Mapa-múndi", "Natural Earth, de domínio público, pelo pacote world-atlas, de Mike Bostock, licença ISC."],
	["Controles", "Mapas de botões do SDL_GameControllerDB, licença zlib."],
	["Letras", "Archivo, de Omnibus-Type, em cortes próprios do jogo, licença SIL Open Font 1.1."],
	["Marca, ícones, sons, texturas, placas, cavalos e arenas", "Gerados pelos programas do próprio jogo."],
	["Sem vínculo oficial", "Os resultados pertencem à edição do jogo. O Podium não tem vínculo com federações ou entidades esportivas."],
]


const PAD_OPTS := [["Vibração", "vibra", "v"], ["Sensibilidade da alavanca", "stick", "m"], ["Zona morta", "dead", "z"], ["Inverter mira vertical", "invert", "b"], ["Desenho dos botões", "icons", "i"]]
const ACT_NAMES := {"a": "Ação principal", "b": "Segunda ação", "x": "Terceira ação", "y": "Quarta ação", "l": "Ombro esquerdo", "r": "Ombro direito", "start": "Pausa"}


## Tela de controles: troca de teclas e botões, vibração, alavancas.
func _controls() -> void:
	if not Ctl.bind.is_empty():
		return
	if Ctl.bound != "":
		Ctl.bound = ""
		Save.d["controles"] = Ctl.save_map()
		Save.write()
		Sfx.play("ui_ok")
		Ctl.rumble(0.4, 0.2, 0.15)
		return
	var na := Ctl.ACTIONS.size()
	sel = _nav(na + PAD_OPTS.size() + 2, sel)
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if sel < na:
		if d != 0 and pcol != clampi(pcol + d, 0, 1):
			pcol = clampi(pcol + d, 0, 1)
			Sfx.play("ui_move")
		if _clicked and _hover == str(sel):
			pcol = 1 if _mouse.x > (float(TelasInicio.pad_cols(hud)[0]) + float(TelasInicio.pad_cols(hud)[1])) * 0.5 else 0
		if _ok():
			Ctl.bind = {"act": Ctl.ACTIONS[sel], "pad": pcol == 1}
	elif sel < na + PAD_OPTS.size():
		var o: Array = PAD_OPTS[sel - na]
		if _clicked and _hover == str(sel):
			d = 1
		if d == 0 and Ctl.hit("ok"):
			d = 1
		if d != 0:
			var v: Variant = Save.opt(o[1])
			match str(o[2]):
				"b": v = not bool(v)
				"v": v = 0.0 if float(v) + d * 0.1 > 1.05 else clampf(float(v) + d * 0.1, 0.0, 1.0)
				"m": v = 0.3 if float(v) + d * 0.1 > 2.05 else clampf(float(v) + d * 0.1, 0.3, 2.0)
				"z": v = 0.05 if float(v) + d * 0.03 > 0.42 else clampf(float(v) + d * 0.03, 0.05, 0.41)
				"i": v = posmod(int(v) + d, 4)
			Save.d["opcoes"][o[1]] = v
			Save.apply()
			Save.write()
			Sfx.play("ui_ok")
			if o[1] == "vibra":
				Ctl.rumble(0.8, 0.8, 0.25)
	elif sel == na + PAD_OPTS.size():
		if _ok():
			Ctl.defaults()
			Save.d["controles"] = {}
			Save.write()
	elif _ok():
		_open("opcoes")
		return
	if _back():
		_open("opcoes")
