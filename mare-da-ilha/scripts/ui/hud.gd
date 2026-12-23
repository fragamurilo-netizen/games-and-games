class_name Hud
extends Control
## Tela de jogo: placar da transmissão, nota dos juízes, manobras, velocidade, tubo, corpo e avisos.

var se: Sessao
var _t := 0.0
var _man: Array = []           # manobras na tela {nome, valor, t}
var _nota := {}                # painel dos juízes {r, t, nome, cor}
var _aviso := ""
var _aviso_t := 9.0
var _dica := []                # [[acao, texto], ...]
var _tubo := 0.0
var _vel := 0.0
var _on := 0.0                 # 0 fora da onda .. 1 na onda
var _res := 0.0
var _flash := 0.0
var replay := false
var replay_lento := false
var oculta := false
var _fade := 1.0
var _legenda := ""
var _leg_t := 0.0


func ligar(x: Sessao) -> void:
	se = x
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func manobra(m: Dictionary) -> void:
	_man.push_front({"nome": str(m["nome"]), "valor": float(m["valor"]), "t": 0.0})
	if _man.size() > 6:
		_man.pop_back()


func nota(r: Dictionary, nome: String, cor: Color, do_jogador: bool) -> void:
	_nota = {"r": r, "t": 0.0, "nome": nome, "cor": cor, "eu": do_jogador}
	if do_jogador:
		_man.clear()


func avisar(t: String) -> void:
	_aviso = t
	_aviso_t = 0.0


func legenda(t: String) -> void:
	_legenda = t
	_leg_t = 0.0


## Cobre a tela e chama `f` no escuro (volta ao pico, troca de cena).
func cortina(f: Callable) -> void:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(self, "_fade", 1.0, 0.28)
	tw.tween_callback(f)
	tw.tween_interval(0.12)
	tw.tween_property(self, "_fade", 0.0, 0.45)


func _process(_d: float) -> void:
	var dt := get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	_t += dt
	_aviso_t += dt
	_leg_t += dt
	if not _nota.is_empty():
		_nota["t"] += dt
		if float(_nota["t"]) > (6.0 if _nota["eu"] else 3.6):
			_nota = {}
	for m: Dictionary in _man:
		m["t"] += dt
	_man = _man.filter(func(m: Dictionary) -> bool: return float(m["t"]) < 5.0)
	if se != null and se.eu != null:
		var s := se.eu
		_vel = lerpf(_vel, s.vel.length() * 3.6 if s.estado in [Surfista.SURFANDO, Surfista.VOANDO] else 0.0, 1.0 - exp(-dt * 7.0))
		_on = move_toward(_on, 1.0 if s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO] else 0.0, dt * 3.0)
		_tubo = move_toward(_tubo, 1.0 if s.no_tubo > 0.5 else 0.0, dt * 4.0)
	queue_redraw()


func _draw() -> void:
	if se == null:
		return
	var W := size
	if replay:
		_tarja(W)
	elif not oculta:
		if se.bateria != null:
			_placar(W)
		if se.eu != null:
			_onda_atual(W)
			_corpo(W)
			_series(W)
			_dicas(W)
			_aula(W)
			_mergulho(W)
		if se.escola != null:
			_escola(se.escola)
	if not _nota.is_empty() and not replay:
		_juizes(W)
	if _aviso_t < 3.2 and not replay:
		_faixa(W)
	if _leg_t < 4.0 and not replay and _legenda != "":
		var a := clampf(4.0 - _leg_t, 0.0, 1.0)
		Tema.texto(self, Vector2(W.x * 0.5, W.y - (204 if se.eu != null and se.eu.estado == Surfista.MERGULHO else 118)), _legenda, "txt", 22, Color(Tema.ESPUMA, a), 0.5)
	if _fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, W), Color(0.01, 0.03, 0.045, _fade))


# ------------------------------------------------------------------ placar

