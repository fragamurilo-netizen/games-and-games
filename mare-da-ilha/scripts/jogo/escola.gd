class_name Escola
extends RefCounted
## Escola de surf: oito lições do controle completo dentro de uma sessão de free surf (a primeira aula,
## do controle fácil, é `Aula`). Cada lição espera o jogador
## fazer o movimento de verdade; nada é cronometrado e cair não custa nada.

signal passou(i: int)
signal formou

const PREMIO := 1000
## Pico e mar da aula: onda comprida, terral fraco, tamanho de gente.
const CFG := {"modo": "livre", "escola": true, "pico": "saquarema", "rivais": [], "cond": {"altura": 1.8, "periodo": 13.0, "vento": 2.5, "hora": 9.2, "chuva": 0.0, "nuvens": 0.35, "semente": 12, "so_serie": true}}

## [título, o que fazer, por quê, teclas]
const LICOES := [
	["Reme", "Segure para a frente e sinta a prancha ganhar velocidade.", "A remada cansa: solte um pouco para o fôlego voltar.", ["cima"]],
	["Aponte para a praia", "Vire a prancha até o bico olhar para a areia.", "Quem está virado para a praia já sai na frente quando a onda chega.", ["esq", "dir"]],
	["Pegue a onda e fique em pé", "Quando a onda levantar a rabeta, reme forte e fique em pé.", "Apertar cedo demais afoga o bico. Espere o aviso aparecer embaixo.", ["cima", "levanta"]],
	["Corra a linha", "Siga na parede por quatro segundos, sempre para o lado aberto.", "Longe da espuma a onda empurra mais. Suba e desça para ganhar velocidade.", ["esq", "dir"]],
	["Faça uma manobra", "Desça até a base, vire para cima e jogue a prancha no alto da onda.", "Quanto mais perto do lábio e mais rápido, mais a manobra vale.", ["cima", "esq", "dir"]],
	["Entre no tubo", "Fique perto da espuma, na altura do peito, e segure quando o lábio cair.", "As próximas ondas vêm mais cavadas. Se o lábio passar na frente, suba a linha.", ["tubo"]],
	["Fure a onda", "Reme para o fundo e mergulhe com a prancha antes de o espumeiro chegar.", "A hora certa é quando ele está a uns três metros.", ["cima", "fura"]],
	["Escolha a sua câmera", "Troque de câmera até achar a que mais gosta. Tem primeira pessoa também.", "Depois de uma onda, dá para rever tudo no replay.", ["camera"]],
]

var se: Sessao
var i := 0
var k := 0.0                 # andamento da lição, 0..1
var t_ok := 9.0              # segundos desde a última lição cumprida
var _cam := -1


func ligar(s: Sessao) -> void:
	se = s
	_cam = s.cam.modo


func pronta() -> bool:
	return i >= LICOES.size()


## O jet-ski da escola devolve o aluno ao pico depois de cada onda; para furar onda, ele volta remando.
func traz() -> bool:
	return i < 6


func manobra(m: Dictionary) -> void:
	var n := str(m["nome"])
	if i == 4 and not n.begins_with("tubo") and not n.begins_with("drop") and n != "cavada":
		k = 1.0
	elif i == 5 and n.begins_with("tubo"):
		k = 1.0


func passo(d: float) -> void:
	t_ok += d
	if pronta():
		return
	var s := se.eu
	match i:
		0:
			k += d / 2.5 if s.remando_forca > 0.25 and s.estado == Surfista.REMANDO else 0.0
		1:
			k += d / 0.8 if s.frente.z > 0.85 and s.estado in [Surfista.REMANDO, Surfista.SENTADO, Surfista.SUBINDO, Surfista.SURFANDO] else 0.0
		2:
			k = clampf(s.t_estado / 1.0, 0.0, 1.0) if s.estado == Surfista.SURFANDO else 0.0
		3:
			k = clampf(s.t_estado / 4.0, 0.0, 1.0) if s.estado == Surfista.SURFANDO else 0.0
		5:
			k = maxf(k, clampf(s.t_tubo / 0.7, 0.0, 1.0)) if s.no_tubo > 0.5 else k
		6:
			if s.estado == Surfista.FURANDO:
				k = 1.0
		7:
			if se.cam.modo != _cam:
				k = 1.0
	if k >= 1.0:
		cumpre()


func cumpre() -> void:
	i += 1
	k = 0.0
	t_ok = 0.0
	_cam = se.cam.modo
	se.mar.cavado = 0.65 if i == 5 else 0.0
	passou.emit(i)
	if pronta():
		formou.emit()
