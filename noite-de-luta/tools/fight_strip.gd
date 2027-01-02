extends SceneTree
## Tira de quadros da luta 2D em movimento: um FightStage2D do tamanho que ele tem no celular toca
## uma sequência de lances e a ferramenta fotografa um quadro a cada tantos, lado a lado. Serve
## para conferir câmera, passos, impacto e apresentação, que não aparecem numa pose parada.
## xvfb-run -a -s "-screen 0 700x520x24" godot --path . --resolution 600x420 --script res://tools/fight_strip.gd -- --out=/tmp/tira.png --case=troca [--every=5] [--from=0] [--max=48] [--at=30,90,150] [--cols=6] [--scale=0.5] [--fem] [--div=M77]
## --frames=DIR salva a sequência a 60/--every FPS, sem montar a tira. Caso "impacto" cobre pé, clinch e chão.
## --normal reproduz no ritmo Normal da tela da luta.
## --medir mede 180 quadros após 30 de aquecimento. Use --fixed-fps 30, sem vsync e sem gravar filme.
## --contatos captura o quadro de contato de cada golpe, respeitando o tempo da animação.
## --3d usa o esqueleto e a câmera da transmissão em 3D.
## --qualidade=0 a 3 fixa o perfil de imagem só nesta execução, de Desempenho até Ultra.
## --filme usa --write-movie /tmp/arena.avi --fixed-fps 30 e grava o áudio da arena.
## --sede="Madison Square Garden" fixa a planta da arena no 2D e no 3D.
## --espelho usa a identidade VANTA, SCL ou KAI com --org=ufc, pfl ou one.
## --circuito acrescenta trocas de eixo, corte e saída lateral no caso arena.
## --estilos usa os dez golpes da 1.91, pressão no clinch e disputa da guarda no caso arena.
## --evolucao abre o caso arena com as variações de encontro, troca de base e passo.
## --entrada inclui a apresentação inteira. --marcas inclui contato e cortes de teste no caso arena.
## Caso abalado: dois golpes limpos deixam o atleta 1 balançado. Caso castigo: dois atletas já machucados trocando golpes. --sangue=0 a 1 abre a cena com sangue no corpo, no calção e nas luvas.
## Casos: corner, exame, cerimonia (--decision=0 --announce=cinturao), intro, troca, clinch, chao, intervalo, ko (e ko_costas, ko_cara, ko_desaba, ko_apaga, ko_corpo, ko_perna, ko_em_pe), golpes (golpes2..9), defesas, corpo, estalo. Com --announce=cinturao|simples, o anúncio do
## vencedor depois do fim (use --tail=9 para ver tudo).

var SW := 568
var SH := 384


func _b(type: String, side: int, pos: String, data: Dictionary = {}) -> Dictionary:
	var parts := pos.split(":")
	var b := {"r": 1, "t": 12.3, "type": type, "side": side, "pos": parts[0], "g": parts[1] if parts.size() > 1 else "",
		"top": int(parts[2]) if parts.size() > 2 else -1, "cage": parts.size() > 3 and parts[3] == "cage", "dist": 1}
	b.merge(data, true)
	return b


