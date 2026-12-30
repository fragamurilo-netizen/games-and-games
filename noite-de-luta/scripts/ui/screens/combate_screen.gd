extends BaseScreen
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
## Combate: o site de MMA dentro do jogo (regras em Combate). Capa com a manchete da semana, todas
## as notícias, as matérias (com leitura), o peso por peso, as listas, as promessas, os
## aposentados e os bastidores. Os dois papéis abrem pelo Início.

const Desk := preload("res://scripts/ui/components/combate_desk.gd")
const Photo := preload("res://scripts/ui/components/combate_photo.gd")
const Media := preload("res://scripts/ui/components/combate_media.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const HATS := {"carreira": "Perfil da semana", "coletiva": "Coletiva", "perfil": "Perfil", "cinturao": "Cinturão", "resultado": "Resultado", "equipe": "Academia", "organizacao": "Liga", "aposentadoria": "Aposentadoria",
	"marco": "Marco", "olheiro": "Olheiro", "mercado": "Mercado", "rivalidade": "Rivalidade", "tv": "Contrato de TV", "premio": "Prêmios",
	"hall": "Hall da Fama", "categoria": "Categoria", "visual": "Visual", "meta": "Temporada", "apoio": "Cidade", "conquista": "Conquista",
	"noite": "A noite", "circuito": "Pelo mundo", "anuncio": "Luta marcada", "ranking": "Ranking", "baixa": "Fora da luta", "vida": "Vida", "liga": "Outras ligas", "dinheiro": "Dinheiro", "contrato": "Contrato",
	"antidoping": "Antidoping", "queixa": "Reclamação"}
const GOSSIP_HATS := {"fato": "Curiosidade", "fofoca": "Fofoca", "enquete": "Enquete"}
const TABS := [["capa", "Capa"], ["noticias", "Notícias"], ["videos", "Vídeos"], ["entrevistas", "Entrevistas"], ["fotos", "Fotos"],
	["materias", "Matérias"], ["redes", "Redes"], ["p4p", "Peso por peso"], ["ligas", "Outras ligas"],
	["listas", "Listas"], ["promessas", "Promessas"], ["aposentados", "Aposentados"], ["bastidores", "Bastidores"]]

