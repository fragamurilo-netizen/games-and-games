class_name Comemora
extends RefCounted
## Comemoração do gol nos campos: o artilheiro corre, faz a sua festa (deslize de joelhos, soco no ar, dedos para o céu,
## coração, dança, pose fria) e os companheiros chegam para o abraço. O jeito vem do traço de cada atleta. Só a imagem:
## o jogo recomeça do meio de qualquer forma, e quem joga pode pular.

const DURA := 6.8                  # do gol à volta para o meio
const CORRE := 10.5                # metros, no máximo, até o lugar da festa

## De joelhos na grama, tronco para trás e braços abertos.
const DESLIZE := [
	[0.0, {"hip": Vector3(0, 0.74, 0.05), "spine": Vector3(6, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.48, 1.00, 0.12), "hr": Vector3(-0.48, 1.00, 0.12), "fl": Vector3(0.15, 0.10, -0.24), "fr": Vector3(-0.15, 0.10, -0.20), "flf": Vector3(0.05, -0.8, 0.4), "frf": Vector3(-0.05, -0.8, 0.4), "flp": Vector3(0.1, 0, 1), "frp": Vector3(-0.1, 0, 1)}],
	[0.20, {"hip": Vector3(0, 0.47, -0.02), "rot": Vector3(-14, 0, 0), "spine": Vector3(-12, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.70, 1.02, 0.06), "hr": Vector3(-0.70, 1.02, 0.06), "fl": Vector3(0.20, 0.085, -0.30), "fr": Vector3(-0.20, 0.085, -0.30), "flf": Vector3(0.05, -0.35, -1), "frf": Vector3(-0.05, -0.35, -1), "flp": Vector3(0.2, -0.3, 1), "frp": Vector3(-0.2, -0.3, 1)}],
	[0.80, {"hip": Vector3(0, 0.43, -0.06), "rot": Vector3(-20, 0, 0), "spine": Vector3(-16, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.74, 1.12, 0.02), "hr": Vector3(-0.74, 1.12, 0.02), "fl": Vector3(0.21, 0.085, -0.30), "fr": Vector3(-0.21, 0.085, -0.30), "flf": Vector3(0.05, -0.35, -1), "frf": Vector3(-0.05, -0.35, -1), "flp": Vector3(0.2, -0.3, 1), "frp": Vector3(-0.2, -0.3, 1)}],
	[1.45, {"hip": Vector3(0, 0.48, 0.0), "rot": Vector3(-4, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.34, 1.34, 0.26), "hr": Vector3(-0.34, 1.34, 0.26), "fl": Vector3(0.20, 0.085, -0.36), "fr": Vector3(-0.20, 0.085, -0.36), "flf": Vector3(0.05, -0.35, -1), "frf": Vector3(-0.05, -0.35, -1), "flp": Vector3(0.2, -0.3, 1), "frp": Vector3(-0.2, -0.3, 1)}],
	[2.30, {"hip": Vector3(0, 0.48, 0.0), "spine": Vector3(8, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.36, 1.28, 0.30), "hr": Vector3(-0.36, 1.28, 0.30), "fl": Vector3(0.20, 0.085, -0.36), "fr": Vector3(-0.20, 0.085, -0.36), "flf": Vector3(0.05, -0.35, -1), "frf": Vector3(-0.05, -0.35, -1), "flp": Vector3(0.2, -0.3, 1), "frp": Vector3(-0.2, -0.3, 1)}],
	[3.00, {"hip": Vector3(0, 0.86, 0.0), "spine": Vector3(6, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.40, 1.20, 0.26), "hr": Vector3(-0.40, 1.20, 0.26), "fl": Vector3(0.14, 0.085, 0.06), "fr": Vector3(-0.14, 0.085, -0.08), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1), "flp": Vector3(0.1, 0, 1), "frp": Vector3(-0.1, 0, 1)}],
]
## Salta e soca o ar com a mão boa.
const SOCO := [
	[0.0, {"hip": Vector3(0, 0.86, 0), "spine": Vector3(6, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.30, 1.00, 0.18), "hr": Vector3(-0.30, 0.92, 0.10), "fl": Vector3(0.13, 0.085, 0.08), "fr": Vector3(-0.13, 0.085, -0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.24, {"hip": Vector3(0, 0.70, -0.03), "spine": Vector3(20, 10, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.32, 0.98, 0.26), "hr": Vector3(-0.36, 0.72, -0.18), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.14, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.52, {"hip": Vector3(0, 0.95, 0.02), "spine": Vector3(-8, -14, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.26, 1.06, 0.20), "hr": Vector3(-0.20, 1.98, 0.26), "fl": Vector3(0.12, 0.13, -0.10), "fr": Vector3(-0.12, 0.42, 0.24), "flf": Vector3(0, -0.7, 0.7), "frf": Vector3(0, -0.4, 1), "frp": Vector3(-0.1, 0.1, 1)}],
	[0.80, {"hip": Vector3(0, 0.76, 0.0), "spine": Vector3(12, -4, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.30, 1.02, 0.28), "hr": Vector3(-0.26, 1.30, 0.42), "fl": Vector3(0.15, 0.085, 0.04), "fr": Vector3(-0.15, 0.085, 0.06), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.15, {"hip": Vector3(0, 0.84, 0.0), "spine": Vector3(10, 6, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.24, 1.16, 0.34), "hr": Vector3(-0.24, 0.96, 0.22), "fl": Vector3(0.15, 0.085, 0.06), "fr": Vector3(-0.15, 0.085, -0.04), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.35, {"hip": Vector3(0, 0.80, 0.0), "spine": Vector3(18, -6, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.24, 1.10, 0.30), "hr": Vector3(-0.22, 1.26, 0.44), "fl": Vector3(0.15, 0.085, 0.06), "fr": Vector3(-0.15, 0.085, -0.04), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.90, {"hip": Vector3(0, 0.88, 0.0), "spine": Vector3(-4, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.62, 1.48, 0.10), "hr": Vector3(-0.62, 1.48, 0.10), "fl": Vector3(0.15, 0.085, 0.04), "fr": Vector3(-0.15, 0.085, -0.04), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[2.90, {"hip": Vector3(0, 0.88, 0.0), "spine": Vector3(-6, 0, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.64, 1.54, 0.08), "hr": Vector3(-0.64, 1.54, 0.08), "fl": Vector3(0.15, 0.085, 0.04), "fr": Vector3(-0.15, 0.085, -0.04), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Um joelho no chão e os dois indicadores para o céu.
const CEU := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(8, 0, 0), "head": Vector3(6, 0, 0), "hl": Vector3(0.26, 0.96, 0.22), "hr": Vector3(-0.26, 0.96, 0.22), "fl": Vector3(0.13, 0.085, 0.16), "fr": Vector3(-0.13, 0.085, -0.18), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.45, {"hip": Vector3(0, 0.50, 0.02), "spine": Vector3(12, 0, 0), "head": Vector3(14, 0, 0), "hl": Vector3(0.16, 0.86, 0.36), "hr": Vector3(-0.16, 0.86, 0.36), "fl": Vector3(0.16, 0.085, 0.40), "fr": Vector3(-0.13, 0.12, -0.38), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0, -1, 0.35), "flp": Vector3(0.1, 0.6, 1), "frp": Vector3(-0.1, -0.4, 1)}],
	[0.95, {"hip": Vector3(0, 0.52, 0.02), "spine": Vector3(-6, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.30, 1.52, 0.22), "hr": Vector3(-0.30, 1.52, 0.22), "fl": Vector3(0.16, 0.085, 0.40), "fr": Vector3(-0.13, 0.12, -0.38), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0, -1, 0.35), "flp": Vector3(0.1, 0.6, 1), "frp": Vector3(-0.1, -0.4, 1)}],
	[2.30, {"hip": Vector3(0, 0.52, 0.02), "spine": Vector3(-8, 0, 0), "head": Vector3(-27, 0, 0), "hl": Vector3(0.28, 1.56, 0.20), "hr": Vector3(-0.28, 1.56, 0.20), "fl": Vector3(0.16, 0.085, 0.40), "fr": Vector3(-0.13, 0.12, -0.38), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0, -1, 0.35), "flp": Vector3(0.1, 0.6, 1), "frp": Vector3(-0.1, -0.4, 1)}],
	[3.00, {"hip": Vector3(0, 0.88, 0.0), "spine": Vector3(2, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.34, 1.30, 0.26), "hr": Vector3(-0.34, 1.30, 0.26), "fl": Vector3(0.14, 0.085, 0.08), "fr": Vector3(-0.14, 0.085, -0.06), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Coração com as mãos no peito e, depois, com os braços por cima da cabeça, para a arquibancada.
const CORACAO := [
	[0.0, {"hip": Vector3(0, 0.88, 0), "spine": Vector3(2, 0, 0), "head": Vector3(-4, 0, 0), "hl": Vector3(0.28, 1.04, 0.22), "hr": Vector3(-0.28, 1.04, 0.22), "fl": Vector3(0.14, 0.085, 0.06), "fr": Vector3(-0.14, 0.085, -0.06), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.45, {"hip": Vector3(0, 0.89, 0), "spine": Vector3(-3, 0, 0), "head": Vector3(-4, 0, 4), "hl": Vector3(0.085, 1.24, 0.33), "hr": Vector3(-0.085, 1.24, 0.33), "hlp": Vector3(1, -0.35, -0.1), "hrp": Vector3(-1, -0.35, -0.1), "hlf": Vector3(-0.55, 0.85, 0.1), "hrf": Vector3(0.55, 0.85, 0.1), "fl": Vector3(0.15, 0.085, 0.05), "fr": Vector3(-0.15, 0.085, -0.05), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[1.10, {"hip": Vector3(0.04, 0.89, 0), "spine": Vector3(-3, 8, 2), "head": Vector3(-5, 4, -4), "hl": Vector3(0.105, 1.27, 0.36), "hr": Vector3(-0.065, 1.27, 0.36), "hlp": Vector3(1, -0.35, -0.1), "hrp": Vector3(-1, -0.35, -0.1), "hlf": Vector3(-0.55, 0.85, 0.1), "hrf": Vector3(0.55, 0.85, 0.1), "fl": Vector3(0.15, 0.085, 0.05), "fr": Vector3(-0.15, 0.085, -0.05), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[1.55, {"hip": Vector3(0, 0.9, 0), "spine": Vector3(-5, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.1, 1.86, 0.1), "hr": Vector3(-0.1, 1.86, 0.1), "hlp": Vector3(1, 0.1, 0.1), "hrp": Vector3(-1, 0.1, 0.1), "hlf": Vector3(-0.8, -0.45, 0.1), "hrf": Vector3(0.8, -0.45, 0.1), "fl": Vector3(0.15, 0.085, 0.05), "fr": Vector3(-0.15, 0.085, -0.05), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[2.05, {"hip": Vector3(0.05, 0.9, 0), "spine": Vector3(-5, 6, 6), "head": Vector3(-8, 0, -5), "hl": Vector3(0.16, 1.85, 0.1), "hr": Vector3(-0.04, 1.85, 0.1), "hlp": Vector3(1, 0.1, 0.1), "hrp": Vector3(-1, 0.1, 0.1), "hlf": Vector3(-0.8, -0.45, 0.1), "hrf": Vector3(0.8, -0.45, 0.1), "fl": Vector3(0.15, 0.085, 0.05), "fr": Vector3(-0.15, 0.085, -0.05), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[2.55, {"hip": Vector3(-0.05, 0.9, 0), "spine": Vector3(-5, -6, -6), "head": Vector3(-8, 0, 5), "hl": Vector3(0.04, 1.85, 0.1), "hr": Vector3(-0.16, 1.85, 0.1), "hlp": Vector3(1, 0.1, 0.1), "hrp": Vector3(-1, 0.1, 0.1), "hlf": Vector3(-0.8, -0.45, 0.1), "hrf": Vector3(0.8, -0.45, 0.1), "fl": Vector3(0.15, 0.085, 0.05), "fr": Vector3(-0.15, 0.085, -0.05), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[3.10, {"hip": Vector3(0, 0.89, 0), "spine": Vector3(-5, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.58, 1.50, 0.16), "hr": Vector3(-0.58, 1.50, 0.16), "fl": Vector3(0.15, 0.085, 0.05), "fr": Vector3(-0.15, 0.085, -0.05), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Braços cruzados e queixo erguido.
const FRIO := [
	[0.0, {"hip": Vector3(0, 0.89, 0), "spine": Vector3(2, 0, 0), "head": Vector3(-2, 0, 0), "hl": Vector3(0.28, 1.00, 0.20), "hr": Vector3(-0.28, 1.00, 0.20), "fl": Vector3(0.16, 0.085, 0.04), "fr": Vector3(-0.16, 0.085, -0.03), "flf": Vector3(0.25, 0, 1), "frf": Vector3(-0.25, 0, 1)}],
	[0.55, {"hip": Vector3(0, 0.90, -0.01), "spine": Vector3(-5, 0, 0), "head": Vector3(-7, 0, 0), "hl": Vector3(-0.15, 1.20, 0.25), "hr": Vector3(0.15, 1.16, 0.21), "hlp": Vector3(1, -0.5, 0.3), "hrp": Vector3(-1, -0.5, 0.3), "hlf": Vector3(-0.7, 0.45, -0.75), "hrf": Vector3(0.7, 0.3, -0.75), "fl": Vector3(0.19, 0.085, 0.03), "fr": Vector3(-0.19, 0.085, -0.02), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[1.70, {"hip": Vector3(0, 0.90, -0.01), "spine": Vector3(-6, 0, 0), "head": Vector3(-8, 16, 0), "hl": Vector3(-0.15, 1.21, 0.25), "hr": Vector3(0.15, 1.17, 0.21), "hlp": Vector3(1, -0.5, 0.3), "hrp": Vector3(-1, -0.5, 0.3), "hlf": Vector3(-0.7, 0.45, -0.75), "hrf": Vector3(0.7, 0.3, -0.75), "fl": Vector3(0.19, 0.085, 0.03), "fr": Vector3(-0.19, 0.085, -0.02), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[3.00, {"hip": Vector3(0, 0.90, -0.01), "spine": Vector3(-6, 0, 0), "head": Vector3(-6, -14, 0), "hl": Vector3(-0.15, 1.20, 0.25), "hr": Vector3(0.15, 1.16, 0.21), "hlp": Vector3(1, -0.5, 0.3), "hrp": Vector3(-1, -0.5, 0.3), "hlf": Vector3(-0.7, 0.45, -0.75), "hrf": Vector3(0.7, 0.3, -0.75), "fl": Vector3(0.19, 0.085, 0.03), "fr": Vector3(-0.19, 0.085, -0.02), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
]
## Braços por cima dos ombros de quem está ao lado, tronco para dentro da roda.
const ABRACO := [
	[0.0, {"hip": Vector3(0, 0.88, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-4, 0, 0), "hl": Vector3(0.34, 1.16, 0.34), "hr": Vector3(-0.34, 1.16, 0.34), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.14, 0.085, -0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.86, 0.02), "spine": Vector3(16, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.46, 1.42, 0.40), "hr": Vector3(-0.46, 1.38, 0.40), "fl": Vector3(0.15, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.75, {"hip": Vector3(0, 0.80, 0.02), "spine": Vector3(20, 6, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.46, 1.36, 0.42), "hr": Vector3(-0.44, 1.32, 0.44), "fl": Vector3(0.15, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.15, {"hip": Vector3(0, 0.88, 0.02), "spine": Vector3(14, -6, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.45, 1.44, 0.40), "hr": Vector3(-0.46, 1.42, 0.40), "fl": Vector3(0.15, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.60, {"hip": Vector3(0, 0.82, 0.02), "spine": Vector3(19, 4, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.46, 1.38, 0.42), "hr": Vector3(-0.44, 1.34, 0.44), "fl": Vector3(0.15, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[2.20, {"hip": Vector3(0, 0.88, 0.0), "spine": Vector3(6, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.32, 1.20, 0.30), "hr": Vector3(-0.32, 1.20, 0.30), "fl": Vector3(0.14, 0.085, 0.06), "fr": Vector3(-0.14, 0.085, -0.06), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
const FESTAS := {"joelhos": DESLIZE, "soco": SOCO, "ceu": CEU, "coracao": CORACAO, "frio": FRIO}
const POR_TRACO := {
	"explosivo": ["joelhos", "soco", "joelhos"], "showman": ["joelhos", "coracao", "frio"], "brincalhao": ["coracao", "soco", "joelhos"],
	"emotivo": ["ceu", "joelhos", "coracao"], "timido": ["ceu", "coracao", "soco"], "calmo": ["ceu", "soco", "coracao"],
	"focado": ["soco", "ceu", "soco"], "frio": ["frio", "soco", "frio"],
}

var festa := ""
var t0 := -1.0                     # quando a pose começou (st_t)
var lugar := Vector3.ZERO
var _eixo := Vector3.ZERO
var _vel := 0.0
var _roda := {}                    # companheiro: lugar na roda
var livre := false                 # quem joga pegou o artilheiro na mão
var _toque := 0.0                  # último comando dado (st_t)
var _rumo := Vector3.ZERO          # para onde ele corre, já em coordenadas do campo

## Botão de cada festa. O de passe fica para seguir o jogo.
const BOTOES := {"x": "joelhos", "y": "ceu", "b": "coracao", "l": "frio", "m": "soco"}
const DICA := "{dir} corre  ·  {x} joelhos  {y} para o céu  {b} coração  {l} braços cruzados  {m} soco no ar  ·  {a} segue o jogo"
const LIMITE := 16.0               # segundos, no máximo, de festa na mão de quem joga


static func vale(s: TeamSport) -> bool:
	return s.kind in ["futebol", "hoquei", "lacrosse"] and int(Save.opt("festa")) == 0


func dura(s: TeamSport) -> float:
	if livre:
		return minf(LIMITE, maxf(DURA, _toque + 3.0))
	return DURA if vale(s) and s.draw_anim and not Hud.calm else 3.4


## O gol é de quem joga e há alguém com o controle na mão?
func pode(s: TeamSport) -> bool:
	return s.draw_anim and vale(s) and not Ctl.bot_on and int(s.shot.get("s", 1)) == 0 and s.last != null and int(s.last.data["s"]) == 0 and not s.last.data["gk"]


## O artilheiro obedece a quem joga: corre para onde a alavanca manda e faz a festa do botão apertado.
func _na_mao(s: TeamSport, h: Mover) -> void:
	var quer := ""
	for b: String in BOTOES:
		if Ctl.hit(b):
			quer = BOTOES[b]
	var d := Ctl.dir
	if not livre:
		if s.st_t < 0.35 or (d.length() < 0.4 and quer == ""):
			return
		livre = true
		if t0 < 0.0:
			h.release()
			h.a.emote_stop()
	if d.length() > 0.2 or quer != "":
		_toque = s.st_t
	if t0 >= 0.0:
		# a festa já feita pode ser largada para correr outra vez ou trocada por outra
		var u := s.st_t - t0
		if u > 0.9 and (quer != "" or d.length() > 0.5) or not h.busy() and u > 0.3:
			h.release()
			t0 = -1.0
			_roda.clear()
	if t0 >= 0.0 or h.air():
		_toque = s.st_t                # enquanto a festa roda o tempo não conta
		return
	_rumo = s._wdir().limit_length(1.0)
	var alvo := h.p + _rumo * 4.0
	alvo.x = clampf(alvo.x, -s.HW - 1.6, s.HW + 1.6)
	alvo.z = clampf(alvo.z, -s.HL - 1.2, s.HL + 1.2)
	h.go(alvo if _rumo.length() > 0.2 else h.p, lerpf(2.0, 7.0 if Ctl.held("r") else 5.6, _rumo.length()))
	h.face = null
	lugar = h.p
	if _rumo.length() > 0.2 and h.v.length() > 3.0 and not h.a.reacting():
		h.a.emote_seq([[["bracos", "torcida"][int(s.st_t) % 2], 1.6]])
	if quer != "":
		festa = quer
		if s.pitch == "futsal" and festa == "joelhos":
			festa = "soco"
		_pose(s, h)
		if festa != "joelhos":
			h.face = Vector3(s.cam.position.x, 0, s.cam.position.z)
			_eixo = h.p.direction_to(h.face)


func passo(s: TeamSport, dt: float) -> void:
	var lado := int(s.shot.get("s", 0))
	var h: Mover = s.last if s.last != null and int(s.last.data["s"]) == lado else null
	if s.st_t <= dt * 1.5:
		_comeca(s, h, lado)
	for m: Mover in s.all:
		if m.data.has("fora") or m == h:
			continue
		if int(m.data["s"]) == lado:
			if m.data["gk"]:
				if s.draw_anim and s.st_t < 0.1 and not m.busy():
					m.a.emote_seq([["bracos", 1.6], ["punho", 1.2]])
			else:
				_companheiro(s, m, h)
		elif not m.busy():
			m.go(m.p.move_toward(s.W(1 - lado, Vector2((m.data["base"] as Vector2).x, 0.4)), 1.2), 1.3)
			if s.draw_anim and s.st_t < 0.05:
				m.a.emote_seq([[["lamento", "cabeca", "reclama", "quadril"][int(m.data["i"]) % 4], 3.6]])
				m.a.feel("frustrado", 0.75, 3.2)
	if h == null:
		return
	if pode(s):
		_na_mao(s, h)
	if livre:
		if t0 >= 0.0 and festa == "joelhos":
			_desliza(s, h)
		return
	if t0 < 0.0:
		if h.busy() or h.air():
			return
		h.go(lugar, 6.2)
		if s.st_t > 0.5 and (h.dist(lugar) < 1.3 or s.st_t > 2.15):
			_pose(s, h)
	elif festa == "joelhos":
		_desliza(s, h)


## O corpo escorrega na direção da corrida e para aos poucos.
func _desliza(s: TeamSport, h: Mover) -> void:
	var u := s.st_t - t0
	h.v = _eixo * _vel * maxf(0.0, 1.0 - u / 1.05)
	h.goal = h.p


func _comeca(s: TeamSport, h: Mover, lado: int) -> void:
	t0 = -1.0
	livre = false
	_toque = 0.0
	_roda.clear()
	if h == null:
		return
	var op: Array = POR_TRACO.get(str(h.a.info.get("traco", "")), ["soco", "joelhos", "ceu"])
	festa = op[posmod(int(h.a.info.get("semente", 0)) + int(s.pts[lado]), op.size())]
	var escolha := str(h.a.info.get("festa", ""))
	if FESTAS.has(escolha):
		festa = escolha                 # a do editor de atletas
	if s.pitch == "futsal" and festa == "joelhos":
		festa = "soco"                  # no piso duro ninguém desliza de joelhos
	var canto := Vector3((signf(h.p.x) if absf(h.p.x) > 0.5 else 1.0) * (s.HW - 2.4), 0, s.dz(lado) * (s.HL - 3.0))
	lugar = h.p.move_toward(canto, CORRE if s.pitch == "campo" else 6.5)
	lugar.y = 0.0
	if s.draw_anim:
		h.a.emote_seq(Athlete.Presentation.goal(h.a.info, int(s.pts[lado]), true))
		h.a.feel("euforia", 1.0, DURA)


func _pose(s: TeamSport, h: Mover) -> void:
	t0 = s.st_t
	_eixo = Vector3(sin(h.yaw), 0, cos(h.yaw))
	_vel = clampf(h.v.length() + 0.4, 2.0, 5.6)
	h.goal = h.p
	if festa != "joelhos":
		# quem para mostra a festa para a câmera e para a arquibancada
		h.face = h.p + _eixo * 4.0
	if s.draw_anim:
		h.a.emote_stop()
	h.act(FESTAS[festa])
	if festa == "soco":
		h.leap(0.34, 0.52)


## Cada companheiro tem um lugar na roda em volta do artilheiro. Os que estão longe chegam depois e ficam pulando.
func _companheiro(s: TeamSport, m: Mover, h: Mover) -> void:
	if h == null:
		if not m.busy():
			m.go(m.p, 2.0)
		return
	if s.st_t < 0.05 and s.draw_anim and not m.busy():
		var score := int(s.pts[int(m.data["s"])])
		m.a.emote_seq(Athlete.Presentation.goal(m.a.info, score, false, m.dist(h.p)))
		m.a.feel("feliz", 0.85, DURA)
	if t0 < 0.0:
		if not m.busy():
			# com o artilheiro solto os outros correm atrás dele, sem atropelar
			m.go(lugar if not livre else h.p + (m.p - h.p).normalized() * (1.5 + 0.35 * float(int(m.data["i"]) % 5)), 5.4)
		return
	if not _roda.has(m):
		# primeiro os lados e as costas do artilheiro: a frente fica livre para a imagem
		var n := _roda.size()
		var g: float = [2.35, -2.35, 1.55, -1.55, 3.1, 2.0, -2.0, 2.75, -2.75][n % 9]
		_roda[m] = [g, 1.02 + 0.62 * float(n / 5), false]
	var r: Array = _roda[m]
	var yaw := atan2(_eixo.x, _eixo.z) + float(r[0])
	var pos := h.p + Vector3(sin(yaw), 0, cos(yaw)) * float(r[1])
	if m.busy():
		return
	m.face = h.p
	var perto := m.dist(pos) < 0.35
	# só abraça quem já está de pé: durante o deslize e o joelho no chão os outros esperam em volta
	var livre: bool = festa in ["soco", "frio", "coracao"] and s.st_t - t0 > 1.3 or s.st_t - t0 > 2.9
	m.go(pos, 5.6 if m.dist(pos) > 2.0 else 2.6)
	if perto and livre and not r[2] and float(r[1]) < 1.1:
		r[2] = true
		m.act(ABRACO)
	elif perto and s.draw_anim and not m.a.reacting():
		var near := float(r[1]) < 1.1
		var happy := str(m.a.info.get("traco", "")) in ["showman", "brincalhao", "explosivo"]
		m.a.emote_seq([["pulinhos" if happy else "punho", 1.42], ["aplauso" if near else "salute_team", 2.10]])


## Quem joga pode voltar ao jogo antes.
func pulou(s: TeamSport) -> bool:
	return s.st_t > 1.0 and not Ctl.bot_on and (Ctl.hit("ok") or Ctl.hit("a"))


## A câmera corre com o artilheiro e depois fecha de baixo, na frente dele. Devolve [lugar, mira, lente, rapidez].
func camera(s: TeamSport) -> Array:
	var w := s.scorer_pos()
	if livre:
		# enquanto quem joga comanda, a imagem fica sempre do mesmo lado: a alavanca não troca de sentido
		var parado := smoothstep(0.0, 1.2, s.st_t - t0) if t0 >= 0.0 else 0.0
		return [w + Vector3(1.4, lerpf(2.5, 1.5, parado), lerpf(8.4, 5.2, parado)), w + Vector3(0, 1.1, 0), 40.0, 3.0]
	if t0 < 0.0:
		return [w + Vector3(3.2, 1.9, 5.4), w + Vector3(0, 1.35, 0), 42.0, 3.4]
	var u := s.st_t - t0
	var f := _eixo.rotated(Vector3.UP, 0.42 - 0.10 * u)
	var d := 4.7 - 0.22 * u
	var baixo := festa in ["joelhos", "ceu"]
	return [w + f * d + Vector3(0, 0.75 if baixo else 1.15, 0), w + Vector3(0, 0.92 if baixo and u < 2.6 else 1.32, 0), 36.0, 4.2]
