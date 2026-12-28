class_name Vinheta
extends Hud
## O que a transmissão desenha por cima da imagem: vinheta de corte, selo de replay, abertura e nome do atleta.
## Usa as peças e as cores do Hud, então acompanha a identidade do jogo.

var dir: Diretor
var _bar := 0.0                    # faixas de cinema


func _init() -> void:
	super._init()
	remove_from_group("legendas")


func _process(dt: float) -> void:
	time += dt
	_bar = move_toward(_bar, 1.0 if dir.no_ar() else 0.0, 1.0 if Hud.calm else dt * 3.0)
	var was := visible
	visible = dir.on() and (dir.no_ar() or dir._wipe >= 0.0 or _bar > 0.0)
	if visible or was:
		queue_redraw()


func _draw() -> void:
	W = size.x
	H = size.y
	if _bar > 0.0:
		var b := H * 0.062 * ease_out(_bar)
		draw_rect(Rect2(0, 0, W, b), Color.BLACK)
		draw_rect(Rect2(0, H - b, W, b), Color.BLACK)
	match dir.estado:
		"abre": _abre()
		"replay": _replay()
		"vencedor": _vencedor()
	if dir._wipe >= 0.0:
		_corte(dir._wipe / Diretor.FECHO)


func _in(t: float, a: float, d := 0.35) -> float:
	return ease_out(clampf((t - a) / d, 0, 1))


## Três degraus de pódio sobem, fecham a tela e saem por cima. u: 0 a 1 fechando, 1 a 2 abrindo.
func _corte(u: float) -> void:
	if Hud.calm:
		draw_rect(Rect2(0,0,W,H),Color(NAVY,clampf(1.0-absf(1.0-u),0,1)))
		return
	var cols := [TEAL, GOLD, CORAL, NAVY]
	for i in 4:
		var a := ease_out(clampf(u * 1.55 - i * 0.18, 0, 1))
		var z := ease_out(clampf((u - 1.0) * 1.55 - i * 0.14, 0, 1))
		# os degraus: o do meio é o mais alto
		for k in 3:
			var x0 := W * (k / 3.0) - (30.0 if k > 0 else 40.0)
			var x1 := W * ((k + 1) / 3.0) + (30.0 if k < 2 else 40.0)
			var lag: float = [0.10, 0.0, 0.18][k]
			var top := H * (1.0 - 1.12 * clampf(a * (1.0 + lag) - lag, 0, 1))
			var bot := H * (1.0 - 1.12 * clampf(z * (1.0 + lag) - lag, 0, 1)) + H * 0.06
			if bot - top > 1.0 and z < 1.0:
				draw_colored_polygon(PackedVector2Array([Vector2(x0 + 30, top), Vector2(x1 + 30, top), Vector2(x1 - 30, bot), Vector2(x0 - 30, bot)]), cols[i])
	var m := clampf(1.0 - absf(u - 1.0) * 3.2, 0, 1)
	if m > 0.0:
		var c := Vector2(W * 0.5, H * 0.5)
		for k: Array in [[-1, 0.55, TEAL], [0, 1.0, GOLD], [1, 0.36, CORAL]]:
			var hh := 150.0 * float(k[1]) * m
			slab(Rect2(c.x - 40 + int(k[0]) * 88, c.y + 75 - hh, 80, hh), Color(k[2], m), 10)


