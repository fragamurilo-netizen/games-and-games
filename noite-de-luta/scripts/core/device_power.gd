class_name DevicePower
extends RefCounted
## Bateria e temperatura do celular, para os ajustes `bateria` e `automatico` de GraphicsOptions. O motor não traz isso: no
## Android quem responde é o próprio sistema. Onde não dá para ler, `known()` é falso e o item nem aparece na tela.

## A cada quantos segundos vale perguntar de novo.
const EVERY := 20.0
## Estados de temperatura do Android (PowerManager): 0 normal, 1 leve, 2 moderado, 3 forte em diante.
const WARM := 2
const HOT := 3

static var charge := -1 ## 0 a 100; -1 quando o aparelho não diz.
static var plugged := true
static var heat := 0
static var _power: Object
static var _battery: Object
static var _tried := false
static var _next := 0.0


static func known() -> bool:
	_open()
	return charge >= 0


static func _open() -> void:
	if _tried:
		return
	_tried = true
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return
	var context: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	if context == null:
		return
	_battery = context.getSystemService("batterymanager")
	_power = context.getSystemService("power")
	_read()


static func _read() -> void:
	if _battery != null:
		var got: Variant = _battery.getIntProperty(4) # BATTERY_PROPERTY_CAPACITY
		charge = int(got) if got is int and int(got) >= 0 and int(got) <= 100 else -1
		var on: Variant = _battery.isCharging()
		plugged = on if on is bool else true
	if _power != null and _power.has_method("getCurrentThermalStatus"): # Android 10 em diante
		var now: Variant = _power.getCurrentThermalStatus()
		heat = int(now) if now is int else 0


## Chamado pela luta aberta. Volta true quando algo que interessa aos ajustes mudou.
static func follow() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next:
		return false
	_next = now + EVERY
	_open()
	if _battery == null and _power == null:
		return false
	var was := [charge < 20, plugged, mini(heat, HOT)]
	_read()
	return was != [charge < 20, plugged, mini(heat, HOT)]
