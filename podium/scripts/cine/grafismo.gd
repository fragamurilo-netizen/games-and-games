class_name Grafismo
extends RefCounted
## Cartões que entram e saem no canto durante a disputa, como numa transmissão: autor do gol e velocidade do chute,
## sequência de pontos, números do jogo na hora calma, saque mais rápido e velocidade de quem corre.
## Só lê a prova. Uma peça por vez; a mais importante corta a fila.

const LADO := 48.0
const TOPO := 184.0
const LARG := 372.0
## Números de cada esporte de time, na ordem em que aparecem: [chave das estatísticas, título, é porcentagem?]
const NUM := {
	"team": [["posse", "POSSE DE BOLA", true], ["chutes", "FINALIZAÇÕES", false], ["completos", "PASSES CERTOS", false], ["roubos", "ROUBADAS DE BOLA", false], ["defesas", "DEFESAS", false], ["pressao_alta", "RETOMADAS NO ATAQUE", false], ["carrinhos_limpos", "CARRINHOS CERTOS", false]],
	"basket": [["cestas", "CESTAS DE QUADRA", false], ["rebotes", "REBOTES", false], ["tri_ok", "DE TRÊS PONTOS", false], ["roubos", "ROUBADAS DE BOLA", false], ["tocos", "TOCOS", false]],
	"rugby": [["posse", "POSSE DE BOLA", true], ["completos", "PASSES CERTOS", false], ["roubos", "BOLAS RECUPERADAS", false]],
	"flag": [["completos", "PASSES COMPLETOS", false], ["roubos", "INTERCEPTAÇÕES", false]],
}
const UNID := {"volley": "PONTOS", "racket": "PONTOS", "basket": "PONTOS", "fencing": "TOQUES", "fight": "PONTOS", "grapple": "PONTOS"}

var _c := {}                       # cartão no ar: {tipo, t, dur, ...}
var _fila: Array = []
var _pts := [0, 0]
var _seq := [0, 0]
var _calma := 0.0
var _i := 0
var _saque := 0.0
var _gols: Array = []              # [{s, nome, min}]
var _fase := ""


func limpa() -> void:
	_c = {}
	_fila.clear()
	_pts = [0, 0]
	_seq = [0, 0]
	_gols.clear()
	_calma = 0.0
	_saque = 0.0


## Gol: quem fez, o minuto e a velocidade da bola ao cruzar a linha (m/s).
func gol(lado: int, quem: Dictionary, minuto: String, v: float, contra := false) -> void:
	_gols.append({"s": lado, "nome": str(quem.get("sobrenome", "")), "min": minuto})
	var meus := _gols.filter(func(g: Dictionary) -> bool: return g["s"] == lado and g["nome"] == str(quem.get("sobrenome", ""))).size()
	_mostra({"tipo": "gol", "dur": 6.2, "s": lado, "p": quem, "min": minuto, "v": v * 3.6, "n": 0 if contra else meus, "contra": contra}, true)


## O vídeo anulou o último gol deste lado.
func tira_gol(lado: int) -> void:
	for i in range(_gols.size() - 1, -1, -1):
		if int(_gols[i]["s"]) == lado:
			_gols.remove_at(i)
			break
	if str(_c.get("tipo", "")) == "gol":
		_c = {}


func _mostra(c: Dictionary, ja := false) -> void:
	c["t"] = 0.0
	if _c.is_empty() or ja:
		_c = c
	elif _fila.size() < 2:
		_fila.append(c)


func step(s: Sport, dt: float) -> void:
	if not _c.is_empty():
		_c["t"] = float(_c["t"]) + dt
		if float(_c["t"]) >= float(_c["dur"]):
			_c = _fila.pop_front() if not _fila.is_empty() else {}
	if s.phase != "play" or not s is Duel:
		return
	var d := s as Duel
	if _fase != d.stage:
		_fase = d.stage
		limpa()
	if not d.live:
		return
	var sc := str(s.ev.get("script", ""))
	_sequencia(d, sc)
	if sc == "racket":
		_mais_rapido(d)
	if NUM.has(sc):
		_calma += dt
		if _calma > 24.0 and _c.is_empty():
			_calma = 0.0
			_numero(d, sc)


