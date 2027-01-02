extends RefCounted
## O nível do rival na luta jogada. Muda quanto ele avisa, a pausa dentro da série, a leitura e a
## variedade. Atributo, dano e fôlego são os do atleta em qualquer nível: o golpe vale o mesmo dos
## dois lados e ninguém fica mais forte por causa do menu.
const NORMAL := 2
const TOP := 4
const NAMES := ["Fácil", "Leve", "Normal", "Difícil", "Lenda"]
const NOTES := ["Golpe avisado, uma ou duas mãos por vez.", "Avisa menos e já emenda.", "O ritmo de uma luta de verdade.",
	"Lê o que você repete e esconde a entrada.", "Séries longas, quase sem aviso, e castiga cada erro."]
## Tempo entre o corpo armar e o primeiro golpe sair.
const TELL := [1.34, 1.15, 1.0, 0.90, 0.82]
## Tempo entre um golpe e o outro da mesma série.
const LINK := [1.75, 1.30, 1.0, 0.88, 0.78]
## Quantos golpes ele solta por minuto.
const PACE := [0.66, 0.84, 1.0, 1.12, 1.24]
## Quanto ele aprende com o que já viu na luta.
const READ := [0.45, 0.75, 1.0, 1.16, 1.30]
## Golpes a mais ou a menos por série.
const SERIES := [-0.9, -0.4, 0.0, 0.35, 0.7]


static func clean(n: int) -> int:
	return clampi(n, 0, TOP)
