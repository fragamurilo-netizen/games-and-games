class_name Identidade
extends RefCounted
## A voz de cada modalidade. As provas pedem sons pelo nome geral ("quique", "soco", "barra"); aqui o pedido vira o
## material, a força e o piso certos daquele esporte. Nenhuma prova precisa mudar.
##
## de(prova, nome, volume, tom) devolve as camadas [[som, volume, tom, atraso, ponto ou null], ...].
## Lista vazia: o pedido já é atendido por outro lugar (o ritmo das palmas, por exemplo).

static var _r := RandomNumberGenerator.new()
## Laços que mudam de nome conforme o esporte: {prova: {nome pedido: [[laço, ganho, tom]]}}
const LACO := {
	"sail": {"corredeira": [["casco_agua", 1.5, 1.0]], "vento": [["ventania", 0.8, 1.0]]},
	"boat_race": {"corredeira": [["casco_agua", 1.25, 0.95]], "vento": [["brisa", 0.8, 1.0]]},
	"surf": {"mar": [["mar", 0.7, 1.0]]},
	# rodas, trilho e corrente saem do movimento de verdade, em Continuo
	"dirt": {"roda": []}, "race_pace": {"roda": []}, "skate": {"roda": [], "rola_skate": [], "corrimao": []},
}


static func _n(a: float, b: float) -> float:
	return _r.randf_range(a, b)


static func _um(n: String, v: float, p := 1.0, t := 0.0, onde: Variant = null) -> Array:
	return [n, v, p * _n(0.97, 1.03), t, onde]


## Onde está a bola ou o implemento, para o som sair do lugar certo.
static func ponto(s: Sport, n: String) -> Variant:
	if n in ["apito", "buzina", "sino", "tiro", "bipe", "bipe_fino"]:
		return null
	match str(s.ev["script"]):
		"team", "basket", "volley", "rugby", "flag", "baseball", "cricket", "golf":
			return s.get("bp")
		"racket":
			var b: Variant = s.get("ball")
			return (b as Node3D).global_position if b is Node3D and (b as Node3D).is_inside_tree() else null
		"field_throw":
			if n == "queda":
				var k := "item" if str(s.get("st")) != "rival" else "item_r"
				var b: Variant = s.get(k)
				return (b as Node3D).global_position if b is Node3D and (b as Node3D).is_inside_tree() else null
	return null


static func laco(s: Sport, n: String) -> Array:
	var t: Dictionary = LACO.get(str(s.ev["script"]), {})
	return t.get(n, [[n, 1.0, 1.0]])


static func de(s: Sport, n: String, v: float, p: float) -> Array:
	match str(s.ev["script"]):
		"race_track": return _pista(s, n, v, p)
		"race_pace": return _fundo(s, n, v, p)
		"field_jump": return _saltos(s, n, v, p)
		"field_throw": return _lancamentos(s, n, v, p)
		"swim": return _natacao(s, n, v, p)
		"air": return _ar(s, n, v, p)
		"routine": return _ginastica(s, n, v, p)
		"team": return _gol(s, n, v, p)
		"basket": return _basquete(s, n, v, p)
		"volley": return _volei(s, n, v, p)
		"racket": return _raquete(s, n, v, p)
		"rugby", "flag": return _contato(s, n, v, p)
		"baseball", "cricket": return _taco(s, n, v, p)
		"fight": return _luta(s, n, v, p)
		"grapple": return _agarre(s, n, v, p)
		"fencing": return _esgrima(s, n, v, p)
		"lifting": return _peso(s, n, v, p)
		"archery", "shooting", "skeet", "laser_run": return _tiro(s, n, v, p)
		"golf": return _golfe(s, n, v, p)
		"skate", "dirt": return _rodas(s, n, v, p)
		"equestrian": return _cavalo(s, n, v, p)
		"climb", "climb_speed", "obstacle": return _escalada(s, n, v, p)
		"boat_race", "slalom", "sail", "surf": return _agua(s, n, v, p)
	return [[n, v, p, 0.0, null]]


