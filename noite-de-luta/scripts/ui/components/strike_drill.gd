extends VBoxContainer
## Montagem isolada. Cada golpe escolhe quem inicia ou responde e se passa pela guarda.
const Book := preload("res://scripts/ui/fight2d/technique_library.gd")
const LIMIT := 5
const PATTERNS := {
	"bases":["Um-dois e chute", ["jab","direto","chute_baixo"], [0,0,0], [true,false,false]],
	"levels":["Troca de altura", ["jab","direto_corpo","gancho","chute_alto"], [0,0,0,0], [true,false,true,false]],
	"counter":["Contra-ataque", ["jab","direto","gancho_figado","direto"], [0,0,1,1], [true,true,false,false]]}
var _draft: Array
var _focus_hit: int
var _apply: Callable
var _labels := {}


static func beats(rows: Array, side: int) -> Array:
	var result := []
	for row: Dictionary in rows:
		var beat: Dictionary = Book.sequence(Book.group(row.k),row.k,1-side if row.other else side,row.guard)[0]
		beat.t += 0.55*result.size()
		beat.drill_step = result.size()+1
		beat.ci = 0
		if not result.is_empty():
			var previous: Dictionary = result.back()
			if previous.side==beat.side:
				beat.ci = previous.ci+1
			else:
				beat.ctr = not previous.hit
				if beat.ctr:
					beat.intercept = previous.def
		result.append(beat)
	return result


func open(current: Array, focus: int, first: String, apply: Callable) -> void:
	name = "Sequencia"
	_apply = apply
	_focus_hit = focus
	_draft = current.duplicate(true)
	add_theme_constant_override("separation",12)
	for k: String in FightEngine.STRIKES:
		_labels[k] = String(FightEngine.STRIKE_NAMES.get(k,k)).trim_prefix("uma ").trim_prefix("um ").capitalize()
	if _draft.is_empty():
		_draft = [{"k":first,"other":false,"guard":false},{"k":"direto" if first!="direto" else "gancho","other":false,"guard":false}]
		_focus_hit = 1
	_paint()
	UIManager.show_modal(self,true)


func _examples() -> void:
	var options := []
	for k: String in PATTERNS:
		options.append([k,PATTERNS[k][0]])
	PickSheet.open("Exemplos",options,"",_example)


func _example(key: String) -> void:
	var row: Array = PATTERNS[key]
	_draft.clear()
	for i in row[1].size():
		_draft.append({"k":row[1][i],"other":row[2][i]==1,"guard":row[3][i]})
	_focus_hit = _draft.size()-1
	_paint()


func _paint() -> void:
	var focus_name := ""
	if is_inside_tree():
		var owner := get_viewport().gui_get_focus_owner()
		if owner!=null and is_ancestor_of(owner):
			focus_name = owner.name
	UIKit.clear(self)
	add_child(UIKit.section_header(I18n.t("Sequência"),I18n.t("Exemplos"),_examples))
	add_child(UIKit.label(I18n.t("Até cinco golpes. O número claro é onde o treino para no contato."),"Small",true))
	for i in _draft.size():
		var slot: Dictionary = _draft[i]
		var line := UIKit.hbox(6)
		var target := _key(str(i+1),"Focar%d" % i,func():
			_focus_hit = i
			_paint(),i==_focus_hit)
		target.accessibility_name = I18n.t("Parar no golpe %d") % (i+1)
		target.custom_minimum_size.x = 54
		line.add_child(target)
		var btn := _key(_labels[slot.k],"Golpe%d" % i,_pick.bind(i))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		line.add_child(btn)
		line.add_child(_key(I18n.t("Rival") if slot.other else I18n.t("Base"),"Autor%d" % i,func():
			slot.other = not slot.other
			_paint()))
		line.add_child(_key(I18n.t("Defende") if slot.guard else I18n.t("Entra"),"Defesa%d" % i,func():
			slot.guard = not slot.guard
			_paint()))
		var remove := _key("×","Excluir%d" % i,func():
			_draft.remove_at(i)
			if _focus_hit>i or _focus_hit>=_draft.size():
				_focus_hit -= 1
			_paint())
		remove.custom_minimum_size.x = 48
		remove.disabled = _draft.size()<=2
		remove.accessibility_name = I18n.t("Excluir golpe %d") % (i+1)
		line.add_child(remove)
		add_child(line)
	if _draft.size()<LIMIT:
		add_child(ProgrammeLine.make(I18n.t("Mais um golpe"),"%d/%d" % [_draft.size(),LIMIT],_pick.bind(_draft.size())))
	var start := UIKit.button(I18n.t("Treinar a sequência"),"PrimaryButton",func():
		UIManager.close_modal()
		_apply.call(_draft,_focus_hit))
	start.name = "Treinar"
	add_child(start)
	if focus_name!="":
		var pick := find_child(focus_name,true,false) as Button
		if pick==null or pick.disabled:
			pick = find_child("Focar%d" % _focus_hit,true,false) as Button
		if pick!=null:
			pick.grab_focus.call_deferred()


static func _key(words: String, id: String, act: Callable, on := false) -> Button:
	var b := UIKit.button(words,"InkButton" if on else "GhostButton",act)
	b.name = id
	b.custom_minimum_size.y = UITokens.H_BUTTON_SM
	return b


func _pick(i: int) -> void:
	var families := []
	for family: String in Book.GROUPS:
		if family not in ["estudo","clinch","queda","solo","fin"]:
			families.append([family,Book.GROUPS[family]])
	var key := String(_draft[i].k) if i<_draft.size() else ""
	PickSheet.open("Família do golpe",families,Book.group(key),func(family: String):
		var modal := UIKit.vbox(8)
		modal.add_child(UIKit.section_header(Book.GROUPS[family]))
		var grid := PickSheet.grid(Book.items(family),key,func(k: String):
			UIManager.close_modal()
			if i==_draft.size():
				_draft.append({"k":k,"other":_draft.back().other,"guard":false})
			else:
				_draft[i].k = k
			_focus_hit = i
			_paint(),2 if UILayout.is_landscape() else 1)
		for button: Button in grid.get_children():
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		modal.add_child(grid)
		UIManager.show_modal(modal,true))
