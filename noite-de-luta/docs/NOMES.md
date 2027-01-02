# Nomes de atletas, treinadores e família

O jogo inventa milhares de pessoas. Os nomes saem de `data/names/gente.json`, lido por
`scripts/generation/name_people.gd` e usado por `NameGenerator.generate`.

## Como funciona

- **País e cultura.** `pick_origin` continua sorteando a origem (peso por país em `fight_names.json` e
  `nations.json`). A lista vem da chave mais específica: `ENG:waf_en`, depois `TAN:*`, depois `waf_en`.
- **Povo ou região.** Uma chave pode ter vários grupos. Nome e sobrenome saem do mesmo grupo: iorubá com
  iorubá, igbo com igbo, zulu com zulu. Quando o grupo declara `eth`, ele segue o rosto sorteado.
- **Década de nascimento.** Os prenomes estão separados de 1970 a 2010, e perto da virada a década vizinha
  também vale. Enzo e Davi são raros em quem nasceu em 1972.
- **Região no Brasil.** Cinco listas, uma por região, e 84% dos atletas usam a da própria cidade.
- **Sobrenome feminino e de parente.** Muda onde muda de verdade (Ivanova, Kowalska, Bērziņa, Kavaliova).
  `NameGenerator.kin` acerta a mãe, o pai e os irmãos.
- **Onde se fala inglês**, a família de fora perde os acentos: Müller vira Mueller, Ćosić vira Cosic. Irlandeses
  mantêm os deles, e no Canadá os de língua francesa também.
- **Nome bloqueado.** `_is_famous` recusa lutador conhecido. Na edição da loja o bloqueio vai só como
  resumo (`#hash`) e cobre também todos os nomes reais que viraram personagem.

`generate` gasta um sorteio só, seja qual for a lista. Os sorteios à parte do atleta (terra, arte rara, dom)
usam a semente do nome, não o texto: mexer numa lista não muda mais quem a pessoa é. O que ainda lê o texto é
`Persona.profile`, por isso a impressão do mundo pode mudar quando as listas mudam.

## Carreiras salvas

O nome de cada atleta fica no save. Três coisas são calculadas na hora: o treinador das academias, as marcas
antigas do quadro e os rivais do começo da carreira. Mundo novo nasce com `event_counters["_nomes"]`; sem essa
marca, `NameGenerator.recall` usa as listas antigas. Por isso `names.json`, `fight_names.json` e
`circuit_names.json` ficam como estão: quem mexer neles muda carreira antiga.
`tests/nomes_antigos.txt` guarda o resultado de sete saves, de 1.23.1 a 4.62.0.

## Mudar uma lista

1. Edite `tools/nomes/*.txt` (o formato está no topo de `gera_gente.py`). Do mais comum ao mais raro.
2. `python3 tools/nomes/gera_gente.py`
3. `tools/nomes_gente_probe.gd`, `tools/elencos.gd -- --gravar` e `tools/world_fingerprint.gd -- --write`.

`0_dados.txt` vem de `gera_base.py`, que precisa das fontes baixadas à parte.

## Atletas de referência

Muitas provas de animação e de luta medem um par de atletas sorteado por uma semente, com limite fixo. Como o nome
entra em sorteios do jeito de cada um, mexer numa lista trocaria o par medido. Com `CAGEPULSE_ATLETAS=referencia`, o
Godot do editor gera os atletas de antes das listas novas, iguais campo por campo. Os trabalhos de corpo e luta da
integração contínua usam assim; os de mundo, carreira, loja e UFC usam os nomes novos. O jogo exportado ignora isso.

## Fontes

- Brasil: IBGE, Censo 2022, API de nomes (frequência, sexo, idade mediana e ranking por estado).
- Estados Unidos: nomes de bebês por ano da Social Security Administration e sobrenomes do Censo 2010.
- Os outros países são listas escritas para o jogo, com a ordem de popularidade estimada, não medida.
