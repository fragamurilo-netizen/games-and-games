#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Perfis do Mundo real (1.78): rosto, corpo, jeito de lutar, personalidade e história de cada
lutador real, e os nomes novos do catálogo ampliado. Junta tudo em data/world/mundo_real.json.

Uso: python3 tools/mundo_real_perfis.py   (de dentro de noite-de-luta/)
Depois disso o JSON é a fonte: dá para editar à mão ou pelas Opções do jogo (importar).

Campos que entram em cada lutador (todos opcionais; ver RealWorld._profile):
- etnia, cultura: o rosto (etnias de nations.json) e a terra (cabelo, barba, marcas e tatuagens).
- visual: cabelo, cor_cabelo, barba (nomes de FaceGen), pele (0 clara a 11 escura), olhos,
  tatuagens (0 a 3), musculo, gordura (0 a 1), orelha (couve-flor), nariz (quebrado).
- perfil: pontos fortes e fracos ("queda++ por_cima+ por_baixo-"), sobre o nível do lugar.
- tracos: os dois traços de personalidade (Persona.TRAITS).
- altura, envergadura (cm), canhoto, cidade, bio (frases da história de vida).
Cartéis, medidas e anos aproximados, de memória e de fontes públicas; versão pessoal.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
P = os.path.join(ROOT, "data", "world", "mundo_real.json")

FACE = open(os.path.join(ROOT, "scripts", "generation", "face_gen.gd"), encoding="utf-8").read()


def _names(const):
    m = re.search(r"const %s: Array\[String\] = \[(.*?)\n\]" % const, FACE, re.S)
    return re.findall(r'"([^"]+)"', m.group(1))


HAIRS = set(_names("HAIR_STYLES"))
SHAPES = {"formato": set(_names("FACE_SHAPES")), "olhos": set(_names("EYE_SHAPES")), "nariz": set(_names("NOSE_TYPES")),
          "boca": set(_names("MOUTH_TYPES")), "sobrancelha": set(_names("BROW_TYPES")), "queixo": set(_names("CHIN_TYPES")),
          "expressao": set(_names("EXPRESSIONS"))}
FX_KEYS = {"fw", "fh", "cheek_w", "jaw", "jaw_v", "chin_sq", "forehead", "fat", "cheekbone", "chin_len", "nose_w", "nose_len",
           "bridge_w", "nose_tip", "lip_u", "lip_l", "mouth_w", "eye_h", "eye_w", "deep", "hooded", "eye_dx", "brow_arch"}
BEARDS = set(_names("BEARDS"))
HCOL = set(_names("HAIR_COLOR_NAMES"))
TRAITS = set(re.findall(r'^\t"([a-z_]+)": \{', open(os.path.join(ROOT, "scripts", "systems", "persona.gd"), encoding="utf-8").read(), re.M))
ATTRS = ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa", "queda", "def_queda", "por_cima", "por_baixo",
         "finalizacao", "def_finalizacao", "forca", "velocidade", "cardio", "queixo", "coracao", "qi"]
EYES = {"castanho-escuro", "castanho", "mel", "verde", "azul", "cinza", "preto", "azul-claro"}

PERF = {}
NOVOS = {}
MOVE = {}  # nome → nova categoria (e posição)


def F(nome, et, cu, pele, cab, barba="", olhos="castanho", tat=0, perfil="", tr=None, bio=None, **kw):
    assert nome not in PERF, nome
    assert cab in HAIRS, "%s: cabelo %s" % (nome, cab)
    assert barba == "" or barba in BEARDS, "%s: barba %s" % (nome, barba)
    assert olhos in EYES, nome
    for tok in perfil.split():
        assert tok.rstrip("+-") in ATTRS, "%s: %s" % (nome, tok)
    v = {"cabelo": cab, "pele": pele, "olhos": olhos, "tatuagens": tat}
    if barba:
        v["barba"] = barba
    for a, b in (("cor", "cor_cabelo"), ("ms", "musculo"), ("bf", "gordura"), ("orelha", "orelha"), ("nariz", "nariz"), ("trap", "trapezio")):
        if a in kw:
            v[b] = kw.pop(a)
    v.setdefault("grisalho", kw.pop("grisalho", 0.0))
    if "cor_cabelo" not in v and not any(x in cab for x in ("tingido", "descolorid", "Descolorid", "Nevou")):
        # Sem cor na ficha: a natural da origem (nada de grisalho nem loiro sorteado).
        v["cor_cabelo"] = "Castanho-escuro" if et in ("nor", "eur", "slv", "bal", "cel", "med") else "Preto"
    assert v.get("cor_cabelo", "Preto") in HCOL, nome
    p = {"etnia": et, "cultura": cu, "visual": v}
    if perfil:
        p["perfil"] = perfil
    if tr:
        assert tr[0] in TRAITS and tr[1] in TRAITS, "%s: %s" % (nome, tr)
        p["tracos"] = list(tr)
    if bio:
        p["bio"] = list(bio)
    for k in ("altura", "envergadura", "canhoto", "cidade"):
        if k in kw:
            p[k] = kw.pop(k)
    assert not kw, "%s: %s" % (nome, kw)
    PERF[nome] = p


ROSTO = {}


def R(nome, formato, olhos, nariz, boca, sobrancelha, expressao, queixo=None, **aj):
    """Os traços do rosto de verdade (nomes do FaceGen) e o ajuste fino ({traço: fator})."""
    ro = {"formato": formato, "olhos": olhos, "nariz": nariz, "boca": boca, "sobrancelha": sobrancelha, "expressao": expressao}
    if queixo:
        ro["queixo"] = queixo
    for k, v in ro.items():
        assert v in SHAPES[k], "%s: %s %s" % (nome, k, v)
    for k in aj:
        assert k in FX_KEYS, "%s: ajuste %s" % (nome, k)
    if aj:
        ro["ajuste"] = aj
    ROSTO[nome] = ro


def N(div, nome, sobrenome, apelido, pais, nasc, cartel, estilo, academia=""):
    NOVOS.setdefault(div, []).append({"nome": nome, "sobrenome": sobrenome, "apelido": apelido, "pais": pais,
                                      "nascimento": nasc, "cartel": cartel, "estilo": estilo, "academia": academia})


CAU = "Cheia do Cáucaso sem bigode"

# =============================================================================================
# Pesados
# =============================================================================================
F("Ciryl Gane", "afr", "fr", 8, "Máquina 2", "Por fazer", "castanho-escuro", 0,
  "movimentacao++ chutes+ velocidade+ cardio+ queda- por_cima-", ("humilde", "frio"),
  ["Jogava basquete e trabalhava numa loja de móveis antes de descobrir o muay thai aos 20 e poucos anos.",
   "Chegou ao UFC com sete lutas e virou o pesado que se move como um meio-médio.",
   "Perdeu para Ngannou e para Jon Jones, virou interino na Casa Branca em 2026 e herdou o cinturão linear."],
  altura=193, envergadura=206, ms=0.55, bf=0.12)
F("Tom Aspinall", "nor", "en", 1, "Máquina 2", "Barba de três dias", "azul", 0,
  "velocidade++ maos+ potencia+ por_cima+ finalizacao+", ("humilde", "matador"),
  ["Filho de um faixa-preta de jiu-jítsu de Atherton, cresceu entre o boxe, o judô e o tatame do pai.",
   "Nocauteou quase todo mundo em menos de um round e virou campeão interino em 2023.",
   "Ficou com o cinturão linear quando Jon Jones se aposentou, mas lesões nos olhos o afastaram em 2026."],
  altura=196, envergadura=198, ms=0.5, bf=0.2)
F("Alex Pereira", "mix", "br", 4, "Raspado", "Bigode", "castanho-escuro", 3,
  "potencia++ chutes+ maos+ clinch+ queda- por_baixo-", ("frio", "matador"),
  ["Indígena pataxó de São Bernardo do Campo, largou o álcool no kickboxing aos 21 anos.",
   "Duas vezes campeão do Glory, venceu Israel Adesanya no kickboxing e de novo no UFC.",
   "Campeão dos médios e dos meio-pesados, subiu aos pesados em 2026."],
  altura=193, envergadura=200, ms=0.6, cidade="São Bernardo do Campo")
F("Alexander Volkov", "slv", "ru", 1, "Militar", "Por fazer", "azul", 0, "maos+ chutes+ movimentacao+ queda-", ("humilde", "estrategista"),
  ["Campeão do M-1 e do Bellator antes do UFC, o Drago tem 2,01 m e luta como um meio-pesado."], altura=201, envergadura=203, bf=0.15)
F("Sergei Pavlovich", "slv", "ru", 1, "Máquina 2", "Por fazer", "azul", 0, "potencia++ maos+ forca+ cardio-", ("frio", "matador"),
  altura=191, envergadura=200, bf=0.22)
F("Josh Hokit", "nor", "us", 2, "Curto", "Cheia", "castanho", 2, "queda+ forca+ potencia+ defesa-", ("falastrao", "showman"),
  ["Lutou wrestling universitário e jogou futebol americano antes de ir para o MMA."], bf=0.22)
F("Curtis Blaydes", "afr", "afam", 8, "Raspado", "Cheia aparada", "castanho-escuro", 0, "queda++ por_cima+ forca+ queixo-", ("estrategista", "humilde"),
  altura=193, envergadura=203, bf=0.2, orelha=True)
F("Waldo Cortes-Acosta", "mix", "latam", 6, "Máquina 2", "Curta", "castanho-escuro", 1, "potencia+ maos+ cardio+", ("guerreiro", "humilde"),
  ["Dominicano, jogava beisebol até descobrir o MMA em Nova York."])
