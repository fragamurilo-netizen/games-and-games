class_name Diretor
extends Node
## A mesa de transmissão: abertura da prova, replays, o plano do vencedor e a troca de imagem entre eles.
##
## A prova só conhece quatro ganchos: hold(dt) (verdadeiro enquanto a transmissão segura a prova parada), record(dt),
## moment(v) (algo merece replay) e closing() (falta mostrar alguma coisa antes do resultado). A prova não anda
## durante um replay, então nada aqui muda o resultado. Sem tela, com o robô ou com a opção desligada, nada acontece.

const AthleteShot = preload("res://scripts/cine/athlete_shot.gd")
const ENTRADA := 0.98
const REACAO := 2.06
static var force := false          # testes: liga mesmo com o robô jogando
const FECHO := 0.55                # tempo até a vinheta cobrir a tela (o corte é aí)

## Como cada esporte aparece no replay. O que falta vem de PADRAO.
##  ja: tensão mínima do lance para replay na hora (9 = só no fim)   esp: segundos de prova entre o lance e o replay
##  pausa: segundos de prova até poder haver outro na hora   antes/depois: trecho mostrado em volta do lance   h: metros de altura do quadro   foco: "atleta", "cena", "eu" ou "vencedor"   alto: quanto o plano do vencedor sobe (cordas do ringue)
##  marco: a torcida só reage depois (a bola pousa, a marca sai); o lance é quando o `st` da prova virou este (ou quando a variável com este nome deixou de estar vazia)
##  gira: até quanto (radianos) o plano pode girar para fugir de quem tapa a vista (na rua, a calçada é logo ali)
##  ang: ângulos [giro em relação à câmera ao vivo (graus), altura (graus), distância (vezes), quanto acompanha]
const PADRAO := {"ja": 9.0, "esp": 1.7, "pausa": 20.0, "antes": 2.4, "depois": 1.1, "h": 3.2, "foco": "atleta", "alto": 0.0, "marco": "", "gira": 1.2,
	"ang": [[38.0, 5.0, 0.75, 0.7], [-46.0, 9.0, 0.7, 0.9]]}
const CFG := {
	"race_track": {"antes": 2.6, "depois": 0.7, "h": 3.6, "foco": "vencedor", "ang": [[52.0, 3.0, 0.8, 0.0], [-20.0, 5.0, 0.8, 1.0]]},
	"swim": {"antes": 3.0, "depois": 1.0, "h": 3.4, "foco": "vencedor", "ang": [[25.0, 16.0, 0.9, 0.5], [-30.0, 28.0, 0.9, 1.0]]},
	"boat_race": {"antes": 3.2, "depois": 1.0, "h": 6.0, "foco": "vencedor", "ang": [[25.0, 6.0, 0.9, 0.5], [-30.0, 12.0, 0.9, 1.0]]},
	"race_run": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"race_pace": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"track_cycling": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"road_race": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"time_trial": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"track_bunch": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"track_team": {"antes": 3.0, "depois": 0.8, "h": 4.2, "foco": "vencedor", "gira": 0.2, "ang": [[172.0, 5.0, 0.9, 0.4], [14.0, 9.0, 0.85, 1.0]]},
	"dirt": {"antes": 3.0, "depois": 0.8, "h": 4.2, "ang": [[30.0, 6.0, 0.9, 0.4], [-25.0, 10.0, 0.9, 1.0]]},
	"slalom": {"antes": 3.0, "depois": 0.8, "h": 4.2, "ang": [[25.0, 10.0, 0.9, 0.5], [-25.0, 14.0, 0.9, 1.0]]},
	"team": {"ja": 0.9, "esp": 4.7, "antes": 4.6, "depois": 1.7, "h": 5.0, "foco": "cena", "ang": [[34.0, 9.0, 0.75, 0.8], [-40.0, 5.0, 0.65, 0.9]]},
	"basket": {"antes": 2.6, "depois": 0.9, "h": 5.2, "foco": "cena", "ang": [[34.0, 7.0, 0.8, 0.7], [-36.0, 12.0, 0.75, 0.9]]},
	"rugby": {"ja": 0.8, "esp": 1.6, "antes": 3.4, "depois": 1.0, "h": 5.0, "foco": "cena"},
	"flag": {"ja": 1.0, "esp": 1.6, "antes": 3.4, "depois": 1.0, "h": 5.0, "foco": "cena"},
	"volley": {"ja": 0.8, "esp": 1.2, "antes": 2.8, "depois": 0.9, "h": 5.4, "foco": "cena", "ang": [[30.0, 6.0, 0.8, 0.6], [-34.0, 12.0, 0.8, 0.9]]},
	"racket": {"ja": 0.75, "esp": 0.9, "pausa": 45.0, "antes": 2.6, "depois": 0.7, "h": 3.2, "foco": "eu", "ang": [[62.0, 5.0, 0.6, 0.7], [-40.0, 8.0, 0.6, 0.9]]},
	"baseball": {"ja": 0.9, "esp": 2.0, "antes": 3.0, "depois": 1.6, "h": 4.4, "foco": "cena"},
	"cricket": {"ja": 0.99, "esp": 2.0, "antes": 3.0, "depois": 1.6, "h": 4.4, "foco": "cena"},
	"fight": {"alto": 0.75, "ja": 0.95, "esp": 1.2, "antes": 2.0, "depois": 1.0, "h": 2.6, "foco": "cena", "ang": [[40.0, 3.0, 0.85, 0.8], [-44.0, 10.0, 0.8, 0.9]]},
	"grapple": {"ja": 0.99, "esp": 1.2, "antes": 2.4, "depois": 0.9, "h": 2.8, "foco": "cena", "ang": [[40.0, 4.0, 0.85, 0.8], [-44.0, 14.0, 0.8, 0.9]]},
	"fencing": {"ja": 0.6, "esp": 1.0, "antes": 1.6, "depois": 0.6, "h": 2.6, "foco": "cena", "ang": [[28.0, 3.0, 0.85, 0.8], [-30.0, 8.0, 0.75, 0.9]]},
	"field_throw": {"marco": "solta", "ja": 0.75, "esp": 0.8, "antes": 2.6, "depois": 1.3, "h": 3.0, "foco": "eu"},
	"field_jump": {"ja": 0.75, "esp": 0.8, "antes": 2.6, "depois": 0.6, "h": 3.2, "foco": "eu", "ang": [[30.0, 3.0, 0.8, 0.6], [-34.0, 6.0, 0.8, 0.9]]},
	"air": {"ja": 0.75, "esp": 0.5, "antes": 4.0, "depois": 0.4, "h": 3.4, "foco": "eu", "ang": [[24.0, 0.0, 0.8, 1.0], [-26.0, 8.0, 0.75, 1.0]]},
	"routine": {"antes": 3.0, "depois": 0.8, "h": 3.0},
	"lifting": {"antes": 3.4, "depois": 1.0, "h": 2.8, "foco": "eu", "ang": [[36.0, 2.0, 0.85, 0.0], [-40.0, 5.0, 0.7, 0.0]]},
	"skate": {"antes": 2.8, "depois": 0.8, "h": 3.2, "foco": "eu"},
	"surf": {"antes": 3.2, "depois": 0.8, "h": 4.0, "foco": "eu", "ang": [[16.0, 6.0, 0.85, 1.0]]},
	"golf": {"marco": "voo", "antes": 2.0, "depois": 1.2, "h": 2.8, "foco": "eu", "ang": [[38.0, 10.0, 0.75, 0.7], [-46.0, 13.0, 0.7, 0.9]]},
	"climb_speed": {"antes": 2.8, "depois": 0.5, "h": 3.4, "foco": "eu", "ang": [[22.0, -6.0, 0.9, 1.0], [-24.0, 8.0, 0.8, 1.0]]},
	"climb": {"antes": 2.8, "depois": 0.8, "h": 3.0, "foco": "eu", "ang": [[22.0, 0.0, 0.9, 1.0], [-24.0, 8.0, 0.8, 1.0]]},
	"sail": {"antes": 4.0, "depois": 1.0, "h": 9.0, "foco": "eu"},
	"equestrian": {"marco": "jmp", "antes": 2.4, "depois": 1.5, "h": 4.2, "foco": "eu"},
	"archery": {"antes": 1.6, "depois": 0.9, "h": 2.4, "foco": "eu", "ang": [[-30.0, 4.0, 1.0, 0.0]]},
	"shooting": {"antes": 1.6, "depois": 0.9, "h": 2.2, "foco": "eu", "ang": [[-30.0, 4.0, 1.0, 0.0]]},
	"skeet": {"antes": 1.8, "depois": 0.9, "h": 2.6, "foco": "eu", "ang": [[-30.0, 4.0, 1.0, 0.0]]},
}
## Ginásios: a câmera da abertura não passa do teto.
const COBERTO := ["swim", "air", "routine", "fight", "fencing", "grapple", "lifting", "basket", "volley", "racket", "shooting", "climb_speed", "climb", "team"]