## Três pontos ou mais seguidos do mesmo lado.
func _sequencia(d: Duel, sc: String) -> void:
	for k in 2:
		var n := int(d.pts[k]) if d.pts[k] is int or d.pts[k] is float else 0
		var dif := n - int(_pts[k])
		_pts[k] = n
		if dif <= 0:
			if dif < 0:
				_seq = [0, 0]
			continue
		_seq[k] += dif
		_seq[1 - k] = 0
		var alvo := 8 if sc == "basket" else 3
		if UNID.has(sc) and sc != "fight" and sc != "grapple" and _seq[k] >= alvo and (_seq[k] - alvo) % (4 if sc == "basket" else 2) < dif:
			_mostra({"tipo": "sequencia", "dur": 4.6, "s": k, "n": _seq[k], "u": UNID[sc]})


func _mais_rapido(d: Duel) -> void:
	var v := float(d.get("speed_kmh"))
	if str(d.get("st")) == "saque" and v > _saque + 0.5 and v > 20.0:
		if _saque > 0.0:
			_mostra({"tipo": "saque", "dur": 4.2, "s": int(d.get("server")) if d.get("server") != null else 0, "v": v})
		_saque = v


func _numero(d: Duel, sc: String) -> void:
	var st: Variant = d.get("stats")
	if not st is Dictionary:
		return
	var l: Array = NUM[sc]
	for k in l.size():
		var q: Array = l[(_i + k) % l.size()]
		var v: Variant = (st as Dictionary).get(q[0])
		if not v is Array or v.size() != 2 or float(v[0]) + float(v[1]) < 3.0:
			continue
		var a := float(v[0])
		var b := float(v[1])
		if q[2]:
			a = roundf(100.0 * a / maxf(0.01, a + b))
			b = 100.0 - a
		_i = (_i + k + 1) % l.size()
		_mostra({"tipo": "numero", "dur": 6.0, "t0": q[1], "a": a, "b": b, "pc": q[2]})
		return


# ------------------------------------------------------------------ desenho

func draw(s: Sport, h: Hud) -> void:
	if s is Duel and s.cup != null and s.phase == "play" and not s.live and not s.no_ar():
		GroupBoard.draw(h,s)
		return
	if s.phase != "play" or s.interval_active() or s.no_ar() or s.cam.subjective:
		return
	if _c.is_empty():
		_ao_vivo(s, h)
		return
	if not s is Duel:
		return
	var d := s as Duel
	var t := float(_c["t"])
	var sai := float(_c["dur"]) - t
	var u := 1.0 if Hud.calm else smoothstep(0.0, 0.30, t) * smoothstep(0.0, 0.26, sai)
	if u <= 0.01:
		return
	var o := Vector2(LADO - (1.0 - u) * 70.0, TOPO)
	h.al = u
	match str(_c["tipo"]):
		"gol": _d_gol(d, h, o)
		"sequencia": _d_seq(d, h, o)
		"numero": _d_num(d, h, o, t)
		"saque":
			_base(h, o, 74.0, _cor(int(_c["s"])))
			h.text(o + Vector2(20, 22), "SAQUE MAIS RÁPIDO", 18, Hud.GOLD, "texto_forte", -1)
			h.text(o + Vector2(20, 51), d.name_of(d.P() if int(_c["s"]) == 0 else d.foe_p()), 24, Hud.WHITE, "destaque", -1, 0, 200)
			h.text(o + Vector2(LARG - 18, 44), "%d km/h" % int(_c["v"]), 34, Hud.WHITE, "numero", 1)
	h.al = 1.0


func _cor(s: int) -> Color:
	return Hud.GOLD if s == 0 else Hud.TEAL


func _base(h: Hud, o: Vector2, alt: float, c: Color) -> void:
	h.slab(Rect2(o, Vector2(LARG, alt)), Color(Hud.NAVY, 0.93), 18)
	h.draw_rect(Rect2(o, Vector2(5, alt)), Color(c, h.al))


