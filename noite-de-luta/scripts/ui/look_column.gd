class_name LookColumn
extends Control
## A coluna da esquerda, com a tela deitada e no computador: a peça grande do que está em foco (um cartaz, um retrato).
## Fica parada enquanto a página corre ao lado, e troca quando o foco ou o mouse passa para outra linha da lista.

## O mouse atravessa a lista sem trocar de cartaz a cada linha.
const WAIT := 0.13

var _scroll: ScrollContainer
var _page: Control
var _head: Control
var _key := ""
var _delay: Timer
var _next := Callable()
## As abas da página, que param no alto quando ela corre: a peça para embaixo delas.
var cover: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Acompanha a rolagem da página.
func hold(sc: ScrollContainer, page: Control) -> void:
	_scroll = sc
	_page = page
	settle.call_deferred()


func put(head: Control) -> void:
	# A mesma peça, só com outro conteúdo (a vitrine do cinturão), continua no lugar.
	if _head == head:
		settle.call_deferred()
		return
	if is_instance_valid(_head):
		_head.queue_free()
	_head = head
	add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	custom_minimum_size.y = head.get_combined_minimum_size().y
	head.minimum_size_changed.connect(func():
		if _head == head:
			custom_minimum_size.y = head.get_combined_minimum_size().y)
	settle()


## Troca a peça, se for outra.
func turn(key: String, build: Callable) -> void:
	if key == _key:
		return
	_key = key
	put(build.call())


## Com o foco ou o mouse em `tap`, a coluna mostra o que `build` monta.
func follow(tap: BaseButton, key: String, build: Callable) -> void:
	for s: Signal in [tap.focus_entered, tap.mouse_entered]:
		s.connect(_soon.bind(key, build))


func _soon(key: String, build: Callable) -> void:
	if _delay == null:
		_delay = Timer.new()
		_delay.one_shot = true
		_delay.wait_time = WAIT
		add_child(_delay)
		_delay.timeout.connect(func():
			if _next.is_valid():
				_next.call())
	_next = turn.bind(key, build)
	_delay.start()


func settle() -> void:
	if not is_instance_valid(_head) or not is_instance_valid(_page) or not is_inside_tree():
		return
	var top := global_position.y - _page.global_position.y - (cover.size.y if is_instance_valid(cover) else 0.0)
	_head.position.y = clampf(_scroll.scroll_vertical + UITokens.S2 - top, 0.0, maxf(0.0, size.y - _head.size.y))
	# Mexer na posição antes de a coluna ter largura gravaria a largura mínima da peça como sobra à direita.
	_head.offset_left = 0.0
	_head.offset_right = 0.0
