class_name ModeCards
extends RefCounted
## Os modos históricos como cartões prontos para qualquer menu: nome, uma linha curta, a partida
## guardada e como abrir. O menu decide o desenho.
##   key     nome interno
##   title   nome na tela
##   sub     uma linha
##   art     imagem do projeto
##   strip   faixa da imagem, de cima para baixo (−1 = inteira)
##   group   "lutar", "carreira" ou "eventos"
##   resume  o que está guardado, ou ""
##   open    abre o modo

const Reign := preload("res://scripts/systems/reign_run.gd")


static func cards() -> Array:
	return [
		{"key": "historicas", "title": I18n.t("Lutas históricas"), "sub": I18n.t("Repita a noite ou mude o que aconteceu."), "art": "res://assets/ui/eventos/noites.png", "strip": 2,
			"group": "lutar", "resume": "", "open": UIManager.push.bind("historic")},
		{"key": "reinado", "title": I18n.t("Reinado"), "sub": I18n.t("Um cinturão, um desafiante atrás do outro."), "art": "res://assets/ui/eventos/noites.png", "strip": 1,
			"group": "lutar", "resume": _reign(), "open": UIManager.push.bind("reign")},
	]


## "Fulano, 3 defesas" quando há um reinado aberto.
static func _reign() -> String:
	var run: Variant = Reign.restore()
	if run == null or run.state.over != "":
		return ""
	return "%s, %s" % [Fighter.from_dict(run.state.me).short_name(), Fmt.plural(int(run.state.defs), "defesa", "defesas")]
