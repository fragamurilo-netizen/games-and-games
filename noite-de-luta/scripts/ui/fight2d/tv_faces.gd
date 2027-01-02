extends Node
## Os dois retratos do placar "com retratos". Pede ao serviço de retratos e guarda o que chegar.

const PX := 96

class Seat extends RefCounted:
	var owner: Node
	var side := 0

	func _on_texture(tex: Texture2D) -> void:
		if is_instance_valid(owner):
			owner.shown[side] = tex

	func _retry() -> void:
		pass

var shown: Array = [null, null]
var _keys := [0, 0]
var _seats: Array = []


func ask(pair: Array, w: GameWorld) -> void:
	for i in 2:
		var spec: Dictionary = Portraits.spec_of(w, pair[i])
		var seat := Seat.new()
		seat.owner = self
		seat.side = i
		_seats.append(seat)
		_keys[i] = Portraits.want(spec, PX, seat)
		shown[i] = Portraits.texture(_keys[i])


func _exit_tree() -> void:
	for i in _seats.size():
		if shown[i] == null:
			Portraits.release(_keys[i], _seats[i])
