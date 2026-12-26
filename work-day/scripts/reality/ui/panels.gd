extends Control
## Janelas da transmissão: câmeras, casa, ficha, relações, histórias, votos, público, redes, números, produção, agenda, menu.

const Kit = preload("res://scripts/reality/ui/kit.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Archive = preload("res://scripts/reality/archive.gd")
const TITLES := {"cameras": "Central de câmeras", "casa": "Quem está na casa", "historias": "Histórias da edição", "relacoes": "Mapa de relações", "votos": "Histórico de votos", "publico": "O público", "redes": "O que estão falando", "numeros": "Números da edição", "producao": "Central de produção",
	"calendario": "Agenda", "menu": "Pausa", "retrospectiva": "Retrospectiva", "ficha": "Participante"}
const HIDDEN := ["publico", "redes", "numeros", "historias", "votos"]

var hud: Control
var g: Node
var s: RefCounted
var open_id := ""
var pid := -1
var _box: PanelContainer
var _body: VBoxContainer
var _dim := "afinidade"
var _view := ""


func setup(h: Control) -> void:
	hud = h
	g = h.g
	s = h.s
	mouse_filter = MOUSE_FILTER_IGNORE


func nm(i: int) -> String:
	return s.cast[i].apelido


func close() -> void:
	if _box != null:
		_box.queue_free()
		_box = null
	open_id = ""


func toggle(id: String) -> void:
	if open_id == id:
		close()
	else:
		show_panel(id)


func person(i: int) -> void:
	pid = i
	_view = "perfil"
	show_panel("ficha")


func show_panel(id: String) -> void:
	close()
	open_id = id
	g.audio.play("abrir")
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", Kit.box(Color(Kit.NIGHT, 0.96), 22, 2, Kit.LINE, 22))
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var wide: bool = id in ["relacoes", "retrospectiva", "casa", "votos", "cameras", "numeros", "ficha", "publico"]
	var w := size.x
	_box.offset_left = 60 if wide else w - 700
	_box.offset_right = -60 if wide else -24
	_box.offset_top = 116
	_box.offset_bottom = -76
	if id == "menu":
		_box.offset_left = w * 0.5 - 230
		_box.offset_right = -(w * 0.5 - 230)
		_box.offset_top = size.y * 0.5 - 270
		_box.offset_bottom = -(size.y * 0.5 - 270)
	add_child(_box)
	var v := Kit.vbox(12)
	_box.add_child(v)
	var h := Kit.hbox(12)
	var t := Kit.label(str(TITLES[id]).to_upper(), 38, Kit.WHITE, Kit.TITLE)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(Kit.button("✕", close, 22))
	v.add_child(h)
	_body = Kit.vbox(10)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_body)
	if hud.secret() and id in HIDDEN:
		_locked()
		return
	call("_p_" + id)


func _refill() -> void:
	Kit.clear(_body)
	call("_p_" + open_id)


func _locked() -> void:
	var l := Kit.label("Você está confinado. Aqui dentro ninguém sabe o que o público pensa.\n\nIsso abre quando você sair da casa.", 26, Kit.SOFT, Kit.BODY, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(l)


func _row(c := Color(Kit.PANEL, 0.9)) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(c, 12, 0, Kit.LINE, 9))
	var h := Kit.hbox(12)
	p.add_child(h)
	return h


# ------------------------------------------------------------------ casa e câmeras

func _p_casa() -> void:
	var gr := GridContainer.new()
	gr.columns = maxi(2, int((size.x - 180) / 440.0))
	gr.add_theme_constant_override("h_separation", 10)
	gr.add_theme_constant_override("v_separation", 10)
	var l: Array = s.cast.duplicate()
	l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return (0 if a.in_house() else 1000 - a.out_day) < (0 if b.in_house() else 1000 - b.out_day))
	for p: RefCounted in l:
		var h := _row()
		h.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(hud.face(p.id, 84, Kit.GOLD if s.lider == p.id else (Kit.RED if p.id in s.nominated else Kit.LINE)))
		var v := Kit.vbox(1)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(Kit.label(p.nome, 21, Kit.WHITE, Kit.HEAD))
		v.add_child(Kit.label("%s, %d, %s" % [p.profissao, p.idade, p.uf], 15, Kit.SOFT))
		var now := "saiu no dia %d" % p.out_day if p.status in ["eliminado", "desistiu", "expulso"] else ("no quarto secreto" if p.status == "secreto" else doing(p))
		if p.status == "secreto" and hud.secret():
			now = "saiu"
		v.add_child(Kit.label(now, 16, Kit.CYAN if p.in_house() else Color("6b769e"), Kit.BODY, true))
		h.add_child(v)
		var b := Kit.vbox(4)
		b.add_child(Kit.button("Ficha", func() -> void: person(p.id), 15))
		if p.in_house() and s.player < 0:
			b.add_child(Kit.button("Seguir", func() -> void:
				close()
				g.cam.follow(p.id), 15))
		h.add_child(b)
		if not p.in_house():
			h.get_parent().modulate = Color(1, 1, 1, 0.55)
		gr.add_child(h.get_parent())
	_body.add_child(Kit.scroll(gr))


func doing(p: RefCounted) -> String:
	var r: String = s.space.room_name(p.room).to_lower()
	if hud.secret() and p.room != s.cast[s.player].room:
		return "em algum lugar da casa"
	if p.conv >= 0 and s.convs.has(p.conv):
		var c: Dictionary = s.convs[p.conv]
		var o: Array = c["who"].filter(func(x: int) -> bool: return x != p.id).map(nm)
		return "conversando com %s, %s" % [" e ".join(o.slice(0, 2)), r]
	return "%s, %s" % [str(p.act.get("nome", "parad" + ("a" if p.sexo == "f" else "o"))).to_lower(), r]


