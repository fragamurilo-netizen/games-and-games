"""Roteiro dos vídeos de lançamento (Cage Pulse, edição da loja). Um compasso = 1,875 s.
Quadros: (pasta, primeiro, último, velocidade); {f} vira h ou v, {l} vira pt ou en. "h"/"v" na cena trocam campos por formato."""
import os

REC = os.environ.get("REC", "/tmp/rec")
TMP = os.environ.get("TMPV", "/tmp/montagem")
L = "luta/"
SOCO, CHUTE, JOELHO, QUEDA = L + "golpe_forte_2.wav", L + "chute_cabeca_1.wav", L + "joelhada_2.wav", L + "queda_ko_1.wav"
GRITO, UUH, FUNDO, BATE = L + "torcida_explode.ogg", L + "torcida_uuuh_2.ogg", L + "torcida_viva.ogg", L + "bate.wav"
JAB, CORPO, DIRETO = L + "golpe_jab_2.wav", L + "chute_corpo_2.wav", L + "golpe_forte_4.wav"


def f(i):
    return i / 30.0


def tela(comp, quadros, texto, **k):
    return {"tipo": "tela", "comp": comp, "quadros": quadros, "texto": texto, **k}


def luta(comp, quadros, texto=None, **k):
    return {"tipo": "luta", "comp": comp, "quadros": quadros, "texto": texto, **k}


def anos(chave, seg, texto, comp, **k):
    """A mesma tela em quatro anos seguidos: 2027, 2028, 2029 e 2030."""
    return tela(comp, [("ui_anos_{l}/%s_%d" % (chave, a), 0, 0, 1 / seg) for a in (2027, 2028, 2029, 2030)], texto, pulo=True, **k)


PERTO = {"v": {"zoom": 1.12, "dy": -0.02}, "h": {"zoom": 1.12}}
KO = luta(1, [("A{f}", 2147, 2203)], None, treme=[9], som=[(f(9), CHUTE, 1.2), (f(28), QUEDA, .9), (f(9), GRITO, .55)], **PERTO)
TROCA = luta(.5, [("A{f}", 1594, 1622)], None, treme=[1], som=[(f(1), CHUTE, .9), (f(12), DIRETO, .7)], **PERTO)
ARMAS = luta(1, [("A{f}", 1594, 1621), ("C{f}", 774, 802)], None, treme=[1, 44], som=[(f(1), CHUTE, .9), (f(12), DIRETO, .7), (f(44), CHUTE, .9)])
FESTA = luta(.5, [("A{f}", 2215, 2243)], None, som=[(0, GRITO, .35)])
CHUTES = luta(.5, [("C{f}", 774, 802)], None, treme=[16], som=[(f(16), CHUTE, .9), (f(16), UUH, .4)], **PERTO)
FINALIZA = luta(1, [("C{f}", 1318, 1374)], None, som=[(f(40), BATE, .8)], **PERTO)
TOQUE = {"tipo": "tela", "comp": 2, "quadros": [("Tv_{l}", 10, 131, 1.08)], "inteiro": True, "som": [(f(12), CORPO, .8), (f(27), JAB, .7), (f(42), DIRETO, .8), (f(57), CORPO, .8), (f(72), JAB, .7), (f(87), DIRETO, .8)]}
ANEL = {"tipo": "luta", "comp": 2, "quadros": [("N{f}_{l}", 0, 400, .8)], "som": [(0, FUNDO, .3)], "soco": False, "v": {"tipo": "tela", "inteiro": True}, "h": {"lugar": "baixo"}}
LUTAR = [("ui_modos_{l}/luta_rapida" + i, 0, 0, 1 / 19) for i in ("", "_0", "_1")]
CARD = [("ui_car_{l}/card_vazio", 0, 15), ("ui_car_{l}/card_cheio", 0, 53, .85)]
MODS = [("ui_mods_{l}/mod_rank_antes", 0, 0, 1 / 26), ("ui_mods_{l}/mod_rank_depois", 0, 0, 1 / 34),
        ("ui_mods_{l}/mod_depois", 0, 0, 1 / 18), ("ui_mods_{l}/mod_depois_1", 0, 0, 1 / 18), ("ui_mods_{l}/mod_depois_2", 0, 0, 1 / 18)]
FIM = {"tipo": "fim", "comp": 2}


def modo(nome, comp=1, texto=None, **k):
    return tela(comp, [("ui_modos_{l}/" + nome, 0, 0)], texto or nome, **k)


