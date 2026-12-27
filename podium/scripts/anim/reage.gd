class_name Reage
extends RefCounted
const Bn = preload("res://scripts/athlete/bones.gd")
## Reação logo depois de uma tentativa: o arremesso medido, a flecha no alvo, a barra que caiu, a nota que saiu. A comemoração do fim da
## prova é outra (`Athlete.celebrate`). Cada traço do perfil reage de um jeito e ninguém repete o mesmo gesto duas vezes seguidas.
## Só muda a imagem: não mexe em posição, em sorteio da prova nem em decisão.

const OTIMO := {
	"calmo": [[["punho", 1.2, 0.8], ["aplauso", 1.7, 0.8]], [["bracos", 1.5, 0.7], ["aceno", 1.8]]],
	"explosivo": [[["punho", 1.1], ["peito", 1.6]], [["bracos", 1.2], ["punho", 1.4]]],
	"showman": [[["bracos", 1.5], ["torcida", 2.0]], [["dedo", 1.5], ["aceno", 1.9]]],
	"timido": [[["punho", 0.9, 0.7], ["aceno", 1.5, 0.7]], [["peito", 1.2, 0.6], ["soltar", 1.2]]],
	"focado": [[["punho", 1.0], ["foco", 1.6]], [["bracos", 1.1, 0.7], ["quadril", 1.8]]],
	"brincalhao": [[["pulinhos", 1.4], ["dedo", 1.5]], [["bracos", 1.3], ["aplauso", 1.7]]],
	"frio": [[["punho", 0.9, 0.55], ["quadril", 2.2]], [["dedo", 1.1, 0.6], ["soltar", 1.3]]],
	"emotivo": [[["ceu", 1.8], ["peito", 1.5]], [["cabeca", 1.0], ["bracos", 1.8]]],
}
const BOM := {
	"calmo": [[["aplauso", 1.4, 0.7]], [["soltar", 1.3], ["quadril", 1.6]]],
	"explosivo": [[["punho", 1.0, 0.85]], [["aplauso", 1.0], ["soltar", 1.1]]],
	"showman": [[["aceno", 1.8]], [["pede", 1.2], ["aplauso", 1.4]]],
	"timido": [[["soltar", 1.4]], [["aceno", 1.2, 0.5]]],
	"focado": [[["soltar", 1.2], ["foco", 1.3]], [["punho", 0.8, 0.5], ["quadril", 1.6]]],
	"brincalhao": [[["aplauso", 1.4]], [["dedo", 1.2], ["soltar", 1.0]]],
	"frio": [[["quadril", 2.2]], [["", 1.0], ["soltar", 1.2]]],
	"emotivo": [[["peito", 1.3, 0.8]], [["aplauso", 1.3], ["ceu", 1.3, 0.6]]],
}
const MORNO := [[["quadril", 2.3]], [["soltar", 1.4], ["foco", 1.2]], [["enxuga", 1.3], ["quadril", 1.6]], [["alongar", 2.0]], [["foco", 1.8]]]
const RUIM := {
	"calmo": [[["lamento", 1.7], ["soltar", 1.2]], [["quadril", 2.4]]],
	"explosivo": [[["cabeca", 1.5], ["reclama", 1.4]], [["reclama", 1.6], ["quadril", 1.6]]],
	"showman": [[["cabeca", 1.7], ["soltar", 1.1]], [["reclama", 1.4], ["aceno", 1.3, 0.5]]],
	"timido": [[["lamento", 2.4]], [["cabeca", 1.6], ["lamento", 1.4]]],
	"focado": [[["foco", 1.7], ["soltar", 1.2]], [["lamento", 1.2], ["foco", 1.6]]],
	"brincalhao": [[["reclama", 1.3, 0.7], ["soltar", 1.3]], [["cabeca", 1.6]]],
	"frio": [[["quadril", 2.6]], [["", 0.9], ["soltar", 1.4]]],
	"emotivo": [[["cabeca", 2.0], ["lamento", 1.6]], [["joelhos", 2.4]]],
}


## nota: de -1 (queimou, caiu, derrubou) a 1 (recorde, liderança). Perto de zero é a tentativa comum.
static func lance(a: Athlete, nota: float) -> void:
	if a == null or not is_instance_valid(a) or not Sport.draw_anim or a.fallen():
		return
	var vez := int(a.get_meta("lances", int(a.info.get("visual", a.info.get("semente", 7))) % 5))
	a.set_meta("lances", vez + 1)
	var tr := str(a.info.get("traco", "calmo"))
	var op: Array
	if nota >= 0.70:
		op = OTIMO.get(tr, OTIMO["calmo"])
	elif nota >= 0.30:
		op = BOM.get(tr, BOM["calmo"])
	elif nota > -0.30:
		op = MORNO
	else:
		op = RUIM.get(tr, RUIM["calmo"])
	# quem ainda está preso ao último quadro do gesto volta a ficar em pé, que é de onde as reações saem
	if not a.can_react():
		a.play("parado", {"blend": 0.35})
	a.emote_seq((op[vez % op.size()] as Array).duplicate(true))
	_rosto(a, nota, tr)


static func _rosto(a: Athlete, nota: float, tr: String) -> void:
	var k := 0.62 if tr in ["frio", "calmo"] else 1.0
	if nota >= 0.70:
		a.face.feel("euforia" if tr in ["explosivo", "showman", "brincalhao"] else "feliz", k, 2.0)
	elif nota >= 0.30:
		a.face.feel("feliz", 0.55 * k, 1.5)
	elif nota <= -0.30:
		a.face.feel("frustrado" if tr != "emotivo" else "triste", 0.85 * k, 2.2)


