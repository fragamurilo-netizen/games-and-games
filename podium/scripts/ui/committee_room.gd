extends RefCounted
## Centro de preparação da delegação. Apenas a confirmação grava o plano.
const Plan := preload("res://scripts/core/committee.gd")
var events := []
var position := 0
var choice := 0
var work := 0
var before := {}
var after := {}
var intro := 0.0
var alert := ""
var remaining := 0


func open(g: Node) -> void:
	if int(g.games().dia) >= g.DAYS:
		g._open("final")
		return
	events = g.day_events(int(g.games().dia))
	position = 0
	for i in events.size():
		if not g.games().res.has(events[i].id):
			position = i
			break
	intro = 0.0
	load_event(g)
	g._open("comite")


func load_event(g: Node) -> void:
	var row := Plan.plan(g.games(),events[position])
	choice = row.choice
	work = row.work
	remaining = Plan.CAPACITY-Plan.used(g.games(),events,events[position].id)
	refresh(g)


func refresh(g: Node) -> void:
	alert = ""
	var e: Dictionary = events[position]
	var games: Dictionary = g.games()
	before = Roster.person(e,games.pais,Plan.edition(int(games.sd),choice))
	before.mundo = int(games.sd)
	after = before.duplicate(true)
	Plan.train(after,work)


func preview(st: Studio, h: Hud) -> Array:
	var e: Dictionary = events[position]
	st.tint = Brand.place(e.esporte)
	var scene := intro > 0.0
	var u := smoothstep(0.0,1.0,(3.8-intro)/3.8)
	st.portrait(4 if scene and u > 0.37 else (1 if scene else 0),e)
	st.show_hero("comite|%s|%s" % [e.id,before.semente],after,str(e.get("kit","atletismo")))
	var height := float(after.spec.altura)
	var span := height * (lerpf(0.58,1.45,u) if scene else 1.47)
	var y := height * (lerpf(0.85,0.56,u) if scene else 0.56)
	var x := -span*h.W/h.H*(0.115 if scene else 0.33)
	var az := lerpf(0.9,-0.34,u) if scene else -0.24
	return [Vector3(x+az,y+0.22,5.0),Vector3(x,y,0.0),rad_to_deg(2.0*atan(span/10.0))]


func tick(g: Node, dt: float) -> void:
	if intro > 0.0:
		intro = maxf(0.0,intro-dt)
		if g._back() or g._ok() or g._clicked:
			intro = 0.0
		return
	if g._back():
		g._open("menu")
		g.sel = TelasInicio.lugar(g,"comite")
		return
	g.sel = g._nav(5,g.sel)
	var step := int(Ctl.hit("right"))-int(Ctl.hit("left"))
	var ev: Dictionary = events[position]
	var locked: bool = g.games().res.has(ev.id)
	if g._ok():
		if g.sel == 4:
			g._open("programa")
			g.sel = position
			return
		if g.sel == 3:
			if not Plan.assign(g.games(),events,ev,choice,work):
				alert = "Prova encerrada." if locked else "Horas insuficientes. Reduza a carga de outra prova."
				Sfx.play("erro")
				return
			Save.write()
			alert = "Convocação confirmada para esta prova."
			intro = 0.0 if Hud.calm else 3.8
			Hud.speak(alert)
			return
		step = 1
	if step == 0:
		return
	if g.sel == 0:
		position = posmod(position+step,events.size())
		load_event(g)
	elif locked:
		alert = "Esta prova já tem resultado."
	elif g.sel == 1:
		choice = posmod(choice+step,3)
		refresh(g)
	elif g.sel == 2:
		work = posmod(work+step,Plan.NAMES.size())
		refresh(g)


