extends RefCounted
## O diretor de TV: escolhe a história que vai ao ar, a ordem dos planos e a hora do corte, e opera a câmera como um
## braço robotizado (acelera, atrasa um pouco, respira, aproxima devagar, puxa o foco). Só lê a simulação.
##
## História (`cur`): {key, v, who, room, calor, conv, sp}. `calor` de 0 a 1 encurta os planos e fecha o quadro.
## Planos: geral (câmera fixa), conjunto, dois, medio, ombro, perto, extremo, reacao (quem ouve), observa (quem assiste
## de longe), espia (por cima do ombro de quem assiste), vigia (câmera de canto) e solo.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")
const ASPECTO := 16.0 / 9.0
const FORA := ["banho", "banheiro", "passar_mal"]
const SONO := ["dormir", "cochilar"]
const CAT := {"romance": 0.25, "conflito": 0.35, "estrategia": 0.2, "fofoca": 0.18, "emocional": 0.17}
const CLOSES := ["perto", "extremo", "reacao", "observa"]
const FIXAS := ["geral", "vigia"]
## Altura do quadro em metros na distância do assunto.
const ALTURA := {"medio": 1.05, "ombro": 0.86, "perto": 0.60, "extremo": 0.36, "reacao": 0.56, "observa": 0.66, "solo": 1.55}
## Quanto fica nítido atrás e na frente do foco, em metros. Sem entrada: tudo nítido.
const FOCO := {"dois": [3.4, 0.0], "medio": [1.5, 0.0], "ombro": [0.8, 0.55], "perto": [0.7, 0.45], "extremo": [0.45, 0.35], "reacao": [0.7, 0.45], "observa": [0.7, 0.45], "espia": [2.2, 0.7], "solo": [4.5, 0.0]}

var c: Node3D                     # tv_camera.gd
var s: RefCounted
var cur: Dictionary = {}
var shot: Dictionary = {}         # plano no ar: {k, pos, look, h, on, nome, para}
var n := 0                        # quantos planos esta história já teve
var show: Dictionary = {}         # pedido de uma apresentação: {who, estilo, i}
var flash: Dictionary = {}        # acontecimento fora de conversa: {who, v, calor, ate, room}
var _t := 0.0                     # tempo do plano
var _story := 0.0                 # tempo da história
var _wide := 0                    # planos desde o último aberto
var _sp := -1                     # quem fala agora
var _sp_t := 0.0                  # há quanto tempo
var _ouve := false                # esta fala passa com a câmera no rosto de quem ouve
var _iguais := 0                  # planos seguidos do mesmo tipo
var _reagiu := -1.0
var _side := 0.0                  # lado do eixo em que a câmera mora nesta conversa
var _seen: Dictionary = {}
var _lost := 0.0
var _check := 0.0
var _costas := 0.0                # há quanto tempo quem importa está de costas
var _think := 0.0
var _vel := Vector3.ZERO
var _at := Vector3.ZERO           # para onde a lente aponta de fato
var _focus := 3.0
var _walk := 0.0
var _last_solo := -1
var motivos: Dictionary = {}      # por que cortou, quantas vezes (o teste lê)


func reset() -> void:
	cur = {}
	shot = {}
	show = {}
	flash = {}
	_seen.clear()
	n = 0
	_sp = -1


# ------------------------------------------------------------------ a história

func calor_of(v: Dictionary) -> float:
	var d: Dictionary = Defs.db().inter_by[v["inter"]]
	var x := float(d["forca"])
	if d["cat"] == "conflito":
		x += 0.2 if v["ok"] else 0.35
	elif d["cat"] in ["romance", "emocional"]:
		x += 0.1
	return clampf(x, 0.05, 1.0)


func worth(v: Dictionary) -> float:
	## Quanto uma conversa interessa agora: força do que acontece, clima, gente conhecida, novidade.
	if c.stage.lights_out(v):
		return -9.0
	var d: Dictionary = Defs.db().inter_by[v["inter"]]
	var x := float(d["forca"]) * (1.35 if not v["ok"] and d["cat"] in ["conflito", "romance"] else 1.0)
	x += float(CAT.get(d["cat"], 0.0)) * clampf(0.35 + float(d["forca"]), 0.0, 1.0)
	x += (s.audience.seen[v["a"]] + s.audience.seen[v["b"]]) * 0.004
	x += 0.03 * maxf(0.0, v["who"].size() - 2.0)
	var on: bool = cur.get("conv", -1) == v["id"]
	if s.now < float(v["t0"]):
		x = x * 0.75 if float(v["t0"]) - s.now < 1.2 and x > 0.45 else -1.0      # briga chegando: a câmera espera por ela
	elif not on:
		x *= clampf((float(v["t1"]) - s.now) / 4.0, 0.25, 1.0)      # chegar no fim de um papo é corte à toa
	if not on and same(v["who"]):
		x += 0.22                                                  # a mesma dupla emendou outro assunto
	return x - minf(0.5, float(_seen.get("c%d" % v["id"], 0.0)) * 0.012)


## A dupla que está no ar é a mesma desta outra conversa?
func same(who: Array) -> bool:
	var l: Array = cur.get("who", [])
	return l.size() > 1 and who.size() > 1 and l[0] in who and l[1] in who


