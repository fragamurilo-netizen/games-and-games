class_name GameOptions
extends RefCounted
## Opções do jogador que valem para todas as empresas (ficam em user://work_day_opcoes.cfg).
## censura: liga o mosaico nos momentos íntimos e na piada do chefe de janela fechada. Começa ligada.

const PATH := "user://work_day_opcoes.cfg"
const DEFAULTS := {"censura": true, "qualidade": "", "som": true, "volume": 0.8, "tutorial_ok": false, "dicas": ""}

static var _cfg: ConfigFile


static func _load() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)   # sem arquivo ainda: fica com os padrões
	return _cfg


static func get_value(key: String) -> Variant:
	return _load().get_value("jogo", key, DEFAULTS.get(key))


static func set_value(key: String, value: Variant) -> void:
	_load().set_value("jogo", key, value)
	_cfg.save(PATH)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.root.propagate_notification(NOTIFICATION_OPTIONS_CHANGED)


## Avisa os nós (CensorMosaic escuta) que uma opção mudou.
const NOTIFICATION_OPTIONS_CHANGED := 9101


## Efeitos sonoros das ações e da interface.
static func som() -> bool:
	return bool(get_value("som"))


static func censura() -> bool:
	return bool(get_value("censura"))
