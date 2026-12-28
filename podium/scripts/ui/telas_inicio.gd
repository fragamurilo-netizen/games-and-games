class_name TelasInicio
extends RefCounted
## Abertura, menu principal, opções, acessibilidade, controles e créditos. `g` é o jogo (core/game.gd), que cuida da
## navegação; aqui só se desenha.

const M := Ui.M
const INK := Brand.INK


## Abertura: as três raias correm até formar o P, o nome sai de trás dele e a luz do estúdio acende.
static func title(g: Node, h: Hud) -> void:
	var t: float = g.t
	h.grad(Rect2(0, 0, h.W, h.H * 0.7), Color(INK, 0.75), Color(INK, 0), true)
	var hh := minf(168.0, h.W * 0.72 * 150.0 / Brand.width("marca", 150.0))
	var full := Brand.width("marca", hh)
	var sym := hh * 126.0 / 150.0
	var u := clampf(t / 1.1, 0.0, 1.0)
	var v := Hud.ease_out(clampf((t - 0.85) / 0.6, 0.0, 1.0))
	if Hud.calm:
		u = 1.0
		v = 1.0
	var x := h.W * 0.5 - lerpf(sym, full, v) * 0.5
	var y := h.H * 0.16
	Ui.draw_mark(h, Vector2(x, y), hh, u)
	if v > 0.0:
		h.al = v
		h.art("nome", Vector2(x + 142.0 * hh / 150.0 - 40.0 * (1.0 - v), y), hh * 114.0 / 150.0)
		h.al = 1.0
	if t > 1.3 or Hud.calm:
		h.al = clampf((t - 1.3) * 2.0, 0, 1) if not Hud.calm else 1.0
		h.text(Vector2(h.W * 0.5, y + hh + 44), "Jogos Mundiais 2028", 30, Hud.WHITE, "titulo", 0, 5)
		h.grad(Rect2(0, h.H - 220, h.W, 220), Color(INK, 0), Color(INK, 0.92), true)
		h.text(Vector2(h.W - M, h.H - 42), "Podium  " + str(ProjectSettings.get_setting("application/config/version")), 18, Hud.DIM, "numero", 1, 3)
		var s := "{ok} para começar"
		if not Hud.calm:
			h.al *= 0.82 + 0.18 * cos(t * 3.0)
		h.hint_at(Vector2(h.W * 0.5 - h.hint_w(s, 28.0) * 0.5, h.H - 84), s, 28.0)
		h.al = 1.0


static func menu(g: Node, h: Hud) -> void:
	var w := minf(h.W*0.455,714.0)
	Ui.veil(h,M+w+118.0,0.95)
	var x := M + Ui.enter(h,g.t,0)
	h.art("marca",Vector2(x,48),66)
	var on: bool = not g.games().is_empty()
	var it := items(g)
	var active: Array = it[g.sel]
	if str(active[0]) != g._said:
		g._said = active[0]
		Hud.speak("%s. %s" % [active[0],active[1]])
	var groups := {0:"JOGOS MUNDIAIS 2028",3:"COMPETIR",6:"DELEGAÇÃO",9:"SISTEMA"}
	var y := 136.0
	var header := 35.0
	var rh := minf(76.0,(h.H-y-164.0-4.0*header)/float(it.size()))
	var size := clampf(rh*0.51,23.0,35.0)
	for i in it.size():
		if groups.has(i):
			h.text(Vector2(M,y+19),groups[i],18,Brand.GOLD,"titulo",-1)
			var line := M+h.text_w(groups[i],18,"titulo")+20
			h.draw_rect(Rect2(line,y+19,w+M-line,1),Color(Hud.WHITE,0.17))
			y += header
		var dx := Ui.enter(h,g.t,mini(i+1,6))
		var r := Rect2(M-14,y+1,w+14,rh-3)
		var hot: bool = i == g.sel
		if hot:
			Ui.pick(h,"menu",r,10)
		h.clickables.append([r,str(i)])
		var c := INK if hot else Hud.WHITE
		var cy := r.get_center().y
		h.icon(it[i][2],Vector2(M+15+dx,cy),size*0.86,c if hot else Color(Hud.WHITE,0.74))
		h.text(Vector2(M+56+dx,cy),it[i][0],size,c,"cartaz",-1,0,w-119)
		if hot:
			h.text(Vector2(M+w-24,cy),"›",size+6,c,"titulo",1)
		y += rh
	h.al = 1.0
	h.para(Vector2(M,y+17),active[1],21,w,Hud.DIM.lightened(0.28))
	if on:
		_campaign(g,h)
	if h.W/h.H > 1.55:
		var tip := "%d ESPORTES     /     %d PROVAS     /     %d DELEGAÇÕES" % [DB.collections.get("esportes",{}).size(),DB.sports.size(),DB.ordem.size()]
		var tw := h.text_w(tip,19,"titulo")
		h.slab(Rect2(h.W-M-tw-44,54,tw+44,44),Color(INK,0.82),10)
		h.text(Vector2(h.W-M-22,76),tip,19,Hud.WHITE,"titulo",1)
	Ui.foot(h,"{up}{down} escolhe     {ok} entra")