func _placar(_W: Vector2) -> void:
	var b := se.bateria
	var x := 40.0
	var y := 36.0
	var larg := 372.0
	Tema.caixa(self, Rect2(x, y, larg, 38), Tema.TINTA, 0)
	Tema.texto(self, Vector2(x + 14, y + 27), se.titulo.to_upper(), "cond_b", 20, Tema.ESPUMA)
	var urg := b.tempo < 60.0
	Tema.texto(self, Vector2(x + larg - 14, y + 29), Tema.hms(b.tempo), "num", 28, Tema.CORAL if urg else Tema.ESPUMA, 1.0)
	y += 38
	var pri := 0
	for i: int in b.classificacao():
		var p: Dictionary = b.gente[i]
		var h := 44.0
		var eu: bool = i == se.meu_i
		Tema.caixa(self, Rect2(x, y, larg, h), Tema.FUNDO2 if eu else Tema.FUNDO, 0)
		var cor: Color = Tema.CAMISAS.get(p["cor"], Tema.ESPUMA)
		draw_rect(Rect2(x, y, 7, h), cor)
		var nm := str(p["nome"]).split(" ")
		Tema.texto(self, Vector2(x + 22, y + 30), nm[nm.size() - 1].to_upper(), "cond_b", 25, Tema.ESPUMA)
		# prioridade na ordem oficial
		pri = b.ordem.find(i) + 1
		var px := x + 188.0
		if pri == 1 and b.ativa:
			draw_rect(Rect2(px - 12, y + 11, 24, 22), Tema.ESPUMA)
			Tema.texto(self, Vector2(px, y + 29), "P", "cond_b", 20, Tema.TINTA, 0.5)
		elif b.ativa:
			Tema.texto(self, Vector2(px, y + 29), str(pri), "cond_b", 20, Tema.CINZA, 0.5)
		var m := b.melhores(i)
		Tema.texto(self, Vector2(x + 262, y + 29), _n(m[0]), "num_l", 22, Tema.CINZA, 1.0)
		Tema.texto(self, Vector2(x + 306, y + 29), _n(m[1]), "num_l", 22, Tema.PERIGO if p["interf"] else Tema.CINZA, 1.0)
		Tema.texto(self, Vector2(x + larg - 14, y + 31), _n(b.total_de(i)), "num", 30, Tema.ESPUMA, 1.0)
		draw_rect(Rect2(x + 7, y + h - 1, larg - 7, 1), Tema.LINHA)
		y += h
	if se.meu_i >= 0 and b.ativa:
		var q := b.precisa(se.meu_i)
		var tx := "Você está na frente" if q == 0.0 else ("Precisa de %s" % _n(q) if q > 0.0 else "Precisa de duas ondas boas")
		Tema.caixa(self, Rect2(x, y, larg, 32), Color(Tema.CORAL, 0.95) if q != 0.0 else Color(Tema.LAGOA, 0.95), 0)
		Tema.texto(self, Vector2(x + 14, y + 23), tx, "cond_b", 20, Tema.TINTA)
		Tema.texto(self, Vector2(x + larg - 14, y + 23), "onda %d de %d" % [(b.gente[se.meu_i]["ondas"] as Array).size(), b.max_ondas], "cond", 19, Color(Tema.TINTA, 0.8), 1.0)


static func _n(v: float) -> String:
	return ("%.2f" % v).replace(".", ",")


# ------------------------------------------------------------------ na onda