func _replay() -> void:
	var l := dir.legenda()
	if l.is_empty():
		return
	var y := H * 0.062 + 26.0
	var p := 1.0 if Hud.calm else 0.75 + 0.25 * sin(time * 5.0)
	if dir.resumo:
		slab(Rect2(60, y + 74, 316, 38), Color(GOLD, 0.96), 10)
		text(Vector2(78, y + 94), "MELHORES MOMENTOS", 23, NAVY, "destaque", -1)
	slab(Rect2(60, y, 226, 52), CORAL, 14)
	draw_colored_polygon(PackedVector2Array([Vector2(94, y + 26), Vector2(110, y + 15), Vector2(110, y + 37)]), Color(1, 1, 1, p))
	draw_colored_polygon(PackedVector2Array([Vector2(110, y + 26), Vector2(126, y + 15), Vector2(126, y + 37)]), Color(1, 1, 1, p))
	text(Vector2(140, y + 27), "REPLAY", 34, WHITE, "destaque", -1)
	if str(l[1]) != "":
		var w := minf(W - 624.0, text_w(l[1], 27, "texto_forte") + 116.0)
		slab(Rect2(292, y, w, 52), Color(NAVY, 0.9), 14)
		flag(l[2], Rect2(316, y + 12, 38, 28))
		text(Vector2(368, y + 27), l[1], 27, WHITE, "texto_forte", -1, 0, w - 94)
	# régua do lance: onde está e o ritmo da câmera lenta
	var s: Dictionary = dir._shots[dir._shot]
	var u := (float(s["t"]) - float(s["t0"])) / maxf(0.01, float(s["t1"]) - float(s["t0"]))
	var r := Rect2(60, y + 58, 226, 5)
	draw_rect(r, Color(NAVY,0.78))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(u,0,1), 5)), GOLD)
	var peak := clampf((s["tm"] - s["t0"]) / maxf(0.01, s["t1"] - s["t0"]), 0, 1)
	draw_rect(Rect2(r.position.x + r.size.x*peak - 1, y + 55, 3, 11), WHITE)
	var angle := "NO AR" if dir.original_view else str(s.get("angle","CÂMERA %02d" % (dir._shot + 1)))
	var specialty := str(s.get("specialty",""))
	if specialty != "" and str(l[1]) != "" and not dir.resumo and W >= 1350.0:
		var label := specialty.to_upper()
		var width := minf(W - 646.0,text_w(label,20,"titulo")+46.0)
		slab(Rect2(292,y+57,width,36),Color(NAVY,0.89),9)
		text(Vector2(315,y+75),label,20,GOLD,"titulo",-1,0,width-46.0)
	var speed := "PAUSA" if dir.paused else "%s×" % Sport.num(l[0],2)
	slab(Rect2(W - 318,y,258,52), Color(NAVY,0.92), 14)
	text(Vector2(W-294,y+26),angle,21,WHITE,"texto_forte",-1)
	text(Vector2(W-81,y+26),speed,26,GOLD,"numero",1)
	_dados_do_lance(s, y + 66.0)
	var buttons := "{cam} " + ("Câmera do replay" if dir.original_view else "Câmera original") + "     {y} " + ("Câmera lenta" if dir.real_time else "Tempo real")
	buttons += "    {x} " + ("Retomar" if dir.paused else "Pausa") + "    {left}{right} " + ("Quadro" if dir.paused else "Buscar") + "    {r} Lance    {l} Início"
	var base := H - H*0.062 - 34
	if dir.paused:
		var bar := Rect2(82,base-62,W-164,7)
		draw_rect(bar,Color(NAVY,0.92))
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*u,7)),GOLD)
		draw_rect(Rect2(bar.position.x+bar.size.x*peak-1,base-67,3,17),CORAL)
		draw_circle(Vector2(bar.position.x+bar.size.x*u,base-58.5),8,WHITE)
		var rel := float(s.t)-float(s.tm)
		text(Vector2(W*0.5,base-91),("+" if rel>0 else "")+Sport.num(rel,2)+" s",25,WHITE,"numero",0,3)
	slab(Rect2(60,base-21,hint_w(buttons,20)+42,42), Color(NAVY,0.88),12)
	hint_at(Vector2(80,base),buttons,20,WHITE)
	if dir._t > 0.7:
		_pula()