static func items(g: Node) -> Array:
	var on: bool = not g.games().is_empty()
	return [["Os Jogos", "Continue a campanha: dia %d de %d" % [mini(int(g.games()["dia"]) + 1, g.DAYS), g.DAYS] if on else "Escolha um país e dispute o quadro de medalhas em %d dias" % g.DAYS, "jogos", "jogos"],
		["Comitê", "Convoque a delegação e distribua o tempo de treino dos Jogos", "jogos", "comite"],
		["Vida de atleta", _vida_txt(), "carreira", "vida"],
		["Prova livre", "Qualquer uma das %d provas, de %d esportes" % [DB.sports.size(), g.filters().size() - 1], "livre", "livre"],
		["Duelo local", "Duas pessoas se alternam no mesmo controle", "livre", "local"],
		["Duelo online", "Jogue uma prova simultânea com um amigo em outro PC", "livre", "rede"],
		["Meus atletas", "Crie, edite e escolha quem vai representar seu país nas provas", "Atletismo", "atletas"],
		["Almanaque", "Consulte perfis, marcas e históricos de todas as delegações", "Atletismo", "atlas"],
		["Medalhas e recordes", "Suas medalhas, suas marcas e as campanhas que você já terminou", "recordes", "recordes"],
		["Opções", "Dificuldade, imagem, som, controles e acessibilidade", "opcoes", "opcoes"],
		["Sair", "Fecha o jogo. O progresso já está salvo", "sair", "sair"]]


static func _vida_txt() -> String:
	var v: Dictionary = Save.d.get("vida", {})
	if v.is_empty():
		return "Uma pessoa, uma prova, doze anos: seletivas, circuito, Mundiais e três edições dos Jogos"
	return "%s, temporada %d" % [Person.full(v["p"]), v["ano"]] if not v["fim"] else "%s encerrou a carreira. Reveja ou comece outra" % Person.full(v["p"])


## Posição de um item do menu pelo nome interno.
static func lugar(g: Node, chave: String) -> int:
	var l := items(g)
	for i in l.size():
		if l[i][3] == chave:
			return i
	return 0