static func _pista(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"passo":
			if v > 0.9:
				# oito atletas saem quase juntos: o do jogador à frente, os outros espalhados
				var o: Array = [_um("bloco", 0.85), _um("cravo", 0.7, 0.9, 0.05)]
				for i in s.ath.size():
					if i != s.me and i < s.people.size():
						o.append(_um("bloco", 0.22, _n(0.92, 1.1), _n(0.0, 0.09), s.ath[i].global_position))
				return o
			return [_um("cravo", v * 0.55, p)]
		"barra":
			if p > 1.3:
				return [_um("bastao", 0.7)]
			return [_um("barreira", v * 0.95), _um("barreira_cai", 0.55, 1.0, 0.16)]
		"ok":
			if s.get("relay") == true and s.get("state") == "corrida":
				return [_um("bastao", 0.8), [n, v * 0.6, p, 0.0, null]]
		"tiro":
			return [_um("tiro", v)]
		"queda":
			return [_um("queda", v), _um("cravo", 0.5, 0.85, 0.05), _um("derrapa", 0.25, 1.2, 0.08)]
	return [[n, v, p, 0.0, null]]


static func _fundo(s: Sport, n: String, v: float, p: float) -> Array:
	if n == "sino":
		return [_um("sino", v), _um("sino", v * 0.75, 1.0, 0.42), _um("sino", v * 0.6, 1.0, 0.84)]
	return [[n, v, p, 0.0, null]]


static func _saltos(s: Sport, n: String, v: float, p: float) -> Array:
	var kind := str(s.get("kind"))
	match n:
		"passo":
			if v > 0.9 and p > 0.75:
				return [_um("tabua", 0.95)] if kind != "altura" else [_um("cravo", 0.9, 0.8), _um("tabua", 0.3, 0.8)]
			if p < 0.75:
				return [_um("cravo", v * 0.9, 0.82), _um("tabua", v * 0.45, 0.9)]
			return [_um("cravo", v * 0.8, p)]
		"barra":
			if p < 1.2:
				return [_um("vara_caixa", 0.9), _um("vara_verga", 0.75, 1.0, 0.10)]
			if p > 1.6:
				return [_um("sarrafo", 0.6)]
			return [_um("sarrafo", 0.85), _um("sarrafo_cai", 0.8, 1.0, 0.62)]
		"bracada":
			return [_um("caixa_areia", 0.95)]
		"queda":
			return [_um("colchao", clampf(v * 1.1, 0.0, 1.0))]
	return [[n, v, p, 0.0, null]]


static func _lancamentos(s: Sport, n: String, v: float, p: float) -> Array:
	var kind := str(s.get("kind"))
	match n:
		"passo":
			return [_um("cravo" if kind == "dardo" else "plataforma", v * 0.9, p)]
		"vento_passa":
			match kind:
				"martelo": return [_um("gira_implemento", 0.9, 0.8), _um("martelo_cabo", 0.5)]
				"dardo": return [_um("flecha_passa", 0.7, 0.75), _um("gira_implemento", 0.4, 1.3)]
				"disco": return [_um("gira_implemento", 0.9)]
			return [_um("plataforma", 0.7, 0.85)]
		"rede":
			return [_um("gaiola", 0.95)]
		"queda":
			var q: String = {"dardo": "dardo_crava", "disco": "disco_cai"}.get(kind, "peso_cai")
			return [_um(q, clampf(v * 1.4, 0.0, 1.0))]
	return [[n, v, p, 0.0, null]]


static func _natacao(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"bipe_fino":
			if v > 0.8:
				return [_um("corneta_nado", 0.9)]
			return [_um("toque_placa", 0.8), [n, v * 0.7, p, 0.04, null]]
		"recorde":
			return [_um("toque_placa", 0.8), [n, v, p, 0.06, null]]
		"mergulho":
			if p > 1.1:
				return [_um("virada", 0.8)]
			return [_um("mergulho", v), _um("largada_agua", 0.55, 1.0, 0.03)] if v > 0.5 else [_um("mergulho", v * 0.8, 1.05)]
		"bracada":
			if p > 1.3:
				return [_um("pernada_golfinho", 0.6)]
			if v >= 0.65:
				return [_um("pernada_golfinho", v * 0.8), _um("bracada_crawl", v * 0.6, 0.95, 0.08)]
			var l: Array = s.get("strokes")
			var r: Dictionary = (s.get("run") as Array)[s.me] if not (s.get("run") as Array).is_empty() else {}
			var nado := str(l[clampi(int(r.get("lap", 0)), 0, l.size() - 1)]) if l is Array and not l.is_empty() else "livre"
			if nado in ["borboleta", "peito"]:
				return [_um("bracada_crawl", v, 0.88), _um("pernada_golfinho", v * (0.8 if nado == "borboleta" else 0.45), 1.0, 0.16)]
			return [_um("bracada_crawl", v), _um("pernada", v * 0.35, 1.0, 0.05)]
	return [[n, v, p, 0.0, null]]


static func _ar(s: Sport, n: String, v: float, p: float) -> Array:
	var kind := str(s.get("kind"))
	match n:
		"trampolim":
			return [_um({"cama": "cama_elastica", "mesa": "trampolim_salto"}.get(kind, "prancha_salto"), v)]
		"passo":
			if kind == "mesa":
				return [_um("cavalo_salto", 0.95)] if p < 0.8 else [_um("passo_tatame", v), _um("trampolim_salto", 0.25, 0.9)]
			return [_um("plataforma", v)]
		"queda":
			if kind == "cama":
				return [_um("cama_elastica", 0.8, 0.85), _um("queda", v * 0.7)]
			return [_um("crava", clampf(v * 1.05, 0.0, 1.0))]
		"mergulho":
			return [_um("mergulho", v), _um("virada", 0.35, 0.9, 0.05)]
	return [[n, v, p, 0.0, null]]


static func _ginastica(s: Sport, n: String, v: float, p: float) -> Array:
	var kind := str(s.get("kind"))
	match n:
		"barra":
			if v < 0.45:
				return [_um("barra_range", clampf(v * 2.4, 0.0, 0.9), p)]
			return [_um("mao_barra", v * 1.3), _um("barra_range", v * 0.8, 1.0, 0.09)]
		"queda":
			if kind == "trave" and v < 0.6:
				return [_um("trave_pe", v * 1.4), _um("crava", v * 0.7, 1.0, 0.02)]
			if v > 0.6:
				return [_um("crava", 0.9), _um("queda", 0.5, 0.9, 0.04)]
			return [_um("tablado" if kind in ["solo", "fita"] else "crava", v * (1.7 if kind == "solo" else 1.5))]
	return [[n, v, p, 0.0, null]]


## Bola no chão conforme o esporte e o tempo.
static func chao_da_bola(s: Sport) -> String:
	match str(s.get("kind")):
		"futebol":
			if str(s.get("pitch")) == "areia": return "bola_areia"
			if str(s.get("pitch")) == "futsal": return "futsal_chao"
			return "bola_grama_molhada" if s.rain > 0.2 else "bola_grama"
		"handebol": return "handebol_chao"
		"polo": return "bola_agua"
	return "bola_grama_dura"


static func _gol(s: Sport, n: String, v: float, p: float) -> Array:
	var kind := str(s.get("kind"))
	var modo := str((s.get("C") as Dictionary).get("modo", "pe"))
	match n:
		"quique":
			if v >= 0.75:          # o goleiro chegou
				if modo == "pe" and str(s.get("st")) == "jogo" and _r.randf() < 0.55:
					return [_um("espalma", 0.95)]
				return [_um({"agua": "bola_agua", "taco": "canela", "rede": "canela"}.get(modo, "luva_goleiro"), 0.95)]
			if absf(v - 0.41) < 0.005:
				return [_um("luva_goleiro", 0.7)]
			if v <= 0.31 and modo == "pe":
				return [_um("passe_pe", v * 1.3, 1.05)]
			if v <= 0.31 and modo == "taco":
				return [_um("taco_hoquei", v * 1.2, 1.1)]
			if v <= 0.31 and modo in ["mao", "agua"]:
				return [_um("mao_bola", v * 1.4)]
			return [_um(chao_da_bola(s), clampf(v * 1.15, 0.0, 1.0))]
		"chute":
			if v >= 0.85:
				return [_um("chute_forte", 1.0), _um("chute", 0.35)]
			return [_um("passe_pe", clampf(v * 1.25, 0.0, 1.0), clampf(p, 0.9, 1.1))]
		"taco":
			return [_um("taco_hoquei", clampf(v * 1.1, 0.0, 1.0), 0.94 if v > 0.85 else 1.05)]
		"vento_passa":
			match modo:
				"mao": return [_um("mao_bola", v * 1.1), _um("gira_implemento", v * 0.35, 1.3)]
				"agua": return [_um("mao_bola", v), _um("remada_mao", v * 0.6, 1.1)]
				"rede": return [_um("lacrosse_rede", v * 1.3)]
		"rede":
			if kind == "hoquei":
				return [_um("tabua_gol", 1.0), _um("rede_gol", 0.5, 1.0, 0.02)]
			return [_um("rede_gol", 1.0)] if kind != "polo" else [_um("rede_gol", 0.9), _um("bola_agua", 0.6, 0.9, 0.12)]
	return [[n, v, p, 0.0, null]]


static func _basquete(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"trave":
			return [_um("aro", clampf(v * 1.4, 0.0, 1.0))] if _r.randf() < 0.72 else [_um("tabela_basq", clampf(v * 1.3, 0.0, 1.0)), _um("aro", v * 0.6, 1.0, 0.04)]
		"rede":
			return [_um("rede_basq", 1.0)]
		"vento_passa":
			return [_um("mao_bola", 0.45), _um("passo_madeira", 0.35, 0.9)]
		"quique":
			if v >= 0.95:
				return [_um("mao_bola", 1.0, 0.85), _um("quique", 0.5)]
	return [[n, v, p, 0.0, null]]


static func _volei(s: Sport, n: String, v: float, p: float) -> Array:
	var praia: bool = s.get("beach") == true
	match n:
		"soco":
			if p > 1.9: return [_um("levanta", 0.9)]
			if p > 1.45: return [_um("manchete", 0.85)]
			if p > 1.2: return [_um("cortada", 0.85, 1.03)]
			if p < 0.8: return [_um("bloqueio_volei", 1.0)]
			return [_um("cortada", 1.0, 0.96)] if v > 0.6 else [_um("levanta", 0.8, 0.9)]
		"rede":
			return [_um("fita_rede", 0.95)]
		"quique":
			if praia:
				return [_um("bola_areia", clampf(v * 1.2, 0.0, 1.0), 0.9)]
			return [_um("volei_chao", clampf(v * 1.1, 0.0, 1.0), clampf(p + 0.1, 0.9, 1.1))]
	return [[n, v, p, 0.0, null]]


static func piso_tenis(s: Sport) -> String:
	return str(s.get("piso")) if "piso" in s else "dura"


static func _raquete(s: Sport, n: String, v: float, p: float) -> Array:
	match str(s.get("kind")):
		"tenis":
			match n:
				"raquete":
					if v >= 0.95: return [_um("raquete_forte", 1.0, p)]
					var m: Vector2 = s.get("spin_now")
					if v < 0.6 or m.x < -0.6: return [_um("raquete_slice", v * 1.35, p)]
					var h := s.athlete_of(int(s.get("hitter")))
					if h != null and absf(h.global_position.z) < 5.0: return [_um("raquete_voleio", 0.95, p)]
					return [_um("raquete", v * 1.1, p)]
				"quique":
					return [_um({"saibro": "bola_saibro", "grama": "bola_gramado"}.get(piso_tenis(s), "bola_dura"), clampf(v * 1.3, 0.0, 1.0))]
				"rede":
					return [_um("fita_rede", v * 1.5, 1.15 if p > 1.0 else 0.95)]
		"badminton":
			if n == "peteca":
				return [_um("peteca_smash", 1.0, p)] if v >= 0.95 else ([_um("peteca_leve", v * 1.5, p)] if v < 0.6 else [_um("peteca", v * 1.1, p)])
			if n == "rede":
				return [_um("fita_rede", 0.35, 1.3)]
		"squash":
			if n == "mesa":
				return [_um("squash_parede", clampf(v * 1.7, 0.0, 1.0), {0.7: 1.0, 0.9: 1.08}.get(p, 0.92))]
			if n == "quique":
				return [_um("squash_parede", v * 0.6, 0.8)]
			if n == "raquete":
				return [_um("raquete", v * 0.9, 1.12), _um("squash_parede", v * 0.3, 1.2, 0.0)]
	return [[n, v, p, 0.0, null]]


static func _contato(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"queda":
			return [_um("tackle", clampf(v * 1.25, 0.0, 1.0)), _um("carrinho", 0.35, 0.9, 0.09)]
		"chute":
			return [_um("chute_forte", 0.95, 0.92)]
		"vento_passa":
			return [_um("mao_bola", 0.45, 0.9), _um("gira_implemento", 0.4 * v, 1.25)]
		"quique":
			return [_um("mao_bola", 0.7)] if v < 0.4 else [_um("bola_grama", v)]
	return [[n, v, p, 0.0, null]]


static func _taco(s: Sport, n: String, v: float, p: float) -> Array:
	var cri := str(s.ev["script"]) == "cricket"
	match n:
		"taco":
			if cri: return [_um("taco_criquete", v)]
			return [_um("taco_aluminio", v)] if s.get("soft") == true else [_um("taco", v)]
		"soco":
			if cri and p < 1.0: return [_um("canela", 0.85, 0.9)]
			return [_um("luva_beisebol", clampf(v * 1.15, 0.0, 1.0), clampf(p * 0.75, 0.9, 1.15))]
		"quique":
			return [_um("bola_grama_dura", clampf(v * 1.2, 0.0, 1.0))]
		"trave":
			return [_um("wicket", 1.0)]
		"vento_passa":
			return [_um("gira_implemento", v * 1.3, 1.25 if v < 0.4 else 1.0)]
		"passo":
			return [_um("passo_grama", v)]
	return [[n, v, p, 0.0, null]]


static func _luta(s: Sport, n: String, v: float, p: float) -> Array:
	var tkd: bool = s.get("tkd") == true
	match n:
		"soco":
			if tkd:
				return [_um("colete", 1.0, p)] if v > 0.6 else [_um("luva_guarda", 0.8), _um("pegada", 0.3)]
			if v < 0.6:
				return [_um("luva_guarda", 0.85, p)]
			if p < 0.98:
				return [_um("golpe_corpo" if _r.randf() < 0.35 else "golpe_rosto", 1.0, clampf(p + 0.1, 0.9, 1.1))]
			return [_um("jab", 0.95, p), _um("golpe_rosto", 0.45)]
		"queda":
			return [_um("tatame" if tkd else "corpo_lona", clampf(v * 1.1, 0.0, 1.0))]
		"sino":
			return [_um("gongo", 0.95)] if v < 0.75 else [_um("gongo3", 0.95)]
		"bipe":
			return [["juiz_n%d" % clampi(int(s.get("count")), 1, 10), 0.95, 1.0, 0.0, null]]
		"apito":
			if tkd: return [["juiz_sijak" if v < 0.4 else "juiz_kalyeo", 0.95, 1.0, 0.0, null]]
	return [[n, v, p, 0.0, null]]


static func _agarre(s: Sport, n: String, v: float, p: float) -> Array:
	var judo: bool = s.get("judo") == true
	match n:
		"apito":
			if judo: return [["juiz_hajime" if v < 0.35 else "juiz_matte", 0.95, 1.0, 0.0, null]]
		"queda":
			return [_um("tatame", 1.0)] if judo else [_um("tatame", 0.9, 0.9), _um("colchao", 0.35, 1.1)]
		"vento_passa":
			return [_um("pegada", 1.0), _um("passo_tatame", 0.4)]
	return [[n, v, p, 0.0, null]]


static func _esgrima(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"apito": return [["juiz_allez", 0.95, 1.0, 0.0, null]]
		"buzina": return [_um("campainha", 0.8)]
		"passo": return [_um("pisa_esgrima", 0.85)]
		"esgrima":
			return [_um("esgrima", v), _um("esgrima_liga", 0.4, 1.0, 0.03)] if v > 0.7 else [_um("esgrima_toque", 0.9), _um("esgrima_leve", 0.5, 1.0, 0.01)]
		"vento_passa": return [_um("gira_implemento", v * 1.2, 1.9)]
	return [[n, v, p, 0.0, null]]


static func _peso(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"queda": return []
		"ferro":
			if v > 0.65: return [_um("anilha", 1.0, clampf(1.12 - float(s.get("bar_w")) * 0.0009, 0.82, 1.1))]
			if v > 0.45: return [_um("barra_ombro", 0.9)]
			return [_um("barra_sai", v * 1.4, 1.1)]
	return [[n, v, p, 0.0, null]]


static func _tiro(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"pistola":
			return [_um("carabina", clampf(v * 1.5, 0.0, 1.0), p)]          # as duas provas são de ar comprimido
		"alvo":
			return [_um("alvo_papel", v)] if str(s.ev["script"]) == "shooting" else [[n, v, p, 0.0, null]]
		"arco":
			return [[n, v, p, 0.0, null], _um("flecha_passa", v * 0.45, 1.0, 0.05)]
		"vento_passa":
			if str(s.ev["script"]) == "skeet": return [_um("lanca_prato", 0.75)]
			return [_um("respira", 0.5)]
		"espingarda":
			return [[n, v, p, 0.0, null], _um("cartucho", 0.6, 1.0, 0.7)]
	return [[n, v, p, 0.0, null]]


static func _golfe(s: Sport, n: String, v: float, p: float) -> Array:
	var lie := str(s.get("lie"))
	match n:
		"golfe":
			if v < 0.5: return [_um("tacada_leve", 0.8 if v > 0.34 else v)]
			if lie in ["areia", "bunker", "banca"]: return [_um("bunker", 1.0), _um("ferro_golfe", 0.4)]
			var longo := false
			var cl: Variant = s.get("club")
			if cl is int: longo = int(cl) == 0
			return [_um("driver", 1.0)] if longo and v > 0.8 else [_um("ferro_golfe", 1.0), _um("golfe", 0.4)]
		"quique":
			if v < 0.4: return [_um("bunker", 0.6, 1.1)]
			if s.get("holed_out") == true or (s.get("bp") as Vector3).distance_to((s.get("flag") as Vector3)) < 0.3: return [_um("buraco", 1.0)]
			return [_um("peteca_leve", 0.9, 0.6), _um("passo_grama", 0.5, 1.2, 0.05)]
	return [[n, v, p, 0.0, null]]


static func _rodas(s: Sport, n: String, v: float, p: float) -> Array:
	var bici: bool = str(s.ev["script"]) == "dirt" or s.get("bmx") == true
	match n:
		"skate_bate":
			if bici:
				return [_um("tranco_bike", clampf(v * 1.1, 0.0, 1.0), clampf(p + 0.2, 0.9, 1.15))]
			if absf(v - 0.8) < 0.01 and p == 1.0: return [_um("pop_skate", 1.0)]
			if p > 1.1: return [_um("skate_bate", v, p)]
			return [_um("pouso_skate", clampf(v * 1.1, 0.0, 1.0))]
		"ferro":
			return [_um("grind", 0.9)] if not bici else [_um("grind", 0.8, 0.85), _um("tranco_bike", 0.4)]
		"queda":
			return [_um("queda", v), _um("derrapa", 0.55, 1.0, 0.05)] if bici else [_um("queda", v), _um("skate_bate", 0.6, 1.0, 0.12), _um("skate_bate", 0.35, 1.1, 0.31)]
	return [[n, v, p, 0.0, null]]


static func _cavalo(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"galope":
			return [_um("galope_grama" if str(s.get("kind")) == "cce" else "galope_areia", clampf(v * 1.25, 0.0, 1.0), p)]
		"passo":
			return [_um("casco", clampf(v * 1.4, 0.0, 1.0), p)]
		"barra":
			return [_um("vara_toca", 0.6), _um("vara_cai", 0.95, 1.0, 0.05)]
	return [[n, v, p, 0.0, null]]


static func _escalada(s: Sport, n: String, v: float, p: float) -> Array:
	var sc := str(s.ev["script"])
	match n:
		"passo":
			if sc == "obstacle": return [_um("passo", v, p)]
			if p < 0.95: return [_um("pe_agarra", clampf(v * 1.2, 0.0, 1.0))]
			return [_um("agarra", clampf(v * 1.4, 0.0, 1.0))]
		"ferro":
			return [_um("mosquetao", 0.9)] if sc == "climb" else [_um("mao_barra", 0.7), _um("ferro", 0.12, p)]
		"queda":
			return [_um("colchao", 0.95)] if sc == "climb" else [[n, v, p, 0.0, null]]
		"sino":
			return [_um("botao", 1.0), _um("sino", 0.7, 1.0, 0.03)]
	return [[n, v, p, 0.0, null]]


static func _agua(s: Sport, n: String, v: float, p: float) -> Array:
	match n:
		"remada":
			if str(s.ev["script"]) == "boat_race" and s.get("kay") != true:
				return [_um("remo_entra", v * 1.1), _um("forqueta", v * 0.7, 1.0, 0.52), _um("forqueta", v * 0.35, 1.08, 0.74)]
			return [_um("pa_canoa", v * 1.15, p)]
		"mergulho":
			if str(s.ev["script"]) == "surf": return [_um("mergulho", v), _um("casco_onda", 0.6, 0.8, 0.06)]
		"mergulho_limpo":
			return [_um("casco_onda", 0.55, 1.1)]
		"bracada":
			return [_um("onda_prancha", clampf(v * 1.7, 0.1, 1.0))] if str(s.ev["script"]) == "surf" else [_um("pa_canoa", v, 0.9)]
		"skate_bate":
			return [_um("casco_onda", v, 0.9)]
		"quique":
			return [_um("casco_onda", 0.35, 1.3), _um("bola_agua", 0.5, 0.8)]
		"trave":
			return [_um("vara_toca", 0.6, 1.4)]
		"vento_passa":
			if str(s.ev["script"]) == "sail": return [_um("rede_gol", 0.6, 0.6), _um("corda_ringue", 0.6, 1.2, 0.1)]
	return [[n, v, p, 0.0, null]]
