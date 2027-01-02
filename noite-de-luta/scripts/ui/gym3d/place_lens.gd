extends RefCounted
## Onde pôr a câmera para um assunto caber na parte livre da tela, com botões e papel ocupando o resto.
const M := 4.08


## `at` (metros) com a largura e a altura de `span` dentro de `area` (fração da tela). `dir` aponta do assunto para a câmera.
## Devolve [posição, mira, abertura] em unidades do mundo.
static func eye(screen: Vector2, at: Vector3, span: Vector2, dir: Vector3, fov := 32.0, area := Rect2(0, 0, 1, 1)) -> Array:
	var ratio := screen.x / maxf(1.0, screen.y)
	var half := tan(deg_to_rad(fov) * 0.5)
	var far := maxf(span.y / (area.size.y * 2.0 * half), span.x / (area.size.x * 2.0 * half * ratio))
	dir = dir.normalized()
	var right := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(right).normalized()
	var mid := area.get_center()
	var to := at + right * (0.5 - mid.x) * 2.0 * far * half * ratio + up * (mid.y - 0.5) * 2.0 * far * half
	return [(to + dir * far) * M, to * M, fov]