## Campanha em andamento, no canto de baixo à direita.
static func _campaign(g: Node, h: Hud) -> void:
	var cod := str(g.games()["pais"])
	var w := 430.0
	var x := h.W - M - w
	var y := h.H - 200.0
	h.slab(Rect2(x, y, w, 118), Color(INK, 0.90), 20)
	h.flag(cod, Rect2(x + 22, y + 22, 68, 51))
	h.text(Vector2(x + 108, y + 36), Person.country(cod)["nome"], 32, Hud.WHITE, "destaque", -1, 0, w - 130)
	var m: Array = [0, 0, 0]
	var pos := 0
	var l: Array = g.medals()
	for i in l.size():
		if l[i][0] == cod:
			m = [l[i][1], l[i][2], l[i][3]]
			pos = i + 1
	h.text(Vector2(x + 108, y + 66), "%dº no quadro" % pos if pos > 0 else "Ainda sem medalhas", 20, Hud.DIM, "texto_forte", -1, 0, w - 310)
	for k in 3:
		h.medal(Vector2(x + w - 178 + k * 60, y + 62), k, 12)
		h.text(Vector2(x + w - 160 + k * 60, y + 63), str(int(m[k])), 24, Hud.WHITE, "numero", -1)
	days(h, Rect2(x + 22, y + 92, w - 44, 8), int(g.games()["dia"]), g.DAYS)


## Os dias dos Jogos, como as marcas de uma pista.
static func days(h: Hud, r: Rect2, day: int, n: int) -> void:
	var w := (r.size.x + 5.0) / n
	for i in n:
		h.draw_rect(Rect2(r.position.x + i * w, r.position.y, w - 5, r.size.y), Color(Hud.GOLD if i < day else (Hud.CHALK if i == day else Color(1, 1, 1, 0.18)), h.al if i <= day else 0.18 * h.al))


# ------------------------------------------------------------------ opções

const SECT := {"Jogo": "jogo", "Transmissão": "video", "Placar": "recordes", "Tela": "video", "Imagem": "video", "Som": "som", "Mais": "opcoes", "Ajuda para jogar": "acesso", "Ver e ouvir": "som"}


## A saída é a janela real, que pode ser menor que o tamanho solicitado.
## A escala varia com o tempo de GPU. Não usar o perfil salvo como medição.
static func _display_info(h: Hud) -> void:
	var output := DisplayServer.window_get_size()
	var scene := Gfx.scene_size(output)
	var x := h.W - M
	var room := h.W - 2.0 * M - 350.0
	var aa := Gfx.aa_label()
	var summary := "Saída %d × %d    ·    Cena ≈ %d × %d    ·    %d%%    ·    %s" % [
		output.x,output.y,scene.x,scene.y,roundi(100.0 * Gfx.scale),aa]
	h.text(Vector2(x,65),summary,22,Hud.WHITE,"texto_forte",1,0,room)
	var gpu := RenderingServer.get_video_adapter_name()
	var method := "Forward+" if RenderingServer.get_current_rendering_method() == "forward_plus" else "Compatibilidade"
	h.text(Vector2(x,96),"%s    ·    %s    ·    F3 desempenho" % [gpu,method],18,Hud.DIM,"texto",1,0,room)


## Explique o resultado efetivo mesmo quando o jogador está guardando
## uma escolha que só se aplica em outro modo.
static func option_note(key: String) -> String:
	var top := Gfx.max_scale()
	match key:
		"janela_px":
			if Save.opt("full"):
				return "Escolha guardada para o modo janela"
		"fps", "escala_min":
			if Gfx.reconstruction in [Gfx.FSR_NATIVE,Gfx.FSR_FAST]:
				return "Escala fixa neste modo do FSR 2"
			if Gfx.target > 0:
				var limit: int = Gfx.LIMITS[clampi(int(Save.opt("limite")),0,Gfx.LIMITS.size()-1)]
				if limit > 0 and limit < Gfx.target:
					return "O limite de %d fps fica abaixo da meta" % limit
				return "Faixa efetiva de %d%% a %d%%" % [roundi(100*Gfx.min_scale(top)),roundi(100*top)]
			if key == "escala_min":
				return "Ative a resolução automática para usar"
		"reconstrucao":
			if RenderingServer.get_current_rendering_method() != "forward_plus":
				return "Só o modo espacial está disponível"
			if Gfx.reconstruction == Gfx.SUPERSAMPLE and top <= 1.0:
				return "Saída já no teto de pixels. TAA ativo"
			return "Em uso agora  ·  " + Gfx.aa_label()
		"msaa":
			if Gfx.reconstruction != 0:
				return "Escolha guardada para o modo Espacial"
			return "Em uso agora  ·  " + Gfx.aa_label()
		"escala_3d":
			if Gfx.reconstruction in Gfx.FIXED_SCALES:
				return "Este modo define o teto em %d%%" % roundi(100.0 * top)
		"nitidez_fsr":
			if RenderingServer.get_current_rendering_method() != "forward_plus":
				return "Requer Forward+"
			if Gfx.reconstruction not in Gfx.FSR_METHODS and Gfx.scale >= 0.99:
				return "Sem ampliação por FSR neste instante"
		"perfil_cor", "borrao":
			if Gfx.level < Gfx.ALTA:
				return "Requer qualidade Alta ou superior"
		"ar", "reflexo", "luz":
			if RenderingServer.get_current_rendering_method() != "forward_plus":
				return "Requer Forward+"
			return "Aplicado na próxima prova"
	return ""