func _p_cameras() -> void:
	var gr := GridContainer.new()
	gr.columns = maxi(3, int((size.x - 180) / 300.0))
	gr.add_theme_constant_override("h_separation", 8)
	gr.add_theme_constant_override("v_separation", 8)
	var top := Kit.hbox(8)
	var ids := [0, 2, 3, 4] if s.player < 0 else [5, 6, 3]
	for m: int in ids:
		top.add_child(Kit.button(g.cam.NAMES[m], func() -> void:
			if m == 2: g.cam.subject = s.inside[0]
			g.cam.set_mode(m)
			close(), 19, Kit.PINK))
	_body.add_child(top)
	for i in g.cam.points.size():
		var c: Dictionary = g.cam.points[i]
		var here: Array = [] if hud.secret() else s.inside.filter(func(o: int) -> bool: return s.cast[o].room == c["sala"])
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(290, 92)
		var v := Kit.vbox(4)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(Kit.label(c["nome"], 19, Kit.WHITE, Kit.HEAD))
		var h := Kit.hbox(3)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		for o: int in here.slice(0, 7):
			h.add_child(hud.face(o, 36))
		if here.is_empty():
			h.add_child(Kit.label("vazio" if not hud.secret() else "", 15, Color("6b769e")))
		v.add_child(h)
		b.add_child(v)
		b.disabled = s.player >= 0 and hud.secret()
		b.pressed.connect(func() -> void:
			g.cam.show_point(i)
			close())
		gr.add_child(b)
	_body.add_child(Kit.scroll(gr))


# ------------------------------------------------------------------ ficha

func _p_ficha() -> void:
	var p: RefCounted = s.cast[pid]
	var hide: bool = hud.secret() and pid != s.player
	var h := Kit.hbox(24)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(h)
	var l := Kit.vbox(6)
	l.custom_minimum_size = Vector2(330, 0)
	h.add_child(l)
	l.add_child(hud.face(pid, 250, Kit.PINK))
	l.add_child(Kit.label(p.nome.to_upper(), 30, Kit.WHITE, Kit.TITLE, true))
	l.add_child(Kit.label("%s, %d anos\n%s" % [p.profissao.capitalize() if p.profissao == p.profissao.to_lower() else p.profissao, p.idade, p.bio["origem"]], 18, Kit.SOFT, Kit.BODY, true))
	l.add_child(Kit.label("Hoje: " + doing(p) if p.in_house() else ("Fora da casa desde o dia %d" % p.out_day), 17, Kit.CYAN, Kit.BODY, true))
	if not hide:
		var e: String = p.emotion()
		l.add_child(Kit.label("Sente: " + ("nada de diferente" if e == "neutro" else str(Defs.db().tracos["emocoes"][e]).to_lower() + cause(p, e)), 17, Kit.GOLD, Kit.BODY, true))
	if p.in_house() and s.player < 0:
		l.add_child(Kit.button("Seguir com a câmera", func() -> void:
			close()
			g.cam.follow(pid), 18, Kit.PINK))
	var r := Kit.vbox(10)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(r)
	var tabs := Kit.hbox(6)
	r.add_child(tabs)
	var vs := {"perfil": "Perfil", "relacoes": "Relações", "memorias": "Memórias", "mente": "Cabeça", "carreira": "Trajetória"}
	if hide:
		vs = {"perfil": "Perfil", "relacoes": "Entre vocês"}
		if not vs.has(_view): _view = "perfil"
	for k: String in vs:
		var b := Kit.button(vs[k], func() -> void:
			_view = k
			_refill(), 18, Kit.PINK if k == _view else Color(0, 0, 0, 0))
		tabs.add_child(b)
	var v := Kit.vbox(8)
	r.add_child(Kit.scroll(v))
	match _view:
		"perfil": _f_profile(p, v, hide)
		"relacoes": _f_rel(p, v, hide)
		"memorias": _f_mem(p, v)
		"mente": _f_mind(p, v)
		"carreira": _f_career(p, v)


func cause(p: RefCounted, e: String) -> String:
	## De onde veio a emoção, em português.
	var c := str(p.emo_cause[Defs.EMO.find(e)])
	if c == "" or c == "<null>":
		return ""
	var k := c.get_slice(":", 0)
	var who := int(c.get_slice(":", 1)) if ":" in c else -1
	var w: String = nm(who) if who >= 0 and who < s.cast.size() else ""
	var t: String = {"voto": "levou voto de %s", "saida": "pela saída de %s", "roda": "pelo que %s disse na roda", "ciume": "por ciúme de %s", "indicacao": "por ter sido indicad" + ("a" if p.sexo == "f" else "o") + " por %s", "castigo": "pelo castigo de %s", "falou_mal": "soube que %s falou mal", "quer_votar": "soube que %s quer votar aqui",
		"traicao": "se sentiu traíd" + ("a" if p.sexo == "f" else "o") + " por %s", "protecao": "foi protegid" + ("a" if p.sexo == "f" else "o") + " por %s", "vazou": "%s vazou um segredo", "paredao": "está no paredão", "salvo": "voltou do paredão", "saudade": "saudade de casa", "fome": "fome", "sono": "sono atrasado", "comida_basica": "comida básica", "festa": "festa", "prova": "a prova",
		"vitoria": "venceu a prova", "falta_privacidade": "falta de privacidade", "confessionario": "desabafou no confessionário", "casa_suja": "a bagunça da casa"}.get(k, "")
	if t == "" and Defs.db().inter_by.has(k):
		t = str(Defs.db().inter_by[k]["nome"]).to_lower() + ", com %s"
	if t == "":
		return ""
	return " (" + (t % w if "%s" in t else t) + ")"


func traits_txt(p: RefCounted, k := 6) -> Array:
	var l: Array = p.traits.keys()
	l.sort_custom(func(a: String, b: String) -> bool: return absf(p.traits[a] - 0.5) > absf(p.traits[b] - 0.5))
	return l.slice(0, k).map(func(t: String) -> String: return ("muita " if p.traits[t] > 0.5 else "pouca ") + str(Defs.db().tracos["nomes"][t]).to_lower())


