extends RefCounted
## A edição trabalha sobre uma cópia. Só Salvar altera a seleção.
const Picker := preload("res://scripts/ui/event_picker.gd")
const Collection := preload("res://scripts/core/collection.gd")
var keyboard := AthleteEditor.new()
var active := false
var draft := {}
var original := {}
var skill := 0
var attrs: Array = []
var message := ""
var restoring := false
var outfit := 0
var look_page := false
var revision := 0
var angle := -0.22
const APPEARANCE := [
	["Corte","cabelo",AthleteEditor.CUTS],["Cor do cabelo","cabelo_cor",AthleteEditor.HAIR],
	["Barba","barba_tipo",AthleteEditor.BEARDS],["Cor da barba","barba_cor",AthleteEditor.HAIR],
	["Sobrancelhas","sobrancelha",0.05],["Sardas","sardas",0.05],
	["Altura","altura",0.01],["Musculatura","musculo",0.02]
]


func begin(p: Dictionary) -> void:
	active = true
	restoring = false
	original = p
	draft = p.duplicate(true)
	angle = -0.22
	keyboard.draft = draft
	keyboard.typing = ""
	keyboard.history.clear()
	keyboard.future.clear()
	message = ""
	skill = 0
	attrs = Atributos.lista(p)
	outfit = Collection.choice(p)
	look_page = false
	revision += 1


func preview_key() -> String:
	return "editar|%s|%s|%s|%s" % [Roster.Changes.key(original),draft.sobrenome,outfit,revision]


## O retrato usa o tamanho do modelo montado. A câmera mostra a pessoa
## toda junto às medidas e à roupa, sem a oscilação da tela inicial.
func framing(st: Studio, hud: Hud, row: int) -> Array:
	st.angle = angle
	var close := look_page and row < 6
	var height := st.hero.height() if st.hero != null and st._want == st._have else float(draft.spec.altura)
	var span := (0.62 if close else 2.30) * height/1.75
	var y := (0.921 if close else 0.51) * height
	var x := -0.368 * span * hud.W/maxf(1.0,hud.H)
	var distance := 1.85 if close else 4.3
	return [Vector3(x,y,distance),Vector3(x,y,0),rad_to_deg(2.0*atan(span/(2.0*distance)))]


func _fixed(i: int) -> bool:
	return i >= 6 and Person.Physique.WEIGHT_CLASSES.has(original.prova_id)


func _summary(i: int) -> String:
	var prop: String = APPEARANCE[i][1]
	var value: Variant = draft.spec.get(prop)
	var choices: Variant = APPEARANCE[i][2]
	if choices is Dictionary:
		return str(choices.get(value,"Original"))
	return ("%d cm" if prop == "altura" else "%d %%") % roundi(float(value) * 100.0)


func change_look(i: int, step: int) -> void:
	if _fixed(i):
		message = "Medidas fixas nesta categoria de peso."
		return
	var prop: String = APPEARANCE[i][1]
	var choices: Variant = APPEARANCE[i][2]
	var value: Variant = draft.spec.get(prop)
	if choices is Dictionary:
		var keys: Array = choices.keys()
		var at := keys.find(value)
		if at < 0:
			at = -1 if step > 0 else 0
		keyboard._set_choice(prop,draft.spec,keys[posmod(at+step,keys.size())])
	else:
		var bounds: Array = Roster.Changes.LIMITS[prop]
		draft.spec[prop] = clampf(snappedf(float(value)+step*float(choices),0.01),bounds[0],bounds[1])
	revision += 1


func store(team: Array, index: int) -> bool:
	for i in team.size():
		if i != index and Person.full(team[i]).nocasecmp_to(Person.full(draft)) == 0:
			message = "Esse nome já existe no elenco. Mude o nome ou o sobrenome."
			return false
	Roster.Changes.save(original, draft)
	Collection.select(original, outfit)
	Save.write()
	return true


func tick(g: Node, book: RefCounted, dt: float) -> void:
	if keyboard.typing != "":
		keyboard.keyboard(str(g._hover) if g._clicked else "")
		return
	if g._back():
		if look_page:
			look_page = false
			g.sel = 8
			return
		active = false
		g.sel = 5
		return
	angle = wrapf(angle + dt * 2.25 * (int(Ctl.held("r"))-int(Ctl.held("l"))),-PI,PI)
	var was: int = g.sel
	g.sel = g._nav(11,g.sel)
	if g.sel != was:
		restoring = false
		message = ""
	var step: int = book.picker.direction(g,dt)
	var confirm := bool(g._ok()) if step == 0 else false
	if g.sel == 8 and (confirm or step != 0):
		look_page = not look_page
		g.sel = 0
		return
	if look_page and g.sel < 8:
		if step != 0 or confirm:
			change_look(g.sel,1 if confirm else step)
		return
	if g.sel in [0,1] and confirm:
		keyboard.typing = "nome" if g.sel == 0 else "sobrenome"
		keyboard.buffer = draft[keyboard.typing]
		keyboard.cursor = 0
		Ctl.release()
		return
	if g.sel in [9,10] and confirm:
		if g.sel == 10:
			if not restoring:
				restoring = true
				message = "Confirme para restaurar só a ficha deste atleta."
				return
			Roster.Changes.erase(original)
			Save.write()
		elif not store(book.team, book.index):
			return
		active = false
		var idx: int = book.index
		book.get_team()
		book.index = mini(idx,book.team.size()-1)
		book.select_athlete()
		g.sel = 5
		return
	if confirm:
		step = 1
	if step == 0:
		return
	match g.sel:
		2: draft.pe = "E" if draft.get("pe",draft.mao) == "D" else "D"
		3: draft.mao = "E" if draft.mao == "D" else "D"
		4:
			var keys := Atributos.ESTILOS.keys()
			draft.estilo = keys[posmod(keys.find(draft.get("estilo","equilibrado"))+step,keys.size())]
		5:
			if not attrs.is_empty():
				skill = posmod(skill+step,attrs.size())
		6:
			if not attrs.is_empty():
				var attr: String = attrs[skill][0]
				draft.atr[attr] = clampi(roundi(float(draft.atr[attr])*100.0)+step,5,100)/100.0
		7: outfit = posmod(outfit+step,Collection.LABELS.size())


