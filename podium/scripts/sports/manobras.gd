class_name Manobras
extends RefCounted
## Catálogo de manobras de skate e BMX e a leitura do gesto na alavanca direita.
##
## A alavanca são os pés. Puxar para trás carrega o tail e agacha; o chute para a frente bate e a ponta escolhe a manobra:
## reto é ollie, para um lado kickflip, para o outro heelflip. Começar o chute na diagonal varre o tail e soma o giro do
## shape. Varrer até o lado e soltar é shove-it. Carregar para a frente e chutar para trás é a mesma coisa de nollie.
##
## O giro da tábua é [meias voltas em pé, voltas no eixo comprido]: + é de costas (backside) e + é kickflip.

const PARADO := 0.34
const CHEIO := 0.60

## Nome, pontos e tempo de um giro da tábua. Vale para qualquer combinação de shove e flip.
static func flip(meias: int, voltas: int) -> Array:
	var m := absi(meias)
	var f := absi(voltas)
	var fs := meias < 0
	var nome := ""
	match [f, m]:
		[0, 1]: nome = "FS shove-it" if fs else "Pop shove-it"
		[0, 2]: nome = "360 shove-it"
		[0, 3]: nome = "540 shove-it"
		[1, 0]: nome = "Kickflip" if voltas > 0 else "Heelflip"
		[1, 1]: nome = ("Hardflip" if fs else "Varial kickflip") if voltas > 0 else ("Varial heelflip" if fs else "Inward heelflip")
		[1, 2]: nome = ("360 hardflip" if fs else "360 flip") if voltas > 0 else ("Laser flip" if fs else "360 inward heelflip")
		[1, 3]: nome = "540 flip" if voltas > 0 else "540 heelflip"
		[2, 0]: nome = "Double kickflip" if voltas > 0 else "Double heelflip"
		[2, 1]: nome = "Nightmare flip" if voltas > 0 else "Daydream flip"
		[2, 2]: nome = "360 double flip" if voltas > 0 else "360 double heelflip"
		[3, 0]: nome = "Triple kickflip" if voltas > 0 else "Triple heelflip"
		_: nome = "%dx flip %d" % [f, m * 180]
	var pts: float = [0.0, 6.0, 12.0, 17.0][mini(f, 3)] + [0.0, 2.4, 5.0, 8.5][mini(m, 3)] * (1.0 if f > 0 else 2.1)
	if voltas < 0:
		pts += 0.5
	if f > 0 and m > 0 and (meias < 0) == (voltas > 0):
		pts += 1.6                      # o shape passa entre as pernas: hardflip, inward heelflip
	var dur := maxf([0.0, 0.42, 0.68, 0.94][mini(f, 3)], [0.0, 0.37, 0.50, 0.68][mini(m, 3)]) + (0.07 if f > 0 and m > 0 else 0.0)
	return [nome, pts, dur]


## Nome da manobra quando o corpo gira junto. `meia` são as meias voltas do corpo, + de costas.
static func com_corpo(nome: String, meias: int, voltas: int, meia: int) -> String:
	if meia == 0:
		return nome
	var g := absi(meia) * 180
	var lado := "backside" if meia > 0 else "frontside"
	var junto := signi(meias) == signi(meia) and meias != 0
	if voltas == 0 and junto and absi(meias) == 2:
		return "Bigspin" if g == 180 else ("Biggerspin" if g == 360 else "%s com %d" % [nome, g])
	if absi(voltas) == 1 and junto and absi(meias) == 2 and g == 180:
		return "Bigspin flip" if voltas > 0 else "Bigspin heelflip"
	if absi(voltas) == 1 and junto and absi(meias) == 2 and g == 360:
		return "Gazelle flip"
	if meias == 0 and absi(voltas) == 1 and g == 180:
		return "%s flip" % lado.capitalize() if voltas > 0 else "%s heelflip" % lado.capitalize()
	return "%s %s %d" % [nome, lado, g]