func _f_profile(p: RefCounted, v: VBoxContainer, hide: bool) -> void:
	var b: Dictionary = p.bio
	for x: Array in [["Por que entrou", b["motivo"]], ["De onde vem", b["familia"]], ["Lá fora", b["situacao"] + "; " + b["redes"]], ["Orgulho", b["conquista"]], ["Sonho", b["sonho"]], ["Gosta de", ", ".join(b["hobbies"]) + "; ouve %s, come %s" % [b["musica"], b["comida"]]]]:
		v.add_child(Kit.label(x[0], 16, Kit.CYAN, Kit.HEAD))
		v.add_child(Kit.label(str(x[1]).left(1).to_upper() + str(x[1]).substr(1) + ".", 19, Kit.WHITE, Kit.BODY, true))
	if hide:
		return
	for x: Array in [["Medo", b["medo"]], ["Insegurança", b["inseguranca"]], ["Carrega", b["frustracao"]], ["Segredo", b["segredo"]]]:
		v.add_child(Kit.label(x[0], 16, Kit.PINK, Kit.HEAD))
		v.add_child(Kit.label(str(x[1]).left(1).to_upper() + str(x[1]).substr(1) + ".", 19, Kit.WHITE, Kit.BODY, true))
	v.add_child(Kit.label("Personalidade marcante", 16, Kit.GOLD, Kit.HEAD))
	v.add_child(Kit.label(", ".join(traits_txt(p, 8)).capitalize().left(1) + ", ".join(traits_txt(p, 8)).substr(1) + ".", 19, Kit.WHITE, Kit.BODY, true))
	var gr := GridContainer.new()
	gr.columns = 6
	gr.add_theme_constant_override("h_separation", 12)
	for t: String in p.traits:
		var tl := Kit.label(Defs.db().tracos["nomes"][t], 14, Kit.SOFT)
		gr.add_child(tl)
		gr.add_child(Kit.bar(p.traits[t], Kit.CYAN, 90, 6))
	v.add_child(gr)


func rel_words(r: PackedFloat32Array) -> Array:
	var o: Array = []
	for x: Array in [[Defs.ATRA, 0.5, "atração", "ff2e7e"], [Defs.INTI, 0.5, "intimidade", "ff9ecb"], [Defs.LEAL, 0.45, "lealdade", "ffc93c"], [Defs.CONF, 0.55, "confiança", "19e3ff"], [Defs.ADMI, 0.4, "admiração", "b49bff"], [Defs.RESS, 0.3, "mágoa", "ff4d4d"], [Defs.RIVA, 0.3, "rivalidade", "ff7a3d"], [Defs.CIUM, 0.3, "ciúme", "c04dff"], [Defs.MEDO, 0.3, "receio", "8a93b8"], [Defs.DEPE, 0.4, "dependência", "e39bff"], [Defs.INTE, 0.4, "interesse no jogo", "ffe08a"]]:
		if r[x[0]] > x[1]:
			o.append([x[2], Color(x[3])])
	return o


func _f_rel(p: RefCounted, v: VBoxContainer, hide: bool) -> void:
	if hide:
		var me: RefCounted = s.cast[s.player]
		v.add_child(Kit.label(hud.me.feel_words(me.rel[pid]), 24, Kit.WHITE, Kit.BODY, true))
		v.add_child(Kit.label("O que você lembra", 18, Kit.CYAN, Kit.HEAD))
		_mem_list(me, v, pid)
		return
	var l: Array = s.cast.filter(func(q: RefCounted) -> bool: return q.id != p.id)
	l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return absf(p.rel[a.id][0]) + (1.0 if a.in_house() else 0.0) > absf(p.rel[b.id][0]) + (1.0 if b.in_house() else 0.0))
	for q: RefCounted in l:
		var a: PackedFloat32Array = p.rel[q.id]
		var b: PackedFloat32Array = q.rel[p.id]
		var h := _row()
		h.add_child(hud.face(q.id, 58))
		var x := Kit.vbox(2)
		x.custom_minimum_size = Vector2(190, 0)
		x.add_child(Kit.label(q.apelido, 20, Kit.WHITE, Kit.HEAD))
		x.add_child(Kit.label("fora da casa" if not q.in_house() else ("mesmo grupo" if p.ally >= 0 and p.ally == q.ally else ("casal" if p.partner == q.id else "")), 14, Kit.SOFT))
		h.add_child(x)
		var gr := GridContainer.new()
		gr.columns = 3
		gr.add_theme_constant_override("h_separation", 10)
		for z: Array in [["sente", a], ["recebe", b]]:
			gr.add_child(Kit.label(z[0], 14, Kit.SOFT))
			gr.add_child(Kit.bar(absf(z[1][0]), Kit.GREEN if z[1][0] >= 0 else Kit.RED, 150, 9))
			var tg := Kit.hbox(8)
			for wd: Array in rel_words(z[1]).slice(0, 5):
				tg.add_child(Kit.label(wd[0], 15, wd[1]))
			gr.add_child(tg)
		h.add_child(gr)
		if not q.in_house(): h.get_parent().modulate.a = 0.5
		v.add_child(h.get_parent())


const MEM := {"noite_juntos": "a noite com %s", "agressao": "a agressão de %s", "separou": "%s entrou no meio da briga", "bebida_cara": "a bebida na cara: %s", "desabafo": "desabafou com %s", "consolo": "%s consolou", "briga": "brigou com %s", "voto_contra": "levou voto de %s", "beijo": "beijou %s", "flerte": "clima com %s", "fora": "levou um fora ou deu um fora: %s", "mentira": "mentira envolvendo %s", "mentira_descoberta": "descobriu a mentira de %s", "promessa": "promessa entre os dois: %s", "promessa_quebrada": "%s quebrou a palavra",
	"alianca": "fechou com %s", "rompimento": "rompeu com %s", "critica": "crítica: %s", "provocacao": "provocação: %s", "acusacao": "acusação: %s", "defesa": "%s defendeu", "exclusao": "ficou de fora por causa de %s", "segredo": "segredo com %s", "indicacao": "indicação: %s", "eliminacao": "a saída de %s", "imune": "proteção de %s", "castigo": "castigo de %s", "roda_verdade": "a roda da verdade com %s",
	"desculpa": "pedido de desculpa: %s", "pazes": "fez as pazes com %s", "perdao": "perdão: %s", "falou_mal": "%s falou mal", "quer_votar": "%s quer votar aqui", "saudade": "chorou de saudade com %s", "combinou_voto": "combinou voto com %s", "abraco": "abraço de %s", "elogio": "elogio de %s", "piada": "riu com %s", "conversa": "conversa com %s", "fofoca": "fofoca com %s", "danca": "dançou com %s", "casal": "assumiu com %s", "termino": "terminou com %s", "cozinhou": "cozinhou com %s", "louca_suja": "a louça e %s", "bebedeira": "bebeu com %s"}