var _tab := "capa"
var _news_mode := "todas"
var _news_count := 20
var _news_query := ""
var _feed_mode := "todas"
var _feed_count := 12
var _bout_filter := -1
var _fem := false
var _query := ""
var _page_size := 10
var _photo_query := ""
var _photo_id := -1
var _photo_limit := 12
var _scene := Photo.ARENA
## Matéria aberta para leitura (vazia = as abas).
var _art: Dictionary = {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Combate"
	_tab = String(p.get("tab", "capa"))
	_bout_filter = int(p.get("bout", -1))
	_feed_mode = String(p.get("mode", "todas"))
	_art = p.get("art", {})
	_photo_id = int(p.get("fid",-1))
	_scene = clampi(int(p.get("scene",0)),Photo.ARENA,Photo.STUDIO)
	max_content_width = 1380.0


func refresh() -> void:
	var w := world()
	if w == null:
		return
	Combate.ensure(w)
	screen_subtitle = (I18n.t("Simulação · %s") if RealWorld.is_real(w) else I18n.t("Edição de %s")) % GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	if not _art.is_empty():
		_reader(w, c, _art)
		return
	sections(TABS, _tab, _go)
	match _tab:
		"noticias":
			_news(w, c)
		"videos":
			c.add_child(Media.section(w))
			c.add_child(UIKit.button(I18n.t("Abrir CagePulse TV"),"GhostButton",UIManager.push.bind("highlights"),"play"))
		"fotos":
			_photos(w,c)
		"materias","entrevistas":
			_articles(w, c)
		"p4p":
			_p4p(w, c)
		"listas":
			_lists(w, c)
		"promessas":
			_prospects(w, c)
		"aposentados":
			_retired(w, c)
		"bastidores":
			_gossip(w, c)
		"redes":
			_social(w, c)
		"ligas":
			_leagues(w, c)
		_:
			_front(w, c)


static func _open(a: Dictionary) -> void:
	UIManager.push("combate", {"art": a})


func _go(key: String) -> void:
	_tab = key
	_query = ""
	_news_query = ""
	_page_size = 10
	_bout_filter = -1
	scroll().scroll_vertical = 0
	refresh()


## A coluna de notícias só aparece ao lado da manchete se as duas couberem.
## No celular a leitura continua na mesma ordem, sem separar foto e título.
func _columns(c: VBoxContainer, ratio := 1.22) -> Array[VBoxContainer]:
	if UILayout.columns_for(content_width(), 2) == 1:
		return [c,c]
	var pair := UIKit.hbox(20)
	var left := UIKit.vbox(16)
	var right := UIKit.vbox(16)
	for col in [left,right]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(col)
	left.size_flags_stretch_ratio = ratio
	c.add_child(pair)
	return [left,right]


func _front(w: GameWorld, c: VBoxContainer) -> void:
	var ed := Combate.latest(w)
	var arts: Array = ed.get("a",[])
	var cols := _columns(c,1.32)
	var main := cols[0]
	var side := cols[1]
	var wide := main != side
	if not arts.is_empty():
		main.add_child(Desk.cover(w,arts[0],_open.bind(arts[0]),wide))
		var latest := UIKit.vbox(3)
		var exclusive: Dictionary = {}
		for a: Dictionary in arts.slice(1):
			if a.k=="entrevista" and exclusive.is_empty():
				exclusive=a
			elif latest.get_child_count() < 3:
				latest.add_child(Desk.row(w,a,_open.bind(a),true))
		if latest.get_child_count() > 0:
			side.add_child(UIKit.section_header(I18n.t("Nesta edição"), I18n.t("Ver tudo"), _go.bind("materias")))
			side.add_child(latest)
		if not exclusive.is_empty():
			side.add_child(UIKit.section_header(I18n.t("Entrevista"),I18n.t("Ver todas"),_go.bind("entrevistas")))
			side.add_child(Desk.cover(w,exclusive,_open.bind(exclusive),true))
	var feature := Media.feature(w)
	if feature != null:
		main.add_child(UIKit.section_header(I18n.t("Vídeo em destaque"), I18n.t("Ver vídeos"), _go.bind("videos")))
		main.add_child(feature)
	var news := _news_rows(w,4)
	if not news.is_empty():
		main.add_child(UIKit.section_header(I18n.t("Últimas notícias"), I18n.t("Ver todas"), _go.bind("noticias")))
		main.add_child(UIKit.menu_group(news))
	var people := _lineup(w)
	if not people.is_empty():
		side.add_child(UIKit.section_header(I18n.t("Ensaio da semana"), I18n.t("Ver fotos"), _go.bind("fotos")))
		side.add_child(_strip(w,people.slice(0,3),3,true))
	var gs: Array = (ed.get("g",[]) as Array).slice(0,3)
	if not gs.is_empty():
		main.add_child(UIKit.section_header(I18n.t("Bastidores"),I18n.t("Ver todos"),_go.bind("bastidores")))
		main.add_child(UIKit.menu_group(gs.map(func(g: Dictionary) -> Control: return _gossip_row(w,g))))
	var top := Combate.p4p(w,false,5)
	if not top.is_empty():
		side.add_child(UIKit.section_header(I18n.t("Peso por peso"), I18n.t("Ver lista"), _go.bind("p4p")))
		var ranks := []
		for i in top.size():
			ranks.append(_rank_row(w,top[i],i,false))
		side.add_child(UIKit.menu_group(ranks))
	var profiles := _news_rows(w,2,true)
	if not profiles.is_empty():
		main.add_child(UIKit.section_header(I18n.t("Perfis"),I18n.t("Destaques do mundo"),UIManager.push.bind("rankings",{"spotlight":true})))
		main.add_child(UIKit.menu_group(profiles))
	if not arts.is_empty():
		main.add_child(UIKit.button(I18n.t("Salvar a capa"),"GhostButton",func():
			Moment.save(func() -> Control: return Moment.combate_cover(w),"combate"),"save"))
	side.add_child(UIKit.button("CagePulse TV","GhostButton",UIManager.push.bind("highlights"),"play"))


static func article_row(w: GameWorld, a: Dictionary) -> PanelContainer:
	return Desk.row(w,a,_open.bind(a))


## As respostas ficam separadas das perguntas e são congeladas na publicação.
func _reader(w: GameWorld, c: VBoxContainer, a: Dictionary) -> void:
	var people := Photo.subjects(w,a)
	var cols := _columns(c,1.40)
	var kind := String(HATS.get(a.k,"Notícia")) if a.get("brief",false) else Combate.kind_name(a.k)
	var left := cols[0]
	var right := cols[1]
	left.add_child(UIKit.colored("%s   /   %s   /   %s" % [kind.to_upper(),GameWorld.week_short(int(a.get("wk",w.week))),Desk.duration(a)],UIColors.ACCENT,"Caps",true))
	left.add_child(Desk.title(String(a.t),40,UIColors.TEXT))
	if not String(a.l).is_empty():
		left.add_child(UIKit.colored(String(a.l),UIColors.MUTED,"H3",true))
	var photo := Desk.picture(w,a,305,true,false)
	if not people.is_empty():
		var primary := people[0]
		left.add_child(Desk.tap(photo,I18n.t("Ver fotos de %s") % primary.display_name(),_album.bind(primary.id,Photo.scene_for(a)),Color.BLACK))
		var caption := primary.display_name()
		if people.size()>1 and Photo.is_pair(a):
			caption += "   /   "+people[1].display_name()
		left.add_child(UIKit.colored(caption,UIColors.MUTED,"Small",true))
	else:
		left.add_child(photo)
	for para: String in a.get("p",[]):
		var quote := para.begins_with("\"") or para.begins_with("“")
		left.add_child(UIKit.colored(para, UIColors.ACCENT if quote else UIColors.TEXT, "H3" if quote else "", true))
	for item: Dictionary in a.get("qa",[]):
		left.add_child(Desk.question(w.fighter(int(a.f[0])) if not a.get("f",[]).is_empty() else null,item))
	if a.has("poll") and people.size() >= 2:
		left.add_child(UIKit.separator())
		left.add_child(UIKit.label(I18n.t("Enquete do Combate"),"Caps"))
		var pa := int(a["poll"])
		left.add_child(UIKit.versus_row("", "%d%%" % pa, "%d%%" % (100 - pa), float(pa), float(100 - pa)))
	var b := w.bout(int(a.get("bout",-1)))
	var film: Control
	if b and Reel.playable(w,b):
		film = Media.feature(w,b.id,-1,a.get("cue",[]))
	elif not a.has("bout") and not people.is_empty() and not a.get("brief",false):
		film = Media.feature(w,-1,people[0].id)
	if film != null:
		right.add_child(film)
	_coverage(w,right,b,true,film!=null)
	if not people.is_empty():
		right.add_child(UIKit.section_header(I18n.t("Na matéria"),I18n.t("Ver fotos"),_album.bind(people[0].id,Photo.scene_for(a))))
		var rows := []
		for f: Fighter in people:
			rows.append(FightKit.fighter_row(w,f,UIManager.push.bind("fighter",{"id":f.id}),"%s · %s" % [f.record_text(), w.rank_text(f)]))
		right.add_child(UIKit.menu_group(rows))
	var related := []
	var others := []
	for story: Dictionary in Combate.articles(w):
		if story.t == a.t:
			continue
		if story.get("f",[]).any(func(fid): return a.get("f",[]).has(fid)):
			related.append(story)
		else:
			others.append(story)
		if related.size()==3:
			break
	related.append_array(others)
	if not related.is_empty():
		right.add_child(UIKit.section_header(I18n.t("Leia também")))
		for story: Dictionary in related.slice(0,3):
			right.add_child(Desk.row(w,story,_open.bind(story),true))


# --- Notícias --------------------------------------------------------------------------------

func _news_rows(w: GameWorld, limit: int, profiles := false) -> Array:
	var rows: Array = []
	for i in range(w.news.size() - 1, -1, -1):
		if rows.size() >= limit:
			break
		var item: Dictionary = w.news[i]
		if (item.get("kind", "") == "carreira") != profiles or (profiles and w.week - int(item.week) > 12):
			continue
		rows.append(_brief(w,item))
	return rows


## A nota do plantão guarda o texto da época e a lista dos envolvidos.
## Um par de nomes não identifica uma luta, especialmente em revanche.
func _brief(w: GameWorld, item: Dictionary) -> Control:
	var ids: Array = item.get("fighters",[])
	if ids.is_empty() or w.fighter(int(ids[0])) == null:
		return DashKit._news_row(w,item,HATS,true)
	var split := DashKit.headline_split(String(item.text))
	var story := {"brief":true, "k":String(item.kind),"wk":int(item.week),"f":ids,
		"t":split[0],"l":split[1],"p":[]}
	if String(story.t).is_empty():
		story.t = String(HATS.get(story.k,"Notícia"))
	return DashKit._news_row(w,item,HATS,true,_open.bind(story))


static func _matches(words: Array, text: String) -> bool:
	var key := Sections.search_key(text)
	return words.all(func(word: String): return word in key)


static func _matches_article(w: GameWorld, a: Dictionary, words: Array) -> bool:
	if words.is_empty():
		return true
	var text := "%s %s %s %s" % [a.t,a.l,Combate.kind_name(a.k)," ".join(a.get("p",[]))]
	for person in Photo.subjects(w,a):
		text += " "+person.display_name()
	for q: Dictionary in a.get("qa",[]):
		text += " "+q.q+" "+q.a
	return _matches(words,text)


## Notícias e posts compartilham a mesma lista de atletas acompanhados.
func _news(w: GameWorld, c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["todas", "Últimas"], ["seguindo", "Seguindo"], ["lutas", "Lutas"], ["mercado", "Mercado"]], _news_mode, func(k: String):
		_news_mode = k
		_news_count = 20
		scroll().scroll_vertical = 0
		refresh()))
	c.add_child(_search_box(_news_query,I18n.t("Buscar nas notícias"),func(value: String):
		_news_query = value.strip_edges()
		_news_count = 20
		scroll().scroll_vertical = 0
		refresh()))
	var words := Array(Sections.search_key(_news_query).split(" ",false))
	var news: Array = []
	for i in range(w.news.size() - 1, -1, -1):
		var item: Dictionary = w.news[i]
		var kind := String(item.get("kind", ""))
		if _news_mode == "seguindo" and not (item.get("fighters", []) as Array).any(func(id):
			var f := w.fighter(int(id))
			return w.is_followed(f) or w.is_user_fighter(f)):
			continue
		if _news_mode == "lutas" and kind not in ["coletiva", "cinturao", "resultado", "noite", "circuito", "anuncio", "baixa", "ranking", "rivalidade", "premio"]:
			continue
		if _news_mode == "mercado" and kind not in ["mercado", "liga", "dinheiro", "contrato", "tv", "organizacao", "equipe", "aposentadoria"]:
			continue
		if not words.is_empty():
			var text := "%s %s" % [item.text,HATS.get(kind,"")]
			for id: Variant in item.get("fighters",[]):
				var person := w.fighter(int(id))
				if person:
					text += " "+person.display_name()
			if not _matches(words,text):
				continue
		news.append(item)
	var relevant := []
	for a: Dictionary in Combate.articles(w):
		if int(a.get("wk",w.week)) < w.week - 1:
			break
		if _news_mode=="lutas" and not a.has("bout"):
			continue
		if _news_mode=="mercado" and a.k not in ["mercado","adeus","contrato"]:
			continue
		if _news_mode=="seguindo" and not Photo.subjects(w,a).any(func(f: Fighter): return w.is_followed(f) or w.is_user_fighter(f)):
			continue
		if _matches_article(w,a,words):
			relevant.append(a)
			if relevant.size()==3:
				break
	var wire := c
	if not relevant.is_empty():
		var columns: Array = _columns(c,1.02) if not news.is_empty() else [c,c]
		var desk: VBoxContainer = columns[0]
		wire = columns[1]
		desk.add_child(Desk.cover(w,relevant[0],_open.bind(relevant[0]),true))
		for a: Dictionary in relevant.slice(1,3):
			desk.add_child(Desk.row(w,a,_open.bind(a),true))
	if news.is_empty() and not relevant.is_empty():
		return
	if news.is_empty():
		var msg := I18n.t("Sem notícias dos atletas que você segue ou da sua equipe.") if _news_mode == "seguindo" else I18n.t("Ainda não há notícias nesta seção.")
		c.add_child(UIKit.state_block("empty", msg if words.is_empty() else I18n.t("Nenhuma notícia encontrada.")))
		return
	var wk := -1
	var rows: Array = []
	for it: Dictionary in news.slice(0, _news_count):
		if int(it["week"]) != wk:
			if not rows.is_empty():
				wire.add_child(UIKit.menu_group(rows))
				rows = []
			wk = int(it["week"])
			wire.add_child(UIKit.section_header(GameWorld.week_short(wk)))
		rows.append(_brief(w,it))
	if not rows.is_empty():
		wire.add_child(UIKit.menu_group(rows))
	if news.size() > _news_count:
		wire.add_child(UIKit.button(I18n.t("Notícias anteriores"), "GhostButton", func():
			_news_count += 20
			refresh()))


