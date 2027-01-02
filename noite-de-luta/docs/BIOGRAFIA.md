# Biografia, linha do tempo e abas do perfil (4.44.0)

Pedido do dono (31/12/2026): perfil mais organizado, linha do tempo melhor para cada atleta e uma seção de biografia com a carreira inteira, lutas marcantes, momentos especiais, quando parecia que ia ser grande, decepções e o resto.

## O que o jogador vê

Abas do perfil: **Ficha · (Treino · Contrato, só da equipe) · Biografia · Linha do tempo · Lutas · Números**.

| Aba | Chave (`tab`) | O que tem |
|---|---|---|
| Ficha | `ficha` | Números de agora, última luta, contrato e agenda, convite para a biografia. Depois em blocos: Momento, O lutador, Fora do octógono |
| Biografia | `biografia` | Abertura com o título da carreira e um índice que leva a cada seção; capítulos; lutas marcantes; momentos especiais; quando parecia que ia ser grande (com o veredito); decepções (com o que veio depois); voltas por cima; rivais com cada encontro; fora do octógono; legado; curiosidades |
| Linha do tempo | `linha` | Faixa com uma barra por luta (vitória sobe, derrota desce, meia altura é decisão, losango valia cinturão), que mostra a luta tocada. Filtro Destaques, Lutas, Vida e Tudo, um bloco por ano com idade e cartel do ano, do mais novo ou do mais antigo |
| Lutas | `carreira` | Cartel, cinturões, lista de lutas, recordes, rivalidades encerradas e marcos |
| Números | `tecnicas` | Técnicas, atributos, estatísticas, evolução, notas e diário dos atributos |

As chaves `carreira` e `tecnicas` ficaram as de antes porque caixa de entrada, revisão da semana, CagePulse TV e várias ferramentas abrem por elas.

## De onde vem o texto

Nada é sorteado no mundo e nada é gravado no save. A biografia de um save antigo aparece pronta.

- `scripts/systems/career_log.gd` (`CareerLog`): lê todas as lutas em ordem (as de antes do jogo, de `PastFights`/`RealBouts`, e as do jogo) e anota em cada uma cartel antes e depois, sequência, cinturão, posição no ranking, revanche, pausa, prêmios e uma nota de importância (`score`).
- `scripts/systems/career_life.gd` (`CareerLife`): equipes, categorias, lesões longas, vida, fases, prêmios, antidoping, Hall da Fama, marcos publicados e a parada.
- `scripts/systems/biography.gd` (`Biography.of`): escolhe o arco (`arc_of`), corta a carreira em capítulos (`_cuts`) e monta as seções. Guarda o resultado enquanto a carreira não muda.
- `scripts/systems/bio_prose.gd` (`BioProse`): as frases. Cada atleta gira as variantes numa ordem própria e fixa.
- `scripts/systems/career_timeline.gd` (`CareerTimeline`): junta lutas e vida por ano e marca os destaques. Todo ano com luta tem pelo menos uma.
- Telas: `biography_kit.gd`, `career_timeline_kit.gd` e `career_strip.gd` em `scripts/ui/components/`.

## Regras

- **Atleta real não ganha passado inventado.** A origem usa a história do arquivo dele, os fatos conferidos de `Trivia` e as frases do catálogo verificado (`RealCatalog.story`). A despedida publicada de quem ainda luta nesta carreira não entra, porque aqui ela não aconteceu. Notas sobre a fonte (`RealCatalog.editorial_note`) nunca aparecem.
- **Promessa só vira promessa com base.** Começo invicto, sequência longa, vitória sobre campeão ou futuro campeão, chance de cinturão. O veredito (cumpriu, cumpriu mais tarde, não veio, em aberto) sai do que aconteceu depois.
- Seção sem conteúdo não aparece.
- O texto corrido nasce pronto em português, inglês ou espanhol e fica fora do tradutor automático (`BiographyKit.prose`). Cada frase passa por `BioProse.tx`, com a chave `bio|frase em português` em `data/i18n/en.json` e `es.json`; `{he|she}` escolhe pelo gênero do atleta e `{1}`, `{2}` mudam a ordem. Frase nova entra nos dois. Texto de fora (lesão, prêmio, história escrita) passa por `BioProse.ext`, que traduz inteiro ou deixa como está. Nos outros idiomas a biografia sai em português. Nomes de liga e eventos passam por `I18n.in_world`.
- Frase nova: rode `tools/biografia_test.gd` nos dois mundos.

## Como conferir

```
godot --headless --path . --script res://tools/biografia_test.gd [-- --real] [--save=carreira.json]
godot --headless --path . --script res://tools/design_shots.gd -- --runner=biografia_runner [--real] [--save=carreira.json]
xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=perfil_runner --out=DIR --abas=biografia,linha --nomes="Alex Pereira"
```

`biografia_test` lê todo mundo e reprova molde quebrado, luta que ninguém contou, cartel que não bate, passado inventado, segunda leitura diferente e qualquer mudança no atleta ou nos sorteios. `biografia_runner` toca o índice, "Ver todos", a faixa, o filtro e a ordem.

## Limites

- Atleta real sem luta documentada tem biografia curta: o jogo não tem de onde tirar mais.
- Lutas reais antigas nem sempre dizem o golpe ou o evento; a frase fica mais seca nelas.
- Sem teste em celular de verdade.