func _mem_list(p: RefCounted, v: VBoxContainer, about := -1) -> void:
	var l: Array = p.mem.filter(func(m: Dictionary) -> bool: return about < 0 or about in m["quem"])
	l.reverse()
	if l.is_empty():
		v.add_child(Kit.label("Nada marcante ainda.", 19, Kit.SOFT))
	for m: Dictionary in l.slice(0, 45):
		var ot: Array = m["quem"].filter(func(x: int) -> bool: return x != p.id).map(nm)
		var h := _row(Color(Kit.GREEN if m["val"] > 0.05 else (Kit.RED if m["val"] < -0.05 else Kit.LINE), 0.16))
		h.add_child(Kit.label("Dia %d" % (int(float(m["abs"]) / 1440.0) + 1), 16, Kit.SOFT, Kit.HEAD))
		var t := str(MEM.get(m["tipo"], str(m["tipo"]).replace("_", " ") + ": %s"))
		var x := Kit.label((t % " e ".join(ot.slice(0, 2)) if "%s" in t else t) + ({"falsidade": ", achou falso", "tatica": ", viu como jogo", "arrogancia": ", achou arrogante", "deboche": ", sentiu deboche", "manipulacao": ", sentiu manipulação", "coragem": ", achou corajoso", "verdade": ", doeu porque era verdade", "perseguicao": ", se sentiu alvo"}.get(m["interp"], "")), 18, Kit.WHITE, Kit.BODY, true)
		h.add_child(x)
		if int(m["fonte"]) >= 0:
			h.add_child(Kit.label("ouviu de " + nm(m["fonte"]), 14, Kit.GOLD))
		if float(m["cert"]) < 0.7:
			h.add_child(Kit.label("sem certeza", 14, Kit.SOFT))
		h.add_child(Kit.bar(m["forca"], Kit.CYAN, 70, 6))
		v.add_child(h.get_parent())


func _f_mem(p: RefCounted, v: VBoxContainer) -> void:
	_mem_list(p, v)


func _f_mind(p: RefCounted, v: VBoxContainer) -> void:
	v.add_child(Kit.label("Estratégia: " + str(Defs.db().regras["estrategias"][p.strat]["nome"]), 24, Kit.GOLD, Kit.HEAD))
	var gp: Dictionary = s.strat.group(p.ally)
	v.add_child(Kit.label("Sem aliança." if gp.is_empty() else "Joga com %s: %s." % [gp["nome"], ", ".join(gp["membros"].filter(func(x: int) -> bool: return x != p.id).map(nm))], 19, Kit.WHITE, Kit.BODY, true))
	if p.vote_target >= 0:
		v.add_child(Kit.label("Pensa em votar em %s." % nm(p.vote_target), 19, Kit.PINK))
	var GN := {"romance": "se aproximar de %s", "reconciliar": "se acertar com %s", "tirar_a_limpo": "tirar satisfação com %s", "alianca": "trazer %s para perto", "romper": "se afastar de %s", "voto": "convencer %s a votar junto", "aparecer": "aparecer mais"}
	for x: Dictionary in p.goals:
		var t: String = GN.get(x["tipo"], x["tipo"])
		v.add_child(Kit.label("Quer " + (t % nm(x["alvo"]) if "%s" in t else t) + ".", 19, Kit.CYAN))
	var gr := GridContainer.new()
	gr.columns = 6
	gr.add_theme_constant_override("h_separation", 12)
	for i in Defs.EMO.size():
		gr.add_child(Kit.label(Defs.db().tracos["emocoes"][Defs.EMO[i]], 15, Kit.SOFT))
		gr.add_child(Kit.bar(p.emo[i], Kit.PINK if i in [1, 2, 3, 4, 5, 6, 9, 10, 14, 16, 18] else Kit.GREEN, 100, 7))
	v.add_child(gr)
	var ks: Array = p.know.keys()
	ks.reverse()
	v.add_child(Kit.label("O que sabe (ou acha que sabe)", 18, Kit.CYAN, Kit.HEAD))
	for k: int in ks.slice(0, 14):
		var i: Dictionary = s.infos.get(k, {})
		if not i.is_empty() and i["a"] != p.id:
			var tx: String = {"falou_mal": "%s falou mal de %s", "quer_votar": "%s quer votar em %s", "votou": "%s votou em %s", "alianca": "%s e %s têm um acordo", "beijo": "%s beijou %s", "noite": "%s e %s passaram a noite juntos", "briga": "%s e %s brigaram", "promessa": "%s prometeu proteger %s", "defendeu": "%s defendeu %s"}.get(i["tipo"], "") 
			if tx != "":
				v.add_child(Kit.label(tx % [nm(i["a"]), nm(i["b"])] + ("  (é mentira)" if not i["ok"] else ""), 17, Kit.WHITE if i["ok"] else Color("d79bff")))


func _f_career(p: RefCounted, v: VBoxContainer) -> void:
	var st: Dictionary = p.st
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 26)
	gr.add_theme_constant_override("v_separation", 8)
	for x: Array in [["Dias na casa", st["dias"]], ["Provas vencidas", "%d de %d" % [st["vitorias"], st["provas"]]], ["Lideranças", st["lider"]], ["Paredões", st["paredoes"]], ["Votos recebidos", st["votos_recebidos"]], ["Conflitos", st["conflitos"]], ["Pazes", st["pazes"]], ["Beijos", st["beijos"]], ["Conversas", st["conversas"]], ["Confessionário", st["confess"]], ["Alianças", st["aliancas"]], ["Mentiras", st["mentiras"]], ["Promessas quebradas", st["promessas_quebradas"]], ["Advertências", st.get("advertencias", 0)], ["Seguidores", Archive.num(st["seguidores"])], ["Exposição", int(st["exposicao"])], ["Festas", st["festas"]]]:
		var c := Kit.vbox(0)
		c.add_child(Kit.label(str(x[1]), 30, Kit.WHITE, Kit.TITLE))
		c.add_child(Kit.label(x[0], 15, Kit.SOFT))
		gr.add_child(c)
	v.add_child(gr)
	# corpo: o que o treino e o sol fizeram
	v.add_child(Kit.label("Preparo", 18, Kit.CYAN, Kit.HEAD))
	var fg := GridContainer.new()
	fg.columns = 6
	fg.add_theme_constant_override("h_separation", 14)
	for x: Array in [["Força", "forca"], ["Fôlego", "resistencia"], ["Agilidade", "agilidade"], ["Equilíbrio", "equilibrio"], ["Natação", "natacao"], ["Coordenação", "coordenacao"]]:
		fg.add_child(Kit.label(x[0], 16, Kit.SOFT))
		fg.add_child(Kit.bar(float(p.skills.get(x[1], 0.4)), Kit.GREEN, 150, 9))
	v.add_child(fg)
	var body: Array = []
	if p.fit > 0.08: body.append("treinando firme" if p.fit > 0.3 else "começou a treinar")
	if p.burn > 0.4: body.append("queimou no sol")
	elif p.tan > 0.3: body.append("com marca de sol")
	if not body.is_empty():
		v.add_child(Kit.label("Hoje: " + ", ".join(body) + ".", 17, Kit.GOLD))
	v.add_child(Kit.label("Popularidade dia a dia", 18, Kit.CYAN, Kit.HEAD))
	v.add_child(chart([p.id], 150))
	v.add_child(Kit.label("Votos dados: " + ", ".join(st["votos_dados"].map(func(x: Array) -> String: return "dia %d %s" % [x[0], nm(x[1])])), 17, Kit.SOFT, Kit.BODY, true))
	for a: Dictionary in s.story.story_of(p.id):
		v.add_child(Kit.label(a["titulo"] + ": " + a["caps"][-1]["txt"], 18, Kit.WHITE, Kit.BODY, true))