func _stories() -> Array:
	var out: Array = []
	for k: int in s.convs:
		var v: Dictionary = s.convs[k]
		var x := worth(v)
		if x > 0.02:
			out.append({"key": "c%d" % k, "v": x, "who": v["who"], "room": v["room"], "calor": calor_of(v), "conv": k})
	var r: Dictionary = s.acts.cenas.focus()
	if not r.is_empty() and _onde(int(r["agora"])):
		out.append({"key": "s%s" % r["t0"], "v": float(r["forca"]) + 0.12, "who": _perto(int(r["agora"]), r["quem"]), "room": s.cast[int(r["agora"])].room, "calor": clampf(float(r["forca"]) + (0.25 if r["tom"] in ["irritante", "triste"] else 0.0), 0.1, 0.9), "conv": -1, "sp": int(r["agora"])})
	if not flash.is_empty():
		if s.now > float(flash["ate"]) or not _onde(flash["who"][0]):
			flash = {}
		else:
			out.append(flash)
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		var id := str(p.act.get("id", ""))
		if p.conv >= 0 or id in FORA or s._trip_left(p) > 0.0 and id != "" and id != "livre":
			continue
		var x := 0.05
		if id == "confessionario":
			x = 0.5
		elif id in SONO:
			x = 0.03
		elif id in ["livre", "cena"]:
			x = 0.18
		elif id == "" or s._trip_left(p) > 0.0:
			x = 0.04
		else:
			x = 0.11
		if not id in SONO and p.emotion() in ["tristeza", "raiva", "euforia", "saudade", "culpa"]:
			x += 0.22 * p.emo_level()
		x -= minf(0.3, float(_seen.get("p%d" % o, 0.0)) * 0.012)
		out.append({"key": "p%d" % o, "v": x + fmod(o * 0.618 + floorf(s.now / 9.0) * 0.37, 1.0) * 0.05, "who": [o], "room": p.room, "calor": 0.15 + (0.4 if id == "confessionario" else 0.0), "conv": -1})
	# ficar no mesmo cômodo dá sentido ao corte
	for x: Dictionary in out:
		if x["room"] == cur.get("room", ""):
			x["v"] += 0.05
	return out


func _onde(i: int) -> bool:
	return c.avatars.has(i) and s.cast[i].in_house() and not str(s.cast[i].act.get("id", "")) in FORA


func _perto(i: int, l: Array) -> Array:
	var h: Vector3 = c._head(i)
	return [i] + l.filter(func(o: Variant) -> bool: return int(o) != i and _onde(int(o)) and c._head(int(o)).distance_to(h) < 4.5)


func act(i: Dictionary) -> void:
	## Alguém fez uma coisa que vale mostrar.
	var f := float(Acts.by.get(i["id"], {}).get("forca", i.get("forca", 0.1))) + (0.15 if i["alto"] else 0.0)
	var who: Array = [int(i["quem"])]
	if int(i.get("alvo", -1)) >= 0 and _onde(int(i["alvo"])):
		who = _perto(int(i["quem"]), [int(i["alvo"])])
	_mark(who, f, 1.5 + f * 5.0)


func event(e: Dictionary) -> void:
	## Acontecimento da temporada que não nasceu de uma conversa já no ar.
	if e["d"].has("inter") or e["quem"].is_empty() or e["tipo"] in ["festa", "chegada", "voto", "confessionario", "final", "campeao"]:
		return
	var f: float = s.audience.airtime(e)
	if f > 0.3 and _onde(int(e["quem"][0])):
		_mark(_perto(int(e["quem"][0]), e["quem"].slice(1, 4)), f, 4.0)


func _mark(who: Array, f: float, dur: float) -> void:
	if f < 0.12 or not flash.is_empty() and float(flash["v"]) > f:
		return
	flash = {"key": "f%d_%d" % [who[0], int(s.now)], "v": f + 0.1, "who": who, "room": s.cast[who[0]].room, "calor": clampf(f, 0.1, 1.0), "conv": -1, "ate": s.now + dur, "sp": who[0]}


func _choose(dt: float) -> void:
	_think -= dt
	if _think > 0.0 and not cur.is_empty():
		return
	_think = 0.35
	var l := _stories()
	var best := {}
	var now := {}
	for x: Dictionary in l:
		if x["key"] == cur.get("key", ""):
			now = x
		if best.is_empty() or float(x["v"]) > float(best["v"]):
			best = x
	if best.is_empty():
		return
	if not now.is_empty():
		var hold := 0.5 if _story < 5.0 else (0.28 if float(now["calor"]) > 0.6 else 0.16)
		if _story > 26.0 and float(now["calor"]) < 0.5:
			hold = 0.02
		if best == flash and not flash.is_empty():
			hold = minf(hold, 0.14)
		if best == now or float(best["v"]) < float(now["v"]) + hold or _t < 1.6:
			cur.merge(now, true)
			return
	elif not cur.is_empty() and _t < (1.5 if float(best["v"]) > 0.6 else 2.8) and _lost < 0.6 and _onde(int(cur["who"][0])) and not same(best["who"]):
		return                                      # a cena acabou agora: segura o último olhar antes de sair
	_open(best)


func _open(x: Dictionary) -> void:
	var emenda := same(x["who"]) and n > 0
	cur = x.duplicate()
	_story = 0.0
	if not emenda:
		n = 0
		_wide = 0
		_side = 0.0
	_sp = -1
	_sp_t = 0.0
	_reagiu = -1.0
	c.conv_id = int(cur["conv"])
	c.subject = int(cur["who"][0])


# ------------------------------------------------------------------ a hora do corte

func _talker() -> int:
	## Quem está com a palavra. "Aham" de quem ouve não rouba o corte.
	if int(cur["conv"]) >= 0 and s.convs.has(cur["conv"]):
		var v: Dictionary = s.convs[cur["conv"]]
		var who := -1
		for l: Dictionary in v["lines"]:
			if float(l["t"]) > s.now:
				break
			if l["mv"] != "escuta" or who < 0:
				who = int(l["id"])
		return who if who >= 0 else int(v["a"])
	return int(cur.get("sp", cur["who"][0]))


