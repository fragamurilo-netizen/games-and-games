extends "res://scripts/story/dinner_visit.gd"
## Um encontro aceito por ambas as partes. Sair antes de responder cancela
## somente esta ocasião. Depois de responder, o resultado já foi registrado.
const Bistro := preload("res://scripts/story/bistro_room.gd")
const Score := preload("res://scripts/story/bistro_music.gd")
static var _muted := false
static var _theme: AudioStreamWAV
var _music: AudioStreamPlayer
var _toggle: Button
var _gain: Tween


func _source() -> RefCounted:
	return sim.bonds.dates


func _location() -> Room:
	data = DB._read("story/date_bistro.json",{})
	return Bistro.new()


func _opening_lines() -> Array:
	return [
		["host","wide",invitation.welcome,"feliz"],
		["boss","boss",invitation.greeting,"feliz"],
		["host","host",invitation.joke,"entusiasmado"]
	]


func _leave_early() -> void:
	_service.cancel()


func _interface() -> void:
	super()
	_music = AudioStreamPlayer.new()
	add_child(_music)
	if AudioServer.get_bus_index("Music") >= 0:
		_music.bus = &"Music"
	_toggle = _button(_scene,Button.new(),"",_toggle_music)
	_toggle.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toggle.offset_left = -605
	_toggle.offset_right = -344
	_toggle.offset_top = 42
	_toggle.offset_bottom = 100
	_apply_music()


func _toggle_music() -> void:
	_muted = not _muted
	_apply_music()


func _apply_music() -> void:
	_toggle.text = data.music_off if _muted else data.music_on
	if _gain and _gain.is_valid():
		_gain.kill()
	if _muted:
		_music.stop()
		return
	if not _theme:
		_theme = Score.new().render(data.score)
	_music.stream = _theme
	_music.volume_db = -42.0
	_music.play()
	_gain = _music.create_tween()
	_gain.tween_property(_music,"volume_db",1.5,0.65)


func _show() -> void:
	super()
	if _choice >= 0 and _step == _beats.size()-1 and _music.playing:
		if _gain and _gain.is_valid():
			_gain.kill()
		_gain = _music.create_tween()
		_gain.tween_property(_music,"volume_db",-32.0,_duration*0.72).set_delay(_duration*0.25)


func _close() -> void:
	if _gain and _gain.is_valid():
		_gain.kill()
	if is_instance_valid(_music):
		_music.stop()
		_music.stream = null
	super()
