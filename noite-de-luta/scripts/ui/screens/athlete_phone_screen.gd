extends BaseScreen
## O celular do atleta: a família, o amigo, o técnico, o empresário e quem mais escrever. Tudo o que pede resposta mora
## aqui, inclusive a proposta de luta, que chega como ingresso na conversa de quem negocia por ele.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const Manager := preload("res://scripts/systems/athlete_manager.gd")
const Program := preload("res://scripts/systems/athlete_program.gd")
const Parts := preload("res://scripts/ui/phone/phone_parts.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Crew := preload("res://scripts/systems/athlete_crew.gd")
const Posts := preload("res://scripts/ui/phone/post_parts.gd")
## Páginas que não são pessoa: a lista, a procura por empresário, o perfil dele nas redes e a produção do evento. Decisão
## usa o número dela, negativo.
const LIST := 0
const AGENTS := -1
const SOCIAL := -2
const CREW := -3

var _w: GameWorld
var _f: Fighter
var _who := LIST
## A proposta que está sendo respondida e se a conversa está na parte dos pedidos.
var _offer := -1
var _asking := false
var _shell: BoxContainer
var _list: VBoxContainer
var _head: VBoxContainer
var _chat: VBoxContainer
var _chat_scroll: ScrollContainer
var _answers: VBoxContainer
var _wide := false
## Quantas mensagens do fim ainda não apareceram (a resposta chega como no aparelho, uma de cada vez).
var _later := 0
var _typing: Control
var _clock := 0.0
var _built := ""
## O post que acabou de sair e quantos seguidores ele tinha antes: a página mostra a chegada uma vez.
var _fresh := {}
var _fans := 0


func _init() -> void:
	super()
	screen_title = "Celular"
	intro_enabled = false
	_scroll_node.visible = false


func setup(p: Dictionary) -> void:
	super(p)
	if p.has("who"):
		_who = int(p.who)


func on_show() -> void:
	refresh()


func editor_back() -> bool:
	if _asking:
		_asking = false
		refresh()
		return true
	if not _wide and _who != LIST:
		_open(LIST)
		return true
	return false


func key() -> Dictionary:
	return Turn.key(world(), Mode.selected(world())) if world() != null else {}


func refresh() -> void:
	_w = world()
	_f = Mode.selected(_w) if _w != null else null
	if _f == null:
		return
	# Carreira salva antes da 4.63 ainda não tem ninguém no celular.
	People.ensure(_w, _f)
	_wide = size.x > size.y * 1.05 if size.y > 1.0 else UILayout.is_landscape()
	if _wide and _who == LIST:
		_who = _first()
	_frame()
	_fill_list()
	_fill_chat()


## Com a tela larga sempre há uma conversa aberta: a que espera resposta ou a mais recente.
func _first() -> int:
	for d: Dictionary in Decisions.of_fighter(_w, _f.id):
		return -100 - int(d.id)
	var rows := Story.inbox(_w)
	for p: Dictionary in rows:
		if int(p.get("new", 0)) > 0 or not Story.open_ask(_w, p).is_empty():
			return int(p.id)
	return int((rows[0] as Dictionary).id) if not rows.is_empty() else AGENTS


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _f != null and is_visible_in_tree():
		var shape := "%d|%d" % [roundi(size.x / 40.0), roundi(size.y / 40.0)]
		if shape != _built:
			_built = shape
			refresh.call_deferred()


# --- O esqueleto -------------------------------------------------------------------------------

func _frame() -> void:
	var body := _scroll_node.get_parent() as VBoxContainer
	if _shell != null:
		body.remove_child(_shell)
		_shell.queue_free()
	_typing = null
	var side := maxf(UITokens.GUTTER, (size.x - 1500.0 * UILayout.width_boost()) * 0.5)
	_shell = HBoxContainer.new()
	_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shell.add_theme_constant_override(&"separation", 0)
	body.add_child(_shell)
	body.move_child(_shell, 0)
	_list = null
	_chat = null
	if _wide or _who == LIST:
		var pad := _pad(side, 34.0 if _wide else side, UITokens.S3, UITokens.S3)
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.size_flags_stretch_ratio = 0.36
		_shell.add_child(pad)
		var sc := _scroller()
		pad.add_child(sc)
		_list = UIKit.vbox(0)
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(_list)
	if _wide or _who != LIST:
		var pad2 := _pad(20.0 if _wide else side, side, UITokens.S2, UITokens.S3)
		pad2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad2.size_flags_stretch_ratio = 0.64
		_shell.add_child(pad2)
		var col := UIKit.vbox(10)
		pad2.add_child(col)
		_head = UIKit.vbox(0)
		col.add_child(_head)
		_chat_scroll = _scroller()
		_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(_chat_scroll)
		_chat = UIKit.vbox(0)
		_chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_chat_scroll.add_child(_chat)
		_answers = UIKit.vbox(6)
		col.add_child(_answers)


static func _pad(left: float, right: float, top: float, bottom: float) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override(&"margin_left", roundi(left))
	m.add_theme_constant_override(&"margin_right", roundi(right))
	m.add_theme_constant_override(&"margin_top", roundi(top))
	m.add_theme_constant_override(&"margin_bottom", roundi(bottom))
	return m


static func _scroller() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 14
	s.follow_focus = true
	return s


# --- A lista -----------------------------------------------------------------------------------

func _fill_list() -> void:
	if _list == null:
		return
	for d: Dictionary in Decisions.of_fighter(_w, _f.id):
		var id := -100 - int(d.id)
		var who := I18n.t(Decisions.sender(_w, d))
		_row(id, who, I18n.t(String(d.t)), GameWorld.week_short(int(d.due)), 1, _letter(who, Parts.RED))
	if not _f.retired:
		var news := Crew.last(_w, _f)
		if news != "":
			_row(CREW, I18n.t("Produção do evento"), news, "", 1 if Crew.waits(_w, _f) != "" else 0, _letter("P", Parts.RED))
		var talkers := Feed.buzz(_w, _f)
		_row(SOCIAL, Social.handle(_f), Feed.words(_w, _f, String(talkers[0][1])), "", Feed.unread(_w, _f), _me(64))
	if Manager.of(_w).is_empty():
		_row(AGENTS, I18n.t("Procurar empresário"), I18n.t("Hoje você negocia sem ninguém"), "", 0, _letter("$", Parts.PLATE))
	for p: Dictionary in Story.inbox(_w):
		var chat: Array = p.get("chat", [])
		var last: Dictionary = chat.back() if not chat.is_empty() else {}
		var line := People.role_name(p)
		if not last.is_empty():
			line = Story.words(_f, p, last)
			if last.has("m"):
				line = I18n.t("Você: %s") % line
		var r := _row(int(p.id), String(p.name), line, ago(int(last.w)) if not last.is_empty() else "", int(p.get("new", 0)), face(p))
		r.gone = bool(p.get("gone", false))


func _row(id: int, title: String, line: String, when: String, unread: int, tile: Control) -> Parts.Row:
	var r := Parts.Row.make(title, line, when, unread, tile, _open.bind(id))
	r.chosen = _wide and id == _who
	_list.add_child(r)
	return r


func ago(week: int) -> String:
	var n := _w.week - week
	return I18n.t("hoje") if n <= 0 else (I18n.t("semana passada") if n == 1 else I18n.t("há %d semanas") % n)


static func _letter(words: String, plate: Color) -> Control:
	var l := Parts.Letter.new()
	l.words = words.left(1)
	l.plate = plate
	return l


## Rosto de quem conversa. Criança fica só com a inicial.
func face(p: Dictionary) -> Control:
	if People.age(_w, p) < 16:
		return _letter(String(p.name), Color("#3E5A4E"))
	var fighter := _w.fighter(int(p.get("fid", -1)))
	if fighter != null:
		var v := FightKit.portrait(_w, fighter, 64)
		v.custom_minimum_size = Vector2.ZERO
		return v
	var job: String = {"tecnico": "striking", "fisio": "fisio", "empresario": "promotor", "contato": "promotor"}.get(String(p.k), "fisico")
	var cloth: Array = [Color("#3F4A3C"), Color("#5A3A33"), Color("#33475A"), Color("#4B3F5C"), Color("#5B4E36"), Color("#2F4F4F")]
	var s := {"role": job, "fem": int(p.get("fem", 0)) == 1, "face": int(p.get("face", 1)), "eth": int(p.get("eth", 1)), "age": People.age(_w, p)}
	var out := FightKit.staff_portrait(s, 64, cloth[absi(hash(String(p.name))) % cloth.size()])
	out.custom_minimum_size = Vector2.ZERO
	return out


func _open(id: int) -> void:
	_who = id
	_offer = -1
	_asking = false
	_later = 0
	refresh()


# --- A conversa --------------------------------------------------------------------------------

func _person() -> Dictionary:
	return People.by_id(_w, _who) if _who > 0 else {}


func _fill_chat() -> void:
	if _chat == null:
		return
	if _who == AGENTS:
		_agents()
		return
	if _who == SOCIAL:
		_profile()
		return
	if _who == CREW:
		_crew()
		return
	if _who <= -100:
		_choice(Decisions.by_id(_w, -100 - _who))
		return
	var p := _person()
	if p.is_empty():
		return
	_title(String(p.name), People.role_name(p) + "  ·  " + closeness(p), face(p))
	var fresh := int(p.get("new", 0))
	Story.read(p)
	if fresh > 0:
		GameManager.save_now()
	var chat: Array = p.get("chat", [])
	var shown: Array = chat.slice(0, maxi(0, chat.size() - _later)) if _later > 0 else chat
	var week := -999
	var mine := false
	for i in shown.size():
		var row: Dictionary = shown[i]
		if int(row.w) != week:
			week = int(row.w)
			_stamp_line(ago(week))
		var me := row.has("m")
		_chat.add_child(Parts.Note.make(Story.words(_f, p, row), me, i > 0 and me == mine and int((shown[i - 1] as Dictionary).w) == week))
		mine = me
		if row.has("o"):
			_ticket(p, row)
	if shown.is_empty():
		_stamp_line(I18n.t("Nenhuma mensagem ainda"))
	if _later > 0:
		_type_dots()
	_reply_area(p)
	_to_end()


## "Muito perto", "Perto", "Morno"... A distância em palavra, não em número.
static func closeness(p: Dictionary) -> String:
	if bool(p.get("gone", false)):
		return I18n.t("Saiu da sua vida")
	var b := float(p.get("bond", 50.0))
	if b >= 82.0:
		return I18n.t("Muito perto")
	if b >= 62.0:
		return I18n.t("Perto")
	if b >= 40.0:
		return I18n.t("Morno")
	return I18n.t("Distante") if b >= 20.0 else I18n.t("Por um fio")


func _title(words: String, sub: String, tile: Control) -> HBoxContainer:
	var line := UIKit.hbox(14)
	if not _wide:
		var back := PosterButton.make("‹", 44, _open.bind(LIST))
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.custom_minimum_size = Vector2(46, 64)
		back.accessibility_name = I18n.t("Voltar")
		back.ink = UIColors.TEXT
		line.add_child(back)
	if tile != null:
		tile.custom_minimum_size = Vector2(64, 64)
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tile)
	var col := UIKit.vbox(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(col)
	col.add_child(PosterLabel.make(words, 40, UIColors.TEXT, 96.0))
	if sub != "":
		var l := UIKit.label(sub, "Small")
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(l)
	_head.add_child(line)
	var rule := ColorRect.new()
	rule.color = Color(UIColors.TEXT, 0.9)
	rule.custom_minimum_size.y = 3
	_head.add_child(_spaced(rule, 8, 0))
	return line


static func _spaced(c: Control, top: int, bottom: int) -> Control:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override(&"margin_top", top)
	m.add_theme_constant_override(&"margin_bottom", bottom)
	m.add_child(c)
	return m


func _stamp_line(words: String) -> void:
	var l := UIKit.label(words, "Small")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chat.add_child(_spaced(l, 14, 2))


func _type_dots() -> void:
	_typing = Parts.Note.make("…", false, true)
	_chat.add_child(_typing)


func _to_end() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_chat_scroll):
		_chat_scroll.scroll_vertical = 1 << 24