var sport: Sport
var rep: Replay
var tela: Vinheta
var rcam: TvCam
var cfg: Dictionary = {}
var cala := false                  # esta prova é só um embrulho (pentatlo): quem transmite é cada etapa
var estado := ""                   # "", abre, replay, vencedor, resultado
var _t := 0.0                      # tempo no estado
var _cue := {}                     # replay marcado para daqui a pouco
var _clips: Array = []             # melhores lances: {v, c, tm, who}
var _marks: Array = []             # lances à espera de o trecho acabar de ser gravado
var _shots: Array = []             # planos do replay em andamento
var _shot := -1
var original_view := false
var real_time := false
var paused := false
var _jog := 0.0
var _wipe := -1.0
var _then: Callable
var _since := 99.0
var _abriu := false
var _st := ""
var _marco := -1.0                 # instante do lance de verdade (cfg "marco")
var _ocultos: Array = []           # marcas de jogo (anel do tempo certo) que não aparecem no replay
var _fim := false                  # o replay em andamento é o de encerramento
var _fechou := 0                   # 0 nada, 1 mostrando, 2 acabou
var _corte := -1
var _a0 := 0.0                     # plano do vencedor: giro e aproximação que deixam a vista livre
var _ad := 1.0
var _sobe := 0.0
var _detail: AthleteShot
var _detail_cut := -1
var entrada: Entrada              # times em fila ou finalistas nas raias
var _ent := false
var festa: Festa                  # comemoração do fim
var _aberta := false
var solta: FestaLivre              # o vencedor na mão de quem joga
var rastro: Rastro                 # caminho da bola no replay em andamento
var _para := -1.0                  # quanto falta da parada no instante do toque
var resumo := false                # os replays do intervalo levam a vinheta de melhores momentos


func _init(s: Sport) -> void:
	sport = s
	name = "Diretor"
	cfg = PADRAO.duplicate()
	cfg.merge(CFG.get(str(s.ev.get("script", "")), {}), true)


func _ready() -> void:
	rep = Replay.new(sport)
	if sport.people.size() > 12:
		rep.rate = 1.0 / 30.0
	var l := CanvasLayer.new()
	l.layer = 4
	add_child(l)
	tela = Vinheta.new()
	tela.dir = self
	l.add_child(tela)
	rcam = TvCam.new()
	add_child(rcam)
	rcam.set_meta("sem_replay", true)
	get_tree().node_added.connect(_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_added):
		get_tree().node_added.disconnect(_added)
	if Replay.rec == rep:
		Replay.rec = null
		Replay.playing = false


func _added(n: Node) -> void:
	if n is Node3D and n != self and sport.is_ancestor_of(n):
		rep.dirty()


## Vale mostrar? Só com tela e com alguém assistindo.
func on() -> bool:
	return Sport.draw_anim and not cala and (force or not Ctl.bot_on)


## 0 todos os replays, 1 só o do fim, 2 nenhum.
static func nivel() -> int:
	return int(Save.opt("replay"))


## Verdadeiro quando a transmissão cobre o placar da prova.
func no_ar() -> bool:
	return estado in ["abre", "replay", "vencedor"]


# ------------------------------------------------------------------ ganchos da prova

