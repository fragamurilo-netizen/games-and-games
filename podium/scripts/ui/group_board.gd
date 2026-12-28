class_name GroupBoard
extends RefCounted
## A mesma classificação alimenta o intervalo da transmissão e a pausa.


static func draw(h: Hud, d: Duel, pause := false) -> void:
	var cup := d.cup
	if cup == null or cup.groups.is_empty():
		return
	var elapsed := d.t-d.table_since
	if not pause and (d.live or elapsed > 5.2 or Hud.board_mode == 2):
		return
	var group := int(cup.table[d.me].group)
	var pool: Array = cup.groups[group]
	var fade := 1.0 if pause or Hud.calm else smoothstep(0.0,0.25,elapsed)*(1.0-smoothstep(4.85,5.18,elapsed))
	var width := minf(h.W*0.69,780.0) if not pause else minf(h.W*0.42,600.0)
	var x := (h.W-width)*0.5 if not pause else h.W-Ui.M-width
	var y := h.H*0.407 + 14*(1.0-fade) if not pause else 88.0
	var height := h.H*0.426 if not pause else h.H-245.0
	var step := minf(51.0 if pause else 39.0,(height-86)/(pool.size()+1))
	var old := h.al
	h.al = fade
	var title := "GRUPO " + String.chr(65+group) if cup.groups.size()>1 else "GRUPO ÚNICO"
	var direct := 4 if cup.groups.size()==2 and cup.saida == "" else (1 if cup.saida == "folga" or cup.groups.size() == 16 else (4 if cup.groups.size() == 1 and cup.saida != "b3" else 2))
	h.draw_rect(Rect2(x,y,width,step*(pool.size()+1)+80),Color(Hud.NAVY,0.96*fade))
	h.draw_rect(Rect2(x,y,6,43),Color(Hud.GOLD,fade))
	h.text(Vector2(x+22,y+22),title,25,Hud.GOLD,"destaque",-1)
	var hint := "Avançam os %d primeiros" % direct
	if direct == 1:
		hint = "Só o líder avança" if cup.saida != "folga" else "1º na semi  /  2º e 3º nas quartas"
	if cup.saida == "b3":
		hint = "1º e 2º na semi  /  3º ao 6º na repescagem"
	elif cup.saida == "b3x12":
		hint = "1º e 2º nas quartas  /  3º ao 6º na repescagem"
	elif cup.saida == "final":
		hint = "1º e 2º decidem o ouro  /  3º e 4º, o bronze"
	elif cup.groups.size()==3:
		hint = "Dois por grupo + dois melhores terceiros"
	elif cup.sport=="praia":
		hint = "Dois por grupo + terceiros por índice"
	h.text(Vector2(x+width-18,y+22),hint,18,Hud.CHALK,"texto_forte",1,0,width*0.59)
	y += 43
	var columns := [0.58,0.68,0.80,0.935]
	var headers := ["J","V","PRÓ" if cup.sport=="b3" else "SALDO","PTS"]
	h.draw_rect(Rect2(x,y,width,step),Color(Hud.NAVY2,fade))
	h.text(Vector2(x+22,y+step/2),"CLASSIFICAÇÃO",step*0.49,Hud.DIM,"texto_forte",-1)
	for j in columns.size():
		h.text(Vector2(x+width*columns[j],y+step/2),headers[j],step*0.44,Hud.DIM,"texto_forte",0,0,width*0.115)
	for k in pool.size():
		y += step
		var i := int(pool[k])
		var entry: Dictionary = cup.table[i]
		var who: Dictionary = cup.teams[i]
		var mine := i == d.me
		var tone := Hud.GOLD if mine else Hud.WHITE
		if mine:
			h.draw_rect(Rect2(x,y,width,step),Color(Hud.GOLD,0.13*fade))
		h.draw_rect(Rect2(x,y,width,1),Color(Hud.WHITE,0.12*fade))
		if k < direct:
			h.draw_rect(Rect2(x,y,4,step),Color(Hud.TEAL,fade))
		var mid := y+0.5*step
		h.text(Vector2(x+22,mid),str(k+1),step*0.57,tone,"numero")
		h.flag(who.pais,Rect2(x+46,mid-step*0.29,step*0.79,step*0.58))
		h.text(Vector2(x+58+step*0.79,mid),who.time,step*0.57,tone,"texto_forte",-1,0,width*0.51-58-step*0.79)
		var metrics := [entry.played,entry.wins,entry.scored if cup.sport=="b3" else entry.scored-entry.against,entry.points]
		for j in columns.size():
			h.text(Vector2(x+width*columns[j],mid),str(metrics[j]),step*0.57,tone if j==3 else Hud.CHALK,"numero")
	var foot := "Campanha encerrada"
	if cup.opponent>=0:
		var country := str(cup.teams[cup.opponent].time)
		foot = "%s   /   %s  ×  %s" % [Duel.NAMES[cup.stage], d.P().time, country]
	h.text(Vector2(x+20,y+step+18),foot,18,Hud.CHALK,"texto_forte",-1,0,width-40)
	h.al = old
