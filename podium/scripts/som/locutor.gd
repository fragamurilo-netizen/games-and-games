class_name Locutor
extends Node
## A voz da arena: anuncia a prova, a fase, a largada, o gol, o vencedor e o pódio. Frases curtas gravadas
## (assets/sons/voz), encaixadas numa fila. Repara no que acontece olhando a prova; os esportes não chamam nada.

const PASTA := "res://assets/sons/voz/"
static var announcements := true
static var volume := 0.8

var _fila: Array = []
var _agenda: Array = []            # [segundos, frases] com hora marcada (cerimônia)
var _hora := 0.0
var _p: AudioStreamPlayer
var _pausa := 0.0
var _breath := 0.0
var _intensity := 0.0
var _visto := {}
var comments := LiveCommentary.new()
var subtitles := {}
var segment := ""
var _short_question := false
# Pausa entre “É dia de decisão” e a pergunta na gravação da cabine.
const QUESTION_IN := 1.37


## A conversa só entra completa, com espaço para a pergunta e a resposta.
## Se o jogador pular a entrada ou a revisão, os dois microfones saem do ar.
func exchange(scene: String, question: String, answer: String, gap := 35.0) -> bool:
	if segment != "" or not existe("analise_"+answer) or not _studio(question,gap):
		return false
	segment = scene
	fala(["analise_"+answer])
	return true


func close_segment(scene: String) -> void:
	if segment == scene:
		cala()


static func replay_open(s: Sport, fallback: String, multiple: bool) -> void:
	if not Sfx._live() or Sfx.I.locutor == null:
		return
	var voice := Sfx.I.locutor
	var key := "replay_hoop" if s is Basket else "replay_feet"
	var field: bool = s is TeamSport and s.kind == "futebol" and fallback == "replay_pass"
	if multiple and (s is Basket or field) and voice.exchange("replay","replay_booth",key,70.0):
		return
	voice._studio(fallback,42.0)


static func replay_end() -> void:
	if Sfx._live() and Sfx.I.locutor != null:
		Sfx.I.locutor.close_segment("replay")


static func preview(s: Sport) -> String:
	if s is Basket:
		return "intro_hoop"
	if s is TeamSport and s.kind == "futebol":
		return "intro_field"
	if s.ev["script"] in ["volley","racket"]:
		return "intro_net"
	if s.ev["script"] in ["fight","fencing"]:
		return "intro_fight"
	return ""



func _ready() -> void:
	subtitles = DB.read("comentarios")
	_p = AudioStreamPlayer.new()
	_p.bus = Mesa.bus("Locutor")
	add_child(_p)


static func existe(k: String) -> bool:
	return ResourceLoader.exists(PASTA + k + ".ogg")


## Põe frases na fila. urgente: cala o que estava sendo dito.
func fala(ks: Array, urgente := false) -> void:
	if volume <= 0.01:
		return
	if urgente:
		cala()
	elif _fila.size() > 4:
		return
	for k: String in ks:
		if existe(k):
			_fila.append(k)


## Comentários de estúdio só entram com o microfone livre. Não carregar
## uma chamada da entrevista ou do replay para o lance seguinte.
static func bridge(key: String, gap := 18.0) -> void:
	if Sfx._live() and Sfx.I.locutor != null:
		Sfx.I.locutor._studio(key, gap)


## O mesmo microfone e a mesma fila evitam duas frases ao mesmo tempo.
## A chamada expira junto com o lance em vez de ficar aguardando.
func _pa(key: String) -> bool:
	var name_key := "pa_" + key
	if not announcements or volume <= 0.01 or _p.playing or not _fila.is_empty() or _pausa > 0.0:
		return false
	if _visto.has(name_key) or not existe(name_key):
		return false
	_visto[name_key] = true
	fala([name_key])
	return true


func _studio(key: String, gap: float) -> bool:
	if volume <= 0.01 or _p.playing or not _fila.is_empty() or _pausa > 0.0:
		return false
	if _hora - float(_visto.get(key,-100.0)) < gap or not existe("lance_" + key):
		return false
	_visto[key] = _hora
	fala(["lance_" + key])
	return true


func cala() -> void:
	segment = ""
	_short_question = false
	_fila.clear()
	_agenda.clear()
	_p.stop()
	_pausa = 0.0
	get_tree().call_group("legendas", "subtitle", "", 0.0)