func record(dt: float) -> void:
	if not on() or nivel() == 2 or sport.phase == "intro" or sport.interval_active():
		return
	_since += dt
	if cfg["marco"] != "":
		var j: Variant = sport.get(cfg["marco"])
		var st: String = ("" if (j as Dictionary).is_empty() else str(cfg["marco"])) if j is Dictionary else str(sport.get("st"))
		if st != _st:
			_st = st
			if st == cfg["marco"]:
				_marco = rep.clock
	rep.record(dt, sport.cam)
	for i in range(_marks.size() - 1, -1, -1):
		var m: Dictionary = _marks[i]
		if rep.clock >= float(m["tm"]) + float(cfg["depois"]):
			_marks.remove_at(i)
			_keep(m)
	if not _cue.is_empty() and rep.clock >= float(_cue["t"]) + 14.0:
		_cue = {}                       # o jogo não parou: o lance fica para o intervalo
	if not _cue.is_empty() and rep.clock >= float(_cue["t"]) and _wipe < 0.0 and sport.cabe_replay():
		var m: Dictionary = _cue
		_cue = {}
		if sport.phase == "play" and m.has("c") and Replay.usable(m["c"]):
			_since = 0.0
			_fim = false
			var sh := _planos(m, 2)
			_cobre(func() -> void: _rola(sh))


## Um lance de tensão v (0 a 1) acabou de acontecer. quem: atleta do lance, se a prova souber.
func moment(v: float, quem: Athlete = null, action := "") -> void:
	if not on() or nivel() == 2 or sport.phase == "intro" or v < 0.45 or estado != "":
		return
	if not _marks.is_empty() and rep.clock - float(_marks[-1]["tm"]) < 0.8:
		return                          # o mesmo lance vibrou duas vezes
	var m := {"v": v, "tm": _marco if _marco >= 0.0 and rep.clock - _marco < Replay.SECS - float(cfg["antes"]) - 1.5 else rep.clock, "who": quem if quem != null else _quem()}
	if action != "":
		m["action"] = action
		m["tm"] = rep.clock
	if not _marks.is_empty() and float(_marks[-1]["tm"]) == float(m["tm"]):
		return
	_marks.append(m)
	if nivel() == 0 and v >= float(cfg["ja"]) and _cue.is_empty() and (_since > float(cfg["pausa"]) or v >= 0.97 and sport is TeamSport):
		_cue = m
		m["t"] = rep.clock + maxf(float(cfg["esp"]), float(cfg["depois"]) + 0.05)


## Há um replay na fila esperando o jogo parar?
func na_fila() -> bool:
	return not _cue.is_empty() and on()


## Os corpos em cena mudaram (novo adversário): o que estava gravado não serve mais.
func troca() -> void:
	if estado == "replay":
		return
	_clips.clear()
	_marks.clear()
	_cue = {}
	rep.clear()


## Esconde a troca dos elencos sob o mesmo corte usado pela transmissão.
## O tempo de jogo fica parado até a tarja liberar a visão do campo.
func next_match(start: Callable) -> void:
	if not on() or Hud.calm or nivel()==2 or estado!="" or _wipe>=0.0:
		start.call()
		return
	estado = "troca"
	_t = 0.0
	_cue.clear()
	_cobre(func() -> void:
		start.call()
		estado = "volta"
		_t = 0.0)


## A prova acabou; falta mostrar algo antes do resultado?
func closing() -> bool:
	if not on() or _fechou == 2:
		return false
	if _fechou == 0:
		_fechou = 1
		for m: Dictionary in _marks:
			_keep(m)
		_marks.clear()
		_cue = {}
		_fim = true
		var sh: Array = []
		if nivel() < 2:
			_clips = _clips.filter(func(m: Dictionary) -> bool: return Replay.usable(m["c"]))
			_clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["v"]) > float(b["v"]))
			if _clips.is_empty() and rep.frames.size() > 40:
				var f0: float = rep.clock - minf(3.5, Replay.SECS)
				_clips.append({"v": 0.5, "tm": rep.clock - 1.2, "who": _quem(), "c": rep.cut(f0, rep.clock)})
			if not _clips.is_empty():
				sh = _planos(_clips[0], 2)
				if _clips.size() > 1:
					sh = [sh[0]] + _planos(_clips[1], 1) if cfg["foco"] != "vencedor" else sh
		if sh.is_empty():
			_cobre(_vencedor)
		else:
			_cobre(func() -> void: _rola(sh))
	return true


## Intervalo: os dois melhores lances do tempo que acabou, antes da análise.
func melhores() -> void:
	if not on() or nivel() != 0 or estado != "":
		return
	for m: Dictionary in _marks:
		_keep(m)
	_marks.clear()
	_cue = {}
	var l := _clips.filter(func(m: Dictionary) -> bool: return Replay.usable(m["c"]))
	if l.is_empty():
		return
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["v"]) > float(b["v"]))
	var sh := _planos(l[0], 1 if l.size() > 1 else 2)
	if l.size() > 1:
		sh = sh + _planos(l[1], 1)
	_fim = false
	resumo = true
	_cobre(func() -> void: _rola(sh))


## Segura a prova parada enquanto a transmissão mostra outra coisa.
func hold(dt: float) -> bool:
	if _wipe >= 0.0:
		_wipe += dt
		if _wipe >= FECHO and _then.is_valid():
			var f := _then
			var swap := estado == "troca"
			_then = Callable()
			f.call()
			if swap:
				# Um primeiro passo sob a cobertura total leva os nós,
				# a bola e a câmera da formação para a saída de jogo.
				return false
		if _wipe >= FECHO * 2.0 + 0.1:
			_wipe = -1.0
	if sport.phase == "intro" and not _abriu:
		_abriu = true
		if on() and nivel() < 2:
			_abre()
	if estado == "" or estado == "resultado":
		return false
	_t += dt
	if estado != "replay":
		Sfx.prova(sport, 0.0)
	match estado:
		"abre": _step_abre(dt)
		"replay": _step_replay(dt)
		"vencedor": _step_vencedor(dt)
		"volta":
			# a vinheta acaba de abrir antes de a prova andar
			if _t > 0.5:
				estado = ""
				return false
			sport.cam.step(dt)
	return true


func _pulou() -> bool:
	return _t > 0.7 and _wipe < 0.0 and (Ctl.hit("ok") or Ctl.hit("a") or Ctl.hit("back"))


## A vinheta fecha, o corte acontece por baixo dela e ela abre.
func _cobre(f: Callable) -> void:
	_wipe = 0.0
	_then = f
	Sfx.vinheta("replay")


