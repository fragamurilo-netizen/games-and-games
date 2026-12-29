class_name Bateria
extends RefCounted
## Regra da bateria: melhores duas ondas, prioridade, interferência, no máximo dez ondas por atleta.

signal nota_saiu(i: int, r: Dictionary)
signal acabou
signal aviso(t: String)

var gente: Array = []         # {ficha, cor, nome, s, juiz, ondas: [], interf, rec: [Gravador]}
var ordem: Array[int] = []    # prioridade: o primeiro escolhe a onda
var tempo := 420.0
var total := 420.0
var ativa := true
var parada := false            # tubarão ou resgate: o relógio espera
var max_ondas := 10
var _na_onda := {}


func entrar(ficha: Dictionary, cor: String, s: Surfista) -> Juiz:
	var j := Juiz.new()
	j.ligar(s)
	var i := gente.size()
	gente.append({"ficha": ficha, "cor": cor, "nome": str(ficha.get("nome", "?")), "s": s, "juiz": j, "ondas": [], "interf": false})
	ordem.append(i)
	s.evento.connect(func(n: String, _d: Dictionary) -> void: _evento(i, n))
	return j


func _evento(i: int, n: String) -> void:
	var p: Dictionary = gente[i]
	match n:
		"em_pe":
			var o: Mar.Onda = (p["s"] as Surfista).onda
			_na_onda[i] = o.id if o != null else -1
			for k: int in _na_onda:
				if k != i and _na_onda[k] == _na_onda[i] and _na_onda[i] >= 0 and ativa:
					var pior := i if ordem.find(i) > ordem.find(k) else k
					gente[pior]["interf"] = true
					aviso.emit("Interferência: %s" % gente[pior]["nome"])
			ordem.erase(i)
			ordem.append(i)
		"fim", "caiu":
			if not _na_onda.has(i):
				return
			_na_onda.erase(i)
			var j: Juiz = p["juiz"]
			if j.t < 0.5 and n == "caiu":
				j.t = 0.6
			var r := j.nota_final(n == "fim")
			r["queda"] = n == "caiu"
			r["valeu"] = ativa and (p["ondas"] as Array).size() < max_ondas
			if r["valeu"]:
				(p["ondas"] as Array).append(r)
			nota_saiu.emit(i, r)


## Alguém com preferência já vai nesta onda?
func pode(i: int, o: Mar.Onda) -> bool:
	if not ativa or parada:
		return false
	for k: int in _na_onda:
		if k != i and _na_onda[k] == o.id:
			return false
	for k in ordem:
		if k == i:
			return true
		var s: Surfista = gente[k]["s"]
		if _na_onda.has(k) and _na_onda[k] == o.id:
			return false
		var p: Piloto = gente[k].get("piloto")
		if p != null and p.alvo == o:
			return false
		# o jogador não tem alvo declarado: vale virar para a praia e remar com a onda chegando
		if p == null and s.estado == Surfista.REMANDO and s.frente.z > 0.3 and s.cmd.remar > 0.3 and s.pos.z - o.zc > -3.0 and s.pos.z - o.zc < 26.0:
			return false
	return true


func melhores(i: int) -> Array:
	var n: Array = (gente[i]["ondas"] as Array).map(func(r: Dictionary) -> float: return r["nota"])
	n.sort()
	n.reverse()
	while n.size() < 2:
		n.append(0.0)
	if gente[i]["interf"]:
		n[1] = n[1] * 0.5
	return [n[0], n[1]]


func total_de(i: int) -> float:
	var m := melhores(i)
	return float(m[0]) + float(m[1])


func classificacao() -> Array:
	var r := range(gente.size())
	r.sort_custom(func(a: int, b: int) -> bool: return total_de(a) > total_de(b))
	return r


## Nota que falta para `i` assumir o primeiro lugar (0 = já lidera; -1 = precisa de duas ondas).
func precisa(i: int) -> float:
	var c := classificacao()
	if c[0] == i:
		return 0.0
	var falta: float = total_de(c[0]) - float(melhores(i)[0]) + 0.01
	return falta if falta <= 10.0 else -1.0


func passo(dt: float) -> void:
	for p: Dictionary in gente:
		(p["juiz"] as Juiz).passo(dt)
	if not ativa or parada:
		return
	tempo -= dt
	if tempo <= 0.0:
		tempo = 0.0
		ativa = false
		acabou.emit()
