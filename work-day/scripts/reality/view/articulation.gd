extends RefCounted


var text := ""
var time := 0.0
var _shape := PackedVector4Array()
var _at := PackedFloat32Array()
var value := Vector4.ZERO


func line(words: String, progress: float) -> void:
	time = clampf(progress, 0.0, 1.0)
	if words == text: return
	text = words
	_at.clear()
	_shape.clear()
	if words.is_empty(): return
	var lower := text.to_lower()
	var pos := 0.0
	_add(pos, Vector4.ZERO)
	for i in lower.length():
		var ch := lower[i]
		var shape := Vector4(0.25, 0.1, 0, 0)
		var duration := 0.83
		if ch in "aáàãâ":
			shape = Vector4(1, 0.3, 0, 0)
			duration = 1.5
		elif ch in "eéêií":
			shape = Vector4(0.49 if ch in "eéê" else 0.32, 1, -0.12, 0)
			duration = 1.25
		elif ch in "oóôõuú":
			shape = Vector4(0.65 if ch in "oóôõ" else 0.29, -0.96, 1, 0)
			duration = 1.43
		elif ch in "bp" or (ch == "m" and i + 1 < lower.length() and lower[i + 1] != " "):
			shape = Vector4(0, -0.14, 0.2, 1)
		elif ch in "fv":
			shape = Vector4(0.1, 0.34, -0.04, 0.44)
		elif ch in "sçzx":
			shape = Vector4(0.16, 0.24, 0.32, 0)
		elif ch in " .,!?:…\n":
			shape = Vector4.ZERO
			duration = 0.53 if ch == " " else 2.9
		_add(pos + duration * 0.5, shape)
		pos += duration
	_add(pos + 0.33, Vector4.ZERO)


func _add(t: float, v: Vector4) -> void:
	_at.append(t)
	_shape.append(v)


func sample(progress: float) -> Vector4:
	if _at.is_empty(): return Vector4.ZERO
	var x := clampf(progress, 0.0, 1.0) * _at[-1]
	var i := clampi(_at.bsearch(x), 1, _at.size() - 1)
	var k := smoothstep(_at[i - 1], _at[i], x)
	return _shape[i - 1].lerp(_shape[i], k)


func step(dt: float, amplitude: float) -> void:
	var goal := sample(time)
	if amplitude >= 0.0:
		goal.x = lerpf(goal.x, clampf(amplitude, 0.0, 1.0), 0.63) * (1.0 - goal.w)
		goal.y *= 0.33 + 0.67 * clampf(amplitude, 0.0, 1.0)
	value = value.lerp(goal, 1.0 - exp(-37.0 * dt))