func _quem() -> Athlete:
	match str(cfg["foco"]):
		"cena": return null
		"eu":
			if sport is Duel:
				var h := (sport as Duel).home
				return h[0] if h.size() == 1 else null
			return sport.athlete_of(sport.me)
	var best: Athlete = null
	var d := 5.0
	for a in sport.ath:
		if is_instance_valid(a) and a.is_visible_in_tree():
			var q := (a.global_position + Vector3(0, 0.9, 0)).distance_to(sport.cam.at)
			if q < d:
				d = q
				best = a
	return best


func _keep(m: Dictionary) -> void:
	m["c"] = rep.cut(float(m["tm"]) - float(cfg["antes"]), float(m["tm"]) + float(cfg["depois"]))
	_clips.append(m)
	if _clips.size() > 4:
		_clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["v"]) > float(b["v"]))
		_clips.pop_back()


# ------------------------------------------------------------------ replay

## Planos de um lance: o primeiro mostra a jogada inteira a meia velocidade, o segundo chega perto e bem devagar.
func _planos(m: Dictionary, n: int) -> Array:
	var c: Dictionary = m["c"]
	var f: Array = c["f"]
	var t0 := float(f[0]["t"])
	var t1 := float(f[-1]["t"])
	var tm := clampf(float(m["tm"]), t0 + 0.2, t1 - 0.1)
	var who: Athlete = m["who"] if is_instance_valid(m["who"]) else null
	if cfg["foco"] == "vencedor" and _fechou > 0 and not sport.results.is_empty():
		var w := sport.athlete_of(sport.index_of(sport.results[0]["p"]))
		if w != null and is_instance_valid(w):
			who = w
	if who != null:
		# o plano começa quando o atleta já está em cena
		while t0 < tm - 0.8 and rep.hip(c, who.sk, t0) == null:
			t0 += 0.1
	var out: Array = []
	var ang: Array = cfg["ang"]
	for i in mini(n, ang.size()):
		var g: Array = ang[i]
		var s := {"c": c, "tm": tm, "who": who, "az": deg_to_rad(float(g[0])), "el": deg_to_rad(float(g[1])), "k": float(g[2]), "track": float(g[3]), "h": float(cfg["h"])}
		if i == 0:
			s.merge({"t0": t0, "t1": t1, "v": 0.76, "vs": 0.36, "w": 0.6})
		else:
			s.merge({"t0": maxf(t0, tm - 1.3), "t1": minf(t1, tm + 0.85), "v": 0.36, "vs": 0.2, "w": 0.45, "h": float(cfg["h"]) * 0.72})
		_direct(s,str(sport.ev.get("script","")),i)
		if who != null:
			s["specialty"] = Atributos.Specialty.describe(who.info)
		if m.get("action","") == "save":
			# Primeiro plano mostra o chute. O contraplano reduz a velocidade
			# sobre as mãos sem perder o goleiro do enquadramento.
			s["call"] = "replay_save"
			s["angle"] = "DEFESA" if i == 0 else "REAÇÃO"
			s["contact"] = true
			s["h"] = 6.6 if i == 0 else 3.3
			s["el"] = deg_to_rad(17.0 if i == 0 else 8.0)
			s["track"] = 0.92
			s["vs"] = 0.38 if i == 0 else 0.17
		elif i == 0 and sport is TeamSport and f[0].has("ball") and f[-1].has("ball"):
			var travel := (f[0].ball as Vector3).distance_to(f[-1].ball)
			if travel > 8.0:
				s["call"] = "replay_pass"
				s["angle"] = "JOGADA"
				s["h"] = clampf(4.8 + travel*0.11,float(cfg.h),8.6)
				s["el"] = maxf(float(s.el),deg_to_rad(15.0))
				s["track"] = 0.94
		out.append(s)
	return out


## O primeiro plano dá contexto. A segunda passagem isola o gesto.
## O instante decisivo continua sendo o registrado pela própria prova.
static func _direct(s: Dictionary, kind: String, angle: int) -> void:
	var detail := angle > 0
	s["angle"] = "DETALHE" if detail else "GERAL"
	match kind:
		"race_track","race_pace","swim","boat_race","climb_speed":
			s.angle = "CHEGADA" if not detail else "DETALHE"
			s.w = 0.29 if detail else 0.43
			s.v = 0.49 if detail else 0.88
			s.vs = 0.16 if detail else 0.31
			if detail:
				s.track = 1.0
				s.h = maxf(2.25,float(s.h)*0.86)
		"fight","grapple","fencing","racket","field_throw","golf","archery","shooting","skeet":
			s.angle = "GESTO" if detail else "AÇÃO"
			s.w = 0.22 if detail else 0.32
			s.vs = 0.14 if detail else 0.29
			s.v = 0.47 if detail else 0.82
		"air","routine","field_jump","equestrian","skate","surf","lifting":
			s.angle = "TÉCNICA" if detail else "SEQUÊNCIA"
			s.w = 0.44 if detail else 0.63
			s.vs = 0.23 if detail else 0.42
			s.track = maxf(0.87,float(s.track)) if kind != "lifting" else s.track
			# Reserva o espaço do aparelho e das extremidades.
			s.h = maxf(float(s.h),3.6 if kind == "equestrian" else 2.82)
		"basket","volley","rugby","team","flag","baseball","cricket":
			s.angle = "DETALHE" if detail else "JOGADA"
			s.w = 0.32 if detail else 0.47
			s.v = 0.44 if detail else 0.87
			s.vs = 0.18 if detail else 0.37
			s.track = maxf(float(s.track),0.88)


func _rola(sh: Array) -> void:
	estado = "replay"
	original_view = false
	real_time = false
	_shots = sh
	_shot = -1
	_ocultos = ["spot", "mark", "ring"].map(func(n: String) -> Variant: return sport.get(n)).filter(func(n: Variant) -> bool: return n is Node3D and (n as Node3D).visible)
	sport.hud.clear_msgs()
	Sfx.cena("replay")
	Locutor.replay_open(sport,str(sh[0].get("call","replay")),sh.size() > 1)
	_tira_rastro()
	_proximo()