func _onda_atual(W: Vector2) -> void:
	var s := se.eu
	if _on > 0.01:
		var a := Tema.sai(_on)
		var o := Vector2(54 - (1.0 - a) * 60.0, W.y - 60)
		var v := str(roundi(_vel))
		var w := Tema.texto(self, o, v, "num", 104, Color(Tema.ESPUMA, a))
		Tema.texto(self, o + Vector2(w + 12, -4), "km/h", "cond", 26, Color(Tema.CINZA, a))
		if s.est != null:
			Tema.texto(self, o + Vector2(w + 12, -44), ("%.1f m" % s.est.H).replace(".", ","), "num_m", 34, Color(Tema.ESPUMA, a))
		# equilíbrio: fio fino que some quando está cheio
		if s.equilibrio < 0.97:
			var r := Rect2(54, W.y - 44, 220, 5)
			draw_rect(r, Color(0, 0, 0, 0.4 * a))
			draw_rect(Rect2(r.position, Vector2(220 * clampf(s.equilibrio, 0, 1), 5)), Color(Tema.PERIGO.lerp(Tema.SOL, clampf(s.equilibrio * 1.6, 0, 1)), a))
	# tubo: tempo grande no alto, com anel que fecha
	if _tubo > 0.01 and s.t_tubo > 0.0 and s.estado != Surfista.VOANDO:
		var c := Vector2(W.x * 0.5, 112)
		var a := _tubo
		draw_circle(c, 58, Color(0.02, 0.07, 0.1, 0.62 * a), true, -1, true)
		draw_arc(c, 58, -PI * 0.5, -PI * 0.5 + TAU * clampf(s.t_tubo / 8.0, 0.0, 1.0), 72, Color(Tema.LAGOA, a), 5.0, true)
		Tema.texto(self, c + Vector2(0, 14), ("%.1f" % s.t_tubo).replace(".", ","), "num", 52, Color(Tema.ESPUMA, a), 0.5)
		Tema.texto(self, c + Vector2(0, 36), "tubo", "cond", 19, Color(Tema.LAGOA, a), 0.5)
	# manobras
	var y := W.y * 0.40
	for k in _man.size():
		var m: Dictionary = _man[k]
		var e := Tema.sai(float(m["t"]) * 4.0)
		var a := e * clampf((5.0 - float(m["t"])) * 1.5, 0.0, 1.0) * (1.0 if k == 0 else 0.62)
		var tam := 40 if k == 0 else 27
		var x := W.x - 54 + (1.0 - e) * 80.0
		var forte := float(m["valor"]) > 3.2
		Tema.texto(self, Vector2(x, y), str(m["nome"]).capitalize() if k < 0 else _cap(str(m["nome"])), "cond_b", tam, Color(Tema.SOL if forte else Tema.ESPUMA, a), 1.0)
		if k == 0:
			draw_rect(Rect2(x - 120.0 * clampf(float(m["valor"]) / 8.0, 0.1, 1.0), y + 11, 120.0 * clampf(float(m["valor"]) / 8.0, 0.1, 1.0), 4), Color(Tema.SOL if forte else Tema.CORAL, a))
			y += 18
		y += 34
	if se.combo > 1:
		var cb := 1.0 + 0.25 * exp(-float(_man[0]["t"]) * 7.0) if not _man.is_empty() else 1.0
		Tema.texto(self, Vector2(W.x - 54, W.y * 0.40 - 52), "combo %d" % se.combo, "num", int(46 * cb), Tema.CORAL, 1.0)
	if s.estado == Surfista.VOANDO and s.t_ar > 0.15:
		var g := absf(rad_to_deg(s.giro_ar))
		Tema.texto(self, Vector2(W.x * 0.5, 128), "%d°" % int(g), "num", 72, Tema.ESPUMA, 0.5)


## Passo atual da primeira aula, no alto e à esquerda.
func _aula(W: Vector2) -> void:
	if se.aula == null:
		return
	var i := se.aula.atual()
	if i < 0 or _tubo > 0.01 or se.eu.estado in [Surfista.VOANDO, Surfista.MERGULHO, Surfista.TERRA]:
		return
	var p: Array = Aula.PASSOS[i]
	var e := Tema.sai(se.aula.t_feito * 1.6)
	var o := Vector2(40.0 - (1.0 - e) * 60.0, 36.0)
	var n := Aula.PASSOS.size()
	Tema.caixa(self, Rect2(o, Vector2(430, 104)), Color(0.024, 0.075, 0.106, 0.78), 6)
	Tema.tecla(self, o + Vector2(20, 40), p[1], 34)
	var x := 34.0 + maxf(Tema.largura(Controle.tecla(p[1]), "cond_b", 20) + 20.0, 34.0)
	Tema.texto(self, o + Vector2(x, 49), str(p[2]), "cond_b", 28, Tema.ESPUMA)
	Tema.texto(self, o + Vector2(20, 82), str(p[3]), "txt", 17, Tema.CINZA)
	for k in n:
		draw_rect(Rect2(o.x + 430.0 * k / n + 1.0, o.y + 101, 430.0 / n - 2.0, 3), Tema.LAGOA if k < i else Color(Tema.ESPUMA, 0.25))