func draw(g: Node, h: Hud, book: RefCounted) -> void:
	var wide := h.W/h.H > 1.52
	var end := h.W*0.74 if wide else h.W-Ui.M
	Ui.veil(h,end*1.04,0.99)
	var ev: Dictionary = book.picker.event()
	var top := Ui.head(h,"Editor de elencos", "%s   /   %s   /   %s" % [book.picker.country().nome,ev.esporte,ev.prova], ev.esporte)
	var width := (end-Ui.M)*0.51
	var attr := "Sem atributos"
	var value := "—"
	if not attrs.is_empty():
		attr = attrs[skill][1]
		value = str(roundi(float(draft.atr[attrs[skill][0]])*100.0))+" / 100"
	var rows := [["Nome",draft.nome],["Sobrenome",draft.sobrenome],
		["Pé preferido","Direito" if draft.get("pe", draft.mao) == "D" else "Esquerdo"],
		["Mão preferida","Direita" if draft.mao == "D" else "Esquerda"],
		["Estilo",Atributos.estilo_nome(draft)],["Atributo",attr],["Nota de base",value],
		["Uniforme da delegação",Collection.LABELS[outfit]],["Voltar à ficha" if look_page else "Editar aparência",""],["Salvar alterações",""],["Confirmar restauração" if restoring else "Restaurar atleta",""]]
	if look_page:
		for i in APPEARANCE.size():
			rows[i] = [APPEARANCE[i][0],_summary(i)]
	var stride := (h.H-top-96.0)/rows.size()
	for i in rows.size():
		var rect := Rect2(Ui.M,top+i*stride,width,stride-5)
		var hot: bool = i == g.sel
		h.slab(rect,Brand.CHALK if hot else Color(Hud.WHITE,0.09),7)
		h.clickables.append([rect,str(i)])
		var y := rect.get_center().y
		var w := width*0.43
		var fg := Brand.INK if hot else Hud.WHITE
		h.text(Vector2(Ui.M+15,y),rows[i][0],22,fg,"titulo",-1,0,w-10 if i < 8 else width-30)
		if i < 8:
			h.text(Vector2(Ui.M+15+w,y),rows[i][1],24,fg if hot else Hud.TEAL,"destaque",-1,0,width-w-110)
		if hot and i < 8 and (look_page or i >= 2):
			for side in 2:
				var xx := rect.end.x - 66 + 42*side
				h.text(Vector2(xx,y),"<" if side == 0 else ">",25,fg,"titulo")
				h.clickables.append([Rect2(xx-20,rect.position.y,40,rect.size.y),"menos" if side == 0 else "mais"])
	var x := Ui.M + width + 24
	h.slab(Rect2(x,top,end-x,h.H-top-101),Color(Brand.INK,0.94),12)
	var w := end-x-46
	x += 23
	h.flag(draft.pais, Rect2(x,top+24,60,40))
	h.text(Vector2(x+77,top+44),draft.pais+"    /    "+book.Atlas.role(ev,book.index),24,Hud.TEAL,"titulo",-1,0,w-82)
	h.text(Vector2(x,top+105),Person.full(draft),35,Hud.WHITE,"cartaz",-1,0,w)
	var info := ["PROVA LIVRE   /   2028","A edição vale para esta prova.", "A nota do dia também leva em conta", "a forma e o cansaço do atleta.", "", "UNIFORME", "O conjunto vale para a delegação", "neste esporte. As personalizações", "individuais têm prioridade."]
	if look_page:
		info = ["APARÊNCIA","O visual é salvo nesta prova.","Capacetes, toucas e outros itens","podem esconder o corte.", "", "MEDIDAS", "Nas categorias de peso, altura", "e musculatura ficam protegidas", "para preservar a pesagem."]
	for i in info.size():
		h.text(Vector2(x,top+177+i*34),info[i],22,Brand.GOLD if i in [0,5] else Hud.WHITE,"titulo" if i in [0,5] else "texto",-1,0,w)
	if message != "":
		h.text(Vector2(x,h.H-145),message,22,Brand.GOLD,"titulo",-1,0,w)
	Ui.foot(h,"{up}{down} escolhe    {left}{right} altera    {l}{r} gira    {ok} confirma    {back} " + ("volta à ficha" if look_page else "sai sem salvar"))
	if keyboard.typing != "":
		keyboard.dialog(h,minf(h.W/1400.0,h.H/840.0))