VIDEOS = {
    "trailer": {"musica": "iiirDxmmmmbbbbbDDDDDDDDmmcccceee", "cenas": [
        {"tipo": "marca", "comp": 1},
        luta(1, [("A{f}", 84, 125, .74)], "cinturao", soco=False, som=[(0, FUNDO, .35)]),
        luta(1, [("A{f}", 270, 326)], "noite", soco=False),
        luta(1, [("A{f}", 1312, 1343, .56)], None, soco=False),
        KO,
        {"tipo": "logo", "comp": 1, "clarao": True},
        tela(1, [("ui_car_{l}/hub", 0, 36, .66)], "presidente"),
        tela(1.75, CARD, "card"),
        tela(1.25, [("ui_car_{l}/sede", 0, 47, .7)], "sede"),
        anos("rank_M66", 21, "anos", 1.5),
        anos("atleta_2051", 24.6, "sobe", 1.75),
        anos("atleta_1758", 24.6, "cai", 1.75),
        {**TOQUE, "texto": "jogue", "so": "v"},
        {**TOQUE, "texto": "jogue", "so": "h", "comp": 1, "quadros": [("Tv_{l}", 10, 70, 1.05)], "som": TOQUE["som"][:3]},
        {"tipo": "luta", "comp": 1, "so": "h", "quadros": [("Th_{l}", 70, 131, 1.05)], "soco": False, "som": [(t - f(57), n, g) for t, n, g in TOQUE["som"][3:]]},
        {**ANEL, "texto": "anel", "so": "v"},
        tela(1, [("Nv_{l}", 0, 44, .8)], "anel", so="h", som=[(0, FUNDO, .3)]),
        {**ANEL, "so": "h", "comp": 1, "quadros": [("Nh_{l}", 40, 400, .85)]},
        tela(1, LUTAR, "luta_rapida"),
        modo("copa", .5), modo("noite", .5, "noite_modo"), modo("arcade", .5), modo("boxe", .5),
        modo("nova_carreira", 1, "carreira"),
        tela(2, MODS, "mods"),
        luta(.5, [("A{f}", 1840, 1868)], None, treme=[8, 20], som=[(f(8), SOCO, .9), (f(20), DIRETO, .9)], **PERTO),
        CHUTES,
        TROCA, FINALIZA,
        luta(1, [("K{f}", 2396, 2450)], None, treme=[32], som=[(f(32), CHUTE, 1.1), (f(32), GRITO, .5)]),
        FESTA,
        luta(1, [("A{f}", 3797, 3836, .7)], "era", soco=False, ouro=True, lugar="alto", som=[(0, L + "aplauso.ogg", .4)]),
        FIM]},
    "short1": {"musica": "iDmmmmbbbcee", "cenas": [
        luta(1, [("A{f}", 270, 326)], "s1_gancho", soco=False, lugar="baixo"),
        tela(1, [("ui_car_{l}/hub", 0, 36, .66)], "presidente", clarao=True),
        tela(1.5, CARD, "card"),
        tela(1, [("ui_car_{l}/sede", 0, 47, .8)], "sede"),
        anos("rank_M66", 21, "anos", 1.5),
        anos("atleta_2051", 28, "sobe2", 2),
        anos("atleta_1758", 14, "cai", 1),
        KO,
        FIM]},
    "short2": {"musica": "DmmcDDDDcbee", "cenas": [
        {**KO, "texto": "s2_gancho", "lugar": "alto"},
        {**TOQUE, "texto": "jogue"},
        {**ARMAS, "texto": "armas"},
        {**ANEL, "comp": 2.5, "texto": "anel"},
        {**FINALIZA, "comp": 1.25, "texto": "bate"},
        luta(1.25, [("K{f}", 2390, 2450, .85)], "replay", treme=[45], som=[(f(45), CHUTE, 1.0), (f(45), GRITO, .5)]),
        luta(1, [("A{f}", 3797, 3836, .7)], "leve", soco=False, ouro=True, lugar="alto", som=[(0, L + "aplauso.ogg", .4)]),
        FIM]},
    "short3": {"musica": "DDDDDDmmbbee", "cenas": [
        {**KO, "texto": "s3_gancho", "lugar": "alto"},
        tela(1, LUTAR, "luta_rapida"),
        modo("copa", .5), luta(.5, [("A{f}", 3797, 3825)], None, som=[(0, L + "aplauso.ogg", .4)]),
        modo("noite", .5, "noite_modo"), luta(.5, [("A{f}", 90, 118)], None, soco=False),
        modo("arcade", .5), luta(.5, [("A{f}", 1840, 1868)], None, treme=[8, 20], som=[(f(8), SOCO, .9), (f(20), DIRETO, .9)], **PERTO),
        modo("boxe", .75),
        modo("nova_carreira", 1.25, "carreira"),
        anos("rank_M66", 14, "president2", 1),
        tela(2, MODS, "mods"),
        FIM]},
}

