# Handoff do Claquete

Documento vivo: é atualizado a cada etapa enviada ao PR 334. Quem pegar o jogo no meio do caminho começa aqui,
depois lê `AGENTS.md` (comandos e regras) e `docs/GDD.md` (design).

## O que a pessoa pediu

1. Jogo de PC novo, feito **na nuvem** (não no computador dela), dentro do `games-and-games`: simulador do mundo do
   cinema, com criação de filmes e contratação de atores. Todos os atores famosos do mundo com foto, história,
   biografia e atributos. Extremamente completo e profundo, com GDD e uma pipeline fácil, rápida e escalável.
2. "Mil vezes mais denso, profundo, com telas de jogo mesmo", fotos recortadas dos atores e muito mais atores, de
   todo o mundo. Usar o máximo da nuvem.
3. Sistema profundo e realista de capas, sistema robusto de notas, redes sociais, notícias, cenas do filme, prêmios,
   toda a história do cinema, séries, atores de séries, filmes, Brasil, Coreia, todos os países.
4. Atores com altura certa, peso e envelhecimento.
5. Gosta de estatísticas: quer uma central de verdade.
6. O jogo é pessoal, não será vendido. Nomes reais de prêmios, filmes e séries podem ser usados.
7. **Decisão que vale sobre as anteriores:** nada de 3D. "Gere apenas um robusto motor de rostos e corpos procedurais";
   o resto é um 2D isométrico robusto para o estúdio, as premiações etc., e um ateliê robusto de capas.

## Limites que continuam valendo

- Foto real só recortada, sem alteração, cada pessoa no próprio quadro. Nunca em cartaz, em cena ou com outras pessoas.
- Avatar de ator real é estilizado, feito pelo motor de rostos. Nunca um rosto realista fabricado a partir da foto.
- Nada inventado que manche gente real: crime, doença, vício, romance, morte, fala. Só maiores de 18 anos.
- Rede social do jogo: só contas fictícias falam. Crítica negativa fala do filme, não da pessoa.

## Estado

O jogo abre com a simulação v2: menu, lote isométrico, Roteiros e Estúdios de filmagem (a mesa de cada filme) funcionam.
Os outros lugares de `Principal.LUGARES` cujo script ainda não existe em `scripts/ui` abrem em branco. Ordem combinada:
elenco, bilheteria (estreia), montagem, escritório, ateliê, prêmios, séries, viagens, jornal, dados, acervo; depois os
quadros ilustrados das cenas (`scripts/arte/quadro.gd`, por ora só o fundo) e os cômodos isométricos.

Para ver uma tela sem jogar: `godot --path . -- --tool=cena --vaga=t2027 --semanas=70 --lista='nome|lugar|{"aba":"x"}|filme:pronto'`
(o robô joga as semanas, salva a vaga e grava as imagens em `build/arte`).

| Parte | Situação |
|---|---|
| Base mundial (`data/mundo`): 40.954 pessoas, 37.536 filmes, 11.977 séries | Pronta (`tools/pipeline/montar_mundo.py`) |
| Países, mapa, locações, festivais, premiações, público (`data/*.json`) | Prontos |
| Simulação v2 (`scripts/sim`): elenco, roteiro, produção, bilheteria, crítica, prêmios, rivais, séries, cartaz | Pronta e equilibrada em 19 cenários com o robô |
| Motor de rostos e corpos em 2D (`scripts/arte`) | Pronto; giro do rosto só até 40 graus |
| Motor de capas (`capa.gd`, `fundos.gd`, `motivos.gd`, `data/capas.json`, `sim/cartaz.gd`) | Pronto: sugere, desenha e avalia |
| Lote isométrico (`scripts/cenas/lote.gd`) | Pronto |
| Peças de interface (`pecas.gd`, `grafico.gd`, `mapa.gd`, `bandeira.gd`, `retrato.gd`, `poster.gd`, `tela.gd`) | Prontas |
| Telas: roteiros e mesa do filme prontas; as demais, set, estreia, premiação e negociação em isométrico, ateliê | Em andamento |
| Fotos livres recortadas (`tools/pipeline/fotos_mundo.py`) | Baixando devagar; falta recortar e empacotar |

## Como retomar a coleta

`python3 tools/pipeline/coletar_mundo.py` faz tudo (gente, filmes, séries, prêmios) e grava em `build/coleta`.
Cada resposta fica em `build/cache`; interromper e rodar de novo continua de onde parou. São fatos da Wikidata (CC0).
As APIs da Wikipédia e do Commons recusam quase tudo a partir da nuvem (erro 429), por isso o coletor só usa SPARQL.
`coletar.py`, `montar.py`, `data/gente.json` e `assets/fotos` são da 0.1 e saem quando as telas novas estiverem prontas.
Prêmios com identificador a corrigir em `PREMIOS`: `goya_filme`, `dragao_azul` e `david_filme` (Q768476).

## Motor 2D em duas linhas

`Fisico.sortear()` cria uma ficha física; `Fisico.em(ficha, idade)` envelhece; `Rosto` + `Cabelo` desenham a cabeça em
qualquer ângulo; `Corpo` desenha corpo inteiro ou busto com pose e figurino; `Boneco` faz o personagem isométrico em
8 direções. `Predios.imagem(nome, escala, opções, noite)` devolve o prédio e sua camada de luzes. Para ver tudo sem
abrir o jogo: `godot --headless --path . -- --tool=arte --o=rostos,bustos,corpos,bonecos,predios` grava em `build/arte`.

## Achados técnicos

- O ThorVG some com traço mais fino que uns 0,03 na unidade do arquivo: por isso `Svg` multiplica toda medida por 100.
- Desfoque dentro de recorte vaza; use `borrao()` e `suave()`. Opacidade de grupo vale por forma, não pelo conjunto.

- `Image.load_svg_from_string` (ThorVG) desenha sem tela: degradês, `clipPath`, desfoque (`feGaussianBlur`) e grupos
  com escala funcionam; `mask`, `mix-blend-mode` e `text` não.
- `api.php` do Commons só para licença e autor, 50 títulos por vez, com paciência. Miniaturas direto de
  `upload.wikimedia.org`, larguras 120, 250, 330, 500 e 960.
