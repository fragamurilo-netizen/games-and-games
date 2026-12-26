class_name AthleteEditor
extends RefCounted
## As fichas ficam em PlayerLooks. O estúdio só vê cópias fechadas do rascunho
## para que os controles não alterem uma malha em montagem na outra thread.
const CUTS := {
	"raspado":"Raspado", "maquina":"Máquina", "degrade":"Degradê", "curto1":"Curto", "curto2":"Social",
	"curto3":"Franja", "curto4":"Curto alto", "topete":"Topete", "pixie":"Pixie", "baguncado":"Desfiado",
	"ondulado":"Ondulado", "cacheado":"Cacheado", "crespo_curto":"Crespo curto", "crespo_alto":"Crespo alto",
	"afro":"Afro", "nago":"Nagô", "chanel":"Chanel", "chanel2":"Chanel curvo", "bob_ondas":"Chanel ondulado",
	"longo":"Longo", "rabo":"Rabo baixo", "rabo_alto":"Rabo alto", "coque":"Coque alto", "coque2":"Coque baixo",
	"tranca":"Trança", "tranca2":"Trança lisa", "careca":"Sem cabelo"
}
const BEARDS := {"":"Sem barba", "por_fazer":"Por fazer", "curta":"Curta", "cheia":"Cheia", "longa":"Longa",
	"bigode":"Bigode", "cavanhaque":"Cavanhaque", "queixo":"Queixo", "costeleta":"Costeletas", "sem_bigode":"Sem bigode"}
const FABRIC := {-1:"Justo", 0:"Normal", 1:"Solto"}
const HAIR := {"#100e0d":"Preto", "#26180f":"Café", "#402a20":"Castanho", "#67402c":"Avelã", "#814028":"Acaju",
	"#a94f26":"Cobre", "#b68c58":"Mel", "#dcc48e":"Loiro", "#eddabe":"Platinado", "#80756b":"Grisalho"}
const SKIN := {"#482d23":"Cacau", "#5d392b":"Café", "#704737":"Ébano", "#8b563d":"Canela", "#a26b48":"Bronze",
	"#b57a58":"Âmbar", "#c88e69":"Mel", "#d69d7a":"Dourado", "#e1ad86":"Areia", "#eab498":"Pêssego",
	"#efc3a6":"Marfim", "#f4d2bf":"Porcelana"}
const EYES := {"#231812":"Escuro", "#462818":"Castanho", "#74482b":"Mel", "#735329":"Âmbar", "#575936":"Avelã",
	"#49644c":"Verde", "#637575":"Cinza", "#345474":"Azul", "#66829a":"Azul claro"}
# Cada linha traz o rótulo e o campo. O terceiro valor indica uma lista de
# escolhas ou os limites e o passo de um controle contínuo.
const INK_STYLES := {-1:"Natural",0:"Sem tatuagem",1:"Faixas",2:"Manga inteira",3:"Meia manga",
	4:"Ramo",5:"Geométrica",6:"Bússola",7:"Montanhas",8:"Ondas",9:"Órbita",10:"Flecha"}
