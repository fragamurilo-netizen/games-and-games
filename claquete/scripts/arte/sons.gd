class_name Sons
extends RefCounted
## Mesa de som do jogo: canais separados para música, interface e cena, e notas avulsas da orquestra de bolso (Som).

const CANAIS := {"Musica": "musica", "Interface": "interface", "Cena": "cena"}     ## canal: preferência que guarda o volume


static func canal(nome: String) -> String:
	if AudioServer.get_bus_index(nome) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, nome)
	return nome


static func volume(nome: String, por_cento: float) -> void:
	var i := AudioServer.get_bus_index(canal(nome))
	AudioServer.set_bus_mute(i, por_cento <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.01, por_cento / 100.0)))


## Toca uma nota num grupo de vozes que pertence a quem pediu. A mais antiga cede o lugar.
static func nota(dono: Node, vozes: Array[AudioStreamPlayer], instrumento: String, semitons: float, forca: float, bus := "Cena") -> void:
	if DisplayServer.get_name() == "headless": return
	var v: AudioStreamPlayer = null
	for x in vozes: if not x.playing: v = x
	if v == null:
		if vozes.size() < 20:
			v = AudioStreamPlayer.new()
			v.bus = canal(bus)
			dono.add_child(v)
			vozes.append(v)
		else: v = vozes[0]
	vozes.erase(v)
	vozes.append(v)
	v.stream = Som.amostra(instrumento)
	v.pitch_scale = pow(2.0, semitons / 12.0)
	v.volume_db = linear_to_db(clampf(forca, 0.01, 1.0)) - 5.0
	v.play()


# ---------------------------------------------------------------- toques da interface

const PASTA := "res://assets/sons/"
static var _toques: Array[AudioStreamPlayer] = []
static var _ultimo := 0
static var _raros := {}
static var _forte := 0          ## último som que não é só o ponteiro passando


## Som curto de botão, página ou aviso. Os arquivos nascem em tools/sons. O que faz parte de uma cena vai pelo canal "Cena".
static func toque(nome: String, forca := 1.0, bus := "Interface") -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(PASTA + nome + ".ogg"): return
	var agora := Time.get_ticks_msec()
	if nome == "passa" and agora - _ultimo < 45: return
	_ultimo = agora
	if nome != "passa": _forte = agora
	var v: AudioStreamPlayer = null
	for x in _toques: if is_instance_valid(x) and not x.playing: v = x
	if v == null:
		if _toques.size() >= 6: v = _toques.pop_front()
		else:
			v = AudioStreamPlayer.new()
			Fabrica.add_child(v)
		_toques.append(v)
	v.bus = canal(bus)
	v.stream = load(PASTA + nome + ".ogg")
	v.volume_db = linear_to_db(clampf(forca, 0.01, 1.0))
	v.pitch_scale = randf_range(0.985, 1.015)
	v.play()


## O mesmo, para o que pode acontecer muitas vezes seguidas: respeita um intervalo em segundos.
static func toque_raro(nome: String, forca: float, intervalo: float, bus := "Interface") -> void:
	var agora := Time.get_ticks_msec()
	if agora < int(_raros.get(nome, 0)): return
	_raros[nome] = agora + int(intervalo * 1000.0)
	toque(nome, forca, bus)


## Todo botão responde com som, sem cada tela precisar lembrar disso. Quem já toca o seu tem a vez.
static func liga(arvore: SceneTree) -> void:
	arvore.node_added.connect(func(n):
		if n is BaseButton and not n.has_meta("soa"):
			n.set_meta("soa", true)
			n.pressed.connect(_apertou.bind(n)))


## O carimbo cai em contrato, a caixa registradora abre na compra e a claquete bate no sinal verde: o som vem do que o botão diz.
const PELO_TEXTO := {"Assinar": "carimbo", "Oferecer contrato": "carimbo", "Contratar": "carimbo", "Aprovar": "carimbo", "Dar sinal verde": "claquete", "Rodar": "claquete", "Comprar": "moeda", "Vender": "moeda", "Escrever por": "maquina",
	"Vestir e guardar": "flash", "Usar já": "flash", "Usar esta marca": "flash"}

static func som_do_botao(b: BaseButton) -> String:
	if b.has_meta("valor"): return "papel"
	if b is Button: for k in PELO_TEXTO: if b.text.begins_with(k): return PELO_TEXTO[k]
	return "entra"


static func _apertou(b: BaseButton) -> void:
	var nome := som_do_botao(b)
	(func(): if Time.get_ticks_msec() - _forte > 40: toque(nome, 0.8)).call_deferred()


static func limpa() -> void:
	_toques.clear()
