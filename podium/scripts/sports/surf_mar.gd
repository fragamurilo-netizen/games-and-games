extends AguaSurf
## O mar de uma bateria: usa a água do Swellborn e dá a cada onda um pico, um tamanho e um desenho próprios, para que
## ler a série valha pontos. Vento e maré do dia mudam a face.
##
## Tipos: abre (parede longa), cava (tubo), secao (um trecho fecha à frente), gorda (fraca), fecha (quebra inteira).

const TIPOS := ["abre", "cava", "secao", "gorda", "fecha"]
const NOMES := {"abre": "abre", "cava": "cavada", "secao": "tem seção", "gorda": "gorda", "fecha": "fecha"}
const VALOR := {"abre": 1.0, "cava": 1.08, "secao": 0.86, "gorda": 0.55, "fecha": 0.30}

## Três praias diferentes: a laje que tubula, a ponta comprida e o fundo de areia que muda a cada onda.
const PRAIAS := {
	"laje": {"pico": "teahupoo", "nome": "Laje", "alt": [2.3, 3.1], "pesos": [2.0, 5.0, 1.5, 0.8, 1.0], "corrida": 4.0},
	"ponta": {"pico": "snapper", "nome": "Ponta", "alt": [1.9, 2.6], "pesos": [5.0, 2.0, 2.5, 1.2, 0.5], "corrida": 3.15},
	"praia": {"pico": "saquarema", "nome": "Beira de areia", "alt": [1.9, 2.7], "pesos": [3.0, 2.0, 3.0, 1.5, 1.8], "corrida": 3.0},
}

## Tabela da coluna mais alta em que ainda se anda de pé, por camada e linha do perfil (o lábio que cai fica fora).
static var _topo := PackedFloat32Array()


class Mar extends AguaMar:
	var pesos: Array = [3, 3, 2, 1, 1]

	func _preenche(o: AguaMar.Onda) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = hash("onda%d_%d" % [rng.seed, o.id])
		var w := pesos.duplicate()
		if not o.serie:
			w[3] = float(w[3]) * 2.5       # fora da série vem mais onda fraca
		var soma := 0.0
		for q in w:
			soma += float(q)
		var u := r.randf() * soma
		var k := 0
		while k < 4 and u > float(w[k]):
			u -= float(w[k])
			k += 1
		var tipo: String = TIPOS[k]
		var pk := r.randf_range(-13.0, 13.0)
		var sec := r.randf_range(24.0, 48.0)
		if tipo == "gorda":
			o.forca *= 0.86
		o.set_meta("tipo", tipo)
		o.set_meta("pico", pk)
		o.set_meta("secao", sec if tipo == "secao" else -1.0)
		o.tb.resize(N); o.h.resize(N); o.cam.resize(N)
		var ru := FastNoiseLite.new()
		ru.seed = o.id * 31 + int(pico.get("semente", 3))
		ru.frequency = 0.02
		var var_s := float(pico.get("variacao", 0.5))
		var base_cam := float(pico.get("tipo", 1.6)) + float({"cava": 0.35, "gorda": -0.75, "abre": -0.1}.get(tipo, 0.0))
		var alc := float(pico.get("alcance", 160.0)) * r.randf_range(0.85, 1.1)
		var alc2 := float(pico.get("alcance_tras", 60.0))
		var sec_h: Array = pico.get("tubos", [])
		var terral := clampf(vento * 0.05, -0.45, 0.3)
		for i in N:
			var x := x0 + (i + 0.5) * dx
			var s := (x - pk) * lado
			var fim := smoothstep(alc * 0.72, alc, s) if s > 0.0 else smoothstep(alc2 * 0.6, alc2, -s)
			var n1 := ru.get_noise_1d(x)
			var n2 := ru.get_noise_1d(x * 1.7 + 900.0)
			var tb := _tb_base(x - pk)
			if tipo == "fecha" and s > 9.0:
				tb = lerpf(tb, _tb_base((9.0 + (s - 9.0) * 0.42) * lado), smoothstep(9.0, 16.0, s))
			elif tipo == "secao":
				tb -= 1.0 * smoothstep(sec - 7.0, sec + 7.0, s)
			o.tb[i] = tb + (1.0 - o.forca) * 2.2 + n1 * var_s * minf(absf(s) / 25.0, 1.0) + fim * fim * 26.0
			o.h[i] = altura * o.forca * (1.0 - 0.16 * clampf(absf(s) / alc, 0.0, 1.0)) * (1.0 + 0.08 * n2) * lerpf(1.0, 0.42, fim)
			var c := base_cam + n2 * 0.35 + terral
			if tipo != "gorda":
				for q: Array in sec_h:
					c = lerpf(c, float(q[2]) + (0.0 if tipo == "cava" else -0.35), exp(-pow((s - float(q[0])) / float(q[1]), 2.0)))
			c *= lerpf(1.0, 0.55, smoothstep(0.8, 0.5, o.forca))
			o.cam[i] = clampf(c * (1.0 - fim * 0.7), 0.0, 2.99)