func _ko_case(style: String, k: String, m: String = "KO", more := {}) -> Array:
	var z := "body" if style == "corpo" else ("leg" if style == "perna" else "head")
	return [
		_b("golpe", 0, "solto", {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
		_b("golpe", 0, "solto", {"k": k, "z": z, "hit": true, "dmg": 2.0, "dist": 2, "rock": [0.0, 0.8]}),
		_b("fim", 0, "solto", {"m": m, "ko": style}.merged(more)),
	]


func _cases() -> Dictionary:
	var S := "solto"
	return {
		"arena": [
			{"wait": 0.62},
			_b("golpe", 0, S, {"k":"jab_plexo", "z":"body", "hit":true, "quality":0.7, "dmg":0.4}),
			_b("golpe", 1, S, {"k":"direto_recuo", "z":"head", "hit":false, "def":"slip"}),
			{"wait":0.52},
			_b("golpe", 0, S, {"k":"chute_diagonal", "z":"body", "hit":true, "dmg":0.69}),
			{"wait":0.47},
			_b("golpe", 1, S, {"k":"chute_alto_frente", "z":"head", "hit":false, "def":"block"}),
			_b("golpe", 0, S, {"k":"gancho_costela", "z":"body", "hit":true, "dmg":0.51}),
			{"wait":0.55},
			_b("clinch", 1, "clinch", {"control":1, "grip":"nuca", "tie":0.72, "plum":true}),
			{"wait":0.52},
			_b("golpe", 1, "clinch", {"control":1, "grip":"nuca", "tie":0.45, "k":"joelhada_curta", "z":"body", "hit":true, "dmg":0.56}),
			_b("clinch", 0, "clinch", {"control":0, "grip":"cintura", "tie":0.79, "switch":true}),
			{"wait":0.6},
			_b("queda", 0, "chao:meia:0", {"td":"trip", "ok":true, "pin":0.67}),
			{"wait":0.75},
			_b("gnp", 0, "chao:meia:0", {"gk":"martelo", "hit":true, "dmg":0.47, "z":"head", "pin":-0.61}),
			{"wait":0.98},
			_b("repoe", 1, "chao:guarda:0", {"pin":-0.8}),
			{"wait":0.62},
			_b("levanta", 1, S),
			{"wait":0.92}
		] + _ko_case("costas", "cruzado_pivo"),
		"impacto": [
			{"wait": 0.38},
			_b("golpe", 0, S, {"k": "jab_passo", "z": "head", "hit": true, "quality": 0.35, "dmg": 0.28}),
			_b("golpe", 0, S, {"k": "direto_corpo", "z": "body", "hit": true, "quality": 0.91, "dmg": 0.62, "ci": 1}),
			{"wait": 0.44},
			_b("golpe", 1, S, {"k": "chute_alto_frente", "z": "head", "hit": false, "def": "block"}),
			{"wait": 0.34},
			_b("golpe", 0, S, {"k": "chute_baixo_frente", "z": "leg", "hit": true, "dmg": 0.49}),
			{"wait": 0.38},
			_b("golpe", 1, S, {"k": "direto", "z": "head", "hit": false, "def": "slip"}),
			_b("golpe", 0, S, {"k": "uppercut_frente", "z": "head", "hit": true, "ctr": true, "quality": 0.98, "dmg": 0.93}),
			{"wait": 0.5},
			_b("clinch", 1, "clinch", {"control": 1, "plum": true, "grip": "nuca"}),
			_b("golpe", 1, "clinch", {"control": 1, "grip": "nuca", "k": "joelhada_curva", "z": "body", "hit": true, "dmg": 0.73}),
			_b("clinch", 0, "clinch", {"control": 0, "switch": true, "grip": "cintura"}),
			_b("golpe", 0, "clinch", {"control": 0, "grip": "cintura", "k": "soco_curto", "z": "head", "hit": true, "dmg": 0.43}),
			_b("queda", 0, "chao:meia:0", {"td": "trip", "ok": true}), {"wait": 0.35},
			_b("gnp", 0, "chao:meia:0", {"gk": "martelo", "hit": true, "dmg": 0.56, "z": "head"}),
			_b("passa", 0, "chao:lateral:0"), {"wait": 0.25},
			_b("gnp", 0, "chao:lateral:0", {"gk": "joelhada", "hit": true, "dmg": 0.56, "z": "body"}),
			_b("fin", 0, "chao:lateral:0", {"sub": "kimura", "lock": true}),
			_b("aperta", 0, "chao:lateral:0", {"sub": "kimura", "n": 1, "of": 2, "tension": 0.5}),
			_b("aperta", 0, "chao:lateral:0", {"sub": "kimura", "n": 2, "of": 2, "tension": 1.0}),
			_b("escapa", 1, "chao:lateral:0", {"sub": "kimura"}),
			_b("repoe", 1, "chao:meia:0"), {"wait": 0.3}],
		# Resumo curto para vídeo: trocação, queda por golpe no corpo, corte, chão e nocaute.
		# Um golpe de cada família de mão, com volta completa à guarda, para conferir a captura.
		"maos": [
			{"wait": 0.8},
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.3}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 0.4}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 0.4}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "uppercut_saida", "z": "head", "hit": true, "dmg": 0.4}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "overhand", "z": "head", "hit": true, "dmg": 0.4}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "gancho_figado", "z": "body", "hit": true, "dmg": 0.4}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "jab_plexo", "z": "body", "hit": true, "dmg": 0.3}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": false, "def": "slip"}), {"wait": 0.35},
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": false, "def": "block"}), {"wait": 0.35},
		],
		# Chutes, joelho e cotovelo em pé, com volta à guarda.
		"pernas": [
			{"wait": 0.8},
			_b("golpe", 0, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.4}), {"wait": 0.4},
			_b("golpe", 1, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.4}), {"wait": 0.4},
			_b("golpe", 0, S, {"k": "chute_alto", "z": "head", "hit": false, "def": "block"}), {"wait": 0.4},
			_b("golpe", 1, S, {"k": "chute_frontal", "z": "body", "hit": true, "dmg": 0.4}), {"wait": 0.4},
			_b("golpe", 0, S, {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.4}), {"wait": 0.4},
			_b("golpe", 1, S, {"k": "cotovelada", "z": "head", "hit": true, "dmg": 0.4}), {"wait": 0.4},
			_b("golpe", 0, S, {"k": "chute_panturrilha", "z": "leg", "hit": true, "dmg": 0.4}), {"wait": 0.4},
		],
		"vitrine": [
			{"wait": 0.9},
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "quality": 0.5, "dmg": 0.35}),
			_b("golpe", 1, S, {"k": "direto", "z": "head", "hit": false, "def": "slip"}),
			_b("golpe", 0, S, {"k": "direto_corpo", "z": "body", "hit": true, "quality": 0.8, "dmg": 0.5}),
			{"wait": 0.6},
			_b("golpe", 1, S, {"k": "chute_baixo_frente", "z": "leg", "hit": true, "dmg": 0.5}),
			{"wait": 0.5},
			_b("golpe", 1, S, {"k": "chute_alto", "z": "head", "hit": false, "def": "block"}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 1.0, "cut": [0.0, 0.7], "bleed": [0.0, 0.6], "head": [0.2, 1.2]}),
			{"wait": 0.6},
			_b("golpe", 0, S, {"k": "gancho_figado", "z": "body", "hit": true, "dmg": 1.2}),
			_b("kd", 0, S, {"k": "gancho_figado", "z": "body", "next_guard": ""}),
			{"wait": 0.9},
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 0.3},
			_b("gnp", 0, "chao:guarda:0", {"gk": "soco", "hit": true, "dmg": 0.6, "z": "head"}),
			_b("gnp", 0, "chao:guarda:0", {"gk": "cotovelada", "hit": true, "dmg": 0.8, "z": "head", "cut": [0.0, 1.0], "bleed": [0.0, 0.9], "head": [0.2, 1.7]}),
			{"wait": 0.4},
			_b("levanta", 1, S), {"wait": 0.7},
			_b("golpe", 1, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4, "head": [0.5, 1.7]}),
			{"wait": 0.4},
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 0.9, "head": [0.5, 2.0]}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 2.0, "dist": 2, "rock": [0.0, 0.8]}),
			_b("fim", 0, S, {"m": "KO", "ko": "costas"}),
		],
		# O chão inteiro: queda, golpes, passagens, raspagem e o triângulo.
		"chao_inteiro": [
			{"wait": 0.7},
			_b("golpe", 1, S, {"k": "jab", "z": "head", "hit": false, "def": "slip"}),
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 0.5}),
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 2.0},
			_b("gnp", 0, "chao:guarda:0", {"gk": "soco", "hit": true, "dmg": 0.6, "z": "head"}),
			_b("gnp", 0, "chao:guarda:0", {"gk": "soco", "hit": false, "dmg": 0.0, "z": "head"}), {"wait": 1.0},
			_b("passa", 0, "chao:meia:0"), {"wait": 1.4},
			_b("gnp", 0, "chao:meia:0", {"gk": "cotovelada", "hit": true, "dmg": 0.8, "z": "head"}), {"wait": 0.6},
			_b("passa", 0, "chao:lateral:0"), {"wait": 1.8},
			_b("gnp", 0, "chao:lateral:0", {"gk": "joelhada", "hit": true, "dmg": 0.6, "z": "body"}), {"wait": 0.7},
			_b("passa", 0, "chao:montada:0"), {"wait": 1.0},
			_b("gnp", 0, "chao:montada:0", {"gk": "soco", "hit": true, "dmg": 0.8, "z": "head", "cut": [0.0, 0.8], "bleed": [0.0, 0.7]}),
			_b("gnp", 0, "chao:montada:0", {"gk": "martelo", "hit": true, "dmg": 0.8, "z": "head"}), {"wait": 0.8},
			_b("raspa", 1, "chao:guarda:1"), {"wait": 1.8},
			_b("fin", 0, "chao:guarda:1", {"sub": "triangulo", "lock": true}),
			_b("aperta", 0, "chao:guarda:1", {"sub": "triangulo", "n": 1, "of": 3, "tension": 0.33, "leverage": 0.1}),
			_b("aperta", 0, "chao:guarda:1", {"sub": "triangulo", "n": 2, "of": 3, "tension": 0.66, "leverage": 0.2}),
			_b("aperta", 0, "chao:guarda:1", {"sub": "triangulo", "n": 3, "of": 3, "tension": 1.0, "leverage": 0.3}),
			_b("fim", 0, "chao:guarda:1", {"m": "FIN", "how": "tap"}),
		],
		"parado": [{"wait": 30.0}],
		"castigo": _worn(0.55) + _worn(1.0),
		# Um golpe limpo deixa o atleta 1 balançado: pernas, cabeça e mãos de quem sentiu.
		"abalado": [_b("estudo", -1, "solto"), {"wait": 0.8},
			_b("golpe", 0, "solto", {"k": "gancho", "z": "head", "hit": true, "dmg": 0.9, "rock": [0.0, 0.85]}), {"wait": 0.2},
			_b("estudo", -1, "solto", {"rock": [0.0, 0.8]}), {"wait": 1.6},
			_b("golpe", 0, "solto", {"k": "direto", "z": "head", "hit": true, "dmg": 0.8, "rock": [0.0, 0.9]}), {"wait": 0.2},
			_b("estudo", -1, "solto", {"rock": [0.0, 0.7]}), {"wait": 2.0}],
		"pos": [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 2.0},
			_b("passa", 0, "chao:meia:0"), {"wait": 2.0},
			_b("passa", 0, "chao:lateral:0"), {"wait": 2.0},
			_b("passa", 0, "chao:montada:0"), {"wait": 2.0},
			_b("passa", 0, "chao:costas:0"), {"wait": 2.0},
		],
		"fins": _fins(subs_arg),
		"quedas": _tds(tds_arg.split(",")),
		# Levantar de cada posição do chão, com o de baixo saindo.
		"levantadas": _rises(["guarda", "meia", "lateral", "montada", "costas"]),
		# Queda que não entra: o outro sprawla (no meio e na grade), e o clinch na grade.
		"sprawl": [_b("queda", 0, "solto", {"td": "duas_pernas", "ok": false}), {"wait": 1.0},
			_b("queda", 0, "solto", {"td": "single", "ok": false}), {"wait": 1.0},
			_b("clinch", 0, "clinch::-1:cage"), {"wait": 3.0},
			_b("queda", 0, "clinch::-1:cage", {"td": "duas_pernas", "ok": false}), {"wait": 1.0},
			_b("queda", 1, "clinch::-1:cage", {"td": "duas_pernas", "ok": false}), {"wait": 1.0},
			_b("queda", 0, "clinch::-1:cage", {"td": "quadril", "ok": false}), {"wait": 1.0}],
		"calco": [_b("queda", 0, "chao:guarda:0", {"td": "trip", "ok": true}), {"wait": 1.0}, _b("levanta", 1, "solto"), {"wait": 0.6},
			_b("queda", 1, "solto", {"td": "trip", "ok": false}), {"wait": 1.0}],
		"golpes11": _each(["jab_encontro", "direto_cruzado", "gancho_pa", "chute_baixo_troca", "chute_chicote", "chute_lateral_alto", "joelhada_longa", "cotovelada_passo"]),
		"golpes9": _each(["jab_passo", "jab_ascendente", "direto_corpo", "gancho_figado", "uppercut_frente", "cruzado_saida", "soco_curto"]),
		"golpes7": _each(["chute_baixo_frente", "chute_frontal_tras", "chute_alto_frente", "chute_lateral_perna", "chute_crescente"]),
		"golpes8": _each(["cotovelada_diagonal", "cotovelada_curta", "joelhada_curva", "joelhada_frente"]),
		"golpes": _each(["jab", "direto", "gancho", "uppercut", "overhand", "cotovelada", "joelhada", "chute_baixo", "chute_corpo", "chute_alto", "chute_frontal", "chute_giratorio"]),
		"golpes2": _each(["backfist", "superman", "joelhada_voadora", "chute_obliquo", "chute_giratorio", "chute_rodado"]),
		"golpes3": _each(["chute_lateral", "chute_machado", "cotovelada_giratoria"]),
		"golpes4": _each(["gancho_tras", "chute_troca", "chute_frontal_rosto"]),
		"golpes6": _each(["chute_gancho", "cotovelada_descendente", "palmada"]),
		"golpes5": _each(["chute_pergunta", "chute_interno", "chute_meia_lua", "chute_voador", "cotovelada_ascendente", "joelhada_coxa"]),
		"gnp": [_b("queda", 0, "chao:lateral:0", {"td": "duas_pernas", "ok": true}), {"wait": 0.6},
			_b("gnp", 0, "chao:lateral:0", {"gk": "joelhada", "hit": true, "dmg": 0.6, "z": "body", "t": 1.0}), {"wait": 0.3},
			_b("gnp", 0, "chao:lateral:0", {"gk": "cotovelada", "hit": true, "dmg": 0.7, "z": "head", "t": 2.0}), {"wait": 0.3},
			_b("gnp", 0, "chao:lateral:0", {"gk": "martelo", "hit": true, "dmg": 0.6, "z": "head", "t": 3.0}), {"wait": 0.3},
			_b("gnp", 0, "chao:lateral:0", {"gk": "soco", "hit": true, "dmg": 0.6, "z": "head", "t": 4.0}), {"wait": 0.6}],
		"defesas": _misses(),
		# Estudo: a movimentação e as fintas de cada escola entre os ataques (use --ba/--bb).
		"estudo": [_b("estudo", -1, "solto", {"t": 10.0}), {"wait": 0.2}, _b("estudo", -1, "solto", {"t": 10.1}), {"wait": 0.2},
			_b("estudo", -1, "solto", {"t": 10.2}), {"wait": 0.2}, _b("estudo", -1, "solto", {"t": 10.3}), {"wait": 0.2},
			_b("estudo", -1, "solto", {"t": 10.4}), {"wait": 0.2}, _b("estudo", -1, "solto", {"t": 10.5}), {"wait": 0.6}],
		# Combinação de academia emendada (o 1-2-3 e o chute baixo do holandês).
		"combo": [_b("golpe", 0, "solto", {"k": "jab", "z": "head", "hit": false, "ci": 0, "sc": true, "dist": 1}),
			_b("golpe", 0, "solto", {"k": "direto", "z": "head", "hit": true, "dmg": 0.4, "ci": 1, "sc": true, "dist": 1}),
			_b("golpe", 0, "solto", {"k": "gancho", "z": "head", "hit": false, "ci": 2, "sc": true, "dist": 1}),
			_b("golpe", 0, "solto", {"k": "chute_baixo", "z": "legs", "hit": true, "dmg": 0.5, "ci": 3, "sc": true, "dist": 1}), {"wait": 1.0}],
		# Chutes de cada escola (use --ba): circular, teep e chute baixo.
		"chutes": _each(["chute_corpo", "chute_frontal", "chute_baixo", "chute_alto"]),
		# Socos na linha da cintura (troca de nível) e o estalo de cada um no corpo.
		"corpo": [_b("golpe", 0, "solto", {"k": "jab", "z": "body", "hit": true, "dmg": 0.4, "dist": 1}), {"wait": 0.7},
			_b("golpe", 0, "solto", {"k": "direto", "z": "body", "hit": true, "dmg": 0.6, "dist": 1}), {"wait": 0.7},
			_b("golpe", 0, "solto", {"k": "gancho", "z": "body", "hit": true, "dmg": 0.8, "dist": 1}), {"wait": 0.7},
			_b("golpe", 0, "solto", {"k": "uppercut", "z": "body", "hit": true, "dmg": 0.6, "dist": 1}), {"wait": 0.7}],
		# Do jab fraco à bomba: o estalo do contato cresce com o estrago.
		"estalo": [_b("golpe", 0, "solto", {"k": "jab", "z": "head", "hit": true, "dmg": 0.2, "dist": 1}), {"wait": 0.7},
			_b("golpe", 0, "solto", {"k": "direto", "z": "head", "hit": true, "dmg": 0.7, "dist": 1}), {"wait": 0.7},
			_b("golpe", 0, "solto", {"k": "gancho", "z": "head", "hit": true, "dmg": 1.3, "dist": 1}), {"wait": 0.9}],
		"trans": [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 0.8},
			_b("raspa", 1, "chao:guarda:1"), {"wait": 0.9},
			_b("passa", 1, "chao:lateral:1"), {"wait": 0.8},
			_b("repoe", 0, "chao:meia:1"), {"wait": 0.8},
			_b("mat_return", 1, "chao:costas:1"), {"wait": 0.9},
			_b("levanta", 0, S), {"wait": 0.8},
		],
		"cerimonia": [],
		"golpes14": _each(["jab_finta", "jab_vertical", "jab_ombro", "direto_esquiva", "direto_troca", "direto_plexo", "overhand_passo", "gancho_pivo", "gancho_ombro", "uppercut_intercepta", "uppercut_curto", "cruzado_finta"]),
		"golpes15": _each(["chute_baixo_passo", "chute_baixo_externo", "chute_panturrilha_troca", "chute_frontal_passo", "chute_frontal_troca", "chute_lateral_tras", "chute_medio_troca", "chute_medio_pivo", "chute_alto_passo", "chute_pergunta_frente"]),
		"golpes16": _each(["joelhada_entrada", "joelhada_tras", "joelhada_coxa_interna", "cotovelada_cruzada", "cotovelada_subida", "cotovelada_corte"]),
		"golpes13": _each(["jab_peito", "jab_angulo", "direto_alto", "direto_baixo", "gancho_retorno", "gancho_interno", "uppercut_saida", "uppercut_costela", "cruzado_salto", "chute_baixo_dentro", "chute_panturrilha_frente", "chute_joelho_falso", "chute_costela", "chute_pontape", "chute_alto_troca", "joelhada_coxa_frente", "joelhada_lateral", "cotovelada_interna", "cotovelada_recuo", "soco_cintura"]),
		"golpes12": _each(["jab_recuo","direto_passo","gancho_longo","cruzado_corpo","overhand_frente","chute_lateral_passo","chute_redondo_frente","chute_baixo_recuo","joelhada_diagonal","cotovelada_volta"]),
		"corner": [_b("fim_round", -1, S, {"n": 1}), {"wait": 20.0}],
		"exame": [_b("fim_round", -1, S, {"n": 1}), _b("medico", 0, S), {"wait": 9.0}],
		"intro": [_b("round", -1, S, {"n": 1}), _b("estudo", 0, S, {"t": 1.0}), _b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4})],
		"troca": [
			_b("estudo", 0, S, {"t": 2.0, "dist": 0}),
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4, "dist": 1}),
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.0, "dist": 1}),
			_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.7, "dist": 1}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": false, "t": 3.0, "dist": 2}),
			_b("golpe", 1, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.9, "dist": 1}),
			_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.8, "dist": 1}),
			_b("golpe", 0, S, {"k": "overhand", "z": "head", "hit": true, "dmg": 1.6, "dist": 2, "cut": [0.0, 0.6], "head": [0.2, 1.4]}),
			_b("balanca", 0, S, {"dist": 2}),
			_b("golpe", 1, S, {"k": "chute_alto", "z": "head", "hit": true, "dmg": 1.3, "dist": 1}),
			_b("estudo", 1, S, {"t": 4.0, "dist": 0}),
		],
		"clinch": [
			_b("clinch", 1, "clinch", {"plum": true}),
			_b("golpe", 1, "clinch", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.9}),
			_b("golpe", 0, "clinch", {"k": "cotovelada", "z": "head", "hit": true, "dmg": 0.8}),
			_b("clinch", 0, "clinch::-1:cage"),
			_b("golpe", 0, "clinch::-1:cage", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.6}),
			_b("solta", 0, S),
		],
		# Cada pegada do clinch com tempo para ver a briga por dentro: colar, tranca na cintura,
		# nuca, joelhos, cotovelo e a pressão na grade.
		"pegadas": [
			_b("clinch", 0, "clinch"), {"wait": 1.4},
			_b("clinch", 0, "clinch", {"control": 0, "grip": "cintura", "tie": 0.7}), {"wait": 1.4},
			_b("golpe", 0, "clinch", {"control": 0, "grip": "cintura", "k": "soco_curto", "z": "head", "hit": true, "dmg": 0.43}), {"wait": 0.6},
			_b("clinch", 1, "clinch", {"control": 1, "grip": "nuca", "tie": 0.6, "switch": true}), {"wait": 1.2},
			_b("golpe", 1, "clinch", {"control": 1, "grip": "nuca", "k": "joelhada_curta", "z": "body", "hit": true, "dmg": 0.56}), {"wait": 0.6},
			_b("golpe", 1, "clinch", {"control": 1, "grip": "nuca", "k": "cotovelada", "z": "head", "hit": true, "dmg": 0.6}), {"wait": 0.6},
			_b("clinch", 0, "clinch::-1:cage", {"control": 0, "grip": "grade", "tie": 0.8}), {"wait": 1.6},
			_b("golpe", 0, "clinch::-1:cage", {"control": 0, "grip": "grade", "k": "joelhada_coxa", "z": "leg", "hit": true, "dmg": 0.3}), {"wait": 0.8},
			_b("solta", 0, S), {"wait": 0.6},
		],
		"chao": [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}),
			_b("gnp", 0, "chao:guarda:0", {"hit": true, "dmg": 0.6}),
			_b("gnp", 0, "chao:guarda:0", {"hit": true, "dmg": 0.9, "t": 12.4}),
			_b("passa", 0, "chao:meia:0"),
			_b("passa", 0, "chao:montada:0"),
			_b("gnp", 0, "chao:montada:0", {"hit": true, "dmg": 1.0}),
			_b("fin", 0, "chao:montada:0", {"sub": "chave_braco", "lock": true}),
			_b("levanta", 1, S),
			_b("queda", 1, "chao:guarda:1", {"td": "suplex", "ok": true}),
		],
		"intervalo": [
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.5}),
			_b("queda", 1, "chao:guarda:1", {"td": "duas_pernas", "ok": true}),
			_b("levanta", 0, S),
			_b("fim_round", -1, S, {"n": 1}),
			{"wait": 12.0},
			_b("round", -1, S, {"n": 2}),
			_b("golpe", 1, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
		],
		"grade": [
			_b("clinch", 0, "clinch::-1:cage"), {"wait": 2.5},
			_b("golpe", 0, "clinch::-1:cage", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.9}), {"wait": 1.0},
			_b("golpe", 0, "clinch::-1:cage", {"k": "cotovelada", "z": "head", "hit": true, "dmg": 0.8}), {"wait": 1.5},
		],
		# Prensado: o mesmo clinch já com a pegada, da chegada na tela aos golpes curtos.
		"parede": [
			_b("clinch", 0, "clinch::-1:cage", {"control": 0, "grip": "grade", "tie": 0.8, "space": 0.96}), {"wait": 3.6},
			_b("golpe", 0, "clinch::-1:cage", {"control": 0, "grip": "grade", "k": "joelhada_coxa", "z": "leg", "hit": true, "dmg": 0.3, "space": 0.96}), {"wait": 0.8},
			_b("golpe", 1, "clinch::-1:cage", {"control": 0, "grip": "grade", "k": "cotovelada", "z": "head", "hit": true, "dmg": 0.5, "space": 0.96}), {"wait": 0.9},
			_b("golpe", 0, "clinch::-1:cage", {"control": 0, "grip": "grade", "k": "soco_curto", "z": "body", "hit": true, "dmg": 0.4, "space": 0.96}), {"wait": 0.9},
		],
		# Queda na grade e o trabalho dali: sentado na tela, golpes, meia-guarda e a volta em pé.
		# Quem derrubou com o soco vai para cima; e o lance que a fila deixou de fora, com os dois já no chão no lance seguinte.
		"kd_chao": [
			_b("golpe", 0, S, {"k": "cruzado", "z": "head", "hit": true, "dmg": 1.6, "dist": 2}), _b("kd", 0, S, {"k": "cruzado", "z": "head", "next_guard": "guarda"}),
			_b("gnp", 0, "chao:guarda:0", {"gk": "soco", "hit": true, "dmg": 0.6, "z": "head"}), {"wait": 0.4},
			_b("gnp", 0, "chao:guarda:0", {"gk": "martelo", "hit": true, "dmg": 0.6, "z": "head"}), {"wait": 2.0},
		],
		"salto_chao": [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4, "dist": 2}), {"wait": 0.5},
			_b("gnp", 0, "chao:guarda:0", {"gk": "soco", "hit": true, "dmg": 0.6, "z": "head"}), {"wait": 2.0},
		],
		"chao_grade": [
			_b("clinch", 0, "clinch::-1:cage", {"control": 0, "grip": "grade", "tie": 0.8, "space": 0.96}), {"wait": 2.6},
			_b("queda", 0, "chao:guarda:0:cage", {"td": "duas_pernas", "ok": true, "space": 0.96}), {"wait": 4.0},
			_b("gnp", 0, "chao:guarda:0:cage", {"gk": "soco", "hit": true, "dmg": 0.6, "z": "head", "space": 0.96}), {"wait": 0.4},
			_b("gnp", 0, "chao:guarda:0:cage", {"gk": "martelo", "hit": true, "dmg": 0.6, "z": "head", "space": 0.96}), {"wait": 3.2},
			_b("passa", 0, "chao:meia:0:cage", {"space": 0.96}), {"wait": 4.0},
			_b("levanta", 1, "solto::-1:cage", {"space": 0.9}), {"wait": 0.8},
		],
		"tranco": [
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 1.2, "impulse": 0.85, "quality": 0.95}), {"wait": 0.8},
			_b("golpe", 0, S, {"k": "uppercut", "z": "head", "hit": true, "dmg": 1.2, "impulse": 0.85, "quality": 0.95}), {"wait": 0.8},
			_b("golpe", 0, S, {"k": "chute_alto", "z": "head", "hit": true, "dmg": 1.4, "impulse": 0.95, "quality": 0.95}), {"wait": 0.8},
			_b("golpe", 0, S, {"k": "gancho_costela", "z": "body", "hit": true, "dmg": 1.0, "impulse": 0.85, "quality": 0.95}), {"wait": 0.8},
		],
		"dano": [
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.0, "cut": [0.0, 0.9], "head": [0.0, 1.6]}),
			_b("golpe", 0, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.9, "body": [0.0, 0.8]}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 1.2, "cut": [0.0, 1.3], "head": [0.0, 2.4]}),
			_b("golpe", 0, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.8}),
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.7, "cut": [0.0, 1.4], "head": [0.0, 2.6]}),
			{"wait": 3.0},
		],
		# 1.49.0: nocaute com golpes depois do apagão, nocaute limpo (sai andando), nocaute técnico em
		# pé (o árbitro abraça), balançado, finalização em etapas (apagou / lesão), sangue no chão e o
		# melhor momento do round no intervalo.
		"ko2": [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.5, "rock": [0.0, 0.3]}),
			_b("golpe", 0, S, {"k": "overhand", "z": "head", "hit": true, "dmg": 1.7, "dist": 2, "rock": [0.0, 0.6]}),
			_b("fim", 0, S, {"m": "KO", "ko": "cara", "follow": 3}),
		],
		"walk": [
			_b("golpe", 1, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
			_b("golpe", 0, S, {"k": "chute_alto", "z": "head", "hit": true, "dmg": 2.1}),
			_b("fim", 0, S, {"m": "KO", "ko": "apaga", "walk": true}),
		],
		"tkope": [
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.1, "rock": [0.0, 0.7], "dist": 2}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 0.8, "rock": [0.0, 0.75], "dist": 2}),
			_b("golpe", 0, S, {"k": "uppercut", "z": "head", "hit": true, "dmg": 0.8, "rock": [0.0, 0.8], "dist": 2}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 0.9, "rock": [0.0, 0.85], "dist": 2}),
			_b("fim", 0, S, {"m": "TKO", "ko": "em_pe"}),
		],
		"balancado": [
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.3, "rock": [0.0, 0.75]}),
			_b("balanca", 0, S, {"rock": [0.0, 0.75]}),
			_b("estudo", 0, S, {"t": 3.0, "rock": [0.0, 0.7], "dist": 1}), {"wait": 3.0},
			_b("clinch", 1, "clinch", {"survive": true, "rock": [0.0, 0.6]}), {"wait": 2.5},
		],
		"apaga": [
			_b("passa", 0, "chao:costas:0"), {"wait": 0.6},
			_b("fin", 0, "chao:costas:0", {"sub": "mata_leao", "lock": true}),
			_b("aperta", 0, "chao:costas:0", {"sub": "mata_leao", "n": 1, "of": 3}),
			_b("aperta", 0, "chao:costas:0", {"sub": "mata_leao", "n": 2, "of": 3}),
			_b("aperta", 0, "chao:costas:0", {"sub": "mata_leao", "n": 3, "of": 3}),
			_b("fim", 0, "chao:costas:0", {"m": "FIN", "sub": "mata_leao", "how": "sleep"}),
		],
		"lesao": [
			_b("passa", 0, "chao:montada:0"), {"wait": 0.6},
			_b("fin", 0, "chao:montada:0", {"sub": "chave_braco", "lock": false}),
			_b("fin", 0, "chao:montada:0", {"sub": "americana", "lock": true, "chain": 1}),
			_b("aperta", 0, "chao:montada:0", {"sub": "americana", "n": 1, "of": 2}),
			_b("aperta", 0, "chao:montada:0", {"sub": "americana", "n": 2, "of": 2}),
			_b("fim", 0, "chao:montada:0", {"m": "FIN", "sub": "americana", "how": "break"}),
		],
		"sangue": [
			_b("golpe", 0, S, {"k": "cotovelada", "z": "head", "hit": true, "dmg": 1.2, "cut": [0.0, 1.0], "bleed": [0.0, 0.9], "head": [0.0, 1.6]}),
			_b("queda", 0, "chao:montada:0", {"td": "duas_pernas", "ok": true}),
			_b("gnp", 0, "chao:montada:0", {"gk": "soco", "hit": true, "dmg": 0.8, "z": "head", "t": 1.0}), {"wait": 0.4},
			_b("gnp", 0, "chao:montada:0", {"gk": "cotovelada", "hit": true, "dmg": 0.9, "z": "head", "t": 2.0}), {"wait": 0.4},
			_b("gnp", 0, "chao:montada:0", {"gk": "soco", "hit": true, "dmg": 0.8, "z": "head", "t": 3.0}), {"wait": 3.0},
			_b("levanta", 1, S), {"wait": 2.5},
		],
		"melhor": [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
			_b("golpe", 1, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 1.4, "rock": [0.6, 0.0], "dist": 2}),
			_b("kd", 1, S, {"k": "gancho"}),
			_b("estudo", 0, S, {"t": 5.0}), {"wait": 1.5},
			_b("fim_round", -1, S, {"n": 1}),
			{"wait": 9.0},
		],
		# Cada jeito de cair no nocaute (1.56.0): ko_costas, ko_cara, ko_desaba, ko_apaga, ko_corpo,
		# ko_perna e ko_em_pe.
		"ko_costas": _ko_case("costas", "direto"),
		"ko_cara": _ko_case("cara", "gancho"),
		"ko_desaba": _ko_case("desaba", "uppercut"),
		"ko_apaga": _ko_case("apaga", "chute_alto"),
		"ko_corpo": _ko_case("corpo", "chute_corpo"),
		"ko_perna": _ko_case("perna", "chute_baixo"),
		"ko_segue": _ko_case("costas", "cruzado", "KO", {"follow": 3, "shock": 1.2}),
		"ko_segue_cara": _ko_case("cara", "overhand", "KO", {"follow": 2, "shock": 1.3}),
		"ko_saida": _ko_case("apaga", "direto", "KO", {"walk": true, "shock": 2.0}),
		"ko_em_pe": _ko_case("em_pe", "gancho", "TKO"),
		# Queda sem nocaute pelo golpe no corpo e pela perna, de volta em pé.
		"kd_corpo": [_b("golpe", 0, S, {"k": "gancho_figado", "z": "body", "hit": true, "dmg": 1.2}), _b("kd", 0, S, {"k": "gancho_figado", "z": "body", "next_guard": ""}), {"wait": 0.8}],
		"kd_perna": [_b("golpe", 0, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 1.2}), _b("kd", 0, S, {"k": "chute_baixo", "z": "legs", "next_guard": ""}), {"wait": 0.8}],
		"ko": [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
			_b("golpe", 1, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.1, "cut": [0.5, 0.0], "head": [1.2, 0.3]}),
			_b("kd", 1, S, {"k": "direto"}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 2.0, "dist": 2}),
			_b("fim", 0, S, {"m": "KO"}),
		],
	}