## Para quem está com as mãos ocupadas (arco, remo, pistola, rédea): só o rosto e a cabeça respondem. Confirma com a cabeça quando
## vai bem; solta o ar e olha para baixo, ou balança a cabeça, quando vai mal.
static func leve(a: Athlete, nota: float) -> void:
	if a == null or not is_instance_valid(a) or not Sport.draw_anim or a.fallen():
		return
	var tr := str(a.info.get("traco", "calmo"))
	_rosto(a, nota, tr)
	a.leve = {"t": 0.0, "nota": clampf(nota, -1.0, 1.0), "nega": tr in ["explosivo", "showman", "emotivo", "brincalhao"]}


## Punho no ar por cima de um rig já pronto (skate, prancha, esqui, barco, sela). lado 0 = esquerda, 1 = direita.
## O alvo sai do ombro como ele está no rig, então serve para quem está inclinado, agachado ou sentado.
static func punho_no_ar(a: Athlete, r: Dictionary, lado: int, t: float, ini := 0.3, dur := 2.2, aberta := false) -> void:
	var w := smoothstep(ini, ini + 0.35, t) * (1.0 - smoothstep(ini + dur, ini + dur + 0.6, t))
	if w <= 0.0:
		return
	var k := a.hip_h / 0.95
	var sg := 1.0 if lado == 0 else -1.0
	var soco := maxf(0.0, sin((t - ini) * 6.4)) * (1.0 - smoothstep(ini + 1.3, ini + 1.8, t))
	var b := Basis.from_euler((r.get("rot", Vector3.ZERO) as Vector3) * PI / 180.0)
	var sp: Vector3 = r.get("spine", Vector3.ZERO)
	var tronco := b * Basis.from_euler(sp * PI / 180.0)
	var ombro := (r["hip"] as Vector3) + (b * Vector3(0, 0.18, 0) + tronco * Vector3(sg * 0.19, 0.30, 0)) * k
	var alvo := ombro + (Vector3(sg * 0.12, 0.40 + 0.12 * soco, 0.12) if not aberta else Vector3(sg * 0.32, 0.42, 0.04)) * k
	var l := "hl" if lado == 0 else "hr"
	r[l] = (r.get(l, ombro + Vector3(sg * 0.1, -0.45, 0.1)) as Vector3).lerp(alvo, w)
	r[l + "p"] = (r.get(l + "p", Vector3(sg, -0.6, -0.3)) as Vector3).lerp(Vector3(sg, -0.5, 0.2), w)
	r[l + "f"] = (r.get(l + "f", Vector3(0, 0, 1)) as Vector3).lerp(Vector3(sg * 0.15, 1, 0.05), w)
	r[l + "n"] = (r.get(l + "n", Vector3(0, -1, 0)) as Vector3).lerp(Vector3(-sg * 0.4, 0, 1), w)
	r["head"] = (r.get("head", Vector3.ZERO) as Vector3) + Vector3(-7.0 * w, 0, 0)
	a.grip[lado] = lerpf(a.grip[lado], 0.12 if aberta else 1.0, w)


## Cabeça baixa e ombros largados por cima de um rig pronto, com a respiração de quem acabou a prova.
static func desanimo(r: Dictionary, t: float, ini := 0.3) -> void:
	var w := smoothstep(ini, ini + 0.9, t)
	r["head"] = (r.get("head", Vector3.ZERO) as Vector3) + Vector3(20.0 + 2.5 * sin(t * 3.4), 0, 0) * w
	r["spine"] = (r.get("spine", Vector3.ZERO) as Vector3) + Vector3(9.0 + 2.5 * sin(t * 3.4), 0, 0) * w


## Chamado pelo Athlete depois da pose do gesto técnico.
static func passo_leve(a: Athlete, dt: float) -> void:
	var t := float(a.leve["t"]) + dt
	a.leve["t"] = t
	if t > 2.4:
		a.leve = {}
		return
	var n := float(a.leve["nota"])
	var w := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(1.6, 2.4, t))
	var rx := 0.0
	var ry := 0.0
	if n >= 0.30:
		# dois acenos curtos de cabeça, o segundo menor
		rx = (11.0 * exp(-pow((t - 0.42) / 0.15, 2.0)) + 6.0 * exp(-pow((t - 0.85) / 0.16, 2.0)) - 3.0) * lerpf(0.6, 1.0, n)
	elif n <= -0.30:
		rx = 15.0 * -n
		if bool(a.leve["nega"]):
			ry = 13.0 * sin((t - 0.3) * 7.4) * smoothstep(0.3, 0.6, t) * -n
	else:
		rx = 5.0 * sin(minf(t, 1.2) / 1.2 * PI)
	a.pose.q[Bn.PESCOCO] = a.pose.q[Bn.PESCOCO] * Quaternion.from_euler(Vector3(rx * 0.4, ry * 0.4, 0) * w * PI / 180.0)
	a.pose.q[Bn.CABECA] = a.pose.q[Bn.CABECA] * Quaternion.from_euler(Vector3(rx * 0.6, ry * 0.6, 0) * w * PI / 180.0)


## Nota de uma marca: x entre o que se espera (0) e o melhor nível da prova (1), melhor: superou a própria marca, lidera: foi a primeira.
static func nota_marca(x: float, melhor: bool, lidera: bool) -> float:
	if lidera:
		return 1.0
	return clampf(lerpf(-0.45, 0.55, clampf(x, 0.0, 1.0)) + (0.30 if melhor else -0.05), -0.6, 0.95)