func _search_box(query: String, prompt: String, submit: Callable) -> Control:
	var bar := UIKit.hbox(UITokens.S1)
	var field := LineEdit.new()
	field.placeholder_text = prompt
	field.accessibility_name = prompt
	field.max_length = 80
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 60
	field.text = query
	field.text_submitted.connect(submit)
	bar.add_child(field)
	if not query.is_empty():
		bar.add_child(UIKit.icon_button("close",submit.bind(""),I18n.t("Limpar busca")))
	bar.add_child(UIKit.icon_button("search",func(): submit.call(field.text),I18n.t("Buscar")))
	return bar


func _find_articles(value: String) -> void:
	_query = value.strip_edges()
	_page_size = 10
	scroll().scroll_vertical = 0
	refresh()


func _articles(w: GameWorld, c: VBoxContainer) -> void:
	var interviews := _tab == "entrevistas"
	c.add_child(_search_box(_query,I18n.t("Buscar atleta ou assunto"),_find_articles))
	var words := Array(Sections.search_key(_query).split(" ",false))
	var lst := []
	for a: Dictionary in Combate.articles(w):
		if interviews and a.k != "entrevista":
			continue
		if _matches_article(w,a,words):
			lst.append(a)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty",I18n.t("Nenhuma matéria encontrada.") if not words.is_empty() else I18n.t("As matérias saem toda semana.")))
		return
	var cols := _columns(c,1.2)
	if interviews:
		cols[0].add_child(Desk.cover(w,lst[0],_open.bind(lst[0]),cols[0]!=cols[1]))
		cols[0].add_child(UIKit.colored(I18n.t("%d perguntas") % lst[0].qa.size()+"   /   "+Desk.duration(lst[0]),UIColors.MUTED,"Small"))
	for i in range(1 if interviews else 0, mini(lst.size(),_page_size)):
		var dest := cols[i%2] if not interviews or i>3 else cols[1]
		dest.add_child(Desk.row(w,lst[i],_open.bind(lst[i]),interviews))
	if lst.size()>_page_size:
		c.add_child(UIKit.button(I18n.t("Carregar mais"),"GhostButton",func():
			_page_size += 10
			refresh()))