F("Rizvan Kuniev", "cau", "dag", 2, "Máquina 2", CAU, "castanho-escuro", 0, "queda+ por_cima+ forca+", ("disciplinado", "frio"), orelha=True)
F("Vitor Petrino", "mix", "br", 5, "Máquina 2", "Curta", "castanho-escuro", 1, "forca+ queda+ potencia+")
F("Serghei Spivac", "slv", "ro", 1, "Raspado", "Cheia", "castanho", 0, "queda+ por_cima+ forca+ movimentacao-", ("humilde", "guerreiro"), bf=0.25)
F("Ante Delija", "bal", "hr", 1, "Raspado", "Barba de três dias", "azul", 1, "potencia+ maos+ queda-", ("guerreiro", "humilde"))
F("Valter Walker", "mix", "br", 5, "Máquina 2", "Por fazer", "castanho", 1, "finalizacao++ por_baixo+ maos-", ("humilde", "obcecado"),
  ["Irmão mais novo de Johnny Walker, ficou famoso por finalizar com chave de calcanhar."])
F("Tyrell Fortune", "afr", "afam", 9, "Raspado", "Curta", "castanho-escuro", 0, "queda+ forca+ por_cima+", orelha=True)
F("Derrick Lewis", "afr", "afam", 9, "Careca", "Cheia", "castanho-escuro", 1, "potencia++ queixo+ cardio- queda- defesa-", ("showman", "festeiro"),
  ["The Black Beast, de Houston, tem o recorde de nocautes da história do UFC e as entrevistas mais engraçadas."],
  altura=191, envergadura=201, bf=0.38)
F("Mario Pinto", "eur", "pt", 2, "Curto", "Curta", "castanho", 1, "potencia+ maos+")
F("Aleksandar Rakić", "bal", "south_slav", 1, "Raspado", "Barba de três dias", "castanho", 2, "chutes+ maos+ potencia+", ("frio", "estrategista"),
  altura=196, envergadura=198)
MOVE["Aleksandar Rakić"] = ("M93", 5)

N("M120", "Jailton", "Almeida", "Malhadinho", "BRA", 1991, "21-4", "bjj", "")
N("M120", "Shamil", "Gaziev", "", "BHR", 1990, "14-2", "wrestling", "")
N("M120", "Marcin", "Tybura", "Timba", "POL", 1985, "26-10", "mma", "")
N("M120", "Jairzinho", "Rozenstruik", "Bigi Boy", "SUR", 1988, "14-7", "kickboxing", "")
N("M120", "Tai", "Tuivasa", "Bam Bam", "AUS", 1993, "15-9", "boxe", "")
N("M120", "Marcos Rogério", "de Lima", "Pezão", "BRA", 1985, "22-9-1", "mma", "")
N("M120", "Martin", "Buday", "Badys", "SVK", 1991, "15-2", "mma", "")
N("M120", "Mick", "Parkin", "", "ENG", 1996, "10-1", "wrestling", "")
F("Jailton Almeida", "mix", "br", 5, "Máquina 2", "Curta", "castanho-escuro", 1, "queda++ por_cima++ finalizacao+ maos-", ("disciplinado", "obcecado"),
  ["Baiano de Salvador, chegou ao UFC pela Contender Series e venceu as primeiras lutas sem levar quase nenhum golpe."])
F("Shamil Gaziev", "cau", "dag", 2, "Máquina 2", CAU, "castanho-escuro", 0, "queda+ forca+ por_cima+", ("disciplinado", "frio"), orelha=True)
F("Marcin Tybura", "slv", "pl", 1, "Raspado", "Curta", "azul", 0, "queda+ cardio+ queixo+", ("humilde", "guerreiro"))
F("Jairzinho Rozenstruik", "afr", "sur", 9, "Careca", "Cavanhaque", "castanho-escuro", 1, "potencia++ maos+ queda- def_queda-", ("frio", "matador"))
F("Tai Tuivasa", "pac", "pac", 5, "Moicano", "Cheia", "castanho-escuro", 3, "potencia+ queixo+ cardio- queda-", ("festeiro", "showman"),
  ["Australiano de origem samoana, ficou famoso por beber cerveja no sapato depois de cada vitória."], bf=0.45)
F("Marcos Rogério de Lima", "mix", "br", 4, "Careca", "Cavanhaque", "castanho-escuro", 2, "potencia+ forca+ cardio-", ("festeiro", "guerreiro"), bf=0.35)
F("Martin Buday", "slv", "sk", 1, "Raspado", "Cheia", "castanho", 1, "maos+ cardio+", ("humilde", "guerreiro"), bf=0.3)
F("Mick Parkin", "nor", "en", 1, "Curto", "Curta", "azul", 0, "queda+ por_cima+", ("disciplinado", "humilde"))

# =============================================================================================
# Meio-pesados
# =============================================================================================
F("Carlos Ulberg", "pac", "pac", 5, "Moicano", "Curta", "castanho-escuro", 2, "potencia++ maos+ velocidade+", ("frio", "disciplinado"),
  ["Neozelandês de família samoana, foi modelo e kickboxer antes de seguir Israel Adesanya na City Kickboxing.",
   "Substituiu Khalil Rountree e nocauteou Jiří Procházka pelo cinturão vago em abril de 2026."], altura=193, envergadura=196)
F("Magomed Ankalaev", "cau", "dag", 2, "Máquina 2", CAU, "castanho-escuro", 0, "queda+ def_queda++ maos+ chutes+ defesa+", ("frio", "cauteloso"),
  ["Daguestanês de Makhachkala, perdeu só para um golpe no último segundo em 2018 e passou anos invicto.",
   "Tirou o cinturão de Alex Pereira em março de 2025 e o perdeu na revanche em outubro."], altura=191, envergadura=191, orelha=True)
F("Jiří Procházka", "slv", "cz", 0, "Coque", "Bigode e cavanhaque", "azul", 2, "potencia+ chutes+ coracao++ defesa- movimentacao+", ("guerreiro", "obcecado"),
  ["Samurai de Brno que estuda o Bushido, luta de guarda baixa e foi campeão do Rizin antes do UFC.",
   "Finalizou Glover Teixeira a 28 segundos do fim na luta do ano de 2022."], altura=191, envergadura=203, cor="Castanho-claro")
F("Khalil Rountree Jr.", "afr", "afam", 8, "Locs médios", "Cheia aparada", "castanho-escuro", 2, "chutes++ potencia+ queda- def_queda-", ("guerreiro", "humilde"),
  ["Treinou muay thai na Tailândia e se reinventou depois dos 30, chegando a disputar o cinturão em 2024."])
F("Navajo Stirling", "pac", "pac", 6, "Curto", "Curta", "castanho-escuro", 2, "potencia+ movimentacao+")
F("Paulo Costa", "mix", "br", 4, "Raspado", "Cheia", "castanho", 2, "forca++ potencia+ maos+ cardio-", ("falastrao", "encrenqueiro"),
  ["O Borrachinha de Belo Horizonte ficou famoso pelos músculos e pelas provocações nas redes."], ms=0.95, cidade="Belo Horizonte")
F("Jamahal Hill", "afr", "afam", 8, "Tranças nagô", "Cheia", "castanho-escuro", 2, "maos+ potencia+ queda-", ("falastrao", "showman"),
  canhoto=True)
F("Azamat Murzakanov", "cau", "chech", 2, "Máquina 2", "Cheia aparada", "castanho", 0, "potencia+ maos+ forca+", ("frio", "disciplinado"))
F("Jan Błachowicz", "slv", "pl", 1, "Raspado", "Cheia", "azul", 1, "chutes+ maos+ queixo+ velocidade-", ("humilde", "lider"),
  ["O Lenda de Cieszyn chama a própria direita de Polish Power e foi campeão dos meio-pesados em 2020."])
F("Dominick Reyes", "lat", "us", 3, "Curto", "Curta", "castanho", 1, "chutes+ maos+", ("humilde", "nervoso"), canhoto=True)
F("Bogdan Guskov", "cas", "uz", 2, "Máquina 2", "Barba de três dias", "castanho-escuro", 0, "potencia+ maos+")
F("Robert Whittaker", "pac", "en", 4, "Curto", "Curta", "castanho", 1, "movimentacao+ velocidade+ maos+ def_queda+", ("humilde", "guerreiro"),
  ["Neozelandês de mãe samoana criado em Sydney, ganhou o cinturão dos médios contra Yoel Romero em 2017."])
MOVE["Robert Whittaker"] = ("M84", 9)
F("Johnny Walker", "afr", "br", 8, "Moicano", "Bigode e cavanhaque", "castanho-escuro", 2, "potencia+ chutes+ defesa- queixo-", ("showman", "festeiro"))
F("Alonzo Menifield", "afr", "afam", 9, "Raspado", "Cheia aparada", "castanho-escuro", 1, "potencia+ forca+ cardio-")
F("Nikita Krylov", "slv", "ua", 1, "Raspado", "Cheia", "azul", 2, "chutes+ finalizacao+ queda+", ("guerreiro", "humilde"))