func draw(g: Node, h: Hud) -> void:
	var games: Dictionary = g.games()
	var e: Dictionary = events[position]
	var country: String = DB.country(games.pais).nome
	var name := Person.full(after)
	if intro > 0.0:
		h.grad(Rect2(0,h.H*0.54,h.W,h.H*0.46),Color(Brand.INK,0),Color(Brand.INK,0.96),true)
		var x := Ui.M + 110.0 * (1.0-smoothstep(0.0,0.55,3.8-intro))
		h.flag(games.pais,Rect2(x,h.H-243,76,50))
		h.text(Vector2(x+98,h.H-218),country.to_upper()+"    /    CONVOCAÇÃO",27,Brand.GOLD,"titulo",-1)
		h.text(Vector2(x,h.H-135),name,60,Hud.WHITE,"cartaz",-1,0,h.W-2*x)
		h.text(Vector2(x,h.H-64),e.esporte+"    /    "+e.prova,27,Hud.WHITE,"texto_forte",-1)
		h.hint_at(Vector2(h.W-220,h.H-64),"{ok} pular",22,Hud.WHITE)
		return
	var left := float(Ui.M)
	var w := minf(h.W*0.64,1160.0)
	Ui.veil(h,left+w+80,0.97)
	var top := Ui.head(h,"Comitê","Jogos Mundiais 2028    /    Dia %d de %d    /    %s" % [int(games.dia)+1,g.DAYS,country],"jogos")
	var charge := int(Plan.HOURS[work])
	var free := remaining-charge
	var accent := Hud.TEAL if free >= 0 else Hud.CORAL
	h.flag(games.pais,Rect2(left,top+8,55,37))
	h.text(Vector2(left+74,top+28),e.esporte.to_upper(),26,Hud.WHITE,"titulo",-1,0,w*0.54-74)
	h.text(Vector2(left+w,top+28),"%d h disponíveis de %d h" % [free,Plan.CAPACITY] if free >= 0 else "Faltam %d h" % -free,23,accent,"titulo",1)
	for i in Plan.CAPACITY:
		var part := (w-30.0)/Plan.CAPACITY
		var tone := Color(Hud.WHITE,0.18) if i < Plan.CAPACITY-remaining else (accent if i < Plan.CAPACITY-free else Color(accent,0.30))
		h.draw_rect(Rect2(left+(part+6.0)*i,top+60,part,5),tone)
	var y := top+89
	var stride := clampf((h.H-y-424.0)/3.0,60.0,91.0)
	var locked: bool = games.res.has(e.id)
	var labels := [["Prova   %02d / %02d" % [position+1,events.size()],e.prova+"  •  "+TelasJogos.SEX[e.sexo]],["Capitão" if e.get("time",false) else "Titular",name+"   (%d/3)" % (choice+1)],["Sessão",Plan.NAMES[work]+"   •   %d h" % charge]]
	for i in labels.size():
		var selected: bool = g.sel == i
		var r := Rect2(left,y,w,stride-7)
		h.slab(r,Brand.CHALK if selected else Color(Brand.INK,0.83),9)
		h.clickables.append([r,str(i)])
		var fg := Brand.INK if selected else Hud.WHITE
		h.text(Vector2(left+24,r.get_center().y),labels[i][0],23,fg if selected else Hud.TEAL,"titulo",-1,0,w*0.27)
		h.text(Vector2(left+w*0.31,r.get_center().y),labels[i][1],25,fg,"destaque",-1,0,w*0.59)
		h.text(Vector2(left+w-20,r.get_center().y),"‹   ›" if i == 0 or not locked else "✓",27,fg,"titulo",1)
		y += stride
	y += 14
	var bottom := h.H-163.0
	h.slab(Rect2(left,y,w,bottom-y-18),Color(Brand.INK,0.92),12)
	h.text(Vector2(left+26,y+35),Atributos.Specialty.describe(after).to_upper(),24,Brand.GOLD,"titulo",-1,0,w-52)
	var data := [["Força",before.forca,after.forca],["Confiança",before.cond.confianca,after.cond.confianca],["Desgaste",before.cond.fadiga,after.cond.fadiga]]
	for j in data.size():
		var dx := left+26+(w-52)*j/3.0
		h.text(Vector2(dx,y+85),data[j][0].to_upper(),18,Hud.DIM,"titulo",-1)
		h.text(Vector2(dx,y+122),"%d   →   %d" % [roundi(data[j][1]*100.0),roundi(data[j][2]*100.0)],31,Hud.WHITE,"numero",-1)
	var message := "Prova encerrada. A convocação está bloqueada." if locked else str(Plan.NOTES[work])
	h.para(Vector2(left+26,y+142),message,20,w-52,Hud.WHITE)
	var status := "Confirme antes de trocar de prova."
	var saved := Plan.plan(games,e)
	if int(saved.choice)==choice and int(saved.work)==work:
		status = "Plano em vigor" if games.get("comite",{}).has(e.id) else "Equipe da edição"
	h.text(Vector2(left+26,bottom-52),alert if alert != "" else status,21,accent,"titulo",-1,0,w-52)
	Ui.button(h,Rect2(left,bottom,w*0.54-7,56),"Confirmar convocação",g.sel==3,"3")
	Ui.button(h,Rect2(left+w*0.54+7,bottom,w*0.46-7,56),"Ir ao programa",g.sel==4,"4")
	Ui.foot(h,"{up}{down} escolhe     {left}{right} altera     {ok} confirma     {back} menu")
	var voice := str(labels[g.sel][0])+" "+str(labels[g.sel][1]) if g.sel < 3 else ("Confirmar convocação" if g.sel == 3 else "Ir ao programa")
	if voice != g._said:
		g._said = voice
		Hud.speak(voice)
