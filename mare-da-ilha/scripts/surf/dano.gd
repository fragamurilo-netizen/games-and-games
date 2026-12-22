class_name Dano
extends RefCounted
## Estado do corpo e da prancha. Vida por região; corte sangra (e chama tubarão); prancha trinca,
## perde quilha e parte ao meio. Nada de sangue gratuito: o efeito é mancar, remar pior e gastar no reparo.

const PARTES := ["cabeca", "tronco", "braco_e", "braco_d", "perna_e", "perna_d"]
const NOME := {"cabeca": "cabeça", "tronco": "costelas", "braco_e": "braço esquerdo", "braco_d": "braço direito", "perna_e": "perna esquerda", "perna_d": "perna direita"}

var partes := {}
var sangrando := 0.0
var prancha := 1.0            # 1 nova .. 0 partida
var quilhas := 3
var amassados: Array = []     # [posição -1..1, lado] para o desenho
var quebrada := false
var solta := false            # cordinha arrebentada
var rng := RandomNumberGenerator.new()
var ligado := true


func _init() -> void:
	for p: String in PARTES:
		partes[p] = 1.0
	rng.randomize()


func vida() -> float:
	var s := 0.0
	for p: String in PARTES:
		s += partes[p]
	return clampf((s / PARTES.size() - 0.35) / 0.65, 0.0, 1.0)


func andar() -> float:
	return lerpf(0.55, 1.0, minf(partes["perna_e"], partes["perna_d"]))


func remada() -> float:
	return lerpf(0.55, 1.0, minf(partes["braco_e"], partes["braco_d"]))


func sofrer(parte: String, q: float) -> void:
	if not ligado:
		return
	var p := parte if partes.has(parte) else "tronco"
	partes[p] = maxf(partes[p] - q, 0.0)


## Queda com `forca` 0..1.4, `fundo` m de água embaixo. Devolve o que aconteceu, para a tela e a narração.
func queda(forca: float, fundo: float, coral: float, motivo: String, pr: Dictionary) -> Dictionary:
	var r := {"parte": "", "quanto": 0.0, "corte": false, "prancha": ""}
	if not ligado:
		return r
	var bate_fundo := clampf((2.6 - fundo) / 2.0, 0.0, 1.0) * forca
	var chance := forca * 0.35 + bate_fundo * 0.5
	if rng.randf() < chance:
		var p: String = PARTES[rng.randi() % PARTES.size()]
		var q := clampf(forca * rng.randf_range(0.08, 0.26) + bate_fundo * 0.18, 0.02, 0.6)
		partes[p] = maxf(partes[p] - q, 0.0)
		r["parte"] = p
		r["quanto"] = q
		if rng.randf() < coral * bate_fundo * 1.4 + 0.05:
			r["corte"] = true
			sangrando = minf(sangrando + 0.35 + q, 1.0)
	var res := float(pr.get("resistencia", 0.55))
	if rng.randf() < forca * (0.62 if motivo in ["labio", "bico"] else 0.35):
		var q2 := forca * rng.randf_range(0.10, 0.5) * (1.35 - res)
		prancha = maxf(prancha - q2, 0.0)
		amassados.append([rng.randf_range(-0.9, 0.9), rng.randf_range(-1.0, 1.0)])
		r["prancha"] = "trincou"
		if prancha <= 0.0 or (forca > 0.75 and rng.randf() < (forca - 0.65) * 0.55 * (1.3 - res)):
			prancha = 0.0
			quebrada = true
			r["prancha"] = "partiu ao meio"
		elif quilhas > 0 and rng.randf() < bate_fundo * 0.5:
			quilhas -= 1
			r["prancha"] = "perdeu uma quilha"
	if not quebrada and forca > 0.8 and rng.randf() < 0.10:
		solta = true
		r["prancha"] = "a cordinha arrebentou"
	return r


func passar(dt: float) -> void:
	sangrando = maxf(sangrando - dt * 0.004, 0.0)


func curar(tudo := true) -> void:
	for p: String in PARTES:
		partes[p] = 1.0 if tudo else minf(partes[p] + 0.35, 1.0)
	sangrando = 0.0


func reparar(n_quilhas := 3) -> void:
	prancha = 1.0
	quilhas = n_quilhas
	amassados.clear()
	quebrada = false
	solta = false