## Encaixes: nome, pontos, inclinação (bico para baixo é +), giro da tábua sobre o ferro (rad), que ponto do shape apoia
## (m a partir do centro) e tombo lateral.
const TRILHOS := {
	"": ["50-50", 5.0, 0.0, 0.0, 0.0, 0.0],
	"u": ["Nosegrind", 7.5, 0.30, 0.0, 0.0, 0.0],
	"d": ["5-0", 7.0, -0.30, 0.0, 0.0, 0.0],
	"l": ["Smith", 8.5, 0.17, 0.30, -0.207, 0.10],
	"r": ["Feeble", 8.0, 0.10, -0.30, -0.207, -0.08],
	"+": ["Boardslide", 7.0, 0.0, PI * 0.5, 0.0, 0.0],
	"u+": ["Noseslide", 7.5, 0.06, PI * 0.5, 0.315, 0.0],
	"d+": ["Tailslide", 8.5, -0.06, PI * 0.5, -0.315, 0.0],
	"l+": ["Crooked", 9.5, 0.26, 0.42, 0.207, 0.14],
	"r+": ["Bluntslide", 11.5, -0.72, PI * 0.5, -0.27, 0.0],
}
## Paradas na borda do bowl: nome, pontos, inclinação, para onde aponta (0 ao longo, 1 para fora, -1 para dentro), apoio.
const BORDAS := {
	"": ["Axle stall", 5.0, 0.0, 0, 0.0], "u": ["Rock to fakie", 6.5, 0.12, 1, 0.0], "d": ["Tail stall", 6.0, -0.16, -1, -0.30],
	"l": ["Disaster", 9.0, -0.10, -1, 0.0], "r": ["Nose stall", 6.5, 0.16, 1, 0.30],
}
## BMX no ferro: apoio nas pedaleiras de um lado. Nome, pontos, empinada (rad; + é frente no alto), torção.
const PEDALEIRAS := {
	"": ["Double peg", 6.0, 0.0, 0.0], "u": ["Toothpick", 9.0, -0.42, 0.0], "d": ["Icepick", 9.0, 0.42, 0.0],
	"l": ["Feeble", 8.0, 0.10, 0.20], "r": ["Smith", 8.5, -0.10, -0.20],
}


# ------------------------------------------------------------------ gesto na alavanca

var carga := ""                     # "" solto, "tail" ou "nose" carregado
var _ini := Vector2.ZERO            # onde a alavanca repousou carregada
var _t := 9.0                       # tempo desde que saiu da carga
var _arco := 0.0
var _ant := Vector2.ZERO
var _pico := 0.0
var _solta := true


## Lê a alavanca (y para a frente). Devolve {} ou {"flip": [meias, voltas], "nollie": bool, "forca": 0..1}.
func ler(v: Vector2, dt: float) -> Dictionary:
	var len := v.length()
	_t += dt
	if len > 0.05 and _ant.length() > 0.05:
		_arco += _ant.angle_to(v) if len > 0.45 else 0.0
	var vel := (v - _ant).length() / maxf(dt, 0.001)
	_ant = v
	var frente := 1.0 if carga == "nose" else -1.0       # lado para o qual a carga puxa
	if carga.is_empty():
		if len < PARADO:
			_solta = true
		if len > CHEIO and absf(v.y) > absf(v.x) * 0.45 and _solta:
			carga = "tail" if v.y < 0.0 else "nose"
			_ini = v
			_arco = 0.0
			_pico = 0.0
			_t = 0.0
		return {}
	_pico = maxf(_pico, vel)
	if v.y * frente > 0.38 and len > CHEIO * 0.9:
		# ainda carregado: a última posição parada diz de onde sai a varrida
		if vel < 3.5:
			_ini = v
			_arco = 0.0
			_pico = 0.0
		_t = 0.0
		return {}
	var nollie := carga == "nose"
	var lado0 := _setor(_ini, frente)
	if v.y * frente < -0.30 and len > 0.55:
		# chute: a ponta escolhe o flip e a diagonal da carga soma o giro do shape
		var ang := atan2(v.x, -v.y * frente)
		var volta := 0 if absf(ang) < 0.33 else (1 if ang < 0.0 else -1)
		var meias := 0
		if volta == 0 and lado0 != 0:
			# da diagonal reto para a frente: o shape passa entre as pernas
			meias = -lado0
			volta = lado0
		elif lado0 != 0:
			# cruzando de um lado ao outro a varrida dá a volta inteira; do mesmo lado, meia volta
			meias = volta * (2 if lado0 == volta else 1)
		return _fim([meias, volta], nollie)
	if len < PARADO:
		# soltou: se varreu até o lado, foi shove-it; se só soltou, desarma
		if absf(_arco) > 0.85 and _t < 0.34:
			var s := -1 if _arco * (1.0 if not nollie else -1.0) > 0.0 else 1
			return _fim([s * (2 if absf(_arco) > 1.75 else 1), 0], nollie)
		if _t < 0.10:
			return {}                   # só está cruzando o meio
		carga = ""
		_solta = true
		return {}
	if _t > 0.42:
		carga = ""
		_solta = false
	return {}


func _fim(giro: Array, nollie: bool) -> Dictionary:
	carga = ""
	_solta = false
	return {"flip": giro, "nollie": nollie, "forca": clampf((_pico - 6.0) / 34.0, 0.0, 1.0)}


## Diagonal em que a alavanca ficou: -1 esquerda, 0 meio, 1 direita.
static func _setor(v: Vector2, frente: float) -> int:
	var a := atan2(v.x, v.y * frente)
	return 0 if absf(a) < 0.40 else (1 if a > 0.0 else -1)


func limpa() -> void:
	carga = ""
	_t = 9.0
	_solta = false
