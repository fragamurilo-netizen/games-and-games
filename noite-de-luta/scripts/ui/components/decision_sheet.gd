class_name DecisionSheet
extends RefCounted
## Folha de decisão: o que aconteceu, as opções (cada uma com o que acontece se escolhida) e o
## prazo, com a opção que vale se ninguém responder. A escolha sai na hora (ver Decisions).


static func open(w: GameWorld, id: int, done: Callable) -> void:
	var d := Decisions.by_id(w, id)
	if d.is_empty():
		done.call()
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	var head := UIKit.hbox(UITokens.S2)
	var f := w.fighter(int(d["f"]))
	if f == null and (d.get("a", {}) as Dictionary).has("t"):
		f = w.fighter(int(d["a"]["t"]))
	if f != null:
		head.add_child(FightKit.portrait(w, f, 88))
	var hv := UIKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_child(UIKit.label(String(d["t"]), "Section", true))
	hv.add_child(UIKit.colored(Decisions.due_text(w, d), UIColors.GOLD if int(d["due"]) <= w.week else UIColors.MUTED, "Caps", true))
	head.add_child(hv)
	v.add_child(head)
	v.add_child(UIKit.label(String(d["x"]), "Body", true))
	var opts: Array = d.get("o", [])
	for i in opts.size():
		var o: Array = opts[i]
		var tv := UIKit.vbox(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := UIKit.hbox(8)
		var tl := UIKit.label(String(o[0]), "H3", true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(tl)
		if i == int(d["d"]):
			top.add_child(UIKit.label("Padrão", "Caps"))
		tv.add_child(top)
		if o.size() > 1 and String(o[1]) != "":
			tv.add_child(UIKit.label(String(o[1]), "Small", true))
		var pick := i
		v.add_child(UIKit.tap_row(tv, func():
			var txt := Decisions.resolve(w, int(d["id"]), pick)
			UIManager.close_modal()
			GameManager.save_now()
			Inbox.scan(w)
			done.call()
			if txt != "":
				UIManager.info(String(o[0]), txt), "CardFlat"))
	UIManager.show_modal(v, true)