## Fotos da redação. Cada assunto aponta para o atleta da carreira, inclusive
## após editar o cabelo, trocar de equipe ou carregar uma foto local.
func _lineup(w: GameWorld) -> Array[Fighter]:
	var people: Array[Fighter] = []
	var all := {}
	for a: Dictionary in Combate.latest(w).get("a",[]):
		for f in Photo.subjects(w,a):
			all[f.id] = f
	for f in Combate.p4p(w,true,5)+Combate.p4p(w,false,5):
		all[f.id] = f
	for f: Fighter in all.values().slice(0,12):
		people.append(f)
	return people


func _album(fid: int, scene: int) -> void:
	UIManager.push("combate",{"tab":"fotos","fid":fid,"scene":scene})


func _select_photo(fid: int, scene: int) -> void:
	_photo_id = fid
	_scene = scene
	scroll().scroll_vertical = 0
	refresh()


func _strip(w: GameWorld, people: Array, count: int, push := false) -> GridContainer:
	var tiles := GridContainer.new()
	tiles.columns = count
	tiles.add_theme_constant_override(&"h_separation",6)
	tiles.add_theme_constant_override(&"v_separation",8)
	for f: Fighter in people:
		var index := tiles.get_child_count()%(Photo.STUDIO+1)
		var cell := UIKit.vbox(5)
		var pic := Photo.new().compose(w,[f],index,121)
		cell.add_child(pic)
		var nameplate := Desk.title(f.short_name(),19,UIColors.TEXT)
		nameplate.autowrap_mode = TextServer.AUTOWRAP_OFF
		nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIKit.fit_font(nameplate,15)
		cell.add_child(nameplate)
		var open := _album.bind(f.id,index) if push else _select_photo.bind(f.id,index)
		var tile := Desk.tap(cell,f.display_name(),open,UIColors.SURFACE,5)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiles.add_child(tile)
	return tiles


func _find_photos(value: String) -> void:
	_photo_query = value.strip_edges()
	_photo_id = -1
	_photo_limit = 12
	scroll().scroll_vertical = 0
	refresh()