## Mantém a chamada e o país juntos. Entre repórter e comentarista
## existe uma troca de turno. No gol, a torcida fica em primeiro plano.
static func interval(clip: String, following: String, intensity: float) -> float:
	if following.begins_with("de_") or following.begins_with("pais_"):
		return 0.045
	if following.begins_with("analise_"):
		return 0.29
	if clip.begins_with("de_"):
		return 0.62 if following != "" else 1.65
	if clip.begins_with("largada_") or clip in ["ouro","prata","bronze"]:
		return 0.09
	if clip.begins_with("analise_") or clip in ["lance_equalizer","lance_comeback"]:
		return 0.85
	if clip.begins_with("lance_"):
		return lerpf(0.56,0.16,clampf(intensity,0.0,1.0))
	return 0.16


func passo(dt: float) -> void:
	_hora += dt
	while not _agenda.is_empty() and _hora >= float(_agenda[0][0]):
		fala(_agenda.pop_front()[1])
	if _p.playing:
		_pausa = _breath
		return
	_pausa -= dt
	if _fila.is_empty():
		segment = ""
		return
	if _pausa > 0.0:
		return
	var clip := str(_fila.pop_front())
	var in_booth := clip.begins_with("lance_") or clip.begins_with("analise_")
	_p.bus = Mesa.bus("Cabine" if in_booth else "Locutor")
	_p.stream = load(PASTA + clip + ".ogg")
	var offset := QUESTION_IN if clip == "lance_intro_booth" and _short_question else 0.0
	if Sfx.captions and subtitles.has(clip):
		var caption := str(subtitles[clip])
		if clip.begins_with("analise_"):
			caption = "COMENTÁRIO  ·  " + caption
		if offset > 0.0:
			caption = caption.get_slice("! ",1)
		get_tree().call_group("legendas", "subtitle", caption, _p.stream.get_length() - offset)
	_breath = interval(clip, str(_fila.front()) if not _fila.is_empty() else "", _intensity)
	# As vozes mantêm a velocidade e a afinação originais.
	var gain := 0.0
	if in_booth:
		gain = -0.45 if clip.begins_with("analise_") else lerpf(-0.55,0.60,_intensity)
	_p.volume_db = linear_to_db(maxf(volume, 0.001)) - 1.0 + gain
	_p.play(offset)


func nova_prova(ev: Dictionary) -> void:
	_intensity = 0.0
	_visto = {}
	comments = LiveCommentary.new()
	cala()
	fala(["prova_" + str(ev.get("id", ""))])