func step(dt: float) -> void:
	_t += dt
	_story += dt
	if not show.is_empty():
		_run_show(dt)
		_rig(dt)
		return
	if s.cer.active:
		_ceremony()
		_rig(dt)
		return
	if cur.get("key", "") == "cer":
		cur = {}
	_choose(dt)
	if cur.is_empty():
		return
	_seen[cur["key"]] = float(_seen.get(cur["key"], 0.0)) + dt
	if _seen.size() > 300:
		_seen.clear()
	var sp := _talker()
	if sp != _sp:
		_ouve = _sp >= 0 and randf() < lerpf(0.45, 0.2, float(cur["calor"]))
		_sp = sp
		_sp_t = 0.0
	_sp_t += dt
	var heat := float(cur["calor"])
	var lost := _lose(dt)
	var least := lerpf(3.7, 1.9, heat)
	var most := lerpf(8.5, 4.4, heat)
	var why := ""
	var on: Array = shot.get("on", [])
	var k := str(shot.get("k", ""))
	if n == 0:
		why = "abre"
	elif lost:
		why = "perdeu"
	elif k == "reacao" or k == "observa":
		if _t > float(shot["dur"]):
			why = "fala"
	elif cur["who"].size() > 1:
		var aberto: bool = k in ["dois", "conjunto", "geral", "vigia", "espia"]
		if not aberto and not sp in on and _sp_t > (2.4 if _ouve else 0.28) and _t > least:
			why = "fala"
		elif aberto and _t > (least if _sp_t > 0.28 and _sp_t < 1.2 else lerpf(5.2, 2.8, heat)):
			why = "fala"
		elif _wide >= 4 and _t > least and _sp_t < 1.0:
			why = "respiro"
		elif not aberto and _t > least and _sp_t > lerpf(4.4, 2.6, heat) and _reagiu != _sp_t - _t:
			why = "reacao"
		elif _t > most:
			why = "respiro" if _wide >= 3 else "fala"
	elif _t > lerpf(9.0, 6.0, heat):
		why = "fala"
	if why != "":
		motivos[why] = int(motivos.get(why, 0)) + 1
		_cut(why)
	_rig(dt)


func _cut(why: String) -> void:
	var l := _wish(why)
	var x := _best(l)
	if x.is_empty() and why == "reacao":
		_reagiu = _sp_t - _t
		return
	if x.is_empty():
		x = _best(_solo(_sp if _sp >= 0 and _onde(_sp) else int(cur["who"][0]), 0.4))
	if x.is_empty():
		x = _any(_sp if _sp >= 0 and _onde(_sp) else int(cur["who"][0]))
	if x.is_empty():
		_lost = 0.0
		_seen[cur["key"]] = float(_seen.get(cur["key"], 0.0)) + 12.0       # não há como mostrar: outra história
		if n == 0:
			cur = {}
		return
	_take(x)


func _take(x: Dictionary) -> void:
	if OS.has_environment("CAMLOG"):
		print("  %.1f %s n%d sp%d t%.1f %s -> %s on %s para %s" % [s.now, cur.get("key"), n, _sp, _t, shot.get("k"), x["k"], x["on"], x.get("para")], ' ', x["pos"], ' ', x["h"])
	n += 1
	_t = 0.0
	_lost = 0.0
	_check = 0.2
	_costas = 0.0
	_vel = Vector3.ZERO
	var k := str(x["k"])
	_iguais = _iguais + 1 if k == shot.get("k", "") else 0
	_wide = 0 if k in ["dois", "conjunto", "geral", "vigia", "espia"] else _wide + 1
	if k == "reacao":
		_reagiu = _sp_t
	x["dur"] = randf_range(1.8, 2.6)
	if x.has("lado") and _side == 0.0:
		_side = x["lado"]
	shot = x
	c._kind = k
	c._shot_on = x["on"]
	c._shot_far = (x["pos"] as Vector3).distance_to(x["look"])
	c._pos = x["pos"]
	_at = x["look"]
	c._look = _at
	c._fov = _lens(x, _at)
	c._cut = true
	c._name(x["nome"])
	c.vigia = k == "vigia"
	if not (x["on"] as Array).is_empty():
		c.subject = int(x["on"][0])
	_focus = _far() if k != "espia" else (x["pos"] as Vector3).distance_to(c._head(x["perto"]))
	_dof(k)


func _lens(x: Dictionary, at: Vector3) -> float:
	return clampf(rad_to_deg(2.0 * atan(float(x["h"]) * 0.5 / maxf(0.5, (x["pos"] as Vector3).distance_to(at)))), 9.0, 62.0)


# ------------------------------------------------------------------ que planos cabem agora

func _pair() -> Array:
	## Quem fala e para quem. No grupo, o par é quem fala e o mais perto dele.
	var sp: int = _sp if _sp >= 0 else int(cur["who"][0])
	var li := -1
	if int(cur["conv"]) >= 0 and s.convs.has(cur["conv"]):
		var v: Dictionary = s.convs[cur["conv"]]
		li = int(v["b"]) if sp != int(v["b"]) else int(v["a"])
	else:
		var d := INF
		for o: int in cur["who"]:
			if o != sp and _onde(o) and c._head(o).distance_to(c._head(sp)) < d:
				d = c._head(o).distance_to(c._head(sp))
				li = o
	return [sp, li]