## Profundidade e achados, só debaixo d'água.
func _mergulho(W: Vector2) -> void:
	var s := se.eu
	if s.estado != Surfista.MERGULHO:
		return
	Tema.texto(self, Vector2(54, W.y - 60), ("%.1f" % s.prof).replace(".", ","), "num", 88, Tema.ESPUMA)
	Tema.texto(self, Vector2(54, W.y - 34), "m de profundidade", "cond", 22, Tema.CINZA)


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


# ------------------------------------------------------------------ corpo, fôlego e mar

func _corpo(W: Vector2) -> void:
	var s := se.eu
	var b := Vector2(W.x - 54, W.y - 54)
	if s.dano != null and (s.dano.vida() < 0.995 or s.dano.prancha < 0.995):
		var o := b + Vector2(-26, -118)
		var P := s.dano.partes
		var f := func(k: String) -> Color:
			var v: float = P[k]
			return Color(0.96, 0.95, 0.92, 0.55).lerp(Tema.PERIGO, clampf((1.0 - v) * 2.2, 0.0, 1.0))
		draw_circle(o + Vector2(0, 0), 9, f.call("cabeca"), true, -1, true)
		draw_line(o + Vector2(0, 14), o + Vector2(0, 46), f.call("tronco"), 17.0, true)
		draw_line(o + Vector2(-13, 16), o + Vector2(-20, 48), f.call("braco_e"), 7.0, true)
		draw_line(o + Vector2(13, 16), o + Vector2(20, 48), f.call("braco_d"), 7.0, true)
		draw_line(o + Vector2(-5, 50), o + Vector2(-8, 92), f.call("perna_e"), 8.0, true)
		draw_line(o + Vector2(5, 50), o + Vector2(8, 92), f.call("perna_d"), 8.0, true)
		if s.dano.prancha < 0.995:
			var q := o + Vector2(-52, 0)
			var cor := Color(0.96, 0.95, 0.92, 0.6).lerp(Tema.PERIGO, 1.0 - s.dano.prancha)
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -10), q + Vector2(9, 14), q + Vector2(10, 50), q + Vector2(6, 90), q + Vector2(-6, 90), q + Vector2(-10, 50), q + Vector2(-9, 14)]), cor)
			if s.dano.quebrada:
				draw_line(q + Vector2(-13, 44), q + Vector2(13, 38), Tema.TINTA, 5.0, true)
	if not _nota.is_empty() and _nota["eu"] and s.estado != Surfista.MERGULHO:
		return                       # o painel dos juízes ocupa este lugar
	if s.folego < 0.98 or s.estado in [Surfista.MERGULHO, Surfista.CAINDO]:
		var nota_na_tela: bool = not _nota.is_empty() and _nota["eu"]
		var c := Vector2(W.x * 0.5 - (430.0 if nota_na_tela else 0.0), W.y - (182.0 if nota_na_tela else 92.0))
		var cor := Tema.LAGOA if s.folego > 0.35 else (Tema.PERIGO if fmod(_t, 0.5) < 0.3 else Tema.SOL)
		draw_arc(c, 30, 0, TAU, 48, Color(0, 0, 0, 0.45), 8.0, true)
		draw_arc(c, 30, -PI * 0.5, -PI * 0.5 + TAU * clampf(s.folego, 0.0, 1.0), 48, cor, 6.0, true)
		Tema.texto(self, c + Vector2(0, 8), str(roundi(s.folego * 100)), "num_m", 24, Tema.ESPUMA, 0.5)
		Tema.texto(self, c + Vector2(0, 52), "fôlego", "cond", 18, Tema.CINZA, 0.5)
	elif s.estado == Surfista.REMANDO and s.energia < 0.985:
		var r := Rect2(W.x * 0.5 - 90, W.y - 46, 180, 5)
		draw_rect(r, Color(0, 0, 0, 0.4))
		draw_rect(Rect2(r.position, Vector2(180 * s.energia, 5)), Tema.LAGOA if s.energia > 0.35 else Tema.SOL)