var subs_arg := "mata_leao:t:costas"
var tds_arg := "duas_pernas,single,suplex,quadril,uchi_mata,seoi,trip,puxar_guarda"


## Finalizações: "sub:t|b:posição[:fim|solta|sprawl]", separadas por vírgula. Cada uma parte da
## posição de chão, encaixa e o outro escapa ("fim": bate; "solta": não encaixa; "sprawl": vem de
## pegar o pescoço em pé). Quem ataca é o lutador 0.
func _fins(spec: String) -> Array:
	var out: Array = []
	for item: String in spec.split(","):
		var parts := item.split(":")
		var sub := parts[0]
		var on_top := parts.size() < 2 or parts[1] == "t"
		var g := parts[2] if parts.size() > 2 else "guarda"
		var how := parts[3] if parts.size() > 3 else ""
		var pos := "chao:%s:%d" % [g, 0 if on_top else 1]
		if how == "sprawl":
			out.append(_b("pega_pescoco", 0, pos, {"sub": sub}))
		else:
			out.append(_b("passa", 0 if on_top else 1, pos))
			out.append({"wait": 0.6})
		out.append(_b("fin", 0, pos, {"sub": sub, "lock": how != "solta"}))
		if how in ["fim", "apaga"]:
			for n in 2:
				out.append(_b("aperta", 0, pos, {"sub": sub, "n": n + 1, "of": 2, "tension": 0.5 * (n + 1), "leverage": 0.2}))
			out.append(_b("fim", 0, pos, {"m": "FIN", "how": "sleep" if how == "apaga" else "tap"}))
			out.append({"wait": 3.0})
		elif how != "solta":
			out.append(_b("escapa", 1, pos, {"sub": sub}))
		out.append({"wait": 0.5})
		if how not in ["fim", "apaga"]:
			out.append(_b("levanta", 1, "solto"))
			out.append({"wait": 0.5})
	return out