func _tira_rastro() -> void:
	if rastro != null and is_instance_valid(rastro):
		rastro.queue_free()
	rastro = null


func _proximo() -> void:
	paused = false
	_jog = 0.0
	_shot += 1
	_t = 0.0
	if _shot >= _shots.size():
		_shot -= 1
		_cobre(_acaba)
		return
	var s: Dictionary = _shots[_shot]
	if rastro == null or _shot > 0 and not is_same(s["c"], _shots[_shot - 1]["c"]):
		_tira_rastro()
		rastro = Rastro.make(sport, s["c"], float(s["tm"]))
		add_child(rastro)
	_para = 0.62 if _shot == 0 and rastro.ok and bool(Save.opt("rastro")) and not Hud.calm and rastro.ta > float(s["t0"]) + 0.25 else -1.0
	if _shot > 0 and is_same(s["c"], _shots[_shot-1]["c"]) and not original_view:
		Locutor.bridge("angle", 55.0)
	rep.begin(s["c"])
	rep.rewind()
	s["t"] = s["t0"]
	s["f"] = _foco(s, float(s["tm"]))
	s["fa"] = _foco(s, float(s["t0"]))
	# de onde a câmera ao vivo via o lance: os ângulos do replay giram em volta disso
	var l := Replay.look_at(s["c"], float(s["tm"]))
	var d: Vector3 = (l[1] as Vector3) - (l[0] as Vector3)
	s["d"] = Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.5 else Vector3(0, 0, 1)
	s["r"] = clampf(d.length() * float(s["k"]), float(s["h"]) * 1.15, float(s["h"]) * 4.5)
	s["az"] = _desvia(s)
	rep.seek(s["c"], float(s["t0"]), 1.0, false)
	rcam.make_current()
	_quadro(s, 0.0, 0.0)


## Giro do plano, em torno do pedido, em que ninguém fica entre a câmera e o lance nem colado na lente.
func _desvia(s: Dictionary) -> float:
	var az: float = s["az"]
	var gente: Array[Vector3] = []
	for k in _corpos():
		if s["who"] == null or not is_instance_valid(s["who"]) or k != (s["who"] as Athlete).sk:
			for t: float in [s["tm"], (float(s["t0"]) + float(s["tm"])) * 0.5]:
				var h: Variant = rep.hip(s["c"], k, t)
				if h != null:
					gente.append(h)
	var f: Vector3 = s["f"]
	var sg := signf(az)
	var e := _livre(gente, _moveis(), f, 1.1, [1.0], func(o: float, k: float) -> Vector3:
		return f + (s["d"] as Vector3).rotated(Vector3.UP, az + o * sg) * float(s["r"]) * k * cos(float(s["el"])) + Vector3.UP * float(s["r"]) * k * sin(float(s["el"])))
	return clampf(e.x, -float(cfg["gira"]), float(cfg["gira"])) * sg + az


## Todos os esqueletos em cena, de atletas e de juízes.
func _corpos() -> Array:
	return sport.find_children("*", "Skeleton3D", true, false).filter(func(k: Node3D) -> bool: return k.is_visible_in_tree())


## Caixas dos objetos que podem tapar a vista: placar, cadeira do juiz, traves. As grandes demais são o próprio lugar.
func _moveis() -> Array[AABB]:
	var o: Array[AABB] = []
	for m: MeshInstance3D in sport.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh == null or m.skin != null or m.transparency > 0.5:
			continue
		var b := m.global_transform * m.get_aabb()
		var g := maxf(b.size.x, b.size.z)
		if b.size.y > 0.35 and b.size.y < 7.0 and g > 0.12 and g < 5.0 and b.get_center().y > 0.2:
			o.append(b)
	return o


## Menor desvio que deixa a vista de f livre: (giro em radianos, vezes a distância, quanto ainda atrapalha). pos(giro, vezes) diz onde a câmera
## ficaria; quem está a menos de `junto` metros de f faz parte do lance.
static func _livre(gente: Array[Vector3], moveis: Array[AABB], f: Vector3, junto: float, perto: Array, pos: Callable) -> Vector3:
	var melhor := Vector3(0.0, 1.0, 0.0)
	var menor := INF
	for z: float in perto:
		for o: float in [0.0, 0.2, -0.2, 0.4, -0.4, 0.62, -0.62, 0.85, -0.85, 1.15, -1.15]:
			var p: Vector3 = pos.call(o, z)
			var custo := absf(o) * 0.35 + (1.0 - z) * 0.5
			var v := f - p
			var L := v.length()
			for g in gente:
				var u := (g - p).dot(v) / (L * L)
				if u < -0.05 or g.distance_to(f) < junto or u > 1.0:
					continue                    # atrás da câmera, atrás do lance ou dentro dele
				var q := g - p - v * u
				# o corpo é uma coluna: a altura conta menos do que o lado
				var lado := Vector2(q.x, q.z).length()
				if absf(q.y) < 1.2:
					custo += clampf((0.75 - lado) / 0.35, 0.0, 1.0) * (1.6 if u < 0.35 else 1.0)
			var fim := p + v * maxf(0.0, 1.0 - 0.9 / L)
			for b in moveis:
				if b.grow(0.25).has_point(p):
					custo += 2.0
				elif b.grow(0.1).intersects_segment(p, fim):
					custo += 0.9
			if custo < menor - 0.001:
				menor = custo
				melhor = Vector3(o, z, custo)
	return melhor