## Leitura do horizonte: cada onda que vem, na distância e na altura certas.
func _series(W: Vector2) -> void:
	var s := se.eu
	if not s.estado in [Surfista.REMANDO, Surfista.SENTADO, Surfista.NADANDO] or _on > 0.3:
		return
	var m := s.mar
	var x := W.x - 54.0
	var y0 := 60.0
	var alt := 230.0
	Tema.caixa(self, Rect2(x - 86, y0 - 24, 100, alt + 64), Color(0.024, 0.075, 0.106, 0.55), 6)
	Tema.texto(self, Vector2(x - 36, y0), "mar", "cond", 18, Tema.CINZA, 0.5)
	var prox := 1e9
	for o in m.ondas:
		var d := s.pos.z - o.zc
		if d < -8.0 or d > 230.0:
			continue
		var y := y0 + alt - 8.0 - clampf(d / 230.0, 0.0, 1.0) * (alt - 24.0)
		var h := o.forca * m.altura
		var w := 14.0 + 13.0 * h
		w = minf(w, 80.0)
		draw_line(Vector2(x - 36 - w * 0.5, y), Vector2(x - 36 + w * 0.5, y), Tema.SOL if o.serie else Color(Tema.ESPUMA, 0.5), 5.0 if o.serie else 3.0, true)
		if d > 4.0 and o.serie and d < prox:
			prox = d
	draw_circle(Vector2(x - 36, y0 + alt - 4), 5, Tema.CORAL, true, -1, true)
	if prox < 1e8:
		Tema.texto(self, Vector2(x - 36, y0 + alt + 28), "série %ds" % maxi(roundi(prox / m.cb * 0.72), 0), "cond_b", 20, Tema.SOL, 0.5)
	else:
		Tema.texto(self, Vector2(x - 36, y0 + alt + 28), "calmaria", "cond", 19, Tema.CINZA, 0.5)


func _dicas(W: Vector2) -> void:
	var d := se.dicas()
	if d.is_empty() or (not _nota.is_empty() and _nota["eu"] and se.eu.estado != Surfista.MERGULHO):
		return
	var forte: bool = d[0].size() > 2
	var tot := 0.0
	for q: Array in d:
		tot += Tema.largura(Controle.tecla(q[0]), "cond_b", 18) + 24 + Tema.largura(q[1], "txt_b", 20) + 40
	var x := W.x * 0.5 - tot * 0.5
	var y := W.y - (150.0 if se.eu.folego < 0.98 or se.eu.estado in [Surfista.MERGULHO, Surfista.CAINDO] else 84.0)
	if forte:
		var p := 0.5 + 0.5 * sin(_t * 11.0)
		Tema.caixa(self, Rect2(x - 22, y - 28, tot + 14, 56), Color(Tema.CORAL, 0.88), 6)
		draw_rect(Rect2(x - 22, y + 28, (tot + 14) * p, 3), Tema.ESPUMA)
	for q: Array in d:
		if not forte:
			var lw := Tema.largura(q[1], "txt_b", 20)
			Tema.caixa(self, Rect2(x - 10, y - 21, lw + Tema.largura(Controle.tecla(q[0]), "cond_b", 18) + 46, 42), Color(0.024, 0.075, 0.106, 0.55), 6)
		x += Tema.tecla(self, Vector2(x, y), q[0], 30) + 10
		x += Tema.texto(self, Vector2(x, y + 7), q[1], "txt_b", 20, Tema.ESPUMA) + 40


# ------------------------------------------------------------------ escola