func _wish(why: String) -> Array:
	var p := _pair()
	var sp: int = p[0]
	var li: int = p[1]
	var heat := float(cur["calor"])
	if li < 0:
		var only := _solo(sp, 0.45)
		if n > 0:
			only += _closes("perto", sp, -1, 0.42)
		if str(s.cast[sp].act.get("id", "")) == "confessionario":
			only += _closes("medio", sp, -1, 0.7)
		only += _fixed("vigia", [sp], 1.9, 0.30 if _noturno(sp) else 0.05)
		return only
	var l: Array = []
	var room := str(s.cast[sp].room)
	var all: Array = cur["who"].filter(func(o: int) -> bool: return _onde(o))
	var privado: bool = int(cur["conv"]) >= 0 and s.convs.has(cur["conv"]) and s.convs[cur["conv"]]["priv"]
	match why:
		"abre", "respiro":
			var k := 1.0 if why == "abre" else 0.8
			l += _two(sp, li, 0.62 * k)
			l += _fixed("geral", all, 0.0, 0.50 * k)
			if all.size() > 2:
				l += _group(all, 0.72 * k)
			if privado or _noturno(sp):
				l += _fixed("vigia", [sp, li], 0.0, 0.52 * k)
			l += _spy(sp, li, 0.55 * k + 0.2 * heat)
		"reacao":
			l += _closes("reacao", li, sp, 0.6)
			for o: int in _watchers(sp, li):
				l += _closes("observa", o, sp, 0.42 + 0.3 * heat)
			return l
		_:
			l += _over(sp, li, 0.62)
			l += _closes("perto", sp, li, 0.36 + 0.34 * heat)
			l += _closes("medio", sp, li, 0.42 - 0.2 * heat)
			if heat > 0.72 and n > 2:
				l += _closes("extremo", sp, li, 0.30 + 0.3 * heat)
			if why == "perdeu":
				l += _two(sp, li, 0.45)
				l += _fixed("geral", [sp], 1.8, 0.2)
	return l


func _noturno(i: int) -> bool:
	return str(s.cast[i].room) in ["A", "B", "L"] and (s.minute() < 420.0 or s.minute() > 1380.0) or str(s.cast[i].act.get("id", "")) in SONO


func _watchers(a: int, b: int) -> Array:
	## Quem assiste sem estar na conversa, os mais envolvidos primeiro: par, rival ou aliado de quem fala.
	var out: Array = []
	var mid: Vector3 = (c._head(a) + c._head(b)) * 0.5
	for o: int in s.inside:
		if o == a or o == b or not _onde(o) or str(s.cast[o].act.get("id", "")) in SONO:
			continue
		var d: float = c._head(o).distance_to(mid)
		var f := _face(o)
		var to: Vector3 = mid - c._head(o)
		to.y = 0.0
		if d > 7.5 or d < 0.8 or f.dot(to.normalized()) < 0.35:
			continue
		var q: RefCounted = s.cast[o]
		out.append([d - 3.0 * (float(q.partner == a) + float(q.partner == b)) - 2.0 * absf((q.rel[a] as PackedFloat32Array)[Defs.AFIN] - (q.rel[b] as PackedFloat32Array)[Defs.AFIN]), o])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return out.slice(0, 2).map(func(x: Array) -> int: return x[1])


func _face(i: int) -> Vector3:
	var f: Vector3 = (c.avatars[i] as Node3D).global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.1 else Vector3.BACK


func _axis(a: int, b: int) -> Array:
	## Direção de a para b e o lado da câmera. O lado é da dupla, não de quem fala: vale para o plano e o contraplano.
	var d: Vector3 = c._head(b) - c._head(a)
	d.y = 0.0
	d = d.normalized() if d.length() > 0.15 else _face(a)
	var sg := 1.0 if a < b else -1.0
	return [d, Vector3(-d.z, 0, d.x) * sg]


func _sides() -> Array:
	return [1.0, -1.0] if _side == 0.0 else [_side]


func _room(i: int) -> String:
	# onde o corpo está agora: a simulação já conta a pessoa no cômodo para onde ela vai
	var r: String = c.layout.room_at(c._head(i)) if c.layout != null else ""
	return s.space.room_name(r if r != "" else str(s.cast[i].room))


func _two(a: int, b: int, v: float) -> Array:
	var ax := _axis(a, b)
	var ha: Vector3 = c._head(a)
	var hb: Vector3 = c._head(b)
	var mid := (ha + hb) * 0.5
	var gap := Vector2(ha.x - hb.x, ha.z - hb.z).length()
	var out: Array = []
	if gap > 2.7:
		return out                  # ainda longe um do outro: dois pontinhos na tela não são um plano
	for sd: float in _sides():
		for an: float in [0.0, 0.42, -0.42, 0.85, -0.85]:
			var dir: Vector3 = ((ax[1] as Vector3) * sd).rotated(Vector3.UP, an)
			var w := gap * cos(an) + 0.95
			var h := maxf(w / ASPECTO, 0.95) + absf(ha.y - hb.y)
			for r: float in [1.7, 2.4, 3.2]:
				out.append({"k": "dois", "pos": mid + dir * maxf(r, h * 1.5) + Vector3(0, 0.06, 0), "look": mid - Vector3(0, h * 0.13, 0), "h": h, "on": [a, b], "nome": _room(a), "v": v - absf(an) * 0.12 - absf(r - 2.4) * 0.06, "lado": sd, "drop": h * 0.13})
	return out


func _group(l: Array, v: float) -> Array:
	var mid := Vector3.ZERO
	for i: int in l:
		mid += c._head(i)
	mid /= l.size()
	var r := 0.0
	for i: int in l:
		r = maxf(r, Vector2(c._head(i).x - mid.x, c._head(i).z - mid.z).length())
	if r > 3.4:
		return []
	var out: Array = []
	var h := maxf(1.25, (r * 2.0 + 0.8) / ASPECTO)
	for k in 10:
		var d := Vector3(sin(k * TAU / 10.0), 0, cos(k * TAU / 10.0))
		for z: float in [1.35, 1.9]:
			out.append({"k": "conjunto", "pos": mid + d * (r + z) + Vector3(0, 0.32, 0), "look": mid - Vector3(0, 0.22, 0), "h": h, "on": l, "nome": _room(l[0]), "v": v - (0.05 if z > 1.5 else 0.0), "drop": 0.22, "folga": maxi(0, l.size() - 2) / 2})
	return out