TEXTOS = {
    "pt": {"estudio": "GAME OVERDRIVE STUDIOS", "apresenta": "apresenta",
           "fim1": "EM BREVE PARA ANDROID", "fim2": "GRÁTIS PARA COMEÇAR",
           "rodape": "Imagens do jogo · © Game Overdrive Studios",
           "textos": {
               "cinturao": ("", ["Todo lutador", "quer o cinturão"]),
               "noite": ("", ["Só uma pessoa", "manda na noite"]),
               "presidente": ("Modo Carreira", ["Você é o", "presidente", "da liga"]),
               "card": ("Matchmaking", ["Case as lutas", "monte o card"]),
               "sede": ("Bilheteria", ["Escolha a arena", "e o ingresso"]),
               "anos": ("Mundo vivo", ["Anos de", "história"]),
               "sobe": ("Alana Peres · 2027 a 2030", ["Promessas", "sobem"]),
               "sobe2": ("De #13 a #1 em três anos", ["Promessas", "viram estrelas"]),
               "cai": ("2027 a 2030", ["Os grandes", "também caem"]),
               "jogue": ("Lute você mesmo", ["Controles no estilo", "dos clássicos do MMA"]),
               "anel": ("Luta de chão", ["Dispute a", "finalização"]),
               "luta_rapida": ("Modo", ["Luta rápida"]), "copa": ("Modo", ["Competição"]), "noite_modo": ("Modo", ["Noite"]),
               "arcade": ("Modo", ["Arcade"]), "boxe": ("Modo", ["Boxe"]),
               "carreira": ("Carreira", ["Empresário,", "atleta ou", "presidente"]),
               "president2": ("Carreira", ["Comande a liga", "por anos"]),
               "mods": ("Mods", ["O mundo do", "seu jeito"], "Troque nomes, fotos e ligas"),
               "era": ("", ["Construa", "a sua era"]),
               "s1_gancho": ("", ["E se a liga", "fosse sua?"]),
               "s2_gancho": ("", ["Isso roda", "no celular"]),
               "s3_gancho": ("Cage Pulse", ["1 jogo", "8 jeitos de jogar"]),
               "armas": ("", ["Soco, chute,", "joelho e cotovelo"]),
               "bate": ("", ["Até o rival", "desistir"]),
               "replay": ("", ["Reveja cada", "nocaute"]),
               "leve": ("", ["E leve o", "cinturão"]),
           }},
    "en": {"estudio": "GAME OVERDRIVE STUDIOS", "apresenta": "presents",
           "fim1": "COMING SOON ON ANDROID", "fim2": "FREE TO START",
           "rodape": "Actual game footage · © Game Overdrive Studios",
           "textos": {
               "cinturao": ("", ["Every fighter", "wants the belt"]),
               "noite": ("", ["One person", "runs the night"]),
               "presidente": ("Career mode", ["You are the", "president", "of the league"]),
               "card": ("Matchmaking", ["Make the fights", "build the card"]),
               "sede": ("Box office", ["Pick the arena", "set the price"]),
               "anos": ("Living world", ["Years of", "history"]),
               "sobe": ("Alana Peres · 2027 to 2030", ["Prospects", "rise"]),
               "sobe2": ("From #13 to #1 in three years", ["Prospects", "become stars"]),
               "cai": ("2027 to 2030", ["Even the great", "ones fall"]),
               "jogue": ("Fight it yourself", ["Controls inspired by", "the MMA classics"]),
               "anel": ("Ground game", ["Battle for the", "submission"]),
               "luta_rapida": ("Mode", ["Quick fight"]), "copa": ("Mode", ["Competition"]), "noite_modo": ("Mode", ["Fight night"]),
               "arcade": ("Mode", ["Arcade"]), "boxe": ("Mode", ["Boxing"]),
               "carreira": ("Career", ["Manager,", "fighter or", "president"]),
               "president2": ("Career", ["Run the league", "for years"]),
               "mods": ("Mods", ["Your world,", "your way"], "Change names, photos and leagues"),
               "era": ("", ["Build", "your era"]),
               "s1_gancho": ("", ["What if you", "ran the league?"]),
               "s2_gancho": ("", ["This runs", "on your phone"]),
               "s3_gancho": ("Cage Pulse", ["1 game", "8 ways to play"]),
               "armas": ("", ["Punches, kicks,", "knees and elbows"]),
               "bate": ("", ["Until they", "give up"]),
               "replay": ("", ["Relive every", "knockout"]),
               "leve": ("", ["And take", "the belt"]),
           }},
}