N("M93", "Volkan", "Oezdemir", "No Time", "SUI", 1989, "20-8", "kickboxing", "")
N("M93", "Oumar", "Sy", "", "FRA", 1995, "12-1", "mma", "MMA Factory")
N("M93", "Mingyang", "Zhang", "Mountain Tiger", "CHN", 1998, "19-7", "sanda", "")
N("M93", "Modestas", "Bukauskas", "The Baltic Gladiator", "LTU", 1994, "18-6", "kickboxing", "")
N("M93", "Ryan", "Spann", "Superman", "USA", 1991, "22-11", "bjj", "")
N("M93", "Dustin", "Jacoby", "The Hanyak", "USA", 1988, "20-8-1", "kickboxing", "")
N("M93", "Ion", "Cuțelaba", "The Hulk", "MDA", 1993, "18-11-1", "mma", "")
F("Volkan Oezdemir", "eur", "fr", 3, "Raspado", "Cheia", "castanho", 1, "potencia+ maos+", ("guerreiro", "frio"))
F("Oumar Sy", "afr", "waf_fr", 9, "Raspado", "Curta", "castanho-escuro", 0, "queda+ forca+ por_cima+", ("disciplinado", "humilde"))
F("Mingyang Zhang", "eas", "cn", 1, "Curto", "", "castanho-escuro", 0, "potencia+ maos+", ("humilde", "matador"))
F("Modestas Bukauskas", "bal", "west_slav", 1, "Curto", "Barba de três dias", "azul", 1, "chutes+ maos+")
F("Ryan Spann", "afr", "afam", 8, "Raspado", "Cheia aparada", "castanho-escuro", 1, "finalizacao+ forca+ cardio-")
F("Dustin Jacoby", "nor", "us", 1, "Curto", "Cheia", "azul", 1, "maos+ chutes+")
F("Ion Cuțelaba", "slv", "ro", 1, "Raspado", "Cheia", "castanho", 2, "forca+ potencia+ cardio-", ("encrenqueiro", "guerreiro"))

# =============================================================================================
# Médios
# =============================================================================================
F("Sean Strickland", "nor", "us", 1, "Máquina 2", "Por fazer", "azul", 2, "maos+ defesa++ cardio+ movimentacao+ potencia-", ("falastrao", "encrenqueiro"),
  ["Teve uma infância dura na Califórnia e encontrou no MMA o lugar para a raiva. Fala o que pensa, sempre.",
   "Ganhou o cinturão de Israel Adesanya em 2023 e o recuperou contra Khamzat Chimaev em maio de 2026."],
  altura=185, envergadura=193)
F("Khamzat Chimaev", "cau", "chech", 2, "Máquina 2", CAU, "castanho", 0, "queda++ por_cima++ forca++ finalizacao+ cardio-", ("matador", "falastrao"),
  ["Checheno criado na Suécia, chegou ao UFC em 2020 e venceu duas lutas em dez dias.",
   "Dominou Dricus du Plessis por cinco rounds pelo cinturão em 2025 e o perdeu para Sean Strickland em 2026."],
  altura=188, envergadura=191, orelha=True, ms=0.85)
F("Dricus du Plessis", "eur", "rsa", 1, "Curto", "Barba de três dias", "castanho", 1, "cardio++ coracao+ forca+ defesa-", ("guerreiro", "falastrao"),
  ["O primeiro sul-africano campeão do UFC, de Pretória, ganhou o cinturão de Strickland em 2024."], altura=185, envergadura=193)
F("Nassourdine Imavov", "cau", "dag", 2, "Máquina 2", "Cheia aparada", "castanho", 0, "maos+ movimentacao+ def_queda+", ("frio", "disciplinado"))
F("Brendan Allen", "nor", "us", 1, "Curto", "Cheia", "azul", 1, "finalizacao++ por_baixo+", ("humilde", "guerreiro"))
F("Caio Borralho", "mix", "br", 4, "Curto", "Curta", "castanho-escuro", 1, "def_queda+ finalizacao+ qi+", ("estrategista", "disciplinado"),
  ["O líder do Fighting Nerds, de São Paulo, entra no octógono de óculos e jaleco."])
F("Joe Pyfer", "nor", "us", 1, "Curto", "Curta", "castanho", 2, "potencia+ forca+", ("falastrao", "guerreiro"))
F("Gregory Rodrigues", "mix", "br", 5, "Raspado", "Curta", "castanho-escuro", 2, "potencia+ forca+ por_baixo+")
F("Anthony Hernandez", "lat", "us", 3, "Curto", "Bigode", "castanho", 2, "cardio++ queda+ finalizacao+", ("guerreiro", "obcecado"))
F("Israel Adesanya", "afr", "ng", 6, "Tranças nagô", "Rala", "castanho-escuro", 2, "movimentacao++ maos+ chutes+ defesa+ queda- por_baixo-",
  ("showman", "falastrao"),
  ["Nasceu em Lagos e cresceu na Nova Zelândia, onde fez dança e kickboxing antes do MMA.",
   "Campeão dos médios de 2019 a 2022 e de novo em 2023, depois de nocautear Alex Pereira."], altura=193, envergadura=203, ms=0.35, bf=0.06)
F("Christian Leroy Duncan", "afr", "en", 8, "Locs curtos", "Curta", "castanho-escuro", 1, "chutes+ velocidade+")
F("Jared Cannonier", "afr", "afam", 8, "Raspado", "Cheia", "castanho-escuro", 2, "potencia+ maos+ queixo+")
F("Abusupiyan Magomedov", "cau", "dag", 2, "Máquina 2", CAU, "castanho", 0, "potencia+ chutes+")
F("Ikram Aliskerov", "cau", "dag", 2, "Máquina 2", CAU, "castanho", 0, "queda+ potencia+ forca+", orelha=True)
F("Bo Nickal", "nor", "us", 1, "Curto", "", "azul", 0, "queda++ por_cima+ finalizacao+ defesa-", ("falastrao", "disciplinado"),
  ["Três vezes campeão universitário pela Penn State, chegou ao UFC como o grande prospecto do wrestling."], orelha=True)
F("Sharabutdin Magomedov", "cau", "dag", 2, "Máquina 2", "Cheia aparada", "castanho", 0, "chutes++ potencia+ velocidade+", ("showman", "matador"),
  ["O Shara Bullet perdeu um olho de vidro no meio da carreira e continua chutando de todo jeito."])

N("M84", "Reinier", "de Ridder", "The Dutch Knight", "NED", 1990, "21-2", "bjj", "")
N("M84", "Roman", "Dolidze", "", "GEO", 1988, "15-4", "mma", "")
N("M84", "Marvin", "Vettori", "The Italian Dream", "ITA", 1993, "19-7-1", "mma", "Kings MMA")
N("M84", "Roman", "Kopylov", "", "RUS", 1991, "14-4", "kickboxing", "")
N("M84", "Michel", "Pereira", "Demolidor", "BRA", 1993, "32-12", "mma", "")
N("M84", "Kelvin", "Gastelum", "", "USA", 1991, "19-10", "boxe", "Kings MMA")
F("Reinier de Ridder", "nor", "nl", 0, "Curto", "Cheia", "azul", 0, "finalizacao++ queda+ por_cima+ maos-", ("estrategista", "frio"),
  ["Campeão de duas categorias no ONE, chegou ao UFC aos 34 anos e venceu Bo Nickal em 2025."])
F("Roman Dolidze", "cau", "ge", 1, "Raspado", "Cheia", "castanho", 0, "queda+ forca+ por_cima+")
F("Marvin Vettori", "eur", "it", 2, "Curto", "Cheia", "castanho", 2, "coracao++ queixo+ cardio+", ("guerreiro", "falastrao"))
F("Roman Kopylov", "slv", "ru", 1, "Raspado", "Por fazer", "azul", 0, "potencia+ maos+")
F("Michel Pereira", "mix", "br", 4, "Moicano", "Cavanhaque", "castanho-escuro", 2, "velocidade++ chutes+ potencia+", ("showman", "guerreiro"),
  ["O Demolidor ficou famoso pelos saltos mortais e pelos golpes de capoeira dentro do octógono."])
F("Kelvin Gastelum", "lat", "mx", 4, "Curto", "Curta", "castanho-escuro", 2, "maos+ queixo+ cardio-", canhoto=True)

# =============================================================================================
# Meio-médios
# =============================================================================================
F("Islam Makhachev", "cau", "dag", 2, "Máquina 2", CAU, "castanho", 0,
  "queda++ por_cima++ finalizacao++ def_queda+ cardio+ maos+", ("disciplinado", "humilde"),
  ["Cresceu em Makhachkala treinando com Khabib Nurmagomedov sob o pai dele, Abdulmanap.",
   "Campeão dos leves de 2022 a 2025, subiu aos meio-médios e tirou o cinturão de Jack Della Maddalena."],
  altura=178, envergadura=179, canhoto=True, orelha=True, cidade="Makhachkala")
F("Carlos Prates", "mix", "br", 4, "Máquina 2", "Bigode", "castanho-escuro", 2, "potencia++ chutes+ maos+ queda-", ("frio", "matador"),
  ["O Nightmare de São Paulo, ex-kickboxer, fuma no vestiário e nocauteia na luta."])
F("Ian Machado Garry", "cel", "ie", 0, "Curto texturizado", "Barba de três dias", "azul", 0, "movimentacao+ chutes+ velocidade+", ("falastrao", "showman"),
  ["O Futuro de Dublin, invicto por anos, disputou o cinturão contra Makhachev em agosto de 2026."], altura=191)
F("Michael Morales", "lat", "ec", 4, "Curto", "Curta", "castanho-escuro", 0, "potencia+ maos+ velocidade+", ("humilde", "matador"))
F("Jack Della Maddalena", "eur", "en", 2, "Curto", "Curta", "castanho", 2, "maos++ potencia+ cardio+", ("humilde", "guerreiro"),
  ["Australiano de Perth de família italiana, tirou o cinturão de Belal Muhammad em 2025 e o perdeu para Makhachev."], cidade="Perth")
F("Gabriel Bonfim", "mix", "br", 4, "Curto", "Curta", "castanho-escuro", 1, "finalizacao+ potencia+")
F("Sean Brady", "nor", "us", 1, "Curto", "Cheia aparada", "castanho", 1, "queda+ por_cima+ finalizacao+ def_queda+", ("disciplinado", "frio"))
F("Belal Muhammad", "arb", "arab", 3, "Curto", "Cheia", "castanho-escuro", 0, "cardio++ queda+ defesa+ potencia-", ("humilde", "disciplinado"),
  ["Filho de palestinos criado em Chicago, foi campeão dos meio-médios de 2024 a 2025."])
