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
var _visto := {}
var comments := LiveCommentary.new()
var subtitles := {}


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
	_fila.clear()
	_agenda.clear()
	_p.stop()
	get_tree().call_group("legendas", "subtitle", "", 0.0)


func passo(dt: float) -> void:
	_hora += dt
	while not _agenda.is_empty() and _hora >= float(_agenda[0][0]):
		fala(_agenda.pop_front()[1])
	if _p.playing:
		_pausa = 0.12
		return
	_pausa -= dt
	if _pausa > 0.0 or _fila.is_empty():
		return
	var clip := str(_fila.pop_front())
	_p.stream = load(PASTA + clip + ".ogg")
	if Sfx.captions and subtitles.has(clip):
		get_tree().call_group("legendas", "subtitle", subtitles[clip], _p.stream.get_length())
	_p.volume_db = linear_to_db(maxf(volume, 0.001)) - 1.0
	_p.play()


func nova_prova(ev: Dictionary) -> void:
	_visto = {}
	comments = LiveCommentary.new()
	cala()
	fala(["prova_" + str(ev.get("id", ""))])


## Uma olhada por passo: fase do confronto, comandos da largada e gols.
func ouve(s: Sport) -> void:
	if s.phase == "intro" and s.cine.estado == "abre" and s.cine._t > 1.85 and s.cine._t < 3.55:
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
			_studio("break_tie" if s.pts[0] == s.pts[1] else "break_adv", 9.0)
		var elapsed := _hora - float(_visto["pausa"])
		if elapsed > 5.4 and elapsed < 6.0 and s.intermission.length >= 10.0:
			if not _pa("segundo" if s.kind == "futebol" and s.per <= 1 else "retorno"):
				_studio("restart", 10.0)
		return
	if _visto.has("pausa"):
		_visto.erase("pausa")
		_studio("return_play", 15.0)
	if s is TeamSport and s.live and s.st == "jogo" and s.T_reg > 0 and s.tm < s.T_reg:
		var minutes: float = (1.0-s.tm/s.T_reg)*float(s.C["min"])
		if minutes > 0.62 and minutes <= 1.0 and s.T_reg/float(s.C["min"]) >= 3.5:
			_pa("minuto")
	elif s.ev["script"] == "race_pace" and s.ev["id"] in ["800m","800m_f","keirin","keirin_m"] and not s.run.is_empty():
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