func _over(a: int, b: int, v: float) -> Array:
	## Por cima do ombro de b, vendo a: b fica na borda, fora de foco.
	var ax := _axis(a, b)
	var ha: Vector3 = c._head(a)
	var hb: Vector3 = c._head(b)
	var gap := Vector2(ha.x - hb.x, ha.z - hb.z).length()
	var out: Array = []
	if gap > 2.6 or gap < 0.55:
		return out
	for sd: float in _sides():
		var side: Vector3 = (ax[1] as Vector3) * sd
		for z: Array in [[0.55, 0.44], [0.75, 0.54], [0.95, 0.66], [0.45, 0.60]]:
			var p: Vector3 = hb + (ax[0] as Vector3) * z[0] + side * z[1]
			p.y = maxf(hb.y, ha.y) + 0.07
			out.append({"k": "ombro", "pos": p, "look": ha, "h": 0.86, "on": [a], "nome": _room(a), "v": v, "lado": sd, "para": b, "drop": 0.08})
	return out


func _closes(k: String, a: int, b: int, v: float) -> Array:
	## Rosto de `a`. Com par, a lente fica do lado certo do eixo, perto de quem ouve; sem par, na frente do rosto.
	var h := float(ALTURA[k])
	var out: Array = []
	var ha: Vector3 = c._head(a)
	var fr := _face(a)
	var gaze := fr
	var dirs: Array = []
	if b >= 0 and k != "observa":
		var ax := _axis(a, b)
		gaze = ax[0]
		for sd: float in _sides():
			for an: float in [0.32, 0.55, 0.85, 1.15]:
				dirs.append([(gaze * cos(an) + (ax[1] as Vector3) * sd * sin(an)).normalized(), absf(an - 0.5), sd])
	else:
		if b >= 0:
			gaze = _axis(a, b)[0]
		for an: float in [0.3, -0.3, 0.6, -0.6, 0.95, -0.95]:
			dirs.append([gaze.rotated(Vector3.UP, an), absf(absf(an) - 0.45), 0.0])
	for d: Array in dirs:
		for r: float in ([1.5, 2.1, 2.8] if h < 0.8 else [1.6, 2.2, 3.0]):
			var x := {"k": k, "pos": ha + (d[0] as Vector3) * r + Vector3(0, 0.03, 0), "look": ha, "h": h, "on": [a], "nome": _room(a), "v": v - float(d[1]) * 0.18 - absf(r - 2.1) * 0.05, "drop": h * 0.10, "gaze": gaze}
			if d[2] != 0.0:
				x["lado"] = d[2]
			if b >= 0:
				x["para"] = b
			out.append(x)
	return out


func _spy(a: int, b: int, v: float) -> Array:
	## Por cima do ombro de quem assiste: começa com o foco nela e puxa para a dupla.
	var out: Array = []
	var mid: Vector3 = (c._head(a) + c._head(b)) * 0.5
	for o: int in _watchers(a, b):
		var h: Vector3 = c._head(o)
		var d := h - mid
		d.y = 0.0
		var far := d.length()
		if far < 1.8 or far > 6.5:
			continue
		d /= far
		for sd: float in [1.0, -1.0]:
			var p := h + d * 0.85 + Vector3(-d.z, 0, d.x) * sd * 0.50
			p.y = h.y + 0.12
			var tall := maxf(1.15, (c._head(a).distance_to(c._head(b)) + 1.0) / ASPECTO)
			out.append({"k": "espia", "pos": p, "look": mid, "h": tall, "on": [a, b], "nome": _room(a), "v": v, "drop": 0.12, "perto": o, "para": o})
	return out


func _fixed(k: String, on: Array, tall: float, v: float) -> Array:
	## Câmeras que existem na casa. "vigia" fica parada, aberta e com o quadro de câmera de canto.
	var out: Array = []
	var mid := Vector3.ZERO
	for i: int in on:
		mid += c._head(i)
	mid /= on.size()
	var r := 0.0
	for i: int in on:
		r = maxf(r, Vector2(c._head(i).x - mid.x, c._head(i).z - mid.z).length())
	var h := maxf(tall, maxf(1.9, (r * 2.0 + 1.9) / ASPECTO)) * (1.45 if k == "vigia" else 1.0)
	var room := str(s.cast[on[0]].room)
	for p: Dictionary in c.points:
		var d: float = (p["pos"] as Vector3).distance_to(mid)
		if d < 1.6 or d > 12.0 or k == "vigia" and p["sala"] != room:
			continue
		var x := {"k": k, "pos": p["pos"], "look": mid, "h": h, "on": on, "nome": p["nome"], "v": v - d * 0.02 - (0.0 if p["sala"] == room else 0.35), "drop": 0.28, "folga": maxi(0, on.size() - 2)}
		if on.size() == 2:
			var ax := _axis(on[0], on[1])
			x["lado"] = signf((ax[1] as Vector3).dot((p["pos"] as Vector3) - mid))
		out.append(x)
	return out


func _solo(i: int, v: float) -> Array:
	## Uma pessoa fazendo alguma coisa: corpo inteiro ou meio corpo, de frente ou em três quartos.
	var h: Vector3 = c._head(i)
	var low := h.y < 1.05                        # sentado no chão, deitado, de cabeça para baixo
	var look := Vector3(h.x, maxf(0.35, h.y - (0.12 if low else 0.40)), h.z)
	var out := _fixed("geral", [i], 1.7, v - 0.1)
	var fw := _face(i)
	for a: float in [0.35, -0.35, 0.8, -0.8, 1.4, -1.4]:
		for r: float in [2.0, 2.8, 3.7]:
			out.append({"k": "solo", "pos": look + fw.rotated(Vector3.UP, a) * r + Vector3(0, 0.55 if low else 0.30, 0), "look": look, "h": 1.25 if low else 1.5, "on": [i], "nome": _room(i), "v": v - absf(r - 2.8) * 0.07 - absf(a) * 0.05, "drop": h.y - look.y})
	return out