func chart(ids: Array, hgt := 260) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(400, hgt)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	var h: Array = s.audience.pop_hist
	var cols := [Kit.PINK, Kit.CYAN, Kit.GOLD, Kit.GREEN, Color("b49bff"), Color("ff7a3d"), Color("6fd3ff"), Color("e39bff")]
	c.draw.connect(func() -> void:
		var w := c.size.x - 90.0
		var mid := hgt * 0.62
		c.draw_rect(Rect2(0, 0, w, hgt), Color(Kit.DEEP, 0.8))
		c.draw_line(Vector2(0, mid), Vector2(w, mid), Kit.LINE, 1.0)
		if h.size() < 2:
			return
		# a escala acompanha os dados: diferença pequena também precisa aparecer
		var top := 0.08
		for day: Variant in h:
			for i: int in ids:
				top = maxf(top, absf(float(day[i])))
		var used: Array = []
		for k in ids.size():
			var pts := PackedVector2Array()
			var end: int = h.size() if s.cast[ids[k]].out_day < 0 else mini(h.size(), s.cast[ids[k]].out_day)
			for d in end:
				pts.append(Vector2(w * d / maxf(1, h.size() - 1), clampf(mid - float(h[d][ids[k]]) / top * hgt * 0.56, 4.0, hgt - 4.0)))
			if pts.size() > 1:
				c.draw_polyline(pts, cols[k % cols.size()], 2.5, true)
				var ly := pts[-1].y + 5.0
				for t in 12:
					if used.any(func(y: float) -> bool: return absf(y - ly) < 15.0):
						ly += 15.0
				used.append(ly)
				c.draw_string(Kit.HEAD, Vector2(pts[-1].x + 6, ly), nm(ids[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, cols[k % cols.size()]))
	return c


# ------------------------------------------------------------------ relações

func _p_relacoes() -> void:
	var sec: bool = hud.secret()
	var top := Kit.hbox(6)
	for d: String in ["afinidade", "confianca", "atracao", "lealdade", "ressentimento", "rivalidade", "ciume", "admiracao"]:
		top.add_child(Kit.button(Defs.db().tracos["relacoes"][d], func() -> void:
			_dim = d
			_refill(), 17, Color(Kit.REL_COL[d]) if d == _dim else Color(0, 0, 0, 0)))
	_body.add_child(top)
	_body.add_child(Kit.label("A linha sai de quem sente. Aponte para um rosto para ver só as dele. " + ("Você só vê o que você mesmo sente." if sec else "Anel colorido: aliança."), 16, Kit.SOFT))
	var c := Control.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(c)
	var ids: Array = s.inside.duplicate()
	# quem é do mesmo grupo fica junto na roda
	ids.sort_custom(func(a: int, b: int) -> bool: return s.cast[a].ally * 100 + a < s.cast[b].ally * 100 + b)
	var st := {"hot": -1}
	var gc := [Kit.GOLD, Kit.CYAN, Kit.GREEN, Color("ff7a3d"), Color("b49bff"), Kit.PINK]
	var gi := {}
	for x: Dictionary in s.strat.active_groups():
		gi[x["id"]] = gi.size()
	var pos := func(k: int) -> Vector2:
		var a := TAU * k / ids.size() - PI * 0.5
		return c.size * 0.5 + Vector2(cos(a) * minf(c.size.x * 0.4, c.size.y * 0.95), sin(a) * (c.size.y * 0.5 - 52))
	var ix: int = Defs.REL.find(_dim)
	c.draw.connect(func() -> void:
		for i in ids.size():
			for j in ids.size():
				if i == j or sec and ids[i] != s.player or st["hot"] >= 0 and st["hot"] != ids[i]:
					continue
				var v: float = (s.cast[ids[i]].rel[ids[j]] as PackedFloat32Array)[ix]
				if absf(v) < (0.38 if st["hot"] < 0 and not sec else 0.12):
					continue
				var a: Vector2 = pos.call(i)
				var b: Vector2 = pos.call(j)
				var m := (a + b) * 0.5 + (b - a).orthogonal() * 0.12
				var pts := PackedVector2Array()
				for t in 13:
					pts.append(a.lerp(m, t / 12.0).lerp(m.lerp(b, t / 12.0), t / 12.0))
				var col := Color(Kit.REL_COL[_dim]) if v > 0 else Kit.RED
				c.draw_polyline(pts, Color(col, clampf(absf(v), 0.25, 0.95)), 1.0 + absf(v) * 5.0, true)
				c.draw_circle(pts[10], 2.5 + absf(v) * 3.5, col))
	for i in ids.size():
		var p: RefCounted = s.cast[ids[i]]
		var ring: Color = gc[int(gi[p.ally]) % gc.size()] if not sec and gi.has(p.ally) else Kit.LINE
		var f: PanelContainer = hud.face(ids[i], 66, ring)
		f.mouse_filter = MOUSE_FILTER_STOP
		f.tooltip_text = p.nome
		c.add_child(f)
		f.mouse_entered.connect(func() -> void:
			st["hot"] = ids[i]
			c.queue_redraw())
		f.mouse_exited.connect(func() -> void:
			st["hot"] = -1
			c.queue_redraw())
		var l := Kit.label(p.apelido, 16, Kit.WHITE, Kit.HEAD)
		c.add_child(l)
		c.resized.connect(func() -> void:
			f.position = pos.call(i) - Vector2(33, 33)
			l.position = pos.call(i) + Vector2(-28, 32))
	if not sec:
		var leg := Kit.hbox(18)
		for x: Dictionary in s.strat.active_groups():
			leg.add_child(Kit.label("● %s (%d)" % [x["nome"], x["membros"].size()], 17, gc[int(gi[x["id"]]) % gc.size()], Kit.HEAD))
		_body.add_child(leg)


# ------------------------------------------------------------------ histórias, votos, público, redes

func _p_historias() -> void:
	var v := Kit.vbox(8)
	var l: Array = s.story.arcs.duplicate()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ult"] * 2 + a["calor"] > b["ult"] * 2 + b["calor"])
	if l.is_empty():
		v.add_child(Kit.label("A edição ainda está se desenhando. As histórias aparecem conforme as pessoas se conhecem.", 20, Kit.SOFT, Kit.BODY, true))
	for a: Dictionary in l.slice(0, 40):
		var h := _row()
		var who: Array = s.strat.group(a["quem"][0]).get("membros", []) if a["tipo"] == "grupo" else a["quem"]
		for q: int in who.slice(0, 2):
			h.add_child(hud.face(q, 58))
		var x := Kit.vbox(1)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		x.add_child(Kit.label(a["titulo"], 22, {"romance": Kit.PINK, "rivalidade": Kit.RED, "traicao": Color("d79bff"), "mentira": Color("d79bff"), "virada": Kit.GREEN, "grupo": Kit.GOLD}.get(a["tipo"], Kit.WHITE), Kit.HEAD, true))
		for c: Dictionary in a["caps"].slice(-3):
			x.add_child(Kit.label("Dia %d. %s" % [c["dia"], c["txt"]], 16, Kit.SOFT, Kit.BODY, true))
		h.add_child(x)
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_votos() -> void:
	var v := Kit.vbox(12)
	var rs: Array = s.results.duplicate()
	rs.reverse()
	if rs.is_empty():
		v.add_child(Kit.label("O primeiro paredão ainda não aconteceu.", 21, Kit.SOFT))
	for r: Dictionary in rs:
		var h := _row()
		var t := Kit.label("DIA %d\n%s" % [r["dia"], {"casa": "voto da casa", "publico": "voto do público", "final": "final"}[r["tipo"]]], 20, Kit.GOLD, Kit.HEAD)
		t.custom_minimum_size = Vector2(150, 0)
		h.add_child(t)
		var fl := HFlowContainer.new()
		fl.size_flags_horizontal = SIZE_EXPAND_FILL
		fl.add_theme_constant_override("h_separation", 16)
		if r["tipo"] == "casa":
			fl.add_child(Kit.label("%s indicou %s" % [nm(r["lider"]), nm(r["ind"])], 17, Kit.CYAN))
			for o: int in r["votos"]:
				fl.add_child(Kit.label("%s → %s" % [nm(o), nm(r["votos"][o])], 17))
		else:
			for o: int in r["pct"]:
				var c := Kit.hbox(6)
				c.add_child(hud.face(o, 52, Kit.RED if o in r["sai"] else Kit.LINE))
				c.add_child(Kit.label(("%s\n%.2f%%" % [nm(o), r["pct"][o]]).replace(".", ","), 17, Kit.RED if o in r["sai"] else Kit.WHITE, Kit.HEAD))
				fl.add_child(c)
		h.add_child(fl)
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_publico() -> void:
	var v := Kit.vbox(12)
	var ids: Array = s.inside.duplicate()
	ids.sort_custom(func(a: int, b: int) -> bool: return s.audience.popularity(a) > s.audience.popularity(b))
	if not s.audience.ratings.is_empty():
		v.add_child(Kit.label("Audiência de ontem: %s pontos. Maior da edição: %s." % [str(s.audience.ratings[-1]).replace(".", ","), str(s.audience.ratings.max()).replace(".", ",")], 20, Kit.GOLD, Kit.HEAD))
	v.add_child(chart(ids.slice(0, 5) + (ids.slice(-2) if ids.size() > 7 else []), 230))
	var gr := GridContainer.new()
	var segs: Array = s.audience.segs
	gr.columns = segs.size() + 3
	gr.add_theme_constant_override("h_separation", 6)
	gr.add_theme_constant_override("v_separation", 5)
	gr.add_child(Control.new())
	gr.add_child(Kit.label("geral", 14, Kit.WHITE, Kit.HEAD))
	gr.add_child(Kit.label("torcida", 14, Kit.GOLD, Kit.HEAD))
	for sg: Dictionary in segs:
		var l := Kit.label(sg["nome"], 13, Kit.SOFT, Kit.HEAD, true)
		l.custom_minimum_size = Vector2(105, 0)
		gr.add_child(l)
	for o: int in ids:
		gr.add_child(Kit.label(nm(o), 18, Kit.WHITE, Kit.HEAD))
		gr.add_child(_heat(s.audience.popularity(o)))
		gr.add_child(_heat(s.audience.fan[o], true))
		for k in segs.size():
			gr.add_child(_heat(s.audience.op[k][o]))
	v.add_child(gr)
	_body.add_child(Kit.scroll(v))


func _heat(x: float, gold := false) -> PanelContainer:
	var p := PanelContainer.new()
	var c := Kit.GOLD if gold else (Kit.GREEN if x >= 0 else Kit.RED)
	p.add_theme_stylebox_override("panel", Kit.box(Color(c, clampf(absf(x) * 1.4, 0.06, 0.9)), 6, 0, c, 4))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var l := Kit.label("%+d" % roundi(x * 100) if not gold else str(roundi(x * 100)), 16, Kit.WHITE, Kit.HEAD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _p_redes() -> void:
	var a: RefCounted = s.audience
	var tr := HFlowContainer.new()
	for t: Dictionary in a.trends:
		tr.add_child(Kit.tag("%s  %s" % [t["tag"], Archive.num(t["n"])], Kit.PANEL2, 18, Kit.CYAN))
	_body.add_child(tr)
	var v := Kit.vbox(8)
	if a.feed.is_empty():
		v.add_child(Kit.label("As redes esquentam depois do primeiro programa.", 20, Kit.SOFT))
	var AV := {"fa": Kit.PINK, "torcida": Kit.PINK, "hater": Kit.RED, "humor": Kit.GOLD, "noticia": Kit.CYAN, "influencer": Color("b49bff"), "analista": Kit.GREEN, "casual": Kit.SOFT}
	for p: Dictionary in a.feed.slice(0, 60):
		var h := _row()
		var av := PanelContainer.new()
		av.add_theme_stylebox_override("panel", Kit.box(AV.get(p["tipo"], Kit.SOFT), 22, 0, Kit.LINE, 4))
		av.custom_minimum_size = Vector2(44, 44)
		av.size_flags_vertical = SIZE_SHRINK_BEGIN
		var il := Kit.label(str(p["nome"]).substr(1, 1).to_upper(), 24, Kit.NIGHT, Kit.TITLE)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av.add_child(il)
		h.add_child(av)
		var x := Kit.vbox(1)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		x.add_child(Kit.label("%s   dia %d" % [p["nome"], p["dia"]], 16, Kit.SOFT, Kit.HEAD))
		x.add_child(Kit.label(p["txt"], 19, Kit.WHITE, Kit.BODY, true))
		x.add_child(Kit.label("♥ %s    %s comentários" % [Archive.num(p["curtidas"]), Archive.num(p["coments"])], 15, Kit.PINK if p["viral"] > 1.2 else Kit.SOFT))
		h.add_child(x)
		h.add_child(hud.face(p["quem"], 46))
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_numeros() -> void:
	var cols := [["Participante", ""], ["Dias", "dias"], ["Provas", "vitorias"], ["Líder", "lider"], ["Paredões", "paredoes"], ["Votos", "votos_recebidos"], ["Conflitos", "conflitos"], ["Pazes", "pazes"], ["Beijos", "beijos"], ["Conversas", "conversas"], ["Mentiras", "mentiras"], ["Alianças", "aliancas"], ["Exposição", "exposicao"], ["Seguidores", "seguidores"]]
	var gr := GridContainer.new()
	gr.columns = cols.size()
	gr.add_theme_constant_override("h_separation", 14)
	gr.add_theme_constant_override("v_separation", 8)
	for c: Array in cols:
		var b := Kit.button(c[0], func() -> void:
			_dim = c[1]
			_refill(), 17)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		gr.add_child(b)
	var l: Array = s.cast.duplicate()
	if s.cast[0].st.has(_dim):
		l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.st[_dim] > b.st[_dim])
	for p: RefCounted in l:
		for c: Array in cols:
			if c[1] == "":
				gr.add_child(Kit.label(p.apelido, 21, Kit.WHITE if p.in_house() else Color("6b769e"), Kit.HEAD))
			else:
				var n := Kit.label(Archive.num(int(p.st[c[1]])), 19, Kit.GOLD if c[1] == _dim else Kit.SOFT, Kit.MONO)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				gr.add_child(n)
	_body.add_child(Kit.scroll(gr))
	if _dim in ["", "dias"] or not s.cast[0].st.has(_dim):
		_dim = "afinidade"


# ------------------------------------------------------------------ agenda, produção, menu, retrospectiva

func _p_calendario() -> void:
	var v := Kit.vbox(6)
	var last := -1
	for a: Dictionary in s.agenda.slice(0, 26):
		if a["etapa"] == "fim_festa":
			continue
		var d := int(a["abs"] / 1440.0) + 1
		if d != last:
			v.add_child(Kit.label("DIA %d%s" % [d, " (HOJE)" if d == s.day() else ""], 22, Kit.GOLD, Kit.TITLE))
			last = d
		var h := _row()
		h.add_child(Kit.label(Kit.clock(fmod(a["abs"], 1440.0)), 20, Kit.CYAN, Kit.MONO))
		h.add_child(Kit.label(Defs.db().regras["etapas"].get(a["etapa"], a["etapa"]), 20))
		if a["etapa"] == "eliminacao" and not hud.secret() and a["k"] >= 0:
			h.add_child(Kit.label({0: "paredão falso", 1: "sai uma pessoa"}.get(s.plan[a["k"]], "saem %d" % s.plan[a["k"]]), 16, Kit.RED))
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))


