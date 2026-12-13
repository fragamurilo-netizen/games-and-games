extends VBoxContainer
## Monta apenas as primeiras linhas. Antecipa o trecho seguinte antes de a
## rolagem alcançá-lo, inclusive nas grades. Sair da tela suspende o trabalho.

var loaded := 0
var _limit := 0
var _fill: Callable
var _list: Container
var _more: Button
var _scroll: ScrollContainer
var _resume := 0


func start(sc: ScrollContainer, list: Container, count: int, fill: Callable, resume: int = 0) -> void:
	_scroll = sc
	_list = list
	_limit = count
	_fill = fill
	_resume = resume
	add_theme_constant_override(&"separation", UITokens.S2)
	add_child(list)
	var first := 2 * (list as GridContainer).columns if list is GridContainer else 6
	for n in mini(first, _limit):
		_append()
	set_process(loaded < _limit or _resume > 0)


func page_button(cb: Callable) -> void:
	_more = UIKit.button("Mostrar mais", "TextButton", cb)
	_more.visible = loaded >= _limit
	add_child(_more)


func extend(count: int, has_next: bool) -> void:
	_limit = count
	_more.hide()
	if not has_next:
		_more.queue_free()
		_more = null
	set_process(true)


func _append() -> void:
	_fill.call(_list, loaded)
	loaded += 1


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _scroll.size.y <= 0.0:
		return
	if _resume > 0:
		_scroll.scroll_vertical = _resume
		if _scroll.scroll_vertical >= _resume or loaded == _limit:
			_resume = 0
	if loaded >= _limit:
		set_process(false)
		return
	var bottom := _list.get_global_rect().end.y
	if _resume <= 0 and bottom > _scroll.get_global_rect().end.y + _scroll.size.y * 0.72:
		return
	var until := Time.get_ticks_usec() + 2700
	for n in mini(3, _limit - loaded):
		_append()
		if Time.get_ticks_usec() >= until:
			break
	if loaded == _limit and _more != null:
		_more.show()