F("Leon Edwards", "afr", "jm", 7, "Raspado", "Curta", "castanho-escuro", 2, "chutes+ maos+ def_queda+ defesa+", ("frio", "estrategista"),
  ["Nasceu na Jamaica e cresceu em Birmingham depois que o pai morreu, e entrou no MMA aos 17.",
   "Nocauteou Kamaru Usman com um chute alto no último minuto em 2022."], canhoto=True)
F("Kamaru Usman", "afr", "ng", 9, "Careca", "Cheia aparada", "castanho-escuro", 0, "queda+ forca+ cardio+ maos+", ("lider", "disciplinado"),
  ["O Pesadelo Nigeriano chegou aos Estados Unidos aos 8 anos e foi campeão dos meio-médios de 2019 a 2022."])
F("Joaquin Buckley", "afr", "afam", 9, "Dreads", "Cheia aparada", "castanho-escuro", 2, "potencia++ chutes+", ("showman", "guerreiro"))
F("Yaroslav Amosov", "slv", "ua", 1, "Raspado", "Por fazer", "azul", 0, "queda+ por_cima+ cardio+", ("disciplinado", "humilde"),
  ["Campeão invicto do Bellator, deixou o MMA em 2022 para defender a Ucrânia na guerra e voltou depois."])
F("Uroš Medić", "bal", "south_slav", 1, "Raspado", "Barba de três dias", "castanho", 1, "potencia+ maos+")
F("Mike Malott", "nor", "en", 1, "Curto", "Curta", "castanho", 1, "finalizacao+ maos+")
F("Daniel Rodriguez", "lat", "us", 3, "Curto", "Cavanhaque", "castanho", 3, "maos+ queixo+", canhoto=True)
F("Neil Magny", "afr", "afam", 7, "Raspado", "Curta", "castanho-escuro", 0, "cardio++ queixo+", ("humilde", "disciplinado"))

N("M77", "Shavkat", "Rakhmonov", "Nomad", "KAZ", 1994, "19-0", "mma", "")
N("M77", "Gilbert", "Burns", "Durinho", "BRA", 1986, "22-9", "bjj", "")
N("M77", "Colby", "Covington", "Chaos", "USA", 1988, "17-5", "wrestling", "American Top Team")
N("M77", "Stephen", "Thompson", "Wonderboy", "USA", 1983, "17-8-1", "karate", "")
N("M77", "Geoff", "Neal", "Handz of Steel", "USA", 1990, "16-7", "boxe", "")
N("M77", "Vicente", "Luque", "The Silent Assassin", "BRA", 1991, "23-11-1", "mma", "Kill Cliff FC")
N("M77", "Kevin", "Holland", "Trailblazer", "USA", 1992, "28-14", "kickboxing", "")
F("Shavkat Rakhmonov", "cas", "kz", 2, "Curto", "Curta", "castanho-escuro", 0, "finalizacao++ potencia+ chutes+ cardio+", ("frio", "matador"),
  ["Invicto, o Nômade do Cazaquistão finalizou ou nocauteou quase todos os adversários."], altura=185, envergadura=196)
F("Gilbert Burns", "mix", "br", 4, "Raspado", "Barba de três dias", "castanho-escuro", 1, "finalizacao+ potencia+ por_cima+", ("guerreiro", "humilde"))
F("Colby Covington", "nor", "us", 1, "Curto", "Por fazer", "azul", 0, "cardio++ queda+ por_cima+ potencia-", ("falastrao", "encrenqueiro"),
  ["Lutou wrestling na Oregon State e virou o vilão das entrevistas do UFC, duas vezes interino."], orelha=True)
F("Stephen Thompson", "nor", "us", 1, "Curto", "", "azul", 0, "chutes++ movimentacao++ defesa+ queda-", ("humilde", "estrategista"),
  ["O Wonderboy é caratê de família e um dos homens mais simpáticos do esporte."], altura=183, envergadura=191)
F("Geoff Neal", "afr", "afam", 9, "Raspado", "Cheia aparada", "castanho-escuro", 1, "maos+ potencia+")
F("Vicente Luque", "mix", "br", 3, "Raspado", "Barba de três dias", "castanho", 2, "potencia+ coracao++ finalizacao+", ("guerreiro", "humilde"))
F("Kevin Holland", "afr", "afam", 8, "Curto", "Cavanhaque", "castanho-escuro", 2, "chutes+ velocidade+ qi-", ("falastrao", "festeiro"))

# =============================================================================================
# Leves
# =============================================================================================
F("Justin Gaethje", "nor", "us", 1, "Raspado", "Barba de três dias", "castanho", 0, "potencia++ chutes+ queixo+ coracao++ defesa-",
  ("guerreiro", "humilde"),
  ["Filho de um mineiro do Arizona, foi wrestler universitário e virou a máquina de luta mais violenta do UFC.",
   "Venceu Ilia Topuria na Casa Branca em junho de 2026 e ficou com o cinturão dos leves."], altura=180, envergadura=178, nariz=True)
F("Ilia Topuria", "cau", "ge", 2, "Curto", "Cheia aparada", "castanho", 1, "maos++ potencia++ finalizacao+ qi+", ("falastrao", "matador"),
  ["Georgiano criado na Espanha, previu cada nocaute e nocauteou Volkanovski, Holloway e Oliveira.",
   "Perdeu pela primeira vez na Casa Branca, para Justin Gaethje, em 2026."], altura=170, envergadura=175)
F("Arman Tsarukyan", "cau", "am", 2, "Curto", "Cheia aparada", "castanho", 0, "queda+ por_cima+ maos+ cardio+", ("obcecado", "falastrao"))
F("Charles Oliveira", "mix", "br", 3, "Curto", "Cavanhaque", "castanho", 3, "finalizacao++ por_baixo++ coracao+ defesa-", ("humilde", "guerreiro"),
  ["Do Morro do Bronx, no Guarujá, foi desenganado de andar por um problema no coração na infância.",
   "Tem o recorde de finalizações do UFC e foi campeão dos leves em 2021."], altura=178, envergadura=188, cidade="Guarujá")
F("Max Holloway", "pac", "us", 4, "Curto", "Curta", "castanho-escuro", 3, "maos++ cardio++ queixo++ movimentacao+", ("showman", "humilde"),
  ["O Blessed do Havaí estreou no UFC aos 20 anos e tem o recorde de golpes acertados da história.",
   "Campeão dos penas de 2017 a 2019, nocauteou Gaethje com um segundo no relógio em 2024."], altura=180, envergadura=175)
F("Paddy Pimblett", "nor", "en", 0, "Curto texturizado", "Barba de três dias", "azul", 3, "finalizacao+ por_baixo+ defesa-", ("festeiro", "falastrao"),
  ["O Baddy de Liverpool, torcedor do Liverpool, fala sobre saúde mental nos microfones do UFC."], cor="Loiro", bf=0.14)
F("Benoît Saint Denis", "eur", "fr", 1, "Raspado", "Cheia", "castanho", 1, "cardio+ queda+ coracao+", ("guerreiro", "disciplinado"),
  ["Ex-militar das forças especiais francesas, luta sempre para a frente."])
F("Maurício Ruffy", "mix", "br", 5, "Máquina 2", "Bigode", "castanho-escuro", 2, "potencia++ chutes+", ("frio", "showman"))
F("Quillan Salkilld", "nor", "en", 1, "Curto", "Curta", "azul", 1, "queda+ potencia+")
F("Salahdine Parnasse", "naf", "maghreb", 3, "Curto", "Curta", "castanho-escuro", 0, "maos+ velocidade+")
F("Rafael Fiziev", "cas", "az", 2, "Raspado", "Barba de três dias", "castanho", 0, "chutes++ potencia+", ("frio", "guerreiro"))
F("Renato Moicano", "eur", "br", 2, "Curto", "Curta", "castanho", 1, "finalizacao+ maos+", ("falastrao", "showman"))
F("Mateusz Gamrot", "slv", "pl", 1, "Curto", "Barba de três dias", "castanho", 1, "queda++ cardio+ por_cima+")
F("Dan Hooker", "pac", "en", 2, "Curto", "Bigode", "castanho", 2, "coracao++ chutes+ queixo+", ("guerreiro", "humilde"))
F("Tom Nolan", "nor", "en", 1, "Curto", "Curta", "azul", 0, "velocidade+ chutes+")
F("Beneil Dariush", "sas", "persian", 3, "Curto", "Cheia", "castanho-escuro", 0, "finalizacao+ queda+", ("humilde", "lider"), canhoto=True)

N("M70", "Michael", "Chandler", "Iron", "USA", 1986, "23-10", "wrestling", "Kill Cliff FC")
N("M70", "Grant", "Dawson", "KGD", "USA", 1994, "22-3-1", "wrestling", "American Top Team")
N("M70", "Jalin", "Turner", "The Tarantula", "USA", 1995, "15-8", "kickboxing", "")
N("M70", "Ľudovít", "Klein", "Mr. Highlight", "SVK", 1995, "23-4-1", "kickboxing", "")
N("M70", "Manuel", "Torres", "El Loco", "MEX", 1995, "16-3", "boxe", "")
N("M70", "Chris", "Duncan", "The Problem", "SCO", 1993, "14-2", "mma", "")
F("Michael Chandler", "nor", "us", 1, "Curto", "Cheia aparada", "azul", 1, "queda+ potencia+ forca+ defesa-", ("guerreiro", "showman"),
  ["Três vezes campeão do Bellator, chegou ao UFC aos 34 anos e só entra em guerra."])