func _p_producao() -> void:
	## Poderes da direção: a casa reage, mas ninguém recebe ordem de sentir nada.
	var v := Kit.vbox(8)
	v.add_child(Kit.label("Orçamento: R$ %s mil.  Audiência de ontem: %s." % [budget(), str(s.audience.ratings[-1]).replace(".", ",") if not s.audience.ratings.is_empty() else "ainda não medida"], 20, Kit.GOLD, Kit.HEAD))
	v.add_child(Kit.label("Chamar ao confessionário", 20, Kit.CYAN, Kit.HEAD))
	var fl := HFlowContainer.new()
	for o: int in s.inside:
		fl.add_child(Kit.button(nm(o), func() -> void: _call(o), 16))
	v.add_child(fl)
	v.add_child(Kit.label("Surpresas (entram agora)", 20, Kit.CYAN, Kit.HEAD))
	var f2 := HFlowContainer.new()
	for d: Dictionary in Defs.db().regras["dinamicas"]:
		var b := Kit.button("%s  R$ 40 mil" % d["nome"], func() -> void:
			if _pay(40):
				s.flags["dinamica"] = d
				_now("dinamica"), 16)
		b.tooltip_text = d["texto"]
		f2.add_child(b)
	v.add_child(f2)
	v.add_child(Kit.label("Tema da próxima festa", 20, Kit.CYAN, Kit.HEAD))
	var f3 := HFlowContainer.new()
	for d: Dictionary in Defs.db().regras["festas"]:
		f3.add_child(Kit.button(d["nome"], func() -> void:
			s.flags["festa_tema"] = d
			hud.notice("Próxima festa: " + d["nome"], Kit.PINK), 16, Color(d["cores"][0])))
	v.add_child(f3)
	var f4 := Kit.hbox(8)
	f4.add_child(Kit.button("Dar uma festa agora  R$ 80 mil", func() -> void:
		if s.party == "" and _pay(80): _now("festa"), 18, Kit.PINK))
	f4.add_child(Kit.button("Roda da Verdade agora  R$ 20 mil", func() -> void:
		if _pay(20): _now("roda_verdade"), 18, Kit.PINK))
	f4.add_child(Kit.button("Mandar comida boa  R$ 15 mil", func() -> void:
		if _pay(15):
			s.basic.clear()
			s.comida_pronta = 1.0
			for o: int in s.inside: s.cast[o].feel(0, 0.2, "festa")
			hud.notice("A despensa encheu", Kit.GREEN), 18))
	v.add_child(f4)
	v.add_child(Kit.label("Regras da edição", 20, Kit.CYAN, Kit.HEAD))
	for x: Array in [["voto_aberto", "Votação sempre aberta"], ["contragolpe", "Contragolpe do mais votado"], ["bate_volta", "Bate e volta"], ["castigo", "Castigo da semana"], ["alcool", "Bebida nas festas"], ["adulto", "Conteúdo adulto (palavrão, brigas pesadas, noites do casal)"], ["quarto_secreto", "Quarto secreto no paredão falso"], ["desistencia", "Podem desistir"]]:
		var c := CheckButton.new()
		c.text = x[1]
		c.focus_mode = FOCUS_NONE
		c.button_pressed = bool(s.cfg[x[0]])
		c.toggled.connect(func(on: bool) -> void: s.cfg[x[0]] = on)
		v.add_child(c)
	_body.add_child(Kit.scroll(v))