static func options(g: Node, h: Hud, title: String, ic: String, L: Array, bt: Array) -> void:
	Ui.shade(h, 0.90)
	var top := Ui.head(h, title, "", ic)
	var on_opt: bool = g.sel < L.size()
	var sec: String = L[g.sel][4] if on_opt else "Mais"
	var video := sec in ["Tela", "Imagem"]
	if video:
		_display_info(h)
	top += _sections(g, h, L, top)
	var w := minf(820.0, h.W * 0.55)
	var bottom := h.H - 100.0
	var rh := 48.0
	var n := L.size() + bt.size()
	# lugar de cada linha, com o nome da seção antes da primeira
	var ys: Array = []
	var y := 0.0
	var last := ""
	for i in n:
		var sc: String = L[i][4] if i < L.size() else "Mais"
		if sc != last:
			y += 44.0 if i > 0 else 34.0
			last = sc
		ys.append(y)
		y += rh
	var room := bottom - top
	var want := clampf(float(ys[g.sel]) - room * 0.5, 0.0, maxf(0.0, y - room))
	var off := h.glide("opt" + title, want, 16.0)
	var ps := Rect2(M - 20, top + float(ys[g.sel]) - off, w + 20, rh - 3)
	if ps.position.y > top - 40.0 and ps.end.y < bottom + 20.0:
		Ui.pick(h, "o" + title, ps)
	last = ""
	for i in n:
		var yy := top + float(ys[i]) - off
		var sc: String = L[i][4] if i < L.size() else "Mais"
		h.al = clampf((yy - top + 14.0) / 24.0, 0, 1) * clampf((bottom + 6.0 - yy - rh * 0.6) / 30.0, 0, 1)
		if sc != last:
			last = sc
			h.text(Vector2(M, yy - 17), sc, 19, Hud.GOLD, "texto_forte", -1)
		if h.al < 0.02:
			continue
		var on: bool = i == g.sel
		var r := Rect2(M - 20, yy, w + 20, rh - 3)
		var c := Ui.row(h, r, on, str(i))
		h.text(Vector2(M, yy + 23), L[i][0] if i < L.size() else bt[i - L.size()], 25, c, "texto_forte", -1, 0, w * 0.54)
		if i < L.size():
			_value(g, h, L[i], r, c, on)
	h.al = 1.0
	Ui.scroll(h, M + w + 14, top, room, int(off), int(room), int(y))
	# explicação do item, à direita
	var x := M + w + (54.0 if h.W < 1400.0 else 80.0)
	var pw := h.W - x - M
	var note := option_note(L[g.sel][1]) if video else ""
	# Com a fonte grande, o ícone fica ao lado do título e devolve altura às alternativas.
	var compact := room < 515.0 or video
	var inset := 44.0 if compact else 0.0
	var title_y := top + (24.0 if compact else 128.0)
	h.icon(SECT.get(sec, "opcoes"), Vector2(x + 16, title_y) if compact else Vector2(x + 40, top + 50), 32 if compact else 80, Hud.GOLD)
	h.text(Vector2(x + inset, title_y), L[g.sel][0] if on_opt else bt[g.sel - L.size()], 32, Hud.WHITE, "destaque", -1, 0, pw - inset)
	var text: String = L[g.sel][5] if on_opt else BT_TXT.get(bt[g.sel - L.size()], "")
	var used := h.para(Vector2(x, title_y + 28), text, 19 if room < 515.0 else 22, pw, Hud.DIM.lightened(0.2))
	if note != "":
		h.text(Vector2(x,title_y + 46 + used),note,19,Hud.GOLD,"texto_forte",-1,0,pw)
		used += 36.0
	if on_opt:
		_choices(h, L[g.sel], Rect2(x, title_y + (40.0 if compact else 52.0) + used, pw, 0), bottom)
	Ui.foot(h, "{l}{r} seção     {left}{right} muda     {back} volta")
	var say: String = "%s, %s" % [L[g.sel][0], g.opt_text(L[g.sel])] if on_opt else str(bt[g.sel - L.size()])
	if say != g._said:
		g._said = say
		Hud.speak(say if note == "" else say + ". " + note)