## Cartão do lance: o que a fita da bola mediu. Entra quando a bola sai e fica até o fim do plano.
func _dados_do_lance(s: Dictionary, y: float) -> void:
	var r := dir.rastro
	if r == null or not r.ok or dir.original_view or r.dados.is_empty() or not Save.opt("rastro"):
		return
	var u := 1.0 if Hud.calm else smoothstep(r.ta - 0.02, r.ta + 0.08, float(s["t"]))
	if u <= 0.01:
		return
	var w := 258.0
	var h := 40.0 + 58.0 * r.dados.size()
	var o := Vector2(W - 60.0 - w + (1.0 - u) * 60.0, y)
	al = u
	slab(Rect2(o, Vector2(w, h)), Color(NAVY, 0.92), 14)
	draw_rect(Rect2(o + Vector2(0, 0), Vector2(w, 4)), Color(GOLD, u))
	text(o + Vector2(20, 24), r.titulo, 21, GOLD, "texto_forte", -1)
	for i in r.dados.size():
		var q: Array = r.dados[i]
		var yy := o.y + 48.0 + 58.0 * i
		text(Vector2(o.x + 20, yy + 4), str(q[0]), 15, CHALK, "texto_forte", -1)
		text(Vector2(o.x + 20, yy + 30), str(q[1]), 32, WHITE, "numero", -1)
	al = 1.0


func _pula() -> void:
	var g := key_w("ok", 28.0)
	var tw := text_w("pular", 22, "texto_forte")
	var x := W - 70 - g - tw - 12
	var y := H - H * 0.062 - 34
	key(Vector2(x, y), "ok", 28.0)
	text(Vector2(x + g + 12, y), "pular", 22, WHITE, "texto_forte", -1, 5)


func _abre() -> void:
	var s := dir.sport
	var ev := s.ev
	var t := dir.t_abre()
	var x := maxf(50, W * 0.048)
	var y := H * 0.062 + 26
	# Identidade da transmissão na área segura da TV.
	var live := Rect2(x,y,244,44)
	slab(live,Color(NAVY,0.94),12)
	art("marca_branca",Vector2(x+16,y+11),22)
	draw_rect(Rect2(x+132,y+10,1,24),Color(DIM,0.5))
	draw_circle(Vector2(x+151,y+22),5,CORAL)
	text(Vector2(x+165,y+22),"AO VIVO",16,WHITE,"texto_forte",-1)
	text(Vector2(W-x,y+21),"JOGOS MUNDIAIS   /   2028",21,WHITE,"texto_forte",1,5)
	var has_subject := s.portrait.subject != null
	var show_title := dir._t < Portrait.POSE or not has_subject and not dir.na_entrada()
	var progress := t / (Portrait.END if has_subject or t < Portrait.POSE else 3.0)
	if dir.entrada != null and dir.entrada.dur > 0.0:
		progress = dir._t / (Portrait.END + dir.entrada.dur)
	var rail := Rect2(x, H * 0.938 - 8, W - 2*x, 3)
	draw_rect(rail,Color(WHITE,0.26))
	draw_rect(Rect2(rail.position, Vector2(rail.size.x * clampf(progress,0,1), 3)),GOLD)
	if show_title and not s.clima.is_empty() and not s.clima.coberto:
		# As mesmas condições que afetam a bola e a tração na pista.
		var line := Clima.texto(s.clima)
		var width := minf(W - 2.0*x, text_w(line,19,"texto_forte")+36.0)
		var fade := 1.0 if calm else _in(t,0.22,0.28)
		if fade > 0.0:
			al = fade
			slab(Rect2(W-x-width,y+50,width,38),Color(NAVY,0.84*fade),10)
			text(Vector2(W-x-17,y+69),line,19,WHITE,"texto_forte",1,0,width-34.0)
			al = 1.0
	if show_title:
		var k := 1.0 if calm else _in(t,0.04,0.27)
		if k > 0:
			var sport_name := str(ev["esporte"]).to_upper()
			var category: String = {"m":"MASCULINO","f":"FEMININO","x":"MISTO"}.get(ev.get("sexo",""),"")
			var header := sport_name + ("    /    " + category if category != "" else "")
			var title := str(ev["prova"])
			var wide := minf(W - 2*x, maxf(560, maxf(text_w(header,22,"texto_forte"),text_w(title,64,"cartaz"))+164))
			var left := x - (1.0-k)*78
			var top := H*0.938-224.0
			grad(Rect2(0,top-95,W,310),Color(NAVY,0.0),Color(NAVY,0.74),true)
			slab(Rect2(left,top,wide,122),Color(NAVY,0.96*k),26)
			draw_rect(Rect2(left,top,6,122),Color(GOLD,k))
			al = k
			icon(ev["esporte"],Vector2(left+60,top+60),69,GOLD)
			text(Vector2(left+119,top+31),header,22,GOLD,"texto_forte",-1,0,wide-153)
			text(Vector2(left+116,top+78),title,64,WHITE,"cartaz",-1,0,wide-148)
			if s is Duel:
				var d := s as Duel
				var a := d.P()
				var b := d.foe_p()
				var phase: String = d.NAMES.get(d.stage,"CONFRONTO")
				var band := minf(wide,W-2*x-188)
				slab(Rect2(left,top+124,band,46),Color(CHALK,k),12)
				text(Vector2(left+16,top+147),phase,17,NAVY,"texto_forte",-1,0,band*0.27)
				var cursor := left+band*0.31
				flag(a["pais"],Rect2(cursor,top+135,33,24))
				text(Vector2(cursor+42,top+147),d.name_of(a),20,NAVY,"destaque",-1,0,band*0.31-49)
				text(Vector2(left+band*0.645,top+147),"×",22,NAVY,"texto_forte")
				cursor = left+band*0.68
				flag(b["pais"],Rect2(cursor,top+135,33,24))
				text(Vector2(cursor+42,top+147),d.name_of(b),20,NAVY,"destaque",-1,0,band*0.32-56)
			elif ev.has("rm"):
				var conta := func(v: float) -> String: return Sport.fmt_time(v, int(ev.get("dec", 2))) if ev.get("un", "") == "s" else Sport.num(v, int(ev.get("dec", 2))) + " " + str(ev.get("un", ""))
				var line := "Recorde mundial    " + str(conta.call(float(ev["rm"])))
				if ev.has("rj"):
					line += "      Recorde dos Jogos    " + str(conta.call(float(ev["rj"])))
				slab(Rect2(left,top+124,text_w(line,22,"texto_forte")+44,46),Color(CHALK,k),10)
				text(Vector2(left+22,top+147),line,22,NAVY,"texto_forte",-1)
			al = 1.0
	elif dir.na_entrada():
		_entrada(dir._t - Portrait.POSE)
	else:
		_nome(s.P(), "", 1.0 if calm else _in(t,Portrait.POSE,0.28))
		if s is Duel and (s as Duel).home.size() == 1 and (s as Duel).away.size() == 1:
			_ficha(s as Duel, 1.0 if calm else _in(t, Portrait.POSE + 0.3, 0.4))
	if t > 0.55:
		_pula()