const PANELS := {
	"Perfil":[["Nome","nome"],["Sobrenome","sobrenome"],["Idade","idade",[18,39,1]],["Personalidade","traco"],
		["Pele","pele",SKIN],["Olhos","olhos",EYES],["Uniforme","kit"],["Caimento","caimento",FABRIC],["Sortear outro visual","novo"]],
	"Corpo":[["Altura","altura",[1.50,2.10,0.01]],["Musculatura","musculo",[0.24,1,0.04]],["Gordura corporal","gordura",[0.06,0.90,0.03]],
		["Ombros","genes.ombros",[-0.85,1,0.05]],["Braços","genes.m_bracos",[-0.45,1,0.05]],["Tórax","porte.torax",[-0.06,0.115,0.005]],
		["Cintura","genes.cintura",[-0.7,0.75,0.05]],["Quadril","genes.quadril",[-0.7,0.8,0.05]],["Coxas","porte.coxa",[-0.06,0.14,0.01]]],
	"Rosto":[["Comprimento","retrato.face"],["Largura","genes.cabeca_larg"],["Maçãs do rosto","retrato.zigoma"],["Bochechas","genes.bochechas"],
		["Mandíbula","genes.mandibula"],["Queixo","retrato.queixo"],["Projeção","genes.queixo_proj"],["Orelhas","genes.orelhas"],["Sardas","sardas",[0,1,0.05]]],
	"Traços":[["Olhos","genes.olhos_tam"],["Distância dos olhos","genes.olhos_dist"],["Sobrancelhas","retrato.arco"],["Nariz","genes.nariz_larg"],
		["Ponte nasal","retrato.ponte"],["Ponta do nariz","retrato.perfil"],["Boca","retrato.boca"],["Lábios","genes.labios"],["Cor dos lábios","labio",[0,1,0.05]]],
	"Cabelo":[["Corte","cabelo",CUTS],["Cor dos fios","cabelo_cor",HAIR],["Raiz e sobrancelha","barba_cor",HAIR],["Volume","retrato.volume"],
		["Risca","retrato.risca"],["Ondulação","retrato.onda"],["Linha do cabelo","retrato.implantacao",[-0.0045,0.005,0.0005]],["Degradê","retrato.degrade",[0,1,0.05]]],
	"Barba":[["Estilo","barba_tipo",BEARDS],["Cor natural","barba_cor",HAIR],["Comprimento","barba_comp",[0.002,0.030,0.001]],
		["Densidade","barba",[0.2,1.0,0.05]],["Bigode","retrato.bigode"],["Costeletas","retrato.costeleta"],["Sombra","barba_rala",[0,1,0.05]]],
	"Detalhes":[["Tatuagem","tatuagem",INK_STYLES],["Glúteos","genes.gluteo",[-0.34,0.70,0.02]],
		["Posterior de coxa","porte.extensores",[-0.04,0.11,0.005]],["Caimento","caimento",FABRIC],["Uniforme","kit"]]
}
const MOODS := {"sereno":"Neutro", "feliz":"Sorriso", "concentrado":"Foco", "garra":"Garra", "euforia":"Euforia"}
const ZOOMS := ["Corpo", "Busto", "Rosto"]
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZÁÉÍÓÚÃÕÇ -"
var index := 0
var tab := 0
var row := 0
var editing := false
var draft := {}
var history := []
var country := ""
var kits := {}
var kind := "atletismo"
var yaw := -0.28
var zoom := 1
var mood := 0
var dirty := false
var confirm := false
var biography := {}
var typing := ""
var buffer := ""
var cursor := 0
var waiting := false
var repeat := 0.0
var revision := 0
var drag := false
var last_x := 0.0


func slot() -> String:
	return PlayerLooks.SLOTS[index]


func open(cod: String) -> void:
	country = cod
	kits.clear()
	for ev: Dictionary in DB.sports:
		var kit: String = ev["kit"]
		if not kits.has(kit):
			kits[kit] = str(ev["esporte"])
	choose(index)


func choose(i: int) -> void:
	index = posmod(i, PlayerLooks.SLOTS.size())
	tab = 0
	row = 0
	zoom = 1
	kind = "atletismo"
	editing = false
	confirm = false
	dirty = false
	history.clear()
	biography = {}
	typing = ""
	drag = false
	draft = generate(index + 1)
	draft.merge(PlayerLooks.read(slot()).duplicate(true), true)
	_defaults(draft)
	revision += 1


## Compatibilidade com atletas salvos antes do painel de detalhes.
func _defaults(card: Dictionary) -> void:
	var spec: Dictionary = card["spec"]
	spec["tatuagem"] = int(spec.get("tatuagem", -1))
	spec["genes"].merge({"gluteo":0.0})
	spec["porte"].merge({"extensores":0.0})


func generate(sd: int) -> Dictionary:
	var ev := Roster.event("100m_f" if slot().begins_with("f") else "100m")
	var p := Roster.person(ev, country, sd)
	p["visual"] = p["semente"]
	p["spec"]["caimento"] = 0
	_defaults(p)
	return p