## A resposta chega aos poucos, com um som baixo a cada mensagem.
func _process(delta: float) -> void:
	if _later <= 0:
		return
	_clock -= delta
	if _clock > 0.0:
		return
	_later -= 1
	_clock = 0.75
	Sfx.play("notify_good", -16.0, 0.05)
	_frame()
	_fill_list()
	_fill_chat()
	if _later <= 0:
		_focus_answer()


func _show_from(before: int) -> void:
	var p := _person()
	var chat: Array = p.get("chat", [])
	var fresh := chat.size() - before
	_later = 0
	if Anim.on() and fresh > 1:
		# A minha frase aparece já; o resto vem depois.
		_later = fresh - 1
		_clock = 0.85
	GameManager.save_now()
	refresh()
	if _later == 0:
		_focus_answer()


func _focus_answer() -> void:
	# No celular o dedo não precisa de linha marcada.
	if _answers == null or not AppSettings.only_3d():
		return
	for c: Node in _answers.find_children("*", "Button", true, false):
		if not (c as Button).disabled:
			(c as Button).grab_focus()
			return


# --- O que dá para responder -------------------------------------------------------------------

func _reply_area(p: Dictionary) -> void:
	if _later > 0 or bool(p.get("gone", false)):
		return
	var rows := Story.options(_w, _f, p)
	for i in rows.size():
		var o: Dictionary = rows[i]
		var sub := String(o.off)
		if sub == "" and float(o.cost) > 0.0:
			sub = Fmt.money(float(o.cost))
		_reply(String(o.t), sub, _answer.bind(p, i), String(o.off) != "")
	if not rows.is_empty():
		return
	var deal := _deal(p)
	if not deal.is_empty():
		_deal_area(p, deal)
		return
	var said: Array = Story.topics(_w, _f, p)
	var grid := _grid()
	for t: Dictionary in said:
		var cost := float(t.get("cost", 0.0))
		grid.add_child(Parts.Reply.make(String(t.t), Fmt.money(cost) if cost > 0.0 else "", _talk.bind(p, String(t.k))))
	if String(p.k) == "empresario":
		grid.add_child(Parts.Reply.make(I18n.t("Ver outros empresários"), "", _open.bind(AGENTS)))
	elif String(p.k) == "contato" and String(p.get("papel", "")) == "promotor" and not Manager.short_slot(_w, _f).is_empty():
		grid.add_child(Parts.Reply.make(I18n.t("Tem luta em cima da hora?"), "", _short.bind(p)))