## Ficha comparada de um duelo: idade, altura, peso e envergadura dos dois, com quem leva vantagem em destaque.
func _ficha(d: Duel, a: float) -> void:
	if a <= 0.01:
		return
	var pair := [d.P(), d.foe_p()]
	var w := 470.0
	var x := W - 70.0 - w + (1.0 - a) * 90.0
	var y := H * 0.5 - 176.0
	al = a
	slab(Rect2(x, y, w, 82), Color(NAVY, 0.96), 20)
	rect(Rect2(x, y + 86, w, 4 * 52 + 8), Color(NAVY, 0.88), 0)
	for i in 2:
		var p: Dictionary = pair[i]
		flag(str(p["pais"]), Rect2(x + (18 if i == 0 else w - 64), y + 13, 46, 32))
		text(Vector2(x + (18 if i == 0 else w - 18), y + 63), str(p.get("sobrenome", "")), 23, GOLD if i == 0 else TEAL, "destaque", -1 if i == 0 else 1, 0, w * 0.5 - 40)
	text(Vector2(x + w * 0.5, y + 30), "×", 34, WHITE, "destaque")
	var sp := [pair[0]["spec"], pair[1]["spec"]]
	var rows: Array = [["IDADE", [], ""], ["ALTURA", [], " m"], ["PESO", [], " kg"], ["ENVERGADURA", [], " m"]]
	for i in 2:
		var q: Dictionary = sp[i]
		rows[0][1].append(float(q["idade"]))
		rows[1][1].append(float(q["altura"]))
		rows[2][1].append(float(Person.Physique.weight_kg(q, pair[i].get("sexo") == "f")))
		rows[3][1].append(float(q["altura"]) * float((q.get("porte", {}) as Dictionary).get("envergadura", 1.01)))
	for k in rows.size():
		var r: Array = rows[k]
		var cy := y + 90.0 + 52.0 * k + 27.0
		text(Vector2(x + w * 0.5, cy), r[0], 18, DIM, "texto_forte")
		for i in 2:
			var v: float = r[1][i]
			var mais: bool = v > float(r[1][1 - i]) + 0.004 and k in [1, 3]
			text(Vector2(x + (18 if i == 0 else w - 18), cy), (Sport.num(v, 2) if r[2] == " m" else str(int(v))) + str(r[2]), 28, (GOLD if i == 0 else TEAL) if mais else WHITE, "numero", -1 if i == 0 else 1)
	al = 1.0


