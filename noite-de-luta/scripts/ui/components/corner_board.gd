extends VBoxContainer
## Tela da prancheta. A configuração lembrada é uma preferência local.
## Não há ordens automáticas sem o jogador abrir e confirmar esta tela.
const Book := preload("res://scripts/systems/corner_book.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const GOLD := Color("#FECB78")
const GRAY := Color("#A5B3C9")
const SURFACE := Color("#1B202B")
var _duo: Array
var _draft: Dictionary
var _side: int
var _fixed: bool
var _boxing: bool
var _rounds: int
var _accept: Callable
var _done := false


func open(duo: Array, rounds: int, accept: Callable, fixed_side := -1, boxing := false, current := {}) -> void:
	name = "Prancheta"
	_duo = duo
	_rounds = rounds
	_side = maxi(fixed_side,0)
	_fixed = fixed_side>=0
	_boxing = boxing
	_accept = accept
	_draft = current.duplicate() if Book.valid(current,boxing) else Book.load_last(boxing)
	if _draft.is_empty():
		_draft = _recommend()
	add_theme_constant_override("separation",10)
	_paint()
	UIManager.show_modal(self, true)


func _recommend() -> Dictionary:
	return Book.recommend(_duo[_side],_duo[1-_side],_boxing)


func _field(key: String) -> Button:
	var signal_key := key.begins_with("if")
	var table := Book.SIGNALS if signal_key else Book.NAMES
	var b := Kit.button(I18n.t(table[_draft[key]]),_choose.bind(key),"down",false,23)
	b.name = key
	b.clip_text = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Kit.WIDE
	b.add_theme_stylebox_override("normal",Kit.surface(Color("#292F3C") if signal_key else Color("#353C49"),11))
	return b


func _choose(key: String) -> void:
	var signal_key := key.begins_with("if")
	var table := Book.SIGNALS if signal_key else Book.NAMES
	var list := UIKit.vbox(7)
	list.add_child(UIKit.section_header(I18n.t("Quando mudar" if signal_key else "Instrução do córner")))
	for id: String in Book.options(_boxing,signal_key):
		if signal_key and id!="off" and id==_draft["if2" if key=="if1" else "if1"]:
			continue
		var b := UIKit.button(I18n.t(table[id]),"PrimaryButton" if _draft[key]==id else "GhostButton",func():
			UIManager.close_modal()
			_draft[key] = id
			_paint()
			var button := find_child(key,true,false) as Button
			if button != null:
				button.grab_focus.call_deferred())
		b.name = "Item_"+id
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(b)
		if not signal_key:
			list.add_child(UIKit.label(I18n.t(Book.EXPLAIN[id]),"Meta",true))
	UIManager.show_modal(list,true)


func _paint() -> void:
	UIKit.clear(self)
	var top := UIKit.vbox(7)
	var f: Fighter = _duo[_side]
	var rival: Fighter = _duo[1-_side]
	var ink := FightHud.corner_color(_side).lightened(.14)
	var head := UIKit.hbox(12)
	head.add_child(Kit.strip(ink,6,32))
	head.add_child(Kit.fitted("PRANCHETA  /  "+("BOXE" if _boxing else "MMA"),32))
	head.add_child(Kit.line("%d R" % _rounds,24,GOLD))
	top.add_child(head)
	if not _fixed:
		var corners := UIKit.hbox(9)
		for i in 2:
			var btn := Kit.button(_duo[i].short_name(),func():
				_side = i
				_paint())
			btn.name = "Canto"+str(i)
			btn.clip_text = true
			btn.size_flags_horizontal = Kit.WIDE
			btn.add_theme_stylebox_override("normal",Kit.surface(FightHud.corner_color(i).darkened(.17) if _side==i else SURFACE,10))
			corners.add_child(btn)
		top.add_child(corners)
	else:
		top.add_child(Kit.fitted(f.short_name().to_upper()+"    ×    "+rival.short_name().to_upper(),28))
	var reach := f.reach_cm - rival.reach_cm
	top.add_child(Kit.fitted("Seu canto   /   %s     •     Alcance %+d cm     •     Cardio %d" % [f.short_name(),reach,roundi(f.a("cardio"))],21,GRAY,false))
	add_child(Kit.panel(top,Color("#0C111A"),17))
	var opening := UIKit.vbox(7)
	var label := UIKit.hbox(13)
	label.add_child(Kit.fitted("PLANO BASE",24,GOLD))
	var reset := Kit.button("Sugestão da equipe",func():
		_draft = _recommend()
		_paint(),"tactics",false,20)
	reset.name = "Recomendar"
	label.add_child(reset)
	opening.add_child(label)
	opening.add_child(_field("start"))
	opening.add_child(UIKit.colored(I18n.t(Book.EXPLAIN[_draft.start]),Color.WHITE,"Small",true))
	add_child(Kit.panel(opening,SURFACE,14))
	if _rounds>1:
		for i in ["1","2"]:
			var block := UIKit.vbox(8)
			var row := UIKit.hbox(12)
			row.add_child(Kit.line("0"+i,29,GOLD))
			row.add_child(_field("if"+i))
			block.add_child(row)
			if _draft["if"+i]!="off":
				var action := UIKit.hbox(12)
				action.add_child(Kit.line("ENTÃO",19,GRAY))
				action.add_child(_field("then"+i))
				block.add_child(action)
			add_child(Kit.panel(block,SURFACE,14))
		add_child(UIKit.label(I18n.t("No intervalo vale a primeira condição atendida. Se nenhuma ocorrer, volta o plano base. Você pode alterar a instrução."),"Small",true))
	var actions := UIKit.hbox(12)
	actions.add_child(Kit.button("Voltar",UIManager.close_modal))
	var go := Kit.button("Aplicar roteiro" if _fixed else "Comandar o córner",_confirm,"play",true)
	go.size_flags_horizontal = Kit.WIDE
	go.name = "Confirmar"
	actions.add_child(go)
	add_child(actions)


func _confirm() -> void:
	if _done or not Book.valid(_draft,_boxing):
		return
	_done = true
	if not Book.save_last(_draft,_boxing):
		UIManager.toast(I18n.t("O plano vale nesta luta. Falhou a gravação da preferência."))
	UIManager.close_modal()
	_accept.call(_side,_draft.duplicate())


static func note(decision: Dictionary) -> Control:
	var v := UIKit.vbox(5)
	var key: String = decision.action
	var line := "REGRA 0%d" % decision.rule if decision.rule>0 else "PLANO BASE"
	v.add_child(Kit.fitted(line+"    /    "+String(decision.reason).to_upper(),20,GOLD))
	v.add_child(Kit.fitted(I18n.t(Book.NAMES[key]).to_upper(),29))
	v.add_child(UIKit.colored(I18n.t(Book.EXPLAIN[key]),GRAY,"Small",true))
	return Kit.panel(v,SURFACE,15)


static func report(rows: Array, who: String, boxing := false) -> Control:
	var v := UIKit.vbox(10)
	v.add_child(Kit.fitted("CÓRNER    /    "+who.to_upper(),28))
	v.add_child(Kit.fitted("Golpes "+("conectados" if boxing else "significativos")+"     •     Aplicados  /  Recebidos",20,GRAY,false))
	for r: Dictionary in rows:
		var row := UIKit.hbox(10)
		row.add_child(Kit.line("R%d" % r.round,24,GOLD))
		row.add_child(Kit.fitted(I18n.t(Book.NAMES.get(r.action,"Manual")).to_upper(),23))
		row.add_child(Kit.line("%d   /   %d" % [r.made,r.taken],22))
		v.add_child(row)
		var bar := UIKit.hbox(2)
		for n in [r.made,r.taken]:
			var line := Kit.strip(Color("#48C9B0") if bar.get_child_count()==0 else Color("#F36860"),0,5)
			line.size_flags_horizontal = Kit.WIDE
			line.size_flags_stretch_ratio = maxf(.01,float(n))
			bar.add_child(line)
		if r.made+r.taken>0:
			v.add_child(bar)
		else:
			bar.free()
		v.add_child(Kit.fitted(r.reason,20,GRAY,false))
	return Kit.panel(v,Color("#101620"),16)
