extends RefCounted
## Placar para compartilhar o controle. A faixa inferior e os atalhos
## pertencem ao mesmo HUD usado pelas estatísticas de cada modalidade.

static func draw(g: Node, h: Hud) -> void:
	var m: RefCounted = g.local_match
	var done: bool = m.complete()
	var accent := Hud.GOLD if m.turn == 0 else Hud.TEAL
	var width := minf(774.0,h.W*0.58)
	var left := Ui.M + Ui.enter(h,g.t,0)
	var top := maxf(60, h.H*0.50 - 317.0)
	Ui.shade(h,0.28)
	Ui.veil(h,h.W*0.71,0.95)
	h.icon(g.ev.esporte,Vector2(left+26,top+22),50,accent)
	h.text(Vector2(left+69,top+12),"DUELO LOCAL    /    RODADA %02d" % (m.rounds + int(not done)),22,accent,"texto_forte",-1)
	h.text(Vector2(left+69,top+42),str(g.ev.esporte)+"   ·   "+str(g.ev.prova),22,Hud.WHITE,"texto",-1,0,width-72)
	var title: String = m.announcement() if done else "Sua vez, J%d" % (2 - m.turn)
	h.text(Vector2(left,top+117),title,64,Hud.WHITE,"cartaz",-1,0,width)
	h.text(Vector2(left,top+173),m.scoring+"   ·   Mesmo atleta e adversários",22,Hud.CHALK,"texto",-1,0,width)
	for i in 2:
		var row: Dictionary = m.ledger[i]
		var c := Hud.GOLD if i == 0 else Hud.TEAL
		var r := Rect2(left,top+214.0+106.0*i,width,98)
		h.slab(r,Color(Hud.NAVY2,0.95),16.0)
		h.draw_rect(Rect2(r.position,Vector2(6,r.size.y)),c)
		h.text(r.position+Vector2(26,49),"J%d" % (i+1),43,c,"destaque",-1)
		var value := str(row.get("text","A jogar"))
		var label := "Passe o controle" if row.is_empty() else ("%dº lugar" % row.place if m.by_mark else "%d vitórias" % row.wins)
		if not row.is_empty() and not row.valid:
			label = "Sem marca válida"
		h.text(r.position+Vector2(127,34),value,33,Hud.WHITE,"destaque",-1,0,width-291)
		h.text(r.position+Vector2(128,70),label,19,Hud.DIM,"texto_forte",-1,0,width-291)
		h.text(r.position+Vector2(width-34,49),str(m.points[i]),48,c,"numero",1)
	h.text(Vector2(left,top+456),"Placar da sessão   ·   %d empates" % m.ties,22,Hud.CHALK,"texto",-1)
	var action := Rect2(left,top+508,width,74)
	h.clickables.append([action,"duelo"])
	h.slab(action,Brand.GOLD if g._hover == "duelo" else Hud.CHALK,16)
	var kw := h.key(action.position+Vector2(24,37),"ok",30)
	h.text(action.position+Vector2(44+kw,37),"Escolher outra prova" if done else "Jogar com J%d" % (2-m.turn),27,Brand.INK,"destaque",-1,0,width-kw-64)
	var stats := Rect2(left,top+598,260,49)
	h.clickables.append([stats,"numeros"])
	h.hint_at(stats.position+Vector2(0,24),"{guide} Estatísticas",22)
	if done:
		h.clickables.append([Rect2(stats.position+Vector2(268,0),Vector2(260,49)),"revanche"])
		h.hint_at(stats.position+Vector2(268,24),"{retry} Revanche",22)
	Ui.foot(h,"{back} Encerrar duelo")


static func ready(g: Node, h: Hud) -> void:
	var m: RefCounted = g.local_match
	var col := Hud.GOLD if m.turn == 0 else Hud.TEAL
	var anchor := Vector2(Ui.M,h.H*0.5)
	Ui.veil(h,h.W*0.65,0.94)
	h.text(anchor+Vector2(0,-144),"DUELO LOCAL   /   2 JOGADORES",22,col,"texto_forte",-1)
	h.text(anchor+Vector2(0,-64),"J%d começa" % (m.turn+1),77,Hud.WHITE,"cartaz",-1,0,h.W*0.48)
	h.text(anchor+Vector2(0,15),g.ev.prova,33,Hud.WHITE,"destaque",-1,0,h.W*0.49)
	h.text(anchor+Vector2(0,66),"Uma tentativa por pessoa. "+m.scoring+" vence.",22,Hud.CHALK,"texto",-1,0,h.W*0.49)
	h.text(anchor+Vector2(0,102),"Usem o mesmo controle. O placar vale para esta sessão.",22,Hud.CHALK,"texto",-1,0,h.W*0.49)
	var r := Rect2(anchor+Vector2(0,158),Vector2(334,70))
	h.clickables.append([r,"duelo"])
	h.slab(r,col,16)
	var kw := h.key(r.position+Vector2(19,35),"ok",30)
	h.text(r.position+Vector2(42+kw,35),"Iniciar rodada",27,Brand.INK,"destaque",-1)
	Ui.foot(h,"{back} Voltar às provas")
