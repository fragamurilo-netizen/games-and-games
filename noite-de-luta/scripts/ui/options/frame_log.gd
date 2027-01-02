class_name FrameLog
extends Node
## Os quadros da luta aberta, contados enquanto ela corre. A pausa diz com eles como a luta está rodando neste
## aparelho, sem ninguém precisar ligar painel nenhum.

const KEEP := 1200
const FIGHTS := ["fight", "sparring", "boxing_fight"]

static var _ms := PackedFloat32Array()
static var _at := 0
static var _of := 0

var _then := 0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var took := (now - _then) / 1000.0 if _then > 0 else 0.0
	_then = now
	var s := UIManager.current()
	if not is_instance_valid(s) or s.screen_name not in FIGHTS or UIManager.has_modal():
		_then = 0
		return
	# Mais de um segundo não é quadro: é o aparelho bloqueado ou a luta sendo montada.
	if took <= 0.0 or took > 1000.0:
		return
	if s.get_instance_id() != _of:
		_of = s.get_instance_id()
		_ms.clear()
		_at = 0
	if _ms.size() < KEEP:
		_ms.append(took)
	else:
		_ms[_at] = took
		_at = (_at + 1) % KEEP


## {"fps": média, "low": nos momentos pesados (o vigésimo mais lento)}. Vazio antes de uns cinco segundos de luta.
static func stats() -> Dictionary:
	if _ms.size() < 150:
		return {}
	var sorted := _ms.duplicate()
	sorted.sort()
	var sum := 0.0
	for v in sorted:
		sum += v
	return {"fps": roundi(1000.0 * sorted.size() / maxf(sum, 0.001)), "low": roundi(1000.0 / maxf(sorted[floori(sorted.size() * 0.95)], 0.001))}