## O que o plano acompanha no instante t: o atleta do lance ou o ponto que a câmera ao vivo olhava.
func _foco(s: Dictionary, t: float) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for k in 5:
		var q := clampf(t + (k - 2) * 0.07, float(s["t0"]), float(s["t1"]))
		var sample := Replay.look_at(s["c"], q)
		var p: Vector3 = sample[0]
		if s["who"] != null and is_instance_valid(s["who"]):
			var h: Variant = rep.hip(s["c"], (s["who"] as Athlete).sk, q, sample[3])
			if h != null:
				p = (h as Vector3) + Vector3(0, 0.12, 0)
		var frame: Dictionary = s.c.f[sample[3]]
		if frame.has("ball"):
			var delta := Replay.ball_at(s.c,sample[3],q) - p
			if s.get("contact",false):
				# Leitura da trajetória gravada, inclusive se o jogador retroceder.
				var near := 1.0-smoothstep(0.05,0.45,absf(q-float(s.tm)))
				var reach := float(s.h)*(0.30+0.45*(1.0-near))
				# o goleiro só interessa quando a bola chega: antes disso o plano acompanha a jogada
				var jogada := smoothstep(0.40, 1.05, float(s.tm)-q) * smoothstep(3.0, 8.0, delta.length())
				p += delta.limit_length(reach)*(0.49+0.44*(1.0-near)) * (1.0-jogada) + delta * jogada
			elif s["who"] == null:
				p += delta.limit_length(float(s.h)*0.40)*0.64
			elif sport is TeamSport:
				# quem decide o lance ainda está longe da bola: o plano vem com a jogada e chega nele a tempo
				p += delta * smoothstep(0.35, 1.0, float(s.tm)-q) * smoothstep(4.0, 9.0, delta.length())
		sum += p
		n += 1
	return sum / n


func _quadro(s: Dictionary, u: float, dt: float) -> void:
	for n: Node3D in _ocultos:
		n.visible = false
	if original_view:
		Replay.original(s["c"], float(s["t"]), rcam)
		return
	var f := _foco(s, float(s["t"]))
	if u <= 0.0:
		s["fa"] = f
	else:
		s["fa"] = (s["fa"] as Vector3).lerp(f, 1.0 - exp(-14.0 * dt))
	f = s["fa"]
	# A lente olha um pouco à frente da corrida. O ganho se anula
	# no impacto. Os pontos vêm do próprio replay, inclusive ao retroceder.
	var calm := Hud.calm or TvCam.steady
	var travel := smoothstep(0.0, 1.0, u)
	if not calm and s["who"] != null and is_instance_valid(s["who"]):
		var next := minf(float(s["t1"]), float(s["t"]) + 0.13)
		var future: Variant = rep.hip(s["c"], (s["who"] as Athlete).sk, next)
		if future is Vector3:
			var lead := (future as Vector3) - f
			lead.y = 0.0
			var space := smoothstep(0.04, 0.35, absf(float(s["t"]) - float(s["tm"])))
			f += lead.limit_length(float(s["h"]) * 0.11) * space
	var az: float = float(s["az"]) + (0.0 if calm else lerpf(-0.07, 0.07, travel) * signf(float(s["az"])))
	var el: float = s["el"]
	var r: float = float(s["r"]) * (1.0 if calm else lerpf(1.04, 0.95, travel))
	var c: Vector3 = (s["f"] as Vector3).lerp(f, float(s["track"]))
	var p := c + (s["d"] as Vector3).rotated(Vector3.UP, az) * r * cos(el) + Vector3.UP * r * sin(el)
	p.y = maxf(p.y, sport.cam.pos.y * 0.0 + _chao(s) + 0.45)
	var L := p.distance_to(f)
	rcam.foco = L
	rcam.abertura = 1.5
	rcam.mao = 0.0 if Hud.calm else 1.0
	rcam.place(p, f, clampf(rad_to_deg(2.0 * atan(float(s["h"]) * 0.5 / maxf(L, 0.5))), 7.0, 58.0), dt)


## Altura do chão perto do lance: o pé do atleta mais baixo. Sem atleta, o zero da cena.
func _chao(s: Dictionary) -> float:
	if s["who"] != null and is_instance_valid(s["who"]):
		return minf((s["who"] as Athlete).global_position.y, (s["f"] as Vector3).y - 0.6)
	return minf(0.0, (s["f"] as Vector3).y - 0.5)


## Na pausa, um toque anda uma amostra gravada. Mantendo a seta
## pressionada, a leitura contínua começa depois de um breve intervalo.
func _transport(s: Dictionary, dt: float) -> bool:
	if Ctl.hit("x"):
		paused = not paused
	var before := float(s.t)
	var next := before
	var dir := int(Ctl.held("right"))-int(Ctl.held("left"))
	if Ctl.hit("l"):
		next = float(s.t0)
		paused = false
	elif Ctl.hit("r"):
		next = float(s.tm)
		paused = true
	elif dir != 0:
		if Ctl.hit("right") or Ctl.hit("left"):
			_jog = 0.0
			next += dir*(rep.rate if paused else 0.40)
		else:
			_jog += dt
			if _jog > 0.25:
				next += dir*dt*(0.72 if paused else 1.85)
	else:
		_jog = 0.0
	s.t = clampf(next,float(s.t0),float(s.t1))
	return not is_equal_approx(before,float(s.t))


func _step_replay(dt: float) -> void:
	var s: Dictionary = _shots[_shot]
	# a velocidade cai chegando ao lance e volta depois dele
	var near := 1.0 - smoothstep(float(s["w"]) * 0.5, float(s["w"]) * 1.3, absf(float(s["t"]) - float(s["tm"])))
	var moved := false
	if not Ctl.bot_on and _wipe < 0.0:
		moved = _transport(s,dt)
		if Ctl.hit("cam"):
			original_view = not original_view
			s["fa"] = _foco(s, float(s["t"]))
		if Ctl.hit("y"):
			real_time = not real_time
	var v := 1.0 if real_time else lerpf(float(s["v"]), float(s["vs"]), near)
	# a imagem para por um instante no toque que decidiu o lance
	if _para > 0.0 and not moved and not real_time and float(s["t"]) >= rastro.ta:
		_para -= dt
		v = 0.001
	if paused:
		v = 0.0
	s["vel"] = v
	if not moved:
		s["t"] = minf(float(s["t"]) + dt * v, float(s["t1"]))
	rep.seek(s["c"],float(s["t"]),v,not paused and not moved)
	if moved:
		s.fa = _foco(s,float(s.t))
	if v>0.0 or moved:
		for a in sport.ath:
			if is_instance_valid(a):
				(a as Athlete).moved(dt*v if not moved else rep.rate)
	var u := (float(s["t"]) - float(s["t0"])) / maxf(0.01, float(s["t1"]) - float(s["t0"]))
	_quadro(s,u,0.0 if paused or moved else dt)
	rastro.mostra(float(s["t"]), not original_view and bool(Save.opt("rastro")))
	Sfx.crowd(0.12 if paused else 0.28)
	if _wipe >= 0.0 and _then.is_valid():
		return
	if _pulou():
		_cobre(_acaba)
	elif paused or moved:
		return
	elif u >= 1.0:
		_proximo()
	elif _shot == _shots.size() - 1 and (float(s["t1"]) - float(s["t"])) / v < FECHO:
		_cobre(_acaba)


