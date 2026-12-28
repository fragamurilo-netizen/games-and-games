extends RefCounted
## Almanaque da edição de referência. Só prepara a ficha selecionada.
const Atlas := preload("res://scripts/core/athlete_atlas.gd")
const Picker := preload("res://scripts/ui/event_picker.gd")
const PAGES := ["Perfil","Atributos","Histórico","Marcas e medalhas"]
const COUNT := 8
var picker := Picker.new()
var sheet := preload("res://scripts/ui/roster_sheet.gd").new()
var team: Array = []
var index := 0
var page := 0
var offset := 0
var profile := {}
var skills: Array = []
var records := {}
var key := ""
var pose := 0
var specialty := ""
var achievement := ""


func open(g: Node, id := "fut_m") -> void:
	sheet.active = false
	picker.setup(str(Save.d.opcoes.get("pais_livre","BRA")),id)
	get_team()
	page = 0
	g._open("atlas")


func get_team() -> void:
	team = Atlas.roster(picker.event(),picker.country().cod)
	index = 0
	select_athlete()


func select_athlete() -> void:
	var p: Dictionary = team[index]
	var ev := picker.event()
	key = "atlas|%s|%s|%d|%s|%s" % [ev.id,p.pais,index,p.sobrenome,sheet.Collection.choice(p)]
	profile = Person.profile(p,ev)
	specialty = Atributos.Specialty.describe(p)
	achievement = Atributos.Specialty.best_result(profile.carreira)
	skills = Atributos.lista(p,100)
	records = Atlas.records(ev,p.pais)
	offset = 0


func preview(st: Studio) -> void:
	st.portrait(pose,picker.event())
	st.tint = Brand.place(picker.event().esporte)
	var target := sheet.preview_key() if sheet.active else key
	if st._want != target:
		var ev := picker.event()
		var p: Dictionary = team[index].duplicate(true)
		if sheet.active:
			p = sheet.draft.duplicate(true)
			p.prova_uniforme = sheet.outfit
		var kit := str(ev.get("kit","atletismo"))
		var role := Escalacao.chave(ev)
		var keeper := str(p.get("funcao","")) == "goleiro"
		if role in ["futebol","futsal","areia"]:
			p.spec.modalidade = str(ev.p.get("modalidade","campo"))
			p.spec.goleiro = keeper
		if keeper and role not in ["areia","polo"]:
			kit = "goleiro"
		st.show_hero(target,p,kit)


func _sections() -> int:
	var total := skills.size() if page == 1 else (int(profile.carreira.linha.size()) if page == 2 else 1)
	return maxi(1,ceili(total/float(COUNT)))


func _flip(step: int) -> void:
	offset += step
	if offset < 0:
		page = posmod(page-1,PAGES.size())
		offset = _sections()-1
	elif offset >= _sections():
		page = posmod(page+1,PAGES.size())
		offset = 0


func tick_menu(g: Node, dt: float) -> void:
	if sheet.active:
		sheet.tick(g,self,dt)
		return
	if g._back():
		g._open("menu")
		g.sel = TelasInicio.lugar(g,"atlas")
		return
	g.sel = g._nav(8,g.sel)
	var jump := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if jump != 0:
		picker.shift(0,10*jump)
		get_team()
		return
	if Ctl.hit("guide"):
		_flip(1)
		return
	var step := picker.direction(g,dt)
	if step == 0 and g._ok():
		if g.sel == 6:
			sheet.begin(team[index])
			g.sel = 0
			return
		if g.sel == 7:
			g.format = g.Format.STANDARD
			Save.d.opcoes.pais_livre = picker.country().cod
			Save.write()
			g.partida.abre(g,picker.event(),"livre")
			return
		step = 1
	if step == 0:
		return
	match g.sel:
		0,1,2:
			picker.shift(g.sel,step)
			get_team()
		3:
			index = posmod(index+step,team.size())
			select_athlete()
		4:
			_flip(step)
		5:
			pose = posmod(pose+step,Studio.POSES.size())


