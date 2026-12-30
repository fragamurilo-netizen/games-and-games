class_name Exibicao
extends RefCounted
## Como o dinheiro da sala se comporta de verdade: fim de semana, quedas, média por sala, formatos caros, nota na saída,
## divisão com o exibidor que cai semana a semana e a janela até o filme chegar em casa.

const LETRAS := [[90, "A+"], [84, "A"], [79, "A−"], [73, "B+"], [67, "B"], [61, "B−"], [54, "C+"], [46, "C"], [38, "C−"], [28, "D"], [0, "F"]]
## dias de exclusividade: [nome, o que acontece, quanto da grade os exibidores mantêm]
const JANELAS := {
	120: ["120 dias só nas salas", "Os exibidores adoram e o filme dura mais. O aluguel digital chega com pouca força.", 1.05],
	75: ["75 dias", "A tradição. Bom para filme que cresce no boca a boca.", 1.02],
	45: ["45 dias", "O acordo mais comum com as redes.", 1.0],
	31: ["31 dias", "Digital mais cedo e mais quente. Algumas redes reclamam.", 0.95],
	17: ["17 dias", "Três fins de semana e já dá para alugar. Perde sala e fôlego.", 0.86],
	0: ["Salas e casa no mesmo dia", "Alcance imediato, com metade das redes fora.", 0.55]}
const PARTE_CASA := [0.57, 0.54, 0.5, 0.47, 0.43, 0.4]   ## repasse no país do estúdio, semana a semana


# ---------------------------------------------------------------- janela

static func tem_janela(m: Mundo) -> bool:
	return m.ano() >= 2012


static func opcoes(m: Mundo) -> Array:
	var a := m.ano()
	return JANELAS.keys().filter(func(d): return d >= 75 or a >= 2020)


static func dias(m: Mundo, f: Dictionary) -> int:
	return int(f.get("janela_dias", 75 if m.ano() < 2020 else 45))


## Semana de cartaz em que o filme já pode ser alugado em casa.
static func semana_digital(m: Mundo, f: Dictionary) -> int:
	return 9999 if not tem_janela(m) else ceili(dias(m, f) / 7.0)


## Quanto da procura por sessões sobra: contrato curto custa sala; depois do digital, custa fôlego.
static func grade(m: Mundo, f: Dictionary, k: int) -> float:
	if not tem_janela(m): return 1.0
	var v: float = JANELAS.get(dias(m, f), JANELAS[45])[2]
	if k > 0 and k >= semana_digital(m, f): v *= pow(0.82, mini(4, k - semana_digital(m, f) + 1))
	return v


## O público que a janela tira da sala: contrato curto afasta parte na estreia, e o digital esvazia as semanas seguintes.
static func folego(m: Mundo, f: Dictionary, k: int) -> float:
	if not tem_janela(m): return 1.0
	if k == 0: return pow(float(JANELAS.get(dias(m, f), JANELAS[45])[2]), 0.8)
	return 0.84 if k >= semana_digital(m, f) else 1.0


## Quem paga para ver em casa no lançamento digital. Quanto mais cedo, mais quente o filme ainda está.
static func _digital_semana(m: Mundo, f: Dictionary, abertura: float, k: int) -> float:
	var frio := exp(-dias(m, f) / 95.0)
	var gosto: float = 1.18 if f.genero in ["comedia", "terror", "fantasia", "aventura", "musical"] else 0.92
	return abertura * 0.078 * frio * gosto * (0.6 + f.publico_nota / 150.0) * pow(0.8, k) * smoothstep(2010.0, 2021.0, m.ano_f() + 1.0)


## O que o aluguel e a compra digital devem render ao estúdio no total.
static func digital_total(m: Mundo, f: Dictionary, abertura: float) -> float:
	if not tem_janela(m): return 0.0
	var t := 0.0
	for k in 16: t += _digital_semana(m, f, abertura, k)
	return t * 0.8


## Renda digital da semana, já na parte do estúdio. Começa quando a janela acaba e dura dezesseis semanas.
static func semana(m: Mundo, f: Dictionary) -> void:
	if not tem_janela(m) or f.lancado < 0 or f.get("semanas_bil", []).is_empty() or f.get("empresa_anterior", false): return
	var k: int = m.semana - int(f.lancado) - semana_digital(m, f)
	if k < 0 or k >= 16 or (k > 0 and not f.has("digital")): return
	var bruto := _digital_semana(m, f, f.semanas_bil[0], k)
	if not f.has("digital"):
		f.digital = {"desde": m.semana, "semanas": [], "total": 0.0}
		m.noticia("streaming", "%s chega ao aluguel digital %s." % [f.titulo, "no mesmo dia das salas" if dias(m, f) == 0 else "%d dias depois da estreia" % ((m.semana - int(f.lancado)) * 7)], f.id)
	f.digital.semanas.append(bruto)
	f.digital.total += bruto
	m.recebe_filme(f, bruto * 0.8)