## Nenhum plano limpo: chega por onde der, encostando a lente no que estiver livre.
func _any(i: int) -> Dictionary:
	var h: Vector3 = c._head(i)
	var best := {}
	var bv := 0.7
	for k in 16:
		var d := Vector3(sin(k * TAU / 16.0), 0.12 + 0.25 * (k % 2), cos(k * TAU / 16.0)).normalized()
		var p: Vector3 = c.sight.reach(h, h + d * 2.6, 0.2)
		var v: float = minf(p.distance_to(h), 2.0) + d.dot(_face(i)) * 0.7
		if v > bv and p.y < 2.85 and c.sight.clear(p, 0.12, [i]) and not c.sight.person_between(p, h, [i]):
			bv = v
			best = {"k": "medio", "pos": p, "look": h, "h": 0.95, "on": [i], "nome": _room(i), "v": 0.0, "drop": 0.12}
	if best.is_empty():
		var l := _fixed("geral", [i], 1.8, 0.0).filter(func(x: Dictionary) -> bool: return c.sight.sees(x["pos"], h, [i]))
		if not l.is_empty():
			best = l[0]
	return best


# ------------------------------------------------------------------ nota do plano

func _best(l: Array) -> Dictionary:
	## Do mais desejado ao menos: as provas de vista só tiram ponto, então dá para parar cedo.
	for x: Dictionary in l:
		x["v"] = float(x["v"]) + randf() * 0.16 + _taste(x)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["v"] > b["v"])
	var best := {}
	var tries := 0
	for x: Dictionary in l:
		if not best.is_empty() and float(best["v"]) >= float(x["v"]):
			break
		tries += 1
		if tries > 70:
			break
		var v := _proof(x)
		if v > -5.0 and (best.is_empty() or v > float(best["v"])):
			best = x
			best["v"] = v
	return best


func _taste(x: Dictionary) -> float:
	var v := 0.0
	var pos: Vector3 = x["pos"]
	var a: int = x["on"][0]
	# de frente para quem importa
	if not x["k"] in ["geral", "vigia", "conjunto", "espia"]:
		for i: int in x["on"]:
			var to: Vector3 = pos - c._head(i)
			to.y = 0.0
			var f := _face(i).dot(to.normalized())
			v += (f * 0.22 if f > -0.2 else (-1.3 if i == _sp else -0.85)) / x["on"].size()
	else:
		var far: Vector3 = pos - c._head(a)
		far.y = 0.0
		if _face(_sp if _sp in x["on"] else a).dot(far.normalized()) < -0.3:
			v -= 0.6
	# corte que muda pouco parece erro: troca o tamanho ou o ângulo
	if not shot.is_empty() and a in shot["on"]:
		var h: Vector3 = c._head(a)
		var u: Vector3 = pos - h
		var w: Vector3 = (shot["pos"] as Vector3) - h
		u.y = 0.0
		w.y = 0.0
		var rel := float(x["h"]) / maxf(0.1, float(shot["h"]))
		if u.normalized().dot(w.normalized()) > 0.90 and rel > 0.66 and rel < 1.5:
			v -= 0.45
	if x["k"] == shot.get("k", "") and x["k"] in ["extremo", "vigia", "espia", "geral"]:
		v -= 0.35
	if x["k"] == shot.get("k", ""):
		v -= 0.10 + 0.22 * _iguais
	# o eixo já tem dono
	if _side != 0.0 and x.has("lado") and x["lado"] != _side:
		v -= 0.8
	return v


func _proof(x: Dictionary) -> float:
	var pos: Vector3 = x["pos"]
	var k := str(x["k"])
	var v := float(x["v"])
	var fixa := k in FIXAS
	if not fixa and (pos.y < 0.4 or pos.y > 2.75):
		return -9.0
	if not fixa and not c.sight.clear(pos, 0.17):
		return -9.0
	var falta := 0
	for i: int in x["on"]:
		var h: Vector3 = c._head(i)
		if not c.sight.sees(pos, h, [i]):
			falta += 1
			if falta > int(x.get("folga", 0)) or i == int(x["on"][0]):
				return -9.0
	v -= falta * 0.25
	var a: Vector3 = c._head(x["on"][0])
	if k in ["dois", "solo", "medio"] and c.sight.open_to(a - Vector3(0, minf(0.42, a.y * 0.5), 0), pos) < 0.97:
		v -= 0.22
	if c.layout != null and not fixa and c.layout.room_at(pos) != c.layout.room_at(a):
		v -= 0.15
	# o que entra na frente da lente e come o quadro
	var d := pos.distance_to(x["look"])
	var f := ((x["look"] as Vector3) - pos).normalized()
	var rt := f.cross(Vector3.UP).normalized()
	var up := rt.cross(f)
	var hh := float(x["h"]) * 0.5
	# corpo de outra pessoa entre a lente e o assunto: no fechado ele vira uma parede de camiseta
	if not k in ["ombro", "espia"] and not fixa:
		for i: int in c.avatars:
			if i in x["on"] or not _onde(i) or not (c.avatars[i] as Node3D).visible:
				continue
			for low: float in [0.0, 0.42]:
				var q: Vector3 = c._head(i) - Vector3(0, low, 0) - pos
				var z := q.dot(f)
				if z > 0.1 and z < d * 0.85:
					var w := d / z                  # tamanho no plano do assunto
					var dx := absf(q.dot(rt)) * w - 0.27 * w
					if dx < hh * ASPECTO * 0.75 and absf(q.dot(up)) * w < hh + 0.25 * w:
						v -= 0.45
						break
	for q: Vector2 in [Vector2(-0.8, 0.0), Vector2(0.8, 0.0), Vector2(-0.6, -0.8), Vector2(0.6, -0.8), Vector2(0.0, -0.85), Vector2(0.0, 0.8)]:
		var to: Vector3 = pos + (f * d + rt * q.x * hh * ASPECTO + up * q.y * hh) * 0.72
		if c.sight.open_to(pos, to) < 1.0:
			v -= 0.17
	return v