func _d_gol(d: Duel, h: Hud, o: Vector2) -> void:
	var s := int(_c["s"])
	var p: Dictionary = _c["p"]
	var outros := _gols.filter(func(g: Dictionary) -> bool: return g["s"] == s)
	_base(h, o, 118.0 + (26.0 if outros.size() > 1 else 0.0), _cor(s))
	h.flag(str((d.P() if s == 0 else d.foe_p())["pais"]), Rect2(o + Vector2(20, 16), Vector2(42, 30)))
	h.text(o + Vector2(76, 32), "GOL CONTRA" if _c["contra"] else "GOL  ·  %s" % _c["min"], 21, _cor(s), "texto_forte", -1)
	h.text(o + Vector2(20, 72), "%s  %s" % [str(p.get("num", "")), str(p.get("sobrenome", ""))], 34, Hud.WHITE, "destaque", -1, 0, LARG - 40)
	var extra := "Chute a %d km/h" % int(_c["v"]) if float(_c["v"]) > 15.0 else ""
	if int(_c["n"]) > 1:
		extra = "%dº gol dele no jogo" % int(_c["n"]) if p.get("sexo", "m") == "m" else "%dº gol dela no jogo" % int(_c["n"])
	h.text(o + Vector2(20, 101), extra, 20, Hud.CHALK, "texto_forte", -1)
	if outros.size() > 1:
		var l := ""
		for g: Dictionary in outros:
			l += ("   " if l != "" else "") + "%s %s" % [g["nome"], g["min"]]
		h.text(o + Vector2(20, 127), l, 17, Hud.DIM, "texto_forte", -1, 0, LARG - 40)


func _d_seq(d: Duel, h: Hud, o: Vector2) -> void:
	var s := int(_c["s"])
	_base(h, o, 74.0, _cor(s))
	h.text(o + Vector2(46, 40), str(int(_c["n"])), 50, _cor(s), "numero")
	h.text(o + Vector2(88, 23), "%s SEGUIDOS" % _c["u"], 19, Hud.CHALK, "texto_forte", -1)
	h.text(o + Vector2(88, 51), d.name_of(d.P() if s == 0 else d.foe_p()), 26, Hud.WHITE, "destaque", -1, 0, LARG - 108)


func _d_num(d: Duel, h: Hud, o: Vector2, t: float) -> void:
	_base(h, o, 92.0, Hud.CORAL)
	h.text(o + Vector2(LARG * 0.5, 21), str(_c["t0"]), 19, Hud.CHALK, "texto_forte")
	var a := float(_c["a"])
	var b := float(_c["b"])
	var sf := "%" if _c["pc"] else ""
	h.flag(str(d.P()["pais"]), Rect2(o + Vector2(20, 38), Vector2(33, 24)))
	h.flag(str(d.foe_p()["pais"]), Rect2(o + Vector2(LARG - 53, 38), Vector2(33, 24)))
	h.text(o + Vector2(64, 51), str(int(a)) + sf, 30, Hud.WHITE, "numero", -1)
	h.text(o + Vector2(LARG - 64, 51), str(int(b)) + sf, 30, Hud.WHITE, "numero", 1)
	var w := LARG - 40.0
	var k := a / maxf(0.01, a + b)
	var cresce := 1.0 if Hud.calm else smoothstep(0.2, 0.8, t)
	h.rect(Rect2(o + Vector2(20, 74), Vector2(w, 6)), Color(Hud.WHITE, 0.14), 0)
	h.rect(Rect2(o + Vector2(20, 74), Vector2((w - 3) * k * cresce, 6)), Hud.GOLD, 0)
	var m := (w - 3) * (1.0 - k) * cresce
	h.rect(Rect2(o + Vector2(20 + w - m, 74), Vector2(m, 6)), Hud.TEAL, 0)


## Corridas e natação: a velocidade do atleta do jogador, medida como no radar da pista.
func _ao_vivo(s: Sport, h: Hud) -> void:
	var sc := str(s.ev.get("script", ""))
	if not sc in ["race_track", "swim"]:
		return
	var run: Variant = s.get("run")
	if not run is Array or s.me >= run.size() or not run[s.me] is Dictionary:
		return
	var r: Dictionary = run[s.me]
	if float(r.get("done", -1.0)) > 0.0 or float(r.get("v", 0.0)) < 0.5:
		return
	var v := float(r["v"])
	var tx := "%s km/h" % Sport.num(v * 3.6, 1) if sc == "race_track" else "%s m/s" % Sport.num(v, 2)
	var w := h.text_w(tx, 25, "numero") + 34.0
	h.rect(Rect2(h.W - 48.0 - w, 246, w, 38), Color(Hud.NAVY, 0.86), 6)
	h.text(Vector2(h.W - 48.0 - w * 0.5, 266), tx, 25, Hud.GOLD, "numero")