# ---------------------------------------------------------------- divisão com o exibidor

## Parte do ingresso que volta ao distribuidor. Em casa começa alta e cai; fora é menor e fixa.
## Na era dos estúdios as produtoras tinham as próprias salas e a sala era a única janela: a fatia era maior.
static func repasse(iso: String, casa: String, k: int, ano := 2000.0) -> float:
	if iso == casa: return PARTE_CASA[mini(k, PARTE_CASA.size() - 1)] + 0.1 * (1.0 - smoothstep(1948.0, 1975.0, ano))
	return 0.25 if iso == "CN" else 0.4


# ---------------------------------------------------------------- leitura

## Nota que a plateia dá ao sair da sessão de estreia. Terror sempre sai com nota mais dura.
static func saida(f: Dictionary) -> String:
	var v: float = float(f.publico_nota) + 4.0 - (7.0 if f.genero == "terror" else 0.0)
	for l in LETRAS: if v >= l[0]: return l[1]
	return "F"


## A semana dividida em dias: [quinta à noite, sexta, sábado, domingo, segunda a quinta], em fração da renda.
static func dias_da_semana(f: Dictionary, k: int) -> Array:
	var v := [0.07 if k == 0 else 0.0, 0.21, 0.27, 0.19, 0.33 if k > 0 else 0.26]
	if f.genero in ["terror", "acao", "ficcao"] and k == 0: v = [0.11, 0.25, 0.23, 0.15, 0.26]
	elif f.publico == "livre": v = [0.03 if k == 0 else 0.0, 0.18, 0.31, 0.24, 0.24]
	elif f.critica >= 80.0 and k > 0: v = [0.0, 0.18, 0.26, 0.19, 0.37]
	var t := 0.0
	for x in v: t += x
	return v.map(func(x): return x / t)


## Linhas da carreira: {semana, bruta, fds, queda, salas, media, total}. Só com o que a partida mediu.
static func carreira(f: Dictionary) -> Array:
	var v := []
	var total := 0.0
	var antes := 0.0
	for k in f.get("extrato_salas", []).size():
		var e: Dictionary = f.extrato_salas[k]
		var d := dias_da_semana(f, k)
		var fds: float = e.bruta * (d[0] + d[1] + d[2] + d[3])
		total += e.bruta
		v.append({"s": e.semana, "bruta": e.bruta, "fds": fds, "queda": 0.0 if k == 0 or antes <= 0.0 else fds / antes - 1.0, "salas": e.salas, "media": fds * 1000000.0 / maxf(1.0, e.salas), "total": total, "dias": d})
		antes = fds
	return v


## Quantas vezes o fim de semana de estreia cabe na carreira. Perto de 2 é filme de fã; acima de 4 é boca a boca.
static func multiplicador(f: Dictionary) -> float:
	var c := carreira(f)
	return 0.0 if c.is_empty() or c[0].fds <= 0.0 else f.bilheteria / c[0].fds


static func le_multiplicador(x: float) -> String:
	if x <= 0.0: return ""
	if x < 2.0: return "Filme de fã: quem queria ver foi na estreia."
	if x < 2.8: return "Carreira comum, com queda normal."
	if x < 3.8: return "Pernas longas: a plateia recomendou."
	return "Fenômeno do boca a boca."


## Salas de ingresso mais caro: parte da renda por formato, conforme a época e o jeito de filmar.
static func formatos(m: Mundo, f: Dictionary) -> Array:
	var a := m.ano0 + int(maxi(0, f.lancado)) / 52
	var v := []
	var grande: bool = f.genero in ["acao", "ficcao", "aventura", "fantasia"] and f.estreia in ["amplo", "massivo"]
	if a >= 1970 and a < 1995 and f.formato == "scope": v.append(["70 mm", 0.07])
	if a >= 2003 and (grande or f.formato == "imax"): v.append(["IMAX", 0.19 if f.formato == "imax" else 0.09])
	if a >= 2009 and (f.formato == "tresd" or (grande and f.tecnica != "live")): v.append(["3D", (0.42 if a < 2014 else 0.2) if f.formato == "tresd" else 0.1])
	if a >= 2012 and f.estreia in ["amplo", "massivo"]: v.append(["Salas premium", 0.14 if grande else 0.07])
	var t := 0.0
	for x in v: t += x[1]
	v.append(["Sala comum", maxf(0.0, 1.0 - t)])
	return v