## Todos os valores da opção escolhida, com o atual marcado. Dá para clicar direto no que se quer.
static func _choices(h: Hud, o: Array, at: Rect2, bottom: float) -> void:
	if not o[2] in ["l", "b"]:
		return
	var names: Array = o[3] if o[2] == "l" else ["Não", "Sim"]
	var now := int(Save.opt(o[1]))
	var room := bottom - at.position.y
	var columns := 2 if room < 36.0 * names.size() and names.size() > 3 else 1
	var rows := ceili(float(names.size()) / columns)
	var rh := minf(46.0, room / rows)
	var width := minf(430.0, (at.size.x + 8.0) / columns - 8.0)
	var inset := 30.0 if columns > 1 else 44.0
	for i in names.size():
		var r := Rect2(at.position.x + (width + 8.0) * (i % columns), at.position.y + rh * floorf(float(i) / columns), width, rh - 5.0)
		var on := i == now
		h.slab(r, Color(Brand.INK2, 0.90 if on else 0.55), 8)
		var pin := Vector2(r.position.x + inset * 0.5, r.get_center().y)
		h.draw_arc(pin, 7.0, 0.0, TAU, 24, Hud.GOLD if on else Color(Hud.WHITE,0.42), 1.8, true)
		if on:
			h.draw_circle(pin, 4.0, Hud.GOLD, true, -1, true)
		h.text(Vector2(r.position.x + inset, r.get_center().y), names[i], minf(22.0, rh * 0.62), Hud.WHITE if on else Hud.DIM.lightened(0.2), "texto_forte", -1, 0, width - inset - 12)
		h.clickables.append([r, "val%d" % i])


## Faixa com as seções da lista: pula direto para o assunto. Devolve a altura que ocupou.
static func _sections(g: Node, h: Hud, L: Array, top: float) -> float:
	var names: Array = g.opt_sections(L)
	if names.size() < 3:
		return 0.0
	var now: String = L[g.sel][4] if g.sel < L.size() else ""
	var x := M - 20.0
	var cw := minf(186.0, (h.W - 2.0 * M + 40.0) / names.size())
	for i in names.size():
		var r := Rect2(x + cw * i, top - 8.0, cw - 6.0, 40.0)
		var on: bool = names[i] == now
		h.slab(r, Hud.GOLD if on else Color(Brand.INK2, 0.80), 8)
		h.text(r.get_center(), names[i], 20, Brand.INK if on else Hud.WHITE, "texto_forte", 0, 0, cw - 20.0)
		h.clickables.append([r, "sec%d" % i])
	return 52.0