## Cartão da lição, no alto à esquerda, com o andamento embaixo.
## Lição da escola: título, o que fazer, por quê e as teclas ao lado do cartão.
func _escola(u: Escola) -> void:
	if u.pronta():
		return
	var l: Array = Escola.LICOES[u.i]
	var ent := Tema.sai(clampf(u.t_ok * 2.2, 0.0, 1.0))      # o cartão novo entra deslizando
	var w := 560.0
	var o := Vector2(56.0 - 60.0 * (1.0 - ent), 56.0)
	Tema.caixa(self, Rect2(o, Vector2(w, 208)), Color(Tema.TINTA, 0.84 * ent), 6)
	for q in Escola.LICOES.size():
		var c := Tema.LAGOA if q < u.i else (Tema.CORAL if q == u.i else Color(1, 1, 1, 0.16))
		draw_rect(Rect2(o + Vector2(26 + q * 30.0, 24), Vector2(24, 5)), Color(c, c.a * ent))
	Tema.texto(self, o + Vector2(w - 26, 33), "Lição %d de %d" % [u.i + 1, Escola.LICOES.size()], "txt", 17, Color(Tema.CINZA, ent), 1.0)
	Tema.texto(self, o + Vector2(26, 78), str(l[0]).to_upper(), "tit", 34, Color(Tema.ESPUMA, ent))
	var y := o.y + 110.0
	for q: Array in [[l[1], Tema.ESPUMA], [l[2], Tema.CINZA]]:
		for t: String in _quebra(q[0], w - 52.0, 19):
			Tema.texto(self, Vector2(o.x + 26, y), t, "txt", 19, Color(q[1], ent))
			y += 24.0
	var x := o.x + w + 14.0
	for a: String in l[3]:
		x += Tema.tecla(self, Vector2(x, o.y + 24), a, 34) + 8.0
	draw_rect(Rect2(o + Vector2(0, 204), Vector2(w * clampf(u.k, 0.0, 1.0), 4)), Color(Tema.CORAL, ent))


## Quebra um texto em linhas que cabem na largura.
static func _quebra(t: String, w: float, tam: int) -> Array:
	var l := [""]
	for p in t.split(" "):
		var n: String = p if l[-1] == "" else l[-1] + " " + p
		if Tema.largura(n, "txt", tam) > w and l[-1] != "":
			l.append(p)
		else:
			l[-1] = n
	return l


# ------------------------------------------------------------------ juízes, avisos e replay