func _photos(w: GameWorld, c: VBoxContainer) -> void:
	var candidates: Array[Fighter] = []
	if _photo_query.is_empty():
		candidates = _lineup(w)
		var chosen := w.fighter(_photo_id)
		if chosen and not candidates.has(chosen):
			candidates.push_front(chosen)
	else:
		var words := Array(Sections.search_key(_photo_query).split(" ",false))
		for f: Fighter in w.fighters.values():
			var name_key := Sections.search_key(f.display_name())
			if words.all(func(s: String): return s in name_key):
				candidates.append(f)
		candidates.sort_custom(func(a: Fighter,b: Fighter):return a.display_name()<b.display_name())
	var search := _search_box(_photo_query,I18n.t("Buscar atleta do elenco"),_find_photos)
	if candidates.is_empty():
		c.add_child(search)
		c.add_child(UIKit.state_block("empty",I18n.t("Nenhum atleta encontrado.")))
		return
	var index := maxi(0,candidates.find(w.fighter(_photo_id)))
	var current := candidates[index]
	var cols := _columns(c,1.12)
	var main := cols[0]
	var side := cols[1]
	side.add_child(search)
	var scenes := [I18n.t("Arena"),I18n.t("Academia"),I18n.t("Octógono"),I18n.t("Coletiva"),I18n.t("Túnel"),I18n.t("Estúdio")]
	var pic := Photo.new().compose(w,[current],_scene,300 if main!=side else 437,true)
	main.add_child(pic)
	var bar := UIKit.hbox(6)
	if candidates.size()>1:
		bar.add_child(UIKit.icon_button("back",_select_photo.bind(candidates[index-1].id,_scene),I18n.t("Atleta anterior")))
	var nameplate := Desk.title(current.display_name(),29,UIColors.TEXT)
	nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nameplate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(nameplate)
	if candidates.size()>1:
		bar.add_child(UIKit.icon_button("forward",_select_photo.bind(candidates[(index+1)%candidates.size()].id,_scene),I18n.t("Próximo atleta")))
	main.add_child(bar)
	var sub := UIKit.colored("%s   /   %s   /   %s" % [DataDB.nation_name(current.nation), Matchmaker.division_name(current.division),Styles.name(current.base)],UIColors.MUTED,"Small",true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.add_child(sub)
	var options := []
	for i in scenes.size():
		options.append([str(i),scenes[i]])
	var actions := UIKit.hbox(8)
	var scene_id := _scene
	actions.add_child(PickSheet.button(scenes[scene_id],func():
		PickSheet.open(I18n.t("Cenário da foto"),options,str(scene_id),func(key: String):_select_photo(current.id,int(key))),false,I18n.t("Cenário")))
	actions.add_child(UIKit.button(I18n.t("Salvar foto"),"GhostButton",func():
		Moment.save(func() -> Control: return Desk.print_photo(w,current,scene_id),"combate-%s-%d" % [current.short_name(),scene_id]),"save"))
	side.add_child(actions)
	side.add_child(UIKit.button(I18n.t("Ver ficha"),"GhostButton",UIManager.push.bind("fighter",{"id":current.id}),"user"))
	side.add_child(UIKit.section_header(I18n.t("Ensaio da semana") if _photo_query.is_empty() else I18n.t("Atletas encontrados")))
	side.add_child(_strip(w,candidates.slice(0,_photo_limit),3))
	if candidates.size()>_photo_limit:
		side.add_child(UIKit.button(I18n.t("Ver mais atletas"),"GhostButton",func():
			_photo_limit += 12
			refresh()))


# --- Peso por peso ---------------------------------------------------------------------------

func _p4p(w: GameWorld, c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["m", "Masculino"], ["f", "Feminino"]], "f" if _fem else "m", func(k: String):
		_fem = k == "f"
		refresh()))
	var lst := Combate.p4p(w, _fem)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ranking em formação."))
		return
	var rows: Array = []
	for i in lst.size():
		rows.append(_rank_row(w, lst[i], i, _fem))
	c.add_child(UIKit.menu_group(rows))


## Linha do peso por peso: posição, rosto, nome, cartel e categoria, e a seta do mês.
func _rank_row(w: GameWorld, f: Fighter, i: int, fem: bool) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var num := UIKit.colored(str(i + 1), UIColors.TEXT if i < 3 else UIColors.DIM, "Big")
	num.add_theme_font_size_override(&"font_size", 44)
	num.custom_minimum_size.x = 48
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(num)
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UIKit.kicker(Matchmaker.division_name(f.division)))
	var n := UIKit.label(f.display_name(), "Section")
	n.uppercase = true
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(n)
	v.add_child(UIKit.label(f.record_text(), "Small"))
	h.add_child(v)
	var mv := Combate.p4p_move(w, fem, f, i)
	var mt := "Novo" if mv == 99 else ("▲%d" % mv if mv > 0 else ("▼%d" % -mv if mv < 0 else "–"))
	var mc := UIColors.ACCENT if mv == 99 else (UIColors.GREEN if mv > 0 else (UIColors.RED if mv < 0 else UIColors.MUTED))
	var ml := UIKit.colored(mt, mc, "Caps")
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ml)
	# O rosto à direita, grande, como nas páginas de ranking das ligas.
	h.add_child(FightKit.portrait(w, f, 84, FightKit.tone_of(w, f)))
	var fid := f.id
	return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))


# --- Listas ----------------------------------------------------------------------------------

func _lists(w: GameWorld, c: VBoxContainer) -> void:
	for l: Dictionary in Combate.lists(w):
		var rows: Array = l["rows"]
		if rows.is_empty():
			continue
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label(String(l["t"]), "Section"))
		for i in rows.size():
			card.add_child(_list_row(w, rows[i], i))
		c.add_child(UIKit.card_panel(card))
	columnize(c, 1, 2)


func _list_row(w: GameWorld, r: Array, i: int) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	h.custom_minimum_size.y = 64
	var num := UIKit.colored(str(i + 1), UIColors.ACCENT if i == 0 else UIColors.MUTED, "H3")
	num.custom_minimum_size.x = 28
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(num)
	var f: Fighter = r[0]
	if f != null:
		h.add_child(FightKit.portrait(w, f, 48))
	elif String(r[3]) != "":
		var fl := UIKit.flag(String(r[3]), 40)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(fl)
	var n := UIKit.label(String(r[1]), "H3")
	if f != null:
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(n)
	var val := UIKit.label(String(r[2]), "Small")
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(val)
	if f == null:
		return h
	var fid := f.id
	return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))


# --- Promessas e aposentados ----------------------------------------------------------------

func _prospects(w: GameWorld, c: VBoxContainer) -> void:
	var lst := Combate.prospects(w)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhuma promessa no radar."))
		return
	var rows: Array = []
	for f: Fighter in lst:
		var fid := f.id
		var rec := f.record_text() if f.is_pro() and f.fights() > 0 else "Amador %d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]
		var stars := StarsView.new()
		stars.star_size = 18.0
		stars.stars = clampf(round((Combate.grade(f) - 50.0) / 10.0 * 2.0) / 2.0, 1.0, 5.0)
		stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rows.append(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [Fmt.plural(w.age_of(f), "ano", "anos"), rec], Color(0, 0, 0, 0), "", stars))
	c.add_child(UIKit.menu_group(rows))


func _retired(w: GameWorld, c: VBoxContainer) -> void:
	var lst := Combate.retirees(w).slice(0, 30)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém de nome pendurou as luvas ainda."))
		return
	var rows: Array = []
	for f: Fighter in lst:
		var fid := f.id
		var hall := Legacy.in_hall(w, f.id)
		rows.append(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), GameWorld.week_short(f.retired_week)], Color(0, 0, 0, 0), "", null, "Hall da Fama" if hall else "", UIColors.GOLD))
	c.add_child(UIKit.menu_group(rows))