## Uma olhada por passo: fase do confronto, comandos da largada e gols.
func ouve(s: Sport) -> void:
	_intensity = clampf(s.hype,0.0,1.0)
	if segment == "entrada" and s.phase != "intro":
		close_segment("entrada")
	if segment == "aro" and (not s is Basket or not s.live or s.st in ["cesta","ll","intervalo"]):
		close_segment("aro")
	if s.phase == "intro" and s.cine.estado == "abre" and s.cine._t > 1.85 and s.cine._t < 3.55:
		var reply := preview(s)
		if reply != "" and s is Duel:
			if exchange("entrada","intro_booth",reply):
				_short_question = s.stage.begins_with("g") or not s.ev["script"] in Entrada.TIMES
			return
		var key := "intro"
		if s.ev.get("time", false):
			key = "intro_team"
		elif s is Duel and s.stage in ["s","q"]:
			key = "intro_duel"
		elif s.ev["script"] == "race_track":
			key = "intro_race"
		elif s.ev["script"] == "swim":
			key = "intro_pool"
		_studio(key, 20.0)
	if s.phase != "play":
		if s.phase == "intro" and s.pt > 4.0:
			_pa("partida" if s is TeamSport else ("entrada" if s is Duel else "preparem"))
		return
	if s.interval_active():
		if not _visto.has("pausa"):
			_visto["pausa"] = _hora
			var tied: bool = s.pts[0] == s.pts[1]
			var paired: bool = (s is Basket or s.kind == "futebol") and s.intermission.length >= 7.8
			if not paired or not exchange("intervalo","mark","back_tie" if tied else "back_down",15.0):
				_studio("break_tie" if tied else "break_adv",9.0)
		var elapsed := _hora - float(_visto["pausa"])
		if elapsed > 7.0 and elapsed < 7.75 and s.intermission.length >= 10.0:
			if not _pa("segundo" if s.kind == "futebol" and s.per <= 1 else "retorno"):
				_studio("restart", 10.0)
		return
	if _visto.has("pausa"):
		close_segment("intervalo")
		_visto.erase("pausa")
		_studio("return_play", 15.0)
	if s is TeamSport and s.live and s.st == "jogo" and s.T_reg > 0 and s.tm < s.T_reg:
		var minutes: float = (1.0-s.tm/s.T_reg)*float(s.C["min"])
		if minutes > 0.62 and minutes <= 1.0 and s.T_reg/float(s.C["min"]) >= 3.5:
			_pa("minuto")
	elif (s.ev["script"] == "race_pace" and s.ev["id"] in ["keirin","keirin_m"] or s.ev["script"] == "race_run" and not s.estrada) and not s.run.is_empty():
		var remain: float = s.total_len()-s.total_done(s.run[s.me])
		var lap := 250.0 if str(s.ev["id"]).begins_with("keirin") else 400.0
		if remain <= lap and remain > lap*0.80:
			_pa("volta")
	if s.hype >= 0.97 and s.t > 16 and not (s is TeamSport and s.st != "jogo"):
		_pa("publico")
	if s is Duel:
		var d := s as Duel
		if d.live and str(_visto.get("fase", "")) != d.stage:
			var last := str(_visto.get("fase",""))
			_visto["fase"] = d.stage
			_visto["lider"] = 0
			if d.cup != null and d.stage.begins_with("g"):
				var day := d.cup.group_day
				fala(["lance_opener" if day == 1 else ("lance_decider" if day == d.cup.rounds else "lance_group")])
			elif d.stage in ["p","o"]:
				fala(["lance_knockout"])
			elif last.begins_with("g"):
				fala(["lance_qualified","fase_"+d.stage])
			else:
				fala(["fase_" + d.stage])
		if d.stage == "f" and d.live and s.t < 8.0:
			_pa("finalistas")
	match str(s.ev.get("script", "")):
		"race_track":
			var st := str(s.get("state"))
			if st != str(_visto.get("st", "")):
				_visto["st"] = st
				if st in ["marcas", "prontos"]:
					fala(["largada_" + st], true)
		"team":
			var st := str(s.get("st"))
			if st != str(_visto.get("st", "")):
				_visto["st"] = st
				if st == "gol":
					var lado := int((s.get("shot") as Dictionary).get("s", 0))
					var lead := signi(int(s.pts[0])-int(s.pts[1]))
					var phrases := ["gol","de_"+str((s.P() if lado == 0 else (s as Duel).foe_p())["pais"])]
					if lead == 0:
						phrases.append("lance_equalizer")
					elif lead*int(_visto.get("lider",0))<0:
						phrases.append("lance_comeback")
					if lead != 0:
						_visto["lider"] = lead
					fala(phrases,true)
	# O lance só entra quando há silêncio. Não fica esperando na fila
	# depois da bola sair nem concorre com o anúncio da fase.
	var clip := comments.choose(s, _hora, _p.playing or not _fila.is_empty() or _pausa>0 or volume<=0.01)
	if clip != "":
		fala([clip])
		if clip == "lance_roll" and _hora-float(_visto.get("aro",-60.0)) > 55.0:
			segment = "aro"
			_visto["aro"] = _hora
			fala(["analise_rim"])


func vencedor(s: Sport) -> void:
	if s.results.is_empty():
		return
	var p: Dictionary = s.results[0]["p"]
	fala(["ouro", "pais_" + str(p["pais"])], true)


func podio(rows: Array) -> void:
	cala()
	_hora = 0.0
	# nos mesmos tempos da câmera da cerimônia (game.gd, _pod_cam)
	_agenda = [[0.08, ["pa_podio"]]] if announcements else [[0.3, ["cerimonia"]]]
	for i in range(mini(3, rows.size()) - 1, -1, -1):
		_agenda.append([[8.7, 6.1, 3.5][i], [["ouro", "prata", "bronze"][i], "pais_" + str(rows[i]["p"]["pais"])]])
