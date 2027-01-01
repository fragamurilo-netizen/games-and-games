extends VBoxContainer
## Ajustes da transmissão num lugar só (4.23): vista, velocidade e painel, e os botões que só
## servem de vez em quando. A tela da luta fica com o octógono, o placar e os gritos.

signal action(command: String, value: String)


## `state`: {view, speed, tab, rows: [[comando, ícone, nome]]}. `view`, `speed` ou `tab` vazios tiram
## a linha (a vista não existe no ringue do boxe, o painel não existe com o aparelho deitado).
func setup(state: Dictionary) -> void:
	add_theme_constant_override(&"separation", UITokens.S2)
	custom_minimum_size.x = 524
	add_child(UIKit.label(I18n.t("Transmissão"), "H2"))
	if state.get("view", "") != "":
		var views: Array = []
		for i in AppSettings.FIGHT_VIEWS.size():
			views.append([AppSettings.FIGHT_VIEWS[i], AppSettings.FIGHT_VIEW_NAMES[i]])
		add_child(UIKit.setting(I18n.t("Vista"), UIKit.segment(views, String(state.view), func(k: String): action.emit("view", k))))
	if state.get("speed", "") != "":
		var speeds: Array = []
		for i in AppSettings.FIGHT_SPEEDS.size():
			speeds.append([str(i), "%d×" % int(AppSettings.FIGHT_SPEEDS[i])])
		if state.has("speeds"):
			speeds = state.speeds
		add_child(UIKit.setting(I18n.t("Velocidade"), UIKit.segment(speeds, String(state.speed), func(k: String): action.emit("speed", k))))
	if state.get("tab", "") != "":
		add_child(UIKit.setting(I18n.t("Painel"), UIKit.segment(state.tabs, String(state.tab), func(k: String): action.emit("tab", k))))
	add_child(UIKit.setting(I18n.t("Gráficos da TV"), UIKit.segment(graphics(), str(AppSettings.tv_graphics()), func(k: String): action.emit("graphics", k))))
	add_child(UIKit.setting(I18n.t("Narração"), UIKit.segment(BroadcastBooth.modes(), str(AppSettings.booth), BroadcastBooth.pick)))
	var rows: Array = state.get("rows", [])
	if not rows.is_empty():
		var made: Array = []
		for r: Array in rows:
			made.append(UIKit.menu_row(String(r[1]), String(r[2]), "", func(): action.emit(String(r[0]), "")))
		add_child(UIKit.menu_group(made))
	add_child(UIKit.button(I18n.t("Voltar à luta"), "PrimaryButton", UIManager.close_modal))


static func graphics() -> Array:
	return [["0", I18n.t("Enxutos")], ["1", I18n.t("Completos")], ["2", I18n.t("Nenhum")]]