F("Grant Dawson", "nor", "us", 1, "Curto", "Cheia", "castanho", 0, "queda++ por_cima+ finalizacao+")
F("Jalin Turner", "afr", "afam", 8, "Twists", "Curta", "castanho-escuro", 1, "potencia+ chutes+", altura=191, envergadura=196)
F("Ľudovít Klein", "slv", "sk", 1, "Raspado", "Curta", "castanho", 1, "chutes+ potencia+")
F("Manuel Torres", "lat", "mx", 4, "Curto", "Curta", "castanho-escuro", 2, "potencia+ maos+", ("guerreiro", "matador"))
F("Chris Duncan", "cel", "sco", 0, "Curto", "Cheia", "azul", 1, "coracao+ maos+", cor="Ruivo")

# =============================================================================================
# Penas
# =============================================================================================
F("Alexander Volkanovski", "eur", "gr", 2, "Curto", "Curta", "castanho", 0, "qi++ cardio++ maos+ movimentacao+ def_queda+", ("estrategista", "disciplinado"),
  ["Jogava rúgbi em Windang até os 20 e poucos anos, com 97 kg, e desceu até o peso-pena.",
   "Campeão de 2019 a 2024 e de novo desde 2025, com defesas contra Diego Lopes e Movsar Evloev em 2026."],
  altura=168, envergadura=182, cidade="Windang")
F("Movsar Evloev", "cau", "chech", 2, "Máquina 2", CAU, "castanho", 0, "queda++ por_cima+ cardio+ def_queda+", ("disciplinado", "frio"), orelha=True)
F("Diego Lopes", "mix", "br", 3, "Curto", "Cheia", "castanho", 2, "finalizacao+ potencia+ coracao+", ("guerreiro", "humilde"),
  ["Brasileiro de Manaus que fez a carreira no México, entrou no UFC com duas semanas de aviso contra Movsar Evloev."])
F("Lerone Murphy", "afr", "en", 7, "Raspado", "Cheia aparada", "castanho-escuro", 1, "defesa+ maos+", ("frio", "humilde"),
  ["O Miracle de Manchester levou um tiro no rosto em 2014 e voltou a lutar."])
F("Aljamain Sterling", "afr", "jm", 8, "Locs médios", "Cheia", "castanho-escuro", 1, "queda+ por_cima+ finalizacao+ potencia-", ("falastrao", "estrategista"),
  ["O Funk Master de Long Island foi campeão dos galos de 2021 a 2023 e subiu aos penas."])
F("Jean Silva", "mix", "br", 5, "Raspado", "Bigode", "castanho-escuro", 3, "potencia+ coracao+", ("showman", "encrenqueiro"))
F("Yair Rodríguez", "lat", "mx", 3, "Moicano", "Cavanhaque", "castanho", 1, "chutes++ velocidade+ qi-", ("showman", "festeiro"))
F("Arnold Allen", "nor", "en", 1, "Curto", "Curta", "azul", 1, "maos+ def_queda+", canhoto=True)
F("Youssef Zalal", "naf", "maghreb", 3, "Curto", "Curta", "castanho-escuro", 0, "finalizacao+ chutes+")
F("Kevin Vallejos", "lat", "latam", 3, "Curto", "Curta", "castanho", 1, "potencia+ maos+")
F("Steve Garcia", "lat", "us", 3, "Raspado", "Cheia", "castanho", 2, "potencia+")
F("Brian Ortega", "lat", "us", 3, "Curto", "Cheia", "castanho", 2, "finalizacao++ por_baixo+ queixo+", ("humilde", "guerreiro"))
F("Aaron Pico", "lat", "us", 3, "Curto", "Curta", "castanho", 1, "queda+ potencia+")
F("Melquizael Costa", "mix", "br", 4, "Curto", "Curta", "castanho-escuro", 1, "chutes+")
F("David Onama", "afr", "afam", 9, "Raspado", "Curta", "castanho-escuro", 0, "potencia+")
F("Patrício Pitbull", "mix", "br", 4, "Raspado", "Curta", "castanho-escuro", 2, "potencia+ maos+ finalizacao+", ("lider", "guerreiro"),
  ["Campeão do Bellator em duas categorias, de Mossoró, chegou ao UFC depois da compra pela PFL."])

N("M66", "Josh", "Emmett", "", "USA", 1985, "19-5", "wrestling", "Team Alpha Male")
N("M66", "Giga", "Chikadze", "Ninja", "GEO", 1988, "15-5", "karate", "")
N("M66", "Dan", "Ige", "50K", "USA", 1991, "19-9", "wrestling", "")
N("M66", "Calvin", "Kattar", "The Boston Finisher", "USA", 1988, "23-9", "boxe", "")
N("M66", "Bryce", "Mitchell", "Thug Nasty", "USA", 1994, "17-3", "bjj", "")
N("M66", "Nathaniel", "Wood", "The Prospect", "ENG", 1993, "21-5", "mma", "")
F("Josh Emmett", "nor", "us", 1, "Curto", "Cheia", "castanho", 0, "potencia++ queixo+")
F("Giga Chikadze", "cau", "ge", 1, "Curto", "Cheia", "castanho", 1, "chutes++ velocidade+")
F("Dan Ige", "pac", "us", 4, "Curto", "Curta", "castanho-escuro", 2, "potencia+ coracao+")
F("Calvin Kattar", "eur", "us", 2, "Curto", "Cheia", "castanho", 0, "maos+ queixo+ coracao+")
F("Bryce Mitchell", "nor", "us", 1, "Mullet", "Bigode", "azul", 1, "por_cima+ finalizacao+ queda+", ("encrenqueiro", "festeiro"))
F("Nathaniel Wood", "nor", "en", 1, "Curto", "Curta", "castanho", 2, "maos+")

# =============================================================================================
# Galos
# =============================================================================================
F("Petr Yan", "cas", "ru", 2, "Máquina 2", "Por fazer", "castanho-escuro", 0, "maos++ defesa+ cardio+ qi+", ("frio", "estrategista"),
  ["O No Mercy de Dudinka, na Sibéria, foi campeão dos galos em 2020 e perdeu o cinturão por desclassificação.",
   "Voltou ao topo vencendo Merab Dvalishvili em dezembro de 2025 e na revanche de outubro de 2026."], altura=170, envergadura=170)
F("Merab Dvalishvili", "cau", "ge", 1, "Careca", "Cheia", "castanho", 0, "queda++ cardio++ por_cima+ potencia-", ("disciplinado", "humilde"),
  ["Imigrou da Geórgia para Nova York e treinou na Serra-Longo, onde virou a máquina de quedas do UFC.",
   "Campeão dos galos de 2024 a 2025, com quatro defesas antes de perder para Petr Yan."], orelha=True)
F("Sean O'Malley", "nor", "us", 0, "Moicano tingido de azul", "Bigode", "azul", 3, "maos++ velocidade+ movimentacao+ queda-", ("showman", "festeiro"),
  ["O Suga do Arizona, de cabelo colorido e tatuagens no corpo todo, foi campeão dos galos em 2023 e 2024."], altura=180, envergadura=183)
F("Song Yadong", "eas", "cn", 1, "Curto", "", "castanho-escuro", 0, "maos+ potencia+", ("humilde", "disciplinado"))
F("Umar Nurmagomedov", "cau", "dag", 2, "Máquina 2", CAU, "castanho", 0, "queda+ chutes+ por_cima+ cardio+", ("disciplinado", "frio"), orelha=True)
F("Mario Bautista", "lat", "us", 3, "Curto", "Curta", "castanho", 1, "cardio+ finalizacao+")
F("Cory Sandhagen", "nor", "us", 1, "Curto", "Curta", "azul", 0, "movimentacao+ chutes+ velocidade+", ("estrategista", "humilde"))
F("Aiemann Zahabi", "arb", "arab", 3, "Curto", "Curta", "castanho-escuro", 0, "maos+ defesa+")
F("David Martínez", "lat", "mx", 4, "Curto", "Curta", "castanho-escuro", 1, "potencia+ chutes+")
F("Deiveson Figueiredo", "mix", "br", 5, "Raspado", "Cavanhaque", "castanho-escuro", 2, "potencia+ finalizacao+ forca+", ("guerreiro", "showman"),
  ["O Deus da Guerra, de Soure, na Ilha de Marajó, foi duas vezes campeão dos moscas e subiu aos galos."])
F("Marlon Vera", "lat", "ec", 4, "Curto", "Cheia", "castanho-escuro", 2, "queixo++ chutes+", ("guerreiro", "humilde"))
F("Payton Talbott", "nor", "us", 1, "Coque", "", "azul", 0, "velocidade+ maos+")
F("Raul Rosas Jr.", "lat", "mx", 3, "Curto", "", "castanho", 1, "queda+ finalizacao+")
F("Raoni Barcelos", "mix", "br", 4, "Raspado", "Curta", "castanho-escuro", 1, "potencia+ queda+")
F("Farid Basharat", "sas", "af", 3, "Curto", "Cheia", "castanho-escuro", 0, "queda+ finalizacao+")
F("Marcus McGhee", "afr", "afam", 8, "Raspado", "Curta", "castanho-escuro", 0, "potencia+")