func _juizes(W: Vector2) -> void:
	var t: float = _nota["t"]
	var r: Dictionary = _nota["r"]
	var eu: bool = _nota["eu"]
	var fim := 6.0 if eu else 3.6
	var a := Tema.sai(t * 2.6) * clampf((fim - t) * 2.5, 0.0, 1.0)
	if not eu:
		# nota de adversário: faixa pequena embaixo do placar
		var y2 := 36.0 + 38 + 44 * (se.bateria.gente.size() if se.bateria != null else 0) + 48
		Tema.caixa(self, Rect2(40, y2, 372, 44), Color(Tema.TINTA, 0.9 * a), 0)
		draw_rect(Rect2(40, y2, 7, 44), Color(_nota["cor"], a))
		Tema.texto(self, Vector2(62, y2 + 30), str(_nota["nome"]), "cond_b", 22, Color(Tema.ESPUMA, a))
		Tema.texto(self, Vector2(398, y2 + 32), _n(r["nota"]), "num", 32, Color(Tema.SOL if float(r["nota"]) >= 8.0 else Tema.ESPUMA, a), 1.0)
		return
	var L := 760.0
	var o := Vector2(W.x * 0.5 - L * 0.5, W.y - 236 + (1.0 - a) * 40.0)
	Tema.caixa(self, Rect2(o, Vector2(L, 132)), Color(Tema.TINTA, 0.93 * a), 0)
	draw_rect(Rect2(o, Vector2(L, 4)), Color(_nota["cor"], a))
	var js: Array = r["juizes"]
	var hi := js.max() as float
	var lo := js.min() as float
	var ch := false
	var cl := false
	for i in js.size():
		var x := o.x + 24 + i * 88.0
		var e := clampf((t - 0.35 - i * 0.16) * 5.0, 0.0, 1.0)
		var fora := false
		if js[i] == hi and not ch:
			ch = true; fora = true
		elif js[i] == lo and not cl:
			cl = true; fora = true
		Tema.texto(self, Vector2(x, o.y + 34), "juiz %d" % (i + 1), "cond", 18, Color(Tema.CINZA, a))
		var cor := Color(Tema.CINZA if fora and t > 1.4 else Tema.ESPUMA, a * e)
		var w := Tema.texto(self, Vector2(x, o.y + 78), ("%.1f" % js[i]).replace(".", ","), "num_m", 44, cor)
		if fora and t > 1.4:
			draw_line(Vector2(x - 2, o.y + 63), Vector2(x + w + 2, o.y + 63), Color(Tema.CORAL, a), 3.0, true)
	var resumo: Array = []
	if float(r["tempo"]) > 0.0:
		resumo.append(("%.0f s" % r["tempo"]))
		resumo.append(("%.0f m" % r["dist"]))
		resumo.append(("%.0f km/h" % r["vel"]))
	var ms := {}
	for m: Dictionary in r["manobras"]:
		ms[m["nome"]] = int(ms.get(m["nome"], 0)) + 1
	var lm: Array = []
	for k: String in ms:
		lm.append(_cap(k) + (" ×%d" % ms[k] if ms[k] > 1 else ""))
	var linha := "   ".join(resumo) + ("   " + ", ".join(lm.slice(0, 4)) if not lm.is_empty() else "")
	Tema.texto(self, Vector2(o.x + 24, o.y + 114), linha, "txt", 17, Color(Tema.CINZA, a))
	var en := Tema.sai((t - 1.5) * 3.0)
	if t > 1.5:
		var nf: float = r["nota"]
		var mostra := nf * en
		var cor := Tema.SOL if nf >= 8.0 else Tema.ESPUMA
		Tema.texto(self, Vector2(o.x + L - 26, o.y + 98), _n(mostra), "num", 108, Color(cor, a), 1.0)
		if nf >= 8.0 and en >= 1.0:
			Tema.texto(self, Vector2(o.x + L - 28, o.y + 122), "excelente" if nf < 9.99 else "nota dez", "cond_b", 20, Color(Tema.SOL, a), 1.0)


func _faixa(W: Vector2) -> void:
	var a := Tema.sai(_aviso_t * 4.0) * clampf((3.2 - _aviso_t) * 2.5, 0.0, 1.0)
	var w := Tema.largura(_aviso, "cond_b", 34) + 64
	var r := Rect2(W.x * 0.5 - w * 0.5, 190, w, 58)
	draw_rect(Rect2(r.position + Vector2(w * 0.5 * (1.0 - a), 0), Vector2(w * a, 58)), Color(Tema.TINTA, 0.9))
	draw_rect(Rect2(r.position + Vector2(w * 0.5 * (1.0 - a), 54), Vector2(w * a, 4)), Tema.CORAL)
	Tema.texto(self, Vector2(W.x * 0.5, 230), _aviso, "cond_b", 34, Color(Tema.ESPUMA, a), 0.5)


func _tarja(W: Vector2) -> void:
	var h := 54.0
	draw_rect(Rect2(0, 0, W.x, h), Color(0.01, 0.02, 0.03, 0.96))
	draw_rect(Rect2(0, W.y - h, W.x, h), Color(0.01, 0.02, 0.03, 0.96))
	if fmod(_t, 1.1) < 0.75:
		draw_circle(Vector2(54, h * 0.5), 7, Tema.CORAL, true, -1, true)
	Tema.texto(self, Vector2(74, h * 0.5 + 9), "Replay" + (" em câmera lenta" if replay_lento else ""), "cond_b", 25, Tema.ESPUMA)
	Tema.texto(self, Vector2(W.x - 54, h * 0.5 + 9), se.titulo, "cond", 23, Tema.CINZA, 1.0)
	var x := 54.0
	for q: Array in [["replay", "Sair"], ["camera", "Trocar câmera"], ["tubo", "Câmera lenta"]]:
		x += Tema.tecla(self, Vector2(x, W.y - h * 0.5), q[0], 26) + 9
		x += Tema.texto(self, Vector2(x, W.y - h * 0.5 + 6), q[1], "txt", 17, Tema.ESPUMA) + 32
