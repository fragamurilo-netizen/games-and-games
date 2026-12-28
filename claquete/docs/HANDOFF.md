# Handoff do Claquete

Documento vivo, atualizado a cada etapa enviada ao PR 334. Quem pegar o jogo no meio do caminho começa aqui, depois lê
`AGENTS.md` (comandos, regras e onde fica o quê) e `docs/GDD.md` (design).

## O que a pessoa pediu

1. Jogo de PC novo, feito **na nuvem** (não no computador dela), dentro do `games-and-games`: simulador do mundo do
   cinema, com criação de filmes e contratação de atores. Todos os atores famosos do mundo com foto, história,
   biografia e atributos. Extremamente completo e profundo, com GDD e uma pipeline fácil, rápida e escalável.
2. "Mil vezes mais denso, profundo, com telas de jogo mesmo" (nada de painel ou planilha), fotos recortadas dos atores
   e muito mais atores, de todo o mundo. Usar o máximo da nuvem.
3. Sistema profundo e realista de capas, sistema robusto de notas, redes sociais, notícias, cenas do filme, prêmios,
   toda a história do cinema, séries, atores de séries, filmes, Brasil, Coreia, todos os países.
4. Atores com altura certa, peso e envelhecimento. Bonecos 2D o mais parecidos possível com os atores de verdade, na
   lista de elenco e na ficha, com régua de altura. O resultado foi aprovado ("Po ficou BOM!!").
5. Gosta de estatísticas: quer uma central de verdade.
6. O jogo é pessoal, não será vendido. Nomes reais de prêmios, filmes e séries podem ser usados.
7. **Decisão que vale sobre as anteriores:** nada de 3D. "Gere apenas um robusto motor de rostos e corpos procedurais";
   o resto é um 2D isométrico robusto para o estúdio, as premiações etc., e um ateliê robusto de capas.
8. Gerador de nomes, gerador de capas e olheiros de novos talentos.
9. Capas ainda melhores, "10x mais possibilidades", e trailers com muito capricho.
10. Polêmicas, casais, favores em troca de papéis e temas +18, **só com personagens inventados**, com opção de desligar no
    início da partida. Sexo só sugerido. Pedir sexo em troca de papel aparece como assédio, com denúncia e consequência.
11. Motor 2D muito melhor, todos os artistas desenhados por ele e capas **realistas**, inspiradas nos grandes cartazes.

## Limites que continuam valendo

- Foto real só recortada, sem alteração, cada pessoa no próprio quadro, com crédito e licença livre. Nunca em cartaz, em
  cena ou com outras pessoas.
- Boneco de ator real é ilustrado, feito pelo motor de rostos. Nunca um rosto realista fabricado a partir da foto.
- Nas fotos o programa só acha onde está o rosto e mede traços de desenho. Nada de reconhecer quem é.
- Nas capas e nas cenas os personagens são genéricos ou silhuetas. Só ator inventado pelo jogo empresta o próprio rosto.
- Nada inventado que manche gente real: crime, doença, vício, romance, morte, fala, má conduta. Só maiores de 18 anos.
- Rede social do jogo: só contas fictícias falam. Crítica negativa fala do filme, não da pessoa.
- Quem não tem dado de aparência vira um estudo a lápis (`grafite.gd`), sem cor de pele nem traço afirmado. Altura e peso estimados aparecem como aproximados.

## Estado

| Parte | Situação |
|---|---|
| Base mundial (`data/mundo`): 43.183 pessoas, 47.134 filmes, 11.977 séries | Pronta |
| Títulos no Brasil | Parcial. `python3 tools/pipeline/coletar_mundo.py titulos guardar` e depois `montar_mundo.py` completam; a Wikipédia libera poucos pedidos por minuto (mais de uma hora), e retoma do cache |
| Simulação (`scripts/sim`) | Pronta |
| Motor 2D de rostos, corpos, figurino, bonecos, prédios, luz e cenários (`scripts/arte`) | Pronto |
| Rosto esculpido ponto a ponto (`relevo.gd`, `feicoes.gd`, cabelo fio a fio em `cabelo.gd`, dobras em `tecido.gd`) | Pronto. `fino: false` no `op` desliga em figura pequena, que é o que mantém a simulação rápida |
| Capas realistas: 18 arranjos `real_*` (`capa_real.gd`), 20 paisagens `filme_*` (`paisagem.gd`), 15 escolas com `"real": true` em `data/capas.json` | Pronto; o gerador abre nelas ("Realistas de cinema") |
| Capas: composições, escolas, símbolos, letras, paletas e técnicas de impressão; ateliê e gerador | Pronto |
| Trailers: montagem, trilha sintetizada, frases e sala de exibição (`trailer.gd`, `toca_trailer.gd`, `som.gd`) | Pronto |
| Olheiros e casa de talentos | Pronto; falta tela para `Olheiros.teste_aberto` |
| Clube Refletor (bastidores): casais, favores, crises, denúncias, censura, tom adulto | Pronto |
| Séries: criação, piloto, venda, episódios, audiência, viradas | Pronto |
| Viagens e festivais: 75 cartões-postais (`postal.gd`), comitiva, visitas, passaporte | Pronto |
| Jornal da época, público e linha do tempo (`jornal.gd`, `tela_jornal.gd`) | Pronto |
| Estatísticas (`dados.gd`, `tela_dados.gd`): rankings, casa, duelo, século, conexões | Pronto |
| Acervo (`acervo.gd`, `tela_acervo.gd`, `data/movimentos.json`): prateleiras, 48 movimentos, sabatina, coleção, ficha de obra | Pronto |
| Noite de estreia e noite de prêmio em isométrico (`scripts/cenas/noite*.gd`) | Pronto |
| Menu com ano, país e nível de polêmica | Pronto |
| Set de filmagem em isométrico com os bonecos do elenco | Falta; hoje a filmagem mostra quadros ilustrados |
| Fotos recortadas (`tools/pipeline/fotos_mundo.py`) | 126 baixadas; falta testar `recortar` e escrever `empacotar` |