N("M61", "Rob", "Font", "", "USA", 1987, "22-9", "boxe", "")
N("M61", "Kyler", "Phillips", "The Matrix", "USA", 1995, "12-3", "mma", "")
N("M61", "Montel", "Jackson", "Quik", "USA", 1992, "15-2", "wrestling", "")
N("M61", "Vinicius", "Oliveira", "Lokdog", "BRA", 1995, "23-3", "muay_thai", "")
N("M61", "Daniel", "Marcos", "Soncora", "PER", 1993, "18-1", "mma", "")
F("Rob Font", "lat", "us", 2, "Raspado", "Curta", "castanho", 1, "maos+ queixo+")
F("Kyler Phillips", "afr", "afam", 6, "Twists", "Curta", "castanho-escuro", 1, "velocidade+ queda+")
F("Montel Jackson", "afr", "afam", 9, "Raspado", "Cheia aparada", "castanho-escuro", 0, "queda+ potencia+")
F("Vinicius Oliveira", "mix", "br", 4, "Raspado", "Bigode", "castanho-escuro", 2, "potencia+ chutes+", ("showman", "guerreiro"))
F("Daniel Marcos", "and", "pe", 4, "Curto", "Curta", "castanho-escuro", 0, "maos+")

# =============================================================================================
# Moscas
# =============================================================================================
F("Joshua Van", "sea", "us", 3, "Curto", "", "castanho-escuro", 1, "maos++ velocidade+ cardio+ coracao+", ("guerreiro", "humilde"),
  ["Nasceu em Mianmar, viveu em campo de refugiados e chegou aos Estados Unidos ainda criança.",
   "Ganhou o cinturão dos moscas aos 24 anos em 2025 e o defendeu contra Tatsuro Taira e Alexandre Pantoja."])
F("Manel Kape", "afr", "lusoaf", 7, "Curto", "Curta", "castanho-escuro", 2, "velocidade++ potencia+", ("falastrao", "showman"),
  ["Angolano criado em Portugal, foi campeão do Rizin antes do UFC."])
F("Alexandre Pantoja", "mix", "br", 4, "Raspado", "Curta", "castanho-escuro", 3, "finalizacao++ coracao++ queda+", ("guerreiro", "lider"),
  ["O Cannibal do Rio de Janeiro venceu Brandon Moreno três vezes e defendeu o cinturão dos moscas quatro vezes."])
F("Brandon Royval", "lat", "us", 2, "Curto", "Bigode", "castanho", 2, "finalizacao+ velocidade+ defesa-", ("showman", "guerreiro"))
F("Tatsuro Taira", "eas", "jp", 2, "Curto", "", "castanho-escuro", 0, "finalizacao+ queda+ por_cima+", ("disciplinado", "humilde"))
F("Lone'er Kavanagh", "afr", "en", 6, "Curto", "Curta", "castanho-escuro", 0, "maos+ velocidade+")
F("Kyoji Horiguchi", "eas", "jp", 1, "Curto", "", "castanho-escuro", 0, "velocidade++ movimentacao+ potencia+", ("frio", "disciplinado"))
F("Amir Albazi", "arb", "arab", 3, "Curto", "Cheia", "castanho-escuro", 0, "finalizacao+ queda+")
F("Asu Almabayev", "cas", "kz", 2, "Curto", "Curta", "castanho-escuro", 0, "queda+ cardio+")
F("Brandon Moreno", "lat", "mx", 3, "Curto", "Rala", "castanho-escuro", 1, "coracao++ cardio+ finalizacao+", ("humilde", "guerreiro"),
  ["O Assassino Bebê de Tijuana foi dispensado do UFC em 2018 e voltou para ser o primeiro campeão mexicano nascido no México."])
F("Ramazan Temirov", "cas", "uz", 2, "Curto", "Curta", "castanho-escuro", 0, "potencia+")
F("Su Mudaerji", "eas", "cn", 2, "Curto", "", "castanho-escuro", 0, "chutes+ potencia+")
F("Mitch Raposo", "eur", "us", 1, "Curto", "Curta", "castanho", 1, "maos+")
F("Imanol Rodriguez", "lat", "mx", 3, "Curto", "Curta", "castanho", 1, "maos+")
F("Jafel Filho", "mix", "br", 4, "Curto", "Curta", "castanho-escuro", 1, "finalizacao+ queda+")
F("Rei Tsuruya", "eas", "jp", 1, "Curto", "", "castanho-escuro", 0, "queda+ por_cima+")

N("M57", "Kai", "Kara-France", "Don't Blink", "NZL", 1993, "25-12", "kickboxing", "City Kickboxing")
N("M57", "Steve", "Erceg", "Astro Boy", "AUS", 1995, "12-5", "mma", "")
N("M57", "Matheus", "Nicolau", "", "BRA", 1993, "20-5-1", "bjj", "")
N("M57", "Bruno", "Silva", "Bulldog", "BRA", 1990, "14-6-2", "mma", "")
N("M57", "Tim", "Elliott", "", "USA", 1986, "21-13-1", "wrestling", "")
N("M57", "Charles", "Johnson", "InnerG", "USA", 1991, "17-7", "boxe", "")
F("Kai Kara-France", "pac", "pac", 5, "Curto", "Curta", "castanho-escuro", 3, "potencia+ maos+", ("guerreiro", "humilde"))
F("Steve Erceg", "bal", "hr", 1, "Curto", "Curta", "azul", 0, "maos+ cardio+")
F("Matheus Nicolau", "mix", "br", 3, "Curto", "Curta", "castanho", 1, "finalizacao+ maos+")
F("Bruno Silva", "mix", "br", 5, "Raspado", "Curta", "castanho-escuro", 1, "potencia+ queda+")
F("Tim Elliott", "nor", "us", 1, "Curto", "Cheia", "castanho", 2, "cardio+ queda+", ("festeiro", "guerreiro"))
F("Charles Johnson", "afr", "afam", 8, "Curto", "Curta", "castanho-escuro", 1, "maos+")

# =============================================================================================
# Palha (52 kg)
# =============================================================================================
F("Mackenzie Dern", "eur", "us", 1, "Rabo de cavalo", "", "castanho", 1, "finalizacao++ por_baixo++ maos- def_queda-", ("showman", "humilde"),
  ["Filha de Wellington Megaton Dias, cresceu entre os Estados Unidos e o Brasil e foi campeã mundial de jiu-jítsu.",
   "Campeã dos palhas desde outubro de 2025, defendeu o cinturão contra Gillian Robertson em 2026."], cor="Castanho")
F("Weili Zhang", "eas", "cn", 1, "Rabo de cavalo", "", "castanho-escuro", 0, "forca++ potencia+ queda+ cardio+", ("guerreiro", "disciplinado"),
  ["De Handan, foi recepcionista e salva-vidas antes do MMA e virou a primeira campeã chinesa do UFC.",
   "Duas vezes campeã dos palhas, subiu ao peso-mosca em 2025."])
F("Virna Jandiroba", "mix", "br", 4, "Coque", "", "castanho-escuro", 1, "finalizacao+ queda+ por_cima+")
F("Tatiana Suarez", "lat", "us", 3, "Rabo de cavalo", "", "castanho", 0, "queda++ por_cima+ forca+", ("guerreiro", "disciplinado"))
F("Denise Gomes", "mix", "br", 4, "Tranças nagô", "", "castanho-escuro", 1, "potencia+")
F("Gillian Robertson", "nor", "en", 1, "Rabo de cavalo", "", "azul", 1, "finalizacao+ queda+")
F("Xiaonan Yan", "eas", "cn", 1, "Rabo de cavalo", "", "castanho-escuro", 0, "maos+ cardio+")
F("Fatima Kline", "afr", "afam", 6, "Tranças nagô", "", "castanho-escuro", 1, "chutes+")
F("Loopy Godinez", "lat", "mx", 3, "Rabo de cavalo", "", "castanho-escuro", 1, "cardio+ queda+", ("guerreiro", "humilde"))
F("Alexia Thainara", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 0, "finalizacao+")
F("Jéssica Andrade", "mix", "br", 4, "Raspado", "", "castanho-escuro", 2, "forca++ potencia+ queixo+", ("guerreiro", "humilde"),
  ["A Bate-Estaca de Umuarama apagou Rose Namajunas com um bate-estaca e foi campeã dos palhas em 2019."])
F("Tabatha Ricci", "eur", "br", 2, "Rabo de cavalo", "", "castanho", 0, "finalizacao+ queda+")
F("Amanda Lemos", "mix", "br", 5, "Tranças nagô", "", "castanho-escuro", 2, "potencia+ finalizacao+")
F("Amanda Ribas", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 1, "queda+ finalizacao+", ("humilde", "showman"))
F("Angela Hill", "afr", "afam", 8, "Tranças nagô", "", "castanho-escuro", 1, "cardio+ clinch+")
F("Mizuki Inoue", "eas", "jp", 1, "Rabo de cavalo", "", "castanho-escuro", 0, "maos+")

N("F52", "Marina", "Rodriguez", "", "BRA", 1987, "18-5-2", "muay_thai", "")
N("F52", "Iasmin", "Lucindo", "", "BRA", 2001, "17-6", "muay_thai", "")
N("F52", "Karolina", "Kowalkiewicz", "", "POL", 1985, "16-8", "muay_thai", "")
N("F52", "Luana", "Pinheiro", "", "BRA", 1993, "12-3", "judo", "")
N("F52", "Piera", "Rodríguez", "La Fiera", "VEN", 1992, "10-1", "mma", "")
F("Marina Rodriguez", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 1, "chutes+ clinch+")
F("Iasmin Lucindo", "mix", "br", 4, "Rabo de cavalo", "", "castanho-escuro", 0, "maos+")
F("Karolina Kowalkiewicz", "slv", "pl", 0, "Rabo de cavalo", "", "azul", 1, "maos+ coracao+", cor="Loiro")
F("Luana Pinheiro", "mix", "br", 4, "Coque", "", "castanho-escuro", 0, "queda+ por_cima+")
F("Piera Rodríguez", "lat", "ve", 3, "Rabo de cavalo", "", "castanho", 1, "potencia+")