# --- Bastidores ------------------------------------------------------------------------------

func _gossip(w: GameWorld, c: VBoxContainer) -> void:
	var ed := Combate.editions(w)
	var any := false
	for i in range(ed.size() - 1, maxi(-1, ed.size() - 5), -1):
		var e: Dictionary = ed[i]
		var gs: Array = e.get("g", [])
		if gs.is_empty():
			continue
		any = true
		c.add_child(UIKit.section_header("Semana de " + GameWorld.week_short(int(e["wk"]))))
		c.add_child(UIKit.menu_group(gs.map(func(g: Dictionary) -> Control: return _gossip_row(w, g))))
	if not any:
		c.add_child(UIKit.state_block("empty", "Semana calma no mundo do MMA."))


func _gossip_row(w: GameWorld, g: Dictionary) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var ids: Array = g.get("f", [])
	for id: Variant in ids.slice(0, 2):
		var f := w.fighter(int(id))
		if f != null:
			var p := FightKit.portrait(w, f, 56)
			p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(p)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var k := String(g.get("k", "fato"))
	v.add_child(UIKit.colored(String(GOSSIP_HATS.get(k, "Curiosidade")), UIColors.GOLD if k == "fato" else (UIColors.ORANGE if k == "fofoca" else UIColors.BLUE), "Caps"))
	v.add_child(UIKit.label(String(g["t"]), "", true))
	h.add_child(v)
	var cb := Callable()
	if not ids.is_empty():
		var fid := int(ids[0])
		cb = func(): UIManager.push("fighter", {"id": fid})
	return UIKit.tap_row(h, cb)


# --- Redes (1.56.0) --------------------------------------------------------------------------

## Redes. O atleta dá acesso à ficha e a discussão abre a cobertura da luta.
func _social(w: GameWorld, c: VBoxContainer) -> void:
	if _bout_filter >= 0:
		var b := w.bout(_bout_filter)
		var a := w.fighter(b.a) if b != null else null
		var o := w.fighter(b.b) if b != null else null
		var title := I18n.t("Repercussão") if a == null or o == null else "%s vs %s" % [a.short_name(), o.short_name()]
		c.add_child(UIKit.section_header(title, I18n.t("Ver tudo"), func():
			_bout_filter = -1
			_feed_mode = "todas"
			scroll().scroll_vertical = 0
			refresh()))
	else:
		c.add_child(UIKit.segment([["todas", "Recentes"], ["alta", "Em alta"], ["seguindo", "Seguindo"]], _feed_mode, func(k: String):
			_feed_mode = k
			_feed_count = 12
			scroll().scroll_vertical = 0
			refresh()))
		_desk(w, c)
	if _bout_filter >= 0:
		_coverage(w, c, w.bout(_bout_filter), false)
	var rows := Social.timeline(w, _feed_mode, _bout_filter)
	if rows.is_empty():
		var msg := I18n.t("Siga atletas pela estrela ao lado do nome. As publicações e menções da equipe também aparecem aqui.") if _feed_mode == "seguindo" else I18n.t("Nenhuma publicação neste período.")
		c.add_child(UIKit.state_block("empty", msg))
		return
	var wk := -1
	for i in mini(_feed_count, rows.size()):
		var p: Dictionary = rows[i]
		if _feed_mode != "alta" and int(p.wk) != wk:
			wk = int(p.wk)
			c.add_child(UIKit.section_header(GameWorld.week_short(wk)))
		c.add_child(_post_row(w, p, i == 0 and _feed_mode == "alta"))
	if rows.size() > _feed_count:
		c.add_child(UIKit.button(I18n.t("Mais publicações"), "GhostButton", func():
			_feed_count += 12
			refresh()))


func _desk(w: GameWorld, c: VBoxContainer) -> void:
	if w.is_president():
		return
	for d: Dictionary in w.decisions:
		if d.k != "crise" or not w.is_user_fighter(w.fighter(int(d.f))):
			continue
		var id := int(d.id)
		c.add_child(UIKit.menu_group([UIKit.menu_row("bell", String(d.t), Decisions.due_text(w, d), func(): DecisionSheet.open(w, id, refresh))]))
	var roster := w.user_fighters().filter(func(f: Fighter): return f.is_pro())
	if roster.is_empty():
		return
	var ready := roster.filter(func(f: Fighter): return Social.can_publish(w, f))
	if not ready.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Assessoria"), I18n.t("Publicar pela equipe"), func():
			if ready.size() == 1:
				_compose(w, ready[0])
				return
			var v := UIKit.vbox(UITokens.S2)
			v.custom_minimum_size.x = 540
			v.add_child(UIKit.label(I18n.t("Quem vai falar?"), "Section"))
			for f: Fighter in ready:
				v.add_child(FightKit.fighter_row(w, f, func():
					UIManager.close_modal()
					_compose(w, f), I18n.t("%s seguidores") % Social.followers_text(f)))
			UIManager.show_modal(v, true)))
	elif int(w.site.get("team_post", -1)) == w.week:
		c.add_child(UIKit.colored(I18n.t("A equipe já publicou nesta semana."), UIColors.MUTED, "Small", true))
	else:
		var next := 999
		for f: Fighter in roster:
			if Decisions.find(w, "crise", f.id).is_empty():
				next = mini(next, int(f.social.get("campaign", -999)) + Social.CAMPAIGN_GAP - w.week)
		if next > 0 and next < 999:
			c.add_child(UIKit.colored(I18n.t("Próxima publicação da equipe em %s.") % GameWorld.week_short(w.week + next), UIColors.MUTED, "Small", true))


