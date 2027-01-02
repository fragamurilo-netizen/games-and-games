class_name Sfx
extends RefCounted
## Acesso ao autoload AudioManager sem citar o nome dele no código: com --script (testes e
## ferramentas) o Godot compila o script principal antes de registrar os autoloads. Sem o
## autoload, tudo vira nada.


static func _a() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("AudioManager") if tree != null else null


static func click() -> void:
	play("click", -8.0)


static func play(sound: String, volume_db: float = 0.0, pitch_var: float = 0.0) -> void:
	var a := _a()
	if a != null:
		a.play(sound, volume_db, pitch_var)


## O mesmo lance alimenta os efeitos na transmissão e no replay.
static func fight(sound: String, volume_db: float, pitch_var: float, beat: Dictionary) -> void:
	var a := _a()
	if a != null:
		a.play(sound, volume_db, pitch_var, beat)


## Torcida da arena (ver AudioManager): liga com o tamanho da casa, empolgação de 0 a 1, reação.
static func crowd_start(size: float = 1.0) -> void:
	var a := _a()
	if a != null:
		a.crowd_start(size)


static func crowd_stop(fade_s: float = 1.2) -> void:
	var a := _a()
	if a != null:
		a.crowd_stop(fade_s)


static func crowd(level: float) -> void:
	var a := _a()
	if a != null:
		a.crowd(level)


static func react(kind: String, volume_db: float = 0.0) -> void:
	var a := _a()
	if a != null:
		a.react(kind, volume_db)


static func music(track: String, fade_s: float = 1.4, restart: bool = false) -> void:
	var a := _a()
	if a != null:
		a.music(track, fade_s, restart)


## Faixa que veio de fora do jogo (o trecho da música de entrada).
static func music_stream(s: AudioStream, key: String, fade_s: float = 0.3) -> void:
	var a := _a()
	if a != null:
		a.music_stream(s, key, fade_s)


static func apply_volumes() -> void:
	var a := _a()
	if a != null:
		a.apply_volumes()


static func vibrate(ms: int) -> void:
	var a := _a()
	if a != null:
		a.vibrate(ms)


static func screen_changed(screen_name: String) -> void:
	var a := _a()
	if a != null:
		a.screen_changed(screen_name)


## A cabine da transmissão está falando: a torcida abre espaço.
static func voice_over(on: bool) -> void:
	var a := _a()
	if a != null:
		a.voice_over(on)


## O atleta da pessoa está tonto (0 a 1): o som da arena abafa enquanto isto for chamado.
static func daze(k: float) -> void:
	var a := _a()
	if a != null:
		a.daze(k)


## A casa canta "Uh, vai morrer!" (só o palco de uma noite no Brasil chama). Devolve se o coro começou.
static func death_chant() -> bool:
	var a := _a()
	return a != null and bool(a.death_chant())