Pendências pequenas: `roteiros.json` tem chaves sem uso (`culturas`, `lingua_cultura`, `complementos`, `generos.*.titulos`);
a nota do título (`Nomes.avalia`) ainda não pesa na campanha; o prêmio local (Grande Otelo) está fácil; algumas combinações
de capa saem com título pouco legível. Séries, bastidores e festivais só foram equilibrados com o robô, não com gente jogando.

## As noites

- `Noite` é a base: palco `CenaIso`, coluna da direita e uma lista de passos `[segundos, função]` que anda sozinha ou no clique.
  A simulação já decidiu tudo antes; a cena só revela. `fim()` precisa mostrar o resultado completo para quem pula.
- `principal.gd/_camada` abre `NoiteEstreia` para a pendência `estreia` e `NoiteGala` para `festa` (que guarda `cerimonia` e `ano`).
- O discurso é `Premios.discurso`, um por noite: equipe, público, cinema ou próximo filme.
- Foto: `noite:estreia:3` (quarto momento), `noite:gala:2`, `noite:venceu:3:fim` (vitória montada só para a imagem).

## Olheiros: o desenho

- Antes do primeiro título a fama na base é zero, então dá para descobrir gente real antes da fama (em 1950, Clint
  Eastwood e Sean Connery aos 20 anos). De 2025 em diante quase não há desconhecidos reais: usa-se novato inventado.
- `m.olheiros = {equipe, candidatos, relatorios, casa}`, em `Mundo._campos()`, criado em `novo()` e `abrir()`, andando em `avancar()`.
- Olheiro tem olho (margem do relatório), faro (quantas pessoas vê), contatos e jeito (viés). Missão: país, fonte, o que
  procura, semanas e custo. O relatório traz talento **com margem de erro**, que o teste de câmera diminui.
- Contrato de revelação: anos, salário, cachê travado. Aulas somam em `vivo.treino`, idioma em `vivo.fala`. Rival pode fechar antes.
- Tela com mapa das buscas, caderno de talentos (relatório datilografado), casa de talentos e equipe.

## Verificação

- `bash tools/dev.sh testar` roda tudo o que o GitHub roda. Um grupo por vez: `-- --tool=teste --so=regras` (dados, regras, talentos, bastidores, series, viagens, jornal, estatisticas, acervo, noites, partidas).
- O executável de Windows é gerado e aberto aqui no Linux pelo pacote de dados. **Nunca foi testado num Windows de verdade.**
- Para ver uma tela sem jogar: `LISTA='nome|lugar|{"aba":"x"}|alvo' bash tools/fotos.sh`. O robô joga as semanas, salva a vaga
  e grava as imagens em `build/telas`. Alvos: `filme:FASE`, `pessoa:Q123`, `escala:p0`, `solta:x`, `rua:1.7`, `caderno:titulo`, `faz:metodo:args`, `rola:600`,
  `fest:cannes:sessao`, `noite:estreia:3`.

## Dados e coleta

- `coletar_mundo.py` busca na Wikidata (SPARQL) e na Wikipédia em português; cada resposta fica em `build/cache` e ele
  retoma de onde parou. `SO_CACHE=1` monta só com o que já foi lido. `guardar` comprime em `data/fonte/coleta`.
- `montar_mundo.py` gera `data/mundo` a partir de `data/fonte`; `teste_pipeline.py` confere sem rede.
- Colunas de `gente.json`: id, nome, bits, sexo, nascimento, mmdd, morte, país, local, país de nascimento, altura (negativa =
  aproximada), peso, línguas, talento, atributos, ano em que a fama começa, fama a cada 5 anos (2 dígitos), prêmios, ofícios, descrição.
- Colunas de `filmes.json`: id, título, inglês, ano, n, nota, gêneros, países, elenco, direção, roteiro, música, fotografia,
  montagem, bilheteria (negativa = estimada), custo, duração, língua, produtoras.
- Colunas de `series.json`: id, título, inglês, ano, fim, n, nota, gêneros, países, elenco, criação, episódios, temporadas, canal.
- Fotos: `upload.wikimedia.org` recusa quase tudo a partir da nuvem (429). Uma conexão só, respeitando `Retry-After`.
  Com fotos novas: `medir.py medir 100000 4`, `medir.py fichas`, `rostos.py` (precisa de mediapipe, opencv, numpy, pillow e
  dos pacotes `libegl1 libgles2`).

## Achados técnicos

- `Image.load_svg_from_string` (ThorVG) desenha sem tela e em threads. `mask`, `mix-blend-mode` e `text` não funcionam.
  Traço muito fino some: `Svg` multiplica tudo por 100. Desfoque dentro de recorte vaza: use `borrao()` e `suave()`.
- `var x :=` falha quando o valor vem de Dictionary ou de `Callable.call`. Classe nova só é vista depois de `dev.sh importar`.
- Script rodado com `-s` não enxerga os autoloads. Dentro da árvore, use `set_anchors_and_offsets_preset`.
- Paisagem é pintada numa folha de até 420 px em ponto flutuante e ampliada. Não passe disso: o custo é por ponto, em GDScript.
- `Image.create_from_data` com float pede `.to_byte_array()`. Ampliar com Lanczos deixa anel claro na borda; use cúbica ou bilinear.
- Isométrico: `((x − y) * 0,8165, (x + y) * 0,4082 − z) * escala`. Lote em 20 px por metro, bonecos em 30.