func _acaba() -> void:
	Locutor.replay_end()
	_tira_rastro()
	paused = false
	rep.restore()
	for n: Node3D in _ocultos:
		n.visible = true
	_ocultos = []
	_shots = []
	Sfx.cena("")
	if _fim:
		_vencedor()
		return
	if not resumo:
		sport.depois_do_replay()
	resumo = false
	estado = "volta"
	_t = 0.0
	sport.cam.make_current()


## Situação do replay para a tela: [velocidade, nome, país].
func legenda() -> Array:
	if estado != "replay" or _shot < 0 or _shot >= _shots.size():
		return []
	var s: Dictionary = _shots[_shot]
	var i: Dictionary = (s["who"] as Athlete).info if s["who"] != null and is_instance_valid(s["who"]) else {}
	return [float(s.get("vel", 1.0)), Person.full(i) if i.has("sobrenome") else "", str(i.get("pais", ""))]


# ------------------------------------------------------------------ vencedor

func _vencedor() -> void:
	estado = "vencedor"
	_t = 0.0
	rcam.make_current()
	var w := campeao()
	if w == null:
		_encerra()
		return
	var lugar := _lugar(w)
	if w.can_react() and not w.festa and not (sport is TeamSport and w.reacting()):
		w.celebrate(lugar, maxi(2, sport.people.size()), sport.effort())
	festa = Festa.new()
	_aberta = false
	if not Hud.calm:
		festa.begin(sport, w)
	solta = null
	if not Hud.calm and FestaLivre.cabe(sport, w, lugar):
		solta = FestaLivre.new()
		solta.begin(sport, w)
	Sfx.vinheta("vencedor")
	if lugar == 1:
		Locutor.bridge("winner")
	_mira(w)
	_detail_cut = -1
	if not festa.camera(rcam, 0.0, 0.0):
		_plano_final(w, 0.0)


## Quem aparece no plano final: o vencedor, se estiver em cena; senão, o atleta do jogador.
func campeao() -> Athlete:
	if sport is Duel and sport.cup != null and sport.stage not in ["f","b"]:
		return sport.athlete_of(sport.me)
	for r: Dictionary in ([sport.results[0]] if not sport.results.is_empty() else []) + [{"p": sport.P()}]:
		var a := sport.athlete_of(sport.index_of(r["p"]))
		if a != null and is_instance_valid(a) and a.is_visible_in_tree():
			return a
	return null


## Colocação (1 em diante) de quem está no plano final.
func _lugar(w: Athlete) -> int:
	for i in sport.results.size():
		var p: Dictionary = sport.results[i]["p"]
		if sport.athlete_of(sport.index_of(p)) == w or is_same(p, w.info):
			return i + 1
	if sport is Duel and (sport as Duel).home.has(w):
		for i in sport.results.size():
			if is_same(sport.results[i]["p"], sport.P()):
				return i + 1
	return 1


## Escolhe de que lado chegar no vencedor, sem juiz nem adversário na frente.
func _mira(a: Athlete) -> void:
	var gente: Array[Vector3] = []
	for k: Skeleton3D in _corpos():
		if k != a.sk:
			gente.append(k.global_transform * k.get_bone_pose_position(0))
	_a0 = 0.0
	var x := a.global_transform
	var hp := x * a.sk.transform * a.sk.get_bone_pose_position(0)
	var fw := Vector3(x.basis.z.x, 0, x.basis.z.z).normalized()
	var e := _livre(gente, _moveis(), hp, 0.3, [1.0, 0.75, 0.55], func(o: float, k: float) -> Vector3: return hp + fw.rotated(Vector3.UP, 0.42 + o) * 4.1 * k)
	_a0 = e.x
	_ad = e.y
	_sobe = 0.0
	if e.z > 0.75:                      # cercado de gente: olha por cima das cabeças
		_a0 = 0.0
		_ad = 1.0
		_sobe = 1.7


## Plano médio que chega devagar, girando em volta do atleta.
func _perto(a: Athlete, u: float, dt: float) -> void:
	var x := a.global_transform
	var hp := x * a.sk.transform * a.sk.get_bone_pose_position(0)
	var fw := Vector3(x.basis.z.x, 0, x.basis.z.z).normalized()
	var p := hp + fw.rotated(Vector3.UP, _a0 + lerpf(0.62, 0.22, smoothstep(0.0, 1.0, u))) * lerpf(4.6, 3.7, u) * _ad + Vector3(0, lerpf(0.05, 0.42, u) + float(cfg["alto"]) + _sobe, 0)
	p.y = maxf(p.y, x.origin.y + 0.4)
	# A altura do rosto muda com a estatura e a postura após a chegada.
	# O plano termina com os olhos no terço de cima, sem perder o peito.
	var eyes := (a.bone_pos(Athlete.Bn.OLHO_D) + a.bone_pos(Athlete.Bn.OLHO_E)) * 0.5
	var height := clampf(a.height() / 1.75, 0.80, 1.26)
	var close := smoothstep(0.18, 1.0, u) if not Hud.calm and not TvCam.steady else 0.0
	var target := hp.lerp(eyes, lerpf(0.60, 0.76, close))
	var span := lerpf(1.98, 1.32, close) * height + _sobe * 0.21
	rcam.foco = p.distance_to(eyes)
	rcam.abertura = 1.18
	rcam.mao = 0.0 if Hud.calm else 0.66
	var angle := rad_to_deg(2.0 * atan2(span * 0.5, maxf(0.45, p.distance_to(target))))
	rcam.place(p, target, clampf(angle, 10.0, 54.0), dt)


## Usa o tempo do plano original. Não muda o relógio, os replays ou
## o estado da prova. Em movimento reduzido fica um único plano estável.
func _plano_final(w: Athlete, dt: float) -> void:
	var cut := int(_t >= REACAO)
	if cut != _detail_cut:
		_detail_cut = cut
		_detail = AthleteShot.new()
		if _lugar(w) != 1 or not _detail.begin(self, w, false, cut == 1, _t):
			_detail = null
	if _detail != null and _detail.subject == w and _detail.show(rcam, _t, REACAO if cut == 0 else 4.4 - REACAO, dt):
		return
	_perto(w, 0.48 if Hud.calm else clampf(_t / 5.0, 0, 1), dt)