func _rises(from: Array) -> Array:
	var out: Array = []
	for g: String in from:
		out.append(_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}))
		if g != "guarda":
			out.append(_b("passa", 0, "chao:%s:0" % g))
		out.append({"wait": 0.5})
		out.append(_b("levanta", 1, "solto"))
		out.append({"wait": 0.8})
	return out


## Uma queda por vez; depois de cada uma os dois levantam.
func _tds(ks: Array) -> Array:
	var out: Array = []
	for k: String in ks:
		if k == "puxar_guarda":
			out.append(_b("puxa_guarda", 0, "chao:guarda:1"))
		else:
			out.append(_b("queda", 0, "chao:guarda:0", {"td": k, "ok": true}))
		out.append({"wait": 0.8})
		out.append(_b("levanta", 1, "solto"))
		out.append({"wait": 0.6})
	return out


## Golpes que não entram, para ver a defesa de cada escola (o lutador 1 defende; use --bb).
func _misses() -> Array:
	var out: Array = []
	var n := 0
	for it: Array in [["jab", "head"], ["direto", "head"], ["gancho", "head"], ["chute_alto", "head"], ["chute_corpo", "body"], ["chute_baixo", "leg"]]:
		n += 1
		out.append(_b("golpe", 0, "solto", {"k": it[0], "z": it[1], "hit": false, "dist": 1, "t": 10.0 + float(n) / 7.0 + 0.01}))
		out.append({"wait": 0.7})
	return out