const BT_TXT := {"Restaurar padrão": "Volta todas as opções desta tela ao que vem com o jogo. Recordes, atletas e botões ficam como estão.", "Controles e botões": "Troque teclas e botões, a vibração e a resposta das alavancas.", "Acessibilidade": "Ajudas de ritmo e de leitura: velocidade, tempo para apertar, contraste, cores, legendas e voz.",
	"Créditos": "Quem fez o que o jogo usa, e com qual licença.", "Voltar": "As mudanças já estão salvas."}


## Valor da opção: barra para volume e sensibilidade, texto com setas para o resto.
static func _value(g: Node, h: Hud, o: Array, r: Rect2, c: Color, on: bool) -> void:
	var y := r.get_center().y + 1
	var x1 := r.end.x - 22.0
	if o[2] in ["v", "m"]:
		var v := float(Save.opt(o[1]))
		var u := v if o[2] == "v" else (v - 0.3) / 1.7
		h.text(Vector2(x1, y), g.opt_text(o), 24, c, "numero", 1)
		var bw := minf(180.0,r.size.x * 0.44 - 112.0)
		var b := Rect2(x1 - 78 - bw, y - 4, bw, 7)
		h.draw_rect(b, Color(c, 0.22 * h.al))
		h.draw_rect(Rect2(b.position, Vector2(bw * clampf(u, 0, 1), 7)), Color(c, h.al))
		return
	var tx: String = g.opt_text(o)
	var space := r.size.x * 0.44 - (80.0 if on else 36.0)
	var tw := minf(space,h.text_w(tx, 24, "destaque"))
	if on:
		h.arrow(Vector2(x1 - 6, y), "▶", 8, c)
		h.text(Vector2(x1 - 26, y), tx, 24, c, "destaque", 1, 0, space)
		h.arrow(Vector2(x1 - 46 - tw, y), "◀", 8, c)
		# O restante da linha avança. A seta esquerda precisa prevalecer
		# sobre a área de clique da linha, inclusive nas listas numéricas.
		h.clickables.append([Rect2(x1 - 65 - tw,r.position.y,40.0,r.size.y),"op_anterior"])
	else:
		h.text(Vector2(x1, y), tx, 24, c, "destaque", 1, 0, space)


# ------------------------------------------------------------------ controles