# ------------------------------------------------------------------ segurar o plano

func _lose(dt: float) -> bool:
	## O quadro perdeu quem devia mostrar? Um instante de alguém passando na frente não conta.
	if shot.is_empty():
		return true
	_check -= dt
	if _check <= 0.0:
		_check = 0.2
		var bad := false
		var gone := false
		var k := str(shot["k"])
		var on: Array = shot["on"]
		var room: String = c.layout.room_at(shot["look0"]) if shot.has("look0") and c.layout != null else ""
		for j in on.size():
			var i: int = on[j]
			if j > 0 and int(shot.get("folga", 0)) > 0:
				continue
			if not _onde(i) or not (c.avatars[i] as Node3D).visible:
				gone = true
				continue
			var h: Vector3 = c._head(i)
			var seen: bool = c.sight.sees(c._pos, h, [i])
			var p := frame(h)
			bad = bad or not seen or absf(p.x) > 0.94 or absf(p.y) > 0.9
			var far := h.distance_to(c._pos)
			if not k in FIXAS and (far < 0.8 or far > c._shot_far * 1.9 + 0.8):
				gone = true
			if not seen and room != "" and c.layout.room_at(h) != room:
				gone = true
		if on.size() == 2 and _side != 0.0 and k == "dois":
			var ax := _axis(on[0], on[1])
			if (ax[1] as Vector3).dot(c._pos - c._head(on[0])) * _side < -0.25:
				_side = -_side       # a dupla girou diante da lente: o eixo novo é este
		if not k in FIXAS and not c.sight.clear(c._pos, 0.06):
			gone = true
		_lost = 9.0 if gone else (_lost + 0.2 if bad else 0.0)
		# virou de costas para a lente: espera um instante e procura o rosto
		var foco: int = _sp if _sp in on else (int(on[0]) if not on.is_empty() else -1)
		if foco >= 0 and k != "vigia" and _onde(foco):
			var to: Vector3 = c._pos - c._head(foco)
			to.y = 0.0
			_costas = _costas + 0.2 if _face(foco).dot(to.normalized()) < -0.3 else 0.0
			if _costas > 1.0 and _t > 2.2:
				_costas = -2.0          # sem plano melhor, não fica cortando à toa
				_lost = 9.0
	return _lost > (0.55 if _t > 1.4 else 1.1)


func frame(h: Vector3) -> Vector2:
	var l: Vector3 = c.cam.global_transform.affine_inverse() * h
	if l.z > -0.05:
		return Vector2(9, 9)
	var t := tan(deg_to_rad(c.cam.fov * 0.5))
	return Vector2(l.x / (-l.z * t * ASPECTO), l.y / (-l.z * t))


func _far() -> float:
	if (shot.get("on", []) as Array).is_empty():
		return 5.0
	return c._pos.distance_to(c._head(shot["on"][0]))


func _goal() -> Vector3:
	var m := Vector3.ZERO
	var on: Array = shot["on"]
	if on.is_empty():
		return shot["look"]
	for i: int in on:
		m += c._head(i)
	m /= on.size()
	var h := float(shot["h"])
	m.y = maxf(0.3, m.y - float(shot.get("drop", 0.1)) - (h * 0.15 if not show.is_empty() else 0.0))       # o letreiro ocupa embaixo
	# respiro do lado para onde a pessoa olha
	if on.size() == 1 and str(shot["k"]) in ["perto", "extremo", "reacao", "observa", "medio", "ombro"]:
		var rt: Vector3 = c.cam.global_transform.basis.x if _t > 0.0 else ((shot["look"] as Vector3) - (shot["pos"] as Vector3)).cross(Vector3.UP).normalized()
		var g: Vector3 = _face(on[0])
		if shot.has("para") and c.avatars.has(shot["para"]):
			g = c._head(shot["para"]) - c._head(on[0])
			g.y = 0.0
			g = g.normalized()
		m += rt * clampf(g.dot(rt), -0.8, 0.8) * h * ASPECTO * 0.14
	return m


func _rig(dt: float) -> void:
	## Cabeça robotizada: mola com amortecimento crítico e aceleração limitada; tolera movimento pequeno sem corrigir.
	if shot.is_empty():
		return
	var to := _goal()
	var h := float(shot["h"])
	if _t <= 0.0:
		_at = to
		shot["look0"] = c._head(shot["on"][0]) if not (shot["on"] as Array).is_empty() else to
	var err := to - _at
	var slack := h * (0.05 if _vel.length() < 0.05 else 0.012)
	if err.length() < slack:
		err = Vector3.ZERO
	var moving := err.length() > h * 0.35
	var w := lerpf(2.6, 4.6, float(cur.get("calor", 0.3))) * (1.5 if moving else 1.0)
	var acc := err * w * w - _vel * 2.0 * w
	_vel += acc.limit_length(9.0 * maxf(h, 0.6)) * dt
	_at += _vel * dt
	c._look = _at
	# aproxima devagar nos fechados, quase nada nos abertos; na câmera de canto, nada
	var k := str(shot["k"])
	var heat := float(cur.get("calor", 0.3))
	var push: float = 0.0 if k == "vigia" else (0.012 + 0.012 * heat if k in ["perto", "extremo", "reacao", "observa", "ombro"] else 0.006)
	var z := 1.0 - minf(0.14, push * _t)
	c._fov = _lens(shot, _at) * z
	if c._cut:
		c.cam.fov = c._fov
	# puxada de foco
	var f := _far()
	if k == "espia" and _t < 0.9:
		f = c._pos.distance_to(c._head(shot["perto"]))
	_focus = lerpf(_focus, f, 1.0 - exp(-(4.0 if k == "espia" else 6.0) * dt))
	_dof(k)