func _step_vencedor(dt: float) -> void:
	if festa != null:
		festa.step(_t, dt)
	_vivos(dt)
	var w := campeao()
	if w != null and solta != null and _t > 0.6 and (solta.ativo or _wipe < 0.0):
		if not solta.ativo and festa != null and festa.conjunto() and not _aberta and (Ctl.dir.length() > 0.4 or FestaLivre.BOTOES.keys().any(func(b: String) -> bool: return Ctl.hit(b))):
			_aberta = true
			festa.abre(w)
		if solta.step(rcam, dt):
			festa = null
			solta.camera(rcam, dt)
			Sfx.crowd(0.95)
			Stage.hype(1.0)
			if solta.fim() or _pulou():
				_encerra()
			return
	if w != null and not (festa != null and festa.camera(rcam, _t, dt)):
		if festa != null and festa.conjunto() and not _aberta:
			_aberta = true
			festa.abre(w)
			_vivos(0.0)
			_mira(w)
		_plano_final(w, dt)
	Sfx.crowd(0.95)
	Stage.hype(0.95)
	if w == null or _t > (festa.dur if festa != null else 4.4) or _pulou():
		_encerra()


func _encerra() -> void:
	_detail = null
	_fechou = 2
	estado = "resultado"
	Sfx.music("resultado", 0.8)
	_t = 0.0
	_corte = -1


func _vivos(dt: float) -> void:
	for a in sport.ath:
		if is_instance_valid(a) and a.visible:
			a.advance(dt)


## Depois do resultado a prova não recebe mais passos: a mesa mantém os atletas vivos e troca de plano sozinha.
func _process(dt: float) -> void:
	if estado != "resultado" or not on() or _fechou != 2 or not sport._done_sent:
		return
	dt = minf(dt, 0.05)
	_t += dt
	_vivos(dt)
	var n := int(_t / 7.0) % 2
	var u := fmod(_t, 7.0) / 7.0
	var w := campeao()
	if n == 0 and w != null:
		_perto(w, u, dt)
	else:
		_geral(0.35 + 0.65 * u, 1.0, dt)


# ------------------------------------------------------------------ abertura

func _abre() -> void:
	_detail_cut = -1
	_detail = null
	estado = "abre"
	_t = 0.0
	_corte = -1
	rcam.make_current()
	Sfx.vinheta("abertura")
	entrada = Entrada.new()
	_ent = false
	_step_abre(0.0)


## Tempo da abertura sem contar a entrada em cena: é por ele que o retrato e a tarja do atleta se guiam.
func t_abre() -> float:
	var fim := entrada.dur if entrada != null else 0.0
	return _t if _t < Portrait.POSE else maxf(Portrait.POSE, _t - fim)


func na_entrada() -> bool:
	return estado == "abre" and _ent and entrada.tipo != "" and _t >= Portrait.POSE and _t < Portrait.POSE + entrada.dur


## Vista aérea que desce sobre o local da prova (u 0 no alto, 1 perto), partindo do enquadramento que a prova escolheu.
func _geral(u: float, k: float, dt: float) -> void:
	sport._intro_cam(0.5)
	var at := sport.cam.at
	var d := sport.cam.pos - at
	var D := clampf(Vector2(d.x, d.z).length(), 6.0, 40.0)
	var f := Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.1 else Vector3(0, 0, 1)
	var e := smoothstep(0.0, 1.0, u)
	var dentro := str(sport.ev.get("script", "")) in COBERTO
	var r := D * (lerpf(1.25, 0.95, e) if dentro else lerpf(2.3, 1.25, e)) * k
	var h := D * (lerpf(0.55, 0.26, e) if dentro else lerpf(1.15, 0.34, e)) * k + 1.0
	if dentro:
		h = minf(h, 8.5)
	rcam.foco = -1.0
	rcam.abertura = 0.0
	rcam.mao = 0.0 if Hud.calm else 0.4
	rcam.place(at + f.rotated(Vector3.UP, lerpf(-0.42, 0.06, e)) * r + Vector3.UP * h, at + Vector3(0, 0.4, 0), 44.0, dt)


func _step_abre(dt: float) -> void:
	_vivos(dt)
	Sfx.crowd(0.55)
	var a := sport.portrait.athlete(sport, sport.me)
	var c1 := Portrait.POSE if a != null else 3.0
	var c2 := Portrait.END if a != null else c1
	if a != null and _t >= c1 and not _ent:
		_ent = true
		if _detail != null:
			_detail.stop()
			_detail = null
		entrada.begin(sport)
	var tt := t_abre()
	if na_entrada():
		var te := _t - Portrait.POSE
		entrada.step(te, dt)
		entrada.camera(rcam, te, dt)
	elif _ent and entrada.tipo != "":
		entrada.end()
		sport.portrait.present(sport, rcam, a, tt, dt)
	elif _t < c1:
		if a != null and _t >= ENTRADA and _detail_cut < 0:
			_detail_cut = 0
			_detail = AthleteShot.new()
			if not _detail.begin(self, a, true, false, _t):
				_detail = null
		if _detail == null or not _detail.show(rcam, _t, c1 - ENTRADA, dt):
			_geral(0.54 if Hud.calm else 0.12 + 0.80 * _t / c1, 1.0, dt)
	elif tt < c2:
		_detail = null
		sport.portrait.present(sport, rcam, a, tt, dt)
	var skipped := _t > 0.35 and (Ctl.hit("a") or Ctl.hit("ok"))
	if tt >= c2 or skipped:
		if skipped and Sfx._live() and Sfx.I.locutor != null:
			Sfx.I.locutor.close_segment("entrada")
		if entrada != null:
			entrada.end()
		if _detail != null:
			_detail.stop()
		_detail = null
		sport.portrait.stop()
		estado = ""
		sport.cam.make_current()
		sport._intro_cam(0.0)
		sport.cam.cut(sport.cam.pos, sport.cam.at, sport.cam.zoom)