func preview(st: Studio, h: Hud, _dt: float) -> Array:
	# A touca e o capacete saem no close para revelar os fios.
	var outfit := "atletismo" if tab in [2,3,4,5] else kind
	var key := "editor|%d|%s" % [revision, outfit]
	if key != st._want:
		st.show_hero(key, draft.duplicate(true), outfit)
	waiting = key != st._have
	st.angle = yaw
	st.tint = Color("#43618a")
	if st.hero != null:
		st.hero.face.mood = MOODS.keys()[mood]
	var height := st.hero.height() if st.hero != null else float(draft["spec"]["altura"])
	var span: float = [2.40, 0.93, 0.49][zoom] * height / 1.75
	var y: float = [0.51, 0.849, 0.925][zoom] * height
	var x := -0.227 * span * h.W / maxf(1.0, h.H)
	var distance: float = [4.3, 2.45, 1.75][zoom]
	return [Vector3(x,y,distance), Vector3(x,y,0), rad_to_deg(2.0 * atan(span / (2.0 * distance)))]


func rows() -> Array:
	var fields: Array = PANELS.values()[tab]
	if tab == 5 and draft["spec"]["barba_tipo"] == "":
		return [fields[0], fields[1], fields[-1]]
	if tab == 4 and draft["spec"]["cabelo"] == "careca":
		return [fields[0], fields[2]]
	return fields


func options(field: Array) -> Variant:
	match field[1]:
		"kit": return kits
		"traco":
			var out := {}
			for k: String in Person.TRACOS:
				out[k] = Person.TRACO_TXT[k][int(draft["sexo"] == "f")]
			return out
		"nome", "sobrenome", "novo": return null
	return field[2] if field.size() > 2 else [-1.0,1.0,0.1]


func group(path: String) -> Dictionary:
	if path in ["nome","sobrenome","traco"]:
		return draft
	if path.contains("."):
		return draft["spec"][path.get_slice(".",0)]
	return draft["spec"]


func remember() -> void:
	history.push_back(draft.duplicate(true))
	if history.size() > 60:
		history.pop_front()
	dirty = true
	revision += 1


func adjust(d: int, ratio := -1.0) -> void:
	var field: Array = rows()[row]
	var path: String = field[1]
	var key: String = path.get_slice(".",path.count("."))
	var cfg: Variant = options(field)
	var target := group(path)
	if path in ["nome","sobrenome"]:
		typing = path
		buffer = draft[path]
		cursor = 0
		return
	if path == "novo":
		remember()
		var fresh := generate(randi() % 1000000)
		draft["visual"] = fresh["visual"]
		draft["spec"] = fresh["spec"]
		return
	if path == "kit":
		kind = kits.keys()[posmod(kits.keys().find(kind) + d, kits.size())]
		zoom = 0
		return
	remember()
	if cfg is Dictionary:
		var keys: Array = cfg.keys()
		var i := keys.find(target[key])
		if i < 0 and path in ["pele","olhos","barba_cor","cabelo_cor"]:
			var best := INF
			var c := Color.html(target[key])
			for j in keys.size():
				var q := c - Color.html(keys[j])
				var dif := q.r*q.r + q.g*q.g + q.b*q.b
				if dif < best:
					best = dif
					i = j
		target[key] = keys[posmod(i + d, keys.size())]
		if key == "barba_tipo":
			target["barba"] = 0.0 if target[key] == "" else 0.9
			target["barba_rala"] = 0.0
			target["barba_comp"] = 0.0
			for style: Array in Person.BEARDS:
				if style[0] == target[key]:
					target["barba_comp"] = style[1]
		if key == "tatuagem" and int(target[key]) > 0:
			var tattoo: Vector4i = Extras.pick(kind,draft)["tattoo"]
			yaw = -1.0 if tattoo.x > 0 else 1.0
			zoom = 0
		if key == "caimento":
			zoom = 0
	else:
		var origin := float(cfg[0])
		var step := float(cfg[2])
		var v := float(target[key]) + d * step if ratio < 0 else lerpf(origin, float(cfg[1]), ratio)
		v = clampf(origin + snappedf(v - origin, step), origin, float(cfg[1]))
		target[key] = int(round(v)) if key == "idade" else v


func finish_name(save: bool) -> void:
	if save and not buffer.strip_edges().is_empty() and buffer.strip_edges() != draft[typing]:
		remember()
		draft[typing] = buffer.strip_edges()
	typing = ""
	Ctl.release()