func _dof(k: String) -> void:
	var d: CameraAttributesPractical = c._dof
	# com MSAA sem TAA (nível média) o motor desfoca o quadro inteiro, até quem está em foco: ali fica tudo nítido
	var vp: Viewport = c.get_viewport()
	var z: Array = FOCO.get(k, []) if vp.use_taa or vp.msaa_3d == Viewport.MSAA_DISABLED else []
	d.dof_blur_far_enabled = not z.is_empty()
	d.dof_blur_near_enabled = not z.is_empty() and float(z[1]) > 0.0
	if z.is_empty():
		return
	d.dof_blur_far_distance = _focus + float(z[0]) * 0.55
	d.dof_blur_far_transition = float(z[0]) * 1.6
	d.dof_blur_near_distance = maxf(0.05, _focus - maxf(0.3, float(z[1])))
	d.dof_blur_near_transition = maxf(0.3, float(z[1]))
	d.dof_blur_amount = 0.10 if k in ["extremo", "espia"] else (0.08 if k in CLOSES or k == "ombro" else 0.05)


# ------------------------------------------------------------------ cerimônias e apresentações

func _ceremony() -> void:
	## A casa reunida: abre no geral e passeia pelos rostos de quem está em jogo.
	var key: Array = s.nominated.filter(func(o: int) -> bool: return _onde(o))
	if s.cer.kind in ["lider", "imunidade"] or key.is_empty():
		key = (s.cer.v.get("who", s.inside) as Array).filter(func(o: Variant) -> bool: return _onde(int(o)))
	if key.is_empty():
		key = s.inside.duplicate()
	if cur.get("key", "") != "cer":
		_open({"key": "cer", "v": 2.0, "who": key, "room": "R" if s.cer.kind in ["lider", "imunidade"] else "S", "calor": 0.5, "conv": -1})
	cur["who"] = key
	if n == 0 or _lose(c._step) or _t > (4.5 if shot["k"] == "geral" else 3.2):
		_walk_faces(key, n % 5 == 0)


func _walk_faces(l: Array, wide: bool) -> void:
	var x := {}
	if wide:
		x = _room_view(l)
	for t in 3:
		if not x.is_empty():
			break
		_last_solo += 1
		var i: int = int(l[posmod(_last_solo, l.size())])
		if _onde(i):
			x = _best(_closes("perto" if randf() < 0.6 else "medio", i, -1, 0.6))
	if x.is_empty():
		x = _any(int(l[posmod(_last_solo, l.size())]))
	if x.is_empty():
		x = _room_view(l)
	if not x.is_empty():
		_take(x)
	else:
		_t = 0.0


func _room_view(l: Array, onde := "") -> Dictionary:
	## Quadro aberto da sala onde a maioria está: a câmera fixa que vê mais gente.
	var count := {}
	for i: Variant in l:
		if _onde(int(i)):
			count[s.cast[int(i)].room] = int(count.get(s.cast[int(i)].room, 0)) + 1
	var room := "S"
	for r: String in count:
		if int(count[r]) > int(count.get(room, 0)):
			room = r
	if onde != "" and c.points.any(func(p: Dictionary) -> bool: return p["sala"] == onde):
		room = onde
	var best := {}
	var bv := -1.0
	for p: Dictionary in c.points:
		if p["sala"] != room:
			continue
		var v := randf() * 0.8 - (1.2 if shot.get("nome", "") == p["nome"] else 0.0)
		for i: Variant in l:
			if _onde(int(i)) and c.sight.open_to(c._head(int(i)), p["pos"]) > 0.98:
				v += 1.0
		if v > bv:
			bv = v
			var look: Vector3 = p["look"]
			var h: float = 2.0 * tan(deg_to_rad(float(p["fov"]) * 0.5)) * (p["pos"] as Vector3).distance_to(look)
			best = {"k": "geral", "pos": p["pos"], "look": look, "h": h, "on": [], "nome": p["nome"], "v": 0.0}
	return best


func _run_show(dt: float) -> void:
	## Pedido de uma apresentação: "geral", "rosto", "rodizio", "dupla", "sala" (aberto e parado), "lugar" (um cômodo) ou "anda".
	var who: Array = (show["who"] as Array).filter(func(i: Variant) -> bool: return c.avatars.has(int(i)) and (c.avatars[int(i)] as Node3D).visible)
	var st := str(show["estilo"])
	cur = {"key": "show", "v": 9.0, "who": who if not who.is_empty() else [0], "room": "S", "calor": float(show.get("calor", 0.35)), "conv": -1}
	var first: bool = show.get("novo", false)
	if first:
		_side = 0.0
	if who.is_empty() or st == "sala":
		if first or shot.is_empty() or st == "sala" and _t > 7.0:
			var x := _room_view(show["who"] if not (show["who"] as Array).is_empty() else s.inside, str(show.get("sala", "")))
			if not x.is_empty():
				_take(x)
				show["novo"] = false
		return
	var lost := _lose(dt) and _t > 0.7
	if not first and not lost and not (st == "rodizio" and _t > float(show.get("ritmo", 3.0))):
		return
	show["novo"] = false
	var a := int(who[0])
	var x := {}
	match st:
		"rosto":
			x = _best(_closes("perto", a, -1, 0.6) + _closes("medio", a, -1, 0.45))
		"dupla":
			if who.size() > 1:
				x = _best(_two(a, int(who[1]), 0.6))
			if x.is_empty():
				x = _best(_closes("medio", a, -1, 0.6))
		"anda":
			x = _best(_solo(a, 0.5))
		"rodizio":
			if first:
				_last_solo = -1        # começa por quem foi citado primeiro
			_walk_faces(who, false)
			return
	if x.is_empty():
		x = _any(a)
	if x.is_empty():
		x = _room_view(who)
	if not x.is_empty():
		_take(x)