func budget() -> int:
	return int(s.flags.get("caixa", 600)) + int(s.audience.ratings.reduce(func(a: float, b: float) -> float: return a + b, 0.0) * 1.2) if g.mode != "sandbox" else 99999


func _pay(k: int) -> bool:
	if budget() < k:
		hud.notice("O orçamento não cobre", Kit.RED)
		return false
	s.flags["caixa"] = int(s.flags.get("caixa", 600)) - k
	return true


func _now(etapa: String) -> void:
	if s.cer.active:
		hud.notice("Espere a cerimônia terminar", Kit.GOLD)
		return
	s.agenda.push_front({"abs": s.now + 0.5, "etapa": etapa, "k": -1})
	close()


func _call(o: int) -> void:
	var p: RefCounted = s.cast[o]
	if p.busy or p.conv >= 0 or p.act.get("id", "") == "dormir":
		hud.notice(p.apelido + " não pode vir agora", Kit.GOLD)
		return
	var e: Dictionary = s.confess(p, true)
	Kit.clear(_body)
	var h := Kit.hbox(18)
	h.add_child(hud.face(o, 190, Kit.PINK))
	var v := Kit.vbox(8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(Kit.label(p.apelido.to_upper() + " NO CONFESSIONÁRIO", 26, Kit.GOLD, Kit.TITLE))
	v.add_child(Kit.label(str(e["d"].get("pergunta", "")), 20, Kit.CYAN, Kit.BODY, true))
	for t: String in e["d"].get("txt", []):
		v.add_child(Kit.label(t, 22, Kit.WHITE, Kit.BODY, true))
	h.add_child(v)
	_body.add_child(h)
	_body.add_child(Kit.button("Voltar", _refill, 18))
	g.audio.say(" ".join(e["d"].get("txt", []).slice(0, 2)), p.voz, p.emotion())


func _p_menu() -> void:
	g.audio.play("clique")
	var v := Kit.vbox(12)
	for x: Array in [["Continuar", close], ["Salvar", func() -> void:
			var ok: bool = g.save("temporada_%d" % s.seed_v)
			hud.notice("Temporada salva" if ok else "Não consegui salvar", Kit.GREEN if ok else Kit.RED)
			close()], ["Gráficos: " + GraphicsQuality.label(GraphicsQuality.current_id()), func() -> void:
			GraphicsQuality.set_level(GraphicsQuality.next_id(GraphicsQuality.current_id()))
			GraphicsQuality.apply(g.get_viewport(), g.house)
			_refill()], ["Tela cheia", func() -> void:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN],
			["Voz do Windows: " + ("ligada" if g.audio.tts else "desligada"), func() -> void:
			g.audio.tts = not g.audio.tts
			_refill()], ["Salvar e ir ao menu", func() -> void:
			g.save("auto")
			g.open_menu.call_deferred()]]:
		v.add_child(Kit.button(x[0], x[1], 24, Kit.PINK if x[0] == "Continuar" else Color(0, 0, 0, 0)))
	_body.add_child(v)


func _p_retrospectiva() -> void:
	var v := Kit.vbox(12)
	if s.champion >= 0:
		var h := Kit.hbox(24)
		h.add_child(hud.face(s.champion, 230, Kit.GOLD))
		var x := Kit.vbox(4)
		x.add_child(Kit.label(("CAMPEÃ" if s.cast[s.champion].sexo == "f" else "CAMPEÃO") + " DE " + g.programa.to_upper(), 24, Kit.GOLD, Kit.TITLE))
		x.add_child(Kit.label(s.cast[s.champion].nome.to_upper(), 56, Kit.WHITE, Kit.TITLE))
		x.add_child(Kit.label("%d dias, %d paredões, %s seguidores" % [s.day(), s.cast[s.champion].st["paredoes"], Archive.num(s.cast[s.champion].st["seguidores"])], 22, Kit.SOFT))
		h.add_child(x)
		v.add_child(h)
	v.add_child(Kit.label("A CORRIDA PELA PREFERÊNCIA", 26, Kit.CYAN, Kit.TITLE))
	var ids: Array = [s.champion] if s.champion >= 0 else []
	for o: Dictionary in s.out_order.slice(-6):
		if not o["id"] in ids: ids.append(o["id"])
	v.add_child(chart(ids, 260))
	v.add_child(Kit.label("AS HISTÓRIAS DA EDIÇÃO", 26, Kit.PINK, Kit.TITLE))
	var l: Array = s.story.arcs.duplicate()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["caps"].size() > b["caps"].size())
	l = l.slice(0, 12)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ini"] < b["ini"])
	for a: Dictionary in l:
		v.add_child(Kit.label("Dia %d. %s: %s" % [a["ini"], a["titulo"], a["caps"][-1]["txt"]], 19, Kit.WHITE, Kit.BODY, true))
	v.add_child(Kit.label("SEIS MESES DEPOIS", 26, Kit.GOLD, Kit.TITLE))
	for x: Dictionary in Archive.afterlife(s):
		var h := _row()
		h.add_child(hud.face(x["id"], 48))
		h.add_child(Kit.label(x["txt"], 19, Kit.WHITE, Kit.BODY, true))
		v.add_child(h.get_parent())
	_body.add_child(Kit.scroll(v))
	var b := Kit.hbox(10)
	b.add_child(Kit.button("Nova temporada", func() -> void: g.open_menu.call_deferred(), 22, Kit.PINK))
	_body.add_child(b)