## Duas colunas quando cabe: menos rolagem para responder.
func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2 if _wide or size.x >= 560.0 else 1
	g.add_theme_constant_override(&"h_separation", 6)
	g.add_theme_constant_override(&"v_separation", 6)
	_answers.add_child(g)
	return g


func _reply(words: String, sub: String, go: Callable, off := false, strong := false) -> void:
	var r := Parts.Reply.make(words, sub, go, strong)
	r.disabled = off
	_answers.add_child(r)


func _answer(p: Dictionary, i: int) -> void:
	Sfx.click()
	var before := (p.get("chat", []) as Array).size()
	Story.answer(_w, _f, p, i)
	_show_from(mini(before, (p.chat as Array).size() - 1))


func _talk(p: Dictionary, k: String) -> void:
	if k == "fim":
		UIManager.confirm(I18n.t("Encerrar com %s?") % p.name, I18n.t("Você volta a negociar sem ninguém."), I18n.t("Encerrar"), _said.bind(p, k))
		return
	_said(p, k)


func _said(p: Dictionary, k: String) -> void:
	Sfx.click()
	var before := (p.get("chat", []) as Array).size()
	Story.talk(_w, _f, p, k)
	_show_from(mini(before, (p.chat as Array).size() - 1))


func _short(p: Dictionary) -> void:
	var slot := Manager.short_slot(_w, _f)
	if slot.is_empty():
		refresh()
		return
	var ev: FightEvent = slot.ev
	UIManager.confirm(I18n.t("Lutar em cima da hora?"), "%s  ·  %s" % [(slot.opp as Fighter).display_name(), GameWorld.fight_date_text(ev.week)], I18n.t("Aceitar"), func() -> void:
		var before := (p.get("chat", []) as Array).size()
		Story.say(_w, _f, p, "Tem luta em cima da hora? Eu topo.", true)
		if Manager.short_notice(_w, _f):
			Story.say(_w, _f, p, "Você é {louco|louca}. Está dentro: #opp, em poucas semanas, e a bolsa subiu pelo risco.")
		else:
			Story.say(_w, _f, p, "Fecharam a vaga agora. Da próxima eu te ligo antes.")
		p["new"] = 0
		_show_from(before))