func key_input(e: InputEvent) -> bool:
	if typing == "" or not e is InputEventKey:
		return false
	var k := e as InputEventKey
	Ctl.pad = false
	if k.pressed:
		match k.keycode:
			KEY_ESCAPE: finish_name(false)
			KEY_ENTER, KEY_KP_ENTER: finish_name(true)
			KEY_BACKSPACE: buffer = buffer.left(-1)
			KEY_DELETE: buffer = ""
			_:
				if k.unicode >= 32 and buffer.length() < 18 and not k.ctrl_pressed and not k.alt_pressed:
					buffer += String.chr(k.unicode)
	return true


func keyboard(action: String) -> void:
	if Ctl.pad:
		cursor = posmod(cursor + int(Ctl.hit("right")) - int(Ctl.hit("left"))
			+ 9 * (int(Ctl.hit("down")) - int(Ctl.hit("up"))), LETTERS.length())
		if Ctl.hit("ok"):
			action = "letra%d" % cursor
		elif Ctl.hit("back"):
			action = "cancelar"
		elif Ctl.hit("x"):
			action = "apagar"
		elif Ctl.hit("y"):
			action = "aceitar"
	if action == "apagar":
		buffer = buffer.left(-1)
	elif action == "cancelar" or action == "aceitar":
		finish_name(action == "aceitar")
	elif action.begins_with("letra") and buffer.length() < 18:
		var ch := LETTERS[int(action.substr(5))]
		buffer += ch if buffer == "" or buffer.ends_with(" ") else ch.to_lower()


func step_tab(i: int) -> void:
	tab = posmod(i, PANELS.size())
	row = 0
	zoom = [1,0,2,2,2,2,0][tab]
	Hud.speak(PANELS.keys()[tab])


func navigate(g: Node, dt: float) -> bool:
	var hit := str(g._hover) if g._clicked else ""
	if typing != "":
		keyboard(hit)
		return false
	var back := Ctl.hit("back") or hit == "voltar"
	var ok := Ctl.hit("ok")
	if not biography.is_empty():
		if back or ok or hit == "historia" or Ctl.hit("y"):
			biography.clear()
		return false
	if confirm:
		if back or hit == "cancelar":
			confirm = false
		elif ok or hit == "descartar":
			choose(index)
		return false
	if back:
		if not editing:
			return true
		if dirty:
			confirm = true
		else:
			choose(index)
		return false
	if hit == "expressao" or Ctl.hit("expression"):
		mood = (mood + 1) % MOODS.size()
	if hit == "girar" or Ctl.hit("guide"):
		yaw = wrapf(yaw + PI / 4.0, -PI, PI)
	elif hit == "zoom" or Ctl.hit("cam"):
		zoom = (zoom + 1) % ZOOMS.size()
	if g._clicked and hit == "" and g._mouse.x > g.hud.W * 0.5:
		drag = true
		last_x = g._mouse.x
	if drag:
		drag = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		yaw = wrapf(yaw + (g._mouse.x - last_x) * 0.009, -PI, PI)
		last_x = g._mouse.x
	var vertical := int(Ctl.hit("down")) - int(Ctl.hit("up")) + int(g._wheel)
	var horizontal := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	repeat -= dt
	if vertical != 0 or horizontal != 0:
		repeat = 0.38
	elif repeat <= 0.0:
		vertical = int(Ctl.held("down")) - int(Ctl.held("up"))
		horizontal = int(Ctl.held("right")) - int(Ctl.held("left"))
		repeat = 0.10
	if not editing:
		if vertical != 0 or horizontal != 0:
			choose(index + vertical + horizontal)
			Sfx.play("ui_move")
		if hit.begins_with("vaga"):
			choose(int(hit.substr(4)))
		if Ctl.hit("y") or hit == "historia":
			biography = Person.profile(draft)
			return false
		if ok or hit == "editar":
			editing = true
			Sfx.play("ui_ok")
		elif (Ctl.hit("x") or hit == "usar") and not PlayerLooks.read(slot()).is_empty():
			PlayerLooks.select(slot(), PlayerLooks.active(draft["sexo"]) != slot())
			Sfx.play("ui_ok")
		return false
	if hit == "salvar" or Ctl.hit("x"):
		PlayerLooks.store(slot(), draft)
		choose(index)
		Sfx.play("ui_ok")
		return false
	if hit == "desfazer" or Ctl.hit("y"):
		if not history.is_empty():
			draft = history.pop_back()
			row = mini(row,rows().size()-1)
			dirty = not history.is_empty()
			revision += 1
			Sfx.play("ui_volta")
		return false
	var turn := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if turn != 0 or hit.begins_with("aba"):
		step_tab(tab + turn if turn else int(hit.substr(3)))
		Sfx.play("ui_move")
		return false
	var count := rows().size()
	if vertical != 0:
		row = posmod(row + vertical,count)
		Sfx.play("ui_move")
		Hud.speak(rows()[row][0])
	if hit.begins_with("linha"):
		row = int(hit.get_slice("/",1))
		horizontal = int(hit.get_slice("/",2))
	if hit.begins_with("linha") and horizontal == 0 and options(rows()[row]) == null:
		ok = true
	if hit.begins_with("barra"):
		row = int(hit.get_slice("/",1))
		for entry: Array in g.hud.clickables:
			if entry[1] == hit:
				adjust(0, (g._mouse.x - entry[0].position.x) / entry[0].size.x)
				break
	elif horizontal != 0 or ok:
		adjust(horizontal if horizontal else 1)
		Sfx.play("ui_move")
	return false