static func pads(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.90)
	var nm := Ctl.pad_name()
	var top := Ui.head(h, "Controles e botões", nm if nm != "" else "Nenhum controle ligado. Dá para mudar os botões mesmo assim.", "jogo") + 8.0
	var na := Ctl.ACTIONS.size()
	var np: int = g.PAD_OPTS.size()
	var rh := clampf((h.H - top - 190.0) / (na + np), 38.0, 46.0)
	var w := minf(980.0, h.W - 2 * M)
	var cx: Array = pad_cols(h)
	h.text(Vector2(cx[0], top + 6), "Teclado", 20, Hud.GOLD, "texto_forte")
	h.text(Vector2(cx[1], top + 6), "Controle", 20, Hud.GOLD, "texto_forte")
	var gap := 12.0
	var sel: int = g.sel
	var e := na + np
	var say := ""
	# em tela baixa a lista anda junto com a escolha
	var room := h.H - 108.0 - top - 26.0
	var tall := e * rh + gap + 64.0
	var y0 := top + 26.0 - h.glide("padoff", clampf(minf(sel, e) * rh - room * 0.5, 0.0, maxf(0.0, tall - room)), 16.0)
	if sel < e:
		Ui.pick(h, "pads", Rect2(M - 20, y0 + sel * rh + (gap if sel >= na else 0.0), w + 20, rh - 3))
	for i in e:
		var r := Rect2(M - 20, y0 + i * rh + (gap if i >= na else 0.0), w + 20, rh - 3)
		if r.position.y < top + 14.0 or r.end.y > h.H - 92.0:
			continue
		var on := i == sel
		var c := Ui.row(h, r, on, str(i))
		var y := r.get_center().y + 1
		if i < na:
			var act: String = Ctl.ACTIONS[i]
			if on and Hud.voice:
				var keyboard: bool = g.pcol == 0
				var value: String = Ctl.key_name(Ctl.keys[act][0]) if keyboard else Ctl.pad_glyph(int(Ctl.pads[act]))["t"]
				if not Ctl.bind.is_empty():
					value = "Aperte a tecla nova" if keyboard else "Aperte o botão novo"
				say = "%s. %s. %s" % [g.ACT_NAMES[act], "Teclado" if keyboard else "Controle", value]
			h.text(Vector2(M, y), g.ACT_NAMES[act], 23, c, "texto_forte", -1)
			for k in 2:
				var p := Vector2(cx[k], y)
				if on and k == g.pcol:
					h.frame(Rect2(p.x - 88, r.position.y + 2, 176, r.size.y - 4), INK, 2, 8)
				if Ctl.bind.get("act", "") == act and k == g.pcol:
					h.text(p, "aperte...", 21, INK, "texto_forte")
					continue
				var gl := {"k": "tecla", "t": Ctl.key_name(Ctl.keys[act][0])} if k == 0 else Ctl.pad_glyph(int(Ctl.pads[act]))
				h.glyph(p - Vector2(h.glyph_w(gl, 28) * 0.5, 0), gl, 28)
		else:
			var o: Array = g.PAD_OPTS[i - na]
			h.text(Vector2(M, y), o[0], 23, c, "texto_forte", -1)
			var v: Variant = Save.opt(o[1])
			var s := ""
			match str(o[2]):
				"b": s = "Sim" if v else "Não"
				"i": s = ["Automático", "Xbox", "PlayStation", "Nintendo"][int(v)]
				"v": s = "%d%%" % int(round(float(v) * 100)) if float(v) > 0.0 else "Desligada"
				_: s = "%d%%" % int(round(float(v) * 100))
			if on and Hud.voice:
				say = "%s. %s" % [o[0], s]
			h.text(Vector2(r.end.x - 22, y), s, 24, c, "destaque", 1)
	var by := y0 + e * rh + gap + 14
	if by + 50.0 < h.H - 70.0:
		Ui.button(h, Rect2(M - 20, by, 300, 50), "Restaurar padrão", sel == e, str(e))
		Ui.button(h, Rect2(M + 296, by, 190, 50), "Voltar", sel == e + 1, str(e + 1))
	if sel >= e:
		say = "Restaurar padrão" if sel == e else "Voltar"
	if Hud.voice and say != "" and say != g._said:
		g._said = say
		Hud.speak(say)
	Ui.foot(h, "{ok} troca o botão     {left}{right} muda     {back} volta" if Ctl.bind.is_empty() else ("Aperte o botão novo no controle" if g.pcol == 1 else ("Aperte a tecla nova no teclado, ou qualquer botão do controle para cancelar" if Ctl.pad else "Aperte a tecla nova. Esc cancela")))


static func pad_cols(h: Hud) -> Array:
	var w := minf(980.0, h.W - 2 * M)
	return [M + w * 0.56, M + w * 0.82]


static func credits(g: Node, h: Hud) -> void:
	Ui.shade(h, 0.92)
	h.art("marca", Vector2(M, 56), 62)
	var top := 168.0
	var cols := 2 if h.W > 1100 else 1
	var cw := (h.W - 2 * M - 60.0 * (cols - 1)) / cols
	var sz := 21.0 if h.H > 760.0 else 18.0
	var y := top
	var c := 0
	for i in g.CREDITS.size():
		var q: Array = g.CREDITS[i]
		if cols == 2 and i == ceili(g.CREDITS.size() / 2.0):
			c = 1
			y = top
		h.al = 1.0
		var x := M + c * (cw + 60.0) + Ui.enter(h, g.t, i)
		h.text(Vector2(x, y + 10), q[0], sz + 4, Hud.WHITE, "destaque", -1)
		y += 30 + h.para(Vector2(x, y + 28), q[1], sz, cw, Hud.DIM.lightened(0.15)) + 22
	h.al = 1.0
	Ui.foot(h, "{back} volta")