## Entrada em cena: a escalação do time na lateral, ou a raia e o nome de cada finalista.
func _entrada(t: float) -> void:
	var e := dir.entrada
	var s := dir.sport
	var who := e.atual()
	if e.tipo == "raias":
		if who.is_empty():
			return
		var i := e.gente.size() - e.foco if s.ev.get("script") == "swim" else e.foco + 1
		var run: Variant = s.get("run")
		var k := s.ath.find(e.gente[e.foco])
		if run is Array and k >= 0 and k < run.size() and run[k] is Dictionary and run[k].has("lane"):
			i = int(run[k]["lane"]) + 1
		var y := H * 0.938 - 128.0
		var n := Person.full(who)
		var w := maxf(text_w(n, 44, "destaque") + 214.0, 470.0)
		slab(Rect2(60, y, w, 74), Color(NAVY, 0.94), 18)
		slab(Rect2(60, y, 74, 74), GOLD if who.get("eu", false) else TEAL, 18)
		text(Vector2(97, y + 39), str(i), 46, NAVY, "numero")
		flag(str(who["pais"]), Rect2(156, y + 20, 48, 34))
		text(Vector2(222, y + 39), n, 44, WHITE, "destaque", -1, 0, w - 190)
		return
	if not s is Duel:
		return
	var d := s as Duel
	if e.rival_shot:
		var other := e.rival.info
		var height := float(other.spec.altura)
		var y := H*0.938-132
		var x := W*0.052
		var w := minf(W*0.60,maxf(445,text_w(Person.full(other),38,"destaque")+148))
		slab(Rect2(x,y,w,94),Color(NAVY,0.95),16)
		flag(other.pais,Rect2(x+20,y+25,55,40))
		text(Vector2(x+94,y+28),Person.full(other),38,WHITE,"destaque",-1,0,w-106)
		var label := "%s    /    Nº %d    /    %d cm" % [d.name_of(d.foe_p()),int(other.get("num",1)),roundi(height*100.0)]
		text(Vector2(x+94,y+68),label,21,GOLD,"texto_forte",-1,0,w-106)
		return
	if e.foco < 0:
		# os dois times andando: o confronto no rodapé
		var a := _in(t, 0.15)
		var y := H * 0.938 - 110.0
		var c := W * 0.5
		al = a
		slab(Rect2(c - 420, y, 840, 72), Color(NAVY, 0.93), 20)
		flag(d.P()["pais"], Rect2(c - 388, y + 19, 50, 35))
		text(Vector2(c - 322, y + 38), d.name_of(d.P()), 36, WHITE, "destaque", -1, 0, 270)
		text(Vector2(c, y + 38), "×", 38, GOLD, "destaque")
		flag(d.foe_p()["pais"], Rect2(c + 338, y + 19, 50, 35))
		text(Vector2(c + 322, y + 38), d.name_of(d.foe_p()), 36, WHITE, "destaque", 1, 0, 270)
		al = 1.0
		return
	var n := e.gente.size()
	var row := clampf(H * 0.56 / maxf(n, 1), 30.0, 46.0)
	var top := H * 0.5 - row * n * 0.5 - 6.0
	var x := maxf(50, W * 0.048)
	slab(Rect2(x, top - 62, 392, 54), Color(NAVY, 0.95), 16)
	flag(d.P()["pais"], Rect2(x + 16, top - 50, 42, 30))
	text(Vector2(x + 72, top - 34), "ESCALAÇÃO", 27, GOLD, "destaque", -1)
	text(Vector2(x + 376, top - 34), str(d.P()["pais"]), 25, WHITE, "destaque", 1)
	for k in n:
		var p: Dictionary = e.gente[n - 1 - k].info       # do capitão para a ponta
		var on := n - 1 - k == e.foco
		var y := top + k * row
		rect(Rect2(x, y, 392, row - 3), Color(GOLD, 0.96) if on else Color(NAVY, 0.80), 5)
		var ink := NAVY if on else WHITE
		text(Vector2(x + 34, y + row * 0.5), str(p.get("num", k + 1)), row * 0.60, ink, "numero")
		text(Vector2(x + 66, y + row * 0.5), str(p.get("sobrenome", "")), row * 0.58, ink, "texto_forte", -1, 0, 300)


