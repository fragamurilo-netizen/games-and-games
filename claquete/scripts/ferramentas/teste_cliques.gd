extends RefCounted
## Cliques de verdade, com o ponteiro, nas telas em que a pessoa escolhe e prende. Roda com --tool=vagas e com --tool=cliques.

var jogo: Node
var falhas := 0
var feitos := 0


func ok(cond: bool, nome: String) -> void:
	feitos += 1
	if not cond:
		falhas += 1
		print("FALHOU: ", nome)


func passa(n := 3) -> void:
	for i in n: await jogo.get_tree().process_frame


func clica(c: Control) -> void:
	var pai := c.get_parent()
	while pai and not pai is ScrollContainer: pai = pai.get_parent()
	if pai:
		pai.ensure_control_visible(c)
		await passa(2)
	var p := c.get_global_rect().get_center()
	var v := jogo.get_viewport()
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	v.push_input(mv, true)
	await passa(1)
	for desce in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = desce
		v.push_input(e, true)
		await passa(1)
	await passa(4)


func botoes(raiz: Node, dica: String) -> Array:
	return raiz.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and (String(b.tooltip_text).begins_with(dica) or b.text == dica))


func rodar(raiz: Node) -> int:
	jogo = raiz
	jogo.iniciar(Mundo.novo("Cliques", "medio", 2027, "US", 11))
	jogo.ir("roteiros")
	await passa()
	await clica(botoes(jogo, "Sortear uma ideia")[0])
	var est: Dictionary = jogo.estado("roteiros")
	ok(est.aba == "surpresa", "a aba abre")
	var bs := botoes(jogo, "Prender")
	ok(bs.size() == Sorteio.PECAS.size(), "um cadeado por peça: %d" % bs.size())
	await clica(bs[0])
	ok(est.travas == ["genero"], "o cadeado prende: %s" % str(est.travas))
	await clica(botoes(jogo, "Prender")[3])
	ok(est.travas.size() == 2, "prende o segundo: %s" % str(est.travas))
	ok(botoes(jogo, "Sortear uma ideia")[0].get_theme_stylebox("normal").border_color.a > 0.5, "a aba aberta é a sublinhada")
	var g: String = est.ideia.genero
	await clica(botoes(jogo, "Sortear o resto")[0])
	ok(est.ideia.genero == g and est.travas.size() == 2, "o preso continua depois de sortear")
	await clica(botoes(jogo, "Soltar tudo")[0])
	ok(est.travas.is_empty(), "solta tudo")
	for x in Sorteio.PECAS:
		var antes: Dictionary = est.ideia
		var i := Sorteio.PECAS.find(x)
		await clica(botoes(jogo, "Sortear só isto")[i])
		var d: Dictionary = est.ideia
		var mudou: bool = d.gancho != antes.gancho if x[0] == "enredo" else str(d[x[0]]) != str(antes[x[0]])
		ok(mudou, "o dado de %s muda a peça: %s" % [x[1], str(antes.get(x[0], ""))])
	est.travas = ["enredo"]
	jogo.tela_no.refaz()
	await passa()
	ok(botoes(jogo, "Preso junto").size() == 3, "prender o enredo mostra o que veio junto")
	print("Cliques: %d verificações, %d falhas" % [feitos, falhas])
	return mini(falhas, 1)
