class_name PhotoCrop
extends RefCounted
## Janela para arrastar e dar zoom no retrato já salvo, ou voltar ao recorte automático.


class Frame:
	extends Control
	var texture: ImageTexture
	var center: Vector2
	var side: float
	var dragging := false

	func _init(img: Image) -> void:
		texture = ImageTexture.create_from_image(img)
		var initial := PortraitStandard.square_in(img)
		center = initial.get_center()
		side = initial.size.x
		custom_minimum_size = Vector2(272, 340)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func frame() -> Rect2i:
		var span := roundi(side)
		var edge := texture.get_size() - Vector2.ONE * side
		var origin := (center - Vector2.ONE * side * 0.5).clamp(Vector2.ZERO, edge)
		return Rect2i(Vector2i(origin), Vector2i(span, span))

	func zoom_to(value: float) -> void:
		side = maxf(1.0, roundf(minf(texture.get_width(), texture.get_height()) / value))
		center = frame().get_center()
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			accept_event()
		elif event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			center -= event.relative * side / minf(size.x, size.y)
			var margin := Vector2.ONE * side * 0.5
			center = center.clamp(margin, texture.get_size() - margin)
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var length := minf(size.x, size.y)
		var box := Rect2((size - Vector2.ONE * length) * 0.5, Vector2.ONE * length)
		draw_rect(box, UIColors.INK)
		draw_texture_rect_region(texture, box, Rect2(frame()))
		draw_rect(box, UIColors.ON_INK_MUTED, false, 2.0)


static func present(img: Image, title: String, on_save: Callable, on_auto: Callable = Callable()) -> void:
	var content := UIKit.vbox(UITokens.S2)
	content.custom_minimum_size.x = 480
	content.add_child(UIKit.label(title, "Section", true))
	var preview := Frame.new(img)
	content.add_child(preview)
	content.add_child(UIKit.label(I18n.t("Arraste a foto e ajuste o zoom."), "Small", true))
	var slider := HSlider.new()
	slider.min_value = 1.0
	slider.max_value = 5.0
	slider.step = 0.01
	slider.custom_minimum_size.y = 54
	slider.value = minf(img.get_width(), img.get_height()) / preview.side
	slider.value_changed.connect(preview.zoom_to)
	content.add_child(slider)
	content.add_child(UIKit.button(I18n.t("Salvar retrato"), "PrimaryButton", func(): on_save.call(preview.frame())))
	if on_auto.is_valid():
		content.add_child(UIKit.button(I18n.t("Restaurar recorte automático"), "GhostButton", on_auto))
	content.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", func(): UIManager.close_modal()))
	UIManager.show_modal(content)