const WHITE := Brand.CHALK
const INK := Brand.INK
const GOLD := Brand.GOLD
const DIM := Brand.DIM


func button(h: Hud, r: Rect2, id: String, caption: String, strong := false) -> void:
	h.slab(r, GOLD if strong else Color(Brand.INK2, 0.96), r.size.y * 0.22)
	var fs := minf(21.0, r.size.y * 0.44)
	while fs > 12 and h.hint_w(caption,fs) > r.size.x - 14:
		fs -= 1
	h.hint_at(r.get_center() - Vector2(h.hint_w(caption,fs) * 0.5,0), caption, fs, INK if strong else WHITE)
	h.clickables.append([r,id])


func draw(h: Hud) -> void:
	var w := h.W
	var ht := h.H
	var scale := minf(ht / 900, w / 1450)
	var x := 64.0 * scale
	var width := minf(705.0 * scale, w * 0.455)
	var right := w * 0.725
	var foot := ht - 106 * scale
	Ui.veil(h, w * 0.50, 0.97)
	h.grad(Rect2(0,0,w,ht*0.19),Color(INK,0.91),Color(INK,0.0),true)
	h.grad(Rect2(0, ht*0.78, w, ht*0.22), Color(INK,0.0), Color(INK,0.96), true)
	h.art("marca", Vector2(x, 37*scale), 40*scale)
	h.text(Vector2(x,116*scale), "Editar atleta" if editing else "Meus atletas", 49*scale,WHITE,"cartaz",-1)
	var p := draft
	var sp: Dictionary = p["spec"]
	var name_x := right
	h.text(Vector2(name_x,52*scale), Person.full(p), 38*scale,WHITE,"cartaz",0,1,w*0.43)
	var meta := "%s   /   %d anos   /   %d cm" % [country,sp["idade"],roundi(sp["altura"]*100.0)]
	h.text(Vector2(name_x,91*scale),meta,20*scale,GOLD,"texto_forte")
	if not biography.is_empty():
		h.clickables.clear()
		var ry := 180.0*scale
		for line: Array in [["História","bio"],["Motivação","motivacao"],["Antes da prova","ritual"],["Nas palavras de " + str(draft["nome"]),"fala"]]:
			h.text(Vector2(x,ry),line[0],21*scale,GOLD,"texto_forte",-1,0,width)
			ry += 32*scale
			ry += h.para(Vector2(x,ry),biography[line[1]],24*scale,width,WHITE,"texto") + 42*scale
		button(h,Rect2(x,foot,240*scale,58*scale),"historia","{back} Voltar",true)
		return
	if editing:
		var tw := width / PANELS.size()
		for i in PANELS.size():
			var rect := Rect2(x+tw*i,160*scale,tw,56*scale)
			h.text(rect.get_center(),PANELS.keys()[i],21*scale,GOLD if tab==i else DIM,"texto_forte",0,0,tw-6)
			h.draw_rect(Rect2(rect.position.x, rect.end.y-4*scale,tw-2,4*scale),GOLD if tab==i else Brand.INK2)
			h.clickables.append([rect,"aba%d"%i])
		var fields := rows()
		for i in fields.size():
			draw_field(h, fields[i],i, Rect2(x, (235+i*55)*scale,width,51*scale),scale)
		var key_text := "{l}{r} aba    {up}{down} opção    {left}{right} ajustar    {ok} escolher"
		h.hint_at(Vector2(x,760*scale),key_text,17*scale,DIM)
	else:
		h.text(Vector2(x,174*scale),"Escolha um perfil para as provas da categoria.",23*scale,DIM,"texto",-1,0,width)
		for i in PlayerLooks.SLOTS.size():
			var card: Dictionary = PlayerLooks.read(PlayerLooks.SLOTS[i])
			var sex := str(PlayerLooks.SLOTS[i]).left(1)
			var rect := Rect2(x, (211 + i*82)*scale, width,74*scale)
			var c := INK if i == index else WHITE
			h.slab(rect, WHITE if i == index else Color(Brand.INK2,0.8),13*scale)
			var y := rect.get_center().y
			var category := ("Feminino" if sex == "f" else "Masculino") + " " + str(i/2+1)
			h.text(Vector2(x+22*scale,y),category,20*scale,c,"texto_forte",-1)
			h.text(Vector2(x+width*0.31,y),"Criar atleta" if card.is_empty() else Person.full(card),29*scale,c,"destaque",-1,0,width*0.51)
			if PlayerLooks.active(sex) == PlayerLooks.SLOTS[i]:
				h.text(Vector2(x+width-18*scale,y),"Titular",18*scale,Color("#106441") if i == index else Brand.GREEN,"texto_forte",1)
			h.clickables.append([rect,"vaga%d"%i])
		h.hint_at(Vector2(x,750*scale),"{up}{down} perfil     {ok} criar ou editar",20*scale,DIM)
		button(h,Rect2(x+width-195*scale,723*scale,195*scale,48*scale),"historia","{y} História")
	var rh := 58*scale
	var usable := editing or not PlayerLooks.read(slot()).is_empty()
	button(h,Rect2(x,foot,width*0.237,rh),"voltar","{back} Voltar")
	if usable:
		var active := PlayerLooks.active(draft["sexo"]) == slot()
		var label := "{y} Desfazer" if editing else ("{x} Retirar titular" if active else "{x} Usar nas provas")
		button(h,Rect2(x+width*0.253,foot,width*0.317,rh),"desfazer" if editing else "usar",label)
	button(h,Rect2(x+width*0.586,foot,width*0.414,rh),"salvar" if editing else "editar",
		"{x} Salvar e usar" if editing else ("{ok} Editar atleta" if usable else "{ok} Criar atleta"),true)
	button(h,Rect2(right-253*scale,foot,145*scale,rh),"girar","{guide} Girar")
	button(h,Rect2(right-94*scale,foot,156*scale,rh),"zoom","{cam} " + ZOOMS[zoom])
	button(h,Rect2(right+76*scale,foot,177*scale,rh),"expressao","{expression} " + MOODS.values()[mood])
	if waiting:
		h.text(Vector2(right,foot-24*scale),"Atualizando modelo…",19*scale,DIM,"texto_forte")
	if confirm or typing != "":
		dialog(h,scale)