## o: sol, semente, respingo, praia, vento (positivo = terral), mare (-1 seca a 1 cheia).
static func bateria(pai: Node3D, o: Dictionary) -> AguaSurf:
	var a: AguaSurf = new()
	a.sol = o.get("sol")
	pai.add_child(a)
	var pr: Dictionary = PRAIAS[o["praia"]]
	var p := AguaSurf.ler_pico(str(pr["pico"]))
	var mr := float(o.get("mare", 0.0))
	# maré seca: menos água na bancada, onda mais cavada e mais rápida; cheia: mais gorda e lenta
	p["corrida"] = float(pr["corrida"]) * sqrt(float(o["altura"])) * (1.0 - 0.06 * mr)
	p["arredonda"] = 4.0
	p["tipo"] = float(p["tipo"]) - 0.30 * mr
	p["mexido"] = 0.07
	o["mare"] = mr * 0.35
	a.set("_pesos", pr["pesos"])
	a._monta(p, o)
	return a


var _pesos: Array = []


func _monta(p: Dictionary, o: Dictionary) -> void:
	pico = p
	var m := Mar.new()
	m.pesos = _pesos
	mar = m
	add_child(mar)
	mar.montar(p, o)
	spray = AguaSpray.new()
	mar.add_child(spray)
	spray.montar(mar, float(o.get("respingo", 1.0)))
	_fundo()
	luz()
	_faz_topo()


static func _faz_topo() -> void:
	if not _topo.is_empty():
		return
	for c in AguaPerfis.CAM:
		for l in AguaPerfis.LIN:
			var o := (c * AguaPerfis.LIN + l) * AguaPerfis.COL * 4
			var k := 198
			while k > 92:
				var dz := AguaPerfis.d[o + (k - 3) * 4] - AguaPerfis.d[o + k * 4]
				var dy := AguaPerfis.d[o + (k - 3) * 4 + 1] - AguaPerfis.d[o + k * 4 + 1]
				if dz > 0.10 * absf(dy) + 0.004:
					break
				k -= 1
			_topo.append(float(k))


## Coluna do alto da parede (onde o lábio começa) para o estado `e`.
func topo(e: AguaMar.Est) -> float:
	var l := AguaPerfis.linha(e.p)
	var l0 := mini(int(l), AguaPerfis.LIN - 2)
	var c0 := clampi(int(e.cam), 0, AguaPerfis.CAM - 2)
	var fl := l - l0
	var fc := clampf(e.cam - c0, 0.0, 1.0)
	var a := lerpf(_topo[c0 * AguaPerfis.LIN + l0], _topo[c0 * AguaPerfis.LIN + l0 + 1], fl)
	var b := lerpf(_topo[(c0 + 1) * AguaPerfis.LIN + l0], _topo[(c0 + 1) * AguaPerfis.LIN + l0 + 1], fl)
	return lerpf(a, b, fc)


static func pico_de(o: AguaMar.Onda) -> float:
	return float(o.get_meta("pico", 0.0))


## Quanto à frente do pico se espera: em cima dele a primeira seção cai rápido demais.
const ENTRADA := 3.5


static func tipo_de(o: AguaMar.Onda) -> String:
	return str(o.get_meta("tipo", "abre"))


## Altura de face no pico (m).
func tamanho(o: AguaMar.Onda) -> float:
	return mar.altura * o.forca


## Quanto a onda promete, de 0 a 1,2: tamanho e desenho.
func promessa(o: AguaMar.Onda) -> float:
	return float(VALOR[tipo_de(o)]) * lerpf(0.55, 1.08, clampf((o.forca - 0.45) / 0.65, 0.0, 1.0))


## Onde esperar por ela em x: o z em que a parede chega já de pé, mas antes de o lábio cair.
func espera_z(o: AguaMar.Onda, x: float) -> float:
	return mar.z_da_crista(mar.quando(o, x, -0.52) - o.chegada) + 0.2 * tamanho(o)