# =============================================================================================
# Moscas femininos (57 kg)
# =============================================================================================
F("Natália Silva", "mix", "br", 4, "Coque", "", "castanho-escuro", 0, "chutes+ maos+ movimentacao+ def_queda+", ("humilde", "disciplinado"),
  ["Mineira de Belo Horizonte, faixa-preta de caratê, chegou ao UFC em 2022 e não parou de vencer.",
   "Ganhou o cinturão vago dos moscas em outubro de 2026, contra Wang Cong."])
F("Valentina Shevchenko", "slv", "kg", 1, "Rabo de cavalo", "", "castanho", 1, "chutes++ clinch+ defesa++ qi++ queda+", ("frio", "estrategista"),
  ["A Bullet nasceu no Quirguistão, foi multicampeã de muay thai e treina no Peru desde jovem.",
   "Dona do cinturão dos moscas por quase toda a década, deixou-o vago por lesão em 2026."], cor="Loiro")
F("Alexa Grasso", "lat", "mx", 2, "Rabo de cavalo", "", "castanho", 0, "maos+ finalizacao+", ("humilde", "guerreiro"),
  ["De Guadalajara, finalizou Valentina Shevchenko em 2023 e virou a primeira campeã mexicana do UFC."])
F("Manon Fiorot", "eur", "fr", 1, "Rabo de cavalo", "", "castanho", 0, "chutes+ cardio+")
F("Erin Blanchfield", "nor", "us", 1, "Rabo de cavalo", "", "castanho", 0, "queda+ finalizacao+")
F("Rose Namajunas", "bal", "us", 0, "Raspado", "", "azul", 1, "movimentacao+ chutes+ qi+", ("frio", "humilde"),
  ["Thug Rose, de família lituana em Milwaukee, foi duas vezes campeã dos palhas e raspa o cabelo antes das lutas."])
F("Maycee Barber", "nor", "us", 1, "Rabo de cavalo", "", "castanho", 1, "potencia+ forca+")
F("Jasmine Jasudavicius", "bal", "en", 0, "Rabo de cavalo", "", "azul", 0, "queda+ cardio+")
F("Cong Wang", "eas", "cn", 1, "Rabo de cavalo", "", "castanho-escuro", 0, "maos+ potencia+")
F("Tracy Cortez", "lat", "us", 3, "Rabo de cavalo", "", "castanho", 1, "queda+")
F("Miranda Maverick", "nor", "us", 1, "Rabo de cavalo", "", "azul", 1, "queda+ por_cima+")
F("Karine Silva", "mix", "br", 4, "Tranças nagô", "", "castanho-escuro", 1, "finalizacao+")
F("Casey O'Neill", "cel", "sco", 0, "Rabo de cavalo", "", "azul", 1, "por_cima+", cor="Loiro")
F("Eduarda Moura", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 0, "finalizacao+")
F("Gabriella Fernandes", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 0, "maos+")
F("Regina Tarin", "lat", "mx", 3, "Rabo de cavalo", "", "castanho", 0, "maos+")

N("F57", "Viviane", "Araújo", "Vivi", "BRA", 1986, "13-6", "bjj", "")
N("F57", "Ariane", "da Silva", "Sorriso", "BRA", 1994, "17-9", "muay_thai", "")
N("F57", "Jennifer", "Maia", "", "BRA", 1988, "23-10-1", "bjj", "")
N("F57", "Katlyn", "Cerminara", "Blonde Fighter", "USA", 1988, "18-9", "kickboxing", "")
F("Viviane Araújo", "mix", "br", 4, "Rabo de cavalo", "", "castanho-escuro", 1, "maos+")
F("Ariane da Silva", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 1, "chutes+")
F("Jennifer Maia", "eur", "br", 2, "Rabo de cavalo", "", "castanho", 1, "finalizacao+ cardio+")
F("Katlyn Cerminara", "nor", "us", 0, "Rabo de cavalo", "", "azul", 0, "chutes+ movimentacao+", cor="Loiro")

# =============================================================================================
# Galos femininos (61 kg)
# =============================================================================================
F("Kayla Harrison", "nor", "us", 1, "Rabo de cavalo", "", "azul", 1, "queda++ forca++ por_cima++ finalizacao+ maos-", ("disciplinado", "lider"),
  ["Primeira campeã olímpica de judô dos Estados Unidos, em 2012 e 2016, venceu a temporada do PFL duas vezes.",
   "Tirou o cinturão de Julianna Peña em 2025 e venceu Amanda Nunes em novembro de 2026."], cor="Loiro", orelha=True)
F("Amanda Nunes", "mix", "br", 5, "Raspado", "", "castanho-escuro", 2, "potencia++ maos+ finalizacao+ forca+", ("frio", "lider"),
  ["A Leoa de Pojuca, na Bahia, foi campeã de duas categorias ao mesmo tempo e é a maior lutadora da história.",
   "Aposentou-se em 2023 e voltou em 2026 para desafiar Kayla Harrison."], cidade="Pojuca")
F("Julianna Peña", "lat", "us", 2, "Rabo de cavalo", "", "castanho", 1, "coracao+ por_cima+ queixo+", ("falastrao", "guerreiro"))
F("Raquel Pennington", "nor", "us", 1, "Raspado", "", "castanho", 2, "maos+ cardio+")
F("Joselyne Edwards", "afr", "afam", 8, "Tranças nagô", "", "castanho-escuro", 0, "maos+")
F("Norma Dumont", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 1, "maos+ movimentacao+")
F("Ailín Pérez", "lat", "latam", 2, "Rabo de cavalo", "", "castanho", 2, "queda+ cardio+", ("showman", "falastrao"))
F("Yana Santos", "slv", "ru", 1, "Rabo de cavalo", "", "azul", 1, "maos+", cor="Loiro")
F("Luana Santos", "mix", "br", 4, "Tranças nagô", "", "castanho-escuro", 0, "potencia+")
F("Macy Chiasson", "nor", "us", 1, "Raspado", "", "azul", 1, "forca+")
F("Jacqueline Cavalcanti", "mix", "pt", 3, "Rabo de cavalo", "", "castanho", 1, "maos+")
F("Karol Rosa", "mix", "br", 4, "Rabo de cavalo", "", "castanho-escuro", 1, "coracao+")
F("Beatriz Mesquita", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 0, "finalizacao++")
F("Michelle Montague", "nor", "en", 1, "Rabo de cavalo", "", "azul", 1, "queda+")
F("Nora Cornolle", "eur", "fr", 1, "Rabo de cavalo", "", "castanho", 1, "chutes+")
F("Miesha Tate", "nor", "us", 1, "Rabo de cavalo", "", "azul", 0, "queda+ coracao+", ("lider", "guerreiro"), cor="Loiro-escuro")
F("Melissa Croden", "nor", "en", 1, "Rabo de cavalo", "", "azul", 0, "maos+")

N("F61", "Mayra", "Bueno Silva", "Sheetara", "BRA", 1991, "10-4-1", "bjj", "")
N("F61", "Irene", "Aldana", "", "MEX", 1988, "15-8", "boxe", "Lobo Gym")
N("F61", "Ketlen", "Vieira", "Fenômeno", "BRA", 1991, "14-4", "judo", "")
N("F61", "Holly", "Holm", "The Preacher's Daughter", "USA", 1981, "15-7", "boxe", "")
F("Mayra Bueno Silva", "mix", "br", 3, "Rabo de cavalo", "", "castanho", 1, "finalizacao+")
F("Irene Aldana", "lat", "mx", 3, "Rabo de cavalo", "", "castanho", 1, "maos+ potencia+")
F("Ketlen Vieira", "mix", "br", 4, "Rabo de cavalo", "", "castanho-escuro", 1, "queda+ forca+")
F("Holly Holm", "nor", "us", 1, "Rabo de cavalo", "", "azul", 0, "chutes+ movimentacao+ queda-", ("humilde", "disciplinado"),
  ["Campeã mundial de boxe em três categorias, nocauteou Ronda Rousey com um chute alto em 2015."], cor="Loiro-escuro")


# --- Rostos dos mais conhecidos ----------------------------------------------------------------
R("Islam Makhachev", "Oval", "Amendoado", "Largo", "Lábio de cima fino", "Reta e grossa", "Sério", "Largo", jaw=1.05)
R("Ciryl Gane", "Alongado", "Amendoado grande", "Largo", "Lábios cheios", "Arqueada", "Sorriso leve", "Pontudo", fw=0.96)
R("Tom Aspinall", "Redondo", "Pequenos", "Reto", "Comum", "Rala", "Sorriso leve", "Curto e redondo", fat=1.15)
R("Alex Pereira", "Retangular", "Estreito", "Largo", "Boca fina e reta", "Baixa e pesada", "Sério", "Quadrado marcado",
  cheekbone=1.15, jaw=1.08)
