extends VBoxContainer
## Montagem isolada. Cada golpe escolhe quem inicia ou responde e se passa pela guarda.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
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
	var top := UIKit.hbox(12)
	top.add_child(Kit.strip(Kit.RED,6,28))
	top.add_child(Kit.fitted("SEQUÊNCIA   /   %02d" % _draft.size(),30))
	top.add_child(Kit.button("Exemplos",_examples,"down"))
	add_child(top)
	add_child(UIKit.label("Monte até cinco golpes. Toque no número para escolher em qual contato pausar.","Small",true))
	for i in _draft.size():
		var slot: Dictionary = _draft[i]
		var line := UIKit.hbox(8)
		var target := Kit.button("%02d" % (i+1),func():
			_focus_hit = i
			_paint(),"",i==_focus_hit)
		target.accessibility_name = "Focar golpe %d" % (i+1)
		target.name = "Focar%d" % i
		line.add_child(target)
		var btn := Kit.button(_labels[slot.k],_pick.bind(i),"down",false,21)
		btn.size_flags_horizontal = Kit.WIDE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		btn.clip_text = true
		line.add_child(btn)
		btn.name = "Golpe%d" % i
		var actor := Kit.button("Rival" if slot.other else "Base",func():
			slot.other = not slot.other
			_paint(),"",false,20)
		actor.name = "Autor%d" % i
		actor.add_theme_color_override("font_color",Color("#84BBFF") if slot.other else Color("#FF9389"))
		line.add_child(actor)
		var guard := Kit.button("Defesa" if slot.guard else "Limpo",func():
			slot.guard = not slot.guard
			_paint(),"",false,20)
		guard.name = "Defesa%d" % i
		line.add_child(guard)
		var remove := Kit.button("×",func():
			_draft.remove_at(i)
			if _focus_hit>i or _focus_hit>=_draft.size():
				_focus_hit -= 1
			_paint())
		remove.name = "Excluir%d" % i
		remove.disabled = _draft.size()<=2
		remove.accessibility_name = "Excluir golpe %d" % (i+1)
		line.add_child(remove)
		add_child(line)
	var controls := UIKit.hbox(10)
	var more := Kit.button("+ Golpe",_pick.bind(_draft.size()))
	more.disabled = _draft.size()>=LIMIT
	controls.add_child(more)
	var start := Kit.button("Treinar sequência",func():
		UIManager.close_modal()
		_apply.call(_draft,_focus_hit),"",true)
	start.name = "Treinar"
	start.size_flags_horizontal = Kit.WIDE
	controls.add_child(start)
	add_child(controls)
	if focus_name!="":
		var pick := find_child(focus_name,true,false) as Button
		if pick==null or pick.disabled:
			pick = find_child("Focar%d" % _focus_hit,true,false) as Button
		if pick!=null:
			pick.grab_focus.call_deferred()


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