# --- A proposta --------------------------------------------------------------------------------

func _offers(p: Dictionary) -> Array:
	if not String(p.k) in ["empresario", "contato"] or int(Manager.voice(_w, _f).get("id", -9)) != int(p.id):
		return []
	return Mode.offers(_w, _f)


## A proposta em resposta: a tocada ou a última que chegou.
func _deal(p: Dictionary) -> Dictionary:
	var open := _offers(p)
	for o: Dictionary in open:
		if int(o.id) == _offer:
			return o
	return open.back() if not open.is_empty() else {}


func _ticket(p: Dictionary, row: Dictionary) -> void:
	var o := {}
	for x: Dictionary in _w.offers:
		if int(x.id) == int(row.o):
			o = x
	if o.is_empty() or not _offers(p).has(o):
		if row.has("of") and String(row.of) == "sim":
			_tag(I18n.t("Assinada"))
		return
	var paper := FightTicket.of_offer(_w, o)
	if paper == null:
		return
	var b := TapedButton.new()
	b.chosen = int(_deal(p).get("id", -1)) == int(o.id)
	b.accessibility_name = paper.accessibility_name
	b.custom_minimum_size = Vector2(0, 150)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
	paper.offset_left = 6
	paper.offset_right = -6
	paper.offset_top = 6
	paper.offset_bottom = -6
	b.add_child(paper)
	b.draw.connect(func() -> void:
		if b.chosen or b.has_focus() or b.is_hovered():
			b.draw_rect(Rect2(Vector2.ZERO, b.size), Parts.RED if b.chosen or b.has_focus() else Parts.PLATE))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.pressed.connect(func() -> void:
		Sfx.click()
		_offer = int(o.id)
		_asking = false
		refresh())
	var hold := MarginContainer.new()
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_theme_constant_override(&"margin_top", 4)
	hold.add_theme_constant_override(&"margin_right", roundi(maxf(0.0, size.x * (0.16 if _wide else 0.04))))
	hold.add_child(b)
	_chat.add_child(hold)


