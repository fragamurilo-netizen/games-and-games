extends RefCounted
## A forma de cada posição no chão. A guarda pode ser fechada ou de borboleta, e quem está por cima pode ficar de pé nela;
## dos cem quilos dá para ir ao joelho na barriga ou ao norte-sul; a montada sobe até as axilas; quem perdeu as costas vira
## de quatro ou é achatado de bruços. O motor escolhe pela intenção e pelo jogo do atleta, a forma muda um pouco as
## contas do que vem depois, e a tela mostra a mesma. "" é a posição comum.
##
## Efeitos, somados às chances que já existem: `passa`, `raspa`, `levanta`, `repoe`, `escapa`; `postura` é a alavanca para
## bater. `subs` multiplica o peso de cada finalização. `cima`: quem escolhe a forma é quem está por cima.

const LIST := {
	"guarda": {
		"borboleta": {"cima": false, "raspa": 0.055, "levanta": 0.035, "passa": 0.03, "postura": -0.07, "subs": {"guilhotina": 1.5, "chave_calcanhar": 1.5, "chave_joelho": 1.5, "triangulo": 0.6, "omoplata": 0.6}},
		"em_pe": {"cima": true, "passa": 0.06, "postura": 0.12, "levanta": 0.05, "escapa": 0.03, "raspa": -0.02, "subs": {"botinha": 2.5, "chave_calcanhar": 2.0, "chave_joelho": 2.0, "triangulo": 0.7, "ezekiel": 0.2}},
	},
	"lateral": {
		"joelho": {"cima": true, "postura": 0.16, "passa": 0.06, "repoe": 0.07, "escapa": 0.02, "subs": {"chave_braco": 1.8, "katagatame": 0.6, "norte_sul": 0.4}},
		"norte_sul": {"cima": true, "postura": -0.09, "passa": -0.05, "repoe": -0.06, "escapa": -0.03, "subs": {"norte_sul": 4.0, "kimura": 2.0, "americana": 0.4, "katagatame": 0.5}},
	},
	"montada": {
		"alta": {"cima": true, "postura": 0.10, "repoe": -0.05, "escapa": -0.01, "subs": {"chave_braco": 1.7, "triangulo": 1.8, "katagatame": 0.8, "ezekiel": 0.5}},
	},
	"costas": {
		"brucos": {"cima": true, "postura": 0.10, "repoe": -0.06, "escapa": -0.02, "subs": {"mata_leao": 1.3, "twister": 0.3}},
		"tartaruga": {"cima": false, "postura": 0.05, "repoe": 0.06, "escapa": 0.03, "subs": {"mata_leao": 0.8, "neck_crank": 1.5, "twister": 1.5}},
	},
}
## Segundos entre uma troca de forma e a próxima chance de trocar.
const EVERY := 7.0

const LINES := {
	"borboleta": ["{a} senta e engancha os dois pés por dentro das coxas de {b}.", "{a} monta a guarda borboleta e procura a raspagem."],
	"em_pe": ["{a} fica de pé dentro da guarda e segura os tornozelos de {b}.", "{a} levanta na guarda para abrir caminho."],
	"joelho": ["{a} sobe com o joelho na barriga de {b}!", "Joelho na barriga: {a} ganha altura para bater."],
	"norte_sul": ["{a} gira para o norte-sul e amassa {b}.", "{a} roda até a cabeça de {b} e trava os quadris."],
	"alta": ["{a} sobe a montada até as axilas de {b}!", "Montada alta de {a}: {b} fica sem os braços."],
	"brucos": ["{a} achata {b} de bruços!", "{a} estica o quadril e {b} fica de barriga na lona."],
	"tartaruga": ["{a} vira de quatro e fecha os cotovelos.", "{a} se fecha na tartaruga para livrar os ganchos."],
}


static func bonus(pos: String, shape: String, key: String) -> float:
	return float(((LIST.get(pos, {}) as Dictionary).get(shape, {}) as Dictionary).get(key, 0.0))


static func sub_weight(pos: String, shape: String, sub: String) -> float:
	var spec: Dictionary = (LIST.get(pos, {}) as Dictionary).get(shape, {})
	return float((spec.get("subs", {}) as Dictionary).get(sub, 1.0))


## O quanto cada forma interessa agora a quem pode escolhê-la. `e` é o motor da luta.
static func wants(e, pos: String) -> Dictionary:
	var tp: int = e.top
	var bt := 1 - tp
	var above := int(e.plans[tp]["por_cima"])
	var below := int(e.plans[bt]["por_baixo"])
	var out := {}
	match pos:
		"guarda":
			if not e.cage:
				out.borboleta = 0.10 + (0.24 if below == 1 else 0.0) + 0.16 * e._tr(bt, "guard") + 0.10 * e._tr(bt, "legs")
			out.em_pe = 0.07 + (0.12 if above in [0, 1] else 0.0) + 0.10 * e._tr(tp, "gnp") + (0.10 if above == 3 else 0.0)
		"lateral":
			out.joelho = 0.08 + (0.22 if above == 0 else 0.0) + 0.14 * e._tr(tp, "gnp")
			out.norte_sul = 0.07 + (0.12 if above == 2 else 0.0) + (0.10 if above == 1 else 0.0) + 0.10 * e._tr(tp, "ride") + (0.22 if e.sigs[tp] in ["norte_sul", "kimura"] else 0.0)
		"montada":
			out.alta = 0.12 + (0.16 if above in [0, 1] else 0.0) + 0.12 * maxf(0.0, e.pin_edge)
		"costas":
			out.brucos = 0.09 + (0.12 if above == 0 else 0.0) + 0.14 * maxf(0.0, e.pin_edge) + 0.08 * e._tr(tp, "ride")
			out.tartaruga = 0.08 + (0.12 if below == 0 else 0.0) + 0.10 * e._tr(bt, "scramble")
	return out