R("Israel Adesanya", "Alongado", "Amendoado", "Narinas largas", "Lábios cheios", "Fina", "Confiante", "Pontudo", fw=0.94, fat=0.8)
R("Khamzat Chimaev", "Quadrado", "Fundo", "Grego", "Boca fina e reta", "Grossa", "Bravo", "Proeminente", jaw=1.08)
R("Sean Strickland", "Oval estreito", "Pequenos", "Quebrado", "Boca fina e reta", "Rala", "Desconfiado", fw=0.96)
R("Dricus du Plessis", "Quadrado", "Fundo", "Largo", "Comum", "Grossa", "Bravo", "Largo", jaw=1.06)
R("Ilia Topuria", "Oval", "Amendoado", "Reto", "Lábios cheios", "Grossa arqueada", "Confiante", "Partido")
R("Justin Gaethje", "Quadrado", "Fundo", "De boxeador", "Boca fina e reta", "Reta", "Sério", "Largo", jaw=1.1)
R("Charles Oliveira", "Alongado", "Caído", "Comprido", "Boca larga", "Comum", "Sorriso leve", "Pontudo", fw=0.95)
R("Max Holloway", "Redondo", "Amendoado", "Largo", "Lábios cheios", "Comum", "Sorriso aberto", fat=1.1)
R("Alexander Volkanovski", "Quadrado", "Pequenos", "Batatudo", "Boca larga", "Reta", "Sorriso leve", "Largo", fw=1.04)
R("Merab Dvalishvili", "Alongado", "Caído", "Aquilino", "Boca larga", "Grossa", "Sorriso aberto", nose_len=1.08)
R("Petr Yan", "Largo", "Puxado", "Achatado", "Boca fina e reta", "Reta", "Sério", "Largo")
R("Sean O'Malley", "Estreito", "Grande", "Comprido", "Boca pequena", "Fina", "Confiante", "Pontudo", fw=0.93, fat=0.8)
R("Joshua Van", "Redondo", "Puxado", "Achatado", "Comum", "Reta", "Sorriso leve")
R("Alexandre Pantoja", "Quadrado", "Fundo", "De boxeador", "Comum", "Grossa", "Bravo", "Largo")
R("Carlos Ulberg", "Retangular", "Amendoado", "Largo", "Lábios cheios", "Reta e grossa", "Sério", "Quadrado marcado", cheekbone=1.1)
R("Magomed Ankalaev", "Largo", "Pequenos", "Batatudo", "Comum", "Reta e grossa", "Sério", "Largo")
R("Jiří Procházka", "Alongado", "Fundo", "Comprido", "Boca fina e reta", "Reta", "Pensativo", "Partido", fw=0.95)
R("Kamaru Usman", "Quadrado", "Amendoado", "Largo", "Lábios grossos", "Reta", "Confiante", "Largo", jaw=1.08)
R("Leon Edwards", "Oval", "Caído", "Largo", "Lábios cheios", "Comum", "Sério")
R("Belal Muhammad", "Redondo", "Amendoado", "Reto", "Comum", "Grossa", "Sorriso leve")
R("Jack Della Maddalena", "Oval", "Pequenos", "Reto", "Comum", "Reta", "Sorriso leve")
R("Ian Machado Garry", "Estreito", "Amendoado", "Fino", "Comum", "Fina", "Confiante", "Pontudo")
R("Paddy Pimblett", "Redondo", "Pequenos", "Arrebitado", "Boca larga", "Rala", "Sorriso aberto", fat=1.15)
R("Derrick Lewis", "Redondo", "Pequenos", "Largo", "Lábios grossos", "Baixa e pesada", "Sorriso leve", fat=1.3)
R("Colby Covington", "Quadrado", "Pequenos", "Reto", "Boca fina e reta", "Reta", "Desconfiado")
R("Brandon Moreno", "Redondo", "Amendoado", "Largo", "Lábios cheios", "Comum", "Sorriso aberto", fat=1.1)
R("Paulo Costa", "Quadrado", "Fundo", "Largo", "Boca fina e reta", "Baixa e pesada", "Bravo", "Largo", jaw=1.08)
R("Shavkat Rakhmonov", "Largo", "Puxado", "Reto", "Comum", "Reta", "Sério")
R("Movsar Evloev", "Oval", "Fundo", "Aquilino", "Boca fina e reta", "Reta e grossa", "Sério")
R("Arman Tsarukyan", "Oval", "Amendoado", "Aquilino", "Comum", "Grossa", "Confiante")
R("Valentina Shevchenko", "Oval", "Amendoado", "Fino", "Boca pequena", "Fina e reta", "Sério")
R("Natália Silva", "Oval", "Grande", "Largo", "Lábios cheios", "Comum", "Sorriso leve")
R("Kayla Harrison", "Redondo", "Pequenos", "Arrebitado", "Comum", "Rala", "Sério", "Largo")
R("Amanda Nunes", "Quadrado", "Amendoado", "Largo", "Lábios cheios", "Reta", "Confiante", "Largo")
R("Mackenzie Dern", "Oval", "Grande", "Fino", "Lábios cheios", "Arqueada", "Sorriso leve")
R("Weili Zhang", "Redondo", "Puxado", "Pequeno", "Comum", "Reta", "Confiante")
R("Alexa Grasso", "Oval", "Amendoado grande", "Fino", "Lábios cheios", "Arqueada", "Sorriso leve")
R("Rose Namajunas", "Oval", "Grande", "Pequeno", "Boca pequena", "Fina", "Sério")
R("Holly Holm", "Alongado", "Amendoado", "Fino", "Comum", "Fina", "Sorriso leve")
R("Jéssica Andrade", "Redondo", "Pequenos", "Largo", "Comum", "Reta", "Sorriso aberto")
R("Julianna Peña", "Oval", "Amendoado", "Reto", "Lábios cheios", "Arqueada", "Confiante")
R("Aljamain Sterling", "Alongado", "Grande", "Largo", "Lábios cheios", "Comum", "Confiante")
R("Deiveson Figueiredo", "Quadrado", "Fundo", "Largo", "Comum", "Baixa e pesada", "Bravo", "Largo")
R("Michael Chandler", "Quadrado", "Amendoado", "Reto", "Comum", "Reta", "Sorriso leve", "Partido", jaw=1.06)
R("Stephen Thompson", "Alongado", "Amendoado", "Reto", "Boca larga", "Comum", "Sorriso aberto")
R("Diego Lopes", "Oval", "Caído", "Largo", "Comum", "Grossa", "Sério")
R("Jamahal Hill", "Oval", "Amendoado", "Largo", "Lábios cheios", "Comum", "Confiante")


# Onde nasceram (a ficha mostra a cidade).
CIDADES = {
    "Israel Adesanya": "Lagos", "Sean O'Malley": "Helena", "Kayla Harrison": "Middletown", "Justin Gaethje": "Safford",
    "Ilia Topuria": "Halle", "Max Holloway": "Waianae", "Sean Strickland": "Anaheim", "Alexandre Pantoja": "Rio de Janeiro",
    "Mackenzie Dern": "Phoenix", "Merab Dvalishvili": "Tbilisi", "Petr Yan": "Dudinka", "Valentina Shevchenko": "Bishkek",
    "Natália Silva": "Belo Horizonte", "Alexa Grasso": "Guadalajara", "Weili Zhang": "Handan", "Carlos Ulberg": "Auckland",
    "Ciryl Gane": "La Roche-sur-Yon", "Tom Aspinall": "Atherton", "Carlos Prates": "São Paulo", "Leon Edwards": "Kingston",
    "Kamaru Usman": "Auchi", "Dricus du Plessis": "Pretória", "Jiří Procházka": "Hostěradice",
    "Magomed Ankalaev": "Makhachkala", "Belal Muhammad": "Chicago", "Jack Della Maddalena": "Perth", "Paddy Pimblett": "Liverpool",
    "Charles Oliveira": "Guarujá", "Brandon Moreno": "Tijuana", "Deiveson Figueiredo": "Soure", "Jéssica Andrade": "Umuarama",
    "Amanda Nunes": "Pojuca", "Rose Namajunas": "Milwaukee", "Holly Holm": "Albuquerque", "Michael Chandler": "High Ridge",
    "Colby Covington": "Clovis", "Stephen Thompson": "Simpsonville", "Derrick Lewis": "Houston", "Paulo Costa": "Belo Horizonte",
    "Diego Lopes": "Manaus", "Gilbert Burns": "Niterói", "Shavkat Rakhmonov": "Shymkent", "Arman Tsarukyan": "Akhalkalaki",
    "Alex Pereira": "São Bernardo do Campo",
}

# Endereço no site do UFC (www.ufc.com/athlete/<slug>) quando não é o nome na ordem da ficha
# (1.80: as fotos são baixadas de lá no celular).
UFC = {
    "Weili Zhang": "zhang-weili",
    "Xiaonan Yan": "yan-xiaonan",
    "Mingyang Zhang": "zhang-mingyang",
    "Cong Wang": "wang-cong",
}


def main():
    r = json.load(open(P, encoding="utf-8"))
    cats = r["categorias"]
    have = {}
    for div, lst in cats.items():
        for f in lst:
            have[f["nome"] + " " + f["sobrenome"]] = (div, f)
    for div, lst in NOVOS.items():
        for f in lst:
            k = f["nome"] + " " + f["sobrenome"]
            if k not in have:
                cats[div].append(f)
                have[k] = (div, f)
    for nm, (div, pos) in MOVE.items():
        if nm in have and have[nm][0] != div:
            d0, f = have[nm]
            cats[d0].remove(f)
            cats[div].insert(pos, f)
            have[nm] = (div, f)
    miss = []
    for k, (div, f) in have.items():
        p = PERF.get(k)
        if p is None:
            miss.append(k)
            continue
        f.update(p)
        if div.startswith("M") and "barba" not in f["visual"]:
            f["visual"]["barba"] = "Sem barba"
        if k in ROSTO:
            f["rosto"] = ROSTO[k]
        if k in CIDADES:
            f["cidade"] = CIDADES[k]
        if k in UFC:
            f["ufc"] = UFC[k]
    unk = [k for k in list(PERF) + list(ROSTO) + list(UFC) if k not in have]
    assert not unk, "perfil sem lutador: %s" % unk
    s = json.dumps(r, ensure_ascii=False, indent="\t") + "\n"
    open(P, "w", encoding="utf-8").write(s)
    print("lutadores: %d · com perfil: %d · sem perfil: %s" % (len(have), len(have) - len(miss), miss))
    for div, lst in cats.items():
        print(div, len(lst))


if __name__ == "__main__":
    main()