func draw(g: Node, h: Hud) -> void:
	if sheet.active:
		sheet.draw(g,h,self)
		return
	var wide := h.W/h.H > 1.52
	var end := h.W*0.74 if wide else h.W-Ui.M
	if wide:
		Ui.veil(h,end*1.03,0.98)
	else:
		Ui.shade(h,0.93)
	var top := Ui.head(h,"Almanaque","Jogos Mundiais 2028    /    %d delegações    /    %d provas    /    Seleções nacionais" % [DB.ordem.size(),DB.sports.size()],"Atletismo")
	var p: Dictionary = team[index]
	var ev := picker.event()
	var items := picker.rows()
	var part := "   %d/%d" % [offset+1,_sections()] if _sections() > 1 else ""
	items.append(["Atleta  %d de %d" % [index+1,team.size()],profile.nome])
	items.append(["Ficha",PAGES[page]+part])
	items.append(["Pose",Studio.POSES[pose]])
	items.append(["Editar elenco e uniforme",""])
	items.append(["Jogar com a delegação",""])
	var width := (end-Ui.M)*0.39
	Picker.list_rows(g,h,items,6,top,width)
	var x := Ui.M + width + 30
	var bottom := h.H - 96.0
	h.slab(Rect2(x,top,end-x,bottom-top),Color(Brand.INK,0.88),15)
	x += 25
	var w := end-x-25
	h.flag(p.pais,Rect2(x,top+28,54,36))
	h.text(Vector2(x+72,top+45),profile.nome,36,Hud.WHITE,"cartaz",-1,0,w-72)
	h.text(Vector2(x,top+92),"%s    /    %s    /    %s" % [p.pais,Atlas.role(ev,index),Atributos.estilo_nome(p)],23,Hud.TEAL,"titulo",-1,0,w)
	h.text(Vector2(x,top+143),specialty.to_upper() if page == 0 and specialty != "" else PAGES[page].to_upper()+part,21,Brand.GOLD,"titulo",-1,0,w)
	var y := top+174
	var dy := minf(51.0,(bottom-y-12.0)/COUNT)
	var f: Dictionary = profile.carreira
	match page:
		0:
			var labels := [profile.cidade+"   •   "+str(profile.idade)+" anos",f.clube,("%.2f m   •   %d kg   •   Pé %s   •   Mão %s" % [profile.altura,profile.peso,"esquerdo" if p.get("pe",p.mao) == "E" else "direito","esquerda" if p.mao == "E" else "direita"]).replace(".",",")]
			for line: String in labels:
				h.text(Vector2(x,y+dy*0.5),line,24,Hud.WHITE,"destaque",-1,0,w)
				y += dy
			if achievement != "":
				h.text(Vector2(x,y+dy*0.5),achievement,22,Brand.GOLD,"titulo",-1,0,w)
				y += dy
			var sz := clampf(dy*0.51,17.0,23.0)
			y += h.para(Vector2(x,y+12),profile.tecnica,sz,w,Hud.TEAL)+30
			h.para(Vector2(x,y),profile.bio,sz,w,Hud.WHITE)
		1:
			for a: Array in skills.slice(offset*COUNT,(offset+1)*COUNT):
				var val := clampf(float(a[3]),0.0,1.0)
				h.text(Vector2(x,y+dy*0.5),a[1],22,Hud.WHITE,"destaque",-1,0,w*0.49)
				var bar := Rect2(x+w*0.52,y+dy*0.5-4,w*0.35,8)
				h.draw_rect(bar,Color(Hud.WHITE,0.15))
				bar.size.x *= val
				h.draw_rect(bar,Hud.TEAL)
				h.text(Vector2(x+w,y+dy*0.5),str(roundi(100*val)),23,Hud.WHITE,"titulo",1)
				y += dy
		2:
			for row: Array in f.linha.slice(offset*COUNT,(offset+1)*COUNT):
				h.text(Vector2(x,y+dy*0.5),str(row[0]),21,Hud.TEAL,"titulo",-1)
				h.text(Vector2(x+75,y+dy*0.5),row[1],22,Brand.GOLD if row[2] else Hud.WHITE,"destaque",-1,0,w-75)
				y += dy
		3:
			var lines := []
			if str(f.marca) != "":
				lines.append(["Melhor pessoal","%s   •   %s" % [f.marca,f.marca_ano]])
			var names := {"nacional":"Nacional","jogos":"Dos Jogos","mundial":"Mundial"}
			for k: String in names:
				var mark: Dictionary = records[k]
				if not mark.is_empty():
					var extra := " (estimativa)" if mark.get("estimado",false) else ("   •   "+str(mark.ano) if mark.has("ano") else "")
					lines.append([names[k],g.mark(ev,float(mark.v))+extra])
			lines.append(["Jogos anteriores","%d ouros   •   %d pratas   •   %d bronzes" % [f.ouro,f.prata,f.bronze]])
			lines.append(["Mundiais","%d ouros   •   %d pratas   •   %d bronzes" % [f.m_ouro,f.m_prata,f.m_bronze]])
			for line: Array in lines:
				h.text(Vector2(x,y+dy*0.5),line[0],21,Hud.TEAL,"titulo",-1,0,w*0.37)
				h.text(Vector2(x+w,y+dy*0.5),line[1],23,Hud.WHITE,"destaque",1,0,w*0.6)
				y += dy
	Ui.foot(h,"{up}{down} escolhe    {left}{right} altera    {l}{r} pula 10    {guide} ficha    {back} volta")
