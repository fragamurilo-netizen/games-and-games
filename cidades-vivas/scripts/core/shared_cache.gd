class_name SharedCache
extends RefCounted
## Dicionário que pode ser lido e escrito de várias threads ao mesmo tempo. Guarda o que os
## construtores de veículo reaproveitam entre um modelo e outro (materiais, rodas, medidas),
## porque os moldes são montados em paralelo (ver VehicleCache.prepare_all).

var _data := {}
var _lock := Mutex.new()


func read(key: Variant, fallback: Variant = null) -> Variant:
	_lock.lock()
	var out: Variant = _data.get(key, fallback)
	_lock.unlock()
	return out


## Grava só se ninguém gravou antes. Devolve o que ficou valendo.
func store(key: Variant, value: Variant) -> Variant:
	_lock.lock()
	if not _data.has(key):
		_data[key] = value
	var out: Variant = _data[key]
	_lock.unlock()
	return out


## Para o que precisa existir uma vez só (material comparado por identidade).
func fetch(key: Variant, make: Callable) -> Variant:
	_lock.lock()
	if not _data.has(key):
		_data[key] = make.call()
	var out: Variant = _data[key]
	_lock.unlock()
	return out


func values() -> Array:
	_lock.lock()
	var out := _data.values()
	_lock.unlock()
	return out


func clear() -> void:
	_lock.lock()
	_data.clear()
	_lock.unlock()