func _tag(words: String) -> void:
	var l := UIKit.label(words, "Small")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_color_override(&"font_color", UIColors.ink(UIColors.GREEN))
	_chat.add_child(l)


func _deal_area(p: Dictionary, o: Dictionary) -> void:
	var why := Matchmaker.offer_reason(_w, o)
	if _asking:
		var grid := _grid()
		for key: String in Negotiation.ORDER:
			var no := Negotiation.block_reason(_w, o, key)
			if no != "":
				continue
			grid.add_child(Parts.Reply.make(I18n.t(String(Manager.ASK_WORDS[key])), _odds(Negotiation.chance(_w, o, key)), _ask.bind(p, o, key)))
		_reply(I18n.t("Deixa como está"), "", func() -> void:
			_asking = false
			refresh())
		return
	var opp := _w.fighter(int(o.opp))
	var facts := PackedStringArray()
	if why == "":
		var r := OfferRead.read(_w, o)
		facts.append(_favorite(float(r.chance)))
		if _f.is_pro() and int(r.win_rank) <= 15:
			facts.append(I18n.t("Vencendo, %s") % I18n.t(OfferRead.move_text(_w, _f, int(r.now), int(r.win_rank))))
		facts.append(I18n.t("Camp de %s") % Fmt.plural(int(r.camp), "semana", "semanas"))
	else:
		facts.append(I18n.t(why))
	facts.append(I18n.t("Responder até %s") % GameWorld.week_short(int(o.expires)))
	var l := UIKit.label("  ·  ".join(facts), "Small", true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_answers.add_child(l)
	var grid2 := _grid()
	var yes := Parts.Reply.make(I18n.t("Pode assinar."), opp.short_name(), _sign.bind(p, o), true)
	yes.disabled = why != ""
	grid2.add_child(yes)
	var open := Negotiation.ORDER.filter(func(key: String) -> bool: return Negotiation.block_reason(_w, o, key) == "")
	var more := Parts.Reply.make(I18n.t("Quero negociar"), "" if not open.is_empty() else I18n.t("Já pediu tudo o que dava"), func() -> void:
		Sfx.click()
		_asking = true
		refresh())
	more.disabled = open.is_empty() or why != ""
	grid2.add_child(more)
	grid2.add_child(Parts.Reply.make(I18n.t("Quem é ele?") if not opp.is_female() else I18n.t("Quem é ela?"), opp.record_text(), func() -> void:
		Sfx.click()
		UIManager.push("fighter", {"id": opp.id})))
	grid2.add_child(Parts.Reply.make(I18n.t("Essa, não."), "", _refuse.bind(p, o)))


static func _odds(v: float) -> String:
	return I18n.t("quase certo") if v >= 0.75 else (I18n.t("boa chance") if v >= 0.5 else (I18n.t("difícil") if v >= 0.25 else I18n.t("quase impossível")))


func _favorite(v: float) -> String:
	if v >= 0.6:
		return Pedidos.gender(_f, I18n.t("Você é {favorito|favorita}"))
	return I18n.t("Luta parelha") if v >= 0.44 else I18n.t("Você é zebra")


func _ask(p: Dictionary, o: Dictionary, key: String) -> void:
	Sfx.click()
	var before := (p.get("chat", []) as Array).size()
	var out := Manager.bargain(_w, _f, p, o, key)
	_asking = false
	_offer = -1 if bool(out.get("gone", false)) else int(o.id)
	_show_from(mini(before, (p.chat as Array).size() - 1))


func _refuse(p: Dictionary, o: Dictionary) -> void:
	Sfx.click()
	var before := (p.get("chat", []) as Array).size()
	Manager.refuse(_w, _f, p, o)
	_show_from(mini(before, (p.chat as Array).size() - 1))


func _sign(p: Dictionary, o: Dictionary) -> void:
	var opp := _w.fighter(int(o.opp))
	UIManager.confirm(I18n.t("Assinar a luta?"), "%s  ·  %s" % [opp.display_name(), GameWorld.fight_date_text(int(o.week))], I18n.t("Assinar"), func() -> void:
		var reason := Mode.book(_w, o)
		if reason != "":
			UIManager.toast(reason, UIColors.RED)
			refresh()
			return
		Program.note(_w, "Luta assinada", "%s   ·   %s + %s pela vitória" % [opp.display_name(), Fmt.money(float(o.show)), Fmt.money(float(o.win))])
		var before := (p.get("chat", []) as Array).size()
		Manager.signed(_w, _f, p, o)
		_show_from(mini(before, (p.chat as Array).size() - 1)))


# --- Decisão com prazo -------------------------------------------------------------------------

func _choice(d: Dictionary) -> void:
	if d.is_empty():
		_who = LIST
		refresh.call_deferred()
		return
	var who := I18n.t(Decisions.sender(_w, d))
	_title(who, I18n.t("Responder até %s") % GameWorld.week_short(int(d.due)), _letter(who, Parts.RED))
	_chat.add_child(Parts.Note.make(I18n.t(String(d.t)), false, false))
	_chat.add_child(Parts.Note.make(I18n.t(String(d.x)), false, true))
	for i in (d.o as Array).size():
		var o: Array = d.o[i]
		_reply(I18n.t(String(o[0])), I18n.t(String(o[1])), _decide.bind(int(d.id), i))


func _decide(id: int, i: int) -> void:
	Sfx.click()
	var out := Decisions.resolve(_w, id, i)
	GameManager.save_now()
	_who = LIST
	refresh()
	if out != "":
		UIManager.dialog(I18n.t("Decisão registrada"), I18n.t(out), [{"text": I18n.t("Continuar")}])


# --- Quem pode trabalhar com ele ---------------------------------------------------------------

func _agents() -> void:
	_title(I18n.t("Empresários"), I18n.t("Quem atendeu o telefone neste trimestre"), _letter("$", Parts.PLATE))
	var grid := GridContainer.new()
	grid.columns = 2 if size.x * (0.64 if _wide else 1.0) > 860.0 else 1
	grid.add_theme_constant_override(&"h_separation", 22)
	grid.add_theme_constant_override(&"v_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat.add_child(_spaced(grid, 10, 10))
	for c: Dictionary in Manager.candidates(_w, _f):
		grid.add_child(_agent(c))


func _agent(c: Dictionary) -> Control:
	var k: Dictionary = Manager.KINDS[String(c.tipo)]
	var v := UIKit.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := UIKit.hbox(14)
	v.add_child(top)
	var pic := FightKit.staff_portrait({"role": "promotor", "fem": int(c.fem) == 1, "face": int(c.face), "eth": int(c.eth), "age": int(c.age)}, 92, Color("#33475A"))
	top.add_child(pic)
	var col := UIKit.vbox(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(col)
	col.add_child(PosterLabel.make(String(c.name), 38, UIColors.TEXT, 92.0))
	col.add_child(UIKit.label(String(k.get("role_f", k.role)) if int(c.fem) == 1 else String(k.role), "Small"))
	var part := UIKit.label(I18n.t("%s da bolsa") % Fmt.percent(float(c.cut)), "Body")
	part.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(part)
	v.add_child(Parts.Note.make(Pedidos.gender(_f, I18n.t(String(k.fala))), false, true))
	for side in 2:
		for words: String in k.bom if side == 0 else k.ruim:
			var l := UIKit.label(Pedidos.gender(_f, I18n.t(words)), "Body", true)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.add_theme_color_override(&"font_color", UIColors.ink(UIColors.GREEN if side == 0 else UIColors.ORANGE))
			v.add_child(l)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	v.add_child(Parts.Reply.make(I18n.t("Fechar com %s") % String(c.first), "", _hire.bind(c), true))
	return v


func _hire(c: Dictionary) -> void:
	UIManager.confirm(I18n.t("Trabalhar com %s?") % c.name, I18n.t("%s de cada bolsa, direto do seu bolso.") % Fmt.percent(float(c.cut)), I18n.t("Fechar"), func() -> void:
		var p := Manager.hire(_w, _f, c)
		GameManager.save_now()
		Sfx.play("notify_good")
		_open(int(p.id)))


# --- O perfil dele nas redes -------------------------------------------------------------------

func _me(px: int) -> Control:
	var v := FightKit.portrait(_w, _f, px)
	v.custom_minimum_size = Vector2.ZERO
	return v


func _profile() -> void:
	var live := not _fresh.is_empty()
	var now := Social.followers(_f)
	var facts := PackedStringArray()
	var run := int(Feed.state(_w, _f).st)
	if run >= 2:
		facts.append(Fmt.plural(run, "semana seguida", "semanas seguidas"))
	var ads := Social.publi(_f)
	if ads > 0.0 and (_wide or facts.is_empty()):
		facts.append(I18n.t("%s por semana") % Fmt.money(ads))
	var line := _title(Social.handle(_f), "  ·  ".join(facts), _me(64))
	var col := UIKit.vbox(-4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(col)
	var fans := Posts.Tally.make(float(_fans if live else now), 44 if Parts.pc() else 50, UIColors.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	fans.custom_minimum_size.x = 150.0 if Parts.pc() else 170.0
	col.add_child(fans)
	var l := UIKit.label(I18n.t("seguidores"), "Small")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(l)
	Feed.read(_w, _f)
	var log: Array = Feed.state(_w, _f).log
	var open := Feed.choices(_w, _f)
	var poke := Feed.jab(_w, _f)
	if not poke.is_empty() and not open.is_empty():
		_chat.add_child(_spaced(Posts.Jab.make(_w, _w.fighter(Camp.bout_of(_w, _f).other(_f.id)), String(poke.texto)), 6, 10))
	var asked := Feed.buzz(_w, _f)
	if log.is_empty():
		for i in asked.size():
			_chat.add_child(Parts.Note.make("%s:  %s" % [asked[i][0], Feed.words(_w, _f, String(asked[i][1]))], false, i > 0))
	var shape := _chat_scroll.size.x if _chat_scroll.size.x > 10.0 else size.x * (0.6 if _wide else 0.94)
	for i in mini(log.size(), 5 if Parts.pc() else 4):
		var row: Dictionary = log[log.size() - 1 - i]
		var first := i == 0
		if i == 1 or first and int(row.w) < _w.week:
			_stamp_line(ago(int(row.w)))
		var says: Array = (asked if first and not open.is_empty() else (row.cm as Array)).map(func(c: Array) -> Array: return [c[0], Feed.words(_w, _f, String(c[1]), row)])
		if row.has("re") and not (first and not open.is_empty()):
			says.append([Social.handle(_w.fighter(int(row.o))) if _w.fighter(int(row.o)) != null else "", String(row.re), 1])
		var post := Posts.Post.make(_w, _f, row, says, shape > 700.0, first and live)
		if int(row.g) == 2 and (first or i < 3):
			post.stamp(I18n.t("Recorde") if first and bool(_fresh.get("record", false)) else I18n.t("Pegou fogo"))
		_chat.add_child(_spaced(post, 4 if first else 10, 4))
		if first:
			if live:
				fans.run_to(float(now), 2.2)
				var rows: Array = (_fresh.get("rows", []) as Array).filter(func(r: Array) -> bool: return String(r[0]) != I18n.t("Seguidores"))
				if not rows.is_empty():
					_stamp_line("   ·   ".join(rows.map(func(r: Array) -> String: return "%s  %s" % [r[0], r[1]])))
			_passer_by()
	_fresh = {}
	for i in open.size():
		var c: Dictionary = open[i]
		var silent := String(c.k) == "silencio"
		var r := Parts.Reply.make(I18n.t(String(c.t)) if silent else Feed.words(_w, _f, String(c.t)), "" if silent else I18n.t(String(Feed.NAMES[c.k])), _post.bind(i))
		var pic := Feed.photo(_w, _f, String(c.k))
		if not pic.is_empty():
			r.thumb = Posts.Poster.stored(pic)
		(_answers if not _wide else _pair()).add_child(r)
	_top()


## A grade das respostas desta página (a mesma para as quatro legendas).
func _pair() -> GridContainer:
	for c: Node in _answers.get_children():
		if c is GridContainer:
			return c
	return _grid()


func _top() -> void:
	await get_tree().process_frame
	if is_instance_valid(_chat_scroll):
		_chat_scroll.scroll_vertical = 0


## Alguém que apareceu nos comentários e espera resposta dele.
func _passer_by() -> void:
	var t := Feed.talk(_w, _f)
	if t.is_empty():
		return
	_stamp_line(String(t.who))
	_chat.add_child(Parts.Note.make(Feed.words(_w, _f, String(t.t), t), false, true))
	if int(t.said) >= 0:
		var said: Array = t.a[int(t.said)]
		_chat.add_child(Parts.Note.make(Feed.words(_w, _f, String(said[0]), t), true, false))
		_chat.add_child(Parts.Note.make(Feed.words(_w, _f, String(said[2]), t), false, false))
		if int(t.n) > 0:
			_stamp_line(I18n.t("+%s seguidores") % Fmt.thousands(int(t.n)))
		return
	var g := GridContainer.new()
	g.columns = 2 if _wide else 1
	g.add_theme_constant_override(&"h_separation", 6)
	g.add_theme_constant_override(&"v_separation", 6)
	_chat.add_child(_spaced(g, 10, 6))
	for i in (t.a as Array).size():
		var cash := float((t.a[i][1] as Dictionary).get("cash", 0.0))
		g.add_child(Parts.Reply.make(Feed.words(_w, _f, String(t.a[i][0]), t), Fmt.money(absf(cash)) if cash < 0.0 else "", func() -> void:
			Sfx.click()
			_fans = Social.followers(_f)
			Feed.answer(_w, _f, i)
			GameManager.save_now()
			refresh()))


func _post(i: int) -> void:
	Sfx.click()
	var all := Feed.choices(_w, _f)
	if i >= all.size():
		return
	var pic := Feed.photo(_w, _f, String(all[i].k))
	_fans = Social.followers(_f)
	_fresh = Feed.publish(_w, _f, i, float(pic.get("s", 0.0)), Feed.freeze(_w, String(pic.get("p", ""))))
	if String(_fresh.get("k", "")) == "silencio":
		_fresh = {}
	GameManager.save_now()
	refresh()


# --- A produção do evento ----------------------------------------------------------------------

func _crew() -> void:
	var rows := Crew.chat(_w, _f)
	if rows.is_empty():
		_who = LIST
		refresh.call_deferred()
		return
	var b := Camp.bout_of(_w, _f)
	var ev := _w.event(b.event_id)
	_title(I18n.t("Produção do evento"), "%s  ·  %s" % [ev.name, GameWorld.fight_date_text(b.week)] if ev != null else GameWorld.fight_date_text(b.week), _letter("P", Parts.RED))
	for i in rows.size():
		if bool(rows[i][2]):
			var print_ := Posts.Poster.stored(Promo.poster_of(_w, b))
			if print_ != null:
				var pic := TextureRect.new()
				pic.texture = print_
				pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
				pic.custom_minimum_size = Vector2(0, 380)
				pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_chat.add_child(_spaced(pic, 12, 0))
			continue
		_chat.add_child(Parts.Note.make(Pedidos.gender(_f, I18n.t(String(rows[i][1]))), bool(rows[i][0]), i > 0 and bool(rows[i][0]) == bool(rows[i - 1][0])))
	match Crew.waits(_w, _f):
		"":
			if Crew.filming(_w, _f) != "" and not AppSettings.no_rigs:
				_reply(I18n.t("Ir para a academia"), "", UIManager.push.bind("place", {"id": "academia"}), false, true)
		"bastidores":
			for k: String in Crew.FILM:
				var r := Parts.Reply.make(Pedidos.gender(_f, I18n.t(String(Crew.FILM[k][0]))), "", _film.bind(k))
				(_answers if not _wide else _pair()).add_child(r)
		"anuncio":
			_reply(I18n.t("Estou indo."), I18n.t("Ensaio do cartaz"), Turn.to_step.bind(_w, _f, "anuncio"), false, true)
			_reply(I18n.t("Usa uma foto antiga."), "", func() -> void:
				Sfx.click()
				Promo.skip(_w, _f, "anuncio")
				GameManager.save_now()
				refresh())
		var step:
			_reply(I18n.t("Estou indo."), Promo.name_of(step), Turn.to_step.bind(_w, _f, step), false, true)
	_to_end()


func _film(k: String) -> void:
	Sfx.click()
	Crew.film(_w, _f, k)
	GameManager.save_now()
	refresh()
