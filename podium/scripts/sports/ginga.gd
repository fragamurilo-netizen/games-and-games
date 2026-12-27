class_name Ginga
extends RefCounted
## Futebol de rua dentro da regra do salão e da areia. Cada drible perto de um marcador enche a barra do time; emendar um
## no outro sem perder a bola multiplica, repetir o mesmo rende menos. Barra cheia: por nove segundos o time joga no embalo,
## com chute mais limpo, domínio mais curto e leitura melhor. Perder a bola desfaz a sequência.

const VALOR := {"canetas": 0.26, "chapeus": 0.22, "roletas": 0.17, "elastico": 0.17, "calcanhar": 0.14, "croquetas": 0.10, "pisadas": 0.09,
	"pedaladas": 0.08, "puxada_v": 0.09, "tabelas": 0.13, "dribles": 0.05, "adiantadas": 0.04}
const NOME := {"canetas": "CANETA", "chapeus": "CHAPÉU", "roletas": "ROLETA", "elastico": "ELÁSTICO", "calcanhar": "CALCANHAR", "croquetas": "CROQUETA",
	"pisadas": "PISADA", "pedaladas": "PEDALADA", "puxada_v": "PUXADA EM V", "tabelas": "TABELA", "dribles": "CORTE", "adiantadas": "TOQUE LONGO"}
const DURA := 9.0
const EMENDA := 3.6                # segundos entre um drible e o próximo para a sequência valer

var s: TeamSport
var nivel := [0.0, 0.0]
var embalo := [0.0, 0.0]           # quanto falta do embalo de cada time
var seq := [0, 0]
var _t := [-9.0, -9.0]
var _feitos: Array = [[], []]
var _txt := ""
var _txt_t := -9.0


func _init(esporte: TeamSport) -> void:
	s = esporte


## Chamado pela contagem de lances: todo drible já passa por ela.
func lance(k: String, lado: int) -> void:
	if not VALOR.has(k) or s.st != "jogo":
		return
	# "dribles" vem junto do nome de cada drible especial: conta só quando foi um corte comum
	var agora := s.t - float(_t[lado])
	if k != "dribles" and _feitos[lado].size() > 0 and _feitos[lado][-1] == "dribles" and agora < 0.02:
		_feitos[lado].pop_back()
		seq[lado] = maxi(0, int(seq[lado]) - 1)
	elif k == "dribles" and agora < 0.02:
		return
	if agora > EMENDA:
		seq[lado] = 0
		_feitos[lado].clear()
	var quem: Mover = s.own if s.own != null and int(s.own.data["s"]) == lado else s.last
	var perto := 9.0
	if quem != null:
		for o: Mover in s.M[1 - lado]:
			perto = minf(perto, o.dist(quem.p))
	var repete: int = _feitos[lado].count(k)
	seq[lado] = int(seq[lado]) + 1
	_feitos[lado].append(k)
	_t[lado] = s.t
	var ganho := float(VALOR[k]) * lerpf(1.0, 0.30, smoothstep(2.4, 4.6, perto)) * pow(0.55, repete) * (1.0 + 0.22 * minf(float(seq[lado]) - 1.0, 4.0))
	if float(embalo[lado]) <= 0.0:
		nivel[lado] = minf(1.0, float(nivel[lado]) + ganho)
	if lado == 0:
		_txt = str(NOME[k]) if int(seq[lado]) < 2 else "%d EM SEQUÊNCIA" % int(seq[lado])
		_txt_t = s.t
	if int(seq[lado]) >= 3:
		s.hype = maxf(s.hype, minf(1.0, 0.45 + 0.12 * float(seq[lado])))
		if quem != null:
			s.crowd_reaction(quem.p, 0.7)
	if float(nivel[lado]) >= 1.0:
		nivel[lado] = 0.0
		embalo[lado] = DURA
		s._stat("embalos", lado)
		s.hype = 1.0
		s.cheer(0.9)
		s.hud.pop("NO EMBALO!" if lado == 0 else "ELES ESTÃO NO EMBALO", Hud.GOLD if lado == 0 else Hud.CORAL, Vector2(s.hud.W * 0.5, s.hud.H * 0.30), 1.3)
		if lado == 0:
			Ctl.rumble(0.4, 0.3, 0.25)


func perdeu(lado: int) -> void:
	seq[lado] = 0
	_feitos[lado].clear()
	_t[lado] = -9.0
	nivel[lado] = maxf(0.0, float(nivel[lado]) - 0.07)


func gol(lado: int) -> void:
	nivel[lado] = minf(0.96, float(nivel[lado]) + 0.20)


func passo(dt: float) -> void:
	for lado in 2:
		if float(embalo[lado]) > 0.0 and s.st == "jogo":
			embalo[lado] = maxf(0.0, float(embalo[lado]) - dt)


func bonus(lado: int, acao: String) -> float:
	if float(embalo[lado]) <= 0.0:
		return 0.0
	return {"conducao": 0.20, "finalizacao": 0.22, "passe": 0.16, "visao": 0.18}.get(acao, 0.0) as float


func desenha(h: Hud) -> void:
	# em cima da ficha de cada lado: a barra enche, e no embalo ela vira ouro e vai se esvaziando
	var larg := 210.0
	var y := h.H - 112.0
	for lado in 2:
		var x := 48.0 if lado == 0 else h.W - 48.0 - larg
		var no_embalo := float(embalo[lado]) > 0.0
		var cheio := clampf(float(embalo[lado]) / DURA if no_embalo else float(nivel[lado]), 0.0, 1.0)
		var cor := Hud.GOLD if no_embalo else (Hud.TEAL if lado == 0 else Hud.CORAL)
		h.draw_rect(Rect2(x, y, larg, 8.0), Color(Hud.NAVY, 0.78))
		h.draw_rect(Rect2(x if lado == 0 else x + larg * (1.0 - cheio), y, larg * cheio, 8.0), cor)
		h.text(Vector2(x if lado == 0 else x + larg, y - 13.0), "EMBALO" if no_embalo else "GINGA", 18, cor if no_embalo else Hud.WHITE, "texto_forte", -1 if lado == 0 else 1, 4)
	if s.t - _txt_t < 1.8 and s.st == "jogo":
		h.text(Vector2(48.0, y - 38.0), _txt, 23, Hud.WHITE, "texto_forte", -1, 5)
