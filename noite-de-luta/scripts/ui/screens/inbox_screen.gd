extends BaseScreen
## Caixa de entrada: o que espera resposta, uma linha por assunto com o que fazer na ponta, e os avisos da semana.
## Proposta de luta vem em papel de ingresso, com a resposta embaixo. Com a tela deitada e no computador, a mensagem em
## foco aparece inteira à esquerda. O que apareceu na tela fica lido quando o jogador sai dela.

const LOOK := 0.72

var _view := "pend"
var _cat := ""
var _shown: Array = []


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Caixa de entrada"
	show_nav = false
	max_content_width = 1500.0


func on_hide() -> void:
	for m: Dictionary in _shown:
		Inbox.mark_read(m)
	_shown = []
	GameManager.save_now()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	Inbox.scan(w)
	var pend := Inbox.pending(w)
	var fresh := Inbox.unread(w)
	screen_subtitle = Fmt.plural(fresh, "nova", "novas") if fresh > 0 else ""
	UIManager.refresh_chrome()
	reset()
	_shown = []
	var all := Inbox.all(w)
	if _cat != "":
		all = all.filter(func(m: Dictionary) -> bool: return String(m["cat"]) == _cat)
	var list := pend if _view == "pend" else all.slice(0, 60)
	var page := beside(_open(w, list[0]) if UILayout.side_by_side() and not list.is_empty() else null, LOOK)
	sections([["pend", I18n.t("Para resolver (%d)") % pend.size()], ["tudo", I18n.t("Tudo")]], _view, func(k: String):
		_view = k
		_cat = ""
		refresh(), page)
	if _view == "pend":
		_pending(w, page, pend)
	else:
		_everything(w, page, list, fresh)
	TutorialKit.tip(self, "inbox")


func _pending(w: GameWorld, page: VBoxContainer, pend: Array) -> void:
	if pend.is_empty():
		page.add_child(HubKit.idle(I18n.t("Tudo em dia")))
		return
	_bulk(page, w, pend)
	var box := UIKit.vbox(0)
	page.add_child(box)
	for m: Dictionary in pend:
		var paper := InboxKit.ticket(w, m, refresh) if String(m["act"]) == "offer" else null
		if paper != null:
			box.add_child(UIKit.margin(paper, 0, 6, 0, 14))
			_watch(w, m, paper.find_child("Tap", true, false))
		else:
			_add_line(w, m, box)
		_shown.append(m)


func _everything(w: GameWorld, page: VBoxContainer, list: Array, fresh: int) -> void:
	var bar := UIKit.hbox(UITokens.S2)
	bar.add_child(PickSheet.button(String(Inbox.CATS.get(_cat, "Todos os assuntos")), _pick_cat.bind(w), _cat != "", "Assunto"))
	if fresh > 0:
		var done := UIKit.button("Marcar tudo como lido", "TextButton", func():
			Inbox.mark_all_read(w)
			GameManager.save_now()
			refresh())
		done.size_flags_horizontal = Control.SIZE_SHRINK_END
		bar.add_child(done)
	page.add_child(bar)
	if list.is_empty():
		page.add_child(UIKit.label("Nenhuma mensagem", "Title"))
		return
	var week := -99999
	var box: VBoxContainer
	for m: Dictionary in list:
		if int(m["wk"]) != week:
			week = int(m["wk"])
			box = UIKit.vbox(0)
			box.add_child(UIKit.section_header(_cap(I18n.t(w.weeks_from_now(week)))))
			page.add_child(box)
		if Inbox.is_open(m):
			_add_line(w, m, box)
		else:
			var row := InboxKit.notice(w, m, refresh)
			box.add_child(row)
			_watch(w, m, row.find_child("Tap", true, false))
		_shown.append(m)


func _add_line(w: GameWorld, m: Dictionary, box: VBoxContainer) -> void:
	var line := InboxKit.line(w, m, refresh)
	if box.get_child_count() == 0 and _view == "pend":
		line.name = "PCDefault"
	box.add_child(line)
	_watch(w, m, line)


## Com a coluna da esquerda, a mensagem em foco abre inteira ao lado.
func _watch(w: GameWorld, m: Dictionary, tap: Node) -> void:
	if look != null and tap is BaseButton:
		look.follow(tap as BaseButton, str(m["id"]), _open.bind(w, m))


func _open(w: GameWorld, m: Dictionary) -> Control:
	return InboxKit.letter(w, m, refresh, clampf(UILayout.viewport.y * 0.5, 240.0, 620.0))


func _pick_cat(w: GameWorld) -> void:
	var have := {}
	for m: Dictionary in Inbox.all(w):
		have[String(m["cat"])] = int(have.get(String(m["cat"]), 0)) + 1
	var items: Array = [["", "Todos os assuntos"]]
	for k: String in Inbox.CATS:
		if have.has(k):
			items.append([k, String(Inbox.CATS[k]), str(have[k])])
	PickSheet.open("Assunto", items, _cat, func(k: String):
		_cat = k
		refresh())


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


## Um toque para o que é rotina: o matchmaker fecha cards e cinturões vagos (presidente) e o
## técnico toca os camps como estão (manager). O que pede escolha de verdade continua na lista.
func _bulk(c: Control, w: GameWorld, pend: Array) -> void:
	if w.is_president():
		var n := pend.filter(func(m: Dictionary) -> bool:
			return String(m["act"]) == "org_event" or String(m.get("key", "")).begins_with("vago:")).size()
		if n < 2:
			return
		c.add_child(UIKit.button("Deixar %d com o matchmaker" % n, "GhostButton", func():
			var res := Org.matchmaker_now(w, Inbox.CARD_WEEKS)
			GameManager.save_now()
			var fights := int(res["fights"])
			var belts := int(res["belts"])
			if fights + belts == 0:
				UIManager.toast("Ninguém livre para fechar agora.")
			else:
				Sfx.play("sign", -4.0)
				UIManager.toast("Matchmaker: %s e %s." % [Fmt.plural(fights, "luta fechada", "lutas fechadas"), Fmt.plural(belts, "disputa de cinturão", "disputas de cinturão")], UIColors.GREEN)
			refresh()))
	else:
		var camps := pend.filter(func(m: Dictionary) -> bool: return String(m["act"]) == "camp")
		if camps.size() < 2:
			return
		c.add_child(UIKit.button("Deixar %d camps com o técnico" % camps.size(), "GhostButton", func():
			for m: Dictionary in camps:
				Inbox.handle(m)
			GameManager.save_now()
			UIManager.toast("O técnico toca os camps como estão.", UIColors.GREEN)
			refresh()))