func draw_field(h: Hud, field: Array, i: int, r: Rect2, s: float) -> void:
	var path: String = field[1]
	var cfg: Variant = options(field)
	var val: Variant = group(path).get(path.get_slice(".", path.count(".")))
	var c := INK if row == i else WHITE
	var y := r.get_center().y
	var x := r.position.x
	var w := r.size.x
	if i == row:
		h.slab(r,WHITE,10*s)
	else:
		h.draw_rect(Rect2(x,r.end.y,w,1),Color(WHITE,0.12))
	h.text(Vector2(x+17*s,y),field[0],22*s,c,"texto_forte",-1,0,w*0.405)
	var label := str(val) if path != "novo" else "Sortear"
	var cap := w*0.39
	var center := x+w*0.715
	if cfg is Dictionary:
		label = str(cfg.get(val,"Original"))
		if path in ["pele","olhos","cabelo_cor","barba_cor"]:
			h.draw_circle(Vector2(x+w*0.55,y),14*s,c)
			h.draw_circle(Vector2(x+w*0.55,y),12*s,Color.html(str(val)))
			center += 25*s
			cap -= 50*s
	elif cfg is Array:
		var u := clampf(inverse_lerp(cfg[0],cfg[1],float(val)),0.0,1.0)
		var bar := Rect2(x+w*0.52,y-3*s,w*0.222,6*s)
		h.draw_rect(bar,Color(c,0.22))
		h.draw_rect(Rect2(bar.position,bar.size*Vector2(u,1)),GOLD)
		h.draw_circle(bar.position+Vector2(bar.size.x*u,3*s),7*s,c)
		center = x+w*0.837
		cap = w*0.165
		label = "%d" % roundi(u*100)
		match path:
			"idade": label = "%d anos" % val
			"altura": label = "%d cm" % roundi(float(val)*100)
			"barba_comp": label = "%d mm" % roundi(float(val)*1000)
			"retrato.implantacao": label = ("%+.1f mm" % (float(val)*1000)).replace(".",",")
	h.text(Vector2(center,y),label,21*s,c,"texto_forte",0,0,cap)
	h.clickables.append([r,"linha/%d/0"%i])
	if cfg != null:
		h.arrow(Vector2(x+w*0.465,y),"◀",7*s,c)
		h.clickables.append([Rect2(x+w*0.417,r.position.y,w*0.096,r.size.y),"linha/%d/-1"%i])
		if cfg is Array:
			# A barra aceita o clique diretamente na posição desejada.
			var part := Rect2(x+w*0.52,r.position.y,w*0.222,r.size.y)
			h.clickables.append([part,"barra/%d"%i])
	h.arrow(Vector2(x+w*0.957,y),"▶",7*s,c)
	h.clickables.append([Rect2(x+w*0.9,r.position.y,w*0.10,r.size.y),"linha/%d/1"%i])