func _compose(w: GameWorld, f: Fighter) -> void:
	var options := Social.pitches(w, f)
	if options.is_empty():
		refresh()
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(I18n.t("Publicar pela equipe"), "Section"))
	v.add_child(_author(w, f, false))
	v.add_child(UIKit.label(Persona.mic_advice(f), "Body", true))
	v.add_child(UIKit.colored(I18n.t("Uma publicação por semana. Cada atleta espera quatro semanas para publicar de novo."), UIColors.MUTED, "Small", true))
	for option: Dictionary in options:
		var choice := option
		var lines := UIKit.vbox(6)
		lines.add_child(UIKit.label(String(choice.title), "H3", true))
		lines.add_child(PressKit.quote(String(choice.quote), "Body"))
		lines.add_child(UIKit.colored(String(choice.tag), UIColors.ORANGE if int(choice.fit) < 0 else UIColors.GREEN, "Small", true))
		v.add_child(UIKit.tap_row(lines, func():
			var post := Social.publish(w, f, String(choice.k), int(choice.get("target", -1)))
			UIManager.close_modal()
			if post.is_empty():
				refresh()
				return
			GameManager.save_now()
			_feed_mode = "todas"
			scroll().scroll_vertical = 0
			refresh()
			UIManager.toast(I18n.t("Publicação no ar.")), "CardFlat"))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", func(): UIManager.close_modal()))
	UIManager.show_modal(v, true)


func _author(w: GameWorld, f: Fighter, interactive: bool = true) -> Control:
	var body := UIKit.hbox(UITokens.S2)
	var pic := FightKit.portrait(w, f, 68, FightKit.tone_of(w, f))
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(pic)
	var labels := UIKit.vbox(0)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_tag := UIKit.fit_font(UIKit.label(f.display_name(), "H3"), 18)
	name_tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	labels.add_child(name_tag)
	var who := I18n.t("%s · %s seguidores") % [Social.handle(f), Social.followers_text(f)]
	labels.add_child(UIKit.colored(who, UIColors.MUTED, "Small", true))
	body.add_child(labels)
	if not interactive:
		return body
	var row := UIKit.hbox(UITokens.S2)
	var tap := UIKit.tap_row(body, func(): UIManager.push("fighter", {"id": f.id}))
	tap.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tap)
	var follows := w.is_followed(f)
	var star := UIKit.icon_button("star" if not follows else "check", func():
		w.toggle_follow(f)
		GameManager.save_now()
		refresh(), I18n.t("Deixar de seguir") if follows else I18n.t("Seguir atleta"))
	star.modulate = UIColors.GOLD if follows else UIColors.DIM
	row.add_child(star)
	return row


func _post_row(w: GameWorld, p: Dictionary, featured: bool = false) -> PanelContainer:
	var fill := func(card: VBoxContainer):
		var f := w.fighter(int(p.f))
		var other := w.fighter(int(p.get("o", -1)))
		var kind := String(p.get("k", ""))
		var accent := UIColors.ACCENT
		if kind in ["provoca", "resposta", "desafio", "polemica"]:
			accent = UIColors.RED
		elif kind in ["vitoria", "equipe"]:
			accent = UIColors.GREEN
		elif kind in ["coletiva", "pesagem", "entrevista", "promessa"]:
			accent = UIColors.GOLD
		var tag := I18n.t(String(Social.KIND_NAMES.get(kind, "Post"))).to_upper()
		var b := w.bout(int(p.get("b", -1)))
		if b != null and _bout_filter < 0 and w.event(b.event_id) != null and _feed_mode != "alta":
			tag += "   /   " + w.event(b.event_id).name.to_upper()
		if _feed_mode == "alta":
			tag += "   /   " + GameWorld.week_short(int(p.wk)).to_upper()
		if featured:
			tag = I18n.t("EM ALTA") + "   /   " + tag
		card.add_child(UIKit.colored(tag, accent, "Caps", true))
		card.add_child(_author(w, f))
		var t := UIKit.label(String(p.t), "H3" if featured else "Body", true)
		t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(t)
		if other != null and p.has("reply"):
			var inset := UIKit.hbox(12)
			var bar := ColorRect.new()
			bar.color = UIColors.RED
			bar.custom_minimum_size.x = 4
			inset.add_child(bar)
			var reply := UIKit.vbox(4)
			reply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			reply.add_child(_author(w, other))
			reply.add_child(UIKit.label(String(p.reply), "Body", true))
			inset.add_child(reply)
			card.add_child(inset)
		elif other != null and not String(p.t).contains(Social.handle(other)) and not String(p.t).contains(other.short_name()):
			var mention := UIKit.button(Social.handle(other), "TextButton", func(): UIManager.push("fighter", {"id": other.id}))
			mention.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			mention.custom_minimum_size.y = 46
			card.add_child(mention)
		var reactions := UIKit.hbox(8)
		var heart := UIKit.icon_rect("heart", 22, UIColors.RED)
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reactions.add_child(heart)
		var count := Fmt.plural(int(p.get("lk", 0)), I18n.t("curtida"), I18n.t("curtidas"))
		if int(p.get("gain", 0)) > 0:
			count += I18n.t(" · +%s seguidores") % Fmt.thousands(int(p.gain))
		var likes := UIKit.colored(count, UIColors.MUTED, "Small", true)
		likes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reactions.add_child(likes)
		if b != null and _bout_filter < 0:
			reactions.add_child(UIKit.button(I18n.t("Ver cobertura"), "TextButton", func(): UIManager.push("combate", {"tab": "redes", "bout": b.id})))
		card.add_child(reactions)
	if featured:
		return UIKit.ink_card(fill, 10)
	var card := UIKit.card("Card", 10)
	fill.call(card)
	return UIKit.card_panel(card)


