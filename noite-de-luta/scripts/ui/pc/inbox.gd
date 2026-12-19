extends "res://scripts/ui/screens/inbox_screen.gd"
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Browser := preload("res://scripts/ui/pc/browser.gd")
var _chosen := 0


func refresh() -> void:
	var w := world()
	Inbox.scan(w)
	var c := reset()
	var pend := Inbox.pending(w)
	var all := Inbox.all(w)
	var unread := Inbox.unread(w)
	var pending := _view == "pend"
	var messages := pend if pending else all
	var bar := UIKit.hbox(10)
	bar.add_child(Kit.button(I18n.t("Pendentes (%d)") % pend.size(), _change.bind("pend"), "", pending))
	bar.add_child(Kit.button(I18n.t("Tudo") + "   %d" % all.size(), _change.bind("tudo"), "", not pending))
	if not pending:
		var filter := OptionButton.new()
		var cats := [""]
		filter.add_item(I18n.t("Todos os assuntos"))
		for m: Dictionary in all:
			var cat := String(m["cat"])
			if not cats.has(cat):
				cats.append(cat)
				filter.add_item(I18n.t(String(Inbox.CATS.get(cat, cat))))
		filter.select(maxi(0, cats.find(_cat)))
		filter.item_selected.connect(func(i: int):
			_cat = cats[i]
			_jump(0))
		bar.add_child(filter)
		if _cat != "" and cats.has(_cat):
			messages = all.filter(func(m: Dictionary): return m["cat"] == _cat)
	bar.add_child(UIKit.spacer())
	if unread > 0:
		bar.add_child(Kit.text_button(I18n.t("Marcar tudo como lido"), func():
			Inbox.mark_all_read(w)
			GameManager.save_now()
			refresh(), "mail"))
	c.add_child(bar)
	if pending:
		_bulk(c, w, pend)
	if messages.is_empty():
		var hint := I18n.t("Nada esperando decisão") if pending else I18n.t("Caixa vazia")
		c.add_child(Kit.line(hint, 34))
		return
	var board := Browser.new()
	c.add_child(board)
	board.setup(messages, _chosen, func(m: Dictionary):
		var cat := String(m["cat"])
		return [I18n.t(String(m["t"])), "%s    /    %s" % [I18n.t(String(Inbox.CATS.get(cat, cat))), GameWorld.week_short(int(m["wk"]))]],
		func(target: VBoxContainer, index: int):
			_chosen = index
			var m: Dictionary = messages[index]
			if not _shown.has(m):
				_shown.append(m)
			var card := InboxKit.card(w, m, refresh)
			for label: Label in card.find_children("*", "Label", true, false):
				if label.max_lines_visible == 3:
					label.max_lines_visible = -1
			target.add_child(card),
		_jump)
	TutorialKit.tip(self, "inbox")


func _change(key: String) -> void:
	_view = key
	_cat = ""
	_jump(0)


func _jump(index: int) -> void:
	_chosen = index
	refresh()
	scroll_to_top()