func _vencedor() -> void:
	var w := dir.campeao()
	if w == null:
		return
	var place := dir._lugar(w) - 1
	var p: Dictionary = dir.sport.results[place]["p"] if place < dir.sport.results.size() else dir.sport.P()
	var r: Dictionary = dir.sport.results[place] if place < dir.sport.results.size() else {}
	var solto := dir.solta != null and dir.solta.ativo
	_nome(p, str(r.get("txt", "")), _in(dir._t, 0.45) * (1.0 if not solto else clampf(3.0 - dir.solta.t, 0.0, 1.0)), place)
	if dir.solta != null and dir._t > 0.9:
		var base := H - H * 0.062 - 34
		slab(Rect2(60, base - 21, hint_w(FestaLivre.DICA, 20) + 42, 42), Color(NAVY, 0.88), 12)
		hint_at(Vector2(80, base), FestaLivre.DICA, 20, WHITE)
	elif dir._t > 0.7:
		_pula()


## Tarja com o nome: medalha ou país, atleta e marca.
func _nome(p: Dictionary, marca: String, a: float, place := -1) -> void:
	if a <= 0.01:
		return
	var n := str(p["time"]) if place >= 0 and p.has("time") else Person.full(p)
	var y := H * 0.938 - 172.0
	var w := minf(W - 190, maxf(text_w(n, 50, "destaque") + 190.0, 470.0))
	slab(Rect2(70, y, w * a, 78), Color(NAVY, 0.94), 20)
	slab(Rect2(58, y, 14, 78), [GOLD, SILVER, BRONZE][place] if place >= 0 and place < 3 else CORAL, 6)
	if a < 0.6:
		return
	var k := (a - 0.6) * 2.5
	flag(str(p["pais"]), Rect2(104, y + 19, 54, 40))
	text(Vector2(178, y + 41), n, 50, Color(1, 1, 1, k), "destaque", -1, 0, w * a - 134)
	var s := str(Person.country(p["pais"])["nome"])
	if place >= 0:
		s = ["Medalha de ouro", "Medalha de prata", "Medalha de bronze"][place] if place < 3 else "%dº lugar" % (place + 1)
		s += "  ·  " + marca if marca != "" and not marca in ["Ouro", "Prata", "Bronze"] else ""
	elif p.has("time"):
		s += "   ·   " + ("Capitã" if p.get("sexo") == "f" else "Capitão")
	else:
		# o que faz deste nome um nome: o título, o recorde ou a estreia
		var feito := Historico.manchete(p, {})
		if feito == "":
			var tr: Array = Person.TRACO_TXT.get(str(p.get("traco", "")), Person.TRACO_TXT["calmo"])
			feito = str(tr[1 if p.get("sexo", "") == "f" else 0])
		s += "   ·   " + feito
	var w2 := minf(W - 280, text_w(s, 26, "texto_forte") + 76.0)
	slab(Rect2(60, y + 82, w2 * a, 44), Color([GOLD, SILVER, BRONZE][place] if place >= 0 and place < 3 else CORAL, 0.97), 12)
	text(Vector2(92, y + 105), s, 26, Color(NAVY if place >= 0 and place < 3 else WHITE, k), "texto_forte", -1, 0, w2 * a - 52)