func dialog(h: Hud, s: float) -> void:
	h.clickables.clear()
	Ui.shade(h,0.86)
	var x := h.W*0.5 - 335*s
	var y := h.H*0.5 - (100 if confirm else 244)*s
	h.slab(Rect2(x-30*s,y-24*s,730*s,(230 if confirm else 516)*s),INK,24*s)
	if confirm:
		h.text(Vector2(h.W*0.5,y+50*s),"Descartar as alterações?",36*s,WHITE,"cartaz")
		button(h,Rect2(x,y+110*s,315*s,60*s),"descartar","{ok} Descartar")
		button(h,Rect2(x+335*s,y+110*s,335*s,60*s),"cancelar","{back} Continuar editando",true)
		return
	h.text(Vector2(x,y+16*s),"Nome" if typing=="nome" else "Sobrenome",24*s,GOLD,"texto_forte",-1)
	h.text(Vector2(x,y+72*s),buffer+"|",38*s,WHITE,"destaque",-1,0,660*s)
	for i in LETTERS.length():
		var r := Rect2(x+(i%9)*75*s,y+(117+(i/9)*67)*s,68*s,60*s)
		h.slab(r,WHITE if i == cursor else Brand.INK2,8*s)
		h.text(r.get_center(),LETTERS[i] if LETTERS[i]!=" " else "Espaço", (29 if LETTERS[i]!=" " else 16)*s,INK if i == cursor else WHITE,"texto_forte")
		h.clickables.append([r,"letra%d"%i])
	button(h,Rect2(x,y+405*s,200*s,60*s),"cancelar","{back} Cancelar")
	button(h,Rect2(x+216*s,y+405*s,210*s,60*s),"apagar","{x} Apagar" if Ctl.pad else "Apagar")
	button(h,Rect2(x+442*s,y+405*s,226*s,60*s),"aceitar","{y} Confirmar" if Ctl.pad else "{ok} Confirmar",true)