## Um golpe por vez, todos acertando, com pausa entre eles (para --peak).
## Os dois castigados: corte, inchaço, hematomas, costela e perna marcadas. `k` de 0 a 1.
func _worn(k: float) -> Array:
	var state := {"cut": [0.5 * k, 0.9 * k], "head": [1.6 * k, 2.5 * k], "swell": [0.6 * k, 1.5 * k], "body": [0.6 * k, 0.9 * k],
		"legs": [0.9 * k, 0.7 * k], "calf": [0.3 * k, 0.1 * k], "bleed": [0.45 * k, 0.9 * k], "source": [1, 0],
		"sites": [[0.0, 0.5 * k, 0.2 * k, 0.0], [0.9 * k, 0.1, 0.6 * k, 0.4 * k]],
		"flows": [[0.0, 0.3 * k, 0.15 * k, 0.0], [0.6 * k, 0.0, 0.2 * k, 0.1 * k]],
		"marks": [FightDamage.pack_marks([0.2 * k, 0.7 * k, 0.4 * k, 0.1]), FightDamage.pack_marks([0.9 * k, 0.8 * k, 0.7 * k, 0.6 * k])],
		"stamina": [1.0 - 0.6 * k, 1.0 - 0.75 * k]}
	return [_b("estudo", -1, "solto", state), {"wait": 1.2},
		_b("golpe", 0, "solto", state.merged({"k": "direto", "z": "head", "hit": true, "dmg": 0.8, "contact_site": 0})), {"wait": 0.6},
		_b("golpe", 0, "solto", state.merged({"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.8})), {"wait": 0.4},
		_b("golpe", 0, "solto", state.merged({"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.8})), {"wait": 0.4},
		_b("golpe", 0, "solto", state.merged({"k": "direto_corpo", "z": "body", "hit": true, "dmg": 0.6})), {"wait": 0.4},
		_b("golpe", 1, "solto", state.merged({"k": "gancho", "z": "head", "hit": true, "dmg": 0.6, "contact_site": 1})), {"wait": 1.4}]


func _each(ks: Array) -> Array:
	var out: Array = []
	for k: String in ks:
		out.append(_b("golpe", 0, "solto", {"k": k, "z": "leg" if FightEngine.STRIKES[k]["zone"] == "legs" else FightEngine.STRIKES[k]["zone"], "hit": true, "dmg": 0.5, "dist": 1}))
		out.append({"wait": 0.7})
	return out


func _initialize() -> void:
	var out := "/tmp/tira.png"
	var which := "troca"
	var frames := ""
	var venue := ""
	var every := 5
	var max_n := 48
	var cols := 6
	var scale := 0.5
	var fem := false
	var tones := false
	var div := ""
	var tail := 1.2
	var ann := ""
	var dec := -2
	var from := 0
	var at: Array = []
	var peaks: Array = []
	var contacts := "--contatos" in OS.get_cmdline_user_args()
	var only := ""
	var ptypes: Array = ["golpe"]
	var hot := false
	var org_arg := ""
	var base_a := "boxe"
	var base_b := "muay_thai"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sede="):
			venue = a.substr(7)
		elif a.begins_with("--frames="):
			frames = a.substr(9)
			DirAccess.make_dir_recursive_absolute(frames)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--case="):
			which = a.substr(7)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--max="):
			max_n = int(a.substr(6))
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--scale="):
			scale = float(a.substr(8))
		elif a.begins_with("--div="):
			div = a.substr(6)
		elif a.begins_with("--tail="):
			tail = float(a.substr(7))
		elif a.begins_with("--decision="):
			# Sem lance "fim": a luta vai para os juízes e quem vence é este lado (-1 = empate).
			dec = int(a.substr(11))
		elif a.begins_with("--announce="):
			# Depois do fim, o anúncio do vencedor: --announce=cinturao (com cinturão) ou --announce=simples.
			ann = a.substr(11)
		elif a.begins_with("--from="):
			from = int(a.substr(7))
		elif a == "--hot":
			# Encarada de quem provocou na coletiva (mais perto, sem tocar as luvas).
			hot = true
		elif a.begins_with("--ba="):
			base_a = a.get_slice("=", 1)
		elif a.begins_with("--bb="):
			base_b = a.get_slice("=", 1)
		elif a.begins_with("--qualidade="):
			AppSettings.fight_quality = clampi(int(a.get_slice("=", 1)), -1, 3)
		elif a.begins_with("--sw="):
			SW = int(a.get_slice("=", 1))
		elif a.begins_with("--sh="):
			SH = int(a.get_slice("=", 1))
		elif a.begins_with("--at="):
			for part in a.substr(5).split(","):
				at.append(int(part))
		elif a.begins_with("--peak="):
			for part in a.substr(7).split(","):
				peaks.append(float(part))
		elif a.begins_with("--ptype="):
			ptypes = Array(a.substr(8).split(","))
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--tds="):
			tds_arg = a.substr(6)
		elif a.begins_with("--subs="):
			subs_arg = a.substr(7)
		elif a == "--fem":
			fem = true
		elif a == "--tones":
			tones = true
		elif a.begins_with("--org="):
			# Identidade da organização na lona e na grade (--org=ufc mostra o logo oficial).
			org_arg = a.get_slice("=", 1)
	if div == "":
		div = "F57" if fem else "M77"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--real="):
			# Atletas do Mundo real pelo nome do endereço: --real=alex-pereira,jon-jones
			RealWorld.pending = true
			w = WorldGenerator.generate(2027)
			for f: Fighter in w.fighters.values():
				if RealPhotos.eligible(f, w):
					var key := RealPhotos.slug(f.first, f.last)
					if key == a.substr(7).get_slice(",", 0): fa = f
					elif key == a.substr(7).get_slice(",", 1): fb = f
	if "--tatuagens" in OS.get_cmdline_user_args():
		fa.look.merge({"an_pecs":0.62, "an_veins":0.85, "an_cuts":0.77, "an_waist":-0.5,
			"an_biceps":0.68, "an_delts":0.58, "an_quads":0.64, "an_upper":0.37,
			"tt":0, "ink":{"delt_l":{"m":"waves"}, "forearm_l":{"m":"koi"}, "calf_l":{"m":"scales"},
				"back":{"m":"wolf"}, "thigh_r":{"m":"moth"}, "neck_l":{"m":"rose"}, "chest":{"m":"eagle"}}}, true)
		fb.look.merge({"an_neck_width":0.58, "an_lats":0.49, "an_quads":0.71, "an_lower":0.55,
			"an_forearms":0.46, "an_triceps":0.87, "an_cuts":0.67, "an_veins":0.45,
			"tt":0, "ink":{"delt_r":{"m":"wolf"}, "forearm_r":{"m":"fern"}, "flank_r":{"m":"mountain"},
				"thigh_r":{"m":"peony"}, "calf_l":{"m":"meander"}, "neck_r":{"m":"leaves"}}}, true)
	for a in OS.get_cmdline_user_args():
		# Roupa escolhida, para conferir pano e costura: --veste0=corte,tecido,estampa,cor,detalhe,desenho e --veste1=…
		if a.begins_with("--veste"):
			var wearer := fa if a[7] == "0" else fb
			var bits := a.get_slice("=", 1).split(",")
			for i in bits.size():
				wearer.look[["kit_cut", "sh_fabric", "sh_print", "sh_c", "sh_t", "sh_d"][i]] = int(bits[i])
		elif a.begins_with("--fama="):
			# Popularidade dos dois: decide quantos patrocinadores vão no calção.
			fa.popularity = float(a.get_slice("=", 1))
			fb.popularity = fa.popularity
	if which == "arena":
		w.champions[div] = fa.id
		fa.look.merge({"hs":4, "kit_cut":0, "sh_fabric":1}, true)
		fb.look.merge({"hs":22, "kit_cut":1, "sh_print":2, "sh_fabric":2, "sh_c":3, "sh_t":1}, true)
	fa.base = base_a
	fb.base = base_b
	if not fa.vida.has("real"):
		fa.nickname = "Pitbull"
		fa.record = {"w": 14, "l": 2, "d": 0}
		fb.record = {"w": 9, "l": 3, "d": 1}
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var st := FightStage2D.new()
	if "--boxe" in OS.get_cmdline_user_args():
		st.setup_boxing(w, fa, fb)
	else:
		st.setup(w, fa, fb)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--sangue="):
			# Abre a cena com o sangue do rosto já no peito, no calção e nas luvas.
			var level := clampf(float(arg.get_slice("=", 1)), 0.0, 1.0)
			for r: Rig2D in st.rigs:
				r.wear.blood = Vector4(level, level * 0.85, level * 0.7, level * 0.8)
				r.glove_blood = level * 0.7
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--festa="):
			for r: Rig2D in st.rigs:
				r.manner["cele"] = arg.get_slice("=", 1)
	if "--normal" in OS.get_cmdline_user_args():
		st.time_scale = AppSettings.FIGHT_MOTION[0]
	if "--espelho" in OS.get_cmdline_user_args() and org_arg in ["ufc", "pfl", "one"]:
		RealWorld.activate(true, true)
		w.event_counters = {"_real":1, "_mirror":1}
		var ev := FightEvent.new()
		ev.tier = 2 if org_arg == "ufc" else 0
		ev.name = MirrorBrands.short(org_arg) + " 337"
		ev.kind = {"pfl":"vfl", "one":"zen"}.get(org_arg, "")
		ev.week = 7
		ev.city = {"ufc":"Las Vegas", "one":"Bangcoc", "pfl":"Chicago"}[org_arg]
		st.set_event(w, ev)
		st.production = 2
		st.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "4",
			"title": "CINTURÃO PESO-MEIO-MÉDIO · " + MirrorBrands.short(org_arg), "rounds": 5})
		st.set_clock(2, "4:45")
		st.bout_info = {"event":ev.name, "city":ev.city, "ppv":true, "rounds":5}
	elif org_arg != "":
		var o: Dictionary = Promotions.ORGS.get(org_arg, Promotions.ORGS["lgc"])
		st.production = 2
		st.apply_identity({"key": org_arg, "logo": Promotions.top_short() if org_arg in ["ufc", "lgc"] else String(o.get("logo", "")), "c1": Color(String(o["c1"])), "c2": Color(String(o["c2"]))})
		st.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "4", "title": ("CINTURÃO PESO-MEIO-MÉDIO DO UFC" if org_arg in ["ufc", "lgc"] else "CINTURÃO PESO-MEIO-MÉDIO · " + Promotions.circuit_name(org_arg).to_upper()), "rounds": 5})
		st.set_clock(2, "3:45")
		if which == "impacto" and org_arg == "ufc":
			st.bout_info = {"event": "UFC Fight Night", "venue": "UFC APEX", "city": "Las Vegas", "ppv": false, "div": "Peso-meio-médio", "slot": "Luta principal", "rounds": 5}
			st.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "3", "tb": "4", "title": "", "rounds": 5})
	if not venue.is_empty():
		var site := st.bout_info.duplicate()
		site["venue"] = venue
		var city = Promotions.UFC_VENUES.find_key(venue)
		if city != null:
			site["city"] = city
		st.bout_info = site
		print("Arena ", st.building.key)
	if which == "cerimonia" and dec in [0, 1]:
		st.result_info = {"side":dec, "name":(fa if dec == 0 else fb).last.to_upper(), "method":"DEC"}
	if tones:
		# Tons e calções bem diferentes, para saber de quem é cada braço e perna no embolado.
		(st.rigs[0] as Rig2D).skin = Color("#E2B48E")
		(st.rigs[1] as Rig2D).skin = Color("#7A4A2C")
		(st.rigs[0] as Rig2D).shorts = Color("#1F4FA8")
		(st.rigs[1] as Rig2D).shorts = Color("#D9A521")
	st.custom_minimum_size = Vector2.ZERO
	st.position = Vector2.ZERO
	st.size = Vector2(SW, SH)
	st.heated = hot
	var measure := "--medir" in OS.get_cmdline_user_args()
	var movie := measure or "--filme" in OS.get_cmdline_user_args()
	var tm := 0
	var draws := 0.0
	var verts := 0
	var primitives := 0.0
	if measure:
		max_n = 210
	var free_cam: Array = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cam="):
			for one in a.substr(6).split(";"):
				free_cam.append(one.split_floats(","))
	var plans := PackedStringArray()
	var last_plan := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--plano="):
			# --plano=baixa,rosto,ombro: prende a câmera da luta em cada plano, um por foto.
			plans = a.substr(8).split(",")
	var display: Control = st
	var view: FightView3D = null
	if "--3d" in OS.get_cmdline_user_args():
		view = FightView3D.new()
		view.setup(st, st._org, st.logo)
		view.size = Vector2(SW, SH)
		display = view
	if movie:
		bg.add_child(display)
		frames = "filme"
	else:
		root.add_child(display)
	await process_frame
	st.set_process(false)
	if view != null and not movie:
		# A vista 3D tem molas e captura com memória: anda no mesmo passo do palco.
		view.set_process(false)
	var beats: Array = (_cases().get(which, []) as Array).duplicate()
	var variations := which == "arena" and "--evolucao" in OS.get_cmdline_user_args()
	if variations:
		beats = [
			{"wait":0.82},
			_b("golpe", 0, "solto", {"k":"jab_encontro", "z":"head", "hit":true, "quality":0.66, "dmg":0.32}),
			_b("golpe", 1, "solto", {"k":"direto_cruzado", "z":"head", "hit":false, "def":"slip"}),
			{"wait":0.58},
			_b("golpe", 1, "solto", {"k":"chute_baixo_troca", "z":"legs", "hit":true, "dmg":0.43}),
			{"wait":0.47},
			_b("golpe", 0, "solto", {"k":"chute_lateral_alto", "z":"head", "hit":false, "def":"block"}),
			{"wait":0.47},
			_b("golpe", 1, "solto", {"k":"gancho_pa", "z":"body", "hit":true, "quality":0.81, "dmg":0.56}),
			{"wait":0.72},
			_b("golpe", 0, "solto", {"k":"chute_chicote", "z":"body", "hit":true, "dmg":0.59}),
			{"wait":0.67},
			_b("golpe", 1, "solto", {"k":"joelhada_longa", "z":"body", "hit":true, "dmg":0.61}),
		] + beats.slice(8)
	if which == "arena" and "--estilos" in OS.get_cmdline_user_args():
		beats = [
			{"wait":0.82},
			_b("golpe", 0, "solto", {"k":"jab_recuo", "z":"head", "hit":true, "dmg":0.32}),
			_b("golpe", 1, "solto", {"k":"direto_passo", "z":"head", "hit":false, "def":"slip"}),
			{"wait":0.58},
			_b("golpe", 0, "solto", {"k":"gancho_longo", "z":"head", "hit":true, "dmg":0.51}),
			_b("golpe", 0, "solto", {"k":"cruzado_corpo", "z":"body", "hit":true, "dmg":0.5}),
			{"wait":0.6},
			_b("golpe", 1, "solto", {"k":"chute_baixo_recuo", "z":"leg", "hit":true, "dmg":0.68}),
			{"wait":0.79},
			_b("golpe", 1, "solto", {"k":"chute_lateral_passo", "z":"body", "hit":false, "def":"block"}),
			{"wait":0.62},
			_b("golpe", 1, "solto", {"k":"chute_redondo_frente", "z":"body", "hit":true, "dmg":0.64}),
			{"wait":0.41},
			_b("golpe", 0, "solto", {"k":"cotovelada_volta", "z":"head", "hit":true, "dmg":0.52, "dist":2}),
			{"wait":0.59},
			_b("clinch", 1, "clinch", {"control":1, "grip":"nuca", "tie":0.69, "grip_load":[0.34, 0.15]}),
			{"wait":0.83},
			_b("golpe", 1, "clinch", {"control":1, "grip":"nuca", "tie":0.55, "k":"joelhada_diagonal", "z":"body", "hit":true, "dmg":0.61}),
		] + beats.slice(13, 23) + _ko_case("costas", "overhand_frente")
	if which == "arena" and "--circuito" in OS.get_cmdline_user_args():
		# Trajetória repetível para comparar enquadramento, sombra e contato.
		var track: Array = []
		var moves := [[0.08, 0.88, "circular"], [0.27, 0.52, "cortar"], [0.49, -0.18, "cortar"],
			[0.68, -0.59, "cortar"], [0.85, -0.27, "cortar"], [0.44, 0.82, "circular"],
			[0.24, 0.71, "circular"], [0.08, -0.81, "circular"]]
		var count := 0
		for beat: Dictionary in beats:
			if count < moves.size() and beat.get("type") == "golpe" and beat.pos == "solto":
				var data: Array = moves[count]
				var path := {"space":data[0], "lane":data[1], "move":data[2], "mover":0,
					"cage":float(data[0]) > 0.83, "angle":-0.57 if count in [5,6] else 0.2}
				track.append(_b("estudo", 0, "solto", path))
				if count in [0, 3, 5]:
					track.append({"wait":0.6})
				beat.merge(path, true)
				count += 1
			track.append(beat)
		beats = track
	if which == "arena" and "--marcas" in OS.get_cmdline_user_args():
		beats.insert(3, _b("golpe", 0, "solto", {"k":"cotovelada_passo" if variations else "cotovelada", "z":"head", "hit":true, "quality":0.89,
			"dmg":0.79, "contact_site":0, "source":[0, 0], "head":[0.0, 0.92], "cut":[0.0, 0.28],
			"sites":[[0, 0, 0, 0], [0.28, 0, 0, 0]], "flows":[[0, 0, 0, 0], [0.49, 0, 0, 0]],
			"residual":[0, 0.44], "load":[0.13, 0.4], "swell":[0.0, 0.57], "bleed":[0.0, 0.49]}))
	if "--entrada" in OS.get_cmdline_user_args():
		st.walkout = true
		beats.push_front(_b("round", -1, "solto", {"n":1, "t":0.0}))
		for f: Fighter in [fb, fa]:
			print("Trilha de entrada ", Walkout.song(String(Signature.night(f)["genre"])))
	if only != "":
		var keep: Array = []
		for x: Dictionary in beats:
			if x.has("type") and (String(x.get("k", "")) in only.split(",") or String(x.get("td", "")) in only.split(",") or (String(x["type"]) == "puxa_guarda" and "puxar_guarda" in only.split(","))):
				keep.append(x)
				keep.append({"wait": 0.7})
				if String(x["type"]) in ["queda", "puxa_guarda"]:
					keep.append(_b("levanta", 1, "solto"))
					keep.append({"wait": 0.6})
		beats = keep
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--festa="):
			# --festa=rugido,joelhos: prende os atos da comemoração (cage_joy.gd).
			st.joy.pin = Array(arg.get_slice("=", 1).split(","))
	var shots: Array = []
	var frame := 0
	var after := 0.0
	if which != "intro":
		for k in 50:
			st._process(1.0 / 60.0)
	if not at.is_empty():
		max_n = at.size()
	var saved := 0
	var opening := 0
	while (shots.size() if frames == "" else saved) < max_n:
		if which in ["impacto", "arena"]:
			if bool(st._act.get("intro", false)):
				opening = frame
			st.set_clock(1, Fmt.clock(300.0 - (frame - opening) / 60.0))
		if st.idle() and not beats.is_empty() and (beats[0] as Dictionary).has("wait"):
			beats[0]["wait"] = float(beats[0]["wait"]) - 1.0 / 60.0
			if float(beats[0]["wait"]) <= 0.0:
				beats.pop_front()
		elif st.idle() and not beats.is_empty():
			var sent: Dictionary = beats.pop_front()
			st.add_beat(sent)
			if sent.get("type") == "golpe" and not beats.is_empty() and beats[0].get("type", "") in ["kd", "fim"]:
				# Como na luta de verdade: a queda já está na fila quando o golpe entra.
				st.add_beat(beats.pop_front())
		elif st.idle():
			after += 1.0 / 60.0
			if after > tail:
				break
		if dec > -2 and beats.is_empty() and st.idle() and not st._ended:
			st.decision(dec)
		if ann != "" and st._ended and not st._ann_on:
			st.announce(ann == "cinturao", "E O NOVO CAMPEÃO!" if ann == "cinturao" else "")
		var pending := contacts and not bool(st._act.get("hit", false))
		var p0 := float(st._act.get("p", -1.0)) if String(st._act.get("type", "")) in ptypes else -1.0
		st._process(1.0 / 60.0)
		if view != null and "--cortes" in OS.get_cmdline_user_args() and view._shot != last_plan:
			last_plan = view._shot
			print("plano ", last_plan, " aos ", snappedf(frame / 60.0, 0.1), " s")
		if view != null and not movie and not plans.is_empty():
			var plan := plans[shots.size() % plans.size()]
			view.plan_lock = plan
			if view._shot != plan:
				view._shot = plan
				view._face_of = shots.size() % 2
				view._snap = true
			view._shot_left = 9.0
		if view != null and not movie:
			view._process(1.0 / 60.0)
			# Câmera livre para conferir a arena: --cam=x,y,z,alvo x,y,z,lente (várias, com ";", uma por foto).
			if not free_cam.is_empty():
				var c: PackedFloat64Array = free_cam[shots.size() % free_cam.size()]
				view._cam.fov = c[6]
				var eye := Vector3(c[0], c[1], c[2])
				var goal := Vector3(c[3], c[4], c[5])
				if c[0] >= 900.0:
					# 900, 901 ou 902 (árbitro),ângulo (graus, 0 de frente),altura,distância,descida do alvo,0,lente: segue o rosto do lutador.
					var fig: Dictionary = view._cast[st.girl] if int(c[0]) == 903 and view._cast.has(st.girl) else view._ref_fig if int(c[0]) >= 902 else view._figs[int(c[0]) - 900]
					var turn := deg_to_rad(c[1])
					goal = (fig.root.transform * (fig.body._world[Human3D.B_HEAD] as Transform3D).origin) - Vector3.UP * c[4]
					eye = goal + Vector3(fig.rig.dir * cos(turn), 0, sin(turn)) * c[3] + Vector3.UP * c[2]
				view._cam.look_at_from_position(eye, goal)
				view._hud.visible = false
		var p1 := float(st._act.get("p", -1.0)) if String(st._act.get("type", "")) in ptypes else 2.0
		var hit_peak := pending and bool(st._act.get("hit", false))
		for pk: float in peaks:
			if p0 >= 0.0 and p0 < pk and p1 >= pk:
				hit_peak = true
		if movie:
			if frame >= from and frame % 2 == 1:
				await process_frame
				saved += 1
				if measure:
					if saved == 30:
						tm = Time.get_ticks_usec()
					if saved > 30:
						draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
						primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
						for fighter: Rig2D in st.rigs:
							verts += fighter._mp.size()
					if saved == 210:
						print("BENCH 180 quadros ms=", (Time.get_ticks_usec()-tm) / 180000.0, " chamadas=", draws / 180.0, " primitivas=", primitives / 180.0, " vértices da dupla=", verts / 180.0)
		elif frames != "":
			if frame >= from and frame % maxi(1, every) == 0:
				await process_frame
				await process_frame
				var img := root.get_texture().get_image().get_region(Rect2i(0, 0, SW, SH))
				if img.save_png(frames.path_join("f%05d.png" % saved)) != OK:
					quit(1)
					return
				saved += 1
		elif contacts or not peaks.is_empty():
			if hit_peak:
				await process_frame
				await process_frame
				shots.append(root.get_texture().get_image().get_region(Rect2i(0, 0, SW, SH)))
		elif (frame in at) if not at.is_empty() else (frame >= from and frame % every == 0):
			await process_frame
			await process_frame
			shots.append(root.get_texture().get_image().get_region(Rect2i(0, 0, SW, SH)))
		frame += 1
	if frames != "":
		if movie:
			# Encerrar um recorte no meio da caminhada pode deixar o mixer tocando na saída.
			var audio := root.get_node("AudioManager")
			audio.set_process(false)
			for player in audio.get_children():
				if player is AudioStreamPlayer:
					player.stop()
			for tick in 4:
				await process_frame
		print("%d quadros em %s" % [saved, frames])
		quit()
		return
	var cw := int(SW * scale)
	var ch := int(SH * scale)
	var rows := int(ceil(float(shots.size()) / float(cols)))
	var sheet := Image.create(cols * (cw + 4) + 4, rows * (ch + 4) + 4, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#1A1B20"))
	for i in shots.size():
		var im: Image = shots[i]
		im.convert(Image.FORMAT_RGBA8)
		if scale != 1.0:
			im.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, cw, ch), Vector2i(4 + (i % cols) * (cw + 4), 4 + (i / cols) * (ch + 4)))
	sheet.save_png(out)
	print("ok ", out, " quadros=", shots.size(), " de ", frame)
	quit()