func _coverage(w: GameWorld, c: VBoxContainer, b: Bout, reader: bool, has_film := false) -> void:
	if b == null:
		return
	if Reel.playable(w, b) and not has_film:
		c.add_child(UIKit.button("CagePulse TV", "InkButton", func(): UIManager.push("replay", {"bout": b.id}), "play"))
	elif w.event(b.event_id) != null:
		c.add_child(UIKit.button(I18n.t("Ver o card"), "GhostButton", func(): UIManager.push("event", {"id": b.event_id})))
	if reader:
		if not Social.timeline(w, "todas", b.id).is_empty():
			c.add_child(UIKit.menu_group([UIKit.menu_row("chat", I18n.t("Reações à luta"), I18n.t("Acompanhar a conversa nas redes"), func(): UIManager.push("combate", {"tab": "redes", "bout": b.id}))]))
		return
	for a: Dictionary in Combate.articles(w):
		if int(a.get("bout", -1)) == b.id:
			c.add_child(article_row(w, a))
			break


# --- Outras ligas (1.56.0) -------------------------------------------------------------------

## As ligas rivais do UFC: marca, ficha, campeões e, na VFL, como anda a temporada (ver Leagues).
func _leagues(w: GameWorld, c: VBoxContainer) -> void:
	if int(w.leagues.get("v", 0)) < Leagues.VERSION:
		c.add_child(UIKit.state_block("empty", "As outras ligas aparecem na próxima semana."))
		if RealWorld.is_real(w):
			_real_orgs(c)
		return
	for o: String in Leagues.KINDS:
		var od := Leagues.spec(w, o)
		var card := UIKit.card("Card", UITokens.S1)
		var h := UIKit.hbox(UITokens.S2)
		var ident := Promotions.ident_of_name(w, Leagues.short_of(o) + " 1")
		h.add_child(OrgBadge.make(ident, 56))
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := UIKit.label(Leagues.name_of(o), "H3", true)
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tv.add_child(nm)
		tv.add_child(UIKit.label("Desde %d · %s · %s" % [int(od["desde"]), String(od["sede"]), String(od["lema"])], "Small", true))
		h.add_child(tv)
		card.add_child(h)
		var ros := Leagues.roster(w, o)
		card.add_child(UIKit.kv("Elenco", Fmt.plural(ros.size(), "atleta", "atletas")))
		var next := _next_league_event(w, o)
		if next != null:
			var line := Leagues.event_line(w, next)
			card.add_child(UIKit.kv("Próxima noite", "%s · %s%s" % [next.name, GameWorld.week_short(next.week), (" · " + line) if line != "" else ""]))
		c.add_child(UIKit.card_panel(card))
		var rows: Array = []
		for div: String in od["divs"]:
			var ch := Leagues.champion(w, o, div)
			if ch == null:
				continue
			var cid := ch.id
			var label := ("Campeã" if ch.is_female() else "Campeão") + (" da temporada" if o == "vfl" else "")
			rows.append(FightKit.fighter_row(w, ch, func(): UIManager.push("fighter", {"id": cid}), "%s · %s · %s" % [Matchmaker.division_name(div), label, ch.record_text()]))
		if not rows.is_empty():
			c.add_child(UIKit.section_header("Campeões da %s" % Leagues.short_of(o)))
			c.add_child(UIKit.menu_group(rows))
		if o == "vfl":
			_vfl_season(w, c)
	if RealWorld.is_real(w):
		_real_orgs(c)


## Mundo real: as organizações que fizeram a história do MMA fora do UFC (History, "outras").
func _real_orgs(c: VBoxContainer) -> void:
	var lst := History.organizations(world())
	if lst.is_empty():
		return
	c.add_child(UIKit.section_header("Na história"))
	for it: Dictionary in lst:
		var card := UIKit.card("Card", UITokens.S1)
		var nm := UIKit.label(String(it.get("nome", "")), "H3", true)
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(nm)
		var ate: Variant = it.get("ate")
		var span := "Desde %d" % int(it.get("de", 0)) if ate == null else "%d a %d" % [int(it.get("de", 0)), int(ate)]
		card.add_child(UIKit.colored("%s · %s" % [span, String(it.get("pais", ""))], UIColors.MUTED, "Small"))
		var tx := UIKit.label(String(it.get("texto", "")), "", true)
		tx.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		card.add_child(tx)
		for champion: Array in it.get("titulares", []):
			var context := "%s · %s" % [it.nome, champion[1]]
			card.add_child(UIKit.menu_row("user", champion[0], champion[1], ArchiveRoutes.named.bind(champion[0], context)))
		c.add_child(UIKit.card_panel(card))


func _next_league_event(w: GameWorld, o: String) -> FightEvent:
	var best: FightEvent = null
	for e: FightEvent in w.events.values():
		if e.kind == o and e.week >= w.week and not e.done and (best == null or e.week < best.week):
			best = e
	return best


func _vfl_season(w: GameWorld, c: VBoxContainer) -> void:
	var s := Leagues.season(w)
	var b: Dictionary = s.get("b", {})
	if b.is_empty():
		return
	c.add_child(UIKit.section_header("Temporada %d da %s" % [int(s.get("y", w.year())), Leagues.short_of("vfl")]))
	var rows: Array = []
	for div: String in b:
		var br: Dictionary = b[div]
		var alive := Leagues._alive(br)
		var st := "Final" if br.has("f") else ("Semifinais" if br.has("sf") else ("Quartas" if br.has("qf") else "Classificados"))
		var ch := w.fighter(int(br.get("ch", -1)))
		var names: Array = []
		if ch != null:
			names.append(ch.short_name())
			st = "Campeão" if not ch.is_female() else "Campeã"
		else:
			for fid: Variant in alive.slice(0, 8):
				var x := w.fighter(int(fid))
				if x != null:
					names.append(x.short_name())
		var v := UIKit.vbox(2)
		v.add_child(UIKit.colored("%s · %s" % [Matchmaker.division_name(div), st], UIColors.ACCENT, "Caps"))
		var nl := UIKit.label(", ".join(names), "", true)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(nl)
		rows.append(UIKit.tap_row(v, Callable()))
	c.add_child(UIKit.menu_group(rows))
