class_name Aula
extends RefCounted
## Primeira aula: aparece sozinha até a pessoa ter feito cada coisa uma vez. Um passo por vez, sem
## parar o jogo. O que já foi feito fica salvo em Perfil.d["aula"].

signal passou(titulo: String)
signal formou

const PREMIO := 500
const PASSOS := [
	["pegar", "levanta", "Pegue uma onda", "O surfista rema sozinho até a próxima boa"],
	["em_pe", "levanta", "Fique em pé", "Aperte quando o aviso acender"],
	["sobe", "cima", "Suba e desça a parede", "Para cima vai ao lábio, para baixo ganha velocidade"],
	["manobra", "levanta", "Faça uma manobra", "Um toque: ele sobe e bate no lábio"],
	["tubo", "tubo", "Entre no tubo", "Segure quando o lábio começar a cair"],
	["aereo", "levanta", "Voe", "Com velocidade, segure o botão até sair do lábio"],
	["mergulho", "fura", "Mergulhe", "Sentado na prancha. Embaixo d'água, siga para onde olha"],
]
var _alto := false
var _baixo := false
var t_feito := 9.0            # tempo desde o último passo cumprido (animação)


static func feita() -> bool:
	return bool(Perfil.d.get("tutorial", false))


static func _marcas() -> Dictionary:
	if not Perfil.d.has("aula"):
		Perfil.d["aula"] = {}
	return Perfil.d["aula"]


## Índice do passo atual, ou -1 quando acabou.
func atual() -> int:
	if feita():
		return -1
	for i in PASSOS.size():
		if not _marcas().has(PASSOS[i][0]):
			return i
	return -1


func fez(k: String) -> void:
	if feita() or _marcas().has(k):
		return
	for i in PASSOS.size():
		if PASSOS[i][0] == k:
			_marcas()[k] = true
			t_feito = 0.0
			passou.emit(str(PASSOS[i][2]))
	if atual() < 0:
		Perfil.d["tutorial"] = true
		Perfil.ganhar(PREMIO)
		formou.emit()


func passo(dt: float, s: Surfista, f: Facil) -> void:
	if feita():
		return
	t_feito += dt
	if f != null and f.quer_onda:
		fez("pegar")
	if s.estado == Surfista.SURFANDO and s.t_estado > 0.8:
		_alto = _alto or s.altura_parede > 0.72
		_baixo = _baixo or (s.altura_parede < 0.28 and s.altura_parede > 0.0)
		if _alto and _baixo:
			fez("sobe")


func evento(n: String) -> void:
	match n:
		"em_pe": fez("pegar"); fez("em_pe")
		"tubo_entra": fez("tubo")
		"decola": fez("aereo")
		"mergulhou": fez("mergulho")


static func recomecar() -> void:
	Perfil.d["tutorial"] = false
	Perfil.d["aula"] = {}
